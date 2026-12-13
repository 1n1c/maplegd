## Walking a window's tabs (decomp/spec/ui-windows.md "Cycling a window's tabs"): one gate for Tab and the
## pad's shoulders, answering for the window on top and for a short list of windows only.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


## The key belongs to the window on top, and only to the windows the client itself walks. A tab control of its
## own does not earn it: the key bindings window has one and is left alone, so Tab falls through to its binding.
func test_only_the_windows_the_client_walks_answer_for_the_key() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var hud: Hud = client.field.hud
	hud.toggle_item_window()
	client.step(2)
	assert_true(hud.cycle_top_window_tab(1), "the inventory walks its tabs")
	hud.toggle_item_window()
	client.step(2)
	hud.toggle_key_binding_window()
	client.step(2)
	assert_false(hud.cycle_top_window_tab(1), "the key bindings window is left alone")
	hud.toggle_key_binding_window()
	client.step(2)
	assert_false(hud.cycle_top_window_tab(1), "and nothing open takes it either")


## The quest page moves one tab per press however long the key is held; every other window walks on with the
## repeats. Either way the window keeps the key - a sat-out repeat is not handed back to the bindings.
func test_the_quest_page_takes_one_step_a_press_while_the_others_repeat() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var hud: Hud = client.field.hud
	hud.toggle_quest_window()
	client.step(2)
	var quests: QuestWindow = hud.quest_window
	var first: int = quests.get_shown_tab()
	assert_true(hud.cycle_top_window_tab(1, true), "the repeat is still the window's key")
	assert_eq(quests.get_shown_tab(), first, "but it stays on the tab it was on")
	assert_true(hud.cycle_top_window_tab(1, false), "a press of its own")
	assert_ne(quests.get_shown_tab(), first, "moves it on")
	hud.toggle_quest_window()
	client.step(2)
	hud.toggle_user_list(UserListWindow.Tab.BUDDY)
	client.step(2)
	var list: UserListWindow = hud.windows.user_list_window
	var before: UserListWindow.Tab = list.tab
	assert_true(hud.cycle_top_window_tab(1, true), "a held key walks the user list")
	assert_ne(list.tab, before, "on to the next tab")
