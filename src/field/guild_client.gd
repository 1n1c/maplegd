## The client's guild (decomp/spec/guild.md; ui-drawing.md "Guild tab"): the record the server sends, the lines it
## prints, the invitation and the contracts it has to answer, the journal pages and the guild's own chat. Every
## line here is live CW's own text, by content rather than by string-pool id, since the pool renumbers with each
## patch; the id each one came from is in its comment.
##
## The guild's own lines go to the chat log as a system line of the guild's channel (guild.md 7), while guild chat
## is [constant ChatType.GUILD]. The client never decides a fee, a level or a capacity: each is a field of the
## record or of the contract the server opened.
class_name GuildClient
extends FieldClient

## The record or the settings changed.
signal changed
## A page of the journal arrived, with the id the next page asks from (0: there is no more).
signal journal_arrived(rows: Array, cursor: int)

## SP 6090, the Guild tab with no guild. Live writes the NPC and the map as tokens (#p113#, #m10000000#), which
## the clone resolves as it builds the line.
const NO_GUILD: String = "You can join another player's guild, or create your own by talking to Guild Manager %s in %s."
## The Guild Manager and her town, for that line.
const MANAGER_NPC: int = 113
const MANAGER_MAP: int = 10000000
## SP 6100 and 6101: the founder's line and the line everyone else gets on joining.
const FOUNDED: String = 'The guild "%s" has been founded.'
const JOINED_GUILD: String = 'You have joined the guild "%s".'
## SP 6096, every notice line of the record when it arrives.
const NOTICE_LINE: String = "[Guild Notice] %s"
## SP 6167 and 6168, the two dated warnings.
const TAG_EXPIRES: String = "Your Guild Tag expires on %s."
const DORMANT_WARNING: String = (
	"Your guild will become inactive on %s and its name will be changed to a random name. Any guild member "
	+ "level %d or higher can prevent this by logging in."
)
## The lines one guild event each prints (SP 6091-6104).
const JOINED: String = "%s has joined the guild."
const LEFT: String = "%s has left the guild."
const EXPELLED: String = "%s has been expelled from the guild."
const RANK_CHANGED: String = "%s's rank has been changed to %s."
const NOTICE_UPDATED: String = "Guild notice has been updated."
const EMBLEM_CHANGED: String = "The guild emblem has been changed by %s."
const INVITE_SENT: String = "%s has been invited to your guild."
const INVITE_DECLINED: String = "%s has declined the invitation to your guild."
const DISSOLVED: String = "The guild has been dissolved."
const CAPACITY_RAISED: String = "The guild capacity has been increased to %d."
const NEW_MASTER: String = "%s is now the Guild Master."
## SP 6165 and 6166, the Guild Tag going up and lapsing.
const TAG_ON: String = "The guild name and emblem are now displayed."
const TAG_OFF: String = "The guild name and emblem display has ended."
## The refusals the server sends back, by its result code (guild.md 16, SP 6128-6146 and 6189).
const RESULTS: Dictionary[int, String] = {
	GuildPackets.RESULT_NO_PERMISSION: "You do not have permission to do that.",
	GuildPackets.RESULT_FULL: "The guild is full.",
	GuildPackets.RESULT_NOT_ONLINE: "That character is not online.",
	GuildPackets.RESULT_ALREADY_IN_GUILD: "That character is already in a guild.",
	GuildPackets.RESULT_LEVEL_TOO_LOW: "That character's level is too low to join a guild.",
	GuildPackets.RESULT_REFUSES_INVITES: "That character cannot receive guild invites.",
	GuildPackets.RESULT_NAME_IN_USE: "That guild name is already in use.",
	GuildPackets.RESULT_NAME_NOT_ALLOWED: "That name cannot be used.",
	GuildPackets.RESULT_NOT_ENOUGH_MESOS: "You do not have enough mesos.",
	GuildPackets.RESULT_MASTER_ONLY: "Only the Guild Master can do that.",
	GuildPackets.RESULT_HAS_MEMBERS: "The guild cannot be dissolved while it has other members.",
	GuildPackets.RESULT_NOT_FOUND: "The guild could not be found.",
	GuildPackets.RESULT_TRY_AGAIN: "Please try again in a moment.",
	GuildPackets.RESULT_CANNOT_PROCESS: "That request cannot be processed.",
	GuildPackets.RESULT_EXPIRED: "The request has expired.",
	GuildPackets.RESULT_NOT_IN_GUILD: "You are not in a guild.",
	GuildPackets.RESULT_NOT_THIS_MEMBER: "You cannot do that to this member.",
	GuildPackets.RESULT_RANK_NAME_IN_USE: "That rank name is already in use.",
	GuildPackets.RESULT_UNDERAGE: "This feature is not available for players who are underage.",
	GuildPackets.RESULT_TEXT_NOT_ALLOWED: "That text cannot be used.",
}
## The line every other code gets (SP 6146).
const UNKNOWN_RESULT: String = "An unknown error occurred. Please try again later."
## The client's own refusals, which never reach the server (guild.md 15; SP 6190-6193).
const NOT_IN_YOUR_GUILD: String = "That character is not in your guild."
const MASTER_CANNOT_LEAVE: String = "The Guild Master cannot leave the guild."
const INVALID_NAME: String = "That character name is not valid."
const INVITE_SELF: String = "You cannot invite yourself."
## What it asks before each of the three (SP 6124-6126), and the invite box's own prompt (SP 6127).
const LEAVE_CONFIRM: String = 'Are you sure you want to leave the guild "%s"?'
const EXPEL_CONFIRM: String = "Are you sure you want to expel %s from the guild?"
const MASTER_CONFIRM: String = "Are you sure you want to make %s the Guild Master?"
const INVITE_PROMPT: String = "Enter the name of the character to invite."
## A guild chat line, as a buddy's own line reads.
const CHAT_LINE: String = "%s : %s"
## What each emblem box asks before anything is sent (SP 6159-6164). Registering and deleting ask the shorter
## line when there is nothing to pay; the random one asks by whether the guild already wears an emblem.
const ASK_EMBLEM: String = "Register this guild emblem? A fee of %s mesos will be charged."
const ASK_EMBLEM_FREE: String = "Change the current guild emblem?"
const ASK_EMBLEM_CLEAR: String = "Delete the guild emblem? A fee of %s mesos will be charged."
const ASK_EMBLEM_CLEAR_FREE: String = "Delete the guild emblem?"
const ASK_EMBLEM_RANDOM: String = "Register a random guild emblem? A fee of %s mesos will be charged."
const ASK_EMBLEM_RANDOM_AGAIN: String = (
	"Replace the current guild emblem with a random one? A fee of %s mesos will be charged."
)
## The invitation notice's two halves (SP 6195 / 6196), which read as one line.
const INVITE_FROM: String = "Guild invite from"
const INVITE_TO_JOIN: String = "%s to join %s."

## The guild system's own settings, which the server owns (guild.md 24): the rank defaults, the emblem's ranges
## and the ids a custom pick may not take, how long an invitation lives and how early the tag's expiry is said.
var config: Dictionary = { }
## The guild record ([method ServerGuild.describe]), empty without a guild.
var guild: Dictionary = { }
## The contract the server has open, empty with none ([constant Packet.GUILD_CONTRACT]).
var contract: Dictionary = { }


func has_guild() -> bool:
	return not guild.is_empty()


func get_guild_name() -> String:
	return str(guild.get("name", ""))


## The members the server listed, which it has already put in the window's own order.
func get_members() -> Array:
	return guild.get("members", []) as Array


func find_member(character_id: int) -> Dictionary:
	for member: Dictionary in get_members():
		if int(member.get("character_id", 0)) == character_id:
			return member
	return { }


## The player's own member record, empty without a guild.
func get_own_member() -> Dictionary:
	return find_member(field.get_own_character_id())


func is_master() -> bool:
	return has_guild() and int(guild.get("master_id", 0)) == field.get_own_character_id()


## The name the guild gives [param rank] (1-based, as the record's ranks are).
func get_rank_name(rank: int) -> String:
	var names: Array = guild.get("rank_names", []) as Array
	if rank >= 1 and rank <= names.size():
		return str(names[rank - 1])
	return Guilds.get_default_rank_name(rank)


## Whether the player's own rank may do [param permission] (the Master may do everything, guild.md 4).
func can(permission: int) -> bool:
	if not has_guild():
		return false
	if is_master():
		return true
	var masks: Array = guild.get("rank_masks", []) as Array
	var rank: int = int(get_own_member().get("rank", Guilds.JOIN_RANK))
	if rank < 1 or rank > masks.size():
		return false
	return Guilds.can(int(masks[rank - 1]), permission)


## The line the Guild tab shows without a guild, with the Manager and her town filled in.
func get_no_guild_line() -> String:
	var manager: NpcData = Assets.npc(MANAGER_NPC)
	var town: MapData = Assets.map_data(MANAGER_MAP) if Assets.has_map(MANAGER_MAP) else null
	return NO_GUILD % [
		manager.npc_name if manager != null else "",
		town.map_name if town != null else "",
	]


## The user list's Guild tab.
func bind_hud() -> void:
	hud.guild_client = self
	changed.connect(hud.refresh_user_list)


func register(router: MessageRouter) -> void:
	router.on(Packet.GUILD_CONFIG, _on_guild_config)
	router.on(Packet.GUILD_DATA, _on_guild_data)
	router.on(Packet.GUILD_RESULT, _on_guild_result)
	router.on(Packet.GUILD_NOTICE, _on_guild_notice)
	router.on(Packet.GUILD_INVITE, _on_guild_invite)
	router.on(Packet.GUILD_CONTRACT, _on_guild_contract)
	router.on(Packet.GUILD_JOURNAL, _on_guild_journal)
	router.on(Packet.GUILD_DORMANT, _on_guild_dormant)
	router.on(Packet.GUILD_NEW_EMBLEM, _on_new_emblem)


func _on_guild_config(message: Dictionary) -> void:
	config = message.get("config", { })
	changed.emit()


## The whole record, which every change re-sends. It prints the founding line the first time, then each notice
## line, then the tag's expiry while it is near enough to be worth saying (guild.md 7, in that order).
func _on_guild_data(message: Dictionary) -> void:
	guild = message.get("guild", { })
	if has_guild():
		for line: Variant in (guild.get("notices", []) as Array):
			if not str(line).is_empty():
				_log(NOTICE_LINE % str(line))
		_warn_about_the_tag()
	show_own_tag()
	changed.emit()


## The guild name that belongs under the local character's own name: its own, while the Guild Tag is live.
func get_tag_name() -> String:
	return get_guild_name() if bool(guild.get("tag_live", false)) else ""


## The guild name that belongs beside it: the guild's own emblem, while the tag is live and it wears one.
func get_tag_emblem() -> Dictionary:
	if not bool(guild.get("tag_live", false)):
		return { }
	return {
		"background": int(guild.get("background", 0)),
		"background_color": int(guild.get("background_color", 0)),
		"mark": int(guild.get("mark", 0)),
		"mark_color": int(guild.get("mark_color", 0)),
	}


## The guild's name and emblem under the local character's own name, which a live Guild Tag is what puts there
## (guild.md 9). The others' tags come with them, from the server. Everything that redraws the own tag comes
## through here, since a caller rebuilding the lines on its own drops the guild line.
func show_own_tag() -> void:
	if field.player_tag == null:
		return
	field.player_tag.lines = NameTag.character_lines(field.player_stats.character_name, get_tag_name())
	field.player_tag.emblem = get_tag_emblem()


func _on_guild_result(message: Dictionary) -> void:
	var result: int = int(message["result"])
	hud.show_notice(RESULTS.get(result, UNKNOWN_RESULT))


## One guild event, each with its own line.
func _on_guild_notice(message: Dictionary) -> void:
	var who: String = str(message.get("name", ""))
	var count: int = int(message.get("count", 0))
	match int(message["notice"]):
		GuildPackets.NOTICE_FOUNDED:
			_log(FOUNDED % who)
		GuildPackets.NOTICE_YOU_JOINED:
			_log(JOINED_GUILD % who)
		GuildPackets.NOTICE_JOINED:
			_log(JOINED % who)
		GuildPackets.NOTICE_LEFT:
			_log(LEFT % who)
		GuildPackets.NOTICE_EXPELLED:
			_log(EXPELLED % who)
		GuildPackets.NOTICE_MASTER_CHANGED:
			_log(NEW_MASTER % who)
		GuildPackets.NOTICE_DISBANDED:
			_log(DISSOLVED)
		GuildPackets.NOTICE_CAPACITY:
			_log(CAPACITY_RAISED % count)
		GuildPackets.NOTICE_EMBLEM:
			_log(EMBLEM_CHANGED % who)
		GuildPackets.NOTICE_TAG_ON:
			_log(TAG_ON)
		GuildPackets.NOTICE_TAG_OFF:
			_log(TAG_OFF)
		GuildPackets.NOTICE_INVITE_SENT:
			_log(INVITE_SENT % who)
		GuildPackets.NOTICE_INVITE_DECLINED:
			_log(INVITE_DECLINED % who)
		GuildPackets.NOTICE_RANK_CHANGED:
			_log(RANK_CHANGED % [who, get_rank_name(count)])


## An invitation: the fade notice first, whose OK opens the invitation contract itself (the live pair, 2026-12-09
## 21:11). Guild Alerts off answers nothing, as the other requests do.
func _on_guild_invite(message: Dictionary) -> void:
	var guild_id: int = int(message["guild_id"])
	var guild_name: String = str(message["name"])
	if not GameOptions.get_options().is_on(GameOptions.GUILD_INVITE):
		send(GuildPackets.guild_reply(guild_id, false))
		return
	var notice: RequestNotice = hud.show_request_notice(
		INVITE_FROM, INVITE_TO_JOIN % [str(message["inviter"]), guild_name], RequestNotice.PARTY_ICON
	)
	notice.answered.connect(
		func(accepted: bool) -> void:
			if not accepted:
				send(GuildPackets.guild_reply(guild_id, false))
				return
			contract = {
				"kind": GuildPackets.CONTRACT_INVITE, "name": guild_name, "fee": 0, "guild_id": guild_id
			}
			_show_contract()
			changed.emit(),
	)


## The contract the server wants sealed, which its own window draws (guild.md 19). The three emblem kinds are
## confirmed in the emblem boxes themselves, not on a scroll.
func _on_guild_contract(message: Dictionary) -> void:
	contract = message
	_show_contract()
	changed.emit()


## Opens whatever the contract's kind is shown in: the builder for a picked emblem, a box for the other two
## emblem kinds, and the contract's own scroll for the rest (guild.md 19).
func _show_contract() -> void:
	var kind: int = int(contract.get("kind", -1))
	if kind == GuildPackets.CONTRACT_EMBLEM:
		_show_emblem_builder()
		return
	if kind == GuildPackets.CONTRACT_EMBLEM_CLEAR or kind == GuildPackets.CONTRACT_EMBLEM_RANDOM:
		_ask_emblem_box(kind)
		return
	if not GuildContractWindow.PICTURES.has(kind):
		return
	var window: GuildContractWindow = GuildContractWindow.create(contract)
	window.answered.connect(
		func(accepted: bool, guild_name: String) -> void:
			if not accepted:
				close_contract()
				return
			accept_contract({ "name": guild_name } if not guild_name.is_empty() else { }),
	)
	hud.show_dialog(window)


## The emblem builder, whose Accept asks for the fee itself and then seals the contract with the four numbers.
func _show_emblem_builder() -> void:
	var window: GuildEmblemWindow = GuildEmblemWindow.create(contract)
	window.guild_client = self
	window.picked.connect(
		func(emblem: Dictionary) -> void:
			accept_contract(emblem),
	)
	window.declined.connect(close_contract)
	hud.show_dialog(window)


## The box behind the other two emblem kinds: deleting one, or rolling one.
func _ask_emblem_box(kind: int) -> void:
	var fee: int = int(contract.get("fee", 0))
	var money: String = TextFormat.group_digits(fee)
	var wears_one: bool = has_guild() and int(guild.get("mark", 0)) != 0
	var ask: String = ""
	if kind == GuildPackets.CONTRACT_EMBLEM_CLEAR:
		ask = ASK_EMBLEM_CLEAR % money if fee > 0 else ASK_EMBLEM_CLEAR_FREE
	else:
		ask = (ASK_EMBLEM_RANDOM_AGAIN if wears_one else ASK_EMBLEM_RANDOM) % money
	hud.ask_yes_no(ask, accept_contract, close_contract)


## A rolled emblem beside the one it replaces (guild.md 22): the window stands on its own, and closing it is
## acknowledged whatever was done in it.
func _on_new_emblem(message: Dictionary) -> void:
	var lines := PackedStringArray(message.get("message", []))
	if lines.is_empty():
		lines = PackedStringArray([GuildEmblemCompareWindow.CREATED])
	var window: GuildEmblemCompareWindow = GuildEmblemCompareWindow.create(
		lines, message.get("before", { }), message.get("after", { })
	)
	window.closed.connect(
		func() -> void:
			request(GuildPackets.ACKNOWLEDGE),
	)
	hud.show_dialog(window)


func _on_guild_journal(message: Dictionary) -> void:
	journal_arrived.emit(message.get("rows", []), int(message.get("cursor", 0)))


func _on_guild_dormant(message: Dictionary) -> void:
	_log(DORMANT_WARNING % [TextFormat.date(int(message["at"])), int(message["level"])])


## Says when the Guild Tag runs out, while it is inside the window the server set (guild.md 7).
func _warn_about_the_tag() -> void:
	if not bool(guild.get("tag_live", false)):
		return
	var expires: int = int(guild.get("tag_expires", 0))
	var warning_days: int = int(config.get("tag_warning_days", 0))
	var left: int = expires - int(Time.get_unix_time_from_system())
	if warning_days > 0 and left <= warning_days * Guilds.DAY_SECONDS:
		_log(TAG_EXPIRES % TextFormat.date(expires))


## Asks to invite [param name_text] after the client's own checks, which never reach the server (guild.md 15).
func invite(name_text: String) -> void:
	name_text = name_text.strip_edges()
	if not WhisperClient.is_valid_name(name_text):
		hud.show_notice(INVALID_NAME)
	elif name_text.nocasecmp_to(field.player_stats.character_name) == 0:
		hud.show_notice(INVITE_SELF)
	else:
		request(GuildPackets.INVITE, { "name": name_text })


## Throws [param character_id] out, refusing a character who is not a member here.
func expel(character_id: int) -> void:
	if find_member(character_id).is_empty():
		hud.show_notice(NOT_IN_YOUR_GUILD)
		return
	request(GuildPackets.EXPEL, { "character_id": character_id })


## Leaves the guild, which the Master may not do (SP 6191).
func leave() -> void:
	if is_master():
		hud.show_notice(MASTER_CANNOT_LEAVE)
		return
	request(GuildPackets.LEAVE)


## Moves [param character_id] a rank up or down ([constant GuildPackets.PROMOTE] / [constant
## GuildPackets.DEMOTE]): the client sends the step, never a rank number.
func change_rank(character_id: int, step: int) -> void:
	request(GuildPackets.CHANGE_RANK, { "character_id": character_id, "step": step })


func transfer_master(character_id: int) -> void:
	request(GuildPackets.TRANSFER_MASTER, { "character_id": character_id })


## Saves the three notice lines and the description, which the window takes together.
func save_notice(notices: PackedStringArray, description: String) -> void:
	request(GuildPackets.SAVE_NOTICE, { "notices": notices, "description": description })


## Saves the five rank names and their permission masks, which the grid takes together.
func save_ranks(rank_names: PackedStringArray, rank_masks: PackedInt32Array) -> void:
	request(GuildPackets.SAVE_RANKS, { "rank_names": rank_names, "rank_masks": rank_masks })


## Asks for the page of the journal before [param cursor] (0: the newest).
func ask_journal(cursor: int = 0) -> void:
	request(GuildPackets.ASK_JOURNAL, { "cursor": cursor })


## Seals the open contract, with whatever its own window took (a typed name, the four emblem fields).
func accept_contract(extra: Dictionary = { }) -> void:
	var kind: int = int(contract.get("kind", -1))
	var guild_id: int = int(contract.get("guild_id", 0))
	contract = { }
	match kind:
		GuildPackets.CONTRACT_INVITE:
			send(GuildPackets.guild_reply(guild_id, true))
		GuildPackets.CONTRACT_FOUND:
			request(GuildPackets.CREATE, extra)
		GuildPackets.CONTRACT_DISBAND:
			request(GuildPackets.DISBAND)
		GuildPackets.CONTRACT_EXPAND:
			request(GuildPackets.EXPAND)
		GuildPackets.CONTRACT_MASTER:
			request(GuildPackets.ACCEPT_MASTER)
		GuildPackets.CONTRACT_EMBLEM:
			request(GuildPackets.SET_EMBLEM, extra)
		GuildPackets.CONTRACT_EMBLEM_CLEAR:
			request(GuildPackets.CLEAR_EMBLEM)
		GuildPackets.CONTRACT_EMBLEM_RANDOM:
			request(GuildPackets.RANDOM_EMBLEM)
		GuildPackets.CONTRACT_TAG:
			request(GuildPackets.BUY_TAG)
	changed.emit()


## Closes the contract without sealing it, which is itself a request so the server lets the player go (guild.md
## 20). An invitation is answered instead, since it is the other side's contract.
func close_contract() -> void:
	var kind: int = int(contract.get("kind", -1))
	var guild_id: int = int(contract.get("guild_id", 0))
	contract = { }
	if kind == GuildPackets.CONTRACT_INVITE:
		send(GuildPackets.guild_reply(guild_id, false))
	elif kind >= 0:
		request(GuildPackets.CLOSE_CONTRACT, { "kind": kind })
	changed.emit()


## Sends a guild chat line to every member online, wherever they are (guild.md 6: the target is the guild's own).
func send_chat(text: String) -> void:
	if not has_guild():
		return
	var recipients: Array = []
	for member: Dictionary in get_members():
		if int(member.get("channel", Guilds.OFFLINE)) != Guilds.OFFLINE:
			recipients.append(int(member["character_id"]))
	send(ChatPackets.group_chat(ChatPackets.GROUP_GUILD, recipients, text))


func request(action: int, extra: Dictionary = { }) -> void:
	send(GuildPackets.guild_request(action, extra))


## A guild line in the chat log, which is the guild's own system channel (guild.md 7).
func _log(text: String) -> void:
	hud.chat_log.add_line(text, ChatLog.SYSTEM_VARIANT + ChatType.GUILD)
