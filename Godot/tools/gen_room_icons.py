#!/usr/bin/env python3
"""Génère les 11 pictogrammes de salle originaux (blanc sur transparent, 128x128).

Ces sprites procéduraux remplacent les icônes APK des marquages au sol
(`world_rooms.gd`) et ne dépendent que de la bibliothèque standard Python.
Usage : python Godot/tools/gen_room_icons.py
"""
import math
import os
import re
import struct
import zlib

SIZE = 128
SS = 4
N = SIZE * SS
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "room_icons")


def clamp01(v):
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def sd_rrect(x, y, x0, y0, x1, y1, r):
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    hx = (x1 - x0) * 0.5 - r
    hy = (y1 - y0) * 0.5 - r
    dx = abs(x - cx) - hx
    dy = abs(y - cy) - hy
    return math.hypot(max(dx, 0.0), max(dy, 0.0)) + min(max(dx, dy), 0.0) - r


class RRect:
    def __init__(self, x0, y0, x1, y1, r=0.0):
        self.b = (x0, y0, x1, y1, r)

    def bounds(self):
        x0, y0, x1, y1, _ = self.b
        return x0, y0, x1, y1

    def contains(self, x, y):
        x0, y0, x1, y1, r = self.b
        return sd_rrect(x, y, x0, y0, x1, y1, r) <= 0.0


class Circle:
    def __init__(self, cx, cy, r):
        self.b = (cx, cy, r)

    def bounds(self):
        cx, cy, r = self.b
        return cx - r, cy - r, cx + r, cy + r

    def contains(self, x, y):
        cx, cy, r = self.b
        return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


class HalfCircleUp:
    def __init__(self, cx, cy, r):
        self.b = (cx, cy, r)

    def bounds(self):
        cx, cy, r = self.b
        return cx - r, cy - r, cx + r, cy

    def contains(self, x, y):
        cx, cy, r = self.b
        return y <= cy and (x - cx) ** 2 + (y - cy) ** 2 <= r * r


class Poly:
    def __init__(self, pts):
        self.pts = pts
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        self.bb = (min(xs), min(ys), max(xs), max(ys))

    def bounds(self):
        return self.bb

    def contains(self, x, y):
        inside = False
        pts = self.pts
        n = len(pts)
        j = n - 1
        for i in range(n):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi):
                inside = not inside
            j = i
        return inside


class Ring:
    def __init__(self, cx, cy, r_out, r_in):
        self.b = (cx, cy, r_out, r_in)

    def bounds(self):
        cx, cy, r, _ = self.b
        return cx - r, cy - r, cx + r, cy + r

    def contains(self, x, y):
        cx, cy, r_out, r_in = self.b
        d2 = (x - cx) ** 2 + (y - cy) ** 2
        return r_in * r_in <= d2 <= r_out * r_out


class Capsule:
    def __init__(self, x0, y0, x1, y1, r):
        self.b = (x0, y0, x1, y1, r)

    def bounds(self):
        x0, y0, x1, y1, r = self.b
        return min(x0, x1) - r, min(y0, y1) - r, max(x0, x1) + r, max(y0, y1) + r

    def contains(self, x, y):
        x0, y0, x1, y1, r = self.b
        dx = x1 - x0
        dy = y1 - y0
        l2 = dx * dx + dy * dy
        if l2 < 1e-9:
            return (x - x0) ** 2 + (y - y0) ** 2 <= r * r
        t = clamp01(((x - x0) * dx + (y - y0) * dy) / l2)
        px = x0 + dx * t
        py = y0 + dy * t
        return (x - px) ** 2 + (y - py) ** 2 <= r * r


def new_grid():
    return bytearray(N * N)


def draw(grid, shape, erase=False):
    x0, y0, x1, y1 = shape.bounds()
    ix0 = max(0, int(math.floor(x0 * SS)))
    iy0 = max(0, int(math.floor(y0 * SS)))
    ix1 = min(N - 1, int(math.ceil(x1 * SS)))
    iy1 = min(N - 1, int(math.ceil(y1 * SS)))
    val = 0 if erase else 1
    for py in range(iy0, iy1 + 1):
        y = (py + 0.5) / SS
        row = py * N
        for px in range(ix0, ix1 + 1):
            if grid[row + px] != val and shape.contains((px + 0.5) / SS, y):
                grid[row + px] = val


def png_chunk(tag, data):
    raw = tag + data
    return struct.pack(">I", len(data)) + raw + struct.pack(">I", zlib.crc32(raw) & 0xFFFFFFFF)


def save_png(path, grid):
    rows = bytearray()
    for y in range(SIZE):
        rows.append(0)
        for x in range(SIZE):
            total = 0
            for sy in range(SS):
                base = (y * SS + sy) * N + x * SS
                for sx in range(SS):
                    total += grid[base + sx]
            a = int(round(255.0 * total / (SS * SS)))
            rows.extend((255, 255, 255, a))
    ihdr = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr) + png_chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + png_chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def icon_ops(kind):
    ops = []
    fill = lambda s: ops.append((s, False))
    erase = lambda s: ops.append((s, True))
    if kind == "room_default":
        # Fauteuil d'attente vu de face.
        fill(RRect(34, 16, 94, 54, 11))
        fill(RRect(22, 54, 106, 77, 9))
        fill(RRect(15, 40, 28, 77, 6))
        fill(RRect(100, 40, 113, 77, 6))
        fill(RRect(29, 77, 41, 108, 4))
        fill(RRect(87, 77, 99, 108, 4))
        erase(RRect(44, 32, 84, 37, 2))
    elif kind == "room_workshop":
        # Marteau de l'atelier.
        fill(RRect(56, 32, 72, 108, 7))
        fill(RRect(28, 20, 100, 46, 7))
        erase(RRect(61, 40, 67, 47, 2))
        erase(Poly([(86, 20), (100, 20), (100, 34)]))
        fill(RRect(55, 98, 73, 108, 4))
    elif kind == "room_reception":
        # Cloche de comptoir d'accueil.
        fill(Circle(64, 34, 8))
        fill(RRect(60, 38, 68, 56, 3))
        fill(HalfCircleUp(64, 84, 36))
        fill(RRect(20, 84, 108, 98, 7))
        erase(RRect(36, 78, 45, 84, 2))
        erase(RRect(83, 78, 92, 84, 2))
    elif kind == "room_office":
        # Presse-papiers administratif.
        fill(RRect(28, 20, 100, 110, 11))
        erase(RRect(39, 34, 89, 98, 6))
        fill(RRect(48, 14, 80, 32, 6))
        erase(RRect(55, 20, 73, 24, 2))
        fill(RRect(48, 48, 80, 54, 3))
        fill(RRect(48, 64, 80, 70, 3))
        fill(RRect(48, 80, 70, 86, 3))
    elif kind == "room_break":
        # Mug de pause et vapeur.
        fill(Capsule(42, 16, 39, 37, 4))
        fill(Capsule(62, 13, 65, 36, 4))
        fill(Capsule(82, 16, 79, 37, 4))
        fill(RRect(22, 46, 78, 102, 13))
        erase(RRect(32, 56, 68, 92, 7))
        fill(Ring(84, 76, 19, 9))
        fill(RRect(20, 98, 84, 108, 5))
    elif kind == "room_lab":
        # Fiole Erlenmeyer avec liquide.
        fill(Poly([(48, 16), (80, 16), (80, 46), (104, 98), (24, 98), (48, 46)]))
        erase(Poly([(55, 26), (73, 26), (73, 50), (93, 88), (35, 88), (55, 50)]))
        fill(RRect(44, 10, 84, 22, 5))
        fill(Poly([(42, 70), (86, 70), (94, 90), (34, 90)]))
        erase(Circle(58, 80, 3))
        erase(Circle(72, 82, 2.5))
    elif kind == "room_premium_lab":
        # Baie de serveurs / laboratoire premium.
        fill(RRect(28, 14, 100, 112, 11))
        erase(RRect(39, 26, 89, 100, 6))
        fill(RRect(54, 40, 82, 47, 2))
        fill(RRect(54, 61, 82, 68, 2))
        fill(RRect(54, 82, 82, 89, 2))
        fill(Circle(47, 43, 3))
        fill(Circle(47, 64, 3))
        fill(Circle(47, 85, 3))
        fill(RRect(60, 7, 68, 16, 2))
    elif kind == "room_showroom":
        # Téléviseur / salle d'exposition.
        fill(RRect(14, 24, 114, 90, 11))
        erase(RRect(24, 34, 104, 80, 5))
        fill(Poly([(54, 45), (82, 57), (54, 69)]))
        fill(RRect(56, 90, 72, 102, 2))
        fill(RRect(38, 102, 90, 112, 5))
    elif kind == "room_storage":
        # Caisse de stockage.
        fill(RRect(20, 28, 108, 108, 9))
        erase(RRect(30, 38, 98, 98, 5))
        fill(RRect(59, 38, 69, 98, 2))
        fill(RRect(30, 63, 98, 73, 2))
    elif kind == "room_delivery":
        # Camion de livraison.
        fill(RRect(12, 36, 74, 82, 7))
        fill(Poly([(74, 50), (93, 50), (108, 67), (108, 82), (74, 82)]))
        erase(Poly([(80, 56), (91, 56), (99, 66), (80, 66)]))
        fill(Circle(36, 86, 15))
        erase(Circle(36, 86, 6))
        fill(Circle(88, 86, 15))
        erase(Circle(88, 86, 6))
        erase(RRect(66, 48, 69, 72, 1))
    elif kind == "room_parking":
        # Panneau de stationnement « P ».
        fill(RRect(16, 16, 112, 112, 17))
        erase(RRect(26, 26, 102, 102, 10))
        fill(RRect(48, 38, 60, 92, 4))
        fill(RRect(48, 38, 83, 70, 10))
        erase(RRect(60, 50, 71, 60, 3))
    else:
        raise ValueError(kind)
    return ops


def content_icon_kinds():
    """Clés canoniques lues dans GameContent.ROOM_ICON_KEYS (source unique)."""
    godot_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    content_path = os.path.join(godot_dir, "scripts", "content.gd")
    with open(content_path, "r", encoding="utf-8") as f:
        text = f.read()
    block = text.split("const ROOM_ICON_KEYS := {", 1)[1].split("}", 1)[0]
    kinds = sorted(set(re.findall(r':\s*"(room_[a-z_]+)"', block)))
    if "room_default" not in kinds:
        kinds.append("room_default")
    return kinds


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    kinds = content_icon_kinds()
    assert len(kinds) == 11, kinds
    for kind in kinds:
        grid = new_grid()
        for shape, is_erase in icon_ops(kind):
            draw(grid, shape, is_erase)
        path = os.path.join(OUT_DIR, kind + ".png")
        save_png(path, grid)
        print("écrit", path)


if __name__ == "__main__":
    main()
