"""Install relinked modules and retain a diagnostic for the NSS boot probe."""
from pathlib import Path
import shutil, subprocess, sys
store, plugins, getent = map(Path, sys.argv[1:])
full, = store.glob('*-systemd-260.5')
for src in sorted(plugins.iterdir()):
    if src.name == 'pam_systemd.so':
        dst=full/'lib/security'/src.name
    elif src.name.startswith('libnss_'):
        dst=full/'lib'/src.name
    else:
        continue
    dst.unlink()
    shutil.copyfile(src,dst)
    subprocess.run(['strip','--strip-section-headers',dst],check=True)
    dst.chmod(0o555)
    print(src.name,dst.stat().st_size)
dst=store/getent.resolve().relative_to('/nix/store')
dst.parent.mkdir(parents=True,exist_ok=True)
dst.unlink(missing_ok=True)
shutil.copy2(getent.resolve(),dst)
