## The server's drop tables: what each mob template drops. Classic World's are server-side and unpublished, so
## [member source] says where the values come from.
class_name DropTableData
extends Resource

## Where the tables come from, and how far to trust them.
@export_multiline var source: String = ""
@export var mobs: Dictionary[int, MobDropsData] = { }
## Items every mob can drop on top of its own rows, bosses and mobs without a table of their own included: what
## live CW hands out for some of its events. Written from docs/roadmap/data/drops/global_drops.tsv, and empty
## outside an event; the reactors and Steal leave them out.
@export var global_items: Array[DropEntryData] = []
## What each reactor template drops when it breaks (its id in [member MobDropsData.mob_id]).
@export var reactors: Dictionary[int, MobDropsData] = { }


## The drops of mob template [param mob_id], or null when it drops nothing.
func get_drops(mob_id: int) -> MobDropsData:
	return mobs.get(mob_id)


## The drops of reactor template [param reactor_id], or null when it drops nothing.
func get_reactor_drops(reactor_id: int) -> MobDropsData:
	return reactors.get(reactor_id)
