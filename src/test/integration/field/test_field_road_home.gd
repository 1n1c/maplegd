## The Road Home's run on the server (party_quests.gd, road_home_party_quest.gd): what the Moss Firefly asks of a
## party before it starts, the three hollows of stage 1 and the shortcut that follows them, the four doors of
## stage 2, the Tricolor Halls' stumps, the Dimlit Path's dust, Darkwood's death, Zelya's Magic Box and the clock.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## The Faded Threshold, where the Moss Firefly stands.
const THRESHOLD: int = 10006003
const FIREFLY: int = 800101

var harness: Harness


func before_each() -> void:
	seed(41)
	harness = Harness.new()


## [param count] characters of [param level] in The Faded Threshold, the first leading a party of all of them,
## every one past "Light for the Road" unless [param with_quest] says otherwise.
func _party(
	count: int, level: int = RoadHomePartyQuest.MIN_LEVEL, with_quest: bool = true
) -> Array[ClientSession]:
	var members: Array[ClientSession] = []
	for index: int in count:
		var character_name: String = "Member%d" % index
		var stats: CharacterStats = Helpers.make_stats(character_name, level)
		var member: ClientSession = harness.join(character_name, THRESHOLD, stats)
		if with_quest:
			member.character.quests.apply(RoadHomePartyQuest.ENTRY_QUEST, QuestRecords.State.COMPLETED, 0)
		members.append(member)
	harness.send(members[0], PartyPackets.party_request(PartyPackets.CREATE))
	harness.tick()
	for index: int in range(1, count):
		harness.send(members[0], PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Member%d" % index }))
		harness.tick()
		harness.send(members[index], PartyPackets.party_reply(members[0].character.id, PartyPackets.INVITE_ACCEPTED))
		harness.tick()
	for member: ClientSession in members:
		Harness.take(member)
	return members


## Starts the run through the Moss Firefly and moves everyone into stage 1.
func _start(members: Array[ClientSession]) -> RoadHomePartyQuest:
	assert_true(ServerNpcs.talk_anywhere(harness.server, members[0], FIREFLY), "the firefly answered")
	var run: RoadHomePartyQuest = null
	for member: ClientSession in members:
		Helpers.follow(harness, member, Harness.take(member))
		run = harness.server.party_quests.get_road_home_run(member.field.map_id)
	return run


## Moves [param session]'s character to [param map_id], following the transfer as its client would.
func _goto(session: ClientSession, map_id: int) -> void:
	harness.server.set_field(session, map_id)
	harness.tick()
	Helpers.follow(harness, session, Harness.take(session))


## Walks [param session]'s character to the script portal [param portal_name] of its map, uses it and follows
## wherever it leads. The server refuses a portal the character is not standing near.
func _use(session: ClientSession, portal_name: String) -> void:
	for portal: PortalData in session.field.data.portals:
		if portal.portal_name == portal_name:
			session.character.x = portal.x
			session.character.y = portal.y
	harness.send(session, TransferPackets.script_portal(portal_name, session.character.x, session.character.y))
	harness.tick()
	Helpers.follow(harness, session, Harness.take(session))


func test_the_firefly_asks_for_a_party_of_three_past_light_for_the_road() -> void:
	var alone: Array[ClientSession] = _party(1)
	assert_eq(
		harness.server.party_quests.start_road_home(alone[0]),
		PartyQuests.StartResult.MEMBER_COUNT,
		"a party of one is too few",
	)
	harness = Harness.new()
	var low: Array[ClientSession] = _party(3, RoadHomePartyQuest.MIN_LEVEL - 1)
	assert_eq(harness.server.party_quests.start_road_home(low[0]), PartyQuests.StartResult.LEVEL, "level 40 is short")
	harness = Harness.new()
	var unqualified: Array[ClientSession] = _party(3, RoadHomePartyQuest.MIN_LEVEL, false)
	assert_eq(
		harness.server.party_quests.start_road_home(unqualified[0]),
		PartyQuests.StartResult.QUEST,
		"Light for the Road comes first",
	)
	harness = Harness.new()
	var members: Array[ClientSession] = _party(3)
	assert_eq(
		harness.server.party_quests.start_road_home(members[1]),
		PartyQuests.StartResult.NOT_LEADER,
		"the leader asks",
	)
	assert_eq(harness.server.party_quests.start_road_home(members[0]), PartyQuests.StartResult.STARTED)


## Four may go as well as three, and everyone lands in the run's own copy of Down and Down.
func test_a_party_of_four_enters_stage_one_together() -> void:
	var members: Array[ClientSession] = _party(4)
	var run: RoadHomePartyQuest = _start(members)
	assert_not_null(run, "the run started")
	for member: ClientSession in members:
		assert_eq(member.field.map_id, run.get_map(1), "%s is in stage 1" % member.character.stats.character_name)
	assert_eq(run.members.size(), 4)


## Stage 1: a hollow that isn't the run's comes out in its own dead end, whose portal leads back to the start; the
## run's own hollow comes out beside Zelya and clears the stage, and then the shortcut carries the rest down.
func test_only_one_hollow_comes_out_beside_zelya() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	var wrong: int = (run.hollow + 1) % RoadHomePartyQuest.HOLLOWS
	_use(members[0], RoadHomePartyQuest.HOLLOW_PORTAL % wrong)
	assert_eq(members[0].field.map_id, run.get_side_map(RoadHomePartyQuest.BURROW_MAP), "into the maze")
	_use(members[0], RoadHomePartyQuest.BURROW_EXIT_PORTAL % wrong)
	assert_eq(members[0].field.map_id, run.get_map(1), "and back out")
	assert_false(run.cleared.get(1, false), "the wrong maze clears nothing")
	_use(members[0], RoadHomePartyQuest.HOLLOW_PORTAL % run.hollow)
	_use(members[0], RoadHomePartyQuest.BURROW_EXIT_PORTAL % run.hollow)
	assert_true(run.cleared.get(1, false), "the right maze clears stage 1")
	_use(members[1], "shortcut00")
	assert_eq(members[1].field.map_id, run.get_map(1), "the shortcut keeps you in the map")
	_use(members[0], "next00")
	assert_eq(members[0].field.map_id, run.get_map(2), "the way out leads to the Crossroads")


## Stage 2: only the run's own door leads on, and once it is open the others follow it.
func test_one_of_the_four_doors_leads_on() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	run.clear(1)
	_use(members[0], "next00")
	_use(members[1], "shortcut00")
	_use(members[1], "next00")
	var wrong: int = (run.door + 1) % RoadHomePartyQuest.DOORS
	_use(members[0], RoadHomePartyQuest.DOOR_PORTALS[wrong])
	assert_eq(members[0].field.map_id, run.get_map(2), "a wrong door goes nowhere")
	assert_false(run.cleared.get(2, false))
	_use(members[0], RoadHomePartyQuest.DOOR_PORTALS[run.door])
	assert_eq(members[0].field.map_id, run.get_map(3), "the right door leads to the Tricolor Halls")
	assert_true(run.cleared.get(2, false))
	_use(members[1], RoadHomePartyQuest.DOOR_PORTALS[wrong])
	assert_eq(members[1].field.map_id, run.get_map(3), "and now the others follow through any of them")


## Stage 3: the door opens only while a member stands on each set's right stump.
func test_the_tricolor_halls_need_the_right_three_stumps() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	run.clear(1)
	run.clear(2)
	for member: ClientSession in members:
		_goto(member, run.get_map(3))
	var sets: Array = RoadHomePartyQuest.get_stump_sets(harness.server.get_field(run.get_map(3)).data)
	assert_eq(sets.size(), RoadHomePartyQuest.STUMP_SETS, "nine stumps in three sets")
	assert_false(run.check_stumps(), "nobody is standing on one yet")
	for set_index: int in RoadHomePartyQuest.STUMP_SETS:
		var wrong: int = (run.stumps[set_index] + 1) % RoadHomePartyQuest.STUMP_COLORS
		_stand(members[set_index], (sets[set_index] as Array)[wrong])
	assert_false(run.check_stumps(), "the wrong colors answer nothing")
	for set_index: int in RoadHomePartyQuest.STUMP_SETS:
		_stand(members[set_index], (sets[set_index] as Array)[run.stumps[set_index]])
	assert_true(run.check_stumps(), "one member on each right stump")
	harness.tick()
	assert_true(run.cleared.get(3, false), "which opens the door where they stand")
	_use(members[0], "next00")
	assert_eq(members[0].field.map_id, run.get_map(4), "and opens the way to the Dimlit Path")


## Stage 4: the way out waits for the party's 50 Glowing Dust, and takes it.
func test_the_dimlit_path_wants_fifty_glowing_dust() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	for stage: int in [1, 2, 3]:
		run.clear(stage)
	for member: ClientSession in members:
		_goto(member, run.get_map(4))
	assert_eq(run.count_dust(), 0)
	GameServer.give_item(members[0], RoadHomePartyQuest.DUST, 20)
	GameServer.give_item(members[1], RoadHomePartyQuest.DUST, 20)
	assert_eq(run.count_dust(), 40, "the party's dust counts together")
	_use(members[0], "next00")
	assert_eq(members[0].field.map_id, run.get_map(4), "40 is not enough")
	GameServer.give_item(members[2], RoadHomePartyQuest.DUST, RoadHomePartyQuest.DUST_NEEDED - 40)
	_use(members[0], "next00")
	assert_true(run.cleared.get(4, false), "what the stage asks for clears it")
	assert_eq(run.count_dust(), 0, "and the stage takes the dust")
	assert_eq(members[0].field.map_id, run.get_map(5), "on to The Abandoned House")


## Stage 5: Darkwood's death clears the stage, and Zelya's Home hands over one Magic Box each.
func test_darkwood_clears_the_last_stage_and_zelya_gives_her_box() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	for stage: int in [1, 2, 3, 4]:
		run.clear(stage)
	_goto(members[0], run.get_map(5))
	for _step: int in 5:
		harness.tick()
	var field: ServerField = harness.server.get_field(run.get_map(5))
	var darkwood: ServerMob = null
	for mob: ServerMob in field.mobs.values():
		if mob.data.id == RoadHomePartyQuest.DARKWOOD:
			darkwood = mob
	assert_not_null(darkwood, "Darkwood is on the map")
	field.kill(darkwood, members[0], 0)
	assert_true(run.cleared.get(5, false), "its death clears the stage")
	_use(members[0], "next00")
	assert_eq(members[0].field.map_id, run.get_side_map(RoadHomePartyQuest.HOUSE_MAP), "into Zelya's Home")
	assert_eq(_count(members[0], RoadHomePartyQuest.MAGIC_BOX), 1, "with her Magic Box")
	_goto(members[0], run.get_map(5))
	_use(members[0], "next00")
	assert_eq(_count(members[0], RoadHomePartyQuest.MAGIC_BOX), 1, "walking back in gives no second box")
	_use(members[0], "bonus00")
	assert_eq(members[0].field.map_id, run.get_side_map(RoadHomePartyQuest.BONUS_MAP), "and on to the bonus map")


## The run's clock sends everyone to Road's End when it is up.
func test_the_clock_sends_everyone_to_roads_end() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	run.end_ms = harness.server.now_ms
	harness.tick()
	assert_true(run.ended, "the run is over")
	for member: ClientSession in members:
		Helpers.follow(harness, member, Harness.take(member))
		assert_eq(member.field.map_id, run.get_side_map(RoadHomePartyQuest.EXIT_MAP))


## Puts [param session]'s character in the middle of [param stump].
func _stand(session: ClientSession, stump: Rect2i) -> void:
	session.character.x = stump.get_center().x
	session.character.y = stump.get_center().y


func _count(session: ClientSession, item_id: int) -> int:
	var count: int = 0
	for entry: Array in session.character.inventory.tabs.get(ItemData.get_tab(item_id), { }).values():
		if int(entry[0]) == item_id:
			count += int(entry[1])
	return count


## Stage 4's monsters carry the dust: the guide has one full wave, the flower included, giving about 41 of the 50,
## so a wave is 36 and the stage needs one respawn. Two from a Myewood and one from a Rotten Mushroom come to
## exactly that over the stage's 8 and 20 of them.
func test_the_stage_four_monsters_drop_the_dust() -> void:
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	for stage: int in [1, 2, 3]:
		run.clear(stage)
	_goto(members[0], run.get_map(4))
	var field: ServerField = harness.server.get_field(run.get_map(4))
	var table: DropTableData = harness.server.drop_table
	var wave: int = 0
	for mob_id: int in [RoadHomePartyQuest.MYEWOOD, RoadHomePartyQuest.ROTTEN_MUSHROOM]:
		var drops: MobDropsData = table.get_drops(mob_id)
		assert_not_null(drops, "mob %d has a table" % mob_id)
		var dust: DropEntryData = null
		for entry: DropEntryData in drops.items:
			if entry.item_id == RoadHomePartyQuest.DUST:
				dust = entry
		assert_not_null(dust, "mob %d carries the dust" % mob_id)
		assert_eq(dust.chance, 1.0, "every one of them has it")
		wave += dust.max_count * (8 if mob_id == RoadHomePartyQuest.MYEWOOD else 20)
	assert_eq(wave + RoadHomePartyQuest.FLOWER_DUST, 41, "a wave and the flower, as the guide counts them")
	assert_lt(
		wave + RoadHomePartyQuest.FLOWER_DUST,
		RoadHomePartyQuest.DUST_NEEDED,
		"a wave and the flower fall short of the toll",
	)
	# And it really falls: a dropped item is gated on quests that want it, which this one is not.
	var mob: ServerMob = null
	for candidate: ServerMob in field.mobs.values():
		if candidate.data.id == RoadHomePartyQuest.ROTTEN_MUSHROOM:
			mob = candidate
	assert_not_null(mob, "a Rotten Mushroom is on the map")
	field.kill(mob, members[0], 0)
	var dropped: int = 0
	for drop: ServerDrop in field.drops.values():
		if drop.item_id == RoadHomePartyQuest.DUST:
			dropped += drop.count
	assert_eq(dropped, 1, "its dust is on the floor")


## Opening the box: five Orange Potions every time, and one weighted pull beside them.
func test_the_magic_box_opens_into_its_potions_and_one_prize() -> void:
	var entry: Dictionary = ScriptItemTable.ITEMS[RoadHomePartyQuest.MAGIC_BOX]
	assert_eq(entry["kind"], "random")
	assert_eq(entry["items"], ScriptItemTable.ZELYA_POTIONS, "the potions every box holds")
	for row: Array in (entry["pool"] as Array) + (entry["items"] as Array):
		assert_not_null(Assets.item(int(row[0])), "item %d is in the client" % int(row[0]))
		assert_gt(int(row[3]) if row.size() > 3 else 1, 0, "item %d has a weight" % int(row[0]))
	var pool: Array = (entry["pool"] as Array).map(
		func(row: Array) -> int:
			return int(row[0]),
	)
	assert_does_not_have(pool, 2000001, "the fixed potions are not pulled a second time")
	for item_id: int in [1002213, 1002214, 1002215, 1002216, 3000069, 3000070, 3000071]:
		assert_has(pool, item_id, "Nexon's notes name item %d" % item_id)
	var session: ClientSession = harness.join("Opener", THRESHOLD)
	GameServer.give_item(session, RoadHomePartyQuest.MAGIC_BOX, 1)
	var slot: int = 0
	for key: int in session.character.inventory.tabs[ItemData.Tab.USE]:
		if int(session.character.inventory.tabs[ItemData.Tab.USE][key][0]) == RoadHomePartyQuest.MAGIC_BOX:
			slot = key
	ServerScriptItems.use(
		harness.server,
		session,
		{ "tab": ItemData.Tab.USE, "slot": slot, "item_id": RoadHomePartyQuest.MAGIC_BOX },
	)
	harness.tick(100)
	assert_eq(_count(session, 2000001), 5, "five Orange Potions")
	var prizes: int = 0
	for row: Array in entry["pool"] as Array:
		prizes += _count(session, int(row[0]))
	assert_gt(prizes, 0, "and one prize")
	assert_eq(_count(session, RoadHomePartyQuest.MAGIC_BOX), 0, "the box is used up")


## The four boxes in Zelya's Home: NiaMeowDB's breakable page is the only account of what they hold, so their
## chances are the shares of its votes, which come to one item a box.
func test_the_boxes_in_zelyas_home_hold_what_players_report() -> void:
	var rated: Array[int] = [2000004, 4003006, 4003005, 4003008, 4003007, 3000064, 3000066]
	var table: MobDropsData = harness.server.drop_table.get_reactor_drops(1000015)
	assert_not_null(table, "Zelya's Box has a table")
	var chances: float = 0.0
	for entry: DropEntryData in table.items:
		assert_not_null(Assets.item(entry.item_id), "item %d is in the client" % entry.item_id)
		chances += entry.chance
		if entry.chance == 0.0:
			assert_does_not_have(rated, entry.item_id, "item %d waits for a rate" % entry.item_id)
		else:
			assert_has(rated, entry.item_id, "item %d is one players report" % entry.item_id)
	assert_almost_eq(chances, 1.0, 0.001, "one item a box, since each rolls on its own chance")
	var members: Array[ClientSession] = _party(3)
	var run: RoadHomePartyQuest = _start(members)
	for stage: int in [1, 2, 3, 4, 5]:
		run.clear(stage)
	_goto(members[0], run.get_side_map(RoadHomePartyQuest.HOUSE_MAP))
	harness.tick(5000)
	Harness.take(members[0])
	var field: ServerField = members[0].field
	assert_eq(field.reactors.size(), 4, "four boxes to break")
	for box: int in field.reactors.keys():
		for _hit: int in 10:
			harness.send(members[0], ReactorPackets.reactor_hit(box, 0, 0, 0))
			harness.step(members[0], 1000)
			if not field.reactors[box]["alive"]:
				break
		assert_false(field.reactors[box]["alive"], "box %d breaks in ten hits" % box)
	harness.tick(4000)
	for drop: ServerDrop in field.drops.values():
		assert_has(rated, drop.item_id, "a broken box gives one of the reported items")
	assert_gt(field.drops.size(), 0, "and the four of them give something")
