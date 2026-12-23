#!/usr/bin/env python3
"""Nettoie le cache d'import Godot des fichiers qui ne sont plus référencés.

Godot/.godot/imported garde les anciens fichiers importés (scènes, textures, .md5)
après la suppression d'assets. Ce script compare le contenu du cache aux chemins
res://.godot/imported/... déclarés par les fichiers .import du projet.

Sans --prune : diagnostic seulement, aucune suppression.
Avec --prune : supprime les fichiers du cache non référencés (les fichiers
référencés ne sont jamais touchés).

Exemple :
    python tools/clean_godot_cache.py
    python tools/clean_godot_cache.py --prune
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

IMPORT_REF_RE = re.compile(r'res://\.godot/imported/([^"\]]+)')


def main() -> int:
    parser = argparse.ArgumentParser(description="Nettoie Godot/.godot/imported des fichiers non référencés.")
    parser.add_argument("--project", default=str(Path(__file__).resolve().parent.parent / "Godot"),
                        help="dossier du projet Godot (défaut : Godot/ à la racine du dépôt)")
    parser.add_argument("--prune", action="store_true",
                        help="supprime les fichiers non référencés (sans cette option : diagnostic seulement)")
    args = parser.parse_args()

    root = Path(args.project).resolve()
    imported_dir = root / ".godot" / "imported"
    if not imported_dir.is_dir():
        print("Aucun cache à nettoyer : %s est absent." % imported_dir)
        return 0

    refs: set[str] = set()
    import_files = 0
    for import_file in root.rglob("*.import"):
        if ".godot" in import_file.parts:
            continue
        import_files += 1
        try:
            text = import_file.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        refs.update(IMPORT_REF_RE.findall(text))

    files = {p.name: p for p in imported_dir.iterdir() if p.is_file()}
    unused = [p for name, p in files.items() if name not in refs]
    missing = sorted(refs - set(files))
    unused_bytes = sum(p.stat().st_size for p in unused)
    referenced_bytes = sum(files[name].stat().st_size for name in files if name in refs)
    print("Fichiers .import hors .godot : %d" % import_files)
    print("Fichiers importés référencés : %d (%.1f Mo) | présents : %d | manquants : %d" % (
        len(refs), referenced_bytes / 1048576, len(refs) - len(missing), len(missing)))
    print("Fichiers du cache : %d | non référencés : %d (%.1f Mo)" % (
        len(files), len(unused), unused_bytes / 1048576))
    if missing:
        print("Attention : %d fichier(s) référencé(s) absent(s) du cache (relancez godot --import)." % len(missing))

    if not args.prune:
        if unused:
            print("Simulation : relancez avec --prune pour supprimer ces %d fichiers." % len(unused))
        else:
            print("Rien à nettoyer.")
        return 0

    removed = 0
    removed_bytes = 0
    for path in unused:
        try:
            size = path.stat().st_size
            path.unlink()
            removed += 1
            removed_bytes += size
        except OSError as exc:
            print("Impossible de supprimer %s : %s" % (path, exc))
    print("%d fichier(s) supprimé(s) (%.1f Mo)." % (removed, removed_bytes / 1048576))
    return 0 if removed or not unused else 1


if __name__ == "__main__":
    raise SystemExit(main())
