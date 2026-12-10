"""Add the files the Nix CLI and daemon load at run time to a projected store.

Copies the CLI output and the sandbox shell whole, plus every shared library
that ldd resolves for their ELF files (with symlink chains), plus glibc's
nss_files and nss_dns modules, which Nix loads with dlopen. Other files of
those library packages are left out.
"""
from pathlib import Path
import re, shutil, subprocess, sys

store = Path("/nix/store")
out = Path(sys.argv[1])
whole = [Path(p) for p in sys.argv[2:]]


def copy(path):
    dest = out / path.relative_to(store)
    if not (dest.exists() or dest.is_symlink()):
        dest.parent.mkdir(parents=True, exist_ok=True)
        if path.is_symlink():
            dest.symlink_to(path.readlink())
        elif path.is_dir():
            shutil.copytree(path, dest, symlinks=True)
        else:
            shutil.copy2(path, dest)
    # Follow symlinks even when the link already exists: a projected store may
    # contain a library symlink whose target was pruned.
    if path.is_symlink():
        target = path.parent / path.readlink()
        copy(target.resolve())
        if target.is_symlink():
            copy(target)


def is_elf(path):
    with path.open("rb") as f:
        return f.read(4) == b"\x7fELF"


for root in whole:
    copy(root)
    for f in root.rglob("*"):
        if f.is_file() and not f.is_symlink() and is_elf(f):
            try:
                deps = subprocess.check_output(["ldd", f], text=True)
            except subprocess.CalledProcessError:
                continue  # static binary
            for dep in re.findall(r"/nix/store/[^\s)]+", deps):
                copy(Path(dep))
                if Path(dep).name == "libc.so.6":
                    for nss in ("libnss_files.so.2", "libnss_dns.so.2"):
                        if (Path(dep).parent / nss).exists():
                            copy(Path(dep).parent / nss)
