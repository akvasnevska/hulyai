import { Resolver } from "node:dns/promises";
import { request } from "node:https";
import { isIP } from "node:net";
import { Parser } from "npm:htmlparser2@10.0.0";

const MAX_URL = 2048;
const MAX_HTML_BYTES = 128 * 1024;
const MAX_REDIRECTS = 2;
const PREVIEW_TIMEOUT_MS = 2500;
const unsafeUrlCharacters = /[\s\p{Cc}\p{Cf}\\]/u;
const dnsName = /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/;
const privateName = /\.(?:localhost|local|localdomain|internal|intranet|lan|home|corp|arpa|onion|invalid|test)$/;

type Preview = { preview_title: string | null; preview_description: string | null };
type LinkInput = { url: string; label: string | null; preview_enabled: boolean };
const emptyPreview: Preview = { preview_title: null, preview_description: null };

export function parseEventUrl(raw: string): URL | null {
  if (
    raw.length > MAX_URL || !/^https:\/\/[^/@?#]+(?:[/?#]|$)/i.test(raw) ||
    unsafeUrlCharacters.test(raw)
  ) return null;

  try {
    const url = new URL(raw);
    const hostname = url.hostname.replace(/\.$/, "");
    if (
      url.protocol !== "https:" || url.username || url.password ||
      hostname.length > 253 || !dnsName.test(hostname) ||
      isIP(hostname) || privateName.test(hostname) ||
      url.href.length > MAX_URL
    ) return null;
    return url;
  } catch {
    return null;
  }
}

export function parseLinkInput(input: unknown): LinkInput | null {
  if (!input || typeof input !== "object" || Array.isArray(input)) return null;
  const fields = input as Record<string, unknown>;
  if (
    Object.keys(fields).some(key => !["url", "label", "preview_enabled"].includes(key)) ||
    typeof fields.url !== "string" ||
    (fields.label !== undefined && fields.label !== null &&
      (typeof fields.label !== "string" || fields.label.length > 120 || /\p{Cc}/u.test(fields.label))) ||
    (fields.preview_enabled !== undefined && typeof fields.preview_enabled !== "boolean")
  ) return null;

  const url = parseEventUrl(fields.url.trim());
  if (!url) return null;
  return {
    url: url.href,
    label: typeof fields.label === "string" ? fields.label.trim() || null : null,
    preview_enabled: fields.preview_enabled !== false,
  };
}

export function isPublicIpv4(address: string): boolean {
  if (isIP(address) !== 4) return false;
  const [a, b, c] = address.split(".").map(Number);
  return !(
    a === 0 || a === 10 || a === 127 || a >= 224 ||
    (a === 100 && b >= 64 && b <= 127) ||
    (a === 169 && b === 254) ||
    (a === 172 && b >= 16 && b <= 31) ||
    (a === 192 && (b === 0 || b === 168 || (b === 88 && c === 99))) ||
    (a === 198 && (b === 18 || b === 19 || (b === 51 && c === 100))) ||
    (a === 203 && b === 0 && c === 113)
  );
}

function cleanMetadata(value: string | undefined, max: number): string | null {
  return value?.replace(/[\p{Cc}\p{Cf}]/gu, " ").replace(/\s+/gu, " ")
    .trim().slice(0, max).replace(/[\uD800-\uDBFF]$/u, "").trim() || null;
}

export function extractPreview(html: string): Preview {
  const meta = new Map<string, string>();
  let title = "";
  let inTitle = false;
  const parser = new Parser({
    onopentag(name, attrs) {
      if (name === "body") parser.pause();
      if (name === "title") inTitle = true;
      if (name === "meta" && attrs.content) {
        const key = (attrs.property || attrs.name || "").toLowerCase();
        if (!meta.has(key)) meta.set(key, attrs.content);
      }
    },
    ontext(value) {
      if (inTitle && title.length < 200) title += value;
    },
    onclosetag(name) {
      if (name === "title") inTitle = false;
    },
  });
  parser.end(html);
  return {
    preview_title: cleanMetadata(meta.get("og:title"), 200) ||
      cleanMetadata(meta.get("twitter:title"), 200) || cleanMetadata(title, 200),
    preview_description: cleanMetadata(meta.get("og:description"), 300) ||
      cleanMetadata(meta.get("twitter:description"), 300) ||
      cleanMetadata(meta.get("description"), 300),
  };
}

async function resolvePublicAddress(hostname: string, signal: AbortSignal): Promise<string | null> {
  const resolver = new Resolver();
  const cancel = () => resolver.cancel();
  signal.throwIfAborted();
  signal.addEventListener("abort", cancel, { once: true });
  try {
    const addresses = await resolver.resolve4(hostname);
    return addresses.length && addresses.every(isPublicIpv4) ? addresses[0] : null;
  } finally {
    signal.removeEventListener("abort", cancel);
  }
}

type Page = { html: string } | { location: string } | null;

function downloadPage(url: URL, address: string, signal: AbortSignal): Promise<Page> {
  return new Promise((resolve, reject) => {
    const req = request({
      // Connect to the checked IP, keeping TLS certificate verification and SNI on the
      // original hostname. The HTTP client never performs a second DNS lookup.
      hostname: address,
      servername: url.hostname.replace(/\.$/, ""),
      port: 443,
      path: url.pathname + url.search,
      agent: false,
      rejectUnauthorized: true,
      signal,
      headers: { Host: url.host, Accept: "text/html", "Accept-Encoding": "identity" },
    }, async response => {
      try {
        const status = response.statusCode ?? 0;
        if ([301, 302, 303, 307, 308].includes(status) && response.headers.location) {
          resolve({ location: response.headers.location });
          return;
        }

        const mime = response.headers["content-type"]?.split(";")[0].trim().toLowerCase();
        if (
          status !== 200 || (mime !== "text/html" && mime !== "application/xhtml+xml") ||
          (response.headers["content-encoding"] && response.headers["content-encoding"] !== "identity")
        ) {
          resolve(null);
          return;
        }

        const charset = response.headers["content-type"]?.match(/charset\s*=\s*["']?([\w-]+)/i)?.[1];
        const decoder = new TextDecoder(charset || "utf-8");
        let bytes = 0;
        let html = "";
        for await (const chunk of response) {
          const remaining = MAX_HTML_BYTES - bytes;
          html += decoder.decode(chunk.subarray(0, remaining), { stream: true });
          bytes += chunk.length;
          if (bytes >= MAX_HTML_BYTES || /<\/head\s*>/i.test(html)) break;
        }
        resolve({ html: html + decoder.decode() });
      } catch (error) {
        reject(error);
      } finally {
        response.destroy();
      }
    });
    req.on("error", reject);
    req.end();
  });
}

export async function makeEventLink(
  input: LinkInput,
  resolveAddress = resolvePublicAddress,
  loadPage = downloadPage,
): Promise<LinkInput & Preview> {
  if (!input.preview_enabled) return { ...input, ...emptyPreview };

  const signal = AbortSignal.timeout(PREVIEW_TIMEOUT_MS);
  let url = parseEventUrl(input.url);
  try {
    for (let hop = 0; hop <= MAX_REDIRECTS && url && !url.port; hop++) {
      const address = await resolveAddress(url.hostname, signal);
      if (!address || !isPublicIpv4(address)) break;
      const page = await loadPage(url, address, signal);
      if (!page) break;
      if ("html" in page) return { ...input, ...extractPreview(page.html) };
      if (unsafeUrlCharacters.test(page.location)) break;
      url = parseEventUrl(new URL(page.location, url).href);
    }
  } catch {
    // Metadata is optional. A network, DNS, TLS or parsing failure must not block saving.
  }
  return { ...input, ...emptyPreview };
}
