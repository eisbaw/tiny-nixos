"""Write a Nix registration (nix-store --load-db format) for every top-level path in a projected store.

Hashes and sizes are computed from the projected (possibly pruned) contents, so
`nix-store --verify --check-contents` holds. References come from the original
closure registration, restricted to paths that are present.
"""
import hashlib, os, stat, struct, sys

store, closure_registration, out = sys.argv[1:]


def nar_hash(path):
    h, size = hashlib.sha256(), 0

    def write(data):
        nonlocal size
        h.update(data)
        size += len(data)

    def string(data):
        write(struct.pack("<Q", len(data)))
        write(data)
        write(b"\0" * (-len(data) % 8))

    def node(p):
        st = os.lstat(p)
        string(b"(")
        if stat.S_ISLNK(st.st_mode):
            for s in (b"type", b"symlink", b"target", os.readlink(p)):
                string(s)
        elif stat.S_ISDIR(st.st_mode):
            string(b"type"); string(b"directory")
            for name in sorted(os.listdir(p)):
                for s in (b"entry", b"(", b"name", name, b"node"):
                    string(s)
                node(os.path.join(p, name))
                string(b")")
        else:
            string(b"type"); string(b"regular")
            if st.st_mode & 0o100:
                string(b"executable"); string(b"")
            string(b"contents")
            write(struct.pack("<Q", st.st_size))
            with open(p, "rb") as f:
                for chunk in iter(lambda: f.read(1 << 20), b""):
                    write(chunk)
            write(b"\0" * (-st.st_size % 8))
        string(b")")

    string(b"nix-archive-1")
    node(path)
    return h.hexdigest(), size


lines = open(closure_registration).read().split("\n")
present = set(os.listdir(store))
blocks, i = [], 0
while i < len(lines) and lines[i]:
    path, n = lines[i], int(lines[i + 4])
    blocks.append((path, lines[i + 5:i + 5 + n]))
    i += 5 + n
known = {p for p, _ in blocks}
missing = present - {os.path.basename(p) for p in known}
if missing:
    sys.exit(f"store paths without closure registration: {sorted(missing)[:5]}")
with open(out, "w") as f:
    for path, refs in blocks:
        name = os.path.basename(path)
        if name not in present:
            continue
        digest, size = nar_hash(os.path.join(store, name).encode())
        refs = [r for r in refs if os.path.basename(r) in present]
        f.write("\n".join([path, digest, str(size), "", str(len(refs)), *refs]) + "\n")
