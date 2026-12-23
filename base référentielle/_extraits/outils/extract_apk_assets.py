"""Extrait les assets des APK de reference vers des formats utilisables par Godot.

Usage (depuis la racine du projet) :
    python "base référentielle/_extraits/outils/extract_apk_assets.py" prison \
        --apk "base référentielle/prison-empire-tycoon-mod_4.6.1-an1.com.apk" \
        --out "apk_local/prison_empire"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" lumber \
        --apk "base référentielle/Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk" \
        --out "apk_local/lumber_inc"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" hotel \
        --src "base référentielle/_decompilation/hotel-empire-tycoon_4.4.0_APKPure.xapk" \
        --out "apk_local/hotel_empire_tycoon"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" idlepolice \
        --src "base référentielle/_decompilation/idle-police-tycoon_1.3_APKPure.xapk" \
        --out "apk_local/idle_police_tycoon"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" policechief \
        --src "base référentielle/_decompilation/police-chief_0.1.259_APKPure.xapk" \
        --out "apk_local/police_chief"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" empiretv \
        --apk "base référentielle/empire-tv-tycoon_1.3_APTOIDE.apk" \
        --out "apk_local/empire_tv_tycoon"
    python "base référentielle/_extraits/outils/extract_apk_assets.py" tvempire \
        --src "base référentielle/_decompilation/tv-empire-tycoon_1.29_APKPure.xapk" \
        --out "apk_local/tv_empire_tycoon"

Les sorties vont dans apk_local/ a la racine du depot (dossier local ignore par Git).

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
    audio/*.ogg|wav     AudioClips (FSB5 decode en WAV, converti en OGG Vorbis si ffmpeg est present)
    fonts/*.ttf|otf      polices TrueType/OpenType incorporees (Font Unity et assets/fonts)
    animations/*.bin     AnimationClips brutes (donnees Unity serialisees, non decodees en pistes)
    icone.png            icone d'application du jeu (512 px si le XAPK fournit icon.png, sinon le
                         plus grand res/mipmap-*|drawable-*/(app_icon|ic_launcher).png ;
                         reencodee en PNG quand la source est un JPEG nomme icon.png)
    manifest.json        inventaire detaille + liste des assets ignores en echec

Les modeles sont convertis depuis les Mesh Unity (UnityPy) en GLB : positions,
normales, UV, couleurs de sommets, triangles regroupes par materiau, materiaux et
atlas. Les images du jeu restent la propriete de leurs auteurs ; ces fichiers servent
au prototype local du port Godot.
"""
from __future__ import annotations

import argparse
import gc
import hashlib
import io
import json
import os
import re
import shutil
import struct
import subprocess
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
SFNT_MAGICS = (b"\x00\x01\x00\x00", b"OTTO", b"true")
APP_ICON_RE = re.compile(r"^res/(?:mipmap|drawable)-[^/]+/(app_icon|ic_launcher)\.png$")
MANIFEST_ICON_RE = re.compile(r'android:icon="@(?:mipmap|drawable)/([A-Za-z0-9_]+)"')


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


def _sfnt_size(data: bytes, start: int):
    """Taille d'une police SFNT (TTF/OTF) lue dans son en-tete ; None si l'en-tete est invalide."""
    if data[start:start + 4] not in SFNT_MAGICS or start + 12 > len(data):
        return None
    num = int.from_bytes(data[start + 4:start + 6], "big")
    if not (2 <= num <= 64):
        return None
    end = 0
    for i in range(num):
        rec = start + 12 + 16 * i
        if rec + 16 > len(data):
            return None
        tag = data[rec:rec + 4]
        if not all(32 <= c < 127 for c in tag):
            return None
        off = int.from_bytes(data[rec + 8:rec + 12], "big")
        ln = int.from_bytes(data[rec + 12:rec + 16], "big")
        end = max(end, off + ln)
    if end <= 0 or start + end > len(data):
        return None
    return end


def _trim_font(data: bytes) -> bytes:
    """Retire le remplissage apres les tables d'une police SFNT."""
    size = _sfnt_size(data, 0)
    return data[:size] if size else data


def _find_font(raw: bytes) -> bytes:
    """Cherche un TTF/OTF valide dans des donnees brutes (objet Font Unity 5.5 illisible)."""
    for magic in SFNT_MAGICS:
        start = 0
        while True:
            pos = raw.find(magic, start)
            if pos < 0:
                break
            size = _sfnt_size(raw, pos)
            if size:
                return raw[pos:pos + size]
            start = pos + 1
    return b""


def _audio_from_resource(d, resource_dir, cache):
    """Lit les donnees d'un AudioClip dans le fichier .resource cite par m_Resource."""
    r = getattr(d, "m_Resource", None)
    if r is None or not getattr(r, "m_Source", ""):
        return None
    src = str(r.m_Source)
    if not resource_dir:
        return None
    path = src if os.path.isabs(src) else os.path.join(resource_dir, src)
    if not os.path.isfile(path):
        return None
    if path not in cache:
        with open(path, "rb") as fh:
            cache[path] = fh.read()
    off = int(getattr(r, "m_Offset", 0) or 0)
    size = int(getattr(r, "m_Size", 0) or 0)
    return cache[path][off:off + size] or None


def _decode_audio(raw: bytes, name: str, channels: int, frequency: int):
    """Retourne (donnees, extension) : OGG/WAV/M4A d'origine, sinon FSB5 decode en WAV."""
    if raw[:4] == b"OggS":
        return raw, ".ogg"
    if raw[:4] == b"RIFF":
        return raw, ".wav"
    if raw[4:8] == b"ftyp":
        return raw, ".m4a"
    import fmod_toolkit
    out = fmod_toolkit.raw_to_wav(raw, name, channels or 2, frequency or 44100)
    if isinstance(out, dict):
        out = next(iter(out.values()))
    return bytes(out), ".wav"


def _encode_ogg(data: bytes):
    """Convertit un WAV en OGG Vorbis avec ffmpeg ; None si ffmpeg est absent ou echoue."""
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        return None
    tmpdir = tempfile.mkdtemp(prefix="tycoon_ogg_")
    try:
        wav_path = os.path.join(tmpdir, "in.wav")
        ogg_path = os.path.join(tmpdir, "out.ogg")
        with open(wav_path, "wb") as fh:
            fh.write(data)
        res = subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", wav_path,
                              "-c:a", "libvorbis", "-q:a", "5", ogg_path], capture_output=True)
        if res.returncode != 0 or not os.path.isfile(ogg_path):
            return None
        with open(ogg_path, "rb") as fh:
            return fh.read()
    finally:
        shutil.rmtree(tmpdir, ignore_errors=True)


def _probe_audio(path: str):
    """(canaux, frequence, duree) d'un fichier audio via ffprobe ; zeros si indisponible."""
    ffprobe = shutil.which("ffprobe")
    if not ffprobe:
        return 0, 0, 0.0
    try:
        res = subprocess.run(
            [ffprobe, "-v", "error", "-select_streams", "a:0", "-show_entries",
             "stream=channels,sample_rate:format=duration", "-of", "json", path],
            capture_output=True, text=True)
        if res.returncode != 0:
            return 0, 0, 0.0
        info = json.loads(res.stdout or "{}")
        stream = (info.get("streams") or [{}])[0]
        duration = float((info.get("format") or {}).get("duration") or 0.0)
        return int(stream.get("channels") or 0), int(stream.get("sample_rate") or 0), round(duration, 3)
    except Exception:
        return 0, 0, 0.0


def extract_media(env, out_dir, source, audio_all=None, fonts_all=None, anims_all=None, skipped=None,
                  resource_dir=None, extra_audio_dirs=(), extra_font_dirs=()):
    """Extrait AudioClips (audio/), polices TTF/OTF (fonts/) et AnimationClips brutes (animations/)."""
    skipped = skipped if skipped is not None else []
    audio_dir = os.path.join(out_dir, "audio")
    fonts_dir = os.path.join(out_dir, "fonts")
    anims_dir = os.path.join(out_dir, "animations")
    audio_namer = Namer(audio_dir, "")
    font_namer = Namer(fonts_dir, "")
    anim_namer = Namer(anims_dir, ".bin")
    res_cache = {}

    # --- AudioClips ---
    audio_rows = []
    wav_fallbacks = 0
    for obj in env.objects:
        if obj.type.name != "AudioClip":
            continue
        name = ""
        try:
            d = obj.read()
            name = str(getattr(d, "m_Name", "") or "")
            channels = int(getattr(d, "m_Channels", 0) or 0)
            frequency = int(getattr(d, "m_Frequency", 0) or 0)
            raw = bytes(getattr(d, "m_AudioData", b"") or b"")
            if not raw:
                raw = _audio_from_resource(d, resource_dir, res_cache)
            if not raw:
                # Dernier recours : decodage interne d'UnityPy (FSB5 des bundles).
                try:
                    samples = d.samples
                    if samples:
                        raw = next(iter(samples.values()))
                except Exception:
                    raw = None
            if not raw:
                skipped.append({"kind": "audio", "source": source, "name": name, "path_id": obj.path_id,
                                "reason": "donnees audio introuvables (fichier .resource absent)"})
                continue
            data, ext = _decode_audio(raw, name, channels, frequency)
            if ext == ".wav":
                ogg = _encode_ogg(data)
                if ogg is not None:
                    data, ext = ogg, ".ogg"
                else:
                    wav_fallbacks += 1
            fname = audio_namer.make(name, hint=f"a{obj.path_id}") + ext
            with open(os.path.join(audio_dir, fname), "wb") as fh:
                fh.write(data)
            row = {
                "name": name, "file": f"audio/{fname}", "source": source,
                "format": ext[1:], "bytes": len(data), "channels": channels,
                "frequency": frequency, "bits": int(getattr(d, "m_BitsPerSample", 0) or 0),
                "duration": round(float(getattr(d, "m_Length", 0.0) or 0.0), 3),
            }
            audio_rows.append(row)
            if audio_all is not None:
                audio_all.append(row)
        except Exception as exc:
            skipped.append({"kind": "audio", "source": source, "name": name, "path_id": obj.path_id,
                            "reason": f"{type(exc).__name__}: {exc}"})
    log(f"  [{source}] audio : {len(audio_rows)}")
    if wav_fallbacks:
        log(f"  [{source}] {wav_fallbacks} clips laisses en WAV (ffmpeg absent ou en echec)")

    # Fichiers audio bruts des ressources Android (res/raw : sons de notification, etc.).
    raw_audio_rows = 0
    for adir in extra_audio_dirs:
        if not os.path.isdir(adir):
            continue
        for src_name in sorted(os.listdir(adir)):
            ext = os.path.splitext(src_name)[1].lower()
            if ext not in (".mp3", ".ogg", ".wav", ".m4a", ".flac"):
                continue
            src_path = os.path.join(adir, src_name)
            if not os.path.isfile(src_path):
                continue
            with open(src_path, "rb") as fh:
                data = fh.read()
            name = os.path.splitext(src_name)[0]
            fname = audio_namer.make(name, hint="resraw") + ext
            with open(os.path.join(audio_dir, fname), "wb") as fh:
                fh.write(data)
            channels, frequency, duration = _probe_audio(src_path)
            row = {"name": name, "file": f"audio/{fname}", "source": "res/raw", "format": ext[1:],
                   "bytes": len(data), "channels": channels, "frequency": frequency, "bits": 0,
                   "duration": duration}
            audio_rows.append(row)
            if audio_all is not None:
                audio_all.append(row)
            raw_audio_rows += 1
    if raw_audio_rows:
        log(f"  [res/raw] audio : {raw_audio_rows}")

    # --- Polices TTF/OTF ---
    font_rows = []
    font_seen = {}
    if os.path.isdir(fonts_dir):
        for existing in os.listdir(fonts_dir):
            p = os.path.join(fonts_dir, existing)
            if os.path.isfile(p) and os.path.splitext(existing)[1].lower() in (".ttf", ".otf"):
                with open(p, "rb") as fh:
                    font_seen[hashlib.md5(fh.read()).hexdigest()] = existing

    def add_font(name, data, src):
        blob = _trim_font(data or b"")
        if not blob or blob[:4] not in SFNT_MAGICS:
            return False
        digest = hashlib.md5(blob).hexdigest()
        if digest in font_seen:
            return True
        ext = ".otf" if blob[:4] == b"OTTO" else ".ttf"
        fname = font_namer.make(name or "font", hint=digest[:8]) + ext
        with open(os.path.join(fonts_dir, fname), "wb") as fh:
            fh.write(blob)
        font_seen[digest] = fname
        row = {"name": name, "file": f"fonts/{fname}", "source": src, "format": ext[1:], "bytes": len(blob)}
        font_rows.append(row)
        if fonts_all is not None:
            fonts_all.append(row)
        return True

    for obj in env.objects:
        if obj.type.name != "Font":
            continue
        name = ""
        blob = b""
        reason = ""
        try:
            d = obj.read()
            name = str(getattr(d, "m_Name", "") or "")
            fd = bytes(getattr(d, "m_FontData", b"") or b"")
            if fd:
                blob = _trim_font(fd)
            else:
                reason = "police sans donnees TTF/OTF (police dynamique systeme)"
        except Exception as exc:
            reason = f"{type(exc).__name__}: {exc}"
            try:
                raw = obj.get_raw_data()
            except Exception:
                raw = b""
            blob = _find_font(raw)
            if not name and raw:
                # Unity 5.5 : nom de la police = chaine prefixee par sa longueur en tete d'objet.
                try:
                    n = int.from_bytes(raw[:4], "little")
                    if 0 < n <= 64:
                        cand = raw[4:4 + n].decode("latin1")
                        if cand.isprintable():
                            name = cand
                except Exception:
                    pass
        if blob and add_font(name, blob, source):
            continue
        if not reason:
            reason = "donnees de police invalides"
        skipped.append({"kind": "font", "source": source, "name": name, "path_id": obj.path_id, "reason": reason})

    env_font_rows = len(font_rows)
    raw_font_rows = 0
    for fdir in extra_font_dirs:
        if not os.path.isdir(fdir):
            continue
        for src_name in sorted(os.listdir(fdir)):
            if os.path.splitext(src_name)[1].lower() not in (".ttf", ".otf"):
                continue
            src_path = os.path.join(fdir, src_name)
            if not os.path.isfile(src_path):
                continue
            with open(src_path, "rb") as fh:
                data = fh.read()
            name = os.path.splitext(src_name)[0]
            if add_font(name, data, "assets/fonts"):
                raw_font_rows += 1
            else:
                skipped.append({"kind": "font", "source": "assets/fonts", "name": name, "path_id": 0,
                                "reason": "police illisible"})
    log(f"  [{source}] polices : {env_font_rows}" + (f" (+{raw_font_rows} assets/fonts)" if raw_font_rows else ""))

    # --- AnimationClips (donnees brutes) ---
    anim_rows = []
    if anim_namer is not None:
        for obj in env.objects:
            if obj.type.name != "AnimationClip":
                continue
            name = ""
            try:
                raw = obj.get_raw_data()
                if not raw:
                    skipped.append({"kind": "animation", "source": source, "name": name, "path_id": obj.path_id,
                                    "reason": "donnees vides"})
                    continue
                meta = {}
                try:
                    tree = obj.read_typetree()
                    name = str(tree.get("m_Name", "") or "")
                    muscle = tree.get("m_MuscleClip") or {}
                    if isinstance(muscle, dict):
                        try:
                            duration = float(muscle.get("m_StopTime", 0.0)) - float(muscle.get("m_StartTime", 0.0))
                        except Exception:
                            duration = 0.0
                        curves = 0
                        for k in ("m_FloatCurves", "m_PositionCurves", "m_RotationCurves", "m_EulerCurves",
                                  "m_ScaleCurves", "m_PPtrCurves", "m_CompressedRotationCurves", "m_EditorCurves"):
                            curves += len(tree.get(k) or [])
                        meta = {
                            "sample_rate": round(float(tree.get("m_SampleRate", 0.0) or 0.0), 2),
                            "duration": round(max(0.0, duration), 3),
                            "loop": bool(muscle.get("m_LoopTime")),
                            "curves": curves,
                        }
                except Exception:
                    meta = {}
                if not name:
                    name = str(getattr(obj.read(), "m_Name", "") or "")
                fname = anim_namer.make(name, hint=f"c{obj.path_id}")
                with open(os.path.join(anims_dir, fname), "wb") as fh:
                    fh.write(raw)
                row = {"name": name, "file": f"animations/{fname}", "source": source, "bytes": len(raw)}
                row.update(meta)
                anim_rows.append(row)
                if anims_all is not None:
                    anims_all.append(row)
            except Exception as exc:
                skipped.append({"kind": "animation", "source": source, "name": name, "path_id": obj.path_id,
                                "reason": f"{type(exc).__name__}: {exc}"})
        log(f"  [{source}] animations (donnees brutes) : {len(anim_rows)}")


def extract_media_note(manifest):
    """Note de manifeste commune pour l'audio, les polices et les animations."""
    return (f"Audio : {len(manifest.get('audio', []))} clips dans audio/ (FSB5 decode en WAV, converti en OGG Vorbis si ffmpeg est present) ; "
            f"polices : {len(manifest.get('fonts', []))} TTF/OTF dans fonts/ ; "
            f"animations : {len(manifest.get('animations', []))} AnimationClips en donnees brutes dans animations/ (format Unity compresse, non decode en pistes).")


def _media_counts(manifest):
    return {
        "audio": len(manifest.get("audio", [])),
        "fonts": len(manifest.get("fonts", [])),
        "animations": len(manifest.get("animations", [])),
    }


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


def _png_size(data: bytes) -> tuple[int, int]:
    if len(data) >= 24 and data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR":
        return struct.unpack(">II", data[16:24])
    return 0, 0


def _icon_info(data: bytes) -> tuple[int, int, str]:
    """Largeur, hauteur et format d'une image (PNG, JPEG...) ; (0, 0, "") si illisible."""
    w, h = _png_size(data)
    if w > 0 and h > 0:
        return w, h, "PNG"
    try:
        with Image.open(io.BytesIO(data)) as img:
            return img.width, img.height, (img.format or "").upper()
    except Exception:
        return 0, 0, ""


def _pick_icon(candidates):
    """candidates : liste de (octets, source). Renvoie la plus grande image lisible (aire, puis octets)."""
    best = None
    for data, source in candidates:
        w, h, fmt = _icon_info(data)
        if w <= 0 or h <= 0:
            continue
        key = (w * h, len(data))
        if best is None or key > best[0]:
            best = (key, data, source, w, h, fmt)
    return best


def find_icon_in_apk(apk_path: str):
    """Icone d'application d'un APK ou XAPK : icon.png a la racine du XAPK (512 px, prioritaire),
    sinon le plus grand res/mipmap-*|drawable-*/(app_icon|ic_launcher).png de l'APK
    (noms standard app_icon et ic_launcher, les variantes _round/_background/_foreground sont exclues)."""
    candidates = []
    try:
        with zipfile.ZipFile(apk_path) as zf:
            names = zf.namelist()
            if "icon.png" in names:
                candidates.append((zf.read("icon.png"), "icon.png (XAPK)"))
            for name in names:
                if APP_ICON_RE.match(name):
                    candidates.append((zf.read(name), name))
    except (zipfile.BadZipFile, OSError):
        return None
    return _pick_icon(candidates)


def _res_icon_candidates(res_dir: str, names: list[str]):
    candidates = []
    if not os.path.isdir(res_dir):
        return candidates
    for entry in sorted(os.listdir(res_dir)):
        if not entry.startswith(("mipmap-", "drawable-")):
            continue
        for name in names:
            path = os.path.join(res_dir, entry, name + ".png")
            if os.path.isfile(path):
                with open(path, "rb") as fh:
                    candidates.append((fh.read(), f"apktool/res/{entry}/{name}.png"))
    return candidates


def find_icon_in_dir(game_dir: str):
    """Icone d'application d'un dossier decompile : _apks/icon.png (512 px, prioritaire),
    sinon le plus grand apktool/res/mipmap-*|drawable-*/<icone declaree>.png. Sans ressource
    declaree dans apktool/AndroidManifest.xml (ou si elle est absente), repli sur les noms
    standard app_icon et ic_launcher."""
    game_dir = os.path.abspath(game_dir)
    candidates = []
    for rel in ("_apks/icon.png", "icon.png"):
        path = os.path.join(game_dir, *rel.split("/"))
        if os.path.isfile(path):
            with open(path, "rb") as fh:
                candidates.append((fh.read(), rel))
    declared = ""
    manifest_xml = os.path.join(game_dir, "apktool", "AndroidManifest.xml")
    if os.path.isfile(manifest_xml):
        with open(manifest_xml, encoding="utf-8", errors="replace") as fh:
            match = MANIFEST_ICON_RE.search(fh.read())
        if match:
            declared = match.group(1)
    res_dir = os.path.join(game_dir, "apktool", "res")
    if declared:
        named = _res_icon_candidates(res_dir, [declared])
        if named:
            return _pick_icon(candidates + named)
    return _pick_icon(candidates + _res_icon_candidates(res_dir, ["app_icon", "ic_launcher"]))


def store_app_icon(manifest, out_dir: str, found):
    """Ecrit icone.png (octets d'origine si PNG, sinon reencode en PNG) et remplit manifest['icon']."""
    manifest["icon"] = {}
    if not found:
        return
    _, data, source, width, height, fmt = found
    if _png_size(data)[0] > 0:
        out_bytes = data
    else:
        with Image.open(io.BytesIO(data)) as img:
            if img.mode not in ("RGB", "RGBA"):
                img = img.convert("RGBA")
            buf = io.BytesIO()
            img.save(buf, format="PNG", optimize=False)
            out_bytes = buf.getvalue()
    with open(os.path.join(out_dir, "icone.png"), "wb") as fh:
        fh.write(out_bytes)
    manifest["icon"] = {
        "file": "icone.png", "source": source, "source_format": fmt,
        "width": width, "height": height, "bytes": len(out_bytes),
    }
    log(f"  icone : {source} ({fmt} {width}x{height}, {len(data)} octets) -> icone.png (PNG, {len(out_bytes)} octets)")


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
        "models": [], "materials": {}, "audio": [], "fonts": [], "animations": [],
        "icon": {}, "skipped": [], "notes": [],
    }
    try:
        log("Lecture de l'APK Prison Empire Tycoon...")
        store_app_icon(manifest, out_dir, find_icon_in_apk(apk_path))
        with zipfile.ZipFile(apk_path) as zf:
            for member in ("assets/bin/Data/data.unity3d", "assets/bin/Data/datapack.unity3d"):
                target = os.path.join(tmp, os.path.basename(member))
                with zf.open(member) as src, open(target, "wb") as dst:
                    shutil.copyfileobj(src, dst, length=1024 * 1024)
            # Fichiers .resource : donnees audio des AudioClips (FSB5).
            for info in zf.infolist():
                if info.filename.startswith("assets/bin/Data/") and info.filename.endswith(".resource"):
                    target = os.path.join(tmp, os.path.basename(info.filename))
                    with zf.open(info) as src, open(target, "wb") as dst:
                        shutil.copyfileobj(src, dst, length=1024 * 1024)
        data_path = os.path.join(tmp, "data.unity3d")
        pack_path = os.path.join(tmp, "datapack.unity3d")

        log("Extraction data.unity3d (interface)...")
        env_data = UnityPy.load(data_path)
        manifest["ui"]["hierarchy"] = build_ui_hierarchy(env_data, out_dir)
        extract_env(env_data, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
                    manifest["ui"]["texts"], skipped, tex_source="data")
        extract_media(env_data, out_dir, "data", manifest["audio"], manifest["fonts"],
                      manifest["animations"], skipped, resource_dir=tmp)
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
        extract_media(env_pack, out_dir, "datapack", manifest["audio"], manifest["fonts"],
                      manifest["animations"], skipped, resource_dir=tmp)
        sp_by = _sum_by_source(manifest["ui"]["sprites"], "source")
        tx_by = _sum_by_source(manifest["ui"]["textures"], "source")
        text_by = _sum_by_source(manifest["ui"]["texts"], "source")
        h = manifest["ui"]["hierarchy"]
        manifest["notes"] = [
            f"data.unity3d : {sp_by.get('data', 0)} sprites UI, {tx_by.get('data', 0)} textures, {text_by.get('data', 0)} TextAssets.",
            f"datapack.unity3d : {sp_by.get('datapack', 0)} sprites UI, {tx_by.get('datapack', 0)} textures, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB.",
            "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
            f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
            extract_media_note(manifest),
            "Non converti : prefabs UI, scripts IL2CPP, squelettes ; AnimationClips copiees en donnees brutes, non decodees en pistes.",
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
        **_media_counts(manifest),
        "icon": 1 if manifest.get("icon") else 0,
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
        "models": [], "materials": {}, "audio": [], "fonts": [], "animations": [],
        "icon": {}, "skipped": [], "notes": [],
    }
    try:
        log("Lecture du XAPK Idle Lumber Empire...")
        base_apk = os.path.join(tmp, "base.apk")
        with zipfile.ZipFile(xapk_path) as zf:
            names = zf.namelist()
            member = next((n for n in names if n.endswith(".apk") and "config." not in n), names[0])
            with zf.open(member) as src, open(base_apk, "wb") as dst:
                shutil.copyfileobj(src, dst, length=1024 * 1024)
        store_app_icon(manifest, out_dir, find_icon_in_apk(xapk_path) or find_icon_in_apk(base_apk))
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
        extract_media(env, out_dir, "apk", manifest["audio"], manifest["fonts"], manifest["animations"], skipped)
        h = manifest["ui"]["hierarchy"]
        manifest["notes"] = [
            f"APK de base (interface de demarrage) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {h.get('canvas_count', 0)} Canvas, {len(materials_meta)} materiaux, {len(manifest['models'])} maillages primitifs GLB.",
            "Le contenu de jeu Addressables (batiments, machines, ouvriers, decorations, UI de jeu) est telecharge a la demande : les 7720 URL du catalogue pointent vers $$url$$/assets/addressables et ces bundles ne sont pas dans le XAPK.",
            extract_media_note(manifest),
            f"Interfaces : ui/hierarchy.json ({h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/. Non converti : prefabs, scripts, squelettes.",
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
        **_media_counts(manifest),
        "icon": 1 if manifest.get("icon") else 0,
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
        "models": [], "materials": {}, "audio": [], "fonts": [], "animations": [],
        "icon": {}, "skipped": [], "notes": [],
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
        **_media_counts(manifest),
        "icon": 1 if manifest.get("icon") else 0,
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
    store_app_icon(manifest, out_dir, find_icon_in_dir(src_dir))
    log("Extraction Hotel Empire Tycoon depuis la decompilation...")
    log("Extraction data.unity3d (interface)...")
    env_data = UnityPy.load(data_path)
    manifest["ui"]["hierarchy"] = build_ui_hierarchy(env_data, out_dir)
    extract_env(env_data, out_dir, manifest["ui"]["sprites"], manifest["ui"]["textures"],
                manifest["ui"]["texts"], skipped, tex_source="data")
    extract_media(env_data, out_dir, "data", manifest["audio"], manifest["fonts"], manifest["animations"],
                  skipped, resource_dir=os.path.dirname(data_path))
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
    extract_media(env_pack, out_dir, "datapack", manifest["audio"], manifest["fonts"], manifest["animations"],
                  skipped, resource_dir=os.path.dirname(pack_path))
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
        extract_media_note(manifest),
        f"Non converti : prefabs UI, scripts IL2CPP, squelettes ; {anims} AnimationClips copiees en donnees brutes, non decodees en pistes.",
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
    store_app_icon(manifest, out_dir, find_icon_in_dir(src_dir))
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
    extract_media(env, out_dir, "data", manifest["audio"], manifest["fonts"], manifest["animations"],
                  skipped, resource_dir=os.path.dirname(data_path))
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"data.unity3d (seule source Unity du XAPK) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau atlas par defaut {DEFAULT_IDLEPOLICE_MATERIAL}).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        extract_media_note(manifest),
        f"Non converti : prefabs UI, scripts IL2CPP, squelettes ; {anims} AnimationClips copiees en donnees brutes, non decodees en pistes.",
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
    store_app_icon(manifest, out_dir, find_icon_in_dir(src_dir))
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
    extract_media(
        env, out_dir, "bundles", manifest["audio"], manifest["fonts"], manifest["animations"], skipped,
        resource_dir=bundles_dir,
        extra_audio_dirs=[os.path.join(src_dir, "apktool", "res", "raw")],
        extra_font_dirs=[os.path.join(src_dir, "apktool", "assets", "fonts")],
    )
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"Bundles Android (assets/Bundles/Android, 3186 .bytes) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau par defaut {DEFAULT_POLICECHIEF_MATERIAL}).",
        "Les bundles sont charges dans un meme environnement UnityPy : les references externes entre bundles (materiaux, textures, maillages) sont resolues par nom de CAB.",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + textures relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform, JSON compact) : Canvas des bundles loading/, scenes/ et ui/ (prefabs d'ecrans) ; ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        extract_media_note(manifest),
        f"Non converti : prefabs, scripts IL2CPP, squelettes Spine, videos ; {anims} AnimationClips copiees en donnees brutes, non decodees en pistes ; assets/bin/Data du XAPK = fichiers de demarrage eclates, sans contenu de jeu exploitable.",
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
    store_app_icon(manifest, out_dir, find_icon_in_apk(apk_path))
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
    extract_media(env, out_dir, "apk", manifest["audio"], manifest["fonts"], manifest["animations"], skipped)
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"APK Aptoide (Unity Mono 5.5.0f3, donnees ecretees en .split) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} maillages primitifs GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau par defaut {DEFAULT_EMPIRE_TV_MATERIAL}).",
        "Aucun Canvas ni RectTransform dans l'APK : ui/hierarchy.json est vide (pas d'arborescence d'interface).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + textures relatifs ../textures/).",
        f"Interfaces : ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        extract_media_note(manifest),
        f"Non converti : prefabs UI, scripts Mono (decompiles dans _decompilation/empire-tv-tycoon_1.3_APTOIDE.apk/mono/sources/), {anims} AnimationClips, squelettes.",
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
    store_app_icon(manifest, out_dir, find_icon_in_dir(src_dir))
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
    extract_media(env, out_dir, "data", manifest["audio"], manifest["fonts"], manifest["animations"],
                  skipped, resource_dir=os.path.dirname(data_path))
    anims = sum(1 for o in env.objects if o.type.name == "AnimationClip")
    h = manifest["ui"]["hierarchy"]
    mapped = sum(1 for m in manifest["models"] if m.get("renderer_mapped"))
    manifest["notes"] = [
        f"data.unity3d (seule source Unity du XAPK) : {len(manifest['ui']['sprites'])} sprites UI, {len(manifest['ui']['textures'])} textures, {len(manifest['ui']['texts'])} TextAssets, {len(materials_meta)} materiaux, {len(manifest['models'])} modeles GLB ({mapped} rattaches a un renderer, {len(manifest['models']) - mapped} avec le materiau atlas par defaut {DEFAULT_TV_EMPIRE_MATERIAL}).",
        "Modeles : glTF 2.0 binaire (positions, normales, UV, couleurs de sommets, une primitive par materiau, materiaux + atlas relatifs ../textures/).",
        f"Interfaces : ui/hierarchy.json ({h.get('canvas_count', 0)} Canvas, {h.get('nodes', 0)} noeuds, {h.get('rect_transforms', 0)} RectTransform) et ui/text/ ({len(manifest['ui']['texts'])} TextAssets).",
        extract_media_note(manifest),
        f"Non converti : prefabs UI, scripts IL2CPP, squelettes ; {anims} AnimationClips copiees en donnees brutes, non decodees en pistes.",
        f"Assets non exportes : {len(skipped)} (textures 0x0 sans pixels ou erreurs ; voir skipped).",
    ]
    return _finalize_manifest(out_dir, manifest, skipped)


def main():
    parser = argparse.ArgumentParser(description="Extrait les assets APK/XAPK (ou leur decompilation) en PNG, GLB, audio, polices et animations pour Godot.")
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
