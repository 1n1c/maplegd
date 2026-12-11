## One guild on the server (decomp/spec/guild.md 17 and 18, which is the shape the clone's own packet needs too):
## its name and emblem, the Guild Master, the capacity, three notice lines and a description, the five rank names
## and authority masks, the Guild Tag's expiry, and its members with their rank. The registry that holds every
## guild of a world, saves it and broadcasts it is [ServerGuilds].
class_name ServerGuild
extends RefCounted

## How much history a guild keeps (M: live pages further back than the clone has reason to, and the record is
## saved as one value).
const JOURNAL_LIMIT: int = 200

var id: int = 0
var name: String = ""
## The Guild Master's character id (guild.md 17: the info panel resolves it through the member list).
var master_id: int = 0
var capacity: int = Guilds.CAPACITY_MIN
## The emblem: a background and a mark, each with its color (guild.md 17, record +24..+30). 0 for none.
var background: int = 0
var background_color: int = 0
var mark: int = 0
var mark_color: int = 0
## The three notice lines the window draws as "Notice %d", and the description below them.
var notices: PackedStringArray = PackedStringArray(["", "", ""])
var description: String = ""
## When the guild was founded, and when its Guild Tag runs out (Unix seconds; 0 for no tag).
var founded: int = 0
var tag_expires: int = 0
## Whether the tag is live, which is what decides the expiry is shown at all (guild.md 17: a guild with no tag
## sends an expiry the client never draws).
var tag_live: bool = false
## The days the guild has stood that its history has already marked, so a milestone is written once.
var marked_days: int = 0
## Whether the guild has fallen quiet, which it never comes back from: its name was turned into a random one.
var dormant: bool = false
## Rank 1-5's names and authority masks; an empty name means the client falls back to the default.
var rank_names: PackedStringArray = PackedStringArray(["", "", "", "", ""])
var rank_masks: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## Character id → {"name", "job", "level", "rank", "channel", "joined", "seen"}: each member, online or not, so
## the roster draws without them ([method set_member] refreshes the snapshot). "seen" is when they were last here,
## which is what decides a guild has fallen quiet.
var members: Dictionary[int, Dictionary] = { }
## The guild's own history, newest first: {"id", "kind", "name", "count", "subject", "party", "at"} rows the
## journal window draws, as guild.md 21 lays them out — "name" is the member the line is about, "subject" the
## boss or party quest of the two lines that have one, and "party" their party. Kept to
## [constant JOURNAL_LIMIT] rows, since the record travels whole.
var journal: Array[Dictionary] = []
## The id the next line is written with: the journal's own order, which is also the cursor a page asks from.
var last_entry: int = 0


func _init(guild_id: int = 0, guild_name: String = "") -> void:
	id = guild_id
	name = guild_name
	for rank: int in Guilds.RANKS:
		rank_names[rank] = Guilds.get_default_rank_name(rank + 1)
		rank_masks[rank] = Guilds.get_default_mask(rank + 1)


## Takes [param character]'s name, job and level into the roster, keeping the rank it already had (a new member
## joins at [constant Guilds.JOIN_RANK]). [param channel] is [constant Guilds.OFFLINE] for a member who is away.
func set_member(character: ServerCharacter, channel: int, rank: int = 0, joined: int = 0) -> void:
	var held: Dictionary = members.get(character.id, { })
	var here: bool = channel != Guilds.OFFLINE
	members[character.id] = {
		"name": character.stats.character_name,
		"job": character.stats.job,
		"level": character.stats.level,
		"rank": rank if rank > 0 else int(held.get("rank", Guilds.JOIN_RANK)),
		"channel": channel,
		"joined": joined if joined > 0 else int(held.get("joined", 0)),
		"seen": int(GameServer.get_unix_time()) if here else int(held.get("seen", 0)),
	}


## Puts [param character_id] at rank [param rank] (1-5), leaving the rest of their record as it was.
func set_member_rank(character_id: int, rank: int) -> void:
	if members.has(character_id):
		members[character_id]["rank"] = clampi(rank, Guilds.MASTER_RANK, Guilds.RANKS)


func remove_member(character_id: int) -> void:
	members.erase(character_id)


func has_member(character_id: int) -> bool:
	return members.has(character_id)


func is_full() -> bool:
	return members.size() >= capacity


func is_online(character_id: int) -> bool:
	return int(members.get(character_id, { }).get("channel", Guilds.OFFLINE)) != Guilds.OFFLINE


## [param character_id]'s rank (1-5), or 0 for someone who is not a member.
func get_rank(character_id: int) -> int:
	return int(members.get(character_id, { }).get("rank", 0))


## [param character_id]'s authority mask, which the Guild Master always holds in full.
func get_mask(character_id: int) -> int:
	var rank: int = get_rank(character_id)
	if rank == Guilds.MASTER_RANK:
		return Guilds.ALL_PERMISSIONS
	return rank_masks[rank - 1] if rank > 0 else 0


## Whether [param character_id] may do [param permission].
func can(character_id: int, permission: int) -> bool:
	return Guilds.can(get_mask(character_id), permission, get_rank(character_id))


## The member ids in the order the roster draws them: online members first, then by rank, then by name, ignoring
## case (guild.md 17a; the RE read the three keys off the comparison inlined into the sort's leaves, so offline
## members sink to the bottom and the Master leads the online ones).
func get_listed_ids() -> Array[int]:
	var listed: Array[int] = []
	listed.assign(members.keys())
	listed.sort_custom(_before)
	return listed


## The four emblem numbers on their own, for the name tags that draw the emblem beside the guild's name.
func get_emblem() -> Dictionary:
	return {
		"background": background,
		"background_color": background_color,
		"mark": mark,
		"mark_color": mark_color,
	}


## The guild as the client's record: everything above, with its members in roster order.
func describe() -> Dictionary:
	var listed: Array = []
	for character_id: int in get_listed_ids():
		var listing: Dictionary = members[character_id].duplicate()
		listing["character_id"] = character_id
		listed.append(listing)
	return {
		"guild_id": id,
		"name": name,
		"master_id": master_id,
		"capacity": capacity,
		"background": background,
		"background_color": background_color,
		"mark": mark,
		"mark_color": mark_color,
		"notices": Array(notices),
		"description": description,
		"founded": founded,
		"tag_expires": tag_expires,
		"tag_live": tag_live,
		"dormant": dormant,
		"rank_names": Array(rank_names),
		"rank_masks": Array(rank_masks),
		"members": listed,
	}


## A page of the guild's history, newest first: at most [param count] rows before entry [param before] (0: the
## newest page). The window groups the rows under their own dates, and asks the next page by the last id it got.
func get_journal_page(before: int, count: int) -> Array[Dictionary]:
	var page: Array[Dictionary] = []
	for row: Dictionary in journal:
		if before > 0 and int(row["id"]) >= before:
			continue
		page.append(row)
		if page.size() >= count:
			break
	return page


## Writes a line into the guild's history: [param member] is the member it is about, [param count] the number the
## line carries (a capacity, a day count, a number of times) and, for a member who left, 1 when they were thrown
## out rather than leaving (guild.md 21: that one kind reads the same field as a reason). [param subject] and
## [param party] are the boss or party quest and the party that took it, which only those two kinds carry.
func record(kind: int, member: String, count: int = 0, subject: String = "", party: String = "") -> void:
	last_entry += 1
	journal.push_front(
		{
			"id": last_entry,
			"kind": kind,
			"name": member,
			"count": count,
			"subject": subject,
			"party": party,
			"at": int(GameServer.get_unix_time()),
		}
	)
	if journal.size() > JOURNAL_LIMIT:
		journal.resize(JOURNAL_LIMIT)


## The guild as the store keeps it.
func to_data() -> Dictionary:
	var data: Dictionary = describe()
	data["members"] = members.duplicate(true)
	data["journal"] = journal.duplicate(true)
	data["last_entry"] = last_entry
	data["marked_days"] = marked_days
	return data


## The guild [param data] holds, as [method to_data] wrote it.
static func from_data(data: Dictionary) -> ServerGuild:
	var guild := ServerGuild.new(int(data.get("guild_id", 0)), str(data.get("name", "")))
	guild.master_id = int(data.get("master_id", 0))
	guild.capacity = int(data.get("capacity", Guilds.CAPACITY_MIN))
	guild.background = int(data.get("background", 0))
	guild.background_color = int(data.get("background_color", 0))
	guild.mark = int(data.get("mark", 0))
	guild.mark_color = int(data.get("mark_color", 0))
	guild.description = str(data.get("description", ""))
	guild.founded = int(data.get("founded", 0))
	guild.tag_expires = int(data.get("tag_expires", 0))
	guild.tag_live = bool(data.get("tag_live", false))
	guild.marked_days = int(data.get("marked_days", 0))
	guild.last_entry = int(data.get("last_entry", 0))
	guild.dormant = bool(data.get("dormant", false))
	var lines: Array = data.get("notices", [])
	for line: int in mini(lines.size(), Guilds.NOTICE_LINES):
		guild.notices[line] = str(lines[line])
	var names: Array = data.get("rank_names", [])
	var masks: Array = data.get("rank_masks", [])
	for rank: int in Guilds.RANKS:
		if rank < names.size():
			guild.rank_names[rank] = str(names[rank])
		if rank < masks.size():
			guild.rank_masks[rank] = int(masks[rank])
	for row: Variant in (data.get("journal", []) as Array):
		guild.journal.append(row as Dictionary)
	# Every member is away until a session says otherwise, since the store keeps no channel.
	for key: Variant in (data.get("members", { }) as Dictionary):
		var held: Dictionary = (data["members"][key] as Dictionary).duplicate()
		held["channel"] = Guilds.OFFLINE
		guild.members[int(key)] = held
	return guild


## Whether member [param left] draws above member [param right].
func _before(left: int, right: int) -> bool:
	var online: bool = is_online(left)
	if online != is_online(right):
		return online
	var left_rank: int = get_rank(left)
	var right_rank: int = get_rank(right)
	if left_rank != right_rank:
		return left_rank < right_rank
	var left_name: String = str(members[left].get("name", ""))
	var right_name: String = str(members[right].get("name", ""))
	# Plain case-insensitive order, as the client's own comparison takes it (the CRT's _stricmp), not natural order.
	return left_name.nocasecmp_to(right_name) < 0
