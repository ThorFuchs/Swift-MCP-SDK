// SPDX-License-Identifier: Apache-2.0
import { readFile } from "node:fs/promises";
import { WASI } from "node:wasi";
import { resolve, dirname } from "node:path";
const file = resolve(process.argv[2]);
const mode = process.argv[3] ?? "positive";
if (!["positive", "missing-resources", "imports"].includes(mode)) throw new Error("invalid mode");
const module = await WebAssembly.compile(await readFile(file));
if (mode === "imports") {
    const imports = WebAssembly.Module.imports(module);
    if (!imports.length || imports.some(x => x.module !== "wasi_snapshot_preview1"))
        throw new Error("unexpected WASI imports");
    console.log(JSON.stringify({imports, exports: WebAssembly.Module.exports(module)}));
} else {
    const wasi = new WASI({
        version: "preview1", args: [file, mode], env: {},
        preopens: mode === "positive" ? {[dirname(file)]: dirname(file)} : {},
        returnOnExit: true
    });
    const instance = await WebAssembly.instantiate(module, wasi.getImportObject());
    process.exitCode = wasi.start(instance);
}
