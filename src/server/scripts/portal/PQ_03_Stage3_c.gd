## The Tricolor Halls' door (script PQ_03_Stage3_c): [A] it opens once the party has stood on the three right
## stumps ([method RoadHomePartyQuest.check_stumps], watched by the run), and then leads to The Dimlit Path. A
## wrong combination costs nothing, so it may be tried again and again (meowdb's FHPQ guide).
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	if run.cleared.get(3, false):
		warp(run.get_map(4))


static func get_teleports(from_map: int) -> Array[int]:
	if from_map != RoadHomePartyQuest.STAGE_MAPS[2]:
		return []
	return [RoadHomePartyQuest.STAGE_MAPS[3]]
