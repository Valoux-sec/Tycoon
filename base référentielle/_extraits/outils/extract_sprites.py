import sys, os, re, collections
from PIL import Image, ImageDraw
import UnityPy

src = sys.argv[1]
outdir = sys.argv[2]
pattern = sys.argv[3] if len(sys.argv) > 3 else ".*"
max_side = int(sys.argv[4]) if len(sys.argv) > 4 else 256
os.makedirs(outdir, exist_ok=True)
rx = re.compile(pattern, re.I)

env = UnityPy.load(src)
items = []
for obj in env.objects:
    if obj.type.name != "Sprite":
        continue
    try:
        d = obj.read()
        name = str(getattr(d, "m_Name", "") or "")
        if not name or not rx.search(name):
            continue
        im = d.image
        if im is None:
            continue
        im = im.convert("RGBA")
        if im.size[0] < 8 or im.size[1] < 8:
            continue
        # ignore empty/transparent sprites
        if im.getbbox() is None:
            continue
        items.append((name, im))
    except Exception:
        continue

seen = set()
uniq = []
for n, im in items:
    key = (n, im.size)
    if key in seen:
        continue
    seen.add(key)
    safe = re.sub(r"[^A-Za-z0-9_.-]+", "_", n)[:60]
    im.save(os.path.join(outdir, safe + ".png"))
    uniq.append((n, im))

print("extracted", len(uniq), "to", outdir)
names = [n for n, _ in uniq]
for n in sorted(names)[:120]:
    print(" ", n)
if uniq:
    cols = 6
    cell = max_side
    show = uniq[:60]
    rows = (len(show) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * (cell + 18)), (30, 34, 42, 255))
    draw = ImageDraw.Draw(sheet)
    for i, (n, im) in enumerate(show):
        t = im.copy()
        t.thumbnail((cell - 8, cell - 8))
        x = (i % cols) * cell + (cell - t.size[0]) // 2
        y = (i // cols) * (cell + 18) + (cell - t.size[1]) // 2
        sheet.alpha_composite(t, (x, y))
        draw.text(((i % cols) * cell + 4, (i // cols) * (cell + 18) + cell + 1), n[:36], fill=(235, 240, 250, 255))
    sheet.save(os.path.join(outdir, "_contact.png"))
    print("contact:", sheet.size)
