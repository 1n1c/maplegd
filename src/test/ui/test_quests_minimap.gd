## The quest windows and the minimap on Henesys for the fixture character
## (level 30 Fighter): the quest list's three tabs with one started and one
## completed quest, a quest's detail panel, the quest helper with a quest in
## it, and the minimap in each state. The minimap's state is set before it
## enters the tree: in the tree set_state saves it to user://ui_windows.cfg.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## Olaf's Second Training (started; a hunting quest, so the quest helper
## takes it) and Olaf's First Training (completed). Maple Island quests would
## be hidden in Henesys.
const STARTED_QUEST: int = 10009
const COMPLETED_QUEST: int = 10000
## "Sacrifice to King Clang" and the three quests its demand summary names.
const CLANG_QUEST: int = 10709
const RIEL_QUEST: int = 10711
const ROEL_QUEST: int = 10712
const RAEL_QUEST: int = 10713
## The rows' icons animate by the clock (QuestWindow picks their frame at
## Time.get_ticks_msec()), so they are masked out of the snapshots by their
## top-left corner: x 11 (QuestWindow.ICON_X), or 26 on the In Progress tab,
## where a quest-helper checkbox takes x 11 and rows shift right 15 px. The row
## titles and checkboxes stay pinned.
const ROW_ICONS: Array[Rect2i] = [Rect2i(11, 60, 1, 340)]
const IN_PROGRESS_ROW_ICONS: Array[Rect2i] = [Rect2i(26, 60, 1, 340)]


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func _make_quests() -> ClientQuests:
	var quests := ClientQuests.new()
	quests.context.level = 30
	quests.context.job = 110
	quests.context.map_id = ServerHarness.HENESYS
	quests.records.apply(STARTED_QUEST, QuestRecords.State.STARTED, "")
	quests.records.apply(COMPLETED_QUEST, QuestRecords.State.COMPLETED, 0)
	return quests


func _open_quest_window() -> QuestWindow:
	var window: QuestWindow = QuestWindow.create(_make_quests())
	window.text_context = func() -> Dictionary:
		return { "name": "Tester" }
	await UiFixtures.show(self, window)
	window.refresh()
	await wait_process_frames(1)
	return window


func test_quest_tabs_look() -> void:
	var window: QuestWindow = await _open_quest_window()
	for tab: int in [QuestWindow.Tab.AVAILABLE, QuestWindow.Tab.IN_PROGRESS, QuestWindow.Tab.COMPLETED]:
		if tab != QuestWindow.Tab.AVAILABLE:
			window.cycle_tab(1)
			await wait_process_frames(1)
		var masks: Array[Rect2i] = (IN_PROGRESS_ROW_ICONS if tab == QuestWindow.Tab.IN_PROGRESS else ROW_ICONS)
		assert_snapshot("ui/quests/tab_%d" % tab, UiHelpers.summarize(window, masks))


func test_started_quest_listed_in_progress() -> void:
	# Grouped under its area (Lith Harbor) by its chain's name.
	var window: QuestWindow = await _open_quest_window()
	window.cycle_tab(1)
	await wait_process_frames(1)
	assert_true(UiHelpers.shows_text(window, "Lith Harbor (1)"), "the area header")
	assert_true(UiHelpers.shows_text(window, "Olaf's Training"), "the chain's row")


func test_quest_detail_look() -> void:
	var window: QuestWindow = await _open_quest_window()
	window.show_quest_detail(STARTED_QUEST)
	await wait_process_frames(2)
	assert_true(window.info_window.visible, "the detail panel opens")
	# The detail opens on the In Progress tab, where the row icons sit at x 26.
	assert_snapshot("ui/quests/detail_started", UiHelpers.summarize(window, IN_PROGRESS_ROW_ICONS))


func test_quest_helper_look() -> void:
	var helper: QuestHelper = QuestHelper.create(_make_quests())
	await UiFixtures.show(self, helper)
	assert_true(helper.add_quest(STARTED_QUEST, false), "a started quest can be listed")
	helper.refresh()
	await wait_process_frames(1)
	assert_eq(helper.listed, [STARTED_QUEST] as Array[int])
	assert_snapshot("ui/quests/helper", UiHelpers.summarize(helper))


func test_minimap_states() -> void:
	for state: MinimapWindow.State in [MinimapWindow.State.MAX, MinimapWindow.State.MIN, MinimapWindow.State.TITLE]:
		var minimap: MinimapWindow = MinimapWindow.create()
		minimap.set_state(state)
		minimap.get_user_position = func() -> Vector2i:
			return Vector2i(0, 0)
		await UiFixtures.show(self, minimap)
		minimap.set_map(Assets.map(ServerHarness.HENESYS))
		await wait_process_frames(1)
		assert_eq(minimap.state, state)
		var summary: String = "size %dx%d\n" % [minimap.size.x, minimap.size.y]
		assert_snapshot("ui/minimap/henesys_%d" % state, summary + UiHelpers.summarize(minimap))


## The open detail is the window's saved option, so the next session opens it again; BtDetail clears it.
func test_open_detail_is_remembered() -> void:
	var window: QuestWindow = await _open_quest_window()
	window.show_quest_detail(STARTED_QUEST)
	assert_eq(window.get_saved_option(), STARTED_QUEST)
	var next_session: QuestWindow = await _open_quest_window()
	next_session.apply_saved_option(STARTED_QUEST)
	assert_true(next_session.info_window.visible, "opened again")
	assert_eq(next_session.info_window.quest.id, STARTED_QUEST)
	# Closing the list and opening it again keeps the detail open.
	next_session.visible = false
	next_session.visible = true
	next_session.refresh()
	assert_true(next_session.info_window.visible, "opened again with the list")
	assert_eq(next_session.info_window.quest.id, STARTED_QUEST)
	next_session.call(&"_close_details")
	assert_eq(next_session.get_saved_option(), 0)
	next_session.visible = false
	next_session.visible = true
	assert_false(next_session.info_window.visible, "closed by BtDetail: stays closed")


## A repeatable quest done before (Arwen's Glass Shoe, 10200 at NPC 304) still starts from its NPC's menu but shows
## no bulb and isn't in the Available tab (by choice).
func test_a_repeat_done_before_shows_no_bulb() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.level = 30
	quests.context.now = 2_000_000_000
	assert_has(quests.get_npc_lists(304)[ClientQuests.Kind.STARTABLE], 10200, "startable the first time")
	assert_ne(quests.get_npc_icon(304), -1, "the bulb the first time")
	quests.records.apply(10200, QuestRecords.State.COMPLETED, 1_000_000_000)
	assert_has(quests.get_npc_lists(304)[ClientQuests.Kind.STARTABLE], 10200, "the menu still offers it")
	assert_does_not_have(quests.get_shown_startable([10200]), 10200)
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	assert_false(window.call(&"_is_startable", Assets.quest(10200)), "not in Available")


## The Community Board's (NPC 235) weekly Donating to Henesys (506019, a pool quest) keeps showing however often it
## was done, until the character holds Henesys' highest grade: then it shows no bulb and isn't in the Available
## tab, though the board's menu still offers it (by choice).
func test_a_maxed_citizen_sees_no_done_community_board_quest() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.now = 2_000_000_000
	quests.context.citizenship_town = 1
	quests.context.citizenship_grade = Citizenship.MAX_GRADE - 1
	quests.records.ex[510002] = QuestRecords.format_ex({ "q1_w": "506019" })
	quests.records.apply(506019, QuestRecords.State.COMPLETED, 1_000_000_000)
	assert_has(quests.get_shown_startable([506019]), 506019, "below the highest grade it keeps showing")
	quests.context.citizenship_grade = Citizenship.MAX_GRADE
	assert_has(quests.get_npc_lists(235)[ClientQuests.Kind.STARTABLE], 506019, "the board's menu still offers it")
	assert_does_not_have(quests.get_shown_startable([506019]), 506019)
	assert_eq(quests.get_npc_icon(235), -1, "no bulb over the board")
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	assert_false(window.call(&"_is_startable", Assets.quest(506019)), "not in Available")
	# Another town's grade doesn't count.
	quests.context.citizenship_town = 2
	assert_false(quests.is_repeat_done(506019))
	# Never done, the weekly is still kept back at the highest grade: see the weekly test below.
	var fresh: ClientQuests = _make_quests()
	fresh.context.citizenship_town = 1
	fresh.context.citizenship_grade = Citizenship.MAX_GRADE
	assert_false(fresh.is_repeat_done(506019), "it is the grade that keeps it back, not a completion")
	assert_does_not_have(fresh.get_shown_startable([506019]), 506019)


## A weekly pool quest asking for a craft the character has taken as far as it goes keeps out of the Available
## tab and off the bulbs and minimap marks, done before or not (by choice): Silas Irons in Need of Help (80010,
## NPC 504) wants Smithing 2 or higher, and a Smithing 9 blacksmith takes it from the NPC instead.
func test_a_maxed_profession_leaves_its_weekly_out_of_available() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.now = 2_000_000_000
	quests.records.apply(80008, QuestRecords.State.COMPLETED, 1_000_000_000)
	quests.records.ex[90007] = QuestRecords.format_ex({ "craftingWeekly": "80010" })
	var smithing: Array[int] = [2]
	quests.context.get_skill_level = func(skill_id: int) -> int:
		return smithing[0] if skill_id == Crafting.get_skill(0) else 0
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	window.set(&"_tab", QuestWindow.Tab.AVAILABLE)
	assert_not_null(window.call(&"_quest_row", Assets.quest(80010)), "on the way up it lists")
	assert_has(quests.get_shown_startable([80010]), 80010, "and is pointed at")
	smithing[0] = Crafting.MAX_LEVEL
	assert_true(window.call(&"_is_startable", Assets.quest(80010)), "it can still start")
	assert_null(window.call(&"_quest_row", Assets.quest(80010)), "at the top it leaves Available")
	assert_does_not_have(quests.get_shown_startable([80010]), 80010, "and the minimap marks")
	assert_has(quests.get_npc_lists(504)[ClientQuests.Kind.STARTABLE], 80010, "Silas still offers it")
	# His own chain quest keeps its mark: the rule is the weekly's, not the NPC's.
	assert_has(quests.get_shown_startable([80009]), 80009, "the chain quest Smithing 9 opens")
	# Another profession's level is nothing to do with it.
	smithing[0] = 2
	assert_not_null(window.call(&"_quest_row", Assets.quest(80010)), "and comes back if it were ever lost")


## The same for a weekly of a town the character already holds the highest grade in, one never done: Donating to
## Henesys (506019, the Community Board, NPC 235). Its dailies are the day's work whatever the grade, so they stay.
func test_a_maxed_citizen_leaves_the_weekly_but_keeps_the_daily() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.now = 2_000_000_000
	quests.context.citizenship_town = Citizenship.HENESYS
	quests.context.citizenship_grade = Citizenship.MAX_GRADE
	quests.records.ex[510002] = QuestRecords.format_ex({ "q1_w": "506019" })
	quests.records.ex[510001] = QuestRecords.format_ex({ "q1_d": "506001" })
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	window.set(&"_tab", QuestWindow.Tab.AVAILABLE)
	assert_true(window.call(&"_is_startable", Assets.quest(506019)), "it can still start")
	assert_null(window.call(&"_quest_row", Assets.quest(506019)), "the weekly leaves Available")
	assert_does_not_have(quests.get_shown_startable([506019]), 506019, "and the minimap marks")
	assert_has(quests.get_npc_lists(235)[ClientQuests.Kind.STARTABLE], 506019, "the board still offers it")
	assert_not_null(window.call(&"_quest_row", Assets.quest(506001)), "the daily stays")
	assert_has(quests.get_shown_startable([506001]), 506001, "with its mark")
	quests.context.citizenship_grade = Citizenship.MAX_GRADE - 1
	assert_not_null(window.call(&"_quest_row", Assets.quest(506019)), "a grade short of the top it lists")


## Where a completed quest that can start again lists (quests.md "Quest window" 4, CW v2.1.0): the weekly Donating to
## Henesys (506019, a pool quest) after the week rolled over only in Available, not in Completed.
func test_a_reset_pool_quest_lists_only_in_available() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.now = 2_000_000_000
	quests.context.citizenship_town = 1
	quests.context.citizenship_grade = 1
	quests.records.ex[510002] = QuestRecords.format_ex({ "q1_w": "506019" })
	quests.records.apply(506019, QuestRecords.State.COMPLETED, 1_000_000_000)
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	assert_true(window.call(&"_is_startable", Assets.quest(506019)), "it can start again")
	assert_eq(QuestWindow._completed_tabs(Assets.quest(506019)), QuestWindow.AVAILABLE_ONLY)
	window.set(&"_tab", QuestWindow.Tab.AVAILABLE)
	assert_not_null(window.call(&"_quest_row", Assets.quest(506019)), "in Available")
	window.set(&"_tab", QuestWindow.Tab.COMPLETED)
	assert_null(window.call(&"_quest_row", Assets.quest(506019)), "not in Completed")


func _open_window_with_hint(quest_id: int) -> QuestWindow:
	var quests: ClientQuests = _make_quests()
	quests.records.ex[QuestFocus.RECORD] = QuestFocus.to_record(quest_id)
	var window: QuestWindow = QuestWindow.create(quests)
	window.text_context = func() -> Dictionary:
		return { "name": "Tester" }
	await UiFixtures.show(self, window)
	await wait_process_frames(1)
	return window


## The window opens on In Progress with the quest the server's hint names selected (quests.md 8).
func test_the_focus_hint_selects_its_row_on_in_progress() -> void:
	var window: QuestWindow = await _open_window_with_hint(STARTED_QUEST)
	assert_eq(window.get_focus_quest(), STARTED_QUEST, "the hint reaches the window")
	assert_eq(window.get_shown_tab(), QuestWindow.Tab.IN_PROGRESS, "In Progress")
	assert_eq(window.get_selected_quest(), STARTED_QUEST, "its row selected")


## With nothing to select on In Progress the window drops to Available.
func test_no_hint_and_no_pick_opens_available() -> void:
	var window: QuestWindow = await _open_window_with_hint(0)
	assert_eq(window.get_focus_quest(), 0, "no hint")
	assert_eq(window.get_shown_tab(), QuestWindow.Tab.AVAILABLE, "Available")
	assert_eq(window.get_selected_quest(), 0, "nothing selected")


## Picking the hinted row leaves the hint alone; picking another asks the server to drop it.
func test_picking_another_row_asks_for_the_hint_to_go() -> void:
	var window: QuestWindow = await _open_window_with_hint(COMPLETED_QUEST)
	watch_signals(window)
	window.call(&"_note_pick", COMPLETED_QUEST)
	assert_signal_emit_count(window, "focus_clear_requested", 0, "the hinted quest keeps it")
	window.call(&"_note_pick", STARTED_QUEST)
	assert_signal_emit_count(window, "focus_clear_requested", 1, "another row drops it")


## In Progress comes back to the last row picked there, and forgets it once the window closes: the client builds
## the window afresh on every open (quests.md 8).
func test_the_last_pick_stands_in_for_a_hint_until_the_window_closes() -> void:
	var window: QuestWindow = await _open_window_with_hint(0)
	assert_eq(window.get_shown_tab(), QuestWindow.Tab.AVAILABLE, "nothing to select yet")
	window.cycle_tab(1)
	await wait_process_frames(1)
	assert_eq(window.get_selected_quest(), 0, "In Progress selects nothing on its own")
	window.call(&"_note_pick", STARTED_QUEST)
	window.cycle_tab(1)
	window.cycle_tab(-1)
	await wait_process_frames(1)
	assert_eq(window.get_shown_tab(), QuestWindow.Tab.IN_PROGRESS, "back on In Progress")
	assert_eq(window.get_selected_quest(), STARTED_QUEST, "the pick selected again")
	window.visible = false
	window.visible = true
	await wait_process_frames(1)
	assert_eq(window.get_shown_tab(), QuestWindow.Tab.AVAILABLE, "the pick went with the window")


## A detail panel left open comes back with the list even while the server names a quest of its own: the focus
## rule is for a list that opens with no panel.
func test_a_kept_detail_comes_back_with_a_hint_set() -> void:
	var window: QuestWindow = await _open_window_with_hint(STARTED_QUEST)
	window.show_quest_detail(COMPLETED_QUEST)
	await wait_process_frames(1)
	assert_true(window.info_window.visible, "the panel is open")
	window.visible = false
	window.visible = true
	await wait_process_frames(1)
	assert_true(window.info_window.visible, "open again with the list")
	assert_eq(window.info_window.quest.id, COMPLETED_QUEST, "on the quest it was showing")
	window.call(&"_close_details")


## A demand summary naming other quests (10709 "Sacrifice to King Clang", the only CW quest that does) shows each
## one's name and where it stands, not the raw "#y" / "#u" codes.
func test_a_demand_summary_names_the_quests_it_waits_on() -> void:
	var quests: ClientQuests = _make_quests()
	# The summary box is the In Progress page's, so the quest waiting on the three is started itself.
	quests.records.apply(CLANG_QUEST, QuestRecords.State.STARTED, "")
	quests.records.apply(RIEL_QUEST, QuestRecords.State.STARTED, "")
	quests.records.apply(ROEL_QUEST, QuestRecords.State.COMPLETED, 0)
	var window: QuestWindow = QuestWindow.create(quests)
	window.text_context = func() -> Dictionary:
		return {
			"name": "Tester",
			"quest_state": func(quest_id: int) -> int:
				return quests.records.get_state(quest_id),
		}
	await UiFixtures.show(self, window)
	window.show_quest_detail(CLANG_QUEST)
	await wait_process_frames(2)
	var texts: PackedStringArray = UiHelpers.visible_texts(window.info_window)
	var joined: String = " ".join(texts)
	assert_false(joined.contains("#y"), "no raw codes left: %s" % joined)
	for line: Array in [
		[Assets.quest(RIEL_QUEST).quest_name, "In Progress"],
		[Assets.quest(ROEL_QUEST).quest_name, "Complete"],
		[Assets.quest(RAEL_QUEST).quest_name, "Not Started"],
	]:
		assert_true(joined.contains(str(line[0])), "%s is named: %s" % [line[0], joined])
		assert_true(joined.contains(str(line[1])), "%s stands at %s: %s" % [line[0], line[1], joined])
