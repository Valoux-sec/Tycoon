import sys, collections
import UnityPy

src = sys.argv[1]
min_w = int(sys.argv[2]) if len(sys.argv) > 2 else 0
env = UnityPy.load(src)
rows = []
for obj in env.objects:
    if obj.type.name != "Sprite":
        continue
    try:
        d = obj.read()
        name = str(getattr(d, "m_Name", "") or "")
        r = getattr(d, "m_Rect", None)
        w = int(getattr(r, "width", 0)) if r else 0
        h = int(getattr(r, "height", 0)) if r else 0
        if w >= min_w and h >= min_w:
            rows.append((name, w, h))
    except Exception:
        pass
rows.sort()
print("sprites:", len(rows))
for n, w, h in rows[:4000]:
    print(f"{w:4d}x{h:<4d} {n}")
