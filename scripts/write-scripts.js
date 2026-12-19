// Zapisuje paczki JSON z export-scripts.luau jako pliki w src/.
//
//   node scripts/write-scripts.js [export/batch1.json ...]
//
// Bez argumentów bierze wszystkie export/*.json. Przed zapisem czyści src/,
// żeby skrypty usunięte w Studio zniknęły też z repo (git pokaże je jako usunięte).
// Nazwy plików: Script -> .server.luau, LocalScript -> .client.luau, ModuleScript -> .luau
const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const outDir = path.join(root, "src");
const exportDir = path.join(root, "export");
const extension = { Script: ".server.luau", LocalScript: ".client.luau", ModuleScript: ".luau" };

let files = process.argv.slice(2);
if (files.length === 0) {
  files = fs.readdirSync(exportDir)
    .filter((f) => f.endsWith(".json"))
    .map((f) => path.join(exportDir, f));
}
if (files.length === 0) {
  console.error("Brak paczek JSON (export/*.json).");
  process.exit(1);
}

const entries = files.flatMap((f) => JSON.parse(fs.readFileSync(f, "utf8")));
fs.rmSync(outDir, { recursive: true, force: true });

let bytes = 0;
for (const e of entries) {
  const name = e.path[e.path.length - 1] + extension[e.class];
  const target = path.join(outDir, ...e.path.slice(0, -1), name);
  if (fs.existsSync(target)) {
    throw new Error(`Dwa skrypty o tej samej ścieżce: ${target}`);
  }
  fs.mkdirSync(path.dirname(target), { recursive: true });
  fs.writeFileSync(target, e.source);
  bytes += Buffer.byteLength(e.source);
}
console.log(`${entries.length} skryptów, ${bytes} bajtów -> src/`);
