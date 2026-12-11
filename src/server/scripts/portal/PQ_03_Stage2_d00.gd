## One of the Crossroads of Corruption's four doors under Corrupted Sludge (script PQ_03_Stage2_d00): [A] the run's own
## door leads to The Tricolor Halls and clears the stage, and once it is cleared the other three lead on
## too, so the party follows through whichever one it reaches. Which door is the way on changes every run
## (meowdb's FHPQ guide).
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	if run.cleared.get(2, false) or run.door == 0:
		run.clear(2)
		warp(run.get_map(3))


static func get_teleports(from_map: int) -> Array[int]:
	if from_map != RoadHomePartyQuest.STAGE_MAPS[1]:
		return []
	return [RoadHomePartyQuest.STAGE_MAPS[2]]
