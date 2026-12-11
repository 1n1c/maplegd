## Down and Down's way out, beside Zelya (script PQ_03_Stage1_c): the Corrupted Sludge over it goes when the
## stage is cleared, and then it leads to the Crossroads of Corruption.
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	if run.cleared.get(1, false):
		warp(run.get_map(2))


static func get_teleports(from_map: int) -> Array[int]:
	return [RoadHomePartyQuest.STAGE_MAPS[1]] if from_map == RoadHomePartyQuest.STAGE_MAPS[0] else []
