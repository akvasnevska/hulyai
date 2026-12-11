import { Resolver } from "node:dns/promises";
import { Buffer } from "node:buffer";
import { isIP } from "node:net";
import { Parser } from "npm:htmlparser2@10.0.0";
import { HTTPParser } from "npm:http-parser-js@0.5.10";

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

const MAX_HEADER_BYTES = 16 * 1024;
const MAX_WIRE_BYTES = MAX_HTML_BYTES + 2 * MAX_HEADER_BYTES;

export async function readPreviewPage(conn: Pick<Deno.Conn, "read">): Promise<Page> {
  const parser = new HTTPParser(HTTPParser.RESPONSE);
  parser.maxHeaderSize = MAX_HEADER_BYTES;
  const body: { decoder?: TextDecoder } = {};
  let redirect: string | null = null;
  let bodyBytes = 0;
  let wireBytes = 0;
  let html = "";
  let done = false;

  parser[HTTPParser.kOnHeadersComplete] = ({ headers, statusCode }) => {
    const values = new Map<string, string>();
    for (let index = 0; index < headers.length; index += 2) {
      values.set(headers[index].toLowerCase(), headers[index + 1]);
    }
    const location = values.get("location");
    if ([301, 302, 303, 307, 308].includes(statusCode) && location) {
      redirect = location;
      done = true;
      return 2;
    }

    const contentType = values.get("content-type") ?? "";
    const mime = contentType.split(";")[0].trim().toLowerCase();
    const encoding = values.get("content-encoding")?.toLowerCase();
    if (
      statusCode !== 200 || (mime !== "text/html" && mime !== "application/xhtml+xml") ||
      (encoding && encoding !== "identity")
    ) {
      done = true;
      return 2;
    }

    const charset = contentType.match(/charset\s*=\s*["']?([\w-]+)/i)?.[1];
    body.decoder = new TextDecoder(charset || "utf-8");
    return 0;
  };

  parser[HTTPParser.kOnBody] = (chunk, offset, length) => {
    if (done || !body.decoder) return;
    const count = Math.min(length, MAX_HTML_BYTES - bodyBytes);
    html += body.decoder.decode(chunk.subarray(offset, offset + count), { stream: true });
    bodyBytes += count;
    done = bodyBytes >= MAX_HTML_BYTES || /<\/head\s*>/i.test(html);
  };
  parser[HTTPParser.kOnMessageComplete] = () => { done = true; };

  const buffer = Buffer.alloc(8192);
  while (!done && wireBytes < MAX_WIRE_BYTES) {
    const size = await conn.read(buffer.subarray(0, Math.min(buffer.length, MAX_WIRE_BYTES - wireBytes)));
    if (size === null) {
      if (parser.finish() instanceof Error) return null;
      break;
    }
    wireBytes += size;
    if (parser.execute(buffer, 0, size) instanceof Error) return null;
  }

  if (redirect) return { location: redirect };
  if (!body.decoder) return null;
  return { html: html + body.decoder.decode() };
}

function closeConnection(conn: Deno.Conn | undefined) {
  try {
    conn?.close();
  } catch (error) {
    if (!(error instanceof Deno.errors.BadResource)) throw error;
  }
}

async function downloadPage(url: URL, address: string, signal: AbortSignal): Promise<Page> {
  let connection: Deno.Conn | undefined;
  let onAbort: (() => void) | undefined;

  const abort = new Promise<never>((_, reject) => {
    onAbort = () => {
      reject(signal.reason);
      closeConnection(connection);
    };
    signal.addEventListener("abort", onAbort, { once: true });
  });

  async function connect() {
    signal.throwIfAborted();
    const socket = await Deno.connect({ hostname: address, port: 443 });
    connection = socket;
    // The TCP socket is pinned to the checked IP. TLS authenticates the
    // original hostname without issuing a second DNS lookup.
    signal.throwIfAborted();
    const tls = await Deno.startTls(socket, {
      hostname: url.hostname.replace(/\.$/, ""),
      alpnProtocols: ["http/1.1"],
    });
    connection = tls;
    signal.throwIfAborted();
    const request = new TextEncoder().encode([
      "GET " + url.pathname + url.search + " HTTP/1.1",
      "Host: " + url.host,
      "Accept: text/html, application/xhtml+xml",
      "Accept-Encoding: identity",
      "Connection: close",
      "",
      "",
    ].join("\r\n"));
    let written = 0;
    while (written < request.length) written += await tls.write(request.subarray(written));
    return await readPreviewPage(tls);
  }

  const pending = connect().finally(() => closeConnection(connection));
  try {
    return await Promise.race([pending, abort]);
  } finally {
    if (onAbort) signal.removeEventListener("abort", onAbort);
  }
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
