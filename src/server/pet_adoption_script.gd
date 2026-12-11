## The adoption intro on a pet's first summon (pets.md "Summoning" 4): Cloy (NPC 219) says SP 417 on one page with
## only OK; nothing comes back.
##
## The client picks the intro by the pet's wonder grade - 1-3 and 4-6 have stories of their own (SP 418, 419) - but
## no pet in Classic World carries `wonderGrade` and the record's override is sent as 0, so this text is the one
## every pet gets and the other two are unreachable.
class_name PetAdoptionScript
extends NpcScript

const NPC: int = 219
const TEXT: String = (
	"You must be the one who adopted my little sweetie! Your magical little friend was but a doll, "
	+ "brought to life by my long research into life magics. It is animated by the Water of Life I poured on it. "
	+ "When the water dries up in about #b#e90 days#k#n, it will turn into a doll once more. But don't worry. Just "
	+ "pour a little #b#eWater of Life#n#k on it, and your friend will be restored to its usual perky self. Don't "
	+ "forget to feed them. You can purchase #b#ePet Food#k#n from many merchants, including Doofus in Henesys. "
	+ "\r\nOh, I forgot to introduce myself. I am a wizard who resides at the very bottom of the World Tree, where "
	+ "I harvest the Water of Life from beneath its bark. If you have further questions, visit my apprentices up "
	+ "above."
)


func talk() -> void:
	await say(TEXT)
