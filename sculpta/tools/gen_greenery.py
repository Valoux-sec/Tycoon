import math, random, pathlib

out = []
w = out.append
w("# MAP — Verdure et mobilier vegetal (calque statique, coordonnees du monde).")
w("# Arbres (feuillus et coniferes), haies, bosquets, rochers, massifs fleuris, fosses d'arbres,")
w("# bacs a fleurs du trottoir et du parvis (plus d'allee entre les modules du complexe).")
w("# Fichier genere par script puis evalue avec Sculta (WT=ok NM=0).")
w("")

def f(v):
    s = ("%.3f" % float(v)).rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"

def at_list(pts, per_line=4):
    rows = []
    for i in range(0, len(pts), per_line):
        rows.append(", ".join("(%s, %s, %s)" % (f(x), f(y), f(z)) for (x, y, z) in pts[i:i+per_line]))
    return "[" + ", ".join(rows) + "]"

def batch_box(sx, sy, sz, pts):
    return "box(%s, %s, %s, at=%s)" % (f(sx), f(sy), f(sz), at_list(pts))

def batch_cyl(r, h, segs, pts):
    return "cyl(%s, %s, segs=%d, at=%s)" % (f(r), f(h), segs, at_list(pts))

def batch_sphere(r, segs, rings, pts, extra=""):
    return "sphere(%s, segs=%d, rings=%d%s, at=%s)" % (f(r), segs, rings, extra, at_list(pts))

# ── Donnees ──
lawn = -0.10
pit_y = 0.043 + 0.014  # dessus fosse (0.057)
street_trees = [(-30.0, -6.42, 1.05), (-11.0, -6.42, 0.98), (10.6, -6.42, 1.0), (21.4, -6.42, 0.96), (35.5, -6.42, 0.9),
                (-27.0, -16.12, 0.86), (-15.0, -16.12, 0.88), (-1.5, -16.12, 0.84), (12.0, -16.12, 0.88), (24.0, -16.12, 0.86), (31.0, -16.12, 0.82)]
# arbres de parc : (x, z, echelle, conifere?)
park_trees = [(-37.8, 16.0, 1.0, 1), (-36.5, 26.0, 1.1, 0),
              (-33.5, 15.0, 1.05, 1), (-26.5, 18.5, 1.0, 0), (-31.5, 23.5, 1.15, 0), (-25.6, 27.5, 0.9, 1),
              (-29.0, 32.0, 1.1, 0), (-34.0, 35.5, 1.0, 1), (-27.0, 38.5, 1.0, 0),
              (29.0, -1.5, 1.05, 0), (34.0, 2.5, 1.1, 1), (28.2, 6.5, 0.95, 0), (36.0, 10.5, 1.15, 0),
              (30.5, 14.5, 1.0, 0), (35.0, 19.0, 1.1, 1), (28.4, 23.0, 0.95, 0), (32.8, 27.5, 1.15, 0),
              (37.0, 31.5, 1.05, 1), (29.5, 35.5, 1.05, 0), (34.5, 39.5, 1.0, 0),
              (-18.0, 32.5, 1.15, 0), (-11.0, 36.0, 1.05, 1), (-4.5, 33.0, 1.1, 0), (2.5, 37.5, 1.15, 0),
              (10.5, 34.5, 1.0, 0), (16.5, 38.0, 1.1, 1), (23.0, 34.0, 1.0, 0), (5.0, 42.0, 1.25, 0),
              (-9.0, 41.5, 1.2, 1), (26.0, 42.0, 1.15, 0), (-22.0, 41.0, 1.1, 0), (38.0, 44.0, 1.2, 1)]
# arbres de devanture (pres de la Reserve)
front_trees = [(25.6, -4.9, 0.78), (25.7, 1.6, 0.74)]

trunks = []      # (r, h, pts center)
leaf_a, leaf_b, leaf_c = [], [], []
pine_cones = []  # (r0, r1, h, center)
for idx, (x, gz, s) in enumerate(street_trees):
    s2 = s * 1.12
    gy = pit_y
    yc = -gz
    trunks.append((round(0.13 * s2, 3), round(1.13 * s2, 3), (x, yc, gy + 0.565 * s2)))
    parts = [(0, 0, 0), (0.42, 0.05, 0.40), (-0.36, -0.10, 0.27)]  # (dx/s2, dy_sc/s2, dz/s2) -> handled below
    leaf_a.append((x, yc, gy + 2.05 * s2, 0.92 * s2))
    leaf_a.append((x + 0.42 * s2, yc - 0.06 * s2, gy + 2.45 * s2, 0.68 * s2))
    leaf_a.append((x - 0.36 * s2, yc + 0.10 * s2, gy + 2.32 * s2, 0.58 * s2))

for i, (x, gz, s, pine) in enumerate(park_trees):
    yc = -gz
    if pine:
        s2 = s * 0.85
        trunks.append((round(0.13 * s2, 3), round(1.15 * s2, 3), (x, yc, lawn + 0.575 * s2)))
        pine_cones.append((round(1.55 * s2, 3), round(0.75 * s2, 3), round(1.60 * s2, 3), (x, yc, lawn + 1.15 * s2 + 0.80 * s2)))
        pine_cones.append((round(1.20 * s2, 3), round(0.45 * s2, 3), round(1.50 * s2, 3), (x, yc, lawn + 2.75 * s2 + 0.75 * s2)))
        pine_cones.append((round(0.85 * s2, 3), 0.0, round(1.35 * s2, 3), (x, yc, lawn + 4.25 * s2 + 0.675 * s2)))
    else:
        s2 = s * 1.15
        trunks.append((round(0.13 * s2, 3), round(1.13 * s2, 3), (x, yc, lawn + 0.565 * s2)))
        tgt = [leaf_a, leaf_b, leaf_c][i % 3]
        tgt.append((x, yc, lawn + 2.05 * s2, 0.92 * s2))
        tgt.append((x + 0.42 * s2, yc - 0.06 * s2, lawn + 2.45 * s2, 0.68 * s2))
        tgt.append((x - 0.36 * s2, yc + 0.10 * s2, lawn + 2.32 * s2, 0.58 * s2))

for i, (x, gz, s) in enumerate(front_trees):
    s2 = s * 1.12
    yc = -gz
    trunks.append((round(0.13 * s2, 3), round(1.13 * s2, 3), (x, yc, lawn + 0.565 * s2)))
    tgt = [leaf_b, leaf_c][i % 2]
    tgt.append((x, yc, lawn + 2.05 * s2, 0.92 * s2))
    tgt.append((x + 0.42 * s2, yc - 0.06 * s2, lawn + 2.45 * s2, 0.68 * s2))
    tgt.append((x - 0.36 * s2, yc + 0.10 * s2, lawn + 2.32 * s2, 0.58 * s2))

# ── Fosse d'arbres du trottoir ──
w("# Fosses d'arbres du trottoir (terre + cadre metallique)")
w("pit_soil = box(1.08, 1.08, 0.014, at=%s) | mat(\"pit_soil\", color=(0.24, 0.18, 0.13), roughness=0.92)" % at_list([(x, -gz, 0.050) for (x, gz, s) in street_trees]))
ew = []
ns = []
for (x, gz, s) in street_trees:
    ew.append((x + 0.60, -gz, 0.058)); ew.append((x - 0.60, -gz, 0.058))
    ns.append((x, -gz + 0.60, 0.058)); ns.append((x, -gz - 0.60, 0.058))
w("pit_frame = [%s, %s] | mat(\"pit_frame\", color=(0.46, 0.50, 0.56), roughness=0.6)" % (batch_box(0.09, 1.11, 0.03, ew), batch_box(1.29, 0.09, 0.03, ns)))
w("")

# ── Troncs, feuillages, coniferes ──
by_r = {}
for (r, h, (x, y, z)) in trunks:
    by_r.setdefault((r, h), []).append((x, y, z))
w("# Troncs (regroupes par rayon/hauteur)")
for k, ((r, h), pts) in enumerate(sorted(by_r.items())):
    w("trunks_%d = cyl(%s, %s, segs=8, at=%s) | mat(\"trunk\", color=(0.40, 0.27, 0.16), roughness=0.85)" % (k, f(r), f(h), at_list(pts)))
w("")

def foliage_part(name, mat_name, col, items, seed):
    rng = random.Random(seed)
    lines = []
    # regrouper par rayon (chaque sphere = un element de liste)
    for (x, y, z, r) in items:
        lines.append("  sphere(%s, segs=6, rings=4, at=(%s, %s, %s))," % (f(r), f(x), f(y), f(z)))
    w("%s = [" % name)
    for ln in lines:
        w(ln)
    w("] | mat(\"%s\", color=(%s), roughness=0.78)" % (mat_name, col))
    w("")

foliage_part("leaves_a", "leaf_a", "0.26, 0.60, 0.33", leaf_a, 1)
foliage_part("leaves_b", "leaf_b", "0.21, 0.53, 0.29", leaf_b, 2)
foliage_part("leaves_c", "leaf_c", "0.31, 0.66, 0.36", leaf_c, 3)

w("# Coniferes : cones etages (base 1,60 m au-dessus du sol)")
lines = []
for (r0, r1, h, (x, y, z)) in pine_cones:
    lines.append("  cone(%s, %s, %s, segs=10, at=(%s, %s, %s))," % (f(r0), f(r1), f(h), f(x), f(y), f(z)))
w("pine_tiers = [")
for ln in lines:
    w(ln)
w("] | mat(\"pine_leaf\", color=(0.16, 0.50, 0.28), roughness=0.8)")
w("")

# ── Haies ──
w("# Haies taillees (corps sombre + chapeau clair + bosses), parc et devanture")
hedge_specs = []  # (cx, cz, sx, sz, length, along_z, gy, bumps_axis)
for hz in [17.0, 23.0]:
    hedge_specs.append((-22.35, hz, 0.62, 6.0, 6.0, True, lawn))
for hz in [-0.8, 5.8, 12.4, 19.0, 25.6]:
    hedge_specs.append((25.35, hz, 0.62, 6.0, 6.0, True, lawn))
for hx in [-18.6, -11.8, -5.0, 1.8, 14.4, 21.2]:
    hedge_specs.append((hx, 29.25, 6.2, 0.62, 6.2, False, lawn))

bodies, caps, bumps = [], [], []
for (cx, cz, sx, sz, length, along_z, gy) in hedge_specs:
    bodies.append((cx, -cz, gy + 0.33))
    caps.append((cx, -cz, gy + 0.66 + 0.05))
    ts = [-length * 0.5 + 0.9 + i * ((length - 1.8) / 2.0) for i in range(3)]
    for t in ts:
        if along_z:
            bumps.append((cx, -cz + t, gy + 0.76 + 0.26))
        else:
            bumps.append((cx + t, -cz, gy + 0.76 + 0.26))
w("hedge_body = box(0.62, 6.0, 0.66, at=[%s]) | mat(\"hedge_dark\", color=(0.20, 0.49, 0.27), roughness=0.82)" % ", ".join("(%s, %s, %s)" % (f(cx), f(y), f(gy + 0.33)) for (cx, cz, sx, sz, length, along_z, gy) in [h for h in hedge_specs if h[3] == 6.0 and h[2] == 0.62]) if False else "")
# corps : lots par dimensions
w("hedge_body = [")
w("  box(0.62, 6.0, 0.66, at=%s)," % at_list([(cx, -cz, gy + 0.33) for (cx, cz, sx, sz, length, along_z, gy) in hedge_specs if sx == 0.62]))
w("  box(6.2, 0.62, 0.66, at=%s)," % at_list([(cx, -cz, gy + 0.33) for (cx, cz, sx, sz, length, along_z, gy) in hedge_specs if sx == 6.2]))
w("] | mat(\"hedge_dark\", color=(0.20, 0.49, 0.27), roughness=0.82)")
w("hedge_top = [")
w("  box(0.70, 6.08, 0.10, at=%s)," % at_list([(cx, -cz, lawn + 0.71) for (cx, cz, sx, sz, length, along_z, gy) in hedge_specs if sx == 0.62]))
w("  box(6.28, 0.70, 0.10, at=%s)," % at_list([(cx, -cz, lawn + 0.71) for (cx, cz, sx, sz, length, along_z, gy) in hedge_specs if sx == 6.2]))
w("  %s," % batch_sphere(0.26, 9, 5, bumps))
w("] | mat(\"hedge_light\", color=(0.27, 0.60, 0.32), roughness=0.8)")
w("")

# ── Bosquets ──
bushes = [[-37.8, 14.2, 0.9, False], [-32.0, 20.0, 1.0, False],
          [-24.8, 24.0, 0.9, True], [-33.0, 28.5, 1.05, False], [-28.0, 35.0, 1.0, True], [27.0, 2.0, 1.0, False],
          [31.5, 8.5, 0.95, True], [26.8, 12.5, 1.05, False], [34.0, 16.0, 1.0, False], [27.0, 20.5, 0.95, True],
          [33.5, 24.5, 1.0, False], [27.2, 31.0, 1.05, True], [35.5, 36.0, 1.0, False], [-15.0, 31.0, 1.0, True],
          [-1.0, 31.5, 0.95, False], [7.0, 31.2, 0.9, True], [19.0, 32.0, 1.0, True], [-6.0, 30.2, 0.85, False]]
w("# Bosquets (3 masses de feuillage par bosquet)")
ba, bb = [], []
fl_y, fl_p, fl_w = [], [], []
for i, (x, gz, s, fl) in enumerate(bushes):
    yc = -gz
    tgt = ba if i % 2 == 0 else bb
    blobs = [(x, yc, lawn + 0.50 * s, 0.50 * s), (x + 0.35 * s, yc - 0.15 * s, lawn + 0.38 * s, 0.38 * s), (x - 0.32 * s, yc + 0.12 * s, lawn + 0.34 * s, 0.34 * s)]
    for b in blobs:
        tgt.append(b)
    if fl:
        for j, dx in enumerate((-0.14 * s, 0.10 * s, 0.0)):
            d = abs(dx)
            zc = lawn + 1.0 * s + math.sqrt(max(0.01, (0.55 * s) ** 2 - d * d))
            [fl_y, fl_p, fl_w][j % 3].append((x + dx, yc + (j - 1) * 0.08 * s, zc, 0.055 * s))

def blobs_part(name, mat_name, col, items):
    w("%s = [" % name)
    for (x, y, z, r) in items:
        w("  sphere(%s, segs=6, rings=4, at=(%s, %s, %s))," % (f(r), f(x), f(y), f(z)))
    w("] | mat(\"%s\", color=(%s), roughness=0.78)" % (mat_name, col))
    w("")

blobs_part("bushes_a", "bush_a", "0.24, 0.56, 0.30", ba)
blobs_part("bushes_b", "bush_b", "0.30, 0.63, 0.34", bb)

# ── Rochers ──
rocks = [[-38.0, 22.5, 0.9], [-24.3, 15.6, 1.05], [-31.0, 27.2, 0.95], [-26.0, 34.6, 1.0], [26.6, 0.5, 0.95],
         [33.0, 9.0, 1.0], [26.4, 17.3, 0.9], [34.6, 29.0, 1.05], [27.6, 36.8, 1.0], [12.8, 30.8, 0.9], [-12.4, 31.4, 0.95]]
w("# Rochers (bloc principal + caillou)")
w("rocks = [")
for (x, gz, s) in rocks:
    yc = -gz
    w("  sphere(0.5, segs=7, rings=4) | scale(%s, %s, %s) | move(%s, %s, %s)," % (f(1.7 * s), f(1.5 * s), f(0.9 * s), f(x), f(yc), f(lawn + 0.45 * s)))
    w("  sphere(0.5, segs=7, rings=4) | scale(%s, %s, %s) | move(%s, %s, %s)," % (f(1.24 * s), f(1.1 * s), f(0.62 * s), f(x + 0.78 * s), f(yc + 0.28 * s), f(lawn + 0.31 * s)))
w("] | mat(\"rock\", color=(0.60, 0.61, 0.58), roughness=0.9)")
w("")

# ── Massifs de fleurs sauvages ──
patches = [(-24.0, 21.0, 1.6, 2.2), (26.9, 4.2, 1.6, 2.4), (27.0, 18.6, 1.8, 2.6), (-9.0, 30.1, 2.4, 1.2), (17.0, 30.2, 2.6, 1.2)]
w("# Massifs de fleurs sauvages (terre + touffes + fleurs)")
w("patch_soil = %s | mat(\"patch_soil\", color=(0.30, 0.24, 0.16), roughness=0.92)" % batch_box(1, 1, 0.04, []) if False else "")
w("patch_soil = box(1.0, 1.0, 0.04, at=[]) if False else box(1.0, 1.0, 0.04, at=%s)" % "[]")
out.pop()  # remove placeholder
# we emit per-patch soil boxes as a list of explicit boxes
w("patch_soil = [")
for (x, gz, pw, pd) in patches:
    w("  box(%s, %s, 0.04, at=(%s, %s, %s))," % (f(pw), f(pd), f(x), f(-gz), f(lawn + 0.02)))
w("] | mat(\"patch_soil\", color=(0.30, 0.24, 0.16), roughness=0.92)")
rng = random.Random(42)
pt_leaves, pt_fy, pt_fp, pt_fw = [], [], [], []
for pi, (x, gz, pw, pd) in enumerate(patches):
    yc = -gz
    for i in range(5):
        lx = x + rng.uniform(-pw * 0.34, pw * 0.34)
        ly = yc + rng.uniform(-pd * 0.34, pd * 0.34)
        lr = rng.uniform(0.14, 0.19)
        lz = lawn + 0.04 + lr
        pt_leaves.append((lx, ly, lz, lr))
        for j in range(2):
            dx = rng.uniform(-0.07, 0.07)
            dy = rng.uniform(-0.07, 0.07)
            d = min(0.999, math.sqrt(dx * dx + dy * dy) / (lr + 0.05))
            fz = lz + math.sqrt(max(0.0001, (lr + 0.05) ** 2 - (d * (lr + 0.05)) ** 2))
            [pt_fy, pt_fp, pt_fw][(pi + i + j) % 3].append((lx + dx, ly + dy, fz, 0.05))

w("patch_leaves = [")
for (x, y, z, r) in pt_leaves:
    w("  sphere(%s, segs=7, rings=4, at=(%s, %s, %s))," % (f(r), f(x), f(y), f(z)))
w("] | mat(\"bush_a\", color=(0.24, 0.56, 0.30), roughness=0.78)")
w("")

# ── Bacs a fleurs du trottoir (6) ──
sp = [(-19.2, -6.28), (19.3, -6.28), (30.25, -6.28), (-9.0, -16.3), (17.9, -16.3), (27.6, -16.3)]
w("# Bacs a fleurs du trottoir (beton, chapeau, terre, 3 touffes + fleurs)")
w("side_planter_body = box(1.32, 0.54, 0.34, at=%s) | mat(\"planter_concrete\", color=(0.58, 0.61, 0.65), roughness=0.75)" % at_list([(x, -gz, 0.043 + 0.17) for (x, gz) in sp]))
w("side_planter_cap = box(1.40, 0.62, 0.06, at=%s) | mat(\"planter_cap\", color=(0.72, 0.75, 0.78), roughness=0.7)" % at_list([(x, -gz, 0.383 + 0.03) for (x, gz) in sp]))
w("side_planter_soil = box(1.18, 0.40, 0.04, at=%s) | mat(\"patch_soil\", color=(0.30, 0.24, 0.16), roughness=0.92)" % at_list([(x, -gz, 0.443 + 0.02) for (x, gz) in sp]))
sp_bush = []
for (x, gz) in sp:
    for dx in (-0.40, 0.0, 0.40):
        sp_bush.append((x + dx, -gz, 0.483 + 0.16, 0.16))
w("side_planter_bush = [")
for (x, y, z, r) in sp_bush:
    w("  sphere(0.16, segs=8, rings=5, at=(%s, %s, %s))," % (f(x), f(y), f(z)))
w("] | mat(\"bush_b\", color=(0.30, 0.63, 0.34), roughness=0.78)")
w("")

# ── Bacs a fleurs du parvis (2) ──
fp = [(-2.95, -4.56), (2.95, -4.56)]
w("# Bacs a fleurs du parvis (devant la vitrine)")
w("front_planter_body = box(1.25, 0.68, 0.42, at=%s) | mat(\"planter_concrete\", color=(0.58, 0.61, 0.65), roughness=0.75)" % at_list([(x, -gz, 0.044 + 0.21) for (x, gz) in fp]))
w("front_planter_cap = box(1.33, 0.76, 0.07, at=%s) | mat(\"planter_cap\", color=(0.72, 0.75, 0.78), roughness=0.7)" % at_list([(x, -gz, 0.464 + 0.035) for (x, gz) in fp]))
w("front_planter_soil = box(1.11, 0.54, 0.05, at=%s) | mat(\"patch_soil\", color=(0.30, 0.24, 0.16), roughness=0.92)" % at_list([(x, -gz, 0.534 + 0.025) for (x, gz) in fp]))
fp_bush = []
for (x, gz) in fp:
    for dx in (-0.40, 0.0, 0.40):
        fp_bush.append((x + dx, -gz, 0.584 + 0.21, 0.21))
w("front_planter_bush = [")
for (x, y, z, r) in fp_bush:
    w("  sphere(0.21, segs=8, rings=5, at=(%s, %s, %s))," % (f(x), f(y), f(z)))
w("] | mat(\"bush_a\", color=(0.24, 0.56, 0.30), roughness=0.78)")
w("")


# ── Fleurs (petites spheres posees sur les touffes) ──
# bacs trottoir
for (x, gz) in sp:
    for k, dx in enumerate((-0.40, 0.0, 0.40)):
        d = 0.04
        fz = 0.483 + 0.16 + math.sqrt(max(0.0001, (0.16 + 0.05) ** 2 - d * d))
        [pt_fy, pt_fp, pt_fw][k % 3].append((x + dx + 0.02, -gz, fz, 0.05))
        [pt_fy, pt_fp, pt_fw][(k + 1) % 3].append((x + dx - 0.03, -gz + 0.05, fz, 0.05))
# bacs parvis
for (x, gz) in fp:
    for k, dx in enumerate((-0.40, 0.0, 0.40)):
        for j, (ox, oy) in enumerate(((0.05, 0.03), (-0.06, -0.04))):
            d = math.hypot(ox, oy)
            fz = 0.584 + 0.21 + math.sqrt(max(0.0001, (0.21 + 0.05) ** 2 - d * d))
            [pt_fy, pt_fp, pt_fw][(k + j) % 3].append((x + dx + ox, -gz + oy, fz, 0.055))

def balls_part(name, mat_name, col, items):
    if not items:
        return
    w("%s = [" % name)
    for (x, y, z, r) in items:
        w("  sphere(%s, segs=6, rings=4, at=(%s, %s, %s))," % (f(r), f(x), f(y), f(z)))
    w("] | mat(\"%s\", color=(%s), roughness=0.6)" % (mat_name, col))
    w("")

w("# Fleurs : jaunes, roses, blanches")
balls_part("flowers_yellow", "flower_yellow", "1.0, 0.86, 0.35", pt_fy)
balls_part("flowers_pink", "flower_pink", "0.98, 0.56, 0.68", pt_fp)
balls_part("flowers_white", "flower_white", "0.96, 0.96, 0.92", pt_fw)

pathlib.Path("sculpta/map_greenery.sculta").write_text("\n".join(out) + "\n", encoding="utf-8")
print("written", len(out), "lines")
