## The dead ends of Down and Down (script PQ_03_randomPortal): [A] a hollow that was not the way down leaves the
## character in a room of its own, and its portal puts them back at the start to try another one.
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	warp(run.get_map(1), RoadHomePartyQuest.START_SPOT)


static func get_teleports(from_map: int) -> Array[int]:
	return [RoadHomePartyQuest.STAGE_MAPS[0]] if from_map == RoadHomePartyQuest.STAGE_MAPS[0] else []
