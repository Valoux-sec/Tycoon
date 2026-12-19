import sys, os, collections
import UnityPy

src = sys.argv[1]
limit = int(sys.argv[2]) if len(sys.argv) > 2 else 40
print("loading", src)
env = UnityPy.load(src)
counts = collections.Counter()
items = []
for obj in env.objects:
    t = obj.type.name
    counts[t] += 1
    if t in ("Texture2D", "Sprite"):
        try:
            data = obj.read()
            name = str(getattr(data, "m_Name", "") or getattr(data, "name", ""))
            items.append((t, name, obj.path_id))
        except Exception as e:
            counts["ERR_" + t] += 1
print("objects:", len(env.objects))
for k, v in counts.most_common(25):
    print(f"  {k}: {v}")
print("texture/sprite names sample:")
for t, name, pid in sorted(items, key=lambda x: x[1])[:limit]:
    print(f"  {t:9s} {name[:60]} ({pid})")
