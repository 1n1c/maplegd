## The second door of the Harbor Registry Office at the east end of Lith Harbour (CW script "pt_10000000_in04",
## type 8, hidden): the way in beside [code]pt_10000000_in03[/code]'s, arriving at Guild Headquarters' "out01"
## portal, which leads back here. Classic World v3.0 added both doors with the map. As with the first one, CW's
## script is server-side and may well gate it on quest 80031; the clone leaves it open to everyone (by choice).
extends PortalScript

const GUILD_HEADQUARTERS: int = 10000004
const ARRIVAL: String = "out01"


func enter() -> void:
	warp(GUILD_HEADQUARTERS, ARRIVAL)


static func get_teleports(_from_map: int) -> Array[int]:
	return [GUILD_HEADQUARTERS]
