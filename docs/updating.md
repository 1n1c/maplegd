# Updating

Classic World gets patches, and Maple.GD follows them. A patch usually brings new maps, mobs, NPCs, items
and UI, so updating is not only `git pull`: **the repository carries the code and the scenes, your asset
folder carries the art and data, and the two have to come from the same patch.**

This page is for someone who already has it running. For a first install, start with
[getting-started.md](getting-started.md).

## What a patch touches

| | Comes from | How it updates |
|---|---|---|
| Code, scenes, tile sets, the server's own tables | the repository | `git pull` |
| Sprites, sounds, fonts, map art, item and mob data | **your Classic World installation** | converting again |
| Crafting recipes, recurring quest groups | your client, through a script | rebuilding them |
| Padded tile textures | generated locally | the importer |
| Your characters | your database | nothing: the schema upgrades itself |

The asset root is the part people forget. A pulled repository with last patch's assets gives maps with
missing tiles, NPCs who are not there, and items with no icon — and none of it says why.

## The steps

**1. Update Classic World itself**, then take a fresh copy of its `Data` folder and convert from the copy,
so a patch landing mid-conversion cannot mix two versions into one asset set.

**2. Pull.**

```bash
git pull
```

If you edited `src/server_rules.cfg` (worlds, channels, HP/MP rolls), it is a tracked file and the pull will
stop on it. Keep a copy of your version, let the pull take the repository's, then put your settings back.

**3. Convert again — the same command as the first time**, not `reconvert_assets.py`. That script refreshes
what the asset root already holds, which is right after a repack but will not bring in anything *new*: a
patch's new maps, NPCs and mobs are only converted if you name them. The command in
[converting-assets.md](converting-assets.md) reads the map ids from the repository's own scenes and the
NPC, mob and UI ids from `tools/*.txt`, so it picks up whatever the patch added.

Then the long tail — new items, equipment, hairs, faces and skins:

```bash
python -I convert_all_content.py "<your Data folder>"
```

It converts only what the asset root is missing, so after an update it is quick.

**4. Rebuild the two client-derived tables.** Recipes and recurring quests change with the client:

```bash
python -I build_craft_recipes.py "<your Data folder>"
python -I build_recurring_groups.py "<your Data folder>"
```

**5. Import, then write the tile textures.** New art needs Godot's import pass, and a patch that adds a tile
set adds tile textures that are not in the repository:

```bash
godot --headless --path src --import
godot --headless --path src --script res://importer/import_map_scene.gd -- res://assets_cw --tile-textures
```

**6. If you host a server**, export both presets again and rebuild the container
([building.md](building.md), `src/docker/README.md`). Your players need the new client build too: an old
client against a new server will misbehave in ways that look like bugs.

**Your characters survive.** The database upgrades itself when the server opens it, so there is nothing to
migrate by hand. Back it up first anyway — `pg_dump`, or a copy of the SQLite file — because an update is
exactly when you would want to go back.

## When something looks wrong afterwards

- **A map has holes, or tiles in the wrong place** — the scene in the repository and your converted art are
  from different patches. Convert again from the patch the repository targets; `converting-assets.md` says
  which one that is.
- **An NPC or mob is missing from a map** — its data was not converted. The id lists in `tools/` are what
  the maps do not place by themselves; make sure you passed them.
- **"Cannot open file … /tile_map/….res"** — step 5's tile textures.
- **Crafting is empty** — step 4.

## For maintainers: before you tag an update

The id lists are written from a complete asset root, so a patch that adds content leaves them behind until
someone re-runs them. From `tools/`:

```bash
python -I refresh_id_lists.py --check
```

It exits non-zero and names what is missing. Drop `--check` to rewrite the lists, and commit them with the
rest of the patch work — otherwise everyone who updates converts a world with holes in it, quietly.

Also update the version line in `converting-assets.md`, which is the one place that records which Classic
World patch the repository's scenes and tables were built from.
