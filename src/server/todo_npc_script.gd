## The stand-in for an NPC script not written yet: it says so (searchable [TODO_NPC_SCRIPT]) and changes nothing.
## Classic World keeps its NPC scripts on the server, so an NPC whose data names one has no lines anywhere in the
## client to copy; until someone records them live, the stand-in at least answers. Without it such an NPC says
## nothing at all, which reads as a broken NPC rather than as a gap.
class_name TodoNpcScript
extends NpcScript

var script_name: String = ""


func talk() -> void:
	await say("[TODO_NPC_SCRIPT] %s" % script_name)
