## The shortcut by Down and Down's start (script PQ_03_Stage1_s): [A] once somebody has found the way down, it
## carries the rest of the party to the exit instead of making each of them walk a maze.
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	if run.cleared.get(1, false):
		warp(run.get_map(1), RoadHomePartyQuest.CLEAR_SPOT)


static func get_teleports(from_map: int) -> Array[int]:
	return [RoadHomePartyQuest.STAGE_MAPS[0]] if from_map == RoadHomePartyQuest.STAGE_MAPS[0] else []
