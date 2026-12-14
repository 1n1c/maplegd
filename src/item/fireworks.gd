## The New Year fireworks (Use 2430073 Small Firework, 2430074 Big Firework): which items set one off and how
## many squibs it throws.
## [br]Nexon's December notes settle everything but the sight of it: both come from the New Year's Celebration
## quest and its shop, last 7 days, and share the 30-second cooldown the item data already carries
## ([code]useCooldown[/code] and [code]useCooldownSharedItemID[/code]). What CW draws around the character is its
## server's business, so nothing in the client or the notes says. The clone throws the weather squibs
## (Map/MapHelper.img/weather/squib, the firework art the client already has for the Fireworks weather item) around
## the character, the big one more of them. The counts and the spread are the clone's own, by the owner's call on
## 2026-12-14, and a live sight of one would be worth more than any of them.
class_name Fireworks
extends RefCounted

const SMALL: int = 2430073
const BIG: int = 2430074
## Item → how many squibs it throws.
const BURSTS: Dictionary[int, int] = { SMALL: 3, BIG: 8 }
## How far from the character a squib can land, and how far above its feet they are centered (px).
const SPREAD := Vector2i(110, 70)
const HEIGHT: int = 60
## The weather art's squib animations, "weather/squib/squib0" to "squib4".
const SQUIB_PATH: String = "weather/squib/squib%d"
const SQUIBS: int = 5


## Whether [param item_id] sets fireworks off.
static func is_firework(item_id: int) -> bool:
	return BURSTS.has(item_id)


## How many squibs [param item_id] throws, 0 for an item that is no firework.
static func get_bursts(item_id: int) -> int:
	return int(BURSTS.get(item_id, 0))
