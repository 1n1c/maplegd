## Every sprite a saved scene draws has to still be in the converted data it names.
##
## A scene bakes its atlas regions when it is made, so a reconversion that re-packs an atlas leaves every scene
## not regenerated with it pointing at the wrong pixels - the window still loads, still passes its snapshot, and
## draws whatever now happens to lie at those coordinates. That is how the Key Bindings window came to show ">"
## on Q and "poce" on Space: its scene was made on 2026-10-27 and the atlas was re-packed on 2026-12-10.
##
## The scene snapshots cannot see this, because they are made from the scenes themselves: a stale scene writes a
## stale snapshot and the two agree forever. This test is the one that compares a scene against the data.
##
## A region inside a data region is allowed, not just one equal to it: windows crop a canvas on purpose (the
## Options pages are drawn as parts of a taller image).
extends "res://test/fixtures/cw_test.gd"

const SCENE_FOLDERS: Array[String] = ["res://ui/cw", "res://npcs/cw", "res://mobs/cw"]
const REGION_PATTERN: String = "region = Rect2\\(([-0-9., ]+)\\)"
const ATLAS_PATTERN: String = "res://assets_cw/([\\w/]+)\\.png"


## The rectangles [param text] names, as a scene or a resource writes them.
static func _regions(text: String, pattern: RegEx) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for match: RegExMatch in pattern.search_all(text):
		var parts: PackedStringArray = match.get_string(1).split(",")
		if parts.size() == 4:
			found.append(
				Rect2(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))
			)
	return found


## The regions of every ".tres" beside the atlases [param text] names, by the paths it gives them.
static func _data_regions(text: String, atlases: RegEx, regions: RegEx) -> Array[Rect2]:
	var pool: Array[Rect2] = []
	var seen: Dictionary[String, bool] = { }
	for match: RegExMatch in atlases.search_all(text):
		var path: String = "res://assets_cw/%s.tres" % match.get_string(1)
		if seen.has(path) or not FileAccess.file_exists(path):
			continue
		seen[path] = true
		pool.append_array(_regions(FileAccess.get_file_as_string(path), regions))
	return pool


func test_every_saved_scene_draws_from_art_that_is_still_there() -> void:
	var regions := RegEx.create_from_string(REGION_PATTERN)
	var atlases := RegEx.create_from_string(ATLAS_PATTERN)
	var checked: int = 0
	var lost: Array[String] = []
	for folder: String in SCENE_FOLDERS:
		for file_name: String in DirAccess.get_files_at(folder):
			if not file_name.ends_with(".tscn"):
				continue
			var path: String = "%s/%s" % [folder, file_name]
			var text: String = FileAccess.get_file_as_string(path)
			var pool: Array[Rect2] = _data_regions(text, atlases, regions)
			if pool.is_empty():
				continue
			checked += 1
			for region: Rect2 in _regions(text, regions):
				var held: bool = false
				for whole: Rect2 in pool:
					if whole.encloses(region):
						held = true
						break
				if not held:
					lost.append("%s %s" % [file_name, region])
					break
	assert_gt(checked, 300, "the folders were read")
	assert_eq(lost, [] as Array[String], "scenes drawing art the converted data no longer holds")
