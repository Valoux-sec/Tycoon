"""Extrait les assets des APK de reference vers des formats utilisables par Godot.

Usage (depuis la racine du projet) :
    python "base référentielle/_extraits/outils/extract_apk_assets.py" prison \
        --apk "base référentielle/prison-empire-tycoon-mod_4.6.1-an1.com.apk" \
        --out "Godot/assets/apk/prison_empire"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" lumber \
        --apk "base référentielle/Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk" \
        --out "Godot/assets/apk/lumber_inc"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" hotel \
        --src "base référentielle/_decompilation/hotel-empire-tycoon_4.4.0_APKPure.xapk" \
        --out "Godot/assets/apk/hotel_empire_tycoon"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" idlepolice \
        --src "base référentielle/_decompilation/idle-police-tycoon_1.3_APKPure.xapk" \
        --out "Godot/assets/apk/idle_police_tycoon"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" policechief \
        --src "base référentielle/_decompilation/police-chief_0.1.259_APKPure.xapk" \
        --out "Godot/assets/apk/police_chief"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" empiretv \
        --apk "base référentielle/empire-tv-tycoon_1.3_APTOIDE.apk" \
        --out "Godot/assets/apk/empire_tv_tycoon"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" tvempire \
        --src "base référentielle/_decompilation/tv-empire-tycoon_1.29_APKPure.xapk" \
        --out "Godot/assets/apk/tv_empire_tycoon"

Les jeux hotel, idlepolice, policechief et tvempire lisent directement les dossiers deja
decompiles par decompiler_apks_reference.py (data.unity3d / datapack.unity3d ou bundles
.bytes) ; empiretv relit l'APK (Unity Mono 5.5, donnees ecretees en fichiers .split) :
    hotel        hotel-empire-tycoon_4.4.0_APKPure.xapk (apktool + apktool_UnityDataAssetPack)
    idlepolice   idle-police-tycoon_1.3_APKPure.xapk (data.unity3d uniquement)
    policechief  police-chief_0.1.259_APKPure.xapk (assets/Bundles/Android, 3186 bundles .bytes)
    tvempire     tv-empire-tycoon_1.29_APKPure.xapk (data.unity3d uniquement)
    empiretv     empire-tv-tycoon_1.3_APTOIDE.apk (assets/bin/Data, Unity Mono 5.5.0f3)

Sorties :
    ui/sprites/*.png     sprites d'interface (PNG RGBA, recadres par Unity, 1 px acceptes)
    textures/*.png       textures completes (atlases, fonds, illustrations, timelines 1 px)
    ui/text/*.xml|json|txt  TextAssets (localisations, atlas de polices, configs)
    ui/hierarchy.json    arbre des Canvas / RectTransform (interfaces)
    models/*.glb         maillages 3D (glTF binaire, 1 primitive par materiau, texture du jeu)
    manifest.json        inventaire detaille + liste des assets ignores en echec

Les modeles sont convertis depuis les Mesh Unity (UnityPy) en GLB : positions,
normales, UV, couleurs de sommets, triangles regroupes par materiau, materiaux et
atlas. Les images du jeu restent la propriete de leurs auteurs ; ces fichiers servent
au prototype local du port Godot.
"""
from __future__ import annotations

import argparse
import gc
import json
import os
import re
import shutil
import struct
import tempfile
import time
import zipfile

from PIL import Image
import UnityPy
from UnityPy.helpers.MeshHelper import MeshHandler

DEFAULT_PRISON_ATLAS = "mt_prison_unlit"
DEFAULT_HOTEL_MATERIAL = "hotelempire_mat"
DEFAULT_IDLEPOLICE_MATERIAL = "mt_police_interior"
DEFAULT_POLICECHIEF_MATERIAL = "DefaultMaterial"
DEFAULT_EMPIRE_TV_MATERIAL = "lightMaterial"
DEFAULT_TV_EMPIRE_MATERIAL = "tv_resources_atlas_interior"
RESERVED = {"CON", "PRN", "AUX", "NUL", *(f"COM{i}" for i in range(1, 10)), *(f"LPT{i}" for i in range(1, 10))}


def log(*args):
    print(*args, flush=True)


def sanitize(name: str, fallback: str = "asset", max_len: int = 110) -> str:
    stem = (name or "").strip()
    stem = re.sub(r"[^A-Za-z0-9_.-]+", "_", stem)
    stem = re.sub(r"_+", "_", stem).strip("._-")
    if not stem:
        stem = fallback
    if len(stem) > max_len:
        stem = stem[:max_len].rstrip("._-")
    if stem.upper() in RESERVED:
        stem = "_" + stem
    return stem


class Namer:
    def __init__(self, directory: str, ext: str):
        self.directory = directory
        self.ext = ext
        self.used = set()
        os.makedirs(directory, exist_ok=True)
        for existing in os.listdir(directory):
            self.used.add(os.path.splitext(existing)[0].lower())

    def make(self, name: str, hint: str | int = "") -> str:
        stem = sanitize(name, fallback=str(hint) if hint != "" else "asset")
        candidate = stem
        if candidate.lower() in self.used:
            suffix = sanitize(str(hint), fallback="x") if hint != "" else "alt"
            candidate = f"{stem}__{suffix}"
            n = 2
            while candidate.lower() in self.used:
                candidate = f"{stem}__{suffix}_{n}"
                n += 1
        self.used.add(candidate.lower())
        return candidate + self.ext


def save_image(img: Image.Image, path: str) -> int:
    if img.mode not in ("RGB", "RGBA"):
        img = img.convert("RGBA")
    img.save(path, format="PNG", optimize=False)
    return os.path.getsize(path)


def read_material_fields(m):
    """Lit la couleur _Color/_BaseColor et la texture _MainTex/_BaseMap d'un Material."""
    color = [1.0, 1.0, 1.0, 1.0]
    tex = None
    try:
        for k, c in m.m_SavedProperties.m_Colors:
            if k in ("_Color", "_BaseColor"):
                color = [float(c.r), float(c.g), float(c.b), float(c.a)]
                break
    except Exception:
        pass
    try:
        for preferred in ("_MainTex", "_BaseMap"):
            found = False
            for k, v in m.m_SavedProperties.m_TexEnvs:
                if k == preferred and v.m_Texture and v.m_Texture.path_id:
                    try:
                        tex = str(v.m_Texture.read().m_Name)
                        found = True
                    except Exception:
                        pass
                    break
            if found:
                break
    except Exception:
        pass
    return color, tex


def resolve_material(ptr, cache: dict):
    """Retourne (nom, couleur RGBA, texture principale) pour un PPtr de Material."""
    try:
        key = (ptr.path_id, getattr(ptr, "file_id", 0), id(ptr.assetsfile) if ptr.assetsfile else 0)
    except Exception:
        key = None
    if key is not None and key in cache:
        return cache[key]
    out = None
    try:
        m = ptr.read()
        color, tex = read_material_fields(m)
        out = (str(m.m_Name or "material"), color, tex)
    except Exception:
        out = None
    if key is not None:
        cache[key] = out
    return out


def make_glb(mesh_obj, material_names, materials_meta, texture_files, default_material):
    """Construit un GLB (glTF 2.0 binaire) pour un Mesh Unity."""
    d = mesh_obj.read()
    name = str(d.m_Name or f"mesh_{mesh_obj.path_id}")
    h = MeshHandler(d)
    h.process()
    verts = h.m_Vertices or []
    if not verts:
        return None, None
    normals = h.m_Normals or []
    uvs = h.m_UV0 or []
    colors = h.m_Colors or []
    try:
        sub_tris = h.get_triangles()
    except Exception:
        return None, None

    blob = bytearray()
    views = []

    def add_view(data: bytes, target=None):
        while len(blob) % 4:
            blob.append(0)
        off = len(blob)
        blob.extend(data)
        view = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        views.append(view)
        return len(views) - 1

    pos = b"".join(struct.pack("<3f", -p[0], p[1], p[2]) for p in verts)
    pview = add_view(pos, 34962)
    accessors = [{
        "bufferView": pview, "componentType": 5126, "count": len(verts), "type": "VEC3",
        "min": [min(-p[0] for p in verts), min(p[1] for p in verts), min(p[2] for p in verts)],
        "max": [max(-p[0] for p in verts), max(p[1] for p in verts), max(p[2] for p in verts)],
    }]
    attrs = {"POSITION": 0}
    if len(normals) == len(verts):
        nview = add_view(b"".join(struct.pack("<3f", -n[0], n[1], n[2]) for n in normals), 34962)
        accessors.append({"bufferView": nview, "componentType": 5126, "count": len(verts), "type": "VEC3"})
        attrs["NORMAL"] = len(accessors) - 1
    if len(uvs) == len(verts):
        # Unity : origine UV en bas ; glTF : origine en haut.
        uview = add_view(b"".join(struct.pack("<2f", uv[0], 1.0 - uv[1]) for uv in uvs), 34962)
        accessors.append({"bufferView": uview, "componentType": 5126, "count": len(verts), "type": "VEC2"})
        attrs["TEXCOORD_0"] = len(accessors) - 1
    if len(colors) == len(verts):
        cview = add_view(b"".join(struct.pack("<4f", c[0], c[1], c[2], c[3]) for c in colors), 34962)
        accessors.append({"bufferView": cview, "componentType": 5126, "count": len(verts), "type": "VEC4"})
        attrs["COLOR_0"] = len(accessors) - 1

    gl_mats = []
    gl_images = []
    mat_index = {}
    used_materials = []

    def get_material(mat_name: str) -> int:
        meta = materials_meta.get(mat_name)
        if meta is None:
            meta = materials_meta.get(default_material) or {"color": [1, 1, 1, 1], "texture": None}
            mat_name = default_material
        color = meta.get("color", [1, 1, 1, 1])
        tex_name = meta.get("texture")
        tex_file = texture_files.get(tex_name) if tex_name else None
        cache_key = (mat_name, tex_file, tuple(round(x, 4) for x in color))
        if cache_key in mat_index:
            return mat_index[cache_key]
        mi = len(gl_mats)
        pmr = {"baseColorFactor": [round(x, 5) for x in color], "metallicFactor": 0.0, "roughnessFactor": 0.9}
        if tex_file:
            gl_images.append({"uri": f"../textures/{tex_file}"})
            pmr["baseColorTexture"] = {"index": len(gl_images) - 1}
        material = {
            "name": mat_name,
            "pbrMetallicRoughness": pmr,
            "doubleSided": True,
            "extensions": {"KHR_materials_unlit": {}},
        }
        if color[3] < 0.999:
            material["alphaMode"] = "BLEND"
        gl_mats.append(material)
        mat_index[cache_key] = mi
        used_materials.append(mat_name)
        return mi

    # Regroupe les triangles par materiau : une seule primitive par materiau, afin
    # de rester sous la limite Godot de surfaces par maillage (MAX_MESH_SURFACES).
    groups = {}
    vcount = len(verts)
    for si, tris in enumerate(sub_tris):
        if not tris:
            continue
        mname = material_names[si] if si < len(material_names) and material_names[si] else None
        if not mname:
            mname = material_names[0] if material_names else default_material
        mname = mname or default_material
        bucket = groups.setdefault(mname, [])
        for tri in tris:
            if len(tri) != 3:
                continue
            a, b, c = tri
            if a < vcount and b < vcount and c < vcount:
                bucket.extend((c, b, a))
    all_indices = []
    group_ranges = []
    for mname, vals in groups.items():
        if not vals:
            continue
        start = len(all_indices)
        all_indices.extend(vals)
        group_ranges.append((start, len(vals), mname))
    if not all_indices:
        return None, None
    use16 = len(verts) <= 65535
    if use16:
        ib = struct.pack("<%dH" % len(all_indices), *all_indices)
        ctype = 5123
        width = 2
    else:
        ib = struct.pack("<%dI" % len(all_indices), *all_indices)
        ctype = 5125
        width = 4
    iview = add_view(ib, 34963)
    prims = []
    for start, count, mname in group_ranges:
        accessors.append({
            "bufferView": iview, "byteOffset": start * width,
            "componentType": ctype, "count": count, "type": "SCALAR",
        })
        prims.append({"attributes": dict(attrs), "indices": len(accessors) - 1, "material": get_material(mname)})

    gltf = {
        "asset": {"version": "2.0", "generator": "Tycoon APK extractor (UnityPy 1.25.4)"},
        "extensionsUsed": ["KHR_materials_unlit"],
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{"name": name, "primitives": prims}],
        "materials": gl_mats,
        "textures": [{"source": i, "sampler": 0} for i in range(len(gl_images))],
        "images": gl_images,
        "samplers": [{"magFilter": 9728, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(blob)}],
    }
    js = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(js) % 4:
        js += b" "
    while len(blob) % 4:
        blob.append(0)
    total = 12 + 8 + len(js) + 8 + len(blob)
    out = struct.pack("<3I", 0x46546C67, 2, total)
    out += struct.pack("<2I", len(js), 0x4E4F534A) + js
    out += struct.pack("<2I", len(blob), 0x004E4942) + bytes(blob)
    info = {
        "vertices": len(verts),
        "triangles": len(all_indices) // 3,
        "submeshes": len(prims),
        "source_submeshes": len(sub_tris),
        "materials": list(dict.fromkeys(used_materials)),
        "texture": texture_files.get((materials_meta.get(material_names[0], {}) or {}).get("texture")) if material_names else None,
        "bytes": len(out),
    }
    return out, info


def sprite_image_legacy(d):
    """Recadre un Sprite Unity 5.x (maillage tight illisible par UnityPy) depuis sa texture et textureRect."""
    rd = getattr(d, "m_RD", None)
    if rd is None:
        return None
    ref = getattr(rd, "texture", None)
    if ref is None:
        return None
    tex = ref.deref() if hasattr(ref, "deref") else ref
    if tex is None:
        return None
    if hasattr(tex, "read"):
        tex = tex.read()
    img = tex.image
    if img is None:
        return None
    rect = getattr(rd, "textureRect", None)
    if rect is None or rect.width < 1 or rect.height < 1:
        return img
    w, h = img.size
    x0 = max(0, min(w, int(round(rect.x))))
    x1 = max(0, min(w, int(round(rect.x + rect.width))))
    y0 = max(0, min(h, int(round(h - (rect.y + rect.height)))))
    y1 = max(0, min(h, int(round(h - rect.y))))
    if x1 <= x0 or y1 <= y0:
        return img
    return img.crop((x0, y0, x1, y1))


def extract_env(env, out_dir, sprites_all=None, textures_all=None, texts_all=None, skipped=None,
                tex_source="", extract_models=False, materials=None, mesh_mats=None,
                default_material=DEFAULT_PRISON_ATLAS):
    """Extrait sprites, textures, TextAssets et (option) modeles d'un environnement UnityPy."""
    os.makedirs(out_dir, exist_ok=True)
    sprites_dir = os.path.join(out_dir, "ui", "sprites")
    textures_dir = os.path.join(out_dir, "textures")
    texts_dir = os.path.join(out_dir, "ui", "text")
    models_dir = os.path.join(out_dir, "models")
    sprite_namer = Namer(sprites_dir, ".png")
    tex_namer = Namer(textures_dir, ".png")
    text_namer = Namer(texts_dir, "")
    model_namer = Namer(models_dir, ".glb") if extract_models else None
    skipped = skipped if skipped is not None else []

    # --- sprites d'interface ---
    sprite_rows = []
    for obj in env.objects:
        if obj.type.name != "Sprite":
            continue
        name = ""
        try:
            d = obj.read()
            name = str(getattr(d, "m_Name", "") or "")
            try:
                im = d.image
            except Exception:
                im = sprite_image_legacy(d)
                if im is None:
                    raise
            if im is None:
                skipped.append({"kind": "sprite", "source": tex_source, "name": name, "path_id": obj.path_id, "reason": "image vide"})
                continue
            if im.size[0] < 1 or im.size[1] < 1 or im.getbbox() is None:
                skipped.append({"kind": "sprite", "source": tex_source, "name": name, "path_id": obj.path_id, "reason": "transparent ou 0 px"})
                continue
            fname = sprite_namer.make(name, hint=f"s{obj.path_id}")
            path = os.path.join(sprites_dir, fname)
            size = save_image(im, path)
            sprite_rows.append({
                "name": name, "file": f"ui/sprites/{fname}", "source": tex_source,
                "width": im.size[0], "height": im.size[1], "bytes": size,
            })
        except Exception as exc:
            skipped.append({"kind": "sprite", "source": tex_source, "name": name, "path_id": obj.path_id,
                            "reason": f"{type(exc).__name__}: {exc}"})
    log(f"  [{tex_source}] sprites UI : {len(sprite_rows)}")
    if sprites_all is not None:
        sprites_all.extend(sprite_rows)

    # --- textures completes (1 px accepte) ---
    texture_rows = []
    local_texture_files = {}
    for obj in env.objects:
        if obj.type.name != "Texture2D":
            continue
        raw_name = ""
        try:
            d = obj.read()
            raw_name = str(getattr(d, "m_Name", "") or "")
            w = int(getattr(d, "m_Width", 0) or 0)
            h = int(getattr(d, "m_Height", 0) or 0)
            if w < 1 or h < 1:
                skipped.append({"kind": "texture", "source": tex_source, "name": raw_name, "path_id": obj.path_id,
                                "reason": f"texture {w}x{h} (placeholder runtime sans pixels)"})
                continue
            im = d.image
            if im is None:
                skipped.append({"kind": "texture", "source": tex_source, "name": raw_name, "path_id": obj.path_id, "reason": "image illisible"})
                continue
            if im.size[0] < 1 or im.size[1] < 1:
                skipped.append({"kind": "texture", "source": tex_source, "name": raw_name, "path_id": obj.path_id, "reason": "0 px"})
                continue
            fname = tex_namer.make(raw_name, hint=tex_source)
            path = os.path.join(textures_dir, fname)
            size = save_image(im, path)
            row = {
                "name": raw_name, "file": f"textures/{fname}", "source": tex_source,
                "width": im.size[0], "height": im.size[1], "bytes": size,
            }
            texture_rows.append(row)
            if textures_all is not None:
                textures_all.append(row)
            # Pour les materiaux : la texture du datapack/APK de base gagne sur un doublon UI.
            local_texture_files.setdefault(raw_name, (fname, tex_source))
        except Exception as exc:
            skipped.append({"kind": "texture", "source": tex_source, "name": raw_name, "path_id": obj.path_id,
                            "reason": f"{type(exc).__name__}: {exc}"})
    log(f"  [{tex_source}] textures : {len(texture_rows)}")
    texture_files = {name: val[0] for name, val in local_texture_files.items()}

    # --- TextAssets (localisations, atlas de polices, configs) ---
    text_rows = []
    for obj in env.objects:
        if obj.type.name != "TextAsset":
            continue
        tname = ""
        try:
            d = obj.read()
            tname = str(getattr(d, "m_Name", "") or "")
            data = d.m_Script
            if isinstance(data, (bytes, bytearray)):
                raw = bytes(data)
            else:
                # UnityPy decode avec surrogateescape : remplace les octets non UTF-8.
                raw = str(data).encode("utf-8", errors="replace")
            stripped = raw.lstrip()
            if stripped.startswith(b"<?xml") or stripped.startswith(b"<"):
                ext = ".xml"
            elif stripped.startswith(b"{") or stripped.startswith(b"["):
                ext = ".json"
            else:
                ext = ".txt"
            fname = text_namer.make(tname, hint=f"t{obj.path_id}") + ext
            with open(os.path.join(texts_dir, fname), "wb") as fh:
                fh.write(raw)
            row = {"name": tname, "file": f"ui/text/{fname}", "source": tex_source,
                   "bytes": len(raw), "format": ext[1:]}
            text_rows.append(row)
            if texts_all is not None:
                texts_all.append(row)
        except Exception as exc:
            skipped.append({"kind": "text", "source": tex_source, "name": tname, "path_id": obj.path_id,
                            "reason": f"{type(exc).__name__}: {exc}"})
    log(f"  [{tex_source}] TextAssets : {len(text_rows)}")

    # --- modeles 3D ---
    model_rows = []
    if extract_models and model_namer is not None:
        t0 = time.time()
        materials = materials or {}
        mesh_mats = mesh_mats or {}
        matched = 0
        failed = 0
        for obj in env.objects:
            if obj.type.name != "Mesh":
                continue
            raw_name = ""
            try:
                d0 = obj.read()
                raw_name = str(getattr(d0, "m_Name", "") or "")
                key = (obj.assets_file.name if obj.assets_file else "", obj.path_id)
                exact_mats = mesh_mats.get(key) or []
                mats = exact_mats if exact_mats else [default_material]
                if exact_mats:
                    matched += 1
                glb, info = make_glb(obj, mats, materials, texture_files, default_material)
                if glb is None:
                    failed += 1
                    skipped.append({"kind": "model", "source": tex_source, "name": raw_name, "path_id": obj.path_id, "reason": "geometrie vide"})
                    continue
                fname = model_namer.make(raw_name, hint=obj.path_id)
                with open(os.path.join(models_dir, fname), "wb") as fh:
                    fh.write(glb)
                row = {"name": raw_name, "file": f"models/{fname}", "source": tex_source, "bytes": len(glb)}
                row.update(info)
                row["renderer_mapped"] = bool(exact_mats)
                model_rows.append(row)
            except Exception as exc:
                failed += 1
                skipped.append({"kind": "model", "source": tex_source, "name": raw_name, "path_id": obj.path_id,
                                "reason": f"{type(exc).__name__}: {exc}"})
        log(f"  [{tex_source}] modeles GLB : {len(model_rows)} (materiaux via renderer {matched}, echecs {failed}, {time.time() - t0:.1f}s)")
    return {"sprites": sprite_rows, "textures": texture_rows, "models": model_rows, "texts": text_rows}


def collect_materials(env):
    """Indexe les materiaux : nom -> {color, texture}."""
    meta = {}
    for obj in env.objects:
        if obj.type.name != "Material":
            continue
        try:
            m = obj.read()
            name = str(m.m_Name or "material")
        except Exception:
            continue
        if name in meta:
            continue
        color, tex = read_material_fields(m)
        meta[name] = {"color": color, "texture": tex}
    return meta


def collect_mesh_materials(env, quiet=False):
    """Mesh (fichier, path_id) -> noms des materiaux (MeshRenderer ou SkinnedMeshRenderer)."""
    by_key = {}
    cache = {}
    renderers = 0
    mapped = 0
    for obj in env.objects:
        t = obj.type.name
        if t not in ("MeshRenderer", "SkinnedMeshRenderer"):
            continue
        renderers += 1
        try:
            d = obj.read()
            mesh_ptr = None
            if t == "SkinnedMeshRenderer":
                mesh_ptr = d.m_Mesh
            else:
                go = d.m_GameObject.read()
                mf = None
                for c in go.m_Component:
                    if c.component.type == 33:  # MeshFilter
                        mf = c.component.read()
                        break
                if mf is not None:
                    mesh_ptr = mf.m_Mesh
            if mesh_ptr is None or not mesh_ptr.path_id:
                continue
            names = []
            for ptr in d.m_Materials:
                if not ptr or not ptr.path_id:
                    continue
                info = resolve_material(ptr, cache)
                if info and info[0]:
                    names.append(info[0])
            if not names:
                continue
            # Cle du maillage cible (resout les references entre bundles/fichiers).
            try:
                target = mesh_ptr.deref()
                key = (target.assets_file.name if target.assets_file else "", target.path_id)
            except Exception:
                key = (mesh_ptr.assetsfile.name if mesh_ptr.assetsfile else "", mesh_ptr.path_id)
            by_key.setdefault(key, names)
            mapped += 1
        except Exception:
            continue
    if not quiet:
        log(f"  renderers : {renderers}, mappes : {mapped}, maillages index : {len(by_key)}")
    return by_key


def build_ui_hierarchy(env, out_dir: str, compact: bool = False, append: bool = False) -> dict:
    """Exporte l'arbre des Canvas/RectTransform dans ui/hierarchy.json (reference UI)."""
    rects = sum(1 for o in env.objects if o.type.name == "RectTransform")

    def type_name(ptr):
        t = getattr(ptr, "type", None)
        name = getattr(t, "name", None)
        return name or str(t).split(".")[-1]

    def vec2(v, default=(0.0, 0.0)):
        try:
            return [round(float(v.x), 4), round(float(v.y), 4)]
        except Exception:
            return [default[0], default[1]]

    def walk_go(go_ptr, depth: int, seen: set, counter: list):
        if depth > 40 or not go_ptr or not go_ptr.path_id:
            return None
        fname = go_ptr.assetsfile.name if getattr(go_ptr, "assetsfile", None) else ""
        key = (fname, go_ptr.path_id)
        if key in seen:
            return None
        seen.add(key)
        try:
            go = go_ptr.read()
        except Exception:
            return None
        counter[0] += 1
        node = {"name": str(getattr(go, "m_Name", "") or ""), "components": []}
        child_ptrs = []
        for pair in getattr(go, "m_Component", []):
            cp = pair.component
            tname = type_name(cp)
            node["components"].append(tname)
            if tname in ("Transform", "RectTransform"):
                try:
                    comp = cp.read()
                    if tname == "RectTransform":
                        node["rect"] = {
                            "anchor_min": vec2(comp.m_AnchorMin),
                            "anchor_max": vec2(comp.m_AnchorMax),
                            "size": vec2(comp.m_SizeDelta),
                            "position": vec2(comp.m_AnchoredPosition),
                        }
                    child_ptrs = list(getattr(comp, "m_Children", []))
                except Exception:
                    pass
        kids = []
        for ch in child_ptrs:
            try:
                ch_go = ch.read().m_GameObject
                sub = walk_go(ch_go, depth + 1, seen, counter)
                if sub is not None:
                    kids.append(sub)
            except Exception:
                continue
        if kids:
            node["children"] = kids
        return node

    canvases = []
    nodes = 0
    for obj in env.objects:
        if obj.type.name != "Canvas":
            continue
        try:
            d = obj.read()
            counter = [0]
            tree = walk_go(d.m_GameObject, 0, set(), counter)
            name = tree.get("name", "") if tree else ""
            canvases.append({"name": name, "path_id": obj.path_id, "node_count": counter[0], "tree": tree})
            nodes += counter[0]
        except Exception:
            continue
    payload = {"rect_transforms": rects, "canvases": canvases}
    ui_dir = os.path.join(out_dir, "ui")
    os.makedirs(ui_dir, exist_ok=True)
    hier_path = os.path.join(ui_dir, "hierarchy.json")
    if append and os.path.isfile(hier_path):
        try:
            with open(hier_path, encoding="utf-8") as fh:
                prev = json.load(fh)
            payload = {
                "rect_transforms": int(prev.get("rect_transforms", 0)) + rects,
                "canvases": list(prev.get("canvases", [])) + canvases,
            }
        except Exception as exc:
            log(f"  hierarchie UI : fusion impossible ({exc})")
    all_canvases = payload["canvases"]
    total_nodes = sum(int(c.get("node_count", 0)) for c in all_canvases)
    with open(hier_path, "w", encoding="utf-8") as fh:
        if compact:
            json.dump(payload, fh, ensure_ascii=False, separators=(",", ":"))
        else:
            json.dump(payload, fh, ensure_ascii=False, indent=1)
    log(f"  hierarchie UI : {len(all_canvases)} Canvas, {total_nodes} noeuds, {payload['rect_transforms']} RectTransform")
    return {
        "file": "ui/hierarchy.json",
        "canvases": [{"name": c["name"], "node_count": c["node_count"]} for c in all_canvases],
        "canvas_count": len(all_canvases),
        "nodes": total_nodes,
        "rect_transforms": payload["rect_transforms"],
    }


def _sum_by_source(rows, key):
    out = {}
    for row in rows:
        out[row["source"]] = out.get(row["source"], 0) + 1
    return out


def extract_prison(apk_path: str, out_dir: str):
    out_dir = os.path.abspath(out_dir)
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="tycoon_prison_")
    skipped = []
    manifest = {
        "game": "Prison Empire Tycoon", "package": "com.codigames.idle.prison.empire.manager.tycoon",
        "version": "4.6.1", "source_apk": os.path.basename(apk_path),
        "extracted_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "ui": {"sprites": [], "textures": [], "texts": [], "hierarchy": {}},
        "models": [], "materials": {}, "skipped": [], "notes": [],
    }
    try:
        log("Lecture de l'APK Prison Empire Tycoon...")
        with zipfile.ZipFile(apk_path) as zf:
            for member in ("assets/bin/Data/data.unity3d", "assets/bin/Data/datapack.unity3d"):
                target = os.path.join(tmp, os.path.basename(member))
                with zf.open(member) as src, open(target, "wb") as dst:
                    shutil.copyfileobj(src, dst, length=1024 * 1024)
        data_path = os.path.join(tmp, "data.unity3d")
        pack_path = os.path.join(tmp, "datapack.unity3d")

        log("Extraction data.unity3d (interface)...")
        env_data = UnityPy.load(data_path)
        manifest["ui"]["hierarchy"] = build_ui_hierarchy(env_data, out_dir)
        extract_env(env_data, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
                    manifest["ui"]["texts"], skipped, tex_source="data")
        del env_data
        gc.collect()

        log("Extraction datapack.unity3d (textures + modeles 3D)...")
        env_pack = UnityPy.load(pack_path)
        materials_meta = collect_materials(env_pack)
        log(f"  materiaux : {len(materials_meta)}")
        mesh_mats = collect_mesh_materials(env_pack)
        res_pack = extract_env(
            env_pack, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
            manifest["ui"]["texts"], skipped, tex_source="datapack", extract_models=True,
            materials=materials_meta, mesh_mats=mesh_mats, default_material=DEFAULT_PRISON_ATLAS,
        )
        manifest["models"] = res_pack["models"]
        manifest["materials"] = materials_meta
        sp_by = _sum_by_source(manifest["ui"]["sprites"], "source")
        tx_by = _sum_by_source(manifest["ui"]["textures"], "source")
        text_by = _sum_by_source(manifest["ui"]["texts"], "source")
        h = manifest["ui"]["hierarchy"]
        manifest["notes"] = [
            f"data.unity3d : {sp_by.get('data', 0)} sprites UI, {tx_by.get('data', 0)} textures, {text_by.get('data', 0)} TextAssets.",
            f"datapack.unity3d : {sp_by.get('datapack', 0)} sprites UI, {tx_by.get('datapack', 0)} textures, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB.",
            "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
            f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
            "Non converti : prefabs UI, scripts IL2CPP, animations, squelettes, polices TTF, audio FMOD.",
            f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
        ]
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    manifest["skipped"] = skipped
    manifest["counts"] = {
        "sprites": len(manifest["ui"]["sprites"]),
        "textures": len(manifest["ui"]["textures"]),
        "texts": len(manifest["ui"]["texts"]),
        "models": len(manifest["models"]),
        "materials": len(manifest.get("materials", {})),
        "canvases": len(manifest["ui"]["hierarchy"].get("canvases", [])),
        "skipped": len(skipped),
    }
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, ensure_ascii=False, indent=1)
    log("Prison Empire Tycoon :", manifest["counts"])
    return manifest


def extract_lumber(xapk_path: str, out_dir: str):
    out_dir = os.path.abspath(out_dir)
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="tycoon_lumber_")
    skipped = []
    manifest = {
        "game": "Idle Lumber Empire", "package": "com.lumber.inc",
        "version": "1.13.4", "source_xapk": os.path.basename(xapk_path),
        "extracted_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "ui": {"sprites": [], "textures": [], "texts": [], "hierarchy": {}},
        "models": [], "materials": {}, "skipped": [], "notes": [],
    }
    try:
        log("Lecture du XAPK Idle Lumber Empire...")
        base_apk = os.path.join(tmp, "base.apk")
        with zipfile.ZipFile(xapk_path) as zf:
            names = zf.namelist()
            member = next((n for n in names if n.endswith(".apk") and "config." not in n), names[0])
            with zf.open(member) as src, open(base_apk, "wb") as dst:
                shutil.copyfileobj(src, dst, length=1024 * 1024)
        env = UnityPy.load(base_apk)
        manifest["ui"]["hierarchy"] = build_ui_hierarchy(env, out_dir)
        materials_meta = collect_materials(env)
        mesh_mats = collect_mesh_materials(env)
        res = extract_env(env, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
                          manifest["ui"]["texts"], skipped, tex_source="apk", extract_models=True,
                          materials=materials_meta, mesh_mats=mesh_mats,
                          default_material="Default-Material")
        manifest["models"] = res["models"]
        manifest["materials"] = materials_meta
        h = manifest["ui"]["hierarchy"]
        manifest["notes"] = [
            f"APK de base (interface de demarrage) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {h.get('canvas_count', 0)} Canvas, {len(materials_meta)} materiaux, {len(manifest['models'])} maillages primitifs GLB.",
            "Le contenu de jeu Addressables (batiments, machines, ouvriers, decorations, UI de jeu) est telecharge a la demande : les 7720 URL du catalogue pointent vers $$url$$/assets/addressables et ces bundles ne sont pas dans le XAPK.",
            f"Interfaces : ui/hierarchy.json ({h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/. Non converti : prefabs, scripts, animations, audio, polices TTF.",
            f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
            "Les captures de reference existantes (lumber_inc/) restent les seules references visuelles du contenu Addressables.",
        ]
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    manifest["skipped"] = skipped
    manifest["counts"] = {
        "sprites": len(manifest["ui"]["sprites"]),
        "textures": len(manifest["ui"]["textures"]),
        "texts": len(manifest["ui"]["texts"]),
        "models": len(manifest["models"]),
        "materials": len(manifest.get("materials", {})),
        "canvases": len(manifest["ui"]["hierarchy"].get("canvases", [])),
        "skipped": len(skipped),
    }
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, ensure_ascii=False, indent=1)
    log("Idle Lumber Empire :", manifest["counts"])
    return manifest


def _new_manifest(game, package, version, source_key, source_name):
    return {
        "game": game, "package": package, "version": version, source_key: source_name,
        "extracted_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "ui": {"sprites": [], "textures": [], "texts": [], "hierarchy": {}},
        "models": [], "materials": {}, "skipped": [], "notes": [],
    }


def _finalize_manifest(out_dir, manifest, skipped):
    manifest["skipped"] = skipped
    manifest["counts"] = {
        "sprites": len(manifest["ui"]["sprites"]),
        "textures": len(manifest["ui"]["textures"]),
        "texts": len(manifest["ui"]["texts"]),
        "models": len(manifest["models"]),
        "materials": len(manifest.get("materials", {})),
        "canvases": len(manifest["ui"]["hierarchy"].get("canvases", [])),
        "skipped": len(skipped),
    }
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, ensure_ascii=False, indent=1)
    log(manifest["game"] + " :", manifest["counts"])
    return manifest


def _require(path, hint):
    if not os.path.exists(path):
        raise SystemExit(f"Fichier introuvable : {path} ({hint})")
    return path


def extract_hotel(src_dir: str, out_dir: str):
    """Hotel Empire Tycoon : data.unity3d (interface) + datapack.unity3d (modeles)."""
    src_dir = os.path.abspath(src_dir)
    out_dir = os.path.abspath(out_dir)
    hint = "decompiler le XAPK avec decompiler_apks_reference.py"
    data_path = _require(os.path.join(src_dir, "apktool", "assets", "bin", "Data", "data.unity3d"), hint)
    pack_path = _require(os.path.join(src_dir, "apktool_UnityDataAssetPack", "assets", "bin", "Data", "datapack.unity3d"), hint)
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    skipped = []
    manifest = _new_manifest("Hotel Empire Tycoon", "com.codigames.hotel.empire.tycoon.idle.game", "4.4.0",
                             "source_xapk", "hotel-empire-tycoon_4.4.0_APKPure.xapk")
    log("Extraction Hotel Empire Tycoon depuis la decompilation...")
    log("Extraction data.unity3d (interface)...")
    env_data = UnityPy.load(data_path)
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env_data, out_dir)
    extract_env(env_data, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
                manifest["ui"]["texts"], skipped, tex_source="data")
    del env_data
    gc.collect()
    log("Extraction datapack.unity3d (textures + modeles 3D)...")
    env_pack = UnityPy.load(pack_path)
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env_pack, out_dir, append=True)
    materials_meta = collect_materials(env_pack)
    log(f"  materiaux : {len(materials_meta)}")
    mesh_mats = collect_mesh_materials(env_pack)
    res_pack = extract_env(
        env_pack, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
        manifest["ui"]["texts"], skipped, tex_source="datapack", extract_models=True,
        materials=materials_meta, mesh_mats=mesh_mats, default_material=DEFAULT_HOTEL_MATERIAL,
    )
    manifest["models"] = res_pack["models"]
    manifest["materials"] = materials_meta
    anims = sum(1 for o in env_pack.objects if o.type.name == "AnimationClip")
    sp_by = _sum_by_source(manifest["ui"]["sprites"], "source")
    tx_by = _sum_by_source(manifest["ui"]["textures"], "source")
    text_by = _sum_by_source(manifest["ui"]["texts"], "source")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"data.unity3d : {sp_by.get('data', 0)} sprites UI, {tx_by.get('data', 0)} textures, {text_by.get('data', 0)} TextAssets.",
        f"datapack.unity3d (split UnityDataAssetPack) : {sp_by.get('datapack', 0)} sprites UI, {tx_by.get('datapack', 0)} textures, {text_by.get('datapack', 0)} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau atlas par defaut {DEFAULT_HOTEL_MATERIAL}).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        f"Non converti : prefabs UI, scripts IL2CPP, {anims} AnimationClips, squelettes, polices TTF, audio FMOD.",
        f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
    ]
    return _finalize_manifest(out_dir, manifest, skipped)


def extract_idlepolice(src_dir: str, out_dir: str):
    """Idle Police Tycoon : data.unity3d (unique source Unity du XAPK)."""
    src_dir = os.path.abspath(src_dir)
    out_dir = os.path.abspath(out_dir)
    data_path = _require(os.path.join(src_dir, "apktool", "assets", "bin", "Data", "data.unity3d"),
                         "decompiler le XAPK avec decompiler_apks_reference.py")
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    skipped = []
    manifest = _new_manifest("Idle Police Tycoon", "com.codigames.idle.police.department.tycoon.cop", "1.3",
                             "source_xapk", "idle-police-tycoon_1.3_APKPure.xapk")
    log("Extraction Idle Police Tycoon depuis la decompilation...")
    env = UnityPy.load(data_path)
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env, out_dir)
    materials_meta = collect_materials(env)
    log(f"  materiaux : {len(materials_meta)}")
    mesh_mats = collect_mesh_materials(env)
    res = extract_env(
        env, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
        manifest["ui"]["texts"], skipped, tex_source="data", extract_models=True,
        materials=materials_meta, mesh_mats=mesh_mats, default_material=DEFAULT_IDLEPOLICE_MATERIAL,
    )
    manifest["models"] = res["models"]
    manifest["materials"] = materials_meta
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"data.unity3d (seule source Unity du XAPK) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau atlas par defaut {DEFAULT_IDLEPOLICE_MATERIAL}).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        f"Non converti : prefabs UI, scripts IL2CPP, {anims} AnimationClips, squelettes, polices TTF, audio FMOD.",
        f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
    ]
    return _finalize_manifest(out_dir, manifest, skipped)


def extract_policechief(src_dir: str, out_dir: str):
    """Police Chief : tous les bundles .bytes Android charges dans un meme environnement."""
    src_dir = os.path.abspath(src_dir)
    out_dir = os.path.abspath(out_dir)
    bundles_dir = _require(os.path.join(src_dir, "apktool", "assets", "Bundles", "Android"),
                           "decompiler le XAPK avec decompiler_apks_reference.py")
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    skipped = []
    manifest = _new_manifest("Police Chief", "com.slg.policewar", "0.1.259",
                             "source_xapk", "police-chief_0.1.259_APKPure.xapk")
    log("Extraction Police Chief depuis les bundles de la decompilation...")
    env = UnityPy.load(bundles_dir)
    log(f"  {len(env.files)} fichiers Unity charges")
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env, out_dir, compact=True)
    materials_meta = collect_materials(env)
    log(f"  materiaux : {len(materials_meta)}")
    mesh_mats = collect_mesh_materials(env)
    res = extract_env(
        env, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
        manifest["ui"]["texts"], skipped, tex_source="bundles", extract_models=True,
        materials=materials_meta, mesh_mats=mesh_mats, default_material=DEFAULT_POLICECHIEF_MATERIAL,
    )
    manifest["models"] = res["models"]
    manifest["materials"] = materials_meta
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"Bundles Android (assets/Bundles/Android, 3186 .bytes) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau par defaut {DEFAULT_POLICECHIEF_MATERIAL}).",
        "Les bundles sont charges dans un meme environnement UnityPy : les references externes entre bundles (materiaux, textures, maillages) sont resolues par nom de CAB.",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + textures relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform, JSON compact) : Canvas des bundles loading/, scenes/ et ui/ (prefabs d'ecrans) ; ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        f"Non converti : prefabs, scripts IL2CPP, {anims} AnimationClips, squelettes Spine, polices TTF, audio (FSB), videos ; assets/bin/Data du XAPK = fichiers de demarrage eclates, sans contenu de jeu exploitable.",
        f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
    ]
    return _finalize_manifest(out_dir, manifest, skipped)


def extract_empiretv(apk_path: str, out_dir: str):
    """Empire TV Tycoon : APK Unity Mono 5.5 (assets/bin/Data ecrete en .split)."""
    out_dir = os.path.abspath(out_dir)
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    skipped = []
    manifest = _new_manifest("Empire TV Tycoon", "com.kalypsomedia.empiretv", "1.3",
                             "source_apk", "empire-tv-tycoon_1.3_APTOIDE.apk")
    log("Extraction Empire TV Tycoon depuis l'APK (Unity Mono 5.5)...")
    env = UnityPy.load(apk_path)
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env, out_dir)
    materials_meta = collect_materials(env)
    log(f"  materiaux : {len(materials_meta)}")
    mesh_mats = collect_mesh_materials(env)
    res = extract_env(
        env, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
        manifest["ui"]["texts"], skipped, tex_source="apk", extract_models=True,
        materials=materials_meta, mesh_mats=mesh_mats, default_material=DEFAULT_EMPIRE_TV_MATERIAL,
    )
    manifest["models"] = res["models"]
    manifest["materials"] = materials_meta
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"APK Aptoide (Unity Mono 5.5.0f3, donnees ecretees en .split) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} maillages primitifs GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau par defaut {DEFAULT_EMPIRE_TV_MATERIAL}).",
        "Aucun Canvas ni RectTransform dans l'APK : ui/hierarchy.json est vide (pas d'arborescence d'interface).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + textures relatifs ../textures/).",
        f"Interfaces : ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        f"Non converti : prefabs UI, scripts Mono (decompiles dans _decompilation/empire-tv-tycoon_1.3_APTOIDE.apk/mono/sources/), {anims} AnimationClips, squelettes, polices TTF, audio.",
        f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
    ]
    return _finalize_manifest(out_dir, manifest, skipped)


def extract_tvempire(src_dir: str, out_dir: str):
    """TV Empire Tycoon : data.unity3d (unique source Unity du XAPK)."""
    src_dir = os.path.abspath(src_dir)
    out_dir = os.path.abspath(out_dir)
    data_path = _require(os.path.join(src_dir, "apktool", "assets", "bin", "Data", "data.unity3d"),
                         "decompiler le XAPK avec decompiler_apks_reference.py")
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)
    skipped = []
    manifest = _new_manifest("TV Empire Tycoon", "com.codigames.idle.tv.empire.tycoon", "1.29",
                             "source_xapk", "tv-empire-tycoon_1.29_APKPure.xapk")
    log("Extraction TV Empire Tycoon depuis la decompilation...")
    env = UnityPy.load(data_path)
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env, out_dir)
    materials_meta = collect_materials(env)
    log(f"  materiaux : {len(materials_meta)}")
    mesh_mats = collect_mesh_materials(env)
    res = extract_env(
        env, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
        manifest["ui"]["texts"], skipped, tex_source="data", extract_models=True,
        materials=materials_meta, mesh_mats=mesh_mats, default_material=DEFAULT_TV_EMPIRE_MATERIAL,
    )
    manifest["models"] = res["models"]
    manifest["materials"] = materials_meta
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"data.unity3d (seule source Unity du XAPK) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau atlas par defaut {DEFAULT_TV_EMPIRE_MATERIAL}).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        f"Non converti : prefabs UI, scripts IL2CPP, {anims} AnimationClips, squelettes, polices TTF, audio.",
        f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
    ]
    return _finalize_manifest(out_dir, manifest, skipped)


def main():
    parser = argparse.ArgumentParser(description="Extrait les assets APK/XAPK (ou leur decompilation) en PNG + GLB pour Godot.")
    parser.add_argument("game", choices=["prison", "lumber", "hotel", "idlepolice", "policechief", "empiretv", "tvempire"])
    parser.add_argument("--apk", help="APK/XAPK source (jeux prison, lumber, empiretv)")
    parser.add_argument("--src", help="Dossier decompile de base referentielle/_decompilation/ (jeux hotel, idlepolice, policechief, tvempire)")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    if args.game in ("prison", "lumber", "empiretv"):
        if not args.apk:
            parser.error("--apk est requis pour " + args.game)
        {"prison": extract_prison, "lumber": extract_lumber, "empiretv": extract_empiretv}[args.game](args.apk, args.out)
    else:
        if not args.src:
            parser.error("--src est requis pour " + args.game)
        {"hotel": extract_hotel, "idlepolice": extract_idlepolice, "policechief": extract_policechief,
         "tvempire": extract_tvempire}[args.game](args.src, args.out)


if __name__ == "__main__":
    main()
