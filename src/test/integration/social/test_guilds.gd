## Guilds (core/guilds.gd, server/server_guild.gd, server/server_guilds.gd, guild.md): the guild record and what
## it keeps, the roster's order, the ranks' authority, the registry per world, the fees the server owns, the
## settings the client is sent, and the contract a player has open.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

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


func everyone() -> Array[ClientSession]:
	return [master, officer, recruit]


## What each of [param sessions] has been sent since the last drain, after a tick.
func taken(session: ClientSession) -> Array[Dictionary]:
	return ServerHarness.take(session)


func get_guilds() -> ServerGuilds:
	return harness.server.get_guilds()


## A guild of all three, the Master first and the others at ranks 2 and 5.
func make_guild(name: String = "Cosmic") -> ServerGuild:
	var guild := ServerGuild.new(0, name)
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
	assert_eq(guild.rank_masks[1], Guilds.CAN_INVITE | Guilds.CAN_EXPEL | Guilds.CAN_NOTICE, "an Officer's own")
	assert_eq(guild.rank_masks[4], 0, "the lowest rank starts with nothing")
	assert_eq(guild.capacity, 20, "a new guild holds twenty")
	assert_false(guild.tag_live, "and has no Guild Tag")


func test_a_rank_may_only_do_what_its_mask_holds() -> void:
	var guild: ServerGuild = make_guild()
	assert_true(guild.can(officer.character.id, Guilds.CAN_INVITE), "an Officer invites")
	assert_false(guild.can(officer.character.id, Guilds.CAN_EMBLEM), "but does not touch the emblem")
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
	assert_eq(harness.world.channels[1].get_guilds(), get_guilds(), "a guild's members may be on any channel")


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
