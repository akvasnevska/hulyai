import assert from "node:assert/strict";
import { extractPreview, isPublicIpv4, makeEventLink, parseLinkInput, readPreviewPage } from "./event-link.ts";

Deno.test("validates and normalizes event links on the server", () => {
  assert.deepEqual(parseLinkInput({ url: " HTTPS://Example.com?a=1#name ", label: " Меню " }), {
    url: "https://example.com/?a=1#name",
    label: "Меню",
    preview_enabled: true,
  });
  assert.equal(parseLinkInput({ url: "https://приклад.укр/" })?.url, "https://xn--80aikifvh.xn--j1amh/");
  assert.deepEqual(parseLinkInput({ url: "https://example.com", label: " ", preview_enabled: false }), {
    url: "https://example.com/",
    label: null,
    preview_enabled: false,
  });
  for (const url of [
    "http://example.com", "javascript:alert(1)", "//example.com", "https:///example.com",
    "https://user:pass@example.com", "https://@example.com", "https://example.com\\name",
    "https://exa\nmple.com", "https://localhost", "https://box.internal", "https://box.local.",
    "https://127.0.0.1", "https://0x7f000001", "https://[::1]",
    "https://example.com/" + "a".repeat(2048),
  ]) assert.equal(parseLinkInput({ url }), null, url);

  for (const fields of [
    { preview_enabled: "false" }, { preview_title: "untrusted metadata" }, { label: 1 },
    { label: "foo\0bar" }, { label: "a".repeat(121) },
  ]) assert.equal(parseLinkInput({ url: "https://example.com", ...fields }), null);
});

Deno.test("filters non-public IPv4 addresses before connecting", () => {
  for (const address of [
    "0.0.0.0", "10.1.1.1", "100.64.0.1", "127.0.0.1", "169.254.169.254",
    "172.16.0.1", "192.0.2.1", "192.168.1.1", "198.18.2.1",
    "198.51.100.1", "203.0.113.1", "224.0.0.1", "240.0.0.1", "::ffff:127.0.0.1",
  ]) assert.equal(isPublicIpv4(address), false, address);
  assert.equal(isPublicIpv4("93.184.216.34"), true);
});

Deno.test("extracts bounded, decoded text and falls back to HTML metadata", () => {
  assert.deepEqual(extractPreview(
    "<head><title>Fallback</title><meta content='A &amp; B' property='og:title'>" +
      "<meta name='description' content='  Simple   description  '></head>" +
      "<body><meta property='og:description' content='Ignore' />",
  ), { preview_title: "A & B", preview_description: "Simple description" });
  assert.deepEqual(extractPreview("<title>Default &lt;3</title>"), {
    preview_title: "Default <3",
    preview_description: null,
  });
  assert.equal(extractPreview(`<meta property="og:title" content="${"a".repeat(450)}">`).preview_title?.length, 200);
});

Deno.test("uses checked IPs and applies the same checks to every redirect", async () => {
  const calls: string[] = [];
  const input = parseLinkInput({ url: "https://example.com/menu#fragment" })!;
  const preview = await makeEventLink(input, async hostname => {
    calls.push(hostname);
    return hostname === "example.com" ? "93.184.216.34" : "1.1.1.1";
  }, async (url, address) => {
    calls.push(`${url.pathname} ${address}`);
    return url.hostname === "example.com"
      ? { location: "https://example.org/menus" }
      : { html: "<title>Menu</title>" };
  });
  assert.deepEqual(calls, ["example.com", "/menu 93.184.216.34", "example.org", "/menus 1.1.1.1"]);
  assert.equal(preview.preview_title, "Menu");
  assert.equal(preview.url, input.url);
});

Deno.test("keeps a plain link when previews are disabled, unsafe or unavailable", async () => {
  const input = parseLinkInput({ url: "https://example.com/" })!;
  const publicDns = async () => "93.184.216.34";
  const unexpected = () => Promise.reject(new Error("Unexpected network call"));
  let disabledLookups = 0;
  const off = await makeEventLink({ ...input, preview_enabled: false }, async () => {
    disabledLookups++;
    return "93.184.216.34";
  }, unexpected);
  assert.equal(disabledLookups, 0);
  assert.deepEqual(off, { ...input, preview_enabled: false, preview_title: null, preview_description: null });
  assert.equal((await makeEventLink(input, unexpected)).preview_title, null);
  const normallyUnexpected = async () => ({ html: "<title>Should never load</title>" });
  assert.equal((await makeEventLink(input, async () => "127.0.0.1", normallyUnexpected)).preview_title, null);
  let downloads = 0;
  for (const location of ["http://example.com/", "https://box.internal/", "https://example.com:8443/"]) {
    assert.equal((await makeEventLink(input, publicDns, async () => {
      downloads++;
      return { location };
    })).preview_title, null);
  }
  assert.equal(downloads, 3);
  assert.equal((await makeEventLink(input, publicDns, unexpected)).preview_title, null);
  downloads = 0;
  assert.equal((await makeEventLink(input, publicDns, async () => {
    downloads++;
    return { location: "/next" };
  })).preview_title, null);
  assert.equal(downloads, 3);
});

Deno.test("reads fragmented chunked HTTP/1.1 over the pinned TLS connection", async () => {
  const title = "<title>Меню</title>";
  const bodyLength = new TextEncoder().encode(title).length.toString(16);
  const bytes = new TextEncoder().encode(
    "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n" +
      "Transfer-Encoding: chunked\r\n\r\n" + bodyLength + "\r\n" + title + "\r\n0\r\n\r\n",
  );
  let offset = 0;
  const page = await readPreviewPage({
    read(buffer) {
      if (offset >= bytes.length) return Promise.resolve(null);
      const slice = bytes.subarray(offset, offset + 3);
      buffer.set(slice);
      offset += slice.length;
      return Promise.resolve(slice.length);
    },
  });
  assert.deepEqual(page, { html: title });
});

Deno.test("returns redirect targets and ignores compressed or non-HTML pages", async () => {
  function response(input: string) {
    const bytes = new TextEncoder().encode(input);
    let read = false;
    return {
      read(buffer: Uint8Array) {
        if (read) return Promise.resolve(null);
        read = true;
        buffer.set(bytes);
        return Promise.resolve(bytes.length);
      },
    };
  }
  assert.deepEqual(await readPreviewPage(response(
    "HTTP/1.1 302 Found\r\nLocation: /menu\r\n\r\n",
  )), { location: "/menu" });
  assert.equal(await readPreviewPage(response(
    "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Encoding: gzip\r\n\r\n",
  )), null);
  assert.equal(await readPreviewPage(response(
    "HTTP/1.1 200 OK\r\nContent-Type: image/png\r\n\r\n",
  )), null);
});
