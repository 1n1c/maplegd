"""Refreshes the id lists a conversion needs from what the asset root holds.

    python -I refresh_id_lists.py [--check]

Run from this tools folder, after converting a new Classic World patch. The repository's scenes and scripts
expect NPCs, mobs and UI images that the maps do not place by themselves, so `docs/converting-assets.md`
tells people to pass `npc_ids.txt`, `mob_ids.txt` and `ui_images.txt`. Those lists are written from a
complete asset root -- this script -- and a patch that adds content leaves them behind until it is re-run.
A missing id is quiet: the scene loads with a node that is not there.

`--check` writes nothing and exits 1 if a list is out of date, for a release checklist.
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "src" / "assets_cw"
HERE = Path(__file__).resolve().parent

# Each list: its file, the asset folder it is read from, and whether the entries are ids or names.
LISTS = (
    ("npc_ids.txt", ASSETS / "npc", True),
    ("mob_ids.txt", ASSETS / "mob", True),
    ("ui_images.txt", ASSETS / "ui", False),
)


def entries(folder: Path, numeric: bool) -> list[str]:
    if not folder.is_dir():
        return []
    stems = [path.stem for path in folder.glob("*.tres")]
    if not numeric:
        return sorted(stems)
    return [str(number) for number in sorted(int(stem) for stem in stems if stem.isdigit())]


def main() -> int:
    check = "--check" in sys.argv
    if not ASSETS.is_dir():
        print("No asset root at %s: convert first (docs/converting-assets.md)." % ASSETS)
        return 2
    stale = 0
    for name, folder, numeric in LISTS:
        found = entries(folder, numeric)
        if not found:
            print("%-16s nothing in %s, left alone" % (name, folder))
            continue
        path = HERE / name
        current = path.read_text(encoding="utf-8").split() if path.exists() else []
        added = [entry for entry in found if entry not in current]
        gone = [entry for entry in current if entry not in found]
        if not added and not gone:
            # Only the order can differ (an older list was sorted by another tool); that changes nothing.
            print("%-16s %d entries, up to date" % (name, len(found)))
            continue
        stale += 1
        print("%-16s %d -> %d entries (+%d, -%d)" % (name, len(current), len(found), len(added), len(gone)))
        for label, items in (("added", added), ("no longer converted", gone)):
            if items:
                shown = " ".join(items[:12]) + (" ..." if len(items) > 12 else "")
                print("    %s: %s" % (label, shown))
        if not check:
            path.write_text("\n".join(found) + "\n", encoding="utf-8", newline="\n")
    if check and stale:
        print("\n%d list(s) out of date: run without --check." % stale)
        return 1
    if not check and stale:
        print("\nRewrote %d list(s)." % stale)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
