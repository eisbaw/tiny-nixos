"""Reconstruct the projected store from the tested file manifest."""
import gzip
import json
import os
import shutil
import stat
from pathlib import Path

root = Path("out/store")
root.mkdir(parents=True)
with gzip.open("store-manifest.json.gz", "rt") as stream:
    entries = json.load(stream)
for name, kind, value in entries:
    path = root / name
    if kind == "d":
        path.mkdir()
    elif kind == "l":
        path.symlink_to(value)
    else:
        source = Path("vm-hwdb.bin") if kind == "h" else Path("/nix/store") / name
        shutil.copyfile(source, path)
        path.chmod(value)
