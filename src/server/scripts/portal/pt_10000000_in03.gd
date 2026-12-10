## The door at the east end of Lith Harbour (CW script "pt_10000000_in03", type 7): the way into the Harbor
## Registry Office, to Guild Headquarters' "out00" portal, which leads back here. Classic World v3.0 added the
## map and turned the door visible in the same patch. CW's script is server-side, and quest 80031 "A Summons
## from Guild Headquarters" sends level 25 characters here to see Mariel, so live may well gate it; the clone
## leaves it open to everyone (by choice), the way the Tree Tunnel cave is.
extends PortalScript

const GUILD_HEADQUARTERS: int = 10000004
const ARRIVAL: String = "out00"


func enter() -> void:
	warp(GUILD_HEADQUARTERS, ARRIVAL)


static func get_teleports(_from_map: int) -> Array[int]:
	return [GUILD_HEADQUARTERS]
