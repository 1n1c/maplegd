## The world's guilds (decomp/spec/guild.md): one registry for every channel, holding each [ServerGuild] it has
## loaded, who belongs to which, and the contract each player has open. Guilds are kept through the store
## ([method CharacterStore.save_guild]), as houses are, because a guild outlives the session that founded it.
##
## The spec's own first rule is that the server owns every number: the client has no constant for a fee, a
## capacity, a level gate or a duration, and only formats what it is sent. So the figures below are this server's,
## and each says where it comes from. The requirements and the two price formulas are the live game's as
## NiaMeowDB's guild guide records them (2026-12-10); the client confirms none of them, and the RE confirmed as a
## checked negative that it holds no capacity table at all.
class_name ServerGuilds
extends RefCounted

## What founding a guild asks of a character: the level, the fee, and no guild of their own.
const FOUND_LEVEL: int = 25
const FOUND_PRICE: int = 500000
## The level a character needs to accept an invitation.
const JOIN_LEVEL: int = 10
## Growing the guild costs this much for every member the new capacity holds, so the step to 25 costs 250,000 and
## the last one to 200 costs 2,000,000 (20 to 200 comes to 40,500,000 in all).
const EXPAND_PRICE_PER_MEMBER: int = 10000
## The Guild Tag costs this, plus the same again for every member over the smallest capacity, and runs this many
## days. It can be extended once this few days are left (the live game, through the guide).
const TAG_PRICE: int = 500000
const TAG_PRICE_PER_MEMBER: int = 10000
const TAG_DAYS: int = 30
const TAG_EXTEND_WITHIN_DAYS: int = 7
## An emblem, rolled at random or picked by hand.
const RANDOM_EMBLEM_PRICE: int = 250000
const CUSTOM_EMBLEM_PRICE: int = 1000000
## A guild falls dormant when no member of this level or above logs in for this many days, which is longer once
## the guild has been grown at all. Its name then turns into a random one, for good.
const DORMANT_LEVEL: int = 25
const DORMANT_DAYS: int = 30
const DORMANT_DAYS_GROWN: int = 60
## A day ([constant Guilds.DAY_SECONDS], shared with the client) and the days a year is counted as, for the
## Guild Tag, the guild's own milestones and the quiet that makes a guild dormant.
const DAY_SECONDS: int = Guilds.DAY_SECONDS
const DAYS_IN_YEAR: int = 365
## The day count a guild's history marks before its first anniversary (M).
const DAYS_MILESTONE: int = 100
## How long a chat line may be, as a buddy's is ([constant ServerBuddies.CHAT_LIMIT]).
const CHAT_LIMIT: int = ServerBuddies.CHAT_LIMIT
## How many lines of history a page holds (M: the server owns the page size, and the window draws about ten).
const JOURNAL_PAGE: int = 20

## How long an invitation stands, as parties count theirs.
const INVITE_SECONDS: int = 180
const INVITE_TIMEOUT_MS: int = INVITE_SECONDS * 1000
## How early the client is told the Guild Tag is running out.
const TAG_WARNING_DAYS: int = 7
## A guild's name is 4 to 12 characters and holds no space (live CW). What else it may hold is not published,
## so the clone takes letters and digits (M); the client checks nothing but its own box, and the server answers
## a refused name with a result code. A rank's name is capped at the same length as a guild's (M).
const NAME_MIN_LENGTH: int = 4
const NAME_MAX_LENGTH: int = 12
const RANK_NAME_MAX_LENGTH: int = Guilds.RANK_NAME_MAX_LENGTH

var world: WorldServer
var store: CharacterStore
var world_id: int = 0
## Guild id → the guild.
var guilds: Dictionary[int, ServerGuild] = { }
## Character id → the guild it belongs to, for every guild the registry has loaded.
var guild_of: Dictionary[int, int] = { }
## Character id → the contract it has open: {"kind", "fee", "guild_id", "extra"}. One at a time, since closing a
## contract is itself a request and the server has to know which one the answer means (guild.md 19-20).
var contracts: Dictionary[int, Dictionary] = { }
## Invitee character id → {"guild_id", "inviter", "expires_ms"}.
var invites: Dictionary[int, Dictionary] = { }
## How often the day's own work runs: a tag running out, the guild's milestones and the quiet (M: an hour is
## near enough for anything counted in days, and keeps the tick cheap).
const DAY_CHECK_SECONDS: int = 3600

var _loaded: bool = false
## When that work last ran.
var _day_checked: int = 0
## The last guild id this registry handed out, for a server keeping none.
var _last_id: int = 0
var _now_ms: int = 0


func _init(owner_world: WorldServer = null) -> void:
	world = owner_world


## Whether [param name] may be a guild's: within the two lengths above, and letters and digits only, which
## leaves out the space live CW refuses.
static func is_name_allowed(name: String) -> bool:
	if name.length() < NAME_MIN_LENGTH or name.length() > NAME_MAX_LENGTH:
		return false
	for character: String in name:
		if not (character.is_valid_identifier() or character.is_valid_int()):
			return false
	return true


## What every expansion step costs: the price of holding [param to_members] members.
static func get_expand_price(to_members: int) -> int:
	return to_members * EXPAND_PRICE_PER_MEMBER


## What the Guild Tag costs a guild that holds [param capacity] members, which is what it pays whatever its roster
## counts (the live game: a guild of 30 with room for 50 pays the 50 price).
static func get_tag_price(capacity: int) -> int:
	return TAG_PRICE + maxi(capacity - Guilds.CAPACITY_MIN, 0) * TAG_PRICE_PER_MEMBER


## The capacity the next step grows a guild of [param capacity] to, or 0 once it holds the most it can.
static func get_next_capacity(capacity: int) -> int:
	return mini(capacity + Guilds.CAPACITY_STEP, Guilds.CAPACITY_MAX) if capacity < Guilds.CAPACITY_MAX else 0


## How many days a guild of [param capacity] may go without a login before it falls dormant.
static func get_dormant_days(capacity: int) -> int:
	return DORMANT_DAYS if capacity <= Guilds.CAPACITY_MIN else DORMANT_DAYS_GROWN


## The guild system's settings, which the client needs before any of its windows can draw (guild.md 24).
static func describe_config() -> Dictionary:
	return {
		"rank_names": Guilds.DEFAULT_RANK_NAMES,
		"rank_masks": Guilds.DEFAULT_MASKS,
		"permission_bits": Guilds.PERMISSION_BITS,
		"background_first": Guilds.BACKGROUND_FIRST,
		"background_last": Guilds.BACKGROUND_LAST,
		"mark_categories": Guilds.MARK_CATEGORIES,
		"colors": Guilds.COLORS,
		# What the spinners must leave out, so a picked emblem draws from a smaller pool than a rolled one.
		# The parts live keeps for a random roll, which a server may hand to the builder instead.
		"blocked_marks": [] if ServerRules.guild_emblem_all_parts else Guilds.RANDOM_ONLY_MARKS,
		"blocked_colors": [] if ServerRules.guild_emblem_all_parts else Guilds.RANDOM_ONLY_COLORS,
		"emblem_price": CUSTOM_EMBLEM_PRICE,
		"random_emblem_price": RANDOM_EMBLEM_PRICE,
		"tag_days": TAG_DAYS,
		"journal_page": JOURNAL_PAGE,
		"invite_seconds": INVITE_SECONDS,
		"tag_warning_days": TAG_WARNING_DAYS,
		"notice_length": Guilds.NOTICE_MAX_LENGTH,
		"name_length": NAME_MAX_LENGTH,
	}


## Reads every guild of the world, once.
func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	if store == null:
		return
	for stored: Dictionary in store.list_guilds(world_id):
		_hold(ServerGuild.from_data(stored))


## The guild [param character_id] belongs to, or null.
func find_guild_of(character_id: int) -> ServerGuild:
	load_all()
	return guilds.get(guild_of.get(character_id, 0))


func find_guild(guild_id: int) -> ServerGuild:
	load_all()
	return guilds.get(guild_id)


## The guild named [param name], ignoring case, or null. No two guilds of a world may share a name.
func find_guild_by_name(name: String) -> ServerGuild:
	load_all()
	for guild: ServerGuild in guilds.values():
		if guild.name.nocasecmp_to(name) == 0:
			return guild
	return null


## Keeps [param guild] as it stands, giving a guild founded now its id. A server with no database of its own
## (a lone channel, and the tests) numbers its guilds here instead, so a guild still works while it runs.
func save(guild: ServerGuild) -> void:
	var saved_id: int = guild.id
	if store != null:
		saved_id = store.save_guild(guild.id, world_id, guild.to_data())
	elif guild.id == 0:
		_last_id += 1
		saved_id = _last_id
	if guild.id == 0 and saved_id > 0:
		guild.id = saved_id
	if saved_id > 0:
		_hold(guild)


## Takes [param guild] out of the registry and the store.
func remove(guild: ServerGuild) -> void:
	for character_id: int in guild.members:
		guild_of.erase(character_id)
	guilds.erase(guild.id)
	if store != null:
		store.save_guild(guild.id, world_id, { })


## Sends [param message] to every member who is online, wherever they are: a guild's members may be on any
## channel, so the sessions come from the world, not a field (as [ServerParties] sends to a party).
## [param except] (0: nobody) is left out, for the lines a member hears in their own words.
func send_to_guild(guild: ServerGuild, message: Dictionary, except: int = 0) -> void:
	for character_id: int in guild.members:
		if character_id == except:
			continue
		var member: ClientSession = world.find_session_by_id(character_id)
		if member != null:
			member.send_to_client(message)


## A guild chat line from [param session]: to every member of its guild who is online, wherever they are, and
## back to the sender, whose client logs its own line only from this (social.md "Group chat"). The recipients the
## client lists are ignored: the guild's own roster is what decides who hears it.
func relay_chat(session: ClientSession, message: Dictionary) -> void:
	var guild: ServerGuild = find_guild_of(session.character.id)
	if guild == null:
		return
	var line: Dictionary = ChatPackets.group_chat_line(
		ChatPackets.GROUP_GUILD,
		session.character.id,
		session.character.stats.character_name,
		TextFilter.keep_typable(str(message.get("text", ""))).left(CHAT_LIMIT),
	)
	send_to_guild(guild, line)


## Re-sends the whole record to every member, which is how any change reaches them, and puts the guild's name
## under their tags (or takes it away) wherever they are standing.
func send_guild_data(guild: ServerGuild) -> void:
	send_to_guild(guild, GuildPackets.guild_data(guild.describe()))
	refresh_tags(guild)


## The guild's name under each of its online members' name tags, which only a live Guild Tag puts there
## (guild.md 9). Everyone in that member's map is told, since they are the ones who draw it.
func refresh_tags(guild: ServerGuild) -> void:
	for character_id: int in guild.members:
		var live: bool = guild.tag_live
		set_tag_name(
			world.find_session_by_id(character_id),
			guild.name if live else "",
			guild.get_emblem() if live else { },
		)


## The name and emblem under [param session]'s own tag, telling its map when either changes. A null session is
## away.
func set_tag_name(session: ClientSession, tag_name: String, emblem: Dictionary = { }) -> void:
	if session == null or (session.character.guild_tag_name == tag_name
			and session.character.guild_tag_emblem == emblem):
		return
	session.character.guild_tag_name = tag_name
	session.character.guild_tag_emblem = emblem
	if session.field != null:
		session.field.broadcast(UserPackets.user_guild(session.character.id, tag_name, emblem))


## Sends [param session] its own guild, or the empty state, with the settings the windows need first.
func send_to_session(session: ClientSession) -> void:
	session.send_to_client(GuildPackets.guild_config(describe_config()))
	var guild: ServerGuild = find_guild_of(session.character.id)
	if guild == null:
		session.send_to_client(GuildPackets.no_guild())
		return
	guild.set_member(session.character, session.channel)
	session.send_to_client(GuildPackets.guild_data(guild.describe()))


## The contract [param session] has open, or {}.
func get_contract(session: ClientSession) -> Dictionary:
	return contracts.get(session.character.id, { })


## Opens a contract for [param session] to seal, and remembers which one it is: the client answers either with its
## accept or with a close that names the kind, and never decides on its own that one is pending.
func open_contract(session: ClientSession, kind: int, fee: int, extra: Dictionary = { }) -> void:
	var guild: ServerGuild = find_guild_of(session.character.id)
	var contract: Dictionary = { "kind": kind, "fee": fee, "guild_id": guild.id if guild != null else 0 }
	contract.merge(extra)
	contracts[session.character.id] = contract
	session.send_to_client(
		GuildPackets.guild_contract(kind, guild.name if guild != null else "", fee, extra)
	)


## Forgets [param session]'s open contract, whether it was sealed or closed.
func close_contract(session: ClientSession) -> void:
	contracts.erase(session.character.id)


## A guild request from [param session] ([constant Packet.GUILD_REQUEST]). Every refusal answers with one of
## guild.md 16's codes and changes nothing else. The requests that carry no fields of their own are a contract's
## Accept, so each checks that the contract it belongs to is the one this player has open (guild.md 19-20).
func handle_request(session: ClientSession, message: Dictionary) -> void:
	var guild: ServerGuild = find_guild_of(session.character.id)
	match int(message.get("action", -1)):
		GuildPackets.CREATE:
			_create(session, str(message.get("name", "")))
		GuildPackets.DISBAND:
			_disband(session, guild)
		GuildPackets.EXPAND:
			_expand(session, guild)
		GuildPackets.ACCEPT_MASTER:
			_accept_master(session)
		GuildPackets.INVITE:
			_invite(session, guild, str(message.get("name", "")))
		GuildPackets.LEAVE:
			_leave(session, guild)
		GuildPackets.EXPEL:
			_expel(session, guild, int(message.get("character_id", 0)))
		GuildPackets.CHANGE_RANK:
			_change_rank(session, guild, int(message.get("character_id", 0)), int(message.get("step", 0)))
		GuildPackets.TRANSFER_MASTER:
			_transfer_master(session, guild, int(message.get("character_id", 0)))
		GuildPackets.SAVE_RANKS:
			_save_ranks(session, guild, message.get("rank_names", []), message.get("rank_masks", []))
		GuildPackets.SAVE_NOTICE:
			_save_notice(session, guild, message.get("notices", []), str(message.get("description", "")))
		GuildPackets.SET_EMBLEM:
			_set_emblem(session, guild, message)
		GuildPackets.CLEAR_EMBLEM:
			_clear_emblem(session, guild)
		GuildPackets.RANDOM_EMBLEM:
			_random_emblem(session, guild)
		GuildPackets.BUY_TAG:
			_buy_tag(session, guild)
		GuildPackets.ASK_JOURNAL:
			_send_journal(session, guild, int(message.get("cursor", 0)))
		GuildPackets.CLOSE_CONTRACT:
			# A contract closed without sealing: only the kind the player really has open is forgotten.
			if int(get_contract(session).get("kind", -1)) == int(message.get("kind", -1)):
				close_contract(session)


## [param session]'s answer to an invitation ([constant Packet.GUILD_REPLY]): the invitation names the guild, so
## an answer to one that has run out or to another guild's changes nothing.
func handle_reply(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var invite: Dictionary = invites.get(character.id, { })
	if invite.is_empty() or int(invite["guild_id"]) != int(message.get("guild_id", 0)):
		return
	invites.erase(character.id)
	var guild: ServerGuild = find_guild(int(invite["guild_id"]))
	var inviter: ClientSession = world.find_session_by_name(str(invite["inviter"]))
	if not bool(message.get("accepted", false)):
		if inviter != null:
			inviter.send_to_client(
				GuildPackets.guild_notice(GuildPackets.NOTICE_INVITE_DECLINED, character.stats.character_name)
			)
		return
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_FOUND)
		return
	if find_guild_of(character.id) != null:
		_refuse(session, GuildPackets.RESULT_ALREADY_IN_GUILD)
		return
	if guild.is_full():
		_refuse(session, GuildPackets.RESULT_FULL)
		return
	if character.stats.level < JOIN_LEVEL:
		_refuse(session, GuildPackets.RESULT_LEVEL_TOO_LOW)
		return
	guild.set_member(character, session.channel, Guilds.JOIN_RANK, int(GameServer.get_unix_time()))
	guild_of[character.id] = guild.id
	guild.record(GuildPackets.JOURNAL_JOINED, character.stats.character_name)
	save(guild)
	send_guild_data(guild)
	# The guild hears who joined; the one who joined hears which guild they are in now.
	send_to_guild(
		guild,
		GuildPackets.guild_notice(GuildPackets.NOTICE_JOINED, character.stats.character_name),
		character.id,
	)
	session.send_to_client(GuildPackets.guild_notice(GuildPackets.NOTICE_YOU_JOINED, guild.name))
	session.send_to_client(UserEffectPackets.guild_effect(UserEffectPackets.GUILD_JOIN))


## Offers [param session] the contract that founds a guild (Mariel), with the fee it charges.
func offer_found(session: ClientSession) -> void:
	# Mariel lists founding to everyone, as live does, so the refusal belongs here rather than in her lines -
	# the same way growing a guild is refused to whoever has none.
	if find_guild_of(session.character.id) != null:
		_refuse(session, GuildPackets.RESULT_ALREADY_IN_GUILD)
		return
	open_contract(session, GuildPackets.CONTRACT_FOUND, FOUND_PRICE)


## Offers the contract that dissolves the guild, which costs nothing.
func offer_disband(session: ClientSession) -> void:
	open_contract(session, GuildPackets.CONTRACT_DISBAND, 0)


## Offers the contract that grows the guild by one step, which the window draws as the two member counts.
func offer_expand(session: ClientSession, guild: ServerGuild) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	var to_members: int = get_next_capacity(guild.capacity)
	# A guild already at its largest has no step left to buy, and the scroll would offer to grow it to nothing.
	if to_members <= 0:
		_refuse(session, GuildPackets.RESULT_FULL)
		return
	open_contract(
		session,
		GuildPackets.CONTRACT_EXPAND,
		get_expand_price(to_members),
		{ "from_members": guild.capacity, "to_members": to_members },
	)


## Founds [param guild_name]'s guild with [param session]'s character as its Guild Master: the founding
## contract's Accept, which carries the name the window took. Refused without the contract open, to a character
## who is already in a guild, below [constant FOUND_LEVEL], without the fee, or over a name that is taken or
## cannot be used.
func _create(session: ClientSession, guild_name: String) -> void:
	var character: ServerCharacter = session.character
	if int(get_contract(session).get("kind", -1)) != GuildPackets.CONTRACT_FOUND:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	close_contract(session)
	var name: String = guild_name.strip_edges()
	if find_guild_of(character.id) != null:
		_refuse(session, GuildPackets.RESULT_ALREADY_IN_GUILD)
		return
	if character.stats.level < FOUND_LEVEL:
		_refuse(session, GuildPackets.RESULT_LEVEL_TOO_LOW)
		return
	if not is_name_allowed(name):
		_refuse(session, GuildPackets.RESULT_NAME_NOT_ALLOWED)
		return
	if find_guild_by_name(name) != null:
		_refuse(session, GuildPackets.RESULT_NAME_IN_USE)
		return
	if not character.add_mesos(-FOUND_PRICE):
		_refuse(session, GuildPackets.RESULT_NOT_ENOUGH_MESOS)
		return
	_send_mesos(session)
	var guild := ServerGuild.new(0, name)
	guild.master_id = character.id
	guild.founded = int(GameServer.get_unix_time())
	guild.set_member(character, session.channel, Guilds.MASTER_RANK, guild.founded)
	guild.record(GuildPackets.JOURNAL_FOUNDED, character.stats.character_name)
	save(guild)
	send_guild_data(guild)
	session.send_to_client(GuildPackets.guild_notice(GuildPackets.NOTICE_FOUNDED, name))
	session.send_to_client(UserEffectPackets.guild_effect(UserEffectPackets.GUILD_CREATE))


## Dissolves the guild: the Guild Master only, and never while anyone else is still in it.
func _disband(session: ClientSession, guild: ServerGuild) -> void:
	if int(get_contract(session).get("kind", -1)) != GuildPackets.CONTRACT_DISBAND:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	close_contract(session)
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if guild.master_id != session.character.id:
		_refuse(session, GuildPackets.RESULT_MASTER_ONLY)
		return
	if guild.members.size() > 1:
		_refuse(session, GuildPackets.RESULT_HAS_MEMBERS)
		return
	send_to_guild(guild, GuildPackets.guild_notice(GuildPackets.NOTICE_DISBANDED, guild.name))
	send_to_guild(guild, GuildPackets.no_guild())
	guild.tag_live = false
	refresh_tags(guild)
	remove(guild)


## Grows the guild by one step of five members, for the fee the new capacity carries. The Guild Master or anyone
## holding the management bit (M: no source says which, and management is the bit the window puts it under).
func _expand(session: ClientSession, guild: ServerGuild) -> void:
	if int(get_contract(session).get("kind", -1)) != GuildPackets.CONTRACT_EXPAND:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	close_contract(session)
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_MANAGE):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	var to_members: int = get_next_capacity(guild.capacity)
	if to_members == 0:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	if not session.character.add_mesos(-get_expand_price(to_members)):
		_refuse(session, GuildPackets.RESULT_NOT_ENOUGH_MESOS)
		return
	_send_mesos(session)
	guild.capacity = to_members
	guild.record(GuildPackets.JOURNAL_CAPACITY, session.character.stats.character_name, to_members)
	save(guild)
	send_guild_data(guild)
	send_to_guild(guild, GuildPackets.guild_notice(GuildPackets.NOTICE_CAPACITY, guild.name, to_members))


## Invites the character named [param target_name], who must be online, old enough in level and in no guild of
## their own. Needs the invite bit.
func _invite(session: ClientSession, guild: ServerGuild, target_name: String) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_INVITE):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	if guild.is_full():
		_refuse(session, GuildPackets.RESULT_FULL)
		return
	var target: ClientSession = world.find_session_by_name(target_name.strip_edges())
	if target == null or target == session:
		_refuse(session, GuildPackets.RESULT_NOT_ONLINE)
		return
	if find_guild_of(target.character.id) != null:
		_refuse(session, GuildPackets.RESULT_ALREADY_IN_GUILD)
		return
	if target.character.stats.level < JOIN_LEVEL:
		_refuse(session, GuildPackets.RESULT_LEVEL_TOO_LOW)
		return
	invites[target.character.id] = {
		"guild_id": guild.id,
		"inviter": session.character.stats.character_name,
		"expires_ms": _now_ms + INVITE_TIMEOUT_MS,
	}
	target.send_to_client(
		GuildPackets.guild_invite(guild.id, guild.name, session.character.stats.character_name)
	)
	session.send_to_client(
		GuildPackets.guild_notice(GuildPackets.NOTICE_INVITE_SENT, target.character.stats.character_name)
	)


## Leaves the guild. The Guild Master cannot: the guild is theirs to pass on or to dissolve (M: no source gives
## the code, and this is the request that cannot be carried out).
func _leave(session: ClientSession, guild: ServerGuild) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if guild.master_id == session.character.id:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	_drop_member(guild, session.character.id, GuildPackets.NOTICE_LEFT)


## Throws [param target_id] out: needs the expel bit, and only reaches a member of a lower rank than one's own,
## which never includes the Guild Master or oneself.
func _expel(session: ClientSession, guild: ServerGuild, target_id: int) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_EXPEL):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	if not guild.has_member(target_id) or target_id == session.character.id:
		_refuse(session, GuildPackets.RESULT_NOT_THIS_MEMBER)
		return
	if guild.get_rank(target_id) <= guild.get_rank(session.character.id):
		_refuse(session, GuildPackets.RESULT_NOT_THIS_MEMBER)
		return
	_drop_member(guild, target_id, GuildPackets.NOTICE_EXPELLED)


## Moves [param target_id] one rank: the client sends a step, never a rank (guild.md 1), so a promotion arrives
## as −1 and a demotion as 1. Nobody is moved into or out of the Guild Master's rank this way, and only members
## below one's own rank are moved at all.
func _change_rank(session: ClientSession, guild: ServerGuild, target_id: int, step: int) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_CHANGE_RANK):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	var rank: int = guild.get_rank(target_id)
	var moved: int = rank + signi(step)
	if (
		step == 0 or not guild.has_member(target_id) or target_id == session.character.id
		or rank <= guild.get_rank(session.character.id) or moved <= Guilds.MASTER_RANK or moved > Guilds.RANKS
	):
		_refuse(session, GuildPackets.RESULT_NOT_THIS_MEMBER)
		return
	guild.set_member_rank(target_id, moved)
	save(guild)
	send_guild_data(guild)
	send_to_guild(
		guild,
		GuildPackets.guild_notice(GuildPackets.NOTICE_RANK_CHANGED, str(guild.members[target_id]["name"]), moved),
	)


## Offers [param target_id] the guild: the Guild Master's own request, which opens the contract that hands it
## over. The ranks swap only once that contract is sealed ([method _accept_master]).
func _transfer_master(session: ClientSession, guild: ServerGuild, target_id: int) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if guild.master_id != session.character.id:
		_refuse(session, GuildPackets.RESULT_MASTER_ONLY)
		return
	if not guild.has_member(target_id) or target_id == session.character.id:
		_refuse(session, GuildPackets.RESULT_NOT_THIS_MEMBER)
		return
	var target: ClientSession = world.find_session_by_id(target_id)
	if target == null:
		_refuse(session, GuildPackets.RESULT_NOT_ONLINE)
		return
	open_contract(target, GuildPackets.CONTRACT_MASTER, 0, { "master_id": session.character.id })


## Takes the guild on: the hand-over contract's Accept, which swaps the two members' ranks.
func _accept_master(session: ClientSession) -> void:
	var contract: Dictionary = get_contract(session)
	if int(contract.get("kind", -1)) != GuildPackets.CONTRACT_MASTER:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	close_contract(session)
	var guild: ServerGuild = find_guild(int(contract.get("guild_id", 0)))
	var master_id: int = int(contract.get("master_id", 0))
	if guild == null or not guild.has_member(session.character.id) or guild.master_id != master_id:
		_refuse(session, GuildPackets.RESULT_EXPIRED)
		return
	guild.set_member_rank(master_id, guild.get_rank(session.character.id))
	guild.set_member_rank(session.character.id, Guilds.MASTER_RANK)
	guild.master_id = session.character.id
	guild.record(GuildPackets.JOURNAL_MASTER, session.character.stats.character_name)
	save(guild)
	send_guild_data(guild)
	send_to_guild(
		guild,
		GuildPackets.guild_notice(GuildPackets.NOTICE_MASTER_CHANGED, session.character.stats.character_name),
	)


## Saves the five ranks' names and authority: needs the management bit, refuses two ranks of one name, and sends
## nothing at all when nothing differs. The Guild Master's own rank keeps every bit whatever arrives.
func _save_ranks(session: ClientSession, guild: ServerGuild, names: Array, masks: Array) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_MANAGE):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	if names.size() != Guilds.RANKS or masks.size() != Guilds.RANKS:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	var taken: Dictionary[String, bool] = { }
	var wanted_names := PackedStringArray()
	var wanted_masks := PackedInt32Array()
	for rank: int in Guilds.RANKS:
		var name: String = str(names[rank]).strip_edges().left(RANK_NAME_MAX_LENGTH)
		if name.is_empty():
			name = Guilds.get_default_rank_name(rank + 1)
		if taken.has(name.to_lower()):
			_refuse(session, GuildPackets.RESULT_RANK_NAME_IN_USE)
			return
		taken[name.to_lower()] = true
		wanted_names.append(name)
		wanted_masks.append(Guilds.ALL_PERMISSIONS if rank + 1 == Guilds.MASTER_RANK else int(masks[rank]))
	if wanted_names == guild.rank_names and wanted_masks == guild.rank_masks:
		return
	guild.rank_names = wanted_names
	guild.rank_masks = wanted_masks
	save(guild)
	send_guild_data(guild)


## Saves the three notice lines and the description, each cut to what its own edit box takes. Needs the notice
## bit, and sends nothing when nothing differs.
func _save_notice(session: ClientSession, guild: ServerGuild, lines: Array, description: String) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_NOTICE):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	var wanted := PackedStringArray(["", "", ""])
	for line: int in mini(lines.size(), Guilds.NOTICE_LINES):
		wanted[line] = str(lines[line]).left(Guilds.NOTICE_MAX_LENGTH)
	var wanted_description: String = description.left(Guilds.DESCRIPTION_MAX_LENGTH)
	if wanted == guild.notices and wanted_description == guild.description:
		return
	guild.notices = wanted
	guild.description = wanted_description
	save(guild)
	send_guild_data(guild)


## Offers the emblem builder, which charges for a picked emblem (Inky).
func offer_emblem(session: ClientSession, guild: ServerGuild) -> void:
	if not _has_guild(session, guild):
		return
	open_contract(session, GuildPackets.CONTRACT_EMBLEM, CUSTOM_EMBLEM_PRICE, { "guild_id": guild.id })


## Offers to take the emblem away again, which costs nothing (M: the live box has a with-fee and a without-fee
## form and no source says this one is charged, so the clone does not charge it).
func offer_emblem_clear(session: ClientSession, guild: ServerGuild) -> void:
	if not _has_guild(session, guild):
		return
	open_contract(session, GuildPackets.CONTRACT_EMBLEM_CLEAR, 0, { "guild_id": guild.id })


## Offers a rolled emblem, which costs less than a picked one and is the only way to the parts held back from
## the spinners.
func offer_emblem_random(session: ClientSession, guild: ServerGuild) -> void:
	if not _has_guild(session, guild):
		return
	open_contract(session, GuildPackets.CONTRACT_EMBLEM_RANDOM, RANDOM_EMBLEM_PRICE, { "guild_id": guild.id })


## Offers the Guild Tag, priced by the capacity it covers and lasting its days (Mariel, live CW 2026-12-11:
## "I would like to display my guild tag").
func offer_tag(session: ClientSession, guild: ServerGuild) -> void:
	if not _has_guild(session, guild):
		return
	# A tag that is up and not near its end cannot be bought again, so the contract never opens - the seal turns
	# the same case down, and leaving it to there would show a scroll that could only be refused.
	var left: int = guild.tag_expires - int(GameServer.get_unix_time())
	if guild.tag_live and left > TAG_EXTEND_WITHIN_DAYS * DAY_SECONDS:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	open_contract(session, GuildPackets.CONTRACT_TAG, get_tag_price(guild.capacity), { "days": TAG_DAYS })


## Puts the hand-over contract back in front of [param session] (Mariel, "I would like to take over as Guild
## Master"): the Master names their successor through the window, and the successor seals it at her.
func offer_master(session: ClientSession) -> void:
	var contract: Dictionary = get_contract(session)
	if int(contract.get("kind", -1)) != GuildPackets.CONTRACT_MASTER:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	open_contract(session, GuildPackets.CONTRACT_MASTER, 0, { "master_id": int(contract.get("master_id", 0)) })


## Whether [param session] has a guild at all, answering the refusal itself when it has none.
func _has_guild(session: ClientSession, guild: ServerGuild) -> bool:
	if guild != null:
		return true
	_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
	return false


## Gives the guild the emblem [param fields] names: the builder's Accept. Needs the emblem bit and the fee, and
## refuses any part the spinners hold back, which only a roll may give.
func _set_emblem(session: ClientSession, guild: ServerGuild, fields: Dictionary) -> void:
	var background: int = int(fields.get("background", 0))
	var background_color: int = int(fields.get("background_color", 0))
	var mark: int = int(fields.get("mark", 0))
	var mark_color: int = int(fields.get("mark_color", 0))
	if not _may_change_emblem(session, guild, GuildPackets.CONTRACT_EMBLEM):
		return
	if not Guilds.is_emblem_allowed(
		background, background_color, mark, mark_color, ServerRules.guild_emblem_all_parts
	):
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	if not _charge(session, CUSTOM_EMBLEM_PRICE):
		return
	_wear_emblem(session, guild, background, background_color, mark, mark_color)


## Takes the emblem off again.
func _clear_emblem(session: ClientSession, guild: ServerGuild) -> void:
	if not _may_change_emblem(session, guild, GuildPackets.CONTRACT_EMBLEM_CLEAR):
		return
	_wear_emblem(session, guild, 0, 0, 0, 0)


## Rolls an emblem over the whole catalogue, the parts the spinners hold back included.
func _random_emblem(session: ClientSession, guild: ServerGuild) -> void:
	if not _may_change_emblem(session, guild, GuildPackets.CONTRACT_EMBLEM_RANDOM):
		return
	if not _charge(session, RANDOM_EMBLEM_PRICE):
		return
	var marks: Array[int] = []
	for category: Array in Guilds.MARK_CATEGORIES:
		for mark: int in range(int(category[0]), int(category[1]) + 1):
			marks.append(mark)
	var before: Dictionary = Guilds.describe_emblem(
		guild.background, guild.background_color, guild.mark, guild.mark_color
	)
	var random: RandomNumberGenerator = world.channels[0].random if not world.channels.is_empty() else null
	var roll: Callable = (
		func(low: int, high: int) -> int:
			return random.randi_range(low, high) if random != null else randi_range(low, high)
	)
	_wear_emblem(
		session,
		guild,
		roll.call(Guilds.BACKGROUND_FIRST, Guilds.BACKGROUND_LAST),
		roll.call(Guilds.FIRST_COLOR, Guilds.FIRST_COLOR + Guilds.COLORS - 1),
		marks[roll.call(0, marks.size() - 1)],
		roll.call(Guilds.FIRST_COLOR, Guilds.FIRST_COLOR + Guilds.COLORS - 1),
	)
	# Only a roll shows the two side by side; the window's own line is the client's (M: the pool holds one line
	# for it, so anything else here would be the server's own words).
	session.send_to_client(
		GuildPackets.guild_new_emblem(
			before,
			Guilds.describe_emblem(guild.background, guild.background_color, guild.mark, guild.mark_color),
			PackedStringArray(),
		)
	)


## Buys the Guild Tag, or puts another spell of days on one that is nearly out: while it runs, the guild's name
## and emblem draw under every member's own name. An extension is refused while more than
## [constant TAG_EXTEND_WITHIN_DAYS] days are left, so it cannot be stacked indefinitely.
func _buy_tag(session: ClientSession, guild: ServerGuild) -> void:
	if int(get_contract(session).get("kind", -1)) != GuildPackets.CONTRACT_TAG:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	close_contract(session)
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	if not guild.can(session.character.id, Guilds.CAN_MANAGE):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return
	var now: int = int(GameServer.get_unix_time())
	var left: int = guild.tag_expires - now
	if guild.tag_live and left > TAG_EXTEND_WITHIN_DAYS * DAY_SECONDS:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return
	if not _charge(session, get_tag_price(guild.capacity)):
		return
	guild.tag_expires = maxi(guild.tag_expires, now) + TAG_DAYS * DAY_SECONDS
	guild.tag_live = true
	save(guild)
	send_guild_data(guild)
	send_to_guild(guild, GuildPackets.guild_notice(GuildPackets.NOTICE_TAG_ON, guild.name))


## Sends [param session] a page of its guild's history, oldest end first asked for with the cursor the last page
## gave back (guild.md 13's subtype 16 carries one number, which is where the next page starts).
func _send_journal(session: ClientSession, guild: ServerGuild, before: int) -> void:
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return
	var page: Array[Dictionary] = guild.get_journal_page(before, JOURNAL_PAGE)
	var cursor: int = int(page[page.size() - 1]["id"]) if page.size() == JOURNAL_PAGE else 0
	session.send_to_client(GuildPackets.guild_journal(page, cursor))


## Whether [param session] may change the emblem at all: the contract of [param kind] has to be the one it has
## open, and the emblem bit is what lets a rank touch it.
func _may_change_emblem(session: ClientSession, guild: ServerGuild, kind: int) -> bool:
	if int(get_contract(session).get("kind", -1)) != kind:
		_refuse(session, GuildPackets.RESULT_CANNOT_PROCESS)
		return false
	close_contract(session)
	if guild == null:
		_refuse(session, GuildPackets.RESULT_NOT_IN_GUILD)
		return false
	if not guild.can(session.character.id, Guilds.CAN_EMBLEM):
		_refuse(session, GuildPackets.RESULT_NO_PERMISSION)
		return false
	return true


## Puts the four parts on the guild and tells its members, by the name of whoever changed it.
func _wear_emblem(
	session: ClientSession,
	guild: ServerGuild,
	background: int,
	background_color: int,
	mark: int,
	mark_color: int,
) -> void:
	guild.background = background
	guild.background_color = background_color
	guild.mark = mark
	guild.mark_color = mark_color
	save(guild)
	send_guild_data(guild)
	send_to_guild(
		guild,
		GuildPackets.guild_notice(GuildPackets.NOTICE_EMBLEM, session.character.stats.character_name),
	)


## Takes [param fee] mesos, answering the refusal itself when there are not enough.
func _charge(session: ClientSession, fee: int) -> bool:
	if not session.character.add_mesos(-fee):
		_refuse(session, GuildPackets.RESULT_NOT_ENOUGH_MESOS)
		return false
	_send_mesos(session)
	return true


## The day's own work on every guild: a Guild Tag that has run out, the days a guild has stood, and the guilds
## nobody has come back to.
func _pass_a_day(now: int) -> void:
	for guild: ServerGuild in guilds.values():
		if guild.tag_live and now >= guild.tag_expires:
			guild.tag_live = false
			save(guild)
			send_guild_data(guild)
			send_to_guild(guild, GuildPackets.guild_notice(GuildPackets.NOTICE_TAG_OFF, guild.name))
		_mark_days(guild, now)
		_check_dormant(guild, now)


## Writes the guild's own milestones: every year since it was founded, and the day counts before the first one
## (M: live names no other day, so the clone marks 100 days and then each year).
func _mark_days(guild: ServerGuild, now: int) -> void:
	if guild.founded <= 0:
		return
	@warning_ignore("integer_division")
	var days: int = (now - guild.founded) / DAY_SECONDS
	if days <= guild.marked_days:
		return
	guild.marked_days = days
	if days > 0 and days % DAYS_IN_YEAR == 0:
		@warning_ignore("integer_division")
		var years: int = days / DAYS_IN_YEAR
		guild.record(GuildPackets.JOURNAL_ANNIVERSARY, guild.name, years)
		save(guild)
	elif days == DAYS_MILESTONE:
		guild.record(GuildPackets.JOURNAL_DAYS, guild.name, days)
		save(guild)


## A guild nobody of [constant DORMANT_LEVEL] or above has logged into for its own stretch of days falls quiet,
## and its name turns into a random one for good. Its members are warned before the day comes.
func _check_dormant(guild: ServerGuild, now: int) -> void:
	# A server that never lets a guild fall asleep says nothing about it either, warning included.
	if guild.dormant or ServerRules.guilds_never_dormant:
		return
	var deadline: int = _get_quiet_since(guild) + get_dormant_days(guild.capacity) * DAY_SECONDS
	if now >= deadline:
		guild.dormant = true
		guild.name = get_random_name(guild.id)
		save(guild)
		send_guild_data(guild)
		return
	if now >= deadline - TAG_WARNING_DAYS * DAY_SECONDS:
		send_to_guild(guild, GuildPackets.guild_dormant(deadline, DORMANT_LEVEL))


## When a member of [constant DORMANT_LEVEL] or above was last here, which is what the quiet is counted from.
func _get_quiet_since(guild: ServerGuild) -> int:
	var latest: int = guild.founded
	for member: Dictionary in guild.members.values():
		if int(member.get("level", 0)) >= DORMANT_LEVEL:
			latest = maxi(latest, int(member.get("seen", 0)))
	return latest


## The name a guild that has fallen quiet is left with: its own id, so no two of a world collide and the name
## can never be taken by a guild that is still going (M: live gives a random name, and says nothing more).
static func get_random_name(guild_id: int) -> String:
	return "Guild%04d" % guild_id


## Takes [param character_id] out of [param guild] and tells everyone, the one who left included.
func _drop_member(guild: ServerGuild, character_id: int, notice: int) -> void:
	var name: String = str(guild.members.get(character_id, { }).get("name", ""))
	guild.remove_member(character_id)
	guild_of.erase(character_id)
	# The one history line that reads its number as a reason rather than a count.
	guild.record(
		GuildPackets.JOURNAL_GONE,
		name,
		(GuildPackets.GONE_EXPELLED if notice == GuildPackets.NOTICE_EXPELLED else GuildPackets.GONE_LEFT),
	)
	save(guild)
	send_guild_data(guild)
	send_to_guild(guild, GuildPackets.guild_notice(notice, name))
	var gone: ClientSession = world.find_session_by_id(character_id)
	if gone != null:
		gone.send_to_client(GuildPackets.guild_notice(notice, name))
		gone.send_to_client(GuildPackets.no_guild())
		set_tag_name(gone, "")


## Answers [param session] with error [param result] and changes nothing.
func _refuse(session: ClientSession, result: int, name: String = "") -> void:
	session.send_to_client(GuildPackets.guild_result(result, name))


## Sends [param session] its own meso total after a fee.
func _send_mesos(session: ClientSession) -> void:
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))


## A member arriving in the world or changing channel: the roster learns where they are and the guild redraws.
func on_enter_game(session: ClientSession) -> void:
	# Everyone is sent the settings, guild or no guild: the emblem builder draws its catalogue and fills its
	# category list from them, and someone founding their first guild opens that window with none of their own.
	send_to_session(session)
	var guild: ServerGuild = find_guild_of(session.character.id)
	if guild == null:
		return
	# The others are told where this member now is; the member's own copy went out just above.
	send_guild_data(guild)


## A member leaving: a channel change keeps the roster as it is, a real disconnect marks them away.
func on_leave_game(session: ClientSession, migrating: bool) -> void:
	contracts.erase(session.character.id)
	var guild: ServerGuild = find_guild_of(session.character.id)
	if guild == null or migrating:
		return
	guild.set_member(session.character, Guilds.OFFLINE)
	send_guild_data(guild)


## Drops the invitations nobody answered in time.
func tick(elapsed_ms: int) -> void:
	_now_ms += elapsed_ms
	for invitee: int in invites.keys():
		if _now_ms >= int(invites[invitee].get("expires_ms", 0)):
			invites.erase(invitee)
	var now: int = int(GameServer.get_unix_time())
	if now < _day_checked:
		# A clock that has been put back (an NTP correction) must not hold the day's work off for good.
		_day_checked = now
	if now - _day_checked < DAY_CHECK_SECONDS:
		return
	_day_checked = now
	_pass_a_day(now)


## Holds [param guild] and indexes who belongs to it.
func _hold(guild: ServerGuild) -> void:
	guilds[guild.id] = guild
	_last_id = maxi(_last_id, guild.id)
	for character_id: int in guild.members:
		guild_of[character_id] = guild.id
