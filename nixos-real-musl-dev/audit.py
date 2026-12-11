"""Read-only glibc gate for initial systems, initrds and ALL valid guest store paths.

Source-only glibc headers are data, not an executable SDK. Static ELF checks include
runtime signatures; package/compiler provenance must additionally be verified by the
host. GNU dynamic/static ELF and interpreter-script controls must fail this gate.
"""
import argparse
import gzip
import json
import lzma
import os
from pathlib import Path
import re
import stat
import subprocess
import tempfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument("--closure", help="audit a recursive system/package closure, including its initrd")
p.add_argument("--store", action="store_true", help="audit every currently valid store path, not just runtime roots")
p.add_argument("--paths", nargs="*", default=[], help="additional files/directories, including negative controls")
p.add_argument("--readelf", default="readelf")
a = p.parse_args()
if not (a.closure or a.store or a.paths):
    p.error("select --closure, --store or --paths")
info = {}
paths = set(a.paths)
if a.closure:
    info = json.loads(subprocess.check_output([
        "nix", "--extra-experimental-features", "nix-command", "path-info", "--json-format", "1", "--json", "--recursive", a.closure], text=True))
    paths.update(info)
if a.store:
    # StorePathsCommand's --all calls queryAllValidPaths, including unrooted build inputs.
    # nix-store --query has no --all flag; GC's live set would miss these paths.
    valid = json.loads(subprocess.check_output([
        "nix", "--extra-experimental-features", "nix-command", "path-info", "--all", "--json-format", "1", "--json"], text=True))
    paths.update(valid)
    info.update(valid)
errors, statics = [], []
counts = {"elf": 0, "initrd_elf": 0, "scripts": 0, "paths": len(paths)}
seen = set()


def inspect(path, label=None, initrd=False, source=False):
    label = label or str(path)
    if label in seen:
        return
    seen.add(label)
    with open(path, "rb") as f:
        head = f.read(256)
    if head.startswith(b"\x7fELF"):
        counts["initrd_elf" if initrd else "elf"] += 1
        text = subprocess.check_output([a.readelf, "--file-header", "--program-headers", "--dynamic", "--version-info", str(path)],
                                       text=True, stderr=subprocess.STDOUT)
        reasons = []
        if "GLIBC_" in text:
            reasons.append("GLIBC symbol version")
        if re.search(r"Requesting program interpreter: [^\]]*(ld-linux|glibc)", text):
            reasons.append("GNU interpreter")
        if (re.search(r"Type:\s+(EXEC|DYN)\b", text)
                and "Requesting program interpreter:" not in text and "(NEEDED)" not in text):
            statics.append(label)
            body = Path(path).read_bytes()
            if b"Fatal glibc error:" in body or b"GNU C Library (GNU libc)" in body:
                reasons.append("static glibc runtime signature")
        if reasons:
            errors.append({"path": label, "reasons": reasons})
    elif head.startswith(b"#!"):
        counts["scripts"] += 1
        interpreter = head.splitlines()[0][2:].strip().split()[0].decode("utf-8", "surrogateescape")
        if "glibc" in interpreter or "ld-linux" in interpreter:
            errors.append({"path": label, "reasons": ["GNU interpreter shebang"]})
        elif interpreter.startswith("/nix/store/") and Path(interpreter).is_file():
            inspect(Path(interpreter), "interpreter:" + interpreter)


for name in sorted(paths):
    root = Path(name)
    if not root.exists():
        raise RuntimeError("cannot audit absent path: " + name)
    if root.suffix == ".drv":
        continue  # expressions are not executable outputs
    source = root.name.endswith("-source")
    if re.match(r"^[0-9a-z]{32}-glibc(?:-|$)", root.name) and not source:
        errors.append({"path": name, "reasons": ["GNU libc/SDK store path"]})
    if root.is_file():
        inspect(root, source=source)
    else:
        for base, dirs, files in os.walk(root, followlinks=False):
            for name in files:
                f = Path(base) / name
                if stat.S_ISREG(f.lstat().st_mode):
                    inspect(f, source=source)


if a.closure and (Path(a.closure) / "initrd").exists():
    data = (Path(a.closure) / "initrd").resolve().read_bytes()
    with tempfile.TemporaryDirectory(prefix="musl-dev-initrd-") as tmp:
        elf = Path(tmp) / "object"
        while data:
            if data.startswith(b"\xfd7zXZ\x00"):
                data = lzma.decompress(data)
            elif data.startswith(b"\x1f\x8b"):
                data = gzip.decompress(data)
            elif data[:6] in (b"070701", b"070702"):
                pos = 0
                while data[pos:pos+6] in (b"070701", b"070702"):
                    header = data[pos:pos+110]
                    if len(header) != 110:
                        raise ValueError("truncated CPIO header")
                    fields = [int(header[6+i*8:14+i*8], 16) for i in range(13)]
                    mode, size, namesize = fields[1], fields[6], fields[11]
                    start = pos + 110
                    name = data[start:start+namesize-1].decode("utf-8", "surrogateescape")
                    start = (start + namesize + 3) // 4 * 4
                    end = start + size
                    if end > len(data):
                        raise ValueError("truncated CPIO payload")
                    pos = (end + 3) // 4 * 4
                    if name == "TRAILER!!!":
                        break
                    if re.search(r"/nix/store/[0-9a-z]{32}-glibc(?:-|/)", "/" + name):
                        errors.append({"path": "initrd:" + name, "reasons": ["GNU initrd path"]})
                    if stat.S_ISREG(mode) and data[start:start+4] == b"\x7fELF":
                        elf.write_bytes(data[start:end])
                        inspect(elf, "initrd:" + name, initrd=True)
                data = data[pos:].lstrip(b"\0")
            elif not data.strip(b"\0"):
                break
            else:
                raise ValueError("unsupported initrd section; cannot certify it")
            if len(data) > 512 * 1024**2:
                raise ValueError("initrd exceeds audit bound")

print(json.dumps({"glibc_free": not errors, "counts": counts,
                  "nar_bytes": sum(i["narSize"] for i in info.values()),
                  "static_elf_provenance_required": statics, "errors": errors}, indent=2))
raise SystemExit(1 if errors else 0)
