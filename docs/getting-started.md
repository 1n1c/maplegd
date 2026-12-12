# Getting started

From a fresh clone to a running game. Takes about an hour; most of it the asset conversion.

## 1. The engine

**Godot 4.8.** The project uses 4.8 features, so an older 4.x will not open it cleanly. While 4.8 is still
a pre-release, its builds are on the
[godot-builds releases](https://github.com/godotengine/godot-builds/releases). The standard (non-.NET)
build is the right one.

Keep the console executable handy on Windows (the `_console.exe` build): the scripts and the test runner
want a Godot that prints to the terminal.

### Running the `godot ...` commands in this guide

They are terminal commands, run from the folder you cloned into. On Windows, open **Terminal** or
**PowerShell** (right-click the folder in Explorer and pick "Open in Terminal", or press Win+X and
choose Terminal, then `cd` to the folder).

`godot` on its own only works if the engine is on your PATH, which it is not after a plain download. Point
at the executable instead:

```powershell
& "C:\path\to\Godot_v4.8-stable_win64_console.exe" --headless --path src --version
```

The `&` is PowerShell's way of running a quoted path. If that prints a version, every other `godot ...`
command in this guide works the same way: replace the word `godot` with `& "<your path>"`.

To save the typing, set it once per terminal window:

```powershell
$godot = "C:\path\to\Godot_v4.8-stable_win64_console.exe"
```

and then use `& $godot --headless ...` for the rest of the session. On Linux and macOS the same commands
work with the path to the Godot binary, without the `&`.

## 2. godot-sqlite

The server can keep its characters in a SQLite file, through
[godot-sqlite](https://github.com/2shady4u/godot-sqlite/releases) 4.9. The release holds binaries for every
platform and is about 300 MB, which is why it is not in the repository.

Download it and unpack so that the addon sits at `src/addons/godot-sqlite/` - `plugin.cfg` directly inside
that folder.

## 3. Game assets

Convert them from your own Classic World installation, and rebuild the two client-derived server tables:
**[converting-assets.md](converting-assets.md)**. This is the long step, and the one thing nobody can do
for you.

## 4. Importing files with Godot

Godot converts every `.png` into its own texture format the first time it sees it. Until that has happened
the game cannot load them, however complete the conversion is. Opening `src/` in the editor does it, and
waiting for the progress bar to finish is the whole step; from a terminal:

```bash
godot --headless --path src --import
```

A first import of a full asset set takes a few minutes. The game tells you if you skipped it.

## 5. Write the tile textures

The map scenes in the repository use tile sets that point at padded tile textures. Those textures are
converted data, so they are not in the repository and a fresh conversion has none - the maps fail to load
without them. One command writes them:

```bash
godot --headless --path src --script res://importer/import_map_scene.gd -- res://assets_cw --tile-textures
```

It only writes what is missing, so running it again costs nothing.

## 6. Open and run

Open `src/` as a Godot project and press play.

- Run from the editor and the game starts its **own server in-process** - no Docker, no database setup. It
  keeps characters in a local SQLite file under Godot's user data folder.
- Any account name works: logging in with an unknown one creates it.

If something is missing, the first screen says which folder or file it is and what to do, instead of a
black screen or a wall of load errors.

## 7. What next

| You want to | Read |
|---|---|
| Update when Classic World patches | [updating.md](updating.md) |
| Host a server other people can join | [running-a-server.md](running-a-server.md) |
| Build the client or the dedicated server | [building.md](building.md) |
| Find your way around the code | [architecture.md](architecture.md) |
| Help | [CONTRIBUTING.md](../CONTRIBUTING.md), and [todo-dialogue.md](todo-dialogue.md) for the easiest start |
| Know what differs from Classic World | [intentional-differences.md](intentional-differences.md) (on purpose) and [known-differences.md](known-differences.md) (not yet) |

## When it does not work

- **"No converted client" on startup** - the asset root is empty or the conversion did not finish. See
  [converting-assets.md](converting-assets.md).
- **"Missing server data"** - run `build_craft_recipes.py` and `build_recurring_groups.py`.
- **The converter prints `index crafting: 0 rows`** (or the Data screen shows no crafting) - the same thing:
  `src/server/data/craft_recipes.json` is built by `build_craft_recipes.py`, not shipped, and the index
  reports what it finds. Run that script, then convert again or let the next run rebuild the index.
- **Scripts report an undeclared class after you add one** - run `godot --headless --path src --import`
  once so the class cache catches up.
- **Tests fail in bulk** - most of the suite needs converted assets. Convert first, then run them.
