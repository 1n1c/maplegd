## The Abandoned House's way out (script PQ_03_Stage5_c): open once Darkwood is dead, and it leads to Zelya's
## Home, where she hands over her Magic Box.
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	if run.cleared.get(5, false):
		warp(run.get_side_map(RoadHomePartyQuest.HOUSE_MAP))


static func get_teleports(from_map: int) -> Array[int]:
	if from_map != RoadHomePartyQuest.STAGE_MAPS[4]:
		return []
	return [RoadHomePartyQuest.HOUSE_MAP]
