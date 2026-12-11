## Inky, the Guild Emblem Artist beside Mariel in the Harbor Registry Office (map 10000004, CW v3.0). The emblem
## itself is drawn from the client's own catalogue through the contracts he opens, which arrive with the emblem
## work; for now he says his own two lines ([code]String/Npc.img/114[/code]), which is all the client gives of
## him, and Mariel names him in quest 80031 as the one who "handles everything related to guild emblems".
extends NpcScript

const GREETING: String = (
	"Looking to get a guild mark made? You've come to the right place. Best artist in Lith Harbor, whether you "
	+ "believe it or not."
)


func talk() -> void:
	await say(GREETING)
