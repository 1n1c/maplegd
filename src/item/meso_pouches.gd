## Meso pouches' shared rule (Use 2028xxx): which items are pouches and how many mesos each holds. CW's item data
## carries no amount at all - its server hands the mesos over - so the clone knows the two whose own name and
## description give the number.
## [br]The Mysterious Meso Pouch (2028000) names none ("How many Mesos are in this pouch, anyway?"), and neither
## Nexon's notes nor the community databases give one for Classic World, so it stays out rather than being guessed
## at: an amount invented here would be indistinguishable from a read one.
class_name MesoPouches
extends RefCounted

## Pouch item id → the mesos it holds.
const AMOUNTS: Dictionary[int, int] = {
	2028001: 10_000,
	2028002: 50_000,
}


## How many mesos [param item_id] holds, 0 for an item that is no pouch the clone knows.
static func get_amount(item_id: int) -> int:
	return AMOUNTS.get(item_id, 0)
