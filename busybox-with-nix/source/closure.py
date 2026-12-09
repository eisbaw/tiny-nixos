"""Write the runtime closure of one store path and its Nix registration from an installer .reginfo."""
import sys
reginfo, root, list_out, reg_out = sys.argv[1:]
lines = open(reginfo).read().split("\n")
blocks, i = {}, 0
while i < len(lines) and lines[i]:
    path, n = lines[i], int(lines[i + 4])
    blocks[path] = lines[i:i + 5 + n]
    i += 5 + n
seen, todo = set(), [root]
while todo:
    path = todo.pop()
    if path not in seen:
        seen.add(path)
        todo += blocks[path][5:]
order = [p for p in blocks if p in seen]  # .reginfo is already in dependency order
open(list_out, "w").write("".join(p + "\n" for p in order))
open(reg_out, "w").write("".join("\n".join(blocks[p]) + "\n" for p in order))
