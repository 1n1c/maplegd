## Mariel, the Guild Manager of the Harbor Registry Office off Lith Harbour (map 10000004, CW v3.0): founding a
## guild, growing it, taking it over, dissolving it and putting its tag up. Each is a contract she opens rather
## than a question she asks, since the server owns the fee and the client only draws it (guild.md 19), and the
## request that seals one is refused there with its own code: her part is to offer the right one. She offers the
## whole list to everyone, as live does, and whoever has no guild to grow is turned down by the request itself.
##
## Her greeting and her menu are live CW's own, word for word (2026-12-11). The four entries that only explain
## something have no captured text yet, so they say nothing of their own.
extends NpcScript

const GREETING: String = (
	"Good day! Have you met some like-minded companions on your travels? If so, I would recommend registering a "
	+ "#bguild#k together. If you have any questions about guilds, I am happy to help."
)
const MENU: String = (
	"#b#L0#What is a guild?#l#k\r\n"
	+ "#b#L1#How do I create a guild?#l#k\r\n"
	+ "#b#L2#I would like to create a guild now.#l#k\r\n"
	+ "#b#L3#I would like to expand my guild's capacity.#l#k\r\n"
	+ "#b#L4#I would like to take over as Guild Master.#l#k\r\n"
	+ "#b#L5#I would like to disband my guild.#l#k\r\n"
	+ "#b#L6#I would like to display my guild tag.#l#k\r\n"
	+ "#b#L7#Please tell me about the Guild Journal.#l#k\r\n"
	+ "#b#L8#Please tell me about dormant guilds.#l#k"
)
const ABOUT_GUILDS: int = 0
const ABOUT_CREATING: int = 1
const CREATE: int = 2
const EXPAND: int = 3
const TAKE_OVER: int = 4
const DISBAND: int = 5
const TAG: int = 6
const ABOUT_JOURNAL: int = 7
const ABOUT_DORMANT: int = 8


func talk() -> void:
	var guilds: ServerGuilds = server.world.guilds if server.world != null else null
	if guilds == null:
		return
	var choice: int = await ask_menu("%s\r\n\r\n%s" % [GREETING, MENU])
	if choice < 0:
		return
	var guild: ServerGuild = guilds.find_guild_of(get_character().id)
	# Each contract carries its own fee and, for the expansion, the two member counts the window draws.
	match choice:
		CREATE:
			guilds.offer_found(session)
		EXPAND:
			guilds.offer_expand(session, guild)
		TAKE_OVER:
			guilds.offer_master(session)
		DISBAND:
			guilds.offer_disband(session)
		TAG:
			guilds.offer_tag(session, guild)
		_:
			await say(todo("She explains %s." % _get_topic(choice)))


## What the entry that only explains something is about, for the line that stands in for it.
func _get_topic(choice: int) -> String:
	match choice:
		ABOUT_GUILDS:
			return "what a guild is"
		ABOUT_CREATING:
			return "how a guild is created"
		ABOUT_JOURNAL:
			return "the Guild Journal"
		ABOUT_DORMANT:
			return "dormant guilds"
	return "guilds"
