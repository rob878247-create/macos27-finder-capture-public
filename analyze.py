import os, sys, statistics
from PIL import Image

root = sys.argv[1]
rows = []
for dirpath, _, files in os.walk(root):
    for f in sorted(files):
        if not f.lower().endswith((".png", ".jpg", ".jpeg")):
            continue
        p = os.path.join(dirpath, f)
        try:
            im = Image.open(p).convert("RGB")
        except Exception as e:
            rows.append((os.path.relpath(p, root), "ERR", str(e)))
            continue
        w, h = im.size
        thumb = im.resize((48, 48))
        vals = [sum(px) / 3.0 for px in thumb.getdata()]
        mean = sum(vals) / len(vals)
        std = statistics.pstdev(vals)
        flag = ""
        if mean < 6:
            flag = "BLACK"
        elif std < 2.5:
            flag = "FLAT"
        rows.append((os.path.relpath(p, root), f"{w}x{h}", f"mean={mean:.1f} std={std:.1f} {flag}"))

for r in rows:
    print("\t".join(str(x) for x in r))

print(f"\nTotal images: {sum(1 for r in rows if r[1] != 'ERR')}")
print(f"Black: {sum(1 for r in rows if 'BLACK' in r[-1])}")
print(f"Flat: {sum(1 for r in rows if 'FLAT' in r[-1])}")
