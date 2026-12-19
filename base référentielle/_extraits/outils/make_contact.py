import sys, os, io
from PIL import Image, ImageDraw
import UnityPy

src = sys.argv[1]
outdir = sys.argv[2]
max_n = int(sys.argv[3]) if len(sys.argv) > 3 else 40
min_size = int(sys.argv[4]) if len(sys.argv) > 4 else 128
os.makedirs(outdir, exist_ok=True)
env = UnityPy.load(src)
thumbs = []
seen = set()
for obj in env.objects:
    if obj.type.name != "Texture2D":
        continue
    try:
        data = obj.read()
        name = str(data.m_Name or "")
        if not name or name in seen:
            continue
        im = data.image
        if im is None:
            continue
        w, h = im.size
        if max(w, h) < min_size:
            continue
        if w > 2048 or h > 2048:
            im.thumbnail((512, 512))
        seen.add(name)
        thumbs.append((name, im.convert("RGBA"), obj.path_id))
    except Exception as e:
        continue
print("textures kept:", len(thumbs))
# sort by area, keep biggest + sample
thumbs.sort(key=lambda x: x[1].size[0] * x[1].size[1], reverse=True)
print("top textures:")
for n, im, pid in thumbs[:25]:
    print(f"  {im.size[0]}x{im.size[1]} {n[:70]}")
thumbs = thumbs[:max_n]
cols = 5
cell = 240
rows = (len(thumbs) + cols - 1) // cols
sheet = Image.new("RGBA", (cols * cell, max(1, rows) * (cell + 20)), (32, 36, 44, 255))
draw = ImageDraw.Draw(sheet)
for i, (n, im, pid) in enumerate(thumbs):
    t = im.copy()
    t.thumbnail((cell - 8, cell - 8))
    x = (i % cols) * cell + (cell - t.size[0]) // 2
    y = (i // cols) * (cell + 20) + (cell - t.size[1]) // 2
    sheet.alpha_composite(t, (x, y))
    draw.text(((i % cols) * cell + 4, (i // cols) * (cell + 20) + cell + 2), n[:34], fill=(235, 240, 250, 255))
sheet.save(os.path.join(outdir, "contact.png"))
print("saved", os.path.join(outdir, "contact.png"), sheet.size)
