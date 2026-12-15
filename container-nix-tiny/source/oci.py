"""Write a single-layer container image archive from a root filesystem directory.

The archive is both an OCI image layout (oci-layout, index.json, blobs/sha256/*) and a
`docker save` archive (manifest.json pointing at the same blobs), the format Docker >= 25
writes, so `podman load`, `docker load` and `skopeo copy oci-archive:` all accept it.

Determinism: entries are sorted, mtime 0, uid/gid 0 with empty user/group names, and the
JSON is canonical (sorted keys, no whitespace). Hard links in the rootfs stay hard links.

usage: oci.py ROOTFS CONFIG_JSON REF_NAME OUT_TAR
  CONFIG_JSON is the image config without `rootfs` (filled in here from the layer).
"""
import hashlib, io, json, os, stat, sys, tarfile

LAYER_BYTES_MAX = 256 << 20  # the whole layer is held in memory; nix-tiny's is ~15 MiB

rootfs, config_path, ref_name, out_path = sys.argv[1:]


def canonical(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":")).encode()


def entry(name, kind, mode, size=0, linkname=""):
    info = tarfile.TarInfo(name)
    info.type, info.mode, info.size, info.linkname = kind, mode, size, linkname
    info.uid = info.gid = info.mtime = 0
    info.uname = info.gname = ""
    return info


def walk_sorted(top):
    """Yield paths relative to top, parents before children, siblings in byte order."""
    for name in sorted(os.listdir(top)):
        path = os.path.join(top, name)
        yield name
        if stat.S_ISDIR(os.lstat(path).st_mode):
            for child in walk_sorted(path):
                yield name + "/" + child


def layer_tar(top):
    buffer, first_link = io.BytesIO(), {}
    with tarfile.open(fileobj=buffer, mode="w", format=tarfile.PAX_FORMAT) as tar:
        for name in walk_sorted(top):
            path = os.path.join(top, name)
            st = os.lstat(path)
            mode = stat.S_IMODE(st.st_mode)
            if stat.S_ISDIR(st.st_mode):
                tar.addfile(entry(name, tarfile.DIRTYPE, mode))
            elif stat.S_ISLNK(st.st_mode):
                tar.addfile(entry(name, tarfile.SYMTYPE, 0o777, linkname=os.readlink(path)))
            elif stat.S_ISREG(st.st_mode):
                key = (st.st_dev, st.st_ino)
                if st.st_nlink > 1 and key in first_link:
                    tar.addfile(entry(name, tarfile.LNKTYPE, mode, linkname=first_link[key]))
                    continue
                first_link[key] = name
                with open(path, "rb") as f:
                    tar.addfile(entry(name, tarfile.REGTYPE, mode, size=st.st_size), f)
            else:
                sys.exit(f"oci.py: unsupported file type in rootfs: {name} ({stat.filemode(st.st_mode)})")
            assert buffer.tell() <= LAYER_BYTES_MAX, f"layer exceeds {LAYER_BYTES_MAX} bytes"
    return buffer.getvalue()


def descriptor(media_type, blob):
    return {"mediaType": media_type, "digest": "sha256:" + hashlib.sha256(blob).hexdigest(), "size": len(blob)}


def blob_path(desc):
    return "blobs/sha256/" + desc["digest"].removeprefix("sha256:")


layer = layer_tar(rootfs)
config = json.load(open(config_path))
assert "rootfs" not in config, "CONFIG_JSON must not set rootfs"
config["rootfs"] = {"type": "layers", "diff_ids": ["sha256:" + hashlib.sha256(layer).hexdigest()]}
config_blob = canonical(config)

layer_desc = descriptor("application/vnd.oci.image.layer.v1.tar", layer)
config_desc = descriptor("application/vnd.oci.image.config.v1+json", config_blob)
manifest_blob = canonical({
    "schemaVersion": 2,
    "mediaType": "application/vnd.oci.image.manifest.v1+json",
    "config": config_desc,
    "layers": [layer_desc],
})
manifest_desc = descriptor("application/vnd.oci.image.manifest.v1+json", manifest_blob)
manifest_desc["annotations"] = {
    "io.containerd.image.name": ref_name,
    "org.opencontainers.image.ref.name": ref_name.rsplit(":", 1)[1],
}
files = {
    "oci-layout": canonical({"imageLayoutVersion": "1.0.0"}),
    "index.json": canonical({
        "schemaVersion": 2,
        "mediaType": "application/vnd.oci.image.index.v1+json",
        "manifests": [manifest_desc],
    }),
    "manifest.json": canonical([{
        "Config": blob_path(config_desc),
        "RepoTags": [ref_name],
        "Layers": [blob_path(layer_desc)],
    }]),
    blob_path(layer_desc): layer,
    blob_path(config_desc): config_blob,
    blob_path(manifest_desc): manifest_blob,
}
assert len(files) == 6, "blob digest collision"
with tarfile.open(out_path, mode="w", format=tarfile.PAX_FORMAT) as tar:
    for directory in ("blobs", "blobs/sha256"):
        tar.addfile(entry(directory, tarfile.DIRTYPE, 0o755))
    for name in sorted(files):
        tar.addfile(entry(name, tarfile.REGTYPE, 0o444, size=len(files[name])), io.BytesIO(files[name]))
