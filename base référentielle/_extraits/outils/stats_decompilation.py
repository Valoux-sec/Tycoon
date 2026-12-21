"""Compte les fichiers et tailles du dossier _decompilation (résumé lisible)."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "_decompilation"


def dir_stats(path: Path) -> tuple[int, int]:
    files = 0
    size = 0
    if not path.exists():
        return 0, 0
    for base, _dirs, names in os.walk(path):
        for name in names:
            files += 1
            try:
                size += os.path.getsize(os.path.join(base, name))
            except OSError:
                pass
    return files, size


def main() -> int:
    summary = {}
    for app in sorted(p for p in ROOT.iterdir() if p.is_dir() and not p.name.startswith("_")):
        entry = {}
        racine = [p for p in app.iterdir() if p.is_file()]
        if racine:
            entry["(racine)"] = {
                "files": len(racine),
                "bytes": sum(p.stat().st_size for p in racine),
            }
        for part in sorted(p for p in app.iterdir() if p.is_dir()):
            files, size = dir_stats(part)
            entry[part.name] = {"files": files, "bytes": size}
        summary[app.name] = entry
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    print()
    total_files = 0
    total_bytes = 0
    for app, parts in summary.items():
        af = sum(v["files"] for v in parts.values())
        ab = sum(v["bytes"] for v in parts.values())
        total_files += af
        total_bytes += ab
        print(f"{app}: {af} fichier{'s' if af > 1 else ''}, {ab / 1e6:.1f} Mo")
    print(f"TOTAL: {total_files} fichiers, {total_bytes / 1e9:.2f} Go")
    print("Rappel : faux-aptoide-games_1.23.4 est l'ancienne application Aptoide "
          "(trois faux APK identiques), pas un jeu.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
