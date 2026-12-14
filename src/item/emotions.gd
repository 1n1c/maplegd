## The cash Emotion items' shared rule (decomp/spec/avatar.md 23a; cash 516xxxx): which items are emotions and the
## face slot each one plays. The client works it out with arithmetic rather than a table
## ([code]get_emotion_from_item_q[/code]): the id's last two digits plus [constant SLOT_OFFSET], or plus
## [constant REPEAT_OFFSET] from [constant REPEAT_FIRST] on, which lands in the repeat slots 23-37 that CW ships no
## item for. So 5160000-5160014 are slots 8-22, right after the seven the function keys already cover.
## [br]The item is never used up and nothing is unlocked: holding it is what makes the face available, so losing it
## takes the face with it. Owning is per character, since the client looks for the item in the character's own tabs.
class_name Emotions
extends RefCounted

const FAMILY: int = 516
## Where the client's offset changes (no CW item reaches it).
const REPEAT_FIRST: int = 5160019
const SLOT_OFFSET: int = 8
const REPEAT_OFFSET: int = 4


## Whether [param item_id] is an Emotion item.
static func is_emotion(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 == FAMILY


## The face slot [param item_id] plays, 0 for an item that is no Emotion.
static func get_slot(item_id: int) -> int:
	if not is_emotion(item_id):
		return 0
	return item_id % 100 + (REPEAT_OFFSET if item_id >= REPEAT_FIRST else SLOT_OFFSET)
