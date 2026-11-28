"""Writes .gz copies of the web build's big files (wasm, pck, js) for the server."""
import gzip
from pathlib import Path
import shutil

root = Path(__file__).resolve().parent.parent
web = root / "build" / "web"
# The wallet bridge loads the same locked Solana library as the server.
vendor = web / "vendor"
vendor.mkdir(exist_ok=True)
shutil.copyfile(root / "server/node_modules/@solana/web3.js/lib/index.iife.min.js",
                vendor / "solana-web3.iife.min.js")
for f in web.rglob("*"):
    if f.suffix in (".wasm", ".pck", ".js", ".html") and not f.name.endswith(".gz"):
        data = f.read_bytes()
        out = gzip.compress(data, compresslevel=9, mtime=0)
        # Beside the file, where the server looks for it (packs/ and stream/ are nested).
        f.with_name(f.name + ".gz").write_bytes(out)
        print(f"{f.relative_to(web)}: {len(data) / 1e6:.1f} MB -> {len(out) / 1e6:.1f} MB")
