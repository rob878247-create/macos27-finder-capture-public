import os, sys
from PIL import Image, ImageOps, ImageDraw

root = sys.argv[1]
out = sys.argv[2]
files = []
for dirpath, _, names in os.walk(root):
    for n in sorted(names):
        if n.lower().endswith((".png", ".jpg", ".jpeg")) and "_full" not in n:
            files.append(os.path.join(dirpath, n))
files.sort()

cols = 4
thumb_w, thumb_h = 420, 300
rows = (len(files) + cols - 1) // cols
sheet = Image.new("RGB", (cols * thumb_w, rows * (thumb_h + 22)), "white")
draw = ImageDraw.Draw(sheet)
for i, p in enumerate(files):
    try:
        im = Image.open(p).convert("RGB")
    except Exception:
        continue
    im = ImageOps.contain(im, (thumb_w - 8, thumb_h - 8))
    x = (i % cols) * thumb_w + 4
    y = (i // cols) * (thumb_h + 22) + 4
    sheet.paste(im, (x, y))
    label = os.path.relpath(p, root)[:70]
    draw.text((x, y + thumb_h - 4), label, fill="black")
sheet.save(out, quality=85)
print(f"{len(files)} images -> {out} {sheet.size}")
