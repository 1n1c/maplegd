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
## A guild's name, as the contract's own edit box takes it (M: no source gives a length, and the client validates
## nothing about the name itself; the server answers a refused one with a result code).
const NAME_MAX_LENGTH: int = 12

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
		GuildPackets.guild_contract(
			kind,
			fee,
			int(contract.get("from_members", 0)),
			int(contract.get("to_members", 0)),
		)
	)


## Forgets [param session]'s open contract, whether it was sealed or closed.
func close_contract(session: ClientSession) -> void:
	contracts.erase(session.character.id)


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
