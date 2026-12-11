## The glowing portal in Zelya's Home (script PQ_03_bonus): it leads to the bonus map, The Hidden Hollow, whose
## monsters the party may hunt until the run's clock runs out (Nexon's December 2026 notes).
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	warp(run.get_side_map(RoadHomePartyQuest.BONUS_MAP))


static func get_teleports(from_map: int) -> Array[int]:
	if from_map != RoadHomePartyQuest.HOUSE_MAP:
		return []
	return [RoadHomePartyQuest.BONUS_MAP]
