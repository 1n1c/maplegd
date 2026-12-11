## Guilds' messages (decomp/spec/guild.md 13 and 14): the request actions, the result lines, the contract kinds and
## their builders. CW sends these as one opcode with a subtype byte; the clone keeps its own ops and names the
## subtypes, since the contents and the rules are what matter, not the wire numbers.
## The ops stay in [Packet], the op registry.
class_name GuildPackets
extends PacketBuilder

## A request's "action" (guild.md 13's subtypes, by name).
const CREATE: int = 0
const DISBAND: int = 1
const EXPAND: int = 2
const ACCEPT_MASTER: int = 3
const INVITE: int = 4
const ANSWER_INVITE: int = 5
const LEAVE: int = 6
const EXPEL: int = 7
const CHANGE_RANK: int = 8
const TRANSFER_MASTER: int = 9
const SAVE_RANKS: int = 10
const SAVE_NOTICE: int = 11
const SET_EMBLEM: int = 12
const CLEAR_EMBLEM: int = 13
const RANDOM_EMBLEM: int = 14
const BUY_TAG: int = 15
const ASK_JOURNAL: int = 16
const CLOSE_CONTRACT: int = 17
## Not a decision: the client sends this when the new-emblem window closes, whatever was done in it (guild.md 22).
const ACKNOWLEDGE: int = 18

## A rank change's "step": the client sends a change, never a rank number (guild.md 1).
const PROMOTE: int = -1
const DEMOTE: int = 1

## The contract the server opens (guild.md 19's kinds, kept at the spec's numbers), which the client never
## decides for itself. The invitation is a contract too, but the server opens it by itself through
## [method guild_invite] rather than by kind, as the client's own result 13 does.
const CONTRACT_FOUND: int = 0
const CONTRACT_DISBAND: int = 1
const CONTRACT_EXPAND: int = 2
const CONTRACT_MASTER: int = 3
const CONTRACT_EMBLEM: int = 4
const CONTRACT_EMBLEM_CLEAR: int = 5
const CONTRACT_EMBLEM_RANDOM: int = 6
const CONTRACT_TAG: int = 7
## The invitation, which is a contract of the client's own windows (type 4, guild.md 19) but never a kind the
## server opens by number: the invitation itself carries it ([method guild_invite]).
const CONTRACT_INVITE: int = 8

## A result line's "result" (guild.md 16's error codes, at the numbers the client's own jump table gives them:
## it decrements before the switch, so they start at 1, and the text refusal sits apart at 21. Code 20 has no
## case of its own and falls to the unknown line with 0, which is what [constant RESULT_UNKNOWN] is).
const RESULT_UNKNOWN: int = 0
const RESULT_NO_PERMISSION: int = 1
const RESULT_FULL: int = 2
const RESULT_NOT_ONLINE: int = 3
const RESULT_ALREADY_IN_GUILD: int = 4
const RESULT_LEVEL_TOO_LOW: int = 5
const RESULT_REFUSES_INVITES: int = 6
const RESULT_NAME_IN_USE: int = 7
const RESULT_NAME_NOT_ALLOWED: int = 8
const RESULT_NOT_ENOUGH_MESOS: int = 9
const RESULT_MASTER_ONLY: int = 10
const RESULT_HAS_MEMBERS: int = 11
const RESULT_NOT_FOUND: int = 12
const RESULT_TRY_AGAIN: int = 13
const RESULT_CANNOT_PROCESS: int = 14
const RESULT_EXPIRED: int = 15
const RESULT_NOT_IN_GUILD: int = 16
const RESULT_NOT_THIS_MEMBER: int = 17
const RESULT_RANK_NAME_IN_USE: int = 18
const RESULT_UNDERAGE: int = 19
const RESULT_TEXT_NOT_ALLOWED: int = 21

## A line the guild prints for everyone (guild.md 14), which the clone sends as a notice rather than a string id,
## since the pool's numbers move with every patch.
const NOTICE_FOUNDED: int = 0
const NOTICE_JOINED: int = 1
const NOTICE_LEFT: int = 2
const NOTICE_EXPELLED: int = 3
const NOTICE_MASTER_CHANGED: int = 4
const NOTICE_DISBANDED: int = 5
const NOTICE_CAPACITY: int = 6
const NOTICE_EMBLEM: int = 7
const NOTICE_TAG_ON: int = 8
const NOTICE_TAG_OFF: int = 9
const NOTICE_INVITE_SENT: int = 10
const NOTICE_INVITE_DECLINED: int = 11
## The joiner's own line, which reads differently from the one the rest of the guild gets (SP 6101 against 6091).
const NOTICE_YOU_JOINED: int = 12
## A member's rank changed: the count carries the rank they now hold, which the window names (SP 6094).
const NOTICE_RANK_CHANGED: int = 13


## A line of the guild's own history (guild.md 21, re-read on this build): nine kinds over the texts the client
## formats, each with the member it is about and the number its own text carries. Kind 3 is the one that reads
## its number as a reason instead: 1 for a member thrown out, anything else for one who left.
const JOURNAL_FOUNDED: int = 1
const JOURNAL_JOINED: int = 2
const JOURNAL_GONE: int = 3
const JOURNAL_MASTER: int = 4
const JOURNAL_CAPACITY: int = 5
const JOURNAL_DAYS: int = 6
const JOURNAL_ANNIVERSARY: int = 7
const JOURNAL_BOSS: int = 8
const JOURNAL_PARTY_QUEST: int = 9
## What kind 3 means by its number.
const GONE_LEFT: int = 0
const GONE_EXPELLED: int = 1

## A request from the client ([constant Packet.GUILD_REQUEST]).
static func guild_request(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.GUILD_REQUEST, action, extra)


## An answer to an invitation ([constant Packet.GUILD_REPLY]), kept apart from the requests as a party's is.
static func guild_reply(guild_id: int, accepted: bool) -> Dictionary:
	return { "op": Packet.GUILD_REPLY, "guild_id": guild_id, "accepted": accepted }


## The whole guild record ([method ServerGuild.describe]), which every change re-sends.
static func guild_data(guild: Dictionary) -> Dictionary:
	return { "op": Packet.GUILD_DATA, "guild": guild }


## The player has no guild, so the window shows its empty state.
static func no_guild() -> Dictionary:
	return { "op": Packet.GUILD_DATA, "guild": { } }


## A refusal or an outcome, by its result code.
static func guild_result(result: int, name: String = "") -> Dictionary:
	return { "op": Packet.GUILD_RESULT, "result": result, "name": name }


## A line for the guild's own chat log, by its notice code.
static func guild_notice(notice: int, name: String = "", count: int = 0) -> Dictionary:
	return { "op": Packet.GUILD_NOTICE, "notice": notice, "name": name, "count": count }


## An invitation to [param name]'s guild, which the invitee answers with [method guild_reply].
static func guild_invite(guild_id: int, guild_name: String, inviter: String) -> Dictionary:
	return { "op": Packet.GUILD_INVITE, "guild_id": guild_id, "name": guild_name, "inviter": inviter }


## The contract the server wants sealed: its kind, the guild's name for the heading, the fee it charges and the
## kind's own extras (an expansion's two member counts, the Guild Tag's days; guild.md 19). Closing it without
## sealing is itself a request ([constant CLOSE_CONTRACT]).
static func guild_contract(kind: int, name: String, fee: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.GUILD_CONTRACT, "kind": kind, "name": name, "fee": fee }
	message.merge(extra)
	return message


## A rolled emblem shown beside the one it replaces, with the line the server wants under them (guild.md 22).
static func guild_new_emblem(before: Dictionary, after: Dictionary, message: PackedStringArray) -> Dictionary:
	return { "op": Packet.GUILD_NEW_EMBLEM, "before": before, "after": after, "message": message }


## The guild system's own settings, which the server owns and the client needs before any guild window is useful
## (guild.md 24: the default rank names and masks, the emblem's ranges and the ids a custom pick may not take, how
## long an invitation lives and how early the Guild Tag's expiry is announced).
static func guild_config(config: Dictionary) -> Dictionary:
	return { "op": Packet.GUILD_CONFIG, "config": config }


## A page of the guild's history, newest first (guild.md 21's rows), with the id the next page asks from
## (0: there is no more). Kinds 8 and 9, a boss or a party quest the guild has taken, carry a subject and a
## party of their own; nothing writes them yet, since neither a boss kill nor a party quest counts per guild.
static func guild_journal(rows: Array, cursor: int) -> Dictionary:
	return { "op": Packet.GUILD_JOURNAL, "rows": rows, "cursor": cursor }


## The warning that the guild has gone quiet: when it falls dormant, and the level a member must reach to keep
## it from happening (guild.md 14, result 25).
static func guild_dormant(at: int, level: int) -> Dictionary:
	return { "op": Packet.GUILD_DORMANT, "at": at, "level": level }
