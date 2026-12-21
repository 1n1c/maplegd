## One run of "The Road Home", Classic World v3.0's Forgotten Hollow party quest (PQ_03 in the client's portal and
## map scripts): a party of 3 or 4, every member level 41 or higher and past "Light for the Road", enters from the
## Moss Firefly in The Faded Threshold and has 45 minutes for five stages, through copies of the nine maps sharing
## one instance number. CW runs it on Windia's channels 10-19 and Zenith's 5-6; that is a server-load measure the
## clone doesn't copy, as with KPQ's channel range.
##
## The requirements, the clock, the stage count and the rewards are Nexon's December 2026 patch notes. The stage
## mechanics follow meowdb's FHPQ guide, the community's account of CW, as [KerningPartyQuest]'s rules follow its
## KPQ guide; the map data bears that account out, with 6 breakable flowers in Deep Burrow, 4 boxes of 10 hits in
## Zelya's Home and a bonus map of 5 Raffle, 3 Aqumander, 3 Rafflesia and 3 Duskmander, all as the guide describes.
##
## What no source has is how a stage decides it is cleared: CW's party quest scripts run on its server, and the
## client holds only the maps, the reactors and the portals' script names. Those rules are the clone's own and are
## marked [A] below.
## - Stage 1, Down and Down with the Deep Burrow mazes: three tree hollows, each dropping into its own walled maze;
##   one maze comes out beside Zelya at the exit, and which one that is changes every run. [A] Coming out of the
##   run's hollow clears the stage, and the other two come out in their own dead end, whose random portal returns
##   the character to the start to try another. The shortcut by the start carries the rest of the party down once
##   the stage is cleared, which is what a shortcut in a maze stage is for.
## - Stage 2, Crossroads of Corruption: four doors, each under Corrupted Sludge, one of which leads on, again by
##   run. [A] The right door clears the stage, and afterwards all four lead on so that nobody is left behind.
## - Stage 3, The Tricolor Halls: nine stumps in three sets, each set red, blue and green from the left; one stump
##   per set is the answer, so 27 combinations, and a wrong try costs neither HP nor time. [A] The door opens the
##   moment one member stands on each of the three right stumps, which is the reading that needs no NPC to ask and
##   the only one that works: whoever walks to the door has stepped off their own stump by the time they reach it.
## - Stage 4, The Dimlit Path: 75 Glowing Dust from the stage's monsters, 5 of them from its one glowing flower.
##   [A] The dust is taken when the stage clears, as KPQ takes its passes.
## - Stage 5, The Abandoned House: Darkwood. Its heal below 70%, its two clones and its weakness are its own mob
##   skills (114, 122 and 200 in its data), so the fight needs nothing here beyond noticing that it died.
## - After the clear: Zelya's Home gives every member a Zelya's Magic Box and holds four boxes to break, its
##   glowing portal leads to the bonus map, and Road's End is the exit, where a member who drops out lands.
class_name RoadHomePartyQuest
extends PartyQuestRun

## Stages 1-5. Deep Burrow belongs to stage 1 and is not one of them.
const STAGE_MAPS: Array[int] = [80004000, 80004200, 80004300, 80004400, 80004500]
const BURROW_MAP: int = 80004100
const HOUSE_MAP: int = 80004600
const BONUS_MAP: int = 80004800
const EXIT_MAP: int = 80004700
const MEMBERS_MIN: int = 3
const MEMBERS_MAX: int = 4
const MIN_LEVEL: int = 41
## "Light for the Road" (3 Glowing Pollen for the Moss Firefly), the one quest the party quest asks for.
const ENTRY_QUEST: int = 10605
const RUN_MS: int = 45 * 60 * 1000
const HOLLOWS: int = 3
const DOORS: int = 4
const STUMP_SETS: int = 3
const STUMP_COLORS: int = 3
const DUST: int = 4001024
## The two monsters of the Dimlit Path that carry the dust: 8 Myewood of 2 each and 20 Rotten Mushrooms of 1
## come to the 36 a full wave gives in the guide's count, 41 with the flower's 5.
const MYEWOOD: int = 800032
const ROTTEN_MUSHROOM: int = 800033
const DUST_NEEDED: int = 75
## The glowing flower on the Dimlit Path's bottom floor, and the dust it gives (player reports in the guide). It
## does not grow back, so it is worth taking the long way for.
const FLOWER: int = 1000014
const FLOWER_DUST: int = 5
const SLUDGE: int = 1000016
## The Corrupted Sludge's last state: the way is open. Its four states all carry a hit event, unlike the flower's
## and the boxes', which end in a state that takes no more hits - the sludge is cleared by the stage, not by hits.
const SLUDGE_CLEARED: int = 3
const MAGIC_BOX: int = 2430002
## Darkwood, the boss of the last stage: level 50 with a boss HP bar, and the only mob here worth naming.
const DARKWOOD: int = 800035
## Stage-clear EXP and Zelya's Home's, as the guide's chat shows them for a level 48 character. Stand-ins like
## KPQ's: live scales them with level (1,800 and 4,000 from level 67 up) by a rule no source gives.
const CLEAR_EXP: int = 1276
const HOUSE_EXP: int = 3062
## The portals and spawn points this run moves characters between, as the maps name them: the three hollows at the
## top of Down and Down (in00-in02) and the three maze exits of Deep Burrow (down00-down02), the tops of the three
## mazes (top00-top02), the three dead ends a wrong hollow comes out in (out00-out02), the clear spot beside Zelya
## (clear00) and the start (st00).
const HOLLOW_PORTAL: String = "in%02d"
const BURROW_EXIT_PORTAL: String = "down%02d"
const BURROW_TOP: String = "top%02d"
const DEAD_END: String = "out%02d"
const CLEAR_SPOT: String = "clear00"
const START_SPOT: String = "st00"
## Stage 2's four doors, in the order the run's draw counts them: the two down the sides, then the two on the
## ledges, matching the names the map gives their portals.
const DOOR_PORTALS: Array[String] = ["down00", "down01", "rand00", "rand01"]
## Zelya's lines, from the guide's screenshots of each stage. Stage 5 has none recorded, so it says nothing.
const STAGE_LINES: Array[String] = [
	"Find the right tree hollow and follow me down!",
	"I'm sure one of these four entrances leads to my home!",
	"Find the 3 Platforms that can open the door to the next stage!",
	"Gather %d Glowing Dust to clear the way to the next stage." % DUST_NEEDED,
	"",
]

## Which of the three hollows comes out beside Zelya, which of the four doors leads on, and the right stump of each
## of stage 3's three sets: one draw per run, as the guide says each changes between runs.
var hollow: int = 0
var door: int = 0
var stumps: Array[int] = []
var cleared: Dictionary[int, bool] = { }
## Who has had their Zelya's Magic Box, so walking back in doesn't hand out another.
var boxed: Dictionary[int, bool] = { }
var end_ms: int = 0


func _init(game_server: GameServer, party: ServerParty, instance: int) -> void:
	super(game_server, party, instance)
	end_ms = server.now_ms + RUN_MS
	hollow = randi() % HOLLOWS
	door = randi() % DOORS
	for _set: int in STUMP_SETS:
		stumps.append(randi() % STUMP_COLORS)


func get_instance_bases() -> Array[int]:
	var bases: Array[int] = STAGE_MAPS.duplicate()
	bases.append_array([BURROW_MAP, HOUSE_MAP, BONUS_MAP, EXIT_MAP])
	return bases


## The map of stage [param stage] (1-5) in this run.
func get_map(stage: int) -> int:
	return STAGE_MAPS[stage - 1] + index


## The stage map [param map_id] is in this run, or 0 for its other maps.
func get_stage(map_id: int) -> int:
	for stage: int in range(1, STAGE_MAPS.size() + 1):
		if get_map(stage) == map_id:
			return stage
	return 0


## This run's copy of [param base] (Deep Burrow, Zelya's Home, the bonus map, the exit).
func get_side_map(base: int) -> int:
	return base + index


## [param session] entered one of the run's maps: the run's clock, Zelya's line for a stage, and Zelya's Home
## hands over its Magic Box.
func on_field_entered(session: ClientSession) -> void:
	@warning_ignore("integer_division")
	session.send_to_client(ClockPackets.clock_timer(maxi((end_ms - server.now_ms) / 1000, 0)))
	var stage: int = get_stage(session.field.map_id)
	if stage > 0 and not cleared.get(stage, false) and not STAGE_LINES[stage - 1].is_empty():
		session.send_to_client(ChatPackets.notice_line(STAGE_LINES[stage - 1]))
	if session.field.map_id == get_side_map(HOUSE_MAP):
		_give_box(session)


## Stage [param stage] is cleared: the sludge over its way out goes, and the members there get the EXP.
func clear(stage: int) -> void:
	if cleared.get(stage, false):
		return
	cleared[stage] = true
	var field: ServerField = server.get_field(get_map(stage))
	if field == null:
		return
	for reactor: Dictionary in field.reactors.values():
		if (reactor["template"] as ReactorTemplate).id == SLUDGE:
			field.set_reactor_state(reactor, SLUDGE_CLEARED)
	for session: ClientSession in field.sessions:
		if session.character.id in members:
			_give_exp(session, CLEAR_EXP)


## Whether the members of this run standing on stage 3's stumps answer it: one on each set's right stump.
## The nine stumps are the map's own areas, which keep no names here, so the sets are read off the floor they sit
## on and their order from the left, as the guide reads them: the two upper sets are the left and right ones, the
## lower set between them is the middle, and each set runs red, blue, green from the left.
func check_stumps() -> bool:
	var field: ServerField = server.get_field(get_map(3))
	if field == null:
		return false
	var sets: Array = get_stump_sets(field.data)
	if sets.size() != STUMP_SETS:
		return false
	var standing: Array[int] = []
	for session: ClientSession in field.sessions:
		if session.character.id not in members or session.character.stats.hp <= 0:
			continue
		var at := Vector2i(session.character.x, session.character.y)
		for set_index: int in sets.size():
			var colors: Array = sets[set_index]
			for color: int in colors.size():
				if (colors[color] as Rect2i).has_point(at):
					standing.append(set_index * STUMP_COLORS + color)
	for set_index: int in STUMP_SETS:
		if set_index * STUMP_COLORS + stumps[set_index] not in standing:
			return false
	return true


## [param data]'s nine stumps as three sets of three rectangles, each set ordered from the left. Empty unless the
## map has exactly nine areas, six of them sharing the upper floor.
static func get_stump_sets(data: MapData) -> Array:
	if data == null or data.areas.size() != STUMP_SETS * STUMP_COLORS:
		return []
	var sorted: Array[Rect2i] = data.areas.duplicate()
	sorted.sort_custom(
		func(left: Rect2i, right: Rect2i) -> bool:
			return left.position.y < right.position.y if left.position.y != right.position.y else (
				left.position.x < right.position.x
			)
	)
	var upper: Array[Rect2i] = sorted.slice(0, 6)
	var lower: Array[Rect2i] = sorted.slice(6, 9)
	if upper[0].position.y != upper[5].position.y or lower[0].position.y == upper[0].position.y:
		return []
	return [upper.slice(0, 3), lower, upper.slice(3, 6)]


## The Glowing Dust this run's members hold on the Dimlit Path.
func count_dust() -> int:
	var field: ServerField = server.get_field(get_map(4))
	if field == null:
		return 0
	var count: int = 0
	for session: ClientSession in field.sessions:
		if session.character.id not in members:
			continue
		for entry: Array in session.character.inventory.tabs.get(ItemData.get_tab(DUST), { }).values():
			if int(entry[0]) == DUST:
				count += int(entry[1])
	return count


## Stage 4's way out: open once the party has gathered its dust, which the stage then takes.
func take_dust() -> bool:
	if cleared.get(4, false):
		return true
	if count_dust() < DUST_NEEDED:
		return false
	var field: ServerField = server.get_field(get_map(4))
	if field == null:
		return false
	for session: ClientSession in field.sessions:
		if session.character.id in members:
			PartyQuests.take_all(session, DUST)
	clear(4)
	return true


## A monster of one of the run's maps died: Darkwood's death clears stage 5.
func on_mob_killed(field: ServerField, mob: ServerMob, _session: ClientSession) -> void:
	if field.map_id == get_map(5) and mob.data.id == DARKWOOD:
		clear(5)


## A reactor was broken: the Dimlit Path's glowing flower gives its dust to whoever broke it. Zelya's boxes and the
## Deep Burrow's flowers drop what their own reactor data drops, which needs nothing here.
func on_reactor_broken(field: ServerField, reactor: Dictionary, session: ClientSession, _delay_ms: int) -> void:
	if field.map_id != get_map(4) or (reactor["template"] as ReactorTemplate).id != FLOWER:
		return
	if session.character.id in members:
		GameServer.give_item(session, DUST, FLOWER_DUST)


## Watches stage 3's stumps, runs the drop-outs, and ends the run when its time is up or too few are left.
func tick() -> void:
	if ended:
		return
	if cleared.get(2, false) and not cleared.get(3, false) and check_stumps():
		clear(3)
	for character_id: int in members.duplicate():
		var session: ClientSession = find_session(character_id)
		var map_id: int = get_session_map(session)
		if session == null or (map_id != 0 and get_stage(map_id) == 0 and map_id - index not in get_instance_bases()):
			members.erase(character_id)
	# Below the party quest's own minimum the run cannot go on: stage 3 needs three members standing on stumps.
	var too_few: bool = members.size() < MEMBERS_MIN and not cleared.get(3, false)
	if members.is_empty() or too_few or server.now_ms - end_ms >= 0:
		end()


## Sends everyone still in the run to Road's End.
func end() -> void:
	ended = true
	for character_id: int in members:
		var session: ClientSession = find_session(character_id)
		if session != null:
			server.set_field(session, get_side_map(EXIT_MAP))
	members.clear()


## Zelya's Magic Box, once per member: Nexon's notes say walking into her house after the clear gives it.
func _give_box(session: ClientSession) -> void:
	var character_id: int = session.character.id
	if character_id not in members or boxed.get(character_id, false):
		return
	boxed[character_id] = true
	GameServer.give_item(session, MAGIC_BOX, 1)
	_give_exp(session, HOUSE_EXP)


## The hollow or maze exit [param portal_name] is, or -1: in00 and down00 are the first, and so on.
static func get_hollow_index(portal_name: String) -> int:
	for hollow_index: int in HOLLOWS:
		if portal_name in [HOLLOW_PORTAL % hollow_index, BURROW_EXIT_PORTAL % hollow_index]:
			return hollow_index
	return -1


func _give_exp(session: ClientSession, amount: int) -> void:
	if session.character.stats.hp <= 0:
		return
	var changed: Array[String] = session.character.gain_exp(amount, server.exp_table)
	session.send_to_client(MessagePackets.inc_exp(amount, true, true))
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(changed)))
