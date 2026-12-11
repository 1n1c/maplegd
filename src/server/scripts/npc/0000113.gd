## Mariel, the Guild Manager of the Harbor Registry Office off Lith Harbour (map 10000004, CW v3.0): founding a
## guild, growing it and dissolving it. Each is a contract she opens rather than a question she asks, since the
## server owns the fee and the client only draws it (guild.md 19), and the request that seals one is refused
## there with its own code: her part is to offer the right one.
##
## Her greeting is her own ([code]String/Npc.img/113[/code]) and the rest of what she says about the Headquarters
## is quest 80031's. The menu itself has no known text, since CW's own script is server-side.
extends NpcScript

## Her two lines, as the client holds them.
const GREETING: String = (
	"Interested in founding a guild? Let me show you the joy of adventuring alongside those who share your "
	+ "resolve."
)
## What she offers someone with no guild of their own, and what she offers a member.
const FOUND_MENU: String = "#L0#I would like to found a guild.#l"
const GUILD_MENU: String = "#L0#I would like to make room for more members.#l\r\n#L1#I wish to dissolve my guild.#l"
const FOUND: int = 0
const GROW: int = 0
const DISSOLVE: int = 1


func talk() -> void:
	var guilds: ServerGuilds = server.world.guilds if server.world != null else null
	if guilds == null:
		return
	var guild: ServerGuild = guilds.find_guild_of(get_character().id)
	var choice: int = await ask_menu(todo("%s\r\n\r\n%s" % [GREETING, FOUND_MENU if guild == null else GUILD_MENU]))
	if choice < 0:
		return
	# Each contract carries its own fee and, for the expansion, the two member counts the window draws.
	if guild == null:
		if choice == FOUND:
			guilds.offer_found(session)
		return
	match choice:
		GROW:
			guilds.offer_expand(session, guild)
		DISSOLVE:
			guilds.offer_disband(session)
