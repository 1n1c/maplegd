## The Dimlit Path's way out, where Zelya waits at the top (script PQ_03_Stage4_c): it opens once the party has
## gathered its 75 Glowing Dust, which the stage takes, and leads to The Abandoned House.
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	if run.take_dust():
		warp(run.get_map(5))


static func get_teleports(from_map: int) -> Array[int]:
	if from_map != RoadHomePartyQuest.STAGE_MAPS[3]:
		return []
	return [RoadHomePartyQuest.STAGE_MAPS[4]]
