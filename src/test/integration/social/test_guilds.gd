## Guilds (core/guilds.gd, server/server_guild.gd, server/server_guilds.gd, guild.md): the guild record and what
## it keeps, the roster's order, the ranks' authority, the registry per world, the fees the server owns, the
## settings the client is sent, and the contract a player has open.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const FieldHelpers = preload("res://test/integration/field/field_helpers.gd")
## Mariel, the Guild Manager, and Inky beside her in the Harbor Registry Office off Lith Harbour.
const HEADQUARTERS: int = 10000004
const LITH_HARBOUR: int = 10000000
const MARIEL: int = 113
const INKY: int = 114

var harness: Harness
var master: ClientSession
var officer: ClientSession
var recruit: ClientSession


func before_each() -> void:
	harness = Harness.new(2)
	var joined: Array[ClientSession] = Social.join_all(harness, ["Master", "Officer", "Recruit"])
	master = joined[0]
	officer = joined[1]
	recruit = joined[2]


func after_each() -> void:
	# The fixed clock some of these tests set is a static one, so it has to be put back for what follows.
	GameServer.unix_time_override = -1.0


func everyone() -> Array[ClientSession]:
	return [master, officer, recruit]


## What each of [param sessions] has been sent since the last drain, after a tick.
func taken(session: ClientSession) -> Array[Dictionary]:
	return ServerHarness.take(session)


func get_guilds() -> ServerGuilds:
	return harness.world.guilds


## A guild of all three, the Master first and the others at ranks 2 and 5.
func make_guild(guild_name: String = "Cosmic") -> ServerGuild:
	var guild := ServerGuild.new(0, guild_name)
	guild.master_id = master.character.id
	guild.set_member(master.character, master.channel, Guilds.MASTER_RANK)
	guild.set_member(officer.character, officer.channel, 2)
	guild.set_member(recruit.character, recruit.channel, Guilds.JOIN_RANK)
	get_guilds().save(guild)
	return guild


func test_a_new_guild_starts_with_the_five_ranks_and_their_masks() -> void:
	var guild := ServerGuild.new(0, "Cosmic")
	assert_eq(Array(guild.rank_names), ["Master", "Officer", "Veteran", "Member", "Recruit"], "the five names")
	assert_eq(guild.rank_masks[0], Guilds.ALL_PERMISSIONS, "the Master may do everything")
	assert_eq(guild.rank_masks[1], Guilds.ALL_PERMISSIONS, "an Officer may do everything too")
	assert_eq(guild.rank_masks[2], Guilds.CAN_INVITE | Guilds.CAN_CHANGE_RANK, "a Veteran invites and moves ranks")
	assert_eq(guild.rank_masks[3], Guilds.CAN_INVITE, "a Member only invites")
	assert_eq(guild.rank_masks[4], 0, "and a Recruit does nothing")
	assert_eq(guild.capacity, 20, "a new guild holds twenty")
	assert_false(guild.tag_live, "and has no Guild Tag")


func test_a_rank_may_only_do_what_its_mask_holds() -> void:
	var guild: ServerGuild = make_guild()
	assert_true(guild.can(officer.character.id, Guilds.CAN_INVITE), "an Officer invites")
	assert_true(guild.can(officer.character.id, Guilds.CAN_EMBLEM), "and holds the rest of it as well")
	assert_false(guild.can(recruit.character.id, Guilds.CAN_INVITE), "the lowest rank does nothing")
	assert_false(guild.can(0, Guilds.CAN_INVITE), "and someone outside the guild nothing at all")
	for permission: int in Guilds.PERMISSION_BITS:
		assert_true(guild.can(master.character.id, permission), "the Master may do everything")


func test_the_master_keeps_every_permission_whatever_rank_one_holds() -> void:
	var guild: ServerGuild = make_guild()
	guild.rank_masks[0] = 0
	assert_true(guild.can(master.character.id, Guilds.CAN_MANAGE), "the rank's mask does not bind the Master")


func test_the_roster_draws_the_online_first_then_by_rank_then_by_name() -> void:
	var guild: ServerGuild = make_guild()
	# The Officer away: the Recruit outranks nobody but is here, so the Officer sinks below them.
	guild.set_member(officer.character, Guilds.OFFLINE)
	var listed: Array[int] = guild.get_listed_ids()
	assert_eq(listed[0], master.character.id, "the Master leads the online ones")
	assert_eq(listed[1], recruit.character.id, "an online Recruit draws above an absent Officer")
	assert_eq(listed[2], officer.character.id, "whoever is away sinks to the bottom")
	guild.set_member(officer.character, officer.channel, 2)
	assert_eq(guild.get_listed_ids()[1], officer.character.id, "and back by rank once online again")


func test_members_of_one_rank_sort_by_name_ignoring_case() -> void:
	var guild: ServerGuild = make_guild()
	guild.members[11] = { "name": "zoe", "job": 0, "level": 10, "rank": 3, "channel": 0, "joined": 0 }
	guild.members[12] = { "name": "Abe", "job": 0, "level": 10, "rank": 3, "channel": 0, "joined": 0 }
	var listed: Array[int] = guild.get_listed_ids()
	assert_lt(listed.find(12), listed.find(11), "Abe before zoe, as the client compares them")


func test_the_record_carries_each_members_job_and_level() -> void:
	var guild: ServerGuild = make_guild()
	var record: Dictionary = guild.describe()
	var first: Dictionary = (record["members"] as Array)[0]
	assert_eq(first["character_id"], master.character.id)
	assert_eq(first["job"], master.character.stats.job, "the job the roster's column draws")
	assert_eq(first["level"], master.character.stats.level, "and the level beside it")
	assert_eq(record["capacity"], 20, "the count line's second number")


func test_a_guild_round_trips_through_its_stored_form() -> void:
	var guild: ServerGuild = make_guild()
	guild.notices[0] = "Welcome"
	guild.description = "A guild of three"
	guild.background = 1004
	guild.mark = 2001
	guild.rank_names[2] = "Elder"
	var copy: ServerGuild = ServerGuild.from_data(guild.to_data())
	assert_eq(copy.name, "Cosmic")
	assert_eq(copy.master_id, guild.master_id)
	assert_eq(Array(copy.notices), ["Welcome", "", ""])
	assert_eq(copy.description, "A guild of three")
	assert_eq(copy.background, 1004)
	assert_eq(copy.mark, 2001)
	assert_eq(Array(copy.rank_names), Array(guild.rank_names), "the renamed rank with the rest")
	assert_eq(copy.members.size(), 3, "and every member, rank and all")
	assert_eq(copy.get_rank(officer.character.id), 2)
	assert_false(copy.is_online(master.character.id), "nobody is online until a session says so")


func test_the_registry_finds_a_guild_by_member_and_by_name() -> void:
	var guild: ServerGuild = make_guild()
	var guilds: ServerGuilds = get_guilds()
	assert_gt(guild.id, 0, "a guild founded here is given an id")
	assert_eq(guilds.find_guild(guild.id), guild)
	assert_eq(guilds.find_guild_of(officer.character.id), guild)
	assert_eq(guilds.find_guild_by_name("cosmic"), guild, "the name ignores case, since no two may share one")
	assert_null(guilds.find_guild_by_name("Nobody"))
	guilds.remove(guild)
	assert_null(guilds.find_guild_of(officer.character.id), "and a disbanded guild leaves nobody in it")


func test_the_channels_of_a_world_share_one_registry() -> void:
	assert_eq(harness.world.channels[1].world.guilds, get_guilds(), "a guild's members may be on any channel")


func test_everyone_in_the_guild_is_sent_each_change() -> void:
	var guild: ServerGuild = make_guild()
	Social.drain(harness, everyone())
	get_guilds().send_guild_data(guild)
	harness.tick()
	for session: ClientSession in everyone():
		var sent: Array[Dictionary] = Social.events(taken(session), Packet.GUILD_DATA)
		assert_eq(sent.size(), 1, "each member is sent the record")
		assert_eq((sent[0]["guild"] as Dictionary)["name"], "Cosmic")


func test_a_session_is_sent_the_settings_before_its_guild() -> void:
	var guild: ServerGuild = make_guild()
	Social.drain(harness, everyone())
	get_guilds().send_to_session(master)
	harness.tick()
	var got: Array[Dictionary] = taken(master)
	var sent: Array[Dictionary] = Social.events(got, Packet.GUILD_CONFIG)
	assert_eq(sent.size(), 1, "the settings reach the client first, or no guild window can draw")
	var config: Dictionary = sent[0]["config"]
	assert_eq(config["rank_names"], Guilds.DEFAULT_RANK_NAMES)
	assert_eq(config["invite_seconds"], 180)
	assert_eq(Social.events(got, Packet.GUILD_DATA).size(), 1, "then the guild itself")
	assert_lt(got.find(sent[0]), got.find(Social.events(got, Packet.GUILD_DATA)[0]), "in that order")
	assert_eq(guild.id, get_guilds().find_guild_of(master.character.id).id)


func test_a_session_with_no_guild_is_sent_the_empty_state() -> void:
	Social.drain(harness, everyone())
	get_guilds().send_to_session(recruit)
	harness.tick()
	var sent: Array[Dictionary] = Social.events(taken(recruit), Packet.GUILD_DATA)
	assert_eq(sent.size(), 1)
	assert_eq(sent[0]["guild"], { }, "no guild of one's own")


func test_a_member_arriving_and_leaving_moves_through_the_roster() -> void:
	var guild: ServerGuild = make_guild()
	get_guilds().on_leave_game(officer, false)
	assert_false(guild.is_online(officer.character.id), "a disconnect marks them away")
	get_guilds().on_enter_game(officer)
	assert_true(guild.is_online(officer.character.id))
	get_guilds().on_leave_game(officer, true)
	assert_true(guild.is_online(officer.character.id), "a channel change keeps the roster as it was")


func test_a_player_holds_one_contract_at_a_time() -> void:
	var guilds: ServerGuilds = get_guilds()
	make_guild()
	Social.drain(harness, everyone())
	guilds.open_contract(master, GuildPackets.CONTRACT_EXPAND, 250000, { "from_members": 20, "to_members": 25 })
	harness.tick()
	var sent: Array[Dictionary] = Social.events(taken(master), Packet.GUILD_CONTRACT)
	assert_eq(sent.size(), 1)
	assert_eq(sent[0]["kind"], GuildPackets.CONTRACT_EXPAND)
	assert_eq(sent[0]["fee"], 250000)
	assert_eq(sent[0]["to_members"], 25)
	assert_eq(guilds.get_contract(master)["kind"], GuildPackets.CONTRACT_EXPAND, "the server knows which it is")
	guilds.open_contract(master, GuildPackets.CONTRACT_TAG, 500000)
	assert_eq(guilds.get_contract(master)["kind"], GuildPackets.CONTRACT_TAG, "a second replaces the first")
	guilds.close_contract(master)
	assert_eq(guilds.get_contract(master), { }, "and closing it leaves none open")


func test_a_disconnect_closes_the_contract_it_left_open() -> void:
	make_guild()
	get_guilds().open_contract(master, GuildPackets.CONTRACT_TAG, 500000)
	get_guilds().on_leave_game(master, false)
	assert_eq(get_guilds().get_contract(master), { }, "nothing is owed by someone who has gone")


func test_an_invitation_nobody_answers_runs_out() -> void:
	var guilds: ServerGuilds = get_guilds()
	var guild: ServerGuild = make_guild()
	guilds.invites[recruit.character.id] = {
		"guild_id": guild.id,
		"inviter": "Master",
		"expires_ms": ServerGuilds.INVITE_TIMEOUT_MS,
	}
	guilds.tick(ServerGuilds.INVITE_TIMEOUT_MS - 1000)
	assert_true(guilds.invites.has(recruit.character.id), "it stands for its three minutes")
	guilds.tick(1000)
	assert_false(guilds.invites.has(recruit.character.id), "then it is gone")


func test_growing_the_guild_costs_ten_thousand_for_every_member_it_will_hold() -> void:
	assert_eq(ServerGuilds.get_expand_price(25), 250000, "the first step")
	assert_eq(ServerGuilds.get_expand_price(200), 2000000, "and the last")
	var capacity: int = Guilds.CAPACITY_MIN
	var total: int = 0
	var steps: int = 0
	while capacity < Guilds.CAPACITY_MAX:
		capacity = ServerGuilds.get_next_capacity(capacity)
		total += ServerGuilds.get_expand_price(capacity)
		steps += 1
	assert_eq(steps, 36, "five members at a time from twenty to two hundred")
	assert_eq(capacity, Guilds.CAPACITY_MAX)
	assert_eq(total, 40500000, "which is what the whole way costs")
	assert_eq(ServerGuilds.get_next_capacity(Guilds.CAPACITY_MAX), 0, "and no step past the largest")


func test_the_guild_tag_is_priced_by_the_capacity_it_covers() -> void:
	# The six prices the live game publishes, each at the size it is quoted for.
	var published: Dictionary[int, int] = {
		20: 500000, 25: 550000, 50: 800000, 100: 1300000, 150: 1800000, 200: 2300000,
	}
	for capacity: int in published:
		assert_eq(ServerGuilds.get_tag_price(capacity), published[capacity], "the tag at %d members" % capacity)
	assert_eq(ServerGuilds.get_tag_price(30), 600000, "and the sizes between them fall on the same line")


func test_a_guild_that_has_been_grown_may_lie_quiet_for_longer() -> void:
	assert_eq(ServerGuilds.get_dormant_days(Guilds.CAPACITY_MIN), 30, "a guild still holding twenty")
	assert_eq(ServerGuilds.get_dormant_days(25), 60, "one grown even once")
	assert_eq(ServerGuilds.get_dormant_days(Guilds.CAPACITY_MAX), 60)


func test_the_emblem_catalogue_holds_what_the_client_draws() -> void:
	assert_eq(Guilds.BACKGROUND_LAST - Guilds.BACKGROUND_FIRST + 1, 31, "thirty-one backgrounds, the last none")
	var marks: int = 0
	for category: Array in Guilds.MARK_CATEGORIES:
		marks += int(category[1]) - int(category[0]) + 1
	assert_eq(marks, 113, "and the marks of its five categories")
	assert_true(Guilds.has_mark(5035), "the last letter")
	assert_false(Guilds.has_mark(5036), "nothing past it")
	assert_false(Guilds.has_mark(1004), "and a background is not a mark")


## Sends [param action] from [param from] and returns what it got back.
func ask(from: ClientSession, action: int, extra: Dictionary = { }) -> Array[Dictionary]:
	harness.send(from, GuildPackets.guild_request(action, extra))
	harness.tick()
	return taken(from)


## The error code [param got] carries, or −1 when it refused nothing.
func refusal(got: Array[Dictionary]) -> int:
	var results: Array[Dictionary] = Social.events(got, Packet.GUILD_RESULT)
	return int(results[0]["result"]) if not results.is_empty() else -1


## Makes [param session] able to found a guild: the level and the fee, and the contract open.
func ready_to_found(session: ClientSession, mesos: int = ServerGuilds.FOUND_PRICE) -> void:
	session.character.stats.level = ServerGuilds.FOUND_LEVEL
	session.character.add_mesos(mesos - session.character.stats.meso)
	get_guilds().offer_found(session)
	Social.drain(harness, everyone())


## Founds [param guild_name] for [param session] the way a player does, through Mariel's contract.
func found(session: ClientSession, guild_name: String = "Cosmic") -> ServerGuild:
	ready_to_found(session)
	ask(session, GuildPackets.CREATE, { "name": guild_name })
	return get_guilds().find_guild_of(session.character.id)


## Puts [param joining] in [param master]'s guild by invitation.
func join(master_session: ClientSession, joining: ClientSession) -> void:
	joining.character.stats.level = ServerGuilds.JOIN_LEVEL
	ask(master_session, GuildPackets.INVITE, { "name": joining.character.stats.character_name })
	var guild: ServerGuild = get_guilds().find_guild_of(master_session.character.id)
	harness.send(joining, GuildPackets.guild_reply(guild.id, true))
	harness.tick()
	Social.drain(harness, everyone())


func test_founding_a_guild_takes_the_fee_and_makes_the_founder_its_master() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	assert_not_null(guild, "the guild stands")
	assert_eq(guild.name, "Cosmic")
	assert_eq(guild.master_id, master.character.id)
	assert_eq(guild.get_rank(master.character.id), Guilds.MASTER_RANK, "its founder leads it")
	assert_eq(guild.capacity, Guilds.CAPACITY_MIN)
	assert_gt(guild.founded, 0, "and it is dated")
	assert_eq(master.character.stats.meso, 0, "the 500,000 mesos are gone")
	assert_eq(get_guilds().get_contract(master), { }, "and the contract is closed")


## guild.md "Effects": the server sends nothing but the number, and the client owns the animation and its sound.
func test_founding_and_joining_are_each_shown_on_the_character() -> void:
	ready_to_found(master)
	var founded: Array[Dictionary] = Social.events(
		ask(master, GuildPackets.CREATE, { "name": "Cosmic" }), Packet.USER_EFFECT
	)
	assert_eq(founded.size(), 1, "founding is shown on the founder")
	assert_eq(int(founded[0].get("type", 0)), UserEffectPackets.GUILD_CREATE)
	officer.character.stats.level = ServerGuilds.JOIN_LEVEL
	ask(master, GuildPackets.INVITE, { "name": officer.character.stats.character_name })
	var guild: ServerGuild = get_guilds().find_guild_of(master.character.id)
	harness.send(officer, GuildPackets.guild_reply(guild.id, true))
	harness.tick()
	var joined: Array[Dictionary] = Social.events(taken(officer), Packet.USER_EFFECT)
	assert_eq(joined.size(), 1, "and joining on whoever joined")
	assert_eq(int(joined[0].get("type", 0)), UserEffectPackets.GUILD_JOIN)


func test_founding_is_refused_to_a_character_who_is_not_ready() -> void:
	ready_to_found(master)
	master.character.stats.level = ServerGuilds.FOUND_LEVEL - 1
	assert_eq(refusal(ask(master, GuildPackets.CREATE, { "name": "Cosmic" })), GuildPackets.RESULT_LEVEL_TOO_LOW)
	ready_to_found(master, 0)
	assert_eq(refusal(ask(master, GuildPackets.CREATE, { "name": "Cosmic" })), GuildPackets.RESULT_NOT_ENOUGH_MESOS)
	assert_null(get_guilds().find_guild_of(master.character.id), "and no guild was founded either way")


func test_founding_is_refused_over_a_name_that_is_taken_or_cannot_be_used() -> void:
	found(master, "Cosmic")
	ready_to_found(officer)
	assert_eq(refusal(ask(officer, GuildPackets.CREATE, { "name": "cosmic" })), GuildPackets.RESULT_NAME_IN_USE)
	ready_to_found(officer)
	assert_eq(refusal(ask(officer, GuildPackets.CREATE, { "name": "  " })), GuildPackets.RESULT_NAME_NOT_ALLOWED)
	ready_to_found(officer)
	assert_eq(refusal(ask(officer, GuildPackets.CREATE, { "name": "Sun" })), GuildPackets.RESULT_NAME_NOT_ALLOWED)
	ready_to_found(officer)
	var spaced: Dictionary = { "name": "Dawn Patrol" }
	assert_eq(refusal(ask(officer, GuildPackets.CREATE, spaced)), GuildPackets.RESULT_NAME_NOT_ALLOWED)
	ready_to_found(officer)
	var long_name: String = "A".repeat(ServerGuilds.NAME_MAX_LENGTH + 1)
	assert_eq(refusal(ask(officer, GuildPackets.CREATE, { "name": long_name })), GuildPackets.RESULT_NAME_NOT_ALLOWED)
	assert_eq(ServerGuilds.FOUND_PRICE, officer.character.stats.meso, "and the fee was never taken")


## Mariel lists founding to everyone, as live does, so the refusal lands on the contract she is asked for
## rather than on the name sent back: no contract opens at all for someone a guild already holds.
func test_founding_is_refused_to_someone_who_already_has_a_guild() -> void:
	found(master, "Cosmic")
	master.character.stats.level = ServerGuilds.FOUND_LEVEL
	master.character.add_mesos(ServerGuilds.FOUND_PRICE - master.character.stats.meso)
	Social.drain(harness, everyone())
	get_guilds().offer_found(master)
	harness.tick()
	var replies: Array[Dictionary] = Harness.take(master)
	assert_true(Social.events(replies, Packet.GUILD_CONTRACT).is_empty(), "no contract opens")
	var refusals: Array[Dictionary] = Social.events(replies, Packet.GUILD_RESULT)
	assert_false(refusals.is_empty(), "the request is turned down instead")
	if not refusals.is_empty():
		assert_eq(int(refusals[0].get("result", -1)), GuildPackets.RESULT_ALREADY_IN_GUILD, "as already in one")


func test_nothing_is_founded_without_the_contract_the_window_opened() -> void:
	master.character.stats.level = ServerGuilds.FOUND_LEVEL
	master.character.add_mesos(ServerGuilds.FOUND_PRICE)
	Social.drain(harness, everyone())
	assert_eq(refusal(ask(master, GuildPackets.CREATE, { "name": "Cosmic" })), GuildPackets.RESULT_CANNOT_PROCESS)
	assert_null(get_guilds().find_guild_of(master.character.id))


func test_a_contract_closed_without_sealing_leaves_none_open() -> void:
	ready_to_found(master)
	ask(master, GuildPackets.CLOSE_CONTRACT, { "kind": GuildPackets.CONTRACT_DISBAND })
	assert_false(get_guilds().get_contract(master).is_empty(), "a close naming another kind is not this one")
	ask(master, GuildPackets.CLOSE_CONTRACT, { "kind": GuildPackets.CONTRACT_FOUND })
	assert_eq(get_guilds().get_contract(master), { }, "its own kind closes it")


func test_an_invitation_accepted_joins_at_the_lowest_rank() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	officer.character.stats.level = ServerGuilds.JOIN_LEVEL
	var sent: Array[Dictionary] = ask(master, GuildPackets.INVITE, { "name": "Officer" })
	assert_eq(int(Social.events(sent, Packet.GUILD_NOTICE)[0]["notice"]), GuildPackets.NOTICE_INVITE_SENT)
	var invite: Array[Dictionary] = Social.events(taken(officer), Packet.GUILD_INVITE)
	assert_eq(invite.size(), 1, "the invitation reaches them")
	assert_eq(invite[0]["name"], "Cosmic")
	assert_eq(invite[0]["inviter"], "Master")
	harness.send(officer, GuildPackets.guild_reply(guild.id, true))
	harness.tick()
	assert_eq(guild.get_rank(officer.character.id), Guilds.JOIN_RANK, "and they join at the bottom")
	assert_eq(get_guilds().find_guild_of(officer.character.id), guild)
	assert_eq(int(Social.events(taken(master), Packet.GUILD_NOTICE)[0]["notice"]), GuildPackets.NOTICE_JOINED)


func test_an_invitation_declined_tells_whoever_sent_it() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	officer.character.stats.level = ServerGuilds.JOIN_LEVEL
	ask(master, GuildPackets.INVITE, { "name": "Officer" })
	Social.drain(harness, everyone())
	harness.send(officer, GuildPackets.guild_reply(guild.id, false))
	harness.tick()
	var told: Array[Dictionary] = Social.events(taken(master), Packet.GUILD_NOTICE)
	assert_eq(int(told[0]["notice"]), GuildPackets.NOTICE_INVITE_DECLINED)
	assert_eq(told[0]["name"], "Officer")
	assert_false(guild.has_member(officer.character.id), "and nobody joined")


func test_an_answer_to_an_invitation_that_ran_out_changes_nothing() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	officer.character.stats.level = ServerGuilds.JOIN_LEVEL
	ask(master, GuildPackets.INVITE, { "name": "Officer" })
	get_guilds().tick(ServerGuilds.INVITE_TIMEOUT_MS)
	Social.drain(harness, everyone())
	harness.send(officer, GuildPackets.guild_reply(guild.id, true))
	harness.tick()
	assert_false(guild.has_member(officer.character.id), "the invitation is gone, so the answer means nothing")


func test_an_invitation_is_refused_without_the_bit_or_to_the_wrong_character() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	assert_eq(refusal(ask(recruit, GuildPackets.INVITE, { "name": "Master" })), GuildPackets.RESULT_NOT_IN_GUILD)
	guild.set_member_rank(officer.character.id, Guilds.RANKS)
	assert_eq(refusal(ask(officer, GuildPackets.INVITE, { "name": "Recruit" })), GuildPackets.RESULT_NO_PERMISSION)
	guild.set_member_rank(officer.character.id, Guilds.JOIN_RANK - 1)
	assert_eq(refusal(ask(master, GuildPackets.INVITE, { "name": "Nobody" })), GuildPackets.RESULT_NOT_ONLINE)
	assert_eq(refusal(ask(master, GuildPackets.INVITE, { "name": "Master" })), GuildPackets.RESULT_NOT_ONLINE)
	assert_eq(refusal(ask(master, GuildPackets.INVITE, { "name": "Officer" })), GuildPackets.RESULT_ALREADY_IN_GUILD)
	recruit.character.stats.level = ServerGuilds.JOIN_LEVEL - 1
	assert_eq(refusal(ask(master, GuildPackets.INVITE, { "name": "Recruit" })), GuildPackets.RESULT_LEVEL_TOO_LOW)
	guild.capacity = 2
	recruit.character.stats.level = ServerGuilds.JOIN_LEVEL
	assert_eq(refusal(ask(master, GuildPackets.INVITE, { "name": "Recruit" })), GuildPackets.RESULT_FULL)


func test_a_member_may_leave_but_the_guild_master_may_not() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	assert_eq(refusal(ask(master, GuildPackets.LEAVE)), GuildPackets.RESULT_CANNOT_PROCESS, "it is theirs to pass on")
	ask(officer, GuildPackets.LEAVE)
	assert_false(guild.has_member(officer.character.id))
	assert_null(get_guilds().find_guild_of(officer.character.id), "and they have no guild again")
	assert_eq(refusal(ask(recruit, GuildPackets.LEAVE)), GuildPackets.RESULT_NOT_IN_GUILD)


func test_expelling_needs_the_bit_and_reaches_only_a_lower_rank() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	join(master, recruit)
	guild.set_member_rank(officer.character.id, 2)
	assert_eq(
		refusal(ask(recruit, GuildPackets.EXPEL, { "character_id": officer.character.id })),
		GuildPackets.RESULT_NO_PERMISSION,
		"the lowest rank holds nothing",
	)
	assert_eq(
		refusal(ask(officer, GuildPackets.EXPEL, { "character_id": master.character.id })),
		GuildPackets.RESULT_NOT_THIS_MEMBER,
		"and nobody expels the rank above their own",
	)
	assert_eq(
		refusal(ask(officer, GuildPackets.EXPEL, { "character_id": officer.character.id })),
		GuildPackets.RESULT_NOT_THIS_MEMBER,
		"nor themselves",
	)
	ask(officer, GuildPackets.EXPEL, { "character_id": recruit.character.id })
	assert_false(guild.has_member(recruit.character.id), "a member below them goes")
	var told: Array[Dictionary] = Social.events(taken(recruit), Packet.GUILD_DATA)
	assert_eq(told[told.size() - 1]["guild"], { }, "and their own window empties")


func test_a_rank_moves_one_step_and_never_into_the_masters() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	ask(master, GuildPackets.CHANGE_RANK, { "character_id": officer.character.id, "step": GuildPackets.PROMOTE })
	assert_eq(guild.get_rank(officer.character.id), Guilds.JOIN_RANK - 1, "a promotion is one step up")
	ask(master, GuildPackets.CHANGE_RANK, { "character_id": officer.character.id, "step": GuildPackets.DEMOTE })
	assert_eq(guild.get_rank(officer.character.id), Guilds.JOIN_RANK, "and a demotion one step down")
	guild.set_member_rank(officer.character.id, 2)
	assert_eq(
		refusal(ask(master, GuildPackets.CHANGE_RANK, { "character_id": officer.character.id, "step": -1 })),
		GuildPackets.RESULT_NOT_THIS_MEMBER,
		"the Master's own rank is reached by handing the guild over, not by a step",
	)
	assert_eq(
		refusal(ask(master, GuildPackets.CHANGE_RANK, { "character_id": master.character.id, "step": 1 })),
		GuildPackets.RESULT_NOT_THIS_MEMBER,
		"and the Master does not step down either",
	)


func test_the_guild_passes_to_the_member_who_seals_the_contract() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	guild.set_member_rank(officer.character.id, 3)
	ask(master, GuildPackets.TRANSFER_MASTER, { "character_id": officer.character.id })
	var offered: Array[Dictionary] = Social.events(taken(officer), Packet.GUILD_CONTRACT)
	assert_eq(int(offered[0]["kind"]), GuildPackets.CONTRACT_MASTER, "they are asked to take it on")
	assert_eq(guild.master_id, master.character.id, "and nothing moves until they do")
	ask(officer, GuildPackets.ACCEPT_MASTER)
	assert_eq(guild.master_id, officer.character.id)
	assert_eq(guild.get_rank(officer.character.id), Guilds.MASTER_RANK)
	assert_eq(guild.get_rank(master.character.id), 3, "the two trade ranks")
	assert_true(guild.can(officer.character.id, Guilds.CAN_MANAGE), "the authority goes with it")


func test_the_master_only_may_offer_the_guild_and_only_to_a_member_here() -> void:
	found(master, "Cosmic")
	join(master, officer)
	assert_eq(
		refusal(ask(officer, GuildPackets.TRANSFER_MASTER, { "character_id": master.character.id })),
		GuildPackets.RESULT_MASTER_ONLY,
	)
	assert_eq(
		refusal(ask(master, GuildPackets.TRANSFER_MASTER, { "character_id": recruit.character.id })),
		GuildPackets.RESULT_NOT_THIS_MEMBER,
		"someone outside the guild cannot be handed it",
	)
	assert_eq(refusal(ask(officer, GuildPackets.ACCEPT_MASTER)), GuildPackets.RESULT_CANNOT_PROCESS, "nor take it")


func test_saving_the_ranks_keeps_the_masters_authority_and_refuses_two_of_one_name() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	var names: Array = ["Captain", "Mate", "Mate", "Hand", "Boy"]
	var masks: Array = [0, Guilds.CAN_INVITE, 0, 0, 0]
	assert_eq(
		refusal(ask(master, GuildPackets.SAVE_RANKS, { "rank_names": names, "rank_masks": masks })),
		GuildPackets.RESULT_RANK_NAME_IN_USE,
	)
	names[2] = "Veteran"
	ask(master, GuildPackets.SAVE_RANKS, { "rank_names": names, "rank_masks": masks })
	assert_eq(Array(guild.rank_names), ["Captain", "Mate", "Veteran", "Hand", "Boy"])
	assert_eq(guild.rank_masks[0], Guilds.ALL_PERMISSIONS, "the Master keeps everything whatever arrives")
	assert_eq(guild.rank_masks[1], Guilds.CAN_INVITE)
	Social.drain(harness, everyone())
	ask(master, GuildPackets.SAVE_RANKS, { "rank_names": names, "rank_masks": masks })
	assert_eq(Social.events(taken(master), Packet.GUILD_DATA), [], "saving the same thing sends nothing")


func test_saving_the_ranks_needs_the_management_bit() -> void:
	found(master, "Cosmic")
	join(master, officer)
	assert_eq(
		refusal(
			ask(
				officer,
				GuildPackets.SAVE_RANKS,
				{ "rank_names": Guilds.DEFAULT_RANK_NAMES, "rank_masks": Guilds.DEFAULT_MASKS },
			)
		),
		GuildPackets.RESULT_NO_PERMISSION,
	)


func test_saving_the_notice_cuts_each_line_and_needs_the_bit() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	var long_line: String = "n".repeat(Guilds.NOTICE_MAX_LENGTH + 10)
	ask(
		master,
		GuildPackets.SAVE_NOTICE,
		{ "notices": [long_line, "Second", "Third"], "description": "A guild of two" },
	)
	assert_eq(guild.notices[0].length(), Guilds.NOTICE_MAX_LENGTH, "a line is cut to what its box takes")
	assert_eq(guild.notices[2], "Third")
	assert_eq(guild.description, "A guild of two")
	Social.drain(harness, everyone())
	assert_eq(
		refusal(ask(officer, GuildPackets.SAVE_NOTICE, { "notices": ["Mine"], "description": "" })),
		GuildPackets.RESULT_NO_PERMISSION,
		"the lowest rank does not write the notice",
	)


func test_growing_the_guild_charges_the_step_and_tells_its_members() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	var price: int = ServerGuilds.get_expand_price(Guilds.CAPACITY_MIN + Guilds.CAPACITY_STEP)
	master.character.add_mesos(price)
	get_guilds().offer_expand(master, guild)
	Social.drain(harness, everyone())
	ask(master, GuildPackets.ACKNOWLEDGE)
	assert_eq(guild.capacity, Guilds.CAPACITY_MIN, "the expansion's own request is what seals it, not a bare accept")
	ask(master, GuildPackets.EXPAND)
	assert_eq(guild.capacity, Guilds.CAPACITY_MIN + Guilds.CAPACITY_STEP, "five more members")
	assert_eq(master.character.stats.meso, 0, "at 10,000 a member of the new capacity")
	var told: Array[Dictionary] = Social.events(taken(officer), Packet.GUILD_NOTICE)
	assert_eq(int(told[0]["notice"]), GuildPackets.NOTICE_CAPACITY)
	assert_eq(int(told[0]["count"]), Guilds.CAPACITY_MIN + Guilds.CAPACITY_STEP)


func test_growing_the_guild_is_refused_without_the_fee_or_the_bit() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	get_guilds().offer_expand(master, guild)
	assert_eq(refusal(ask(master, GuildPackets.EXPAND)), GuildPackets.RESULT_NOT_ENOUGH_MESOS)
	assert_eq(guild.capacity, Guilds.CAPACITY_MIN, "and it stays as it was")
	get_guilds().offer_expand(officer, guild)
	assert_eq(refusal(ask(officer, GuildPackets.EXPAND)), GuildPackets.RESULT_NO_PERMISSION)


func test_dissolving_needs_the_master_and_a_guild_of_one() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	get_guilds().offer_disband(master)
	assert_eq(refusal(ask(master, GuildPackets.DISBAND)), GuildPackets.RESULT_HAS_MEMBERS)
	get_guilds().offer_disband(officer)
	assert_eq(refusal(ask(officer, GuildPackets.DISBAND)), GuildPackets.RESULT_MASTER_ONLY)
	ask(officer, GuildPackets.LEAVE)
	get_guilds().offer_disband(master)
	Social.drain(harness, everyone())
	var left: Array[Dictionary] = ask(master, GuildPackets.DISBAND)
	assert_null(get_guilds().find_guild(guild.id), "the guild is gone")
	assert_null(get_guilds().find_guild_of(master.character.id))
	var told: Array[Dictionary] = Social.events(left, Packet.GUILD_DATA)
	assert_eq(told[told.size() - 1]["guild"], { }, "and its last member has no guild")


func test_mariel_offers_the_contract_that_founds_a_guild() -> void:
	var visitor: ClientSession = harness.join("Visitor", HEADQUARTERS)
	harness.send(visitor, FieldHelpers.talk(HEADQUARTERS, MARIEL))
	var said: Array[Dictionary] = harness.step(visitor)
	assert_eq(int(said[0]["type"]), NpcDialogs.ASK_MENU, "she asks what one wants")
	assert_true(str(said[0]["text"]).contains("create a guild now"), "with founding among her entries")
	harness.send(visitor, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 2))
	var offered: Array[Dictionary] = Social.events(harness.step(visitor), Packet.GUILD_CONTRACT)
	assert_eq(int(offered[0]["kind"]), GuildPackets.CONTRACT_FOUND)
	assert_eq(int(offered[0]["fee"]), ServerGuilds.FOUND_PRICE, "and the fee the server charges")


func test_mariel_offers_a_member_the_guilds_own_business() -> void:
	var visitor: ClientSession = harness.join("Visitor", HEADQUARTERS)
	var guild := ServerGuild.new(0, "Cosmic")
	guild.master_id = visitor.character.id
	guild.set_member(visitor.character, visitor.channel, Guilds.MASTER_RANK)
	get_guilds().save(guild)
	harness.send(visitor, FieldHelpers.talk(HEADQUARTERS, MARIEL))
	var said: Array[Dictionary] = harness.step(visitor)
	assert_true(str(said[0]["text"]).contains("expand my guild's capacity"), "growing the guild")
	assert_true(str(said[0]["text"]).contains("disband my guild"), "and dissolving it")
	harness.send(visitor, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 3))
	var offered: Array[Dictionary] = Social.events(harness.step(visitor), Packet.GUILD_CONTRACT)
	assert_eq(int(offered[0]["kind"]), GuildPackets.CONTRACT_EXPAND)
	assert_eq(int(offered[0]["from_members"]), Guilds.CAPACITY_MIN)
	assert_eq(int(offered[0]["to_members"]), Guilds.CAPACITY_MIN + Guilds.CAPACITY_STEP)
	assert_eq(int(offered[0]["fee"]), ServerGuilds.get_expand_price(Guilds.CAPACITY_MIN + Guilds.CAPACITY_STEP))


func test_inky_greets_the_caller_with_his_own_line_and_his_three_jobs() -> void:
	var visitor: ClientSession = harness.join("Visitor", HEADQUARTERS)
	harness.send(visitor, FieldHelpers.talk(HEADQUARTERS, INKY))
	var said: Array[Dictionary] = harness.step(visitor)
	assert_eq(int(said[0]["type"]), NpcDialogs.ASK_MENU)
	var text: String = str(said[0]["text"])
	assert_true(text.contains("finest artist around"), "live CW's own words for him")
	assert_true(text.contains("of my own design"), "designing an emblem")
	assert_true(text.contains("the guild emblem you recommend"), "leaving it to him")
	assert_true(text.contains("remove our guild emblem"), "and taking it off")


func test_both_doors_of_the_registry_office_lead_to_the_headquarters() -> void:
	# The two doors are hidden script portals, so each is entered by running its script where it stands.
	for door: String in ["in03", "in04"]:
		var visitor: ClientSession = harness.join("Visitor%s" % door, LITH_HARBOUR)
		var portal: PortalData = Assets.map(LITH_HARBOUR).find_portal(door)
		harness.send(visitor, TransferPackets.script_portal(door, portal.x, portal.y))
		harness.step(visitor)
		assert_eq(visitor.pending_map_id, HEADQUARTERS, "the %s door" % door)
	var back: ClientSession = harness.join("Leaving", HEADQUARTERS)
	for way_out: String in ["out00", "out01"]:
		harness.send(back, FieldHelpers.through_portal(HEADQUARTERS, way_out))
		harness.step(back)
		assert_eq(back.pending_map_id, LITH_HARBOUR, "and %s leads back out" % way_out)
		back = harness.join("Leaving%s" % way_out, HEADQUARTERS)


## Opens [param kind]'s contract for [param session] through the registry, drained.
func offer(session: ClientSession, kind: int, guild: ServerGuild) -> void:
	match kind:
		GuildPackets.CONTRACT_EMBLEM:
			get_guilds().offer_emblem(session, guild)
		GuildPackets.CONTRACT_EMBLEM_RANDOM:
			get_guilds().offer_emblem_random(session, guild)
		GuildPackets.CONTRACT_EMBLEM_CLEAR:
			get_guilds().offer_emblem_clear(session, guild)
		GuildPackets.CONTRACT_TAG:
			get_guilds().offer_tag(session, guild)
	Social.drain(harness, everyone())


func test_an_emblem_is_worn_by_its_four_parts_for_the_fee() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.CUSTOM_EMBLEM_PRICE)
	offer(master, GuildPackets.CONTRACT_EMBLEM, guild)
	var worn: Dictionary = { "background": 1004, "background_color": 3, "mark": 5000, "mark_color": 8 }
	var got: Array[Dictionary] = ask(master, GuildPackets.SET_EMBLEM, worn)
	assert_eq(guild.background, 1004)
	assert_eq(guild.background_color, 3)
	assert_eq(guild.mark, 5000, "the letter A")
	assert_eq(guild.mark_color, 8)
	assert_eq(master.character.stats.meso, 0, "a picked emblem costs a million")
	assert_eq(int(Social.events(got, Packet.GUILD_NOTICE)[0]["notice"]), GuildPackets.NOTICE_EMBLEM)


func test_the_parts_held_back_for_a_roll_cannot_be_picked_by_hand() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.CUSTOM_EMBLEM_PRICE * 4)
	for part: Dictionary in [
		{ "background": 1004, "background_color": 3, "mark": 9023, "mark_color": 8 },
		{ "background": 1004, "background_color": 3, "mark": 2020, "mark_color": 8 },
		{ "background": 1004, "background_color": 14, "mark": 5000, "mark_color": 8 },
		{ "background": 1004, "background_color": 3, "mark": 5000, "mark_color": 16 },
	]:
		offer(master, GuildPackets.CONTRACT_EMBLEM, guild)
		assert_eq(refusal(ask(master, GuildPackets.SET_EMBLEM, part)), GuildPackets.RESULT_CANNOT_PROCESS)
	assert_eq(guild.mark, 0, "the guild wears none of them")
	assert_eq(master.character.stats.meso, ServerGuilds.CUSTOM_EMBLEM_PRICE * 4, "and paid for none of them")


func test_an_emblem_off_the_catalogue_is_refused() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.CUSTOM_EMBLEM_PRICE)
	offer(master, GuildPackets.CONTRACT_EMBLEM, guild)
	var past_the_end: Dictionary = { "background": 1031, "background_color": 3, "mark": 5000, "mark_color": 8 }
	assert_eq(refusal(ask(master, GuildPackets.SET_EMBLEM, past_the_end)), GuildPackets.RESULT_CANNOT_PROCESS)
	offer(master, GuildPackets.CONTRACT_EMBLEM, guild)
	var no_such_color: Dictionary = { "background": 1004, "background_color": 17, "mark": 5000, "mark_color": 8 }
	assert_eq(refusal(ask(master, GuildPackets.SET_EMBLEM, no_such_color)), GuildPackets.RESULT_CANNOT_PROCESS)


func test_a_rolled_emblem_costs_less_and_may_give_what_the_spinners_hold_back() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.RANDOM_EMBLEM_PRICE)
	offer(master, GuildPackets.CONTRACT_EMBLEM_RANDOM, guild)
	ask(master, GuildPackets.RANDOM_EMBLEM)
	assert_true(Guilds.has_background(guild.background), "it lands on the catalogue")
	assert_true(Guilds.has_mark(guild.mark))
	assert_true(Guilds.has_color(guild.background_color))
	assert_true(Guilds.has_color(guild.mark_color))
	assert_eq(master.character.stats.meso, 0, "a roll costs a quarter of a picked one")
	assert_lt(ServerGuilds.RANDOM_EMBLEM_PRICE, ServerGuilds.CUSTOM_EMBLEM_PRICE)


func test_the_emblem_comes_off_again() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	guild.background = 1004
	guild.mark = 5000
	offer(master, GuildPackets.CONTRACT_EMBLEM_CLEAR, guild)
	ask(master, GuildPackets.CLEAR_EMBLEM)
	assert_eq(guild.background, 0)
	assert_eq(guild.mark, 0, "nothing is left of it")
	assert_eq(master.character.stats.meso, 0, "and taking it off is free")


func test_the_emblem_needs_its_own_bit() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	guild.set_member_rank(officer.character.id, Guilds.JOIN_RANK)
	officer.character.add_mesos(ServerGuilds.CUSTOM_EMBLEM_PRICE)
	offer(officer, GuildPackets.CONTRACT_EMBLEM, guild)
	var worn: Dictionary = { "background": 1004, "background_color": 3, "mark": 5000, "mark_color": 8 }
	assert_eq(refusal(ask(officer, GuildPackets.SET_EMBLEM, worn)), GuildPackets.RESULT_NO_PERMISSION)


## Live draws the emblem beside the guild's name under every member while the tag is live (2026-12-09), so it
## travels with the name rather than being looked up by whoever draws the tag.
func test_the_tag_carries_the_emblem_with_the_name() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	guild.background = 1000
	guild.background_color = 3
	guild.mark = 2000
	guild.mark_color = 5
	master.character.add_mesos(ServerGuilds.get_tag_price(guild.capacity))
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	ask(master, GuildPackets.BUY_TAG)
	assert_eq(master.character.guild_tag_name, "Cosmic", "the name goes under the tag")
	assert_eq(master.character.guild_tag_emblem, guild.get_emblem(), "and its emblem beside it")
	assert_eq(
		master.character.get_user_info().get("guild_emblem"),
		guild.get_emblem(),
		"so a character entering the map brings it",
	)
	guild.tag_expires = 0
	guild.tag_live = false
	harness.world.guilds.refresh_tags(guild)
	assert_eq(master.character.guild_tag_emblem, { }, "and a tag that has run out takes it away again")


func test_the_guild_tag_runs_its_days_and_costs_what_the_capacity_carries() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.get_tag_price(guild.capacity))
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	var got: Array[Dictionary] = ask(master, GuildPackets.BUY_TAG)
	assert_true(guild.tag_live, "the name and emblem are shown")
	assert_eq(guild.tag_expires, 1000000 + ServerGuilds.TAG_DAYS * ServerGuilds.DAY_SECONDS, "for thirty days")
	assert_eq(master.character.stats.meso, 0, "at the price its twenty members carry")
	assert_eq(int(Social.events(got, Packet.GUILD_NOTICE)[0]["notice"]), GuildPackets.NOTICE_TAG_ON)


func test_the_guild_tag_is_extended_only_near_its_end() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	var price: int = ServerGuilds.get_tag_price(guild.capacity)
	master.character.add_mesos(price * 2)
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	ask(master, GuildPackets.BUY_TAG)
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	assert_eq(refusal(ask(master, GuildPackets.BUY_TAG)), GuildPackets.RESULT_CANNOT_PROCESS, "with 30 days left")
	# Eight days before it runs out is still too early; seven is not.
	GameServer.unix_time_override = float(guild.tag_expires - 8 * ServerGuilds.DAY_SECONDS)
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	assert_eq(refusal(ask(master, GuildPackets.BUY_TAG)), GuildPackets.RESULT_CANNOT_PROCESS)
	var ends: int = guild.tag_expires
	GameServer.unix_time_override = float(ends - 6 * ServerGuilds.DAY_SECONDS)
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	ask(master, GuildPackets.BUY_TAG)
	assert_eq(guild.tag_expires, ends + ServerGuilds.TAG_DAYS * ServerGuilds.DAY_SECONDS, "another thirty days")
	assert_eq(master.character.stats.meso, 0)


func test_a_tag_that_runs_out_stops_being_shown() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.get_tag_price(guild.capacity))
	offer(master, GuildPackets.CONTRACT_TAG, guild)
	ask(master, GuildPackets.BUY_TAG)
	Social.drain(harness, everyone())
	GameServer.unix_time_override = float(guild.tag_expires + 1)
	get_guilds().tick(ServerGuilds.DAY_CHECK_SECONDS * 1000)
	assert_false(guild.tag_live, "the tag has run out")
	var told: Array[Dictionary] = Social.events(taken(master), Packet.GUILD_NOTICE)
	assert_eq(int(told[0]["notice"]), GuildPackets.NOTICE_TAG_OFF)


func test_the_history_writes_a_line_for_each_thing_that_happens() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	join(master, recruit)
	ask(master, GuildPackets.EXPEL, { "character_id": recruit.character.id })
	ask(officer, GuildPackets.LEAVE)
	var kinds: Array[int] = []
	for row: Dictionary in guild.journal:
		kinds.append(int(row["kind"]))
	assert_eq(
		kinds,
		[
			GuildPackets.JOURNAL_GONE,
			GuildPackets.JOURNAL_GONE,
			GuildPackets.JOURNAL_JOINED,
			GuildPackets.JOURNAL_JOINED,
			GuildPackets.JOURNAL_FOUNDED,
		] as Array[int],
		"newest first, as the window draws them",
	)
	assert_eq(int(guild.journal[0]["count"]), GuildPackets.GONE_LEFT, "the Officer left of their own accord")
	assert_eq(guild.journal[0]["name"], "Officer")
	assert_eq(int(guild.journal[1]["count"]), GuildPackets.GONE_EXPELLED, "the Recruit was thrown out")
	assert_eq(guild.journal[4]["name"], "Master", "and the founder opens it")


func test_growing_the_guild_is_written_with_the_number_it_reached() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	master.character.add_mesos(ServerGuilds.get_expand_price(25))
	get_guilds().offer_expand(master, guild)
	Social.drain(harness, everyone())
	ask(master, GuildPackets.EXPAND)
	assert_eq(int(guild.journal[0]["kind"]), GuildPackets.JOURNAL_CAPACITY)
	assert_eq(int(guild.journal[0]["count"]), 25, "live reads 'increased the guild capacity to 25 members'")
	assert_eq(guild.journal[0]["name"], "Master")


func test_the_history_is_asked_for_a_page_at_a_time() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	guild.journal.clear()
	for line: int in ServerGuilds.JOURNAL_PAGE + 5:
		guild.record(GuildPackets.JOURNAL_JOINED, "Member%d" % line)

	Social.drain(harness, everyone())
	var first: Dictionary = Social.events(ask(master, GuildPackets.ASK_JOURNAL), Packet.GUILD_JOURNAL)[0]
	assert_eq((first["rows"] as Array).size(), ServerGuilds.JOURNAL_PAGE, "a page at a time")
	assert_gt(int(first["cursor"]), 0, "with where the next one starts")
	var next: Dictionary = Social.events(
		ask(master, GuildPackets.ASK_JOURNAL, { "cursor": first["cursor"] }), Packet.GUILD_JOURNAL
	)[0]
	assert_eq((next["rows"] as Array).size(), 5, "and the rest of it")
	assert_eq(int(next["cursor"]), 0, "and no page after that")


func test_a_guild_nobody_comes_back_to_falls_quiet_and_is_renamed() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	get_guilds().on_leave_game(master, false)
	var quiet: int = ServerGuilds.get_dormant_days(guild.capacity) * ServerGuilds.DAY_SECONDS
	GameServer.unix_time_override = float(1000000 + quiet - ServerGuilds.DAY_SECONDS)
	get_guilds().tick(ServerGuilds.DAY_CHECK_SECONDS * 1000)
	assert_false(guild.dormant, "a day short of it, the guild stands")
	assert_eq(guild.name, "Cosmic")
	GameServer.unix_time_override = float(1000000 + quiet)
	get_guilds().tick(ServerGuilds.DAY_CHECK_SECONDS * 1000)
	assert_true(guild.dormant, "and nobody of level 25 has been back")
	assert_ne(guild.name, "Cosmic", "and its name is gone for good")


func test_a_member_coming_back_keeps_the_guild_awake() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	var quiet: int = ServerGuilds.get_dormant_days(guild.capacity) * ServerGuilds.DAY_SECONDS
	GameServer.unix_time_override = float(1000000 + quiet - ServerGuilds.DAY_SECONDS)
	get_guilds().on_enter_game(master)
	GameServer.unix_time_override = float(1000000 + quiet + ServerGuilds.DAY_SECONDS)
	get_guilds().tick(ServerGuilds.DAY_CHECK_SECONDS * 1000)
	assert_false(guild.dormant, "someone of level 25 was here")
	assert_eq(guild.name, "Cosmic")


func test_a_guild_that_has_been_grown_may_lie_quiet_twice_as_long() -> void:
	GameServer.unix_time_override = 1000000.0
	var guild: ServerGuild = found(master, "Cosmic")
	guild.capacity = Guilds.CAPACITY_MIN + Guilds.CAPACITY_STEP
	get_guilds().on_leave_game(master, false)
	GameServer.unix_time_override = float(1000000 + ServerGuilds.DORMANT_DAYS * ServerGuilds.DAY_SECONDS + 1)
	get_guilds().tick(ServerGuilds.DAY_CHECK_SECONDS * 1000)
	assert_false(guild.dormant, "thirty days is the smallest guild's reckoning, not this one's")
	GameServer.unix_time_override = float(1000000 + ServerGuilds.DORMANT_DAYS_GROWN * ServerGuilds.DAY_SECONDS)
	get_guilds().tick(ServerGuilds.DAY_CHECK_SECONDS * 1000)
	assert_true(guild.dormant, "sixty is")


func test_inky_turns_down_someone_with_no_guild_to_put_an_emblem_on() -> void:
	var visitor: ClientSession = harness.join("Visitor", HEADQUARTERS)
	harness.send(visitor, FieldHelpers.talk(HEADQUARTERS, INKY))
	assert_eq(int(harness.step(visitor)[0]["type"]), NpcDialogs.ASK_MENU, "he offers everyone the whole list")
	harness.send(visitor, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 1))
	var refused: Array[Dictionary] = Social.events(harness.step(visitor), Packet.GUILD_RESULT)
	assert_eq(int(refused[0]["result"]), GuildPackets.RESULT_NOT_IN_GUILD)


func test_inky_rolls_an_emblem_for_the_guild_he_is_asked_by() -> void:
	var visitor: ClientSession = harness.join("Visitor", HEADQUARTERS)
	var guild := ServerGuild.new(0, "Cosmic")
	guild.master_id = visitor.character.id
	guild.set_member(visitor.character, visitor.channel, Guilds.MASTER_RANK)
	get_guilds().save(guild)
	harness.send(visitor, FieldHelpers.talk(HEADQUARTERS, INKY))
	var said: Array[Dictionary] = harness.step(visitor)
	assert_eq(int(said[0]["type"]), NpcDialogs.ASK_MENU)
	harness.send(visitor, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 2))
	var offered: Array[Dictionary] = Social.events(harness.step(visitor), Packet.GUILD_CONTRACT)
	assert_eq(int(offered[0]["kind"]), GuildPackets.CONTRACT_EMBLEM_RANDOM, "the emblem he recommends is a roll")
	assert_eq(int(offered[0]["fee"]), ServerGuilds.RANDOM_EMBLEM_PRICE)


func test_mariel_offers_the_guild_tag() -> void:
	var visitor: ClientSession = harness.join("Visitor", HEADQUARTERS)
	var guild := ServerGuild.new(0, "Cosmic")
	guild.master_id = visitor.character.id
	guild.set_member(visitor.character, visitor.channel, Guilds.MASTER_RANK)
	get_guilds().save(guild)
	harness.send(visitor, FieldHelpers.talk(HEADQUARTERS, MARIEL))
	harness.step(visitor)
	harness.send(visitor, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 6))
	var offered: Array[Dictionary] = Social.events(harness.step(visitor), Packet.GUILD_CONTRACT)
	assert_eq(int(offered[0]["kind"]), GuildPackets.CONTRACT_TAG)
	assert_eq(int(offered[0]["fee"]), ServerGuilds.get_tag_price(Guilds.CAPACITY_MIN))
	assert_eq(int(offered[0]["days"]), ServerGuilds.TAG_DAYS)


func test_the_configuration_names_the_parts_the_spinners_leave_out() -> void:
	var config: Dictionary = ServerGuilds.describe_config()
	assert_eq(config["blocked_marks"], Guilds.RANDOM_ONLY_MARKS, "the seven a roll alone gives")
	assert_eq((config["blocked_marks"] as Array).size(), 7)
	assert_eq(config["blocked_colors"], Guilds.RANDOM_ONLY_COLORS, "plum, white and black")
	assert_eq(config["random_emblem_price"], ServerGuilds.RANDOM_EMBLEM_PRICE)
	assert_eq(config["tag_days"], ServerGuilds.TAG_DAYS)


func test_the_tag_price_reproduces_every_published_tier() -> void:
	# The six prices CW published, each against the capacity it covers.
	for tier: Array in [[20, 500000], [40, 700000], [60, 900000], [80, 1100000], [100, 1300000], [200, 2300000]]:
		assert_eq(ServerGuilds.get_tag_price(int(tier[0])), int(tier[1]), "a guild with room for %d" % tier[0])


func test_the_successor_seals_the_hand_over_at_mariel() -> void:
	var guild: ServerGuild = found(master, "Cosmic")
	join(master, officer)
	ask(master, GuildPackets.TRANSFER_MASTER, { "character_id": officer.character.id })
	Social.drain(harness, everyone())
	# Live puts the taking over in her own menu, so she hands the waiting contract back to whoever was named.
	get_guilds().offer_master(officer)
	harness.tick()
	var offered: Array[Dictionary] = Social.events(taken(officer), Packet.GUILD_CONTRACT)
	assert_eq(int(offered[0]["kind"]), GuildPackets.CONTRACT_MASTER)
	ask(officer, GuildPackets.ACCEPT_MASTER)
	assert_eq(guild.master_id, officer.character.id, "and sealing it hands the guild over")
	assert_eq(guild.get_rank(master.character.id), Guilds.JOIN_RANK, "and the two of them swap ranks")


func test_mariel_has_nothing_to_hand_over_to_someone_nobody_named() -> void:
	found(master, "Cosmic")
	Social.drain(harness, everyone())
	get_guilds().offer_master(master)
	harness.tick()
	var refused: Array[Dictionary] = Social.events(taken(master), Packet.GUILD_RESULT)
	assert_eq(int(refused[0]["result"]), GuildPackets.RESULT_CANNOT_PROCESS)


func test_signing_in_tells_a_member_about_the_guild_waiting_for_them() -> void:
	# A guild outlives the session that founded it, so a member who signs in has to be told of it: without this
	# the tab draws the panel of someone with no guild at all, however complete the stored record is.
	var guild: ServerGuild = make_guild()
	Social.drain(harness, everyone())
	var channel: GameServer = harness.world.channels[0]
	var character: ServerCharacter = master.character
	channel.leave_game(master)
	Harness.take(master)
	channel.enter_game(master, character)
	harness.tick()
	var sent: Array[Dictionary] = Social.events(Harness.take(master), Packet.GUILD_DATA)
	assert_false(sent.is_empty(), "the guild reaches the client on entering the game")
	if not sent.is_empty():
		var held: Dictionary = sent[0].get("guild", { })
		assert_eq(str(held.get("name", "")), guild.name, "and it is the one holding their name")
