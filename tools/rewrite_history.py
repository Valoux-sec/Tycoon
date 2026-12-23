#!/usr/bin/env python3
"""Prépare et exécute une réécriture de l'historique Git pour retirer les gros fichiers.

Cibles retirées de tout l'historique (toutes branches, tout le stash) :
  - Godot/assets/apk/ (dataset APK, ~717 Mo de blobs Git + ~650 Mo d'objets LFS) ;
  - les 52 GLB supprimés de Godot/assets/ (hors APK) et leurs fichiers .glb.import ;
  - les chemins supplémentaires passés par --extra-path.

Sans --execute : affiche le plan, les cibles et les mesures AVANT, sans rien modifier.
Avec --execute :
  1. crée une sauvegarde (bundle de toutes les refs + copie des objets LFS locaux) ;
  2. réécrit l'historique avec git filter-repo (--force, --invert-paths, --prune-empty never) ;
  3. ré-ajoute le remote origin (sans fetch) et supprime les refs distantes obsolètes ;
  4. nettoie (reflogs, gc) et supprime les objets LFS locaux devenus inutiles ;
  5. vérifie AVANT/APRÈS (arbres des branches, HEAD, commits, cibles absentes, tailles, LFS).
Le script ne pousse JAMAIS sur le dépôt distant.

Restauration : python tools/rewrite_history.py --restore <dossier-de-sauvegarde>
Prérequis : Python 3.8+, git, git-filter-repo (python -m pip install --user git-filter-repo).
Exemple : python tools/rewrite_history.py --execute
"""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

APK_PATH = "Godot/assets/apk/"
ASSETS_ROOT = "Godot/assets/"
GIT_DIR = ".git"

# Liste figée le 2026-12-23 : GLB supprimés de Godot/assets/ (hors APK) qui restent
# présents dans l'historique (notamment sur la branche main) et leurs .glb.import.
DELETED_GLBS = (
    "Godot/assets/kenney/cars/ambulance.glb",
    "Godot/assets/kenney/cars/delivery.glb",
    "Godot/assets/kenney/cars/hatchback-sports.glb",
    "Godot/assets/kenney/cars/sedan.glb",
    "Godot/assets/kenney/cars/suv-luxury.glb",
    "Godot/assets/kenney/cars/suv.glb",
    "Godot/assets/kenney/cars/taxi.glb",
    "Godot/assets/kenney/cars/van.glb",
    "Godot/assets/kenney/commercial/building-b.glb",
    "Godot/assets/kenney/commercial/building-c.glb",
    "Godot/assets/kenney/commercial/building-f.glb",
    "Godot/assets/kenney/commercial/building-i.glb",
    "Godot/assets/kenney/commercial/building-j.glb",
    "Godot/assets/kenney/commercial/building-k.glb",
    "Godot/assets/kenney/commercial/building-l.glb",
    "Godot/assets/kenney/commercial/building-m.glb",
    "Godot/assets/kenney/commercial/building-n.glb",
    "Godot/assets/kenney/commercial/building-skyscraper-a.glb",
    "Godot/assets/kenney/commercial/building-skyscraper-b.glb",
    "Godot/assets/kenney/commercial/building-skyscraper-c.glb",
    "Godot/assets/kenney/commercial/building-skyscraper-d.glb",
    "Godot/assets/kenney/commercial/building-skyscraper-e.glb",
    "Godot/assets/kenney/furniture/kitchenCabinetDrawer.glb",
    "Godot/assets/kenney/furniture/lampRoundFloor.glb",
    "Godot/assets/kenney/furniture/lampSquareFloor.glb",
    "Godot/assets/kenney/furniture/sideTable.glb",
    "Godot/assets/kenney/furniture/trashcan.glb",
    "Godot/assets/kenney/nature/rock_largeA.glb",
    "Godot/assets/kenney/nature/rock_largeB.glb",
    "Godot/assets/kenney/nature/rock_largeC.glb",
    "Godot/assets/kenney/nature/rock_largeD.glb",
    "Godot/assets/kenney/nature/rock_largeE.glb",
    "Godot/assets/kenney/nature/rock_largeF.glb",
    "Godot/assets/kenney/nature/rock_smallD.glb",
    "Godot/assets/kenney/nature/rock_smallH.glb",
    "Godot/assets/kenney/nature/tree_cone.glb",
    "Godot/assets/kenney/nature/tree_cone_dark.glb",
    "Godot/assets/kenney/nature/tree_pineRoundA.glb",
    "Godot/assets/kenney/nature/tree_pineTallA_detailed.glb",
    "Godot/assets/kenney/nature/tree_pineTallB_detailed.glb",
    "Godot/assets/kenney/nature/tree_pineTallC_detailed.glb",
    "Godot/assets/kenney/roads/construction-cone.glb",
    "Godot/assets/kenney/roads/construction-fence.glb",
    "Godot/assets/kenney/suburban/building-type-e.glb",
    "Godot/assets/sculpta/aframe_sign.glb",
    "Godot/assets/sculpta/bike_rack.glb",
    "Godot/assets/sculpta/lot_delivery.glb",
    "Godot/assets/sculpta/lot_parking.glb",
    "Godot/assets/sculpta/map_greenery.glb",
    "Godot/assets/sculpta/map_ground.glb",
    "Godot/assets/sculpta/map_skyline.glb",
    "Godot/assets/sculpta/map_street.glb",
)



def run_git(repo: Path, *args: str, check: bool = True, binary: bool = False) -> subprocess.CompletedProcess:
    cmd = ["git", "-C", str(repo), *[str(a) for a in args]]
    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=not binary)
    if check and res.returncode != 0:
        err = res.stderr.decode("utf-8", "replace") if binary else res.stderr
        raise RuntimeError("git %s a échoué : %s" % (" ".join(args), err.strip()))
    return res


def git_out(repo: Path, *args: str) -> str:
    return run_git(repo, *args).stdout.strip()


def fmt_bytes(n: float) -> str:
    if n >= 1024 ** 3:
        return "%.2f Go" % (n / 1024 ** 3)
    if n >= 1024 ** 2:
        return "%.1f Mo" % (n / 1024 ** 2)
    if n >= 1024:
        return "%.1f Ko" % (n / 1024)
    return "%d o" % n


def dir_size(path: Path) -> int:
    if not path.exists():
        return 0
    total = 0
    for root, _dirs, files in os.walk(path):
        for name in files:
            try:
                total += os.path.getsize(os.path.join(root, name))
            except OSError:
                pass
    return total


def is_target_path(path: str, targets: list[str]) -> bool:
    if path in targets:
        return True
    for target in targets:
        if target.endswith("/") and path.startswith(target):
            return True
    return False


def compute_targets(extra_paths: list[str]) -> list[str]:
    """Construit la liste figée des chemins à retirer (dossier APK + GLB supprimés + extras)."""
    targets: list[str] = [APK_PATH]
    for glb in DELETED_GLBS:
        targets.append(glb)
        targets.append(glb + ".import")
    for extra in extra_paths:
        extra = extra.replace("\\", "/").lstrip("/")
        if extra and extra not in targets:
            targets.append(extra)
    return targets


def tree_entries(repo: Path, ref: str) -> list[tuple[str, bytes]]:
    raw = run_git(repo, "ls-tree", "-r", "-z", "--full-tree", ref, binary=True).stdout
    entries: list[tuple[str, bytes]] = []
    for item in raw.split(b"\0"):
        if not item:
            continue
        _meta, path_b = item.split(b"\t", 1)
        entries.append((path_b.decode("utf-8", "surrogateescape"), item))
    return entries


def blob_infos(repo: Path, targets: list[str]) -> dict:
    """Blobs uniques atteignables depuis toutes les refs : tailles, chemins cibles et pointeurs LFS."""
    out = run_git(repo, "rev-list", "--objects", "--all").stdout
    oid_path: dict[str, str] = {}
    target_paths_reachable = 0
    for line in out.splitlines():
        if " " not in line:
            continue
        oid, path = line.split(" ", 1)
        if is_target_path(path, targets):
            target_paths_reachable += 1
        if oid not in oid_path:
            oid_path[oid] = path
    if not oid_path:
        return {"blobs": {}, "lfs": {}, "target_paths_reachable": 0}
    p = subprocess.Popen(
        ["git", "-C", str(repo), "cat-file", "--batch-check=%(objectname) %(objecttype) %(objectsize)"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
    )
    outb, _ = p.communicate("\n".join(oid_path.keys()) + "\n")
    blobs: dict[str, tuple[int, str]] = {}
    for line in outb.splitlines():
        parts = line.split()
        if len(parts) != 3 or parts[1] != "blob":
            continue
        blobs[parts[0]] = (int(parts[2]), oid_path.get(parts[0], ""))

    # Pointeurs Git LFS : petits blobs texte commençant par l'en-tête LFS.
    candidates = [oid for oid, (size, _path) in blobs.items() if size < 2048]
    lfs: dict[str, tuple[str, int]] = {}
    if candidates:
        p = subprocess.Popen(["git", "-C", str(repo), "cat-file", "--batch"],
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        data, _ = p.communicate(("\n".join(candidates) + "\n").encode())
        pos = 0
        for _oid in candidates:
            nl = data.find(b"\n", pos)
            if nl < 0:
                break
            header = data[pos:nl].decode("utf-8", "replace").split()
            pos = nl + 1
            if len(header) < 3 or header[1] != "blob":
                continue
            size = int(header[2])
            content = data[pos:pos + size]
            pos += size + 1
            if not content.startswith(b"version https://git-lfs.github.com/spec/v1"):
                continue
            lfs_oid = ""
            lfs_size = 0
            for line in content.decode("utf-8", "replace").splitlines():
                if line.startswith("oid sha256:"):
                    lfs_oid = line.split(":", 1)[1].strip()
                elif line.startswith("size "):
                    lfs_size = int(line.split()[1])
            if lfs_oid:
                lfs[_oid] = (lfs_oid, lfs_size)
    return {"blobs": blobs, "lfs": lfs, "target_paths_reachable": target_paths_reachable}


def local_lfs_objects(repo: Path) -> dict[str, tuple[int, Path]]:
    base = repo / GIT_DIR / "lfs" / "objects"
    result: dict[str, tuple[int, Path]] = {}
    if not base.is_dir():
        return result
    for root, _dirs, files in os.walk(base):
        for name in files:
            if len(name) != 64 or any(c not in "0123456789abcdef" for c in name):
                continue
            path = Path(root) / name
            try:
                result[name] = (path.stat().st_size, path)
            except OSError:
                pass
    return result


def make_snapshot(repo: Path, targets: list[str]) -> dict:
    git_dir = repo / GIT_DIR
    snap: dict = {
        "head_commit": git_out(repo, "rev-parse", "HEAD"),
        "head_tree": git_out(repo, "rev-parse", "HEAD^{tree}"),
    }
    current = run_git(repo, "symbolic-ref", "--quiet", "--short", "HEAD", check=False)
    snap["current_branch"] = current.stdout.strip() or None
    branches: dict[str, dict] = {}
    for branch in git_out(repo, "for-each-ref", "--format=%(refname:short)", "refs/heads").splitlines():
        entries = tree_entries(repo, "refs/heads/" + branch)
        kept = [raw for path, raw in entries if not is_target_path(path, targets)]
        branches[branch] = {
            "commit": git_out(repo, "rev-parse", "refs/heads/" + branch),
            "tree": git_out(repo, "rev-parse", "refs/heads/" + branch + "^{tree}"),
            "kept_files": len(kept),
            "removed_files": len(entries) - len(kept),
            "filtered_sha256": hashlib.sha256(b"\0".join(kept)).hexdigest(),
        }
    snap["branches"] = branches
    snap["branch_commit_count"] = int(git_out(repo, "rev-list", "--branches", "--count"))
    snap["stash_entries"] = len([l for l in git_out(repo, "stash", "list").splitlines() if l.strip()])
    snap["stash_filtered_sha256"] = ""
    if snap["stash_entries"]:
        stash_entries = tree_entries(repo, "stash@{0}")
        stash_kept = [raw for path, raw in stash_entries if not is_target_path(path, targets)]
        snap["stash_filtered_sha256"] = hashlib.sha256(b"\0".join(stash_kept)).hexdigest()
    snap["tags"] = sorted(
        line.split()[0] for line in git_out(repo, "for-each-ref", "--format=%(refname)", "refs/tags").splitlines() if line.strip())
    remotes = git_out(repo, "remote").splitlines()
    snap["origin_url"] = git_out(repo, "remote", "get-url", "origin") if "origin" in remotes else None
    snap["remote_refs"] = len(git_out(repo, "for-each-ref", "--format=%(refname)", "refs/remotes").splitlines())

    infos = blob_infos(repo, targets)
    blobs = infos["blobs"]
    lfs_refs: dict[str, int] = {}
    for _blob_oid, (lfs_oid, lfs_size) in infos["lfs"].items():
        lfs_refs[lfs_oid] = lfs_size
    target_blobs = [(size, path) for size, path in blobs.values() if is_target_path(path, targets)]
    snap["blob_count"] = len(blobs)
    snap["blob_bytes"] = sum(size for size, _p in blobs.values())
    snap["target_blob_count"] = len(target_blobs)
    snap["target_blob_bytes"] = sum(size for size, _p in target_blobs)
    snap["target_paths_reachable"] = infos["target_paths_reachable"]
    snap["lfs_ref_oids"] = lfs_refs
    snap["lfs_ref_bytes"] = sum(lfs_refs.values())
    local_lfs = local_lfs_objects(repo)
    snap["lfs_local_bytes"] = sum(size for size, _p in local_lfs.values())
    snap["lfs_local_count"] = len(local_lfs)
    snap["_lfs_local_oids"] = set(local_lfs.keys())
    snap["sizes"] = {
        "git": dir_size(git_dir),
        "objects": dir_size(git_dir / "objects"),
        "lfs": dir_size(git_dir / "lfs"),
    }
    return snap


def public_snapshot(snap: dict) -> dict:
    return {k: v for k, v in snap.items() if not k.startswith("_")}


def print_metrics(title: str, snap: dict) -> None:
    print("=== %s ===" % title)
    print("Branches : %d | commits (branches) : %d | stash : %d" % (
        len(snap["branches"]), snap["branch_commit_count"], snap["stash_entries"]))
    print("Blobs Git uniques : %d (%s), dont cibles : %d (%s)" % (
        snap["blob_count"], fmt_bytes(snap["blob_bytes"]),
        snap["target_blob_count"], fmt_bytes(snap["target_blob_bytes"])))
    print("Objets LFS référencés : %d (%s) | cache LFS local : %d (%s)" % (
        len(snap["lfs_ref_oids"]), fmt_bytes(snap["lfs_ref_bytes"]),
        snap["lfs_local_count"], fmt_bytes(snap["lfs_local_bytes"])))
    print(".git : %s (objects %s, lfs %s)" % (
        fmt_bytes(snap["sizes"]["git"]), fmt_bytes(snap["sizes"]["objects"]), fmt_bytes(snap["sizes"]["lfs"])))
    if not snap.get("target_paths_reachable", 1):
        print("Cibles restantes dans l'historique : 0")
    else:
        print("Branches dont l'arbre de fin change : " + (", ".join(
            "%s (%d fichiers)" % (b, info["removed_files"])
            for b, info in sorted(snap["branches"].items()) if info["removed_files"]) or "aucune"))


def find_filter_repo(repo: Path) -> list[str] | None:
    exe = shutil.which("git-filter-repo")
    if exe:
        return [exe]
    try:
        if importlib.util.find_spec("git_filter_repo") is not None:
            return [sys.executable, "-m", "git_filter_repo"]
    except (ImportError, ValueError):
        pass
    res = subprocess.run(["git", "-C", str(repo), "filter-repo", "--version"],
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if res.returncode == 0:
        return ["git", "filter-repo"]
    return None


def create_backup(repo: Path, backup_dir: Path, snap: dict, targets: list[str]) -> None:
    backup_dir.mkdir(parents=True, exist_ok=True)
    bundle = backup_dir / "all-refs.bundle"
    run_git(repo, "bundle", "create", str(bundle), "--all")
    run_git(repo, "bundle", "verify", str(bundle))
    lfs_dir = repo / GIT_DIR / "lfs" / "objects"
    if lfs_dir.is_dir():
        shutil.copytree(lfs_dir, backup_dir / "lfs-objects")
    (backup_dir / "origin-url.txt").write_text((snap["origin_url"] or "") + "\n", encoding="utf-8")
    (backup_dir / "refs-before.txt").write_text(
        git_out(repo, "for-each-ref", "--format=%(refname) %(objectname) %(subject)") + "\n", encoding="utf-8")
    (backup_dir / "targets.txt").write_text("\n".join(targets) + "\n", encoding="utf-8")
    (backup_dir / "snapshot-before.json").write_text(
        json.dumps(public_snapshot(snap), indent=2, ensure_ascii=False, default=str) + "\n", encoding="utf-8")
    stash_list = git_out(repo, "stash", "list")
    if stash_list.strip():
        (backup_dir / "stash-list-before.txt").write_text(stash_list + "\n", encoding="utf-8")
        res = run_git(repo, "stash", "show", "-p", "--binary", "stash@{0}", check=False)
        if res.returncode == 0:
            (backup_dir / "stash-0.patch").write_text(res.stdout, encoding="utf-8")
        stash_reflog = repo / GIT_DIR / "logs" / "refs" / "stash"
        if stash_reflog.is_file():
            shutil.copy2(stash_reflog, backup_dir / "stash-reflog.txt")
    (backup_dir / "RESTORE.txt").write_text(
        "Sauvegarde créée avant la réécriture d'historique du %s.\n\n"
        "Contenu :\n"
        "  all-refs.bundle       toutes les refs d'origine (branches, stash, refs distantes)\n"
        "  lfs-objects/          tous les objets Git LFS locaux d'origine\n"
        "  refs-before.txt       hash de chaque ref avant réécriture\n"
        "  snapshot-before.json  mesures et empreintes des arbres avant réécriture\n"
        "  stash-reflog.txt      reflog du stash avant réécriture (si présent)\n"
        "  stash-0.patch         copie du diff du stash avant réécriture (si présent)\n\n"
        "Pour annuler la réécriture (tant que rien n'a été poussé) :\n"
        "  python tools/rewrite_history.py --repo <dépôt> --restore <ce dossier>\n"
        "  (ajouter --force-restore pour écraser des commits créés depuis la réécriture)\n\n"
        "Restauration manuelle équivalente :\n"
        "  1. git bundle unbundle <ce dossier>/all-refs.bundle\n"
        "  2. git update-ref <ref> <ancien hash> pour chaque ligne de refs-before.txt\n"
        "     (y compris refs/stash), puis copier stash-reflog.txt dans .git/logs/refs/stash\n"
        "  3. recopier lfs-objects/ dans .git/lfs/objects/\n"
        "  4. git reset --hard <branche courante>\n"
        "  5. expirer les reflogs (sauf refs/stash) puis git gc --prune=now\n\n"
        "Le dépôt distant d'origine n'est pas modifié par ce script.\n"
        % (datetime.now().isoformat(timespec="seconds")),
        encoding="utf-8",
    )


def prune_lfs(repo: Path, keep_oids: set[str]) -> tuple[int, int]:
    local = local_lfs_objects(repo)
    removed_count = 0
    removed_bytes = 0
    for oid, (size, path) in local.items():
        if oid in keep_oids:
            continue
        try:
            path.unlink()
            removed_count += 1
            removed_bytes += size
        except OSError:
            pass
    base = repo / GIT_DIR / "lfs" / "objects"
    if base.is_dir():
        for root, dirs, files in os.walk(base, topdown=False):
            if not dirs and not files and Path(root) != base:
                try:
                    os.rmdir(root)
                except OSError:
                    pass
    return removed_count, removed_bytes


def verify(before: dict, after: dict, repo: Path, prune_info: tuple[int, int]) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    checks: list[str] = []

    def check(cond: bool, msg: str) -> None:
        (checks if cond else errors).append(msg)

    check(set(before["branches"].keys()) == set(after["branches"].keys()),
          "les %d branches locales sont conservées" % len(before["branches"]))
    check(before["current_branch"] == after["current_branch"],
          "la branche courante est inchangée (%s)" % before["current_branch"])
    same_trees = True
    for branch, info_before in before["branches"].items():
        info_after = after["branches"].get(branch)
        if not info_after:
            same_trees = False
            continue
        if (info_before["filtered_sha256"] != info_after["filtered_sha256"]
                or info_before["kept_files"] != info_after["kept_files"]):
            same_trees = False
            errors.append("arbre filtré différent pour %s" % branch)
    check(same_trees, "contenu hors cibles identique pour chaque branche (fichiers conservés)")
    check(before["branch_commit_count"] == after["branch_commit_count"],
          "nombre de commits des branches inchangé (%d)" % before["branch_commit_count"])
    cur = before["current_branch"]
    if cur and before["branches"][cur]["removed_files"] == 0:
        check(before["head_tree"] == after["head_tree"], "arbre de HEAD identique (%s)" % before["head_tree"][:10])
    check(after["target_paths_reachable"] == 0, "plus aucun chemin cible dans l'historique réécrit")
    check(before["stash_entries"] == after["stash_entries"],
          "stash conservé (%d entrée(s))" % after["stash_entries"])
    if before["stash_entries"]:
        check(before["stash_filtered_sha256"] == after["stash_filtered_sha256"],
              "contenu du stash identique après réécriture")
    check(before["tags"] == after["tags"], "tags conservés (noms)")
    check(before["origin_url"] == after["origin_url"], "URL du remote origin conservée (sans fetch)")
    check(after["remote_refs"] == 0, "aucune ref distante obsolète locale")
    status = run_git(repo, "status", "--porcelain", "--untracked-files=no").stdout.strip()
    check(status == "", "arbre de travail propre (fichiers suivis)")
    if before["lfs_ref_oids"]:
        kept = set(after["lfs_ref_oids"].keys())
        local_after = after["_lfs_local_oids"]
        check(local_after <= kept, "cache LFS local : uniquement des objets encore référencés")
        disappeared = set(before["lfs_ref_oids"].keys()) - kept
        check(not (local_after & disappeared),
              "objets LFS retirés de l'historique absents du cache local (%d oids)" % len(disappeared))
        check(prune_info[0] > 0 or not disappeared,
              "objets LFS inutiles purgés : %d (%s)" % (prune_info[0], fmt_bytes(prune_info[1])))
        check(after["lfs_local_bytes"] <= before["lfs_local_bytes"], "taille du cache LFS réduite")
    check(after["blob_bytes"] < before["blob_bytes"],
          "blobs Git réduits : %s -> %s" % (fmt_bytes(before["blob_bytes"]), fmt_bytes(after["blob_bytes"])))
    check(after["sizes"]["objects"] < before["sizes"]["objects"],
          "dossier .git/objects réduit : %s -> %s" % (
              fmt_bytes(before["sizes"]["objects"]), fmt_bytes(after["sizes"]["objects"])))
    check(after["sizes"]["git"] < before["sizes"]["git"],
          ".git réduit : %s -> %s" % (fmt_bytes(before["sizes"]["git"]), fmt_bytes(after["sizes"]["git"])))
    return errors, checks


def print_report(errors: list[str], checks: list[str]) -> None:
    for msg in checks:
        print("  [OK]   " + msg)
    for msg in errors:
        print("  [FAIL] " + msg)


def expire_reflogs(repo: Path) -> None:
    """Expire tous les reflogs sauf celui de refs/stash, pour ne pas supprimer le stash."""
    refs = ["HEAD"]
    refs += [r for r in git_out(repo, "for-each-ref", "--format=%(refname)").splitlines() if r != "refs/stash"]
    for ref in refs:
        run_git(repo, "reflog", "expire", "--expire=now", ref, check=False)


def restore_backup(repo: Path, backup_dir: Path, force: bool) -> int:
    """Restaure refs, stash, objets et cache LFS depuis un dossier de sauvegarde."""
    bundle = backup_dir / "all-refs.bundle"
    refs_file = backup_dir / "refs-before.txt"
    snapshot_file = backup_dir / "snapshot-before.json"
    if not bundle.is_file() or not refs_file.is_file() or not snapshot_file.is_file():
        raise RuntimeError("sauvegarde incomplète (bundle, refs-before ou snapshot-before absent) : %s" % backup_dir)
    before = json.loads(snapshot_file.read_text(encoding="utf-8"))
    if before.get("lfs_local_count", 0) > 0 and not (backup_dir / "lfs-objects").is_dir():
        raise RuntimeError("sauvegarde incomplète : dossier lfs-objects/ absent")
    if before.get("stash_entries", 0) > 0 and not (backup_dir / "stash-reflog.txt").is_file():
        raise RuntimeError("sauvegarde incomplète : stash-reflog.txt absent")
    report_file = backup_dir / "report.json"
    if not force and report_file.is_file():
        report = json.loads(report_file.read_text(encoding="utf-8"))
        after = report.get("after") or {}
        drift = []
        for branch, info in (after.get("branches") or {}).items():
            got = run_git(repo, "rev-parse", "--verify", "refs/heads/" + branch, check=False)
            if got.returncode != 0 or got.stdout.strip() != info.get("commit"):
                drift.append(branch)
        if drift:
            print("ERREUR : ces branches diffèrent de l'état post-réécriture (commits ajoutés ou refs modifiées) : "
                  + ", ".join(sorted(drift)))
            print("Restauration refusée. Relancez avec --force-restore pour écraser ces changements.")
            return 2
    run_git(repo, "bundle", "unbundle", str(bundle))
    expected: dict[str, str] = {}
    for line in refs_file.read_text(encoding="utf-8").splitlines():
        parts = line.split(None, 2)
        if len(parts) >= 2 and parts[0].startswith("refs/"):
            expected[parts[0]] = parts[1]
            run_git(repo, "update-ref", "--no-deref", parts[0], parts[1])
    stash_reflog_src = backup_dir / "stash-reflog.txt"
    stash_reflog_dst = repo / GIT_DIR / "logs" / "refs" / "stash"
    if stash_reflog_src.is_file():
        stash_reflog_dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(stash_reflog_src, stash_reflog_dst)
    elif stash_reflog_dst.exists():
        stash_reflog_dst.unlink()
    origin_file = backup_dir / "origin-url.txt"
    if origin_file.is_file():
        origin_url = origin_file.read_text(encoding="utf-8").strip()
        if origin_url:
            remotes = git_out(repo, "remote").splitlines()
            if "origin" in remotes:
                run_git(repo, "remote", "set-url", "origin", origin_url)
            else:
                run_git(repo, "remote", "add", "origin", origin_url)
    lfs_backup = backup_dir / "lfs-objects"
    if lfs_backup.is_dir():
        lfs_target = repo / GIT_DIR / "lfs" / "objects"
        lfs_target.mkdir(parents=True, exist_ok=True)
        shutil.copytree(lfs_backup, lfs_target, dirs_exist_ok=True)
    cur = run_git(repo, "symbolic-ref", "--quiet", "--short", "HEAD", check=False).stdout.strip()
    if cur:
        run_git(repo, "reset", "--hard", "refs/heads/" + cur)
    expire_reflogs(repo)
    run_git(repo, "gc", "--prune=now")
    mismatches = []
    for ref, oid in sorted(expected.items()):
        got = run_git(repo, "rev-parse", "--verify", ref, check=False)
        if got.returncode != 0 or got.stdout.strip() != oid:
            mismatches.append(ref)
    if mismatches:
        print("ERREUR : refs non restaurées : " + ", ".join(mismatches))
        return 2
    print("Sauvegarde restaurée : %d refs, stash et cache LFS d'origine (%s)." % (
        len(expected), fmt_bytes(dir_size(repo / GIT_DIR))))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Réécriture d'historique : retire APK et GLB supprimés, sans push.")
    parser.add_argument("--repo", default=str(Path(__file__).resolve().parent.parent),
                        help="dépôt Git à traiter (défaut : racine du projet)")
    parser.add_argument("--execute", action="store_true",
                        help="exécute la réécriture (sans cette option : simulation/plan seulement)")
    parser.add_argument("--restore", default=None, metavar="BACKUP_DIR",
                        help="restaure le dépôt depuis un dossier de sauvegarde créé par --execute")
    parser.add_argument("--force-restore", action="store_true",
                        help="avec --restore : écrase des refs modifiées depuis la réécriture")
    parser.add_argument("--backup-dir", default=None,
                        help="dossier de sauvegarde (défaut : <parent>/<repo>-rewrite-backup-<date>)")
    parser.add_argument("--extra-path", action="append", default=[],
                        help="chemin exact ou dossier (avec / final) à retirer aussi (répétable)")
    args = parser.parse_args()

    repo = Path(args.repo).resolve()
    if run_git(repo, "rev-parse", "--is-inside-work-tree", check=False).returncode != 0:
        print("ERREUR : %s n'est pas un dépôt Git." % repo)
        return 1
    repo = Path(git_out(repo, "rev-parse", "--show-toplevel")).resolve()
    git_dir = repo / GIT_DIR

    status = run_git(repo, "status", "--porcelain", "--untracked-files=no").stdout.strip()
    if status:
        print("ERREUR : fichiers suivis modifiés. Commitez ou annulez-les avant la réécriture :")
        print(status)
        return 1
    if run_git(repo, "symbolic-ref", "--quiet", "HEAD", check=False).returncode != 0:
        print("ERREUR : HEAD est détaché. Placez-vous sur une branche avant la réécriture.")
        return 1

    if args.restore:
        return restore_backup(repo, Path(args.restore).resolve(), args.force_restore)

    targets = compute_targets(args.extra_path)
    print("Dépôt : %s (branche %s)" % (repo, git_out(repo, "symbolic-ref", "--short", "HEAD")))
    print("Cibles : %s + %d GLB supprimés (+ .import)%s" % (
        APK_PATH, len(DELETED_GLBS),
        (" + %d chemin(s) --extra-path" % (len(targets) - 1 - 2 * len(DELETED_GLBS))) if args.extra_path else ""))

    before = make_snapshot(repo, targets)
    print_metrics("AVANT", before)
    if before["target_paths_reachable"] == 0 and before["target_blob_count"] == 0:
        print("\nRien à réécrire : aucun chemin cible n'est présent dans l'historique.")
        return 0

    if not args.execute:
        print("\nSimulation : aucune modification effectuée.")
        print("Pour réécrire l'historique localement (sans push) : python tools/rewrite_history.py --execute")
        return 0

    filter_repo = find_filter_repo(repo)
    if not filter_repo:
        print("ERREUR : git-filter-repo est introuvable.")
        print("Installez-le avec : python -m pip install --user git-filter-repo")
        return 1

    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    backup_dir = Path(args.backup_dir).resolve() if args.backup_dir else (
        repo.parent / ("%s-rewrite-backup-%s" % (repo.name, stamp)))
    if backup_dir.exists() and any(backup_dir.iterdir()):
        print("ERREUR : le dossier de sauvegarde existe déjà et n'est pas vide : %s" % backup_dir)
        return 1
    print("\nSauvegarde : %s" % backup_dir)
    create_backup(repo, backup_dir, before, targets)
    print("  bundle + objets LFS copiés ; refs et empreintes enregistrées.")

    paths_file = backup_dir / "paths-removed.txt"
    paths_file.write_text("\n".join(targets) + "\n", encoding="utf-8")
    cmd = [*filter_repo, "--force", "--invert-paths", "--paths-from-file", str(paths_file),
           "--prune-empty", "never"]
    print("\nRéécriture avec git-filter-repo (%d chemins)..." % len(targets))
    res = subprocess.run(cmd, cwd=str(repo), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    (backup_dir / "filter-repo.log").write_text(res.stdout, encoding="utf-8")
    if res.returncode != 0:
        print(res.stdout[-2000:])
        print("ERREUR : git-filter-repo a échoué. Sauvegarde conservée dans %s" % backup_dir)
        return 1
    for line in res.stdout.splitlines():
        if "New history" in line or "Rewrote" in line or "finished" in line.lower():
            print("  " + line.strip())

    # git-filter-repo retire le remote origin et les refs distantes : on restaure l'URL sans fetch.
    remotes = git_out(repo, "remote").splitlines()
    if before["origin_url"]:
        if "origin" not in remotes:
            run_git(repo, "remote", "add", "origin", before["origin_url"])
        else:
            run_git(repo, "remote", "set-url", "origin", before["origin_url"])
    for ref in git_out(repo, "for-each-ref", "--format=%(refname)", "refs/remotes").splitlines():
        run_git(repo, "update-ref", "--no-deref", "-d", ref, check=False)
    if (git_dir / "filter-repo" / "commit-map").is_file():
        shutil.copy2(git_dir / "filter-repo" / "commit-map", backup_dir / "commit-map.txt")

    print("Nettoyage (reflogs, git gc)...")
    expire_reflogs(repo)
    run_git(repo, "gc", "--prune=now")

    after = make_snapshot(repo, targets)
    prune_info = (0, 0)
    if after["lfs_ref_oids"] or before["lfs_ref_oids"]:
        print("Purge du cache LFS local non référencé...")
        prune_info = prune_lfs(repo, set(after["lfs_ref_oids"].keys()))
        after["lfs_local_bytes"] = dir_size(git_dir / "lfs")
        local_after = local_lfs_objects(repo)
        after["lfs_local_count"] = len(local_after)
        after["_lfs_local_oids"] = set(local_after.keys())
        after["sizes"]["lfs"] = after["lfs_local_bytes"]
        after["sizes"]["git"] = dir_size(git_dir)
        print("  %d objet(s) LFS supprimé(s) (%s)" % (prune_info[0], fmt_bytes(prune_info[1])))

    print("")
    print_metrics("APRÈS", after)
    errors, checks = verify(before, after, repo, prune_info)
    print("\n=== Vérification avant/après ===")
    print_report(errors, checks)
    report = {
        "date": datetime.now().isoformat(timespec="seconds"),
        "repo": str(repo),
        "targets": targets,
        "before": public_snapshot(before),
        "after": public_snapshot(after),
        "lfs_pruned_count": prune_info[0],
        "lfs_pruned_bytes": prune_info[1],
        "errors": errors,
        "checks": checks,
    }
    (backup_dir / "report.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False, default=str) + "\n", encoding="utf-8")
    if errors:
        print("\nÉCHEC de vérification. Sauvegarde et rapport : %s" % backup_dir)
        return 2
    print("\nRéécriture terminée et vérifiée. Aucun push effectué.")
    print("Sauvegarde (rollback) : %s" % backup_dir)
    print("Après validation, pousser plus tard avec : git push --force origin --all")
    print("Attention : --force écrase l'historique distant et les refs distantes locales ont été retirées ;")
    print("ne le faire qu'après accord, puis prévenir les autres clones de se recréer depuis le distant.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except RuntimeError as exc:
        print("ERREUR : %s" % exc)
        sys.exit(1)
