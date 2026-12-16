"""Consolidate same-release systemd files in a private deployment tree."""
import argparse, os, shutil, subprocess
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('store',type=Path);p.add_argument('--strip',action='store_true')
args=p.parse_args()
full,=args.store.glob('*-systemd-260.5')
for pkg in sorted(args.store.glob('*-systemd-minimal*260.5')):
    for src in pkg.rglob('*'):
        if src.is_symlink() or not src.is_file(): continue
        dest=full/src.relative_to(pkg)
        if not dest.is_file() or dest.is_symlink(): continue
        with src.open('rb') as f:
            if f.read(4)!=b'\x7fELF': continue
        src.unlink()
        src.symlink_to(os.path.relpath(dest,src.parent))
        print('shared',pkg.name[33:],src.relative_to(pkg))
if args.strip:
    for pkg in args.store.glob('*-systemd*260.5'):
        for elf in pkg.rglob('*'):
            if elf.is_symlink() or not elf.is_file():continue
            with elf.open('rb') as f:
                if f.read(4)!=b'\x7fELF':continue
            mode=elf.stat().st_mode
            elf.chmod(mode|0o200)
            subprocess.run(['strip','--strip-section-headers',elf],check=True)
            elf.chmod(mode)
