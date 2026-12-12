## Inky, the Guild Emblem Artist beside Mariel in the Harbor Registry Office (map 10000004, CW v3.0): the guild's
## emblem, designed part by part, left to him, or taken off again. Each is a box he opens rather than a question
## he asks, since the server owns the fee and the parts (guild.md 19), and the request that seals one is refused
## there with its own code. The emblem he recommends is a roll over the whole catalogue, which is the only way
## to the parts the spinners hold back.
##
## His greeting and his menu are live CW's own, word for word (2026-12-11). The entry that only explains what an
## emblem is has no captured text yet, so it says nothing of its own.
extends NpcScript

const GREETING: String = (
	"Ahoy there! I've inked half the sailors in this harbor, so you're lookin' at the finest artist around. If "
	+ "it's a guild emblem you're after, you came to the right man, matey!"
)
const MENU: String = (
	"#b#L0#What's a guild emblem?#l#k\r\n"
	+ "#b#L1#I want to make a guild emblem of my own design.#l#k\r\n"
	+ "#b#L2#I want the guild emblem you recommend.#l#k\r\n"
	+ "#b#L3#I want to remove our guild emblem.#l#k"
)
const ABOUT_EMBLEMS: int = 0
const DESIGN: int = 1
const RECOMMEND: int = 2
const REMOVE: int = 3


func talk() -> void:
	var guilds: ServerGuilds = server.world.guilds if server.world != null else null
	if guilds == null:
		return
	var choice: int = await ask_menu("%s\r\n\r\n%s" % [GREETING, MENU])
	if choice < 0:
		return
	var guild: ServerGuild = guilds.find_guild_of(get_character().id)
	match choice:
		DESIGN:
			guilds.offer_emblem(session, guild)
		RECOMMEND:
			guilds.offer_emblem_random(session, guild)
		REMOVE:
			guilds.offer_emblem_clear(session, guild)
		_:
			await say(todo("He explains what a guild emblem is."))
