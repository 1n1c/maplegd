## The Road Home's hollows and maze exits (script PQ_03_instancePortal): the three hollows at the top of Down
## and Down drop into their own walled maze in Deep Burrow, and each maze's way out at the bottom comes back.
## [A] Only the run's own hollow comes out beside Zelya at the exit, which clears stage 1; the other two come
## out in their own dead end. Which hollow that is changes every run (meowdb's FHPQ guide).
extends PortalScript


func enter() -> void:
	var run: RoadHomePartyQuest = server.party_quests.get_road_home_run(get_map_id())
	if run == null:
		return
	var burrow: int = run.get_side_map(RoadHomePartyQuest.BURROW_MAP)
	var index: int = RoadHomePartyQuest.get_hollow_index(portal.portal_name)
	if index < 0:
		return
	if get_map_id() == run.get_map(1):
		warp(burrow, RoadHomePartyQuest.BURROW_TOP % index)
		return
	if index == run.hollow:
		run.clear(1)
		warp(run.get_map(1), RoadHomePartyQuest.CLEAR_SPOT)
	else:
		warp(run.get_map(1), RoadHomePartyQuest.DEAD_END % index)


## The maps this carries to: Deep Burrow from stage 1, and stage 1 from Deep Burrow.
static func get_teleports(from_map: int) -> Array[int]:
	if from_map == RoadHomePartyQuest.STAGE_MAPS[0]:
		return [RoadHomePartyQuest.BURROW_MAP]
	if from_map == RoadHomePartyQuest.BURROW_MAP:
		return [RoadHomePartyQuest.STAGE_MAPS[0]]
	return []
