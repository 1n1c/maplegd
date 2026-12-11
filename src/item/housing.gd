## Player houses' shared rules and wire codes (decomp/spec/housing.md): the access modes, the furniture categories
## with a new house's limits and the registrar's expansions, the neighbor lists, the furniture kinds, the requests,
## events and result codes of [constant Packet.HOUSING] / [constant Packet.HOUSING_EVENT], and the placement rules the
## client's editor and the server share. The houses themselves live on the server ([ServerHousing]).
class_name Housing
extends RefCounted

const ACCESS_LOCKED: int = 0
const ACCESS_PASSWORD: int = 1
const ACCESS_OPEN: int = 2
## The house's PET BEHAVIOR (Home Management): pets follow their owners, or roam the house freely.
const PET_DEFAULT: int = 0
const PET_ROAM: int = 1
## The furniture categories (0 decor 300xxxx, 1 storage 302xxxx, 2 training 304xxxx, 3 crafting 303xxxx): a new
## house's limits (live: 14 decor, no functional slots), raised by the registrar's expansions ([constant EXPANSIONS]),
## at most 120 pieces in all.
const CATEGORY_DECOR: int = 0
const CATEGORY_STORAGE: int = 1
const CATEGORY_TRAINING: int = 2
const CATEGORY_CRAFTING: int = 3
const START_LIMITS: Array[int] = [14, 0, 0, 0]
## Per category: each step's added slots, the most, the mesos and the citizenship grade the first step needs
## ("grade_step" more each further step, never past the top grade). Live: decor 16 needs Helpful Stranger (3),
## storage 1 for 10,000 (its most, per meowdb), training 1 needs Recognized Guest (4), crafting 1 for 50,000; the
## rest assumed. Classic World v3.0 raised the decor most from 30 to 50 and gave the steps a price and grade table
## of their own, which is the registrar's server-side text and has not been read off live: the steps past 30 keep
## the ladder below, so they ask the top grade and nothing (roadmap P6-04).
const EXPANSIONS: Array[Dictionary] = [
	{ "step": 2, "max": 50, "mesos": 0, "grade": 3, "grade_step": 1 },
	{ "step": 1, "max": 1, "mesos": 10000, "grade": 0, "grade_step": 0 },
	{ "step": 1, "max": 1, "mesos": 0, "grade": 4, "grade_step": 0 },
	{ "step": 1, "max": 6, "mesos": 50000, "grade": 0, "grade_step": 0 },
]
## The house's notice: the owner types it in Home Management and the mailbox's balloon shows it to everyone who
## passes. "HomeManagement/mledit:notice" states the same 60 over maxRow 3, with blockNewLine, so the breaks are
## the balloon's to make and never the typist's; what the client acts on is [method notice_is_valid] on Confirm.
const NOTICE_MAX: int = 60


## Whether [param notice] may be saved: live checks it on Confirm, before the packet is built, and refuses the
## save outright rather than cutting it - up to [constant NOTICE_MAX] characters, and nothing below 0x20, which
## is the same rule the box's own blockNewLine enforces while typing. The banned-word list live runs beside this
## is out of the clone's scope, as the chat filter is.
static func notice_is_valid(notice: String) -> bool:
	if notice.length() > NOTICE_MAX:
		return false
	for index: int in notice.length():
		if notice.unicode_at(index) < 0x20:
			return false
	return true
const LIST_RANDOM: int = 0
const LIST_SOCIAL: int = 1
const LIST_SEARCH: int = 2
const FURNITURE_SEAT: int = 2
const FURNITURE_TOGGLE: int = 3
## Requests ([constant Packet.HOUSING] "action").
const VISIT: int = 1
const NEIGHBORS: int = 2
const LIKE: int = 3
const MANAGE_SAVE: int = 4
const KICK_ALL: int = 5
const DECORATION_SAVE: int = 6
const EDIT_MODE: int = 7
const USE_FURNITURE: int = 8
const RESET_FURNITURE: int = 9
const EXPAND: int = 10
## Events ([constant Packet.HOUSING_EVENT] "action").
const EVENT_RESULT: int = 1
const EVENT_HOUSE_INFO: int = 2
const EVENT_NEIGHBOR_LIST: int = 3
const EVENT_SHOW_NEIGHBORS: int = 4
const EVENT_SHOW_MANAGEMENT: int = 5
const EVENT_LAYOUT: int = 6
const EVENT_EDIT_STATE: int = 7
const EVENT_FURNITURE_STATE: int = 8
## The town of the account's house (0 without one), on every map entry and after a purchase or relinquishing.
const EVENT_HOME_TOWN: int = 9
## Result codes (housing.md "Results").
const RESULT_OK: int = 0
const RESULT_NOT_ACCEPTING: int = 2
const RESULT_CANNOT_ENTER: int = 3
const RESULT_DEAD: int = 4
const RESULT_FULL: int = 5
const RESULT_NO_HOUSE: int = 6
const RESULT_REMOVE_ITEMS: int = 13
const RESULT_OWN_HOUSE_LIKE: int = 16
const RESULT_LIKED_TODAY: int = 17
const RESULT_HOUSE_GONE: int = 18
const RESULT_ONLY_OWN_HOUSE: int = 20
const RESULT_BAD_NAME: int = 21
const RESULT_BAD_PASSWORD: int = 22
const RESULT_NOT_YOUR_CHARACTER: int = 23
const RESULT_KICKED: int = 24
const RESULT_DECORATE_OWN: int = 25
const RESULT_NOT_PLACEABLE: int = 26
const RESULT_OUTSIDE_AREA: int = 27
const RESULT_CATEGORY_FULL: int = 28
const RESULT_NOT_ON_FLOOR: int = 29
const RESULT_NOT_ENOUGH_ITEMS: int = 30
const RESULT_TOO_MANY: int = 31
const RESULT_SAVED: int = 100


## The category of furniture item [param item_id] (−1 when it can't be placed: chairs 301 / 399 and others).
static func get_category(item_id: int) -> int:
	@warning_ignore("integer_division")
	match item_id / 10000:
		300:
			return CATEGORY_DECOR
		302:
			return CATEGORY_STORAGE
		303:
			return CATEGORY_CRAFTING
		304:
			return CATEGORY_TRAINING
	return -1


static func get_limits(house: Dictionary) -> Array:
	var limits: Array = house.get("limits", START_LIMITS)
	return limits if limits.size() == START_LIMITS.size() else START_LIMITS.duplicate()


## Whether [param item] placed with its feet at [param at] lies inside one of the map's housing grid rects.
static func is_inside_grid(data: MapData, item: ItemData, at: Vector2i) -> bool:
	var housing: Dictionary = data.info.properties.get("housing", { }) if data != null and data.info != null else { }
	var width: int = int(item.info.get("width", 0))
	var height: int = int(item.info.get("height", 0))
	@warning_ignore("integer_division")
	var rect := Rect2i(at.x - width / 2, at.y - height, width, height)
	for grid: Variant in (housing.get("grid", { }) as Dictionary).values():
		var lt: Vector2i = (grid as Dictionary).get("lt", Vector2i.ZERO)
		var rb: Vector2i = (grid as Dictionary).get("rb", Vector2i.ZERO)
		if Rect2i(lt, rb - lt).encloses(rect):
			return true
	return false


## The town whose house [param portal] leads into (its "individual/housingTownID": Henesys 1, Kerning 2), or 0.
static func get_portal_town(portal: PortalData) -> int:
	var individual: Variant = portal.properties.get("individual")
	return int((individual as Dictionary).get("housingTownID", 0)) if individual is Dictionary else 0
