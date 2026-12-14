## Quests through the client-side Field (quests.md "Dialog flow
## (client-local)", "Quest progress notice", 16): the NPC Chat key at Todd
## opens his quest menu, its dialogs end in the start request, the server's
## record reaches the client's quest records, the quest helper and the quest
## window; kills count up (the mob notices), the "Quest Complete!" notice, and
## the turn-in at Peter gives the rewards (EXP and items into the inventory).
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const Helpers := preload("res://test/integration/client/hud_helpers.gd")
## Todd's How to Hunt: 3 kills of mob 1 and 3 of item 4000000; 10 EXP and 3
## of 2010002.
const TODD_QUEST: int = 1005
const QUEST_ITEM: int = 4000000
const REWARD: int = 2010002
const TUTORIAL_MOB: int = 1

var client: ClientFixture
var _saved_dialog_position: Variant


func before_each() -> void:
	_saved_dialog_position = NpcDialog.saved_position
	NpcDialog.saved_position = null
	client = ClientFixture.new(self)


func after_each() -> void:
	# The quest helper's redrawn lines are detached and queued for freeing:
	# one frame frees them (else GUT counts them as orphans).
	await wait_process_frames(1)
	client.free_field()
	NpcDialog.saved_position = _saved_dialog_position


func _start() -> void:
	await client.start("Hero", Helpers.MUSHROOM_EAST)


## Answers the open NPC dialogs (the first menu item, Accept, Next, OK, Yes)
## until none is open; returns each shown as [type, buttons, text].
func _answer_all(max_dialogs: int = 12) -> Array:
	var shown: Array = []
	for index: int in max_dialogs:
		if not client.field.hud.is_npc_dialog_open():
			break
		var type: int = client.field.hud.npc_dialog.type
		var buttons: PackedStringArray = Helpers.dialog_buttons(client)
		shown.append([type, Array(buttons), Helpers.dialog_text(client)])
		if type == NpcDialogs.ASK_MENU:
			Helpers.choose(client, 0)
			continue
		for button_name: String in ["Accept", "Next", "OK", "Yes"]:
			if buttons.has(button_name):
				Helpers.press(client, button_name)
				break
	return shown


## Waits out the deferred quest records outside towns (the 1000 ms flush).
func _settle() -> void:
	client.step(40)


func _start_todd_quest() -> Array:
	Helpers.chat_with(client, Helpers.TODD)
	var shown: Array = _answer_all()
	_settle()
	return shown


## Drops one of [param item_id] where the character stands.
func _drop_one(item_id: int) -> void:
	var tab: int = ItemData.get_tab(item_id)
	for slot: int in (client.field.inventory.get(tab, { }) as Dictionary):
		var entry: Variant = client.field.inventory[tab][slot]
		if slot > 0 and entry is Array and int(entry[0]) == item_id:
			client.connection.send(
				InventoryPackets.item_move(
					tab,
					slot,
					0,
					1,
					int(client.field.player.controller.x),
					int(client.field.player.controller.y),
				)
			)
			client.step(3)
			return


## The quest requests the client sent, as [action, quest, npc].
func _quest_actions() -> Array:
	return client.sent_with_op(Packet.QUEST_ACTION).map(
		func(message: Dictionary) -> Array:
			return [int(message["action"]), int(message["quest_id"]), int(message["npc_id"])],
	)


## Kills one tutorial mob with the request the client sends (one melee line
## of its remaining HP).
func _kill_one() -> bool:
	var session: ClientSession = Helpers.own_session(client)
	var ids: Array = session.field.mobs.keys()
	ids.sort()
	for id: int in ids:
		var mob: ServerMob = session.field.mobs[id]
		if mob.hp <= 0 or mob.data.id != TUTORIAL_MOB:
			continue
		var target: Dictionary = { "id": mob.id, "damage": [mob.hp], "delays": [0], "critical": [] }
		client.connection.send(CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [target]))
		client.step(3)
		return true
	return false


func test_todd_quest_menu_dialogs_send_the_start() -> void:
	await _start()
	assert_eq(client.field.quests.records.get_state(TODD_QUEST), QuestRecords.State.NOT_STARTED)
	var shown: Array = _start_todd_quest()
	assert_eq(client.sent_with_op(Packet.NPC_TALK), [] as Array[Dictionary], "no talk request")
	assert_eq((shown[0] as Array)[0], NpcDialogs.ASK_MENU, "the quest menu first")
	assert_eq((shown[1] as Array)[0], NpcDialogs.ACCEPT, "then asks to accept")
	assert_eq((shown[-1] as Array)[0], NpcDialogs.SAY, "the start's yes line after success")
	assert_snapshot("client/hud/todd_start_dialogs", shown)
	var actions: Array = _quest_actions()
	assert_has(actions, [QuestPackets.START, TODD_QUEST, Helpers.TODD])
	assert_has(actions, [QuestPackets.SUCCESS_ACK, TODD_QUEST, 0], "the success acknowledged")
	# (The auto-start quests the field sends on its own come first.)
	assert_snapshot("client/hud/todd_start_actions", actions)
	assert_eq(Helpers.own_session(client).character.quests.get_state(TODD_QUEST), QuestRecords.State.STARTED)
	assert_eq(client.field.quests.records.started.get(TODD_QUEST), "000")
	assert_false(client.field.hud.is_npc_dialog_open())


func test_started_quest_shows_in_the_helper_and_quest_window() -> void:
	await _start()
	_start_todd_quest()
	var helper: QuestHelper = client.field.hud.quest_helper
	assert_has(helper.listed, TODD_QUEST, "auto-added to the quest helper")
	var quest: QuestData = Assets.quest(TODD_QUEST)
	client.field.hud.toggle_quest_window()
	var window: QuestWindow = client.field.hud.quest_window
	await wait_process_frames(2)
	assert_true(window.visible)
	# It opens on In Progress with the quest the server just pointed it at.
	assert_eq(window.get_shown_tab(), QuestWindow.Tab.IN_PROGRESS, "In Progress")
	assert_eq(window.get_focus_quest(), TODD_QUEST, "the server's focus hint")
	var texts: PackedStringArray = Helpers.texts_of(window)
	assert_true(
		Array(texts).any(
			func(text: String) -> bool:
				return text.contains(quest.quest_name),
		),
		"the quest window lists %s: %s" % [quest.quest_name, texts],
	)


## Each kill moves the record's mob count; past the 3 needed nothing more is
## recorded. The mob notice shows the count.
func test_kills_count_up_in_the_quest_record() -> void:
	await _start()
	_start_todd_quest()
	var progress: Array = []
	for index: int in 4:
		assert_true(_kill_one(), "a mob to kill")
		_settle()
		progress.append(client.field.quests.records.started.get(TODD_QUEST, "none"))
	assert_eq(progress, ["001", "002", "003", "003"])
	var mob: MobData = Assets.mob(TUTORIAL_MOB)
	assert_has(Helpers.texts_of(client.field.hud.quest_notices), "%s 3 / 3" % mob.mob_name, "the mob notice")


## With the kills and the items the quest becomes completable: the fading
## "Quest Complete!" notice; turning it in at Peter gives 10 EXP and 3 of
## 2010002 and takes the 3 items.
func test_completing_at_peter_gives_the_rewards() -> void:
	await _start()
	_start_todd_quest()
	for index: int in 3:
		_kill_one()
	_settle()
	assert_eq(Helpers.hud_nodes(client, "QuestCompleteNotice").size(), 0)
	Helpers.make_item(client, QUEST_ITEM, 3)
	_settle()
	assert_eq(Helpers.count_item(client, QUEST_ITEM), 3)
	assert_eq(Helpers.hud_nodes(client, "QuestCompleteNotice").size(), 1, "the Quest Complete! notice")
	var exp_before: int = client.field.player_stats.experience
	var chat_from: int = client.field.hud.chat_log.lines.size()
	assert_true(Helpers.chat_with(client, Helpers.PETER))
	var shown: Array = _answer_all()
	_settle()
	assert_snapshot("client/hud/peter_turn_in_dialogs", shown)
	var actions: Array = _quest_actions()
	assert_has(actions, [QuestPackets.COMPLETE, TODD_QUEST, Helpers.PETER])
	assert_eq(client.field.quests.records.get_state(TODD_QUEST), QuestRecords.State.COMPLETED)
	assert_false(client.field.quests.records.started.has(TODD_QUEST))
	assert_eq(Helpers.count_item(client, QUEST_ITEM), 0)
	assert_eq(Helpers.count_item(client, REWARD), 3)
	assert_eq(client.field.player_stats.experience, exp_before + 10)
	assert_false(TODD_QUEST in client.field.hud.quest_helper.listed, "off the helper")
	assert_eq(QuestFocus.get_quest(client.field.quests.records), 0, "the focus hint went with the quest")
	assert_snapshot("client/hud/peter_turn_in_chat", Helpers.chat_entries(client, chat_from))


## An item an incomplete quest still needs counts as progress for the quest
## helper: a quest the ten minutes dropped goes back on, as a kill puts it
## back. Item counts live in the inventory, not in the quest record, so this
## is the only progress a quest asking only for items ever gets.
func test_an_item_pickup_puts_an_expired_quest_back_on_the_helper() -> void:
	await _start()
	_start_todd_quest()
	var helper: QuestHelper = client.field.hud.quest_helper
	assert_has(helper.listed, TODD_QUEST, "listed from the start")
	helper.expire(Time.get_ticks_msec() + QuestHelper.EXPIRE_MS + 1)
	assert_false(TODD_QUEST in helper.listed, "dropped by the ten minutes")
	Helpers.make_item(client, QUEST_ITEM, 1)
	_settle()
	assert_has(helper.listed, TODD_QUEST, "back after an item pickup")


## An item going the other way takes a listed quest's ten minutes forward but
## doesn't put an absent one back: the client adds off an item's count only
## where the count rose.
func test_losing_a_quest_item_leaves_an_expired_quest_off_the_helper() -> void:
	await _start()
	_start_todd_quest()
	Helpers.make_item(client, QUEST_ITEM, 2)
	_settle()
	var helper: QuestHelper = client.field.hud.quest_helper
	helper.expire(Time.get_ticks_msec() + QuestHelper.EXPIRE_MS + 1)
	assert_false(TODD_QUEST in helper.listed, "dropped by the ten minutes")
	_drop_one(QUEST_ITEM)
	_settle()
	assert_eq(Helpers.count_item(client, QUEST_ITEM), 1, "one item left")
	assert_false(TODD_QUEST in helper.listed, "still off the helper")


## The window's request drops the server's focus hint, on the server and on the client.
func test_the_windows_request_clears_the_focus_hint() -> void:
	await _start()
	_start_todd_quest()
	var character: ServerCharacter = Helpers.own_session(client).character
	assert_eq(QuestFocus.get_quest(character.quests), TODD_QUEST, "the server points at the started quest")
	assert_eq(QuestFocus.get_quest(client.field.quests.records), TODD_QUEST, "and told the client")
	client.connection.send(QuestPackets.quest_focus_clear())
	_settle()
	assert_eq(QuestFocus.get_quest(character.quests), 0, "dropped on the server")
	assert_eq(QuestFocus.get_quest(client.field.quests.records), 0, "and on the client")


## A firework throws its squibs around the character and starts the thirty seconds the pair share: the item is
## used up, the effects land on the field's free layer, and a second one inside the cooldown does nothing.
func test_a_firework_throws_its_squibs() -> void:
	await _start()
	Helpers.make_item(client, Fireworks.SMALL, 1)
	Helpers.make_item(client, Fireworks.BIG, 1)
	_settle()
	var layer: Node2D = client.field.free_effect_layer
	var before: int = layer.get_child_count()
	var slot: int = _slot_of(Fireworks.SMALL)
	client.connection.send(InventoryPackets.script_item(ItemData.Tab.USE, slot, Fireworks.SMALL))
	client.step(5)
	await wait_process_frames(2)
	# A literal count, so a squib the art failed to give would show up here rather than agreeing with itself.
	assert_eq(layer.get_child_count() - before, 3, "the small one's three squibs are up")
	assert_eq(Fireworks.get_bursts(Fireworks.SMALL), 3, "which is what it throws")
	for child: Node in layer.get_children().slice(before):
		assert_true(child is OneShotEffect, "each squib plays once")
		assert_false((child as OneShotEffect).animation.frames.is_empty(), "with frames of its own")
	assert_eq(Helpers.count_item(client, Fireworks.SMALL), 0, "and it is used up")
	var big_slot: int = _slot_of(Fireworks.BIG)
	client.connection.send(InventoryPackets.script_item(ItemData.Tab.USE, big_slot, Fireworks.BIG))
	client.step(5)
	assert_eq(Helpers.count_item(client, Fireworks.BIG), 1, "the big one waits for the shared cooldown")


## The Use slot holding [param item_id], 0 for none.
func _slot_of(item_id: int) -> int:
	var slots: Dictionary = client.field.inventory.get(ItemData.Tab.USE, { })
	for slot: int in slots:
		if int(slots[slot][0]) == item_id:
			return slot
	return 0
