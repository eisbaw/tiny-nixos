"""Print the uncompressed layer size of a single-layer archive written by oci.py and the
regular-file bytes inside it (hard-linked data counted once), as `key value` lines.

usage: layer-size.py ARCHIVE.tar
"""
import io, json, sys, tarfile

with tarfile.open(sys.argv[1]) as archive:
    (image,) = json.load(archive.extractfile("manifest.json"))
    (layer_name,) = image["Layers"]
    layer = archive.extractfile(layer_name).read()
with tarfile.open(fileobj=io.BytesIO(layer)) as tar:
    file_bytes = sum(m.size for m in tar.getmembers() if m.isreg())
print(f"layer-file-bytes {file_bytes}")
print(f"layer-tar {len(layer)}")
