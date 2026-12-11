## Inky, the Guild Emblem Artist beside Mariel in the Harbor Registry Office (map 10000004, CW v3.0): the guild's
## emblem, picked part by part, rolled at random, or taken off again. Each is a box he opens rather than a
## question he asks, since the server owns the fee and the parts (guild.md 19), and the request that seals one
## is refused there with its own code.
##
## His greeting is his own ([code]String/Npc.img/114[/code]); Mariel names him in quest 80031 as the one who
## "handles everything related to guild emblems". The menu has no known text, since CW's script is server-side.
extends NpcScript

const GREETING: String = (
	"Looking to get a guild mark made? You've come to the right place. Best artist in Lith Harbor, whether you "
	+ "believe it or not."
)
## What he offers a guild member. A rolled emblem is the only way to the parts the spinners hold back, which is
## why it is worth less than picking one.
const MENU: String = (
	"#L0#I would like to design our emblem.#l\r\n#L1#Surprise us with one.#l\r\n#L2#Take our emblem off.#l"
)
const DESIGN: int = 0
const ROLL: int = 1
const CLEAR: int = 2


func talk() -> void:
	var guilds: ServerGuilds = server.world.guilds if server.world != null else null
	if guilds == null:
		return
	var guild: ServerGuild = guilds.find_guild_of(get_character().id)
	if guild == null:
		# Only a guild has an emblem, so there is nothing to offer someone without one.
		await say(GREETING)
		return
	var choice: int = await ask_menu(todo("%s\r\n\r\n%s" % [GREETING, MENU]))
	match choice:
		DESIGN:
			guilds.offer_emblem(session, guild)
		ROLL:
			guilds.offer_emblem_random(session, guild)
		CLEAR:
			guilds.offer_emblem_clear(session, guild)
