#!/usr/bin/env python3
"""Décompile tous les APK/XAPK de référence (apktool + jadx + Il2CppDumper ou ILSpy Mono).

Sortie : base référentielle/_decompilation/<nom du fichier>/
  _apks/           APK de base, splits et manifest.json extraits du XAPK
  apktool/         AndroidManifest.xml, res/, smali*/, assets/ et lib/ de l'APK de base
  apktool_<id>/    chaque split du XAPK décompilé (UnityDataAssetPack, config.arm64_v8a...)
  apktool_config/  split de configuration du XAPK Lumber Inc (config.armeabi_v7a.apk)
  jadx/sources/    code Java/Kotlin décompilé (APK de base)
  il2cpp/          dump.cs, il2cpp.h, script.json, stringliteral.json, DummyDll/
  mono/            jeux Unity Mono : Managed/ (DLL du jeu) et sources/ (C# décompilé
                   par ILSpy) — Empire TV Tycoon, Unity 5.5.0f3
  _journaux/       journaux des outils (dans <sortie>/_journaux/)

Les trois anciens fichiers hotel-empire-tycoon.apk, idle-police-tycoon.apk et
police-chief.apk étaient identiques octet pour octet (application Aptoide Games
1.23.4) : ils sont rangés dans base référentielle/_faux_aptoide/ et décompilés une
seule fois sous _decompilation/faux-aptoide-games_1.23.4/.

Prérequis dans le PATH : apktool, jadx, dotnet (runtime .NET 8) ; le dumper est fourni
dans _extraits/outils/il2cppdumper/ (fork c01ns v108.0, métadonnées IL2CPP 16 à 108)
et ILSpy (ilspycmd) dans _extraits/outils/ilspycmd/ pour les jeux Unity Mono.

Usage :
  python decompiler_apks_reference.py             # saute les étapes déjà faites
  python decompiler_apks_reference.py --force     # refait tout
  python decompiler_apks_reference.py --only hotel
      cibles : prison, lumber, hotel, idlepolice, policechief, empiretv, tvempire,
      fauxaptoide, ou un nom de fichier APK/XAPK
  python decompiler_apks_reference.py --sortie dossier_temporaire
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

OUTILS = Path(__file__).resolve().parent
REF = OUTILS.parent.parent
DECOMP = REF / "_decompilation"
JOURNAUX = DECOMP / "_journaux"
DUMPER = OUTILS / "il2cppdumper" / "Il2CppDumper.dll"
ILSPY_DIR = OUTILS / "ilspycmd"

# Anciens faux fichiers : trois copies identiques de l'application Aptoide Games.
APTOIDE_DOSSIER = REF / "_faux_aptoide"
APTOIDE_FAUX = "hotel-empire-tycoon.apk"
APTOIDE_DOUBLONS = ("idle-police-tycoon.apk", "police-chief.apk")
APTOIDE_SORTIE = "faux-aptoide-games_1.23.4"

PRISON = "prison-empire-tycoon-mod_4.6.1-an1.com.apk"
LUMBER = "Idle+Lumber+Empire_+Tycoon+Inc_1.13.4_APKPure.xapk"
HOTEL = "hotel-empire-tycoon_4.4.0_APKPure.xapk"
IDLE_POLICE = "idle-police-tycoon_1.3_APKPure.xapk"
POLICE_CHIEF = "police-chief_0.1.259_APKPure.xapk"
EMPIRE_TV = "empire-tv-tycoon_1.3_APTOIDE.apk"
TV_EMPIRE = "tv-empire-tycoon_1.29_APKPure.xapk"


def sha256(chemin: Path) -> str:
    h = hashlib.sha256()
    with open(chemin, "rb") as f:
        for bloc in iter(lambda: f.read(1 << 20), b""):
            h.update(bloc)
    return h.hexdigest()


def outil(nom: str) -> str:
    chemin = shutil.which(nom)
    if not chemin:
        raise SystemExit(f"Outil introuvable dans le PATH : {nom}")
    return chemin


def executer(cmd: list[str], journal: str, env: dict[str, str] | None = None,
             codes_ok: tuple[int, ...] = (0,)) -> int:
    JOURNAUX.mkdir(parents=True, exist_ok=True)
    with open(JOURNAUX / journal, "w", encoding="utf-8", errors="replace") as log:
        code = subprocess.run(
            cmd, cwd=str(REF), stdin=subprocess.DEVNULL,
            stdout=log, stderr=subprocess.STDOUT, env=env,
        ).returncode
    if code not in codes_ok:
        raise SystemExit(
            f"Échec (code {code}) : {' '.join(cmd)} — voir {JOURNAUX / journal}"
        )
    print(f"  {journal} : code {code}" + ("" if code == 0 else " (avertissements, sortie acceptée)"))
    return code


def apktool(apk: Path, sortie: Path, journal: str, force: bool) -> None:
    if not force and (sortie / "apktool.yml").exists():
        print(f"  apktool : déjà fait ({sortie.relative_to(DECOMP)})")
        return
    executer([outil("apktool"), "d", "-f", str(apk), "-o", str(sortie)], journal)


def jadx(apk: Path, sortie: Path, journal: str, force: bool) -> None:
    if not force and (sortie / "sources").is_dir():
        print(f"  jadx : déjà fait ({sortie.relative_to(DECOMP)})")
        return
    env = os.environ.copy()
    env["JAVA_OPTS"] = "-Xmx8g"
    # jadx retourne 3 quand il termine avec des classes/méthodes non décompilées
    # (« finished with errors ») : la sortie reste exploitable, on la vérifie.
    executer([outil("jadx"), "--no-res", "-j", "8", "-d", str(sortie), str(apk)],
             journal, env, codes_ok=(0, 3))
    if not (sortie / "sources").is_dir():
        raise SystemExit(f"jadx n'a pas produit {sortie / 'sources'} — voir {JOURNAUX / journal}")


def extraire_membre(apk: Path, membre: str, dest: Path) -> None:
    with zipfile.ZipFile(apk) as z, z.open(membre) as src, open(dest, "wb") as dst:
        shutil.copyfileobj(src, dst)


def il2cpp(apk_lib: Path, membre_lib: str, apk_meta: Path, membre_meta: str,
           sortie: Path, journal: str, force: bool) -> None:
    if not force and (sortie / "dump.cs").exists():
        print(f"  il2cpp : déjà fait ({sortie.relative_to(DECOMP)})")
        return
    if not DUMPER.exists():
        raise SystemExit(f"Il2CppDumper introuvable : {DUMPER}")
    outil("dotnet")
    with tempfile.TemporaryDirectory(prefix="il2cppdumper_") as tmp:
        lib = Path(tmp) / "libil2cpp.so"
        meta = Path(tmp) / "global-metadata.dat"
        extraire_membre(apk_lib, membre_lib, lib)
        extraire_membre(apk_meta, membre_meta, meta)
        sortie.mkdir(parents=True, exist_ok=True)
        executer(["dotnet", str(DUMPER), str(lib), str(meta), str(sortie)], journal)
    if not (sortie / "dump.cs").exists():
        raise SystemExit(f"Il2CppDumper n'a pas produit {sortie / 'dump.cs'} — voir {JOURNAUX / journal}")


def ilspy_exe() -> str:
    """Exécutable ILSpy (ilspycmd) installé dans outils/ilspycmd (ou dans le PATH)."""
    installes = sorted(ILSPY_DIR.rglob("ilspycmd.exe")) if ILSPY_DIR.is_dir() else []
    if installes:
        return str(installes[-1])
    chemin = shutil.which("ilspycmd")
    if chemin:
        return chemin
    raise SystemExit(
        "ILSpy introuvable : installer ilspycmd avec "
        f'dotnet tool install ilspycmd --tool-path "{ILSPY_DIR}"'
    )


def mono_ilspy(apk: Path, sortie: Path, journal: str, force: bool) -> None:
    """Jeu Unity Mono : extrait assets/bin/Data/Managed/*.dll et décompile le code C#."""
    dll_dir = sortie / "Managed"
    sources = sortie / "sources"
    with zipfile.ZipFile(apk) as z:
        membres = [n for n in z.namelist()
                   if n.startswith("assets/bin/Data/Managed/") and n.endswith(".dll")]
    if not membres:
        print("  ilspy : pas de DLL Managed, étape ignorée")
        return
    noms_dll = {Path(m).name for m in membres}
    jeux = [nom for nom in ("Assembly-CSharp.dll", "Assembly-CSharp-firstpass.dll",
                            "Assembly-UnityScript.dll", "Assembly-UnityScript-firstpass.dll")
            if nom in noms_dll]
    if not force and jeux and all(
            (sources / Path(nom).stem / f"{Path(nom).stem}.csproj").is_file() for nom in jeux):
        print(f"  ilspy : déjà fait ({sortie.relative_to(DECOMP)})")
        return
    dll_dir.mkdir(parents=True, exist_ok=True)
    for membre in membres:
        extraire_membre(apk, membre, dll_dir / Path(membre).name)
    exe = ilspy_exe()
    for nom in jeux:
        dll = dll_dir / nom
        dossier = sources / dll.stem
        dossier.mkdir(parents=True, exist_ok=True)
        executer([exe, "-p", "-r", str(dll_dir), "-o", str(dossier), str(dll)],
                 f"{journal}_ilspy_{dll.stem}.log")
    print(f"  ilspy : {len(membres)} DLL extraites dans {dll_dir.relative_to(DECOMP)}")


def traiter_prison(force: bool) -> None:
    apk = REF / PRISON
    app = DECOMP / PRISON
    print(f"== {PRISON}")
    apktool(apk, app / "apktool", "prison_apktool.log", force)
    jadx(apk, app / "jadx", "prison_jadx.log", force)
    il2cpp(apk, "lib/arm64-v8a/libil2cpp.so",
           apk, "assets/bin/Data/Managed/Metadata/global-metadata.dat",
           app / "il2cpp", "il2cpp_prison.log", force)


def traiter_lumber(force: bool) -> None:
    xapk = REF / LUMBER
    app = DECOMP / LUMBER
    apks = app / "_apks"
    base = apks / "com.lumber.inc.apk"
    config = apks / "config.armeabi_v7a.apk"
    print(f"== {LUMBER}")
    if force or not base.exists() or not config.exists():
        apks.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(xapk) as z:
            for membre in ("com.lumber.inc.apk", "config.armeabi_v7a.apk", "manifest.json", "icon.png"):
                z.extract(membre, apks)
    apktool(base, app / "apktool", "lumber_apktool.log", force)
    apktool(config, app / "apktool_config", "lumber_apktool_config.log", force)
    jadx(base, app / "jadx", "lumber_jadx.log", force)
    il2cpp(config, "lib/armeabi-v7a/libil2cpp.so",
           base, "assets/bin/Data/Managed/Metadata/global-metadata.dat",
           app / "il2cpp", "il2cpp_lumber.log", force)


def extraire_xapk(xapk: Path, apks: Path, force: bool) -> dict:
    """Extrait les APK, manifest.json et icon.png du XAPK ; renvoie le manifeste."""
    manifest_path = apks / "manifest.json"
    if not force and manifest_path.exists():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        if all((apks / s["file"]).is_file() for s in manifest.get("split_apks", [])):
            print(f"  _apks : déjà extrait ({apks.relative_to(DECOMP)})")
            return manifest
    apks.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(xapk) as z:
        for membre in z.namelist():
            if membre.endswith(".apk") or membre in ("manifest.json", "icon.png"):
                z.extract(membre, apks)
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    for s in manifest.get("split_apks", []):
        if not (apks / s["file"]).is_file():
            raise SystemExit(f"{s['file']} manquant après extraction de {xapk.name}")
    return manifest


def traiter_xapk(nom: str, cle: str, force: bool) -> None:
    """XAPK générique : APK de base, tous les splits et dump IL2CPP s'il y a lieu."""
    xapk = REF / nom
    if not xapk.is_file():
        raise SystemExit(f"Fichier absent : {xapk}")
    app = DECOMP / nom
    apks = app / "_apks"
    print(f"== {nom}")
    manifest = extraire_xapk(xapk, apks, force)
    entrees = manifest.get("split_apks") or []
    base = next((apks / e["file"] for e in entrees if e.get("id") == "base"), None)
    if base is None or not base.is_file():
        raise SystemExit(f"APK de base introuvable dans {nom} (manifest.json)")
    apktool(base, app / "apktool", f"{cle}_apktool.log", force)
    jadx(base, app / "jadx", f"{cle}_jadx.log", force)
    for e in entrees:
        if e.get("id") == "base":
            continue
        ident = str(e["id"]).replace(".", "_")
        apktool(apks / e["file"], app / f"apktool_{ident}", f"{cle}_apktool_{ident}.log", force)
    # IL2CPP : libil2cpp.so dans un split (arm64-v8a prioritaire), métadonnées dans un APK.
    libs: dict[str, tuple[Path, str]] = {}
    meta: tuple[Path, str] | None = None
    for e in entrees:
        apk = apks / e["file"]
        with zipfile.ZipFile(apk) as z:
            noms = z.namelist()
        for abi in ("arm64-v8a", "armeabi-v7a", "x86_64", "x86"):
            membre = f"lib/{abi}/libil2cpp.so"
            if membre in noms and abi not in libs:
                libs[abi] = (apk, membre)
        if meta is None:
            for n in noms:
                if n.endswith("global-metadata.dat"):
                    meta = (apk, n)
                    break
    abi = next((a for a in ("arm64-v8a", "armeabi-v7a", "x86_64", "x86") if a in libs), None)
    if abi and meta:
        apk_lib, membre_lib = libs[abi]
        apk_meta, membre_meta = meta
        print(f"  il2cpp : {membre_lib} ({abi}) + {membre_meta}")
        il2cpp(apk_lib, membre_lib, apk_meta, membre_meta, app / "il2cpp", f"il2cpp_{cle}.log", force)
    else:
        print("  il2cpp : pas de libil2cpp.so ou de global-metadata.dat, étape ignorée")


def traiter_empiretv(force: bool) -> None:
    """Empire TV Tycoon (Aptoide) : APK simple Unity 5.5.0f3 Mono."""
    apk = REF / EMPIRE_TV
    if not apk.is_file():
        raise SystemExit(f"Fichier absent : {apk}")
    app = DECOMP / EMPIRE_TV
    print(f"== {EMPIRE_TV}")
    apktool(apk, app / "apktool", "empiretv_apktool.log", force)
    jadx(apk, app / "jadx", "empiretv_jadx.log", force)
    # Unity Mono (libmono.so, pas de libil2cpp.so ni de global-metadata.dat) : le code
    # C# du jeu est dans assets/bin/Data/Managed/*.dll ; Il2CppDumper ne s'applique pas.
    mono_ilspy(apk, app / "mono", "empiretv", force)


def traiter_aptoide(force: bool) -> None:
    principal = APTOIDE_DOSSIER / APTOIDE_FAUX
    if not principal.is_file():
        raise SystemExit(f"Faux APK Aptoide introuvable : {principal}")
    empreinte = sha256(principal)
    for doublon in APTOIDE_DOUBLONS:
        chemin = APTOIDE_DOSSIER / doublon
        if chemin.is_file() and sha256(chemin) != empreinte:
            raise SystemExit(f"{doublon} diffère de {APTOIDE_FAUX} : il faut aussi le décompiler séparément.")
    app = DECOMP / APTOIDE_SORTIE
    print(f"== {APTOIDE_SORTIE} (anciens faux fichiers {APTOIDE_FAUX}, {', '.join(APTOIDE_DOUBLONS)})")
    apktool(principal, app / "apktool", "aptoide_apktool.log", force)
    jadx(principal, app / "jadx", "aptoide_jadx.log", force)


# (nom court, alias reconnus par --only, fonction)
CIBLES = (
    ("prison", (PRISON, "prison", "prison-empire-tycoon"), traiter_prison),
    ("lumber", (LUMBER, "lumber", "com.lumber.inc.apk", "config.armeabi_v7a.apk"), traiter_lumber),
    ("hotel", (HOTEL, "hotel", "hotel-empire-tycoon"), lambda f: traiter_xapk(HOTEL, "hotel", f)),
    ("idlepolice", (IDLE_POLICE, "idlepolice", "idle-police", "idle_police"),
     lambda f: traiter_xapk(IDLE_POLICE, "idle_police", f)),
    ("policechief", (POLICE_CHIEF, "policechief", "police-chief", "police_chief"),
     lambda f: traiter_xapk(POLICE_CHIEF, "police_chief", f)),
    ("empiretv", (EMPIRE_TV, "empiretv", "empire-tv", "empire_tv"), traiter_empiretv),
    ("tvempire", (TV_EMPIRE, "tvempire", "tv-empire", "tv_empire"),
     lambda f: traiter_xapk(TV_EMPIRE, "tv_empire", f)),
    ("fauxaptoide", (APTOIDE_SORTIE, "fauxaptoide", "faux-aptoide", "aptoide"), traiter_aptoide),
)


def main() -> int:
    global DECOMP, JOURNAUX
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--force", action="store_true", help="refait les étapes déjà présentes")
    parser.add_argument("--only", help="filtre : prison, lumber, hotel, idlepolice, policechief, "
                                       "empiretv, tvempire, fauxaptoide, ou un nom de fichier APK/XAPK")
    parser.add_argument("--sortie", help="dossier de sortie (défaut : base référentielle/_decompilation)")
    args = parser.parse_args()
    if args.sortie:
        DECOMP = Path(args.sortie).resolve()
        JOURNAUX = DECOMP / "_journaux"
    DECOMP.mkdir(parents=True, exist_ok=True)
    cibles = list(CIBLES)
    if args.only:
        filtre = args.only.lower()
        exacts = [c for c in CIBLES if any(filtre == a.lower() for a in c[1])]
        if exacts:
            cibles = exacts
        else:
            cibles = [c for c in CIBLES if any(filtre in a.lower() for a in c[1])]
            if len(cibles) > 1:
                noms = ", ".join(c[0] for c in cibles)
                raise SystemExit(f"--only {args.only} est ambigu ({noms}) : préciser la cible.")
    for _cle, alias, fonction in cibles:
        fonction(args.force)
    print("Terminé. Résumé des tailles : python stats_decompilation.py")
    return 0


if __name__ == "__main__":
    sys.exit(main())
