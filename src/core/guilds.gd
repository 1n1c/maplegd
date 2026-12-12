## Guilds' shared wire values (decomp/spec/guild.md): the five ranks and their authority bits, a member's channel
## while offline, the notice and description limits, the capacity bounds and the emblem's catalogue. The guilds
## themselves live on the server ([ServerGuilds], [ServerGuild]).
class_name Guilds
extends RefCounted

## A member's channel while offline, as parties count it ([constant Parties.OFFLINE]).
const OFFLINE: int = -2
## A day, which the Guild Tag, the dormancy warning and the guild's own milestones are all counted in.
const DAY_SECONDS: int = 86400

## The ranks a guild always has (guild.md 3: five names and five authority masks, the client draws no more).
const RANKS: int = 5
## Rank 1 is the Guild Master (guild.md 4).
const MASTER_RANK: int = 1
## The rank a new member joins at: the last one (M; no source gives the starting rank, and Recruit is its name).
const JOIN_RANK: int = RANKS
## The names the five ranks start with (guild.md 4: the patch notes name these, and they are server data, which
## the configuration record hands the client to use where a guild left a rank's own name empty).
const DEFAULT_RANK_NAMES: Array[String] = ["Master", "Officer", "Veteran", "Member", "Recruit"]
## How long a rank's own name may be (M: no source names a limit; a rank name sits in an 80 px column).
const RANK_NAME_MAX_LENGTH: int = 12

## What a rank may do (guild.md 4: six bits read from the client's permission table, in the order its rows are
## drawn; the bit for each row is [M] in the spec, taken from the labels being consecutive while the table is
## deliberately out of numeric order).
const CAN_INVITE: int = 0x1
const CAN_CHANGE_RANK: int = 0x4
const CAN_EXPEL: int = 0x10
const CAN_NOTICE: int = 0x20
const CAN_EMBLEM: int = 0x8
const CAN_MANAGE: int = 0x2000
## The six bits in the order the management window lists them (Invite, Promote / Demote, Expel, Notice, Emblem,
## Management), which is the order their rows are drawn in, not their numeric order.
const PERMISSION_BITS: Array[int] = [CAN_INVITE, CAN_CHANGE_RANK, CAN_EXPEL, CAN_NOTICE, CAN_EMBLEM, CAN_MANAGE]
## Every bit a rank can hold, for the Master.
const ALL_PERMISSIONS: int = CAN_INVITE | CAN_CHANGE_RANK | CAN_EXPEL | CAN_NOTICE | CAN_EMBLEM | CAN_MANAGE
## The masks the five ranks start with, as a guild founded in live CW holds them (the Guild Management window
## of a new guild, 2026-12-09): the Master and the Officer may do everything, a Veteran invites and moves other
## members' ranks, a Member only invites, and a Recruit does nothing. The Master picks what each rank may do
## from there; the window's rows are in [constant PERMISSION_BITS]' order, which is this table's order too.
const DEFAULT_MASKS: Array[int] = [
	ALL_PERMISSIONS,
	ALL_PERMISSIONS,
	CAN_INVITE | CAN_CHANGE_RANK,
	CAN_INVITE,
	0,
]

## A guild's notice: three lines and a description, each its own string (guild.md 17), capped by the edit boxes
## that send them (guild.md "Client and server", H (WZ): maxlen on edit:notice1..3 and mledit:description).
const NOTICE_LINES: int = 3
const NOTICE_MAX_LENGTH: int = 150
const DESCRIPTION_MAX_LENGTH: int = 150

## How many members a guild holds, and the step the Guild Manager grows it by (the live game, through NiaMeowDB's
## guild guide: a new guild holds 20 and Mariel adds 5 at a time up to 200). The client has no capacity table of
## its own, which the RE confirmed as a checked negative, so these are the server's numbers.
const CAPACITY_MIN: int = 20
const CAPACITY_MAX: int = 200
const CAPACITY_STEP: int = 5

## The emblem's parts (guild.md 10 and the client's own UI/Guild.img/guildEmblem): one background and one mark,
## each in a color. The last background is "no background" and the last mark of Etc is "no mark".
const BACKGROUND_FIRST: int = 1000
const BACKGROUND_LAST: int = 1030
const COLORS: int = 16
## A mark category (the window's Animal, Plant, Pattern, Letter and Other) → the first and last mark id it holds.
## The data calls the last category Etc; the window labels it Other.
const MARK_CATEGORIES: Array[Array] = [
	[2000, 2020],
	[3000, 3006],
	[4000, 4021],
	[5000, 5035],
	[9000, 9026],
]


## The marks a guild can only be given by a random roll, never picked by hand (the live game, through NiaMeowDB's
## guild guide: a heart, the three cats, a rabbit, a rose and a Jolly Roger). The client holds no id for them,
## but the catalogue names every part, and these are the seven whose names say so: 하트 heart, 귀처진 / 귀쫑긋 /
## 귀둥근 고양이 the floppy-, pointy- and round-eared cats, 토끼 rabbit, 장미 rose, 해적 표시 pirate mark. The
## guide names one rabbit while the catalogue holds two (토끼2 is 2009), so the plain one is taken (M).
const RANDOM_ONLY_MARKS: Array[int] = [2017, 2018, 2019, 2020, 3006, 4019, 9023]
## The colors that come only from a random roll, by the same account: plum, white and black. The client names no
## color, so these are read off the swatches themselves — 15 is white and 16 black, and of the two purples 14 is
## the plum one (its red and blue are equal with green below them, where 7 is a blue-violet).
const RANDOM_ONLY_COLORS: Array[int] = [14, 15, 16]
## The color numbers a part can take, which start at 1 as the catalogue's own children do.
const FIRST_COLOR: int = 1


## Whether [param background] is one the catalogue holds.
static func has_background(background: int) -> bool:
	return background >= BACKGROUND_FIRST and background <= BACKGROUND_LAST


## Whether [param color] is one of the sixteen.
static func has_color(color: int) -> bool:
	return color >= FIRST_COLOR and color < FIRST_COLOR + COLORS


## The four numbers an emblem is, as the record keeps them and the packets pass them around.
static func describe_emblem(background: int, background_color: int, mark: int, mark_color: int) -> Dictionary:
	return {
		"background": background,
		"background_color": background_color,
		"mark": mark,
		"mark_color": mark_color,
	}


## Whether an emblem of these four parts may be picked by hand, which the random-only ones may not be.
static func is_emblem_allowed(
	background: int, background_color: int, mark: int, mark_color: int, all_parts: bool = false
) -> bool:
	if not has_background(background) or not has_mark(mark):
		return false
	if not has_color(background_color) or not has_color(mark_color):
		return false
	# With [param all_parts] the seven symbols and three colors live keeps for a random roll may be picked by
	# hand as well, which a server decides and tells the client through the settings it sends.
	if all_parts:
		return true
	if mark in RANDOM_ONLY_MARKS:
		return false
	return not (background_color in RANDOM_ONLY_COLORS or mark_color in RANDOM_ONLY_COLORS)


## Whether [param mask] may do [param permission], which the Guild Master may always do.
static func can(mask: int, permission: int, rank: int = 0) -> bool:
	return rank == MASTER_RANK or mask & permission != 0


## The mask rank [param rank] (1-based) starts with.
static func get_default_mask(rank: int) -> int:
	return DEFAULT_MASKS[clampi(rank - 1, 0, RANKS - 1)]


## The name rank [param rank] (1-based) starts with.
static func get_default_rank_name(rank: int) -> String:
	return DEFAULT_RANK_NAMES[clampi(rank - 1, 0, RANKS - 1)]


## Whether [param mark] is a mark the catalogue holds.
static func has_mark(mark: int) -> bool:
	for category: Array in MARK_CATEGORIES:
		if mark >= int(category[0]) and mark <= int(category[1]):
			return true
	return false
