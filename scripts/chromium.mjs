import { chromium } from "playwright";
import { readFileSync, readdirSync } from "node:fs";
import { basename, join } from "node:path";

const [version, wasm, mounts, ...args] = process.argv.slice(2);
const npm = args[0] === "--npm";
if (npm) args.shift();
const shim = "node_modules/@bjorn3/browser_wasi_shim/dist";

function tree(path) {
  return readdirSync(path, { withFileTypes: true }).flatMap(entry => {
    const file = join(path, entry.name);
    if (entry.isDirectory()) return [[entry.name, tree(file)]];
    if (entry.isFile()) return [[entry.name, readFileSync(file, "base64")]];
    return [];
  });
}

const browser = await chromium.launch();
try {
  if (browser.version() !== version) throw Error("Unexpected Chromium " + browser.version());
  const page = await browser.newPage();
  // Intercept requests locally so no web server or network access is needed.
  // Keep individual DevTools messages small even for static builds.
  const binary = readFileSync(wasm);
  const size = 8 * 1024 * 1024;
  const chunks = Math.ceil(binary.length / size);
  await page.route("**/*", route => {
    const path = new URL(route.request().url()).pathname;
    if (path === "/") return route.fulfill({ contentType: "text/html", body: "<!doctype html>" });
    if (path === "/vm.js")
      return route.fulfill({ contentType: "text/javascript", path: "node_modules/@ruby/wasm-wasi/dist/index.umd.js" });
    if (path.startsWith("/ruby/")) {
      const offset = Number(path.slice(6)) * size;
      return route.fulfill({ body: binary.subarray(offset, offset + size) });
    }
    if (/^\/[a-z_]+\.js$/.test(path))
      return route.fulfill({ contentType: "text/javascript", path: join(shim, basename(path)) });
    return route.abort();
  });
  await page.goto("https://ruwaco.invalid/");
  if (npm) await page.addScriptTag({ url: "/vm.js" });
  const files = JSON.parse(mounts).map(([guest, host]) => [guest, tree(host)]);
  const result = await page.evaluate(async ({ files, args, chunks, npm }) => {
    const { WASI, File, Directory, OpenFile, PreopenDirectory, ConsoleStdout } = await import("/index.js");
    function contents(entries) {
      return new Map(entries.map(([name, data]) => [name, typeof data === "string"
        ? new File(Uint8Array.fromBase64(data)) : new Directory(contents(data))]));
    }
    let output = "";
    const decoder = new TextDecoder();
    const stream = () => new ConsoleStdout(bytes => { output += decoder.decode(bytes, { stream: true }); });
    // Ruby realpath also needs every parent of each load path.
    const roots = new Map();
    for (const [path, entries] of files) {
      const parts = path.slice(1).split("/");
      const leaf = parts.pop();
      let parent = roots;
      for (const part of parts) {
        if (!parent.has(part)) parent.set(part, new Directory(new Map()));
        parent = parent.get(part).contents;
      }
      parent.set(leaf, new Directory(contents(entries)));
    }
    const wasi = new WASI(["ruby", ...args], [], [
      new OpenFile(new File([])), stream(), stream(),
      ...Array.from(roots, ([name, dir]) => new PreopenDirectory("/" + name, dir.contents)),
    ]);
    const parts = [];
    for (let i = 0; i < chunks; i++) parts.push(await (await fetch("/ruby/" + i)).arrayBuffer());
    const bytes = await new Blob(parts).arrayBuffer();
    if (npm) {
      // The npm module is a reactor. RubyVM supplies the JS imports and initializes Ruby.
      const { RubyVM } = globalThis["ruby-wasm-wasi"];
      // Pass the script and its arguments through ARGV, just as the CLI does.
      const script = args.findIndex(arg => !arg.startsWith("-"));
      const { vm } = await RubyVM.instantiateModule({
        module: await WebAssembly.compile(bytes), wasip1: wasi,
        args: ["ruby", ...args.slice(0, script), "-e_=0", "--", ...args.slice(script)],
      });
      const code = vm.eval(`
        begin
          load ARGV.shift
          0
        rescue SystemExit => error
          error.status
        ensure
          $stdout.flush
          $stderr.flush
        end
      `).toString();
      return { code: Number(code), output: output + decoder.decode() };
    }
    const { instance } = await WebAssembly.instantiate(bytes, {
      wasi_snapshot_preview1: wasi.wasiImport,
    });
    const code = wasi.start(instance);
    return { code, output: output + decoder.decode() };
  }, { files, args, chunks, npm });
  process.stdout.write(result.output);
  process.exitCode = result.code;
} finally {
  await browser.close();
}
