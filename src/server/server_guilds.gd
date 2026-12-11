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
const RANK_NAME_MAX_LENGTH: int = 12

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
var _loaded: bool = false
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
	for record: Dictionary in store.list_guilds(world_id):
		_hold(ServerGuild.from_data(record))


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
func send_to_guild(guild: ServerGuild, message: Dictionary) -> void:
	for character_id: int in guild.members:
		var member: ClientSession = world.find_session_by_id(character_id)
		if member != null:
			member.send_to_client(message)


## Re-sends the whole record to every member, which is how any change reaches them.
func send_guild_data(guild: ServerGuild) -> void:
	send_to_guild(guild, GuildPackets.guild_data(guild.describe()))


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
	save(guild)
	send_guild_data(guild)
	send_to_guild(guild, GuildPackets.guild_notice(GuildPackets.NOTICE_JOINED, character.stats.character_name))


## Offers [param session] the contract that founds a guild (Mariel), with the fee it charges.
func offer_found(session: ClientSession) -> void:
	open_contract(session, GuildPackets.CONTRACT_FOUND, FOUND_PRICE)


## Offers the contract that dissolves the guild, which costs nothing.
func offer_disband(session: ClientSession) -> void:
	open_contract(session, GuildPackets.CONTRACT_DISBAND, 0)


## Offers the contract that grows the guild by one step, which the window draws as the two member counts.
func offer_expand(session: ClientSession, guild: ServerGuild) -> void:
	var to_members: int = get_next_capacity(guild.capacity)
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
	save(guild)
	send_guild_data(guild)
	session.send_to_client(GuildPackets.guild_notice(GuildPackets.NOTICE_FOUNDED, name))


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


## Takes [param character_id] out of [param guild] and tells everyone, the one who left included.
func _drop_member(guild: ServerGuild, character_id: int, notice: int) -> void:
	var name: String = str(guild.members.get(character_id, { }).get("name", ""))
	guild.remove_member(character_id)
	guild_of.erase(character_id)
	save(guild)
	send_guild_data(guild)
	send_to_guild(guild, GuildPackets.guild_notice(notice, name))
	var gone: ClientSession = world.find_session_by_id(character_id)
	if gone != null:
		gone.send_to_client(GuildPackets.guild_notice(notice, name))
		gone.send_to_client(GuildPackets.no_guild())


## Answers [param session] with error [param result] and changes nothing.
func _refuse(session: ClientSession, result: int, name: String = "") -> void:
	session.send_to_client(GuildPackets.guild_result(result, name))


## Sends [param session] its own meso total after a fee.
func _send_mesos(session: ClientSession) -> void:
	session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["meso"])))


## A member arriving in the world or changing channel: the roster learns where they are and the guild redraws.
func on_enter_game(session: ClientSession) -> void:
	var guild: ServerGuild = find_guild_of(session.character.id)
	if guild == null:
		return
	guild.set_member(session.character, session.channel)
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


## Holds [param guild] and indexes who belongs to it.
func _hold(guild: ServerGuild) -> void:
	guilds[guild.id] = guild
	_last_id = maxi(_last_id, guild.id)
	for character_id: int in guild.members:
		guild_of[character_id] = guild.id
