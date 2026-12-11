## The input rule (2026-10-27: every text input keeps printable ASCII 32-126
## only, number inputs the digits 0-9, typed or pasted) on the housing
## inputs: Home Management's home name, Visit Neighbors' search and the edit
## mode's z box (0-100, a number). These are the only LineEdits of
## HomeManagementWindow.tscn, VisitNeighborsWindow.tscn and
## HouseSelectionPanel.tscn. They pin the intended rule: an unfiltered input
## fails, naming where it is made.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## How the plain (unfiltered) edits are made.
const PLAIN: String = " (RoomChatLog.make_plain_input)"
const Checks: GDScript = preload("res://test/ui/input_b_checks.gd")
const Typing := preload("res://test/ui/typing_helpers.gd")
const SCENES: Array[String] = [
	"res://ui/cw/HomeManagementWindow.tscn",
	"res://ui/cw/VisitNeighborsWindow.tscn",
	"res://ui/cw/HouseSelectionPanel.tscn",
]
## The LineEdits the tests below type into, per scene.
const TESTED_EDITS: Array[String] = ["NameEdit", "Search", "Bar/ZEdit"]


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


## Each housing scene's LineEdits are exactly the ones tested here (a new
## edit needs its own test).
func test_housing_scenes_have_only_the_tested_line_edits() -> void:
	for index: int in SCENES.size():
		var scene: Node = autofree((load(SCENES[index]) as PackedScene).instantiate())
		var found: Array[String] = []
		for edit: Node in scene.find_children("*", "LineEdit", true, false):
			found.append(str(scene.get_path_to(edit)))
		assert_eq(found, [TESTED_EDITS[index]] as Array[String], "%s's LineEdits" % SCENES[index])


## The house notice is the one TextEdit among these scenes, and takes the same characters as every other input.
func test_home_management_notice_accepts_only_ascii() -> void:
	var where: String = "HomeManagementWindow notice (NoticeEdit, ui/home_management_window.gd:_add_notice)"
	var window: HomeManagementWindow = HomeManagementWindow.create(
		{ "characters": [{ "id": 1, "name": "Tester" }], "resident_id": 1, "access": Housing.ACCESS_OPEN }
	)
	await UiFixtures.show(self, window)
	var notice: TextEdit = window.get_node(HomeManagementWindow.NOTICE_EDIT)
	var read := func() -> String:
		return notice.text
	var typed: String = await Typing.type_mixed_into(self, notice, read, Typing.MIXED_TEXT)
	assert_eq(typed, Typing.MIXED_ASCII, where + ": typing keeps printable ASCII only")
	notice.clear()
	notice.insert_text_at_caret(Typing.MIXED_TEXT)
	await wait_process_frames(2)
	assert_eq(notice.text, Typing.MIXED_ASCII, where + ": pasting keeps printable ASCII only")
	# Confirm refuses a notice live would refuse, and keeps the window open instead of saving a cut one.
	notice.clear()
	notice.insert_text_at_caret("x".repeat(Housing.NOTICE_MAX + 1))
	await wait_process_frames(1)
	var sent: Array[Dictionary] = []
	window.save_requested.connect(
		func(fields: Dictionary) -> void:
			sent.append(fields),
	)
	(window.get_node(^"confirm") as TextureButton).pressed.emit()
	await wait_process_frames(1)
	assert_eq(sent, [] as Array[Dictionary], where + ": too long, so nothing is saved")
	notice.text = "Tea at eight."
	(window.get_node(^"confirm") as TextureButton).pressed.emit()
	await wait_process_frames(1)
	assert_eq(sent.size(), 1, where + ": a notice it takes is saved")
	assert_eq(str(sent[0]["notice"]), "Tea at eight.")
	var others: Array[String] = []
	for edit: Node in window.find_children("*", "TextEdit", true, false):
		others.append(str(window.get_path_to(edit)))
	assert_eq(others, [String(HomeManagementWindow.NOTICE_EDIT)] as Array[String], "the window's TextEdits")


## The name edit opens with the edit button by the home name.
func test_home_management_name_accepts_only_ascii() -> void:
	var management: Dictionary = {
		"home_name": "",
		"characters": [{ "id": 1, "name": "Tester" }],
		"resident_id": 1,
		"access": Housing.ACCESS_OPEN,
	}
	var window: HomeManagementWindow = HomeManagementWindow.create(management)
	await UiFixtures.show(self, window)
	var button: TextureButton = window.get_node_or_null(^"editHomeName")
	if button != null:
		button.pressed.emit()
		await wait_process_frames(1)
	var edit: LineEdit = window.get_node_or_null(HomeManagementWindow.NAME_EDIT) as LineEdit
	var where: String = "HomeManagementWindow NameEdit, ui/home_management_window.gd:145" + PLAIN
	await Checks.check_edit(self, edit, where, false)


## The search edit shows on the Search tab.
func test_visit_neighbors_search_accepts_only_ascii() -> void:
	var window: VisitNeighborsWindow = VisitNeighborsWindow.create()
	await UiFixtures.show(self, window)
	var tabs: Node = window.get_node_or_null(VisitNeighborsWindow.TAB_GROUP)
	if tabs != null:
		for tab: UiTab in tabs.get_children():
			if tab.index == Housing.LIST_SEARCH:
				tab.chosen.emit(Housing.LIST_SEARCH)
		await wait_process_frames(1)
	var edit: LineEdit = window.get_node_or_null(VisitNeighborsWindow.SEARCH) as LineEdit
	var where: String = "VisitNeighborsWindow Search, ui/visit_neighbors_window.gd:119" + PLAIN
	await Checks.check_edit(self, edit, where, false)


## The z box takes a number (0-100; Enter sends it as an int).
func test_house_selection_panel_z_accepts_only_digits() -> void:
	var panel: HouseSelectionPanel = HouseSelectionPanel.create()
	await UiFixtures.show(self, panel)
	panel.visible = true
	await wait_process_frames(1)
	var edit: LineEdit = panel.get_node_or_null(HouseSelectionPanel.Z_INPUT) as LineEdit
	var where: String = "HouseSelectionPanel Bar/ZEdit, field/house_selection_panel.gd:99" + PLAIN
	await Checks.check_edit(self, edit, where, true)
