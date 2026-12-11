## The Moss Firefly in The Faded Threshold, The Road Home's entrance (Nexon's December 2026 notes: "Talk to Moss
## Firefly located in The Faded Threshold to enter the Road Home Party Quest"): the party leader starts a run
## ([method PartyQuests.start_road_home]).
##
## Its lines are CW's own and nothing records them, so a refusal says which check failed and nothing more, rather
## than putting words in the firefly's mouth. The same goes for the quest it asks for: "Light for the Road" is
## quest 10605, whose own script hands out the Glowing Pollen it wants.
extends NpcScript


func talk() -> void:
	var result: PartyQuests.StartResult = server.party_quests.start_road_home(session)
	if result == PartyQuests.StartResult.STARTED:
		return
	await say("[TODO_DIALOG] The Road Home: %s" % PartyQuests.StartResult.keys()[result])
