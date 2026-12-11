## The guild on the client-side Field (decomp/spec/guild.md; ui-drawing.md "Guild tab"): the user list's Guild
## tab with and without a guild, the lines the guild's own events print, what each rank's buttons may do, and the
## invitation, which arrives as a notice and is sealed on its own contract.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const HudHelpers := preload("res://test/integration/client/hud_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


func guilds() -> ServerGuilds:
	return client.harness.world.guilds


## Opens the user list on its Guild tab and returns the tab.
func open_tab() -> GuildTab:
	client.field.hud.windows.toggle_user_list(UserListWindow.Tab.GUILD)
	client.step(2)
	return client.field.hud.windows.user_list_window.get_node(UserListWindow.GUILD) as GuildTab


## Puts the client's own character in a guild of [param members] others, with the player at [param rank].
func make_guild(rank: int = Guilds.MASTER_RANK, members: PackedStringArray = []) -> ServerGuild:
	var own: ClientSession = client.own_session()
	var guild := ServerGuild.new(0, "Cosmic")
	guilds().save(guild)
	guild.master_id = own.character.id if rank == Guilds.MASTER_RANK else 0
	guild.set_member(own.character, own.channel, rank)
	guilds().guild_of[own.character.id] = guild.id
	for member_name: String in members:
		var other: ClientSession = client.join_other(member_name, ServerHarness.HENESYS)
		guild.set_member(other.character, other.channel, Guilds.JOIN_RANK)
		guilds().guild_of[other.character.id] = guild.id
	if rank != Guilds.MASTER_RANK and not members.is_empty():
		guild.master_id = guild.members.keys()[1]
	guilds().send_guild_data(guild)
	client.step(2)
	return guild


func button(tab: GuildTab, button_name: String) -> TextureButton:
	return tab.get_node(button_name.capitalize()) as TextureButton


func test_the_guild_tab_is_one_of_the_user_lists_tabs() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	assert_true(UserListWindow.Tab.GUILD in UserListWindow.SHOWN_TABS, "it can be picked")
	var tab: GuildTab = open_tab()
	assert_true(tab.visible, "and it draws")
	assert_eq(client.field.hud.windows.user_list_window.tab, UserListWindow.Tab.GUILD)


func test_without_a_guild_the_tab_says_where_to_get_one_and_offers_nothing() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var tab: GuildTab = open_tab()
	var text: String = " ".join(HudHelpers.texts_of(tab))
	assert_true(text.contains("Guild Manager Mariel"), "SP 6090 names her")
	assert_true(text.contains("Lith Harbor"), "and her town, both filled in from the data")
	for button_name: String in GuildTab.BUTTONS:
		assert_true(button(tab, button_name).disabled, "%s is off without a guild" % button_name)


func test_a_guild_fills_the_tab_with_its_name_its_members_and_their_ranks() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild(Guilds.MASTER_RANK, ["Second"])
	guild.notices[0] = "Raid at eight."
	guilds().send_guild_data(guild)
	client.step(2)
	var tab: GuildTab = open_tab()
	var texts: PackedStringArray = HudHelpers.texts_of(tab)
	var text: String = " ".join(texts)
	assert_true(text.contains("Cosmic"), "the guild's name")
	assert_true(text.contains("Hero") and text.contains("Second"), "both members")
	assert_true(text.contains("Master") and text.contains("Recruit"), "each with the rank it holds")
	assert_true(text.contains("Raid at eight."), "and the first notice line")


func test_the_buttons_follow_the_rank_that_holds_them() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild(Guilds.RANKS, ["Boss"])
	var tab: GuildTab = open_tab()
	assert_false(button(tab, "guild_talk").disabled, "a Recruit may still talk")
	assert_false(button(tab, "guild_journal").disabled, "and read the journal")
	assert_false(button(tab, "guild_leave").disabled, "and leave")
	for button_name: String in ["guild_invite", "guild_expel", "guild_management", "guild_notice"]:
		assert_true(button(tab, button_name).disabled, "%s is not a Recruit's to press" % button_name)
	# The Master of the same guild sees the other side of it.
	guild.master_id = client.own_session().character.id
	guild.set_member_rank(client.own_session().character.id, Guilds.MASTER_RANK)
	guilds().send_guild_data(guild)
	client.step(2)
	tab.refresh()
	assert_false(button(tab, "guild_invite").disabled, "the Master may invite")
	assert_false(button(tab, "guild_management").disabled, "and hold the management grid")
	assert_true(button(tab, "guild_leave").disabled, "but may not leave")
	assert_true(button(tab, "guild_expel").disabled, "and expels nobody until a member is picked")


func test_picking_a_member_lights_what_may_be_done_to_them() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild(Guilds.MASTER_RANK, ["Second"])
	var tab: GuildTab = open_tab()
	var other_id: int = 0
	for member: Dictionary in client.field.guild_client.get_members():
		if str(member["name"]) == "Second":
			other_id = int(member["character_id"])
	tab.selected_id = other_id
	tab.refresh()
	for button_name: String in ["guild_expel", "guild_promote", "guild_demote", "guild_transfer"]:
		assert_false(button(tab, button_name).disabled, "%s wants a member picked" % button_name)
	# Picking yourself is not picking a member to act on.
	tab.selected_id = client.own_session().character.id
	tab.refresh()
	assert_true(button(tab, "guild_expel").disabled, "and never yourself")
	assert_eq(guild.members.size(), 2)


func test_the_guilds_own_events_each_print_their_line() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild()
	var from: int = client.field.hud.chat_log.lines.size()
	var own: ClientSession = client.own_session()
	for message: Dictionary in [
		GuildPackets.guild_notice(GuildPackets.NOTICE_JOINED, "Second"),
		GuildPackets.guild_notice(GuildPackets.NOTICE_CAPACITY, "", 40),
		GuildPackets.guild_notice(GuildPackets.NOTICE_EMBLEM, "Second"),
		GuildPackets.guild_notice(GuildPackets.NOTICE_TAG_ON),
	]:
		own.send_to_client(message)
	client.step(2)
	var texts: PackedStringArray = HudHelpers.chat_texts(client, from)
	var text: String = "\n".join(texts)
	assert_true(text.contains("Second has joined the guild."))
	assert_true(text.contains("The guild capacity has been increased to 40."))
	assert_true(text.contains("The guild emblem has been changed by Second."))
	assert_true(text.contains("The guild name and emblem are now displayed."))
	for entry: Array in HudHelpers.chat_entries(client, from):
		assert_eq(int(entry[0]), ChatLog.SYSTEM_VARIANT + ChatType.GUILD, "on the guild's own channel")


func test_a_refusal_from_the_server_is_shown_as_its_own_line() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	client.own_session().send_to_client(GuildPackets.guild_result(GuildPackets.RESULT_NOT_ENOUGH_MESOS))
	client.step(2)
	var notices: Array[Node] = HudHelpers.hud_nodes(client, "NoticeDialog")
	var text: String = " ".join(HudHelpers.texts_of(notices[0] as CanvasItem)) if not notices.is_empty() else ""
	assert_true(text.contains("You do not have enough mesos."), "the server's own code, in the client's words")


func contract_window() -> GuildContractWindow:
	var found: Array[Node] = HudHelpers.hud_nodes(client, "GuildContractWindow")
	return found[0] as GuildContractWindow if not found.is_empty() else null


func test_each_contract_is_drawn_on_its_own_scroll_with_the_servers_numbers() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var own: ClientSession = client.own_session()
	own.send_to_client(GuildPackets.guild_contract(GuildPackets.CONTRACT_FOUND, "", 500000))
	client.step(3)
	var window: GuildContractWindow = contract_window()
	assert_not_null(window, "the founding deed opened")
	var text: String = " ".join(HudHelpers.texts_of(window))
	assert_true(text.contains("you are about to found the guild"), "SP 6147")
	assert_true(text.contains("500,000 mesos"), "SP 6148 with the server's own fee")
	assert_not_null(
		window.get_node("%s/%s" % [GuildContractWindow.DEED, GuildContractWindow.NAME_EDIT]),
		"and a box to type the name in",
	)
	window.queue_free()
	client.step(2)
	# The expansion is written on the other picture, with both member counts.
	own.send_to_client(
		GuildPackets.guild_contract(
			GuildPackets.CONTRACT_EXPAND, "Cosmic", 250000, { "from_members": 20, "to_members": 25 }
		)
	)
	client.step(3)
	text = " ".join(HudHelpers.texts_of(contract_window()))
	assert_true(text.contains("from 20 to 25 members."), "SP 6158")
	assert_true(text.contains("Cosmic"), "with the guild's own name between the halves")


func test_founding_sends_the_name_that_was_typed() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	client.own_session().send_to_client(GuildPackets.guild_contract(GuildPackets.CONTRACT_FOUND, "", 500000))
	client.step(3)
	var window: GuildContractWindow = contract_window()
	var edit: LineEdit = window.get_node("%s/%s" % [GuildContractWindow.DEED, GuildContractWindow.NAME_EDIT])
	edit.text = "Cosmic"
	window.answered.emit(true, "Cosmic")
	client.step(2)
	var sent: Array[Dictionary] = client.sent_with_op(Packet.GUILD_REQUEST)
	assert_eq(sent.size(), 1)
	assert_eq(int(sent[0]["action"]), GuildPackets.CREATE)
	assert_eq(str(sent[0]["name"]), "Cosmic")


func test_declining_a_contract_closes_it_on_the_server_too() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	client.own_session().send_to_client(GuildPackets.guild_contract(GuildPackets.CONTRACT_DISBAND, "Cosmic", 0))
	client.step(3)
	var window: GuildContractWindow = contract_window()
	assert_true(" ".join(HudHelpers.texts_of(window)).contains("cannot be undone"), "SP 6150")
	window.answered.emit(false, "")
	client.step(2)
	var sent: Array[Dictionary] = client.sent_with_op(Packet.GUILD_REQUEST)
	assert_eq(sent.size(), 1)
	assert_eq(int(sent[0]["action"]), GuildPackets.CLOSE_CONTRACT, "the server is told, it never guesses")
	assert_eq(int(sent[0]["kind"]), GuildPackets.CONTRACT_DISBAND)


func test_an_invitation_is_a_notice_first_and_then_its_own_contract() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	client.own_session().send_to_client(GuildPackets.guild_invite(7, "Cosmic", "Relleke"))
	client.step(2)
	var notices: Array[Node] = HudHelpers.hud_nodes(client, "RequestNotice")
	assert_false(notices.is_empty(), "the fade notice comes first")
	var text: String = " ".join(HudHelpers.texts_of(notices[0] as CanvasItem))
	assert_true(text.contains("Guild invite from"), "SP 6195")
	assert_true(text.contains("Relleke to join Cosmic."), "and SP 6196 with the guild's name")
	(notices[0] as RequestNotice).answered.emit(true)
	client.step(2)
	assert_eq(
		int(client.field.guild_client.contract.get("kind", -1)),
		GuildPackets.CONTRACT_INVITE,
		"saying yes opens the invitation itself",
	)
	client.field.guild_client.accept_contract()
	client.step(2)
	var replies: Array[Dictionary] = client.sent_with_op(Packet.GUILD_REPLY)
	assert_eq(replies.size(), 1)
	assert_true(bool(replies[0]["accepted"]), "and sealing it accepts")
	assert_eq(int(replies[0]["guild_id"]), 7)


func test_an_invitation_is_declined_on_its_own_when_guild_alerts_are_off() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	GameOptions.get_options().set_value(GameOptions.GUILD_INVITE, 0)
	client.own_session().send_to_client(GuildPackets.guild_invite(7, "Cosmic", "Relleke"))
	client.step(2)
	assert_true(HudHelpers.hud_nodes(client, "RequestNotice").is_empty(), "nothing is shown")
	var replies: Array[Dictionary] = client.sent_with_op(Packet.GUILD_REPLY)
	assert_eq(replies.size(), 1)
	assert_false(bool(replies[0]["accepted"]), "and the inviter is told no")
	GameOptions.get_options().set_value(GameOptions.GUILD_INVITE, 1)


func test_the_dormancy_warning_carries_its_date_and_its_level() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild()
	var from: int = client.field.hud.chat_log.lines.size()
	client.own_session().send_to_client(GuildPackets.guild_dormant(1796774400, 25))
	client.step(2)
	var text: String = "\n".join(HudHelpers.chat_texts(client, from))
	assert_true(text.contains("will become inactive on 12/09/2026"), "the date, as live writes one")
	assert_true(text.contains("level 25 or higher"), "and the level that prevents it")


func test_a_guild_line_from_another_member_is_logged_in_the_guilds_own_color() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild(Guilds.MASTER_RANK, ["Second"])
	var from: int = client.field.hud.chat_log.lines.size()
	var other: ClientSession = client.join_other("Third", ServerHarness.HENESYS)
	guilds().guild_of[other.character.id] = guilds().find_guild_of(client.own_session().character.id).id
	guilds().relay_chat(other, { "text": "Raid at eight." })
	client.step(2)
	var entries: Array = HudHelpers.chat_entries(client, from)
	assert_eq(entries, [[ChatType.GUILD, "Third : Raid at eight."]])
	assert_eq(ChatLog.TEXT_COLORS[ChatType.GUILD], Color(0x7DFFEEFF), "SP: FF7DFFEE")


func test_the_guild_name_draws_under_a_name_tag_only_while_the_tag_is_live() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild(Guilds.MASTER_RANK, ["Second"])
	var own_lines: Callable = func() -> Array:
		return client.field.player_tag.lines
	assert_eq(str((own_lines.call()[1] as Array)[0]), "", "no tag bought, no guild under the name")
	guild.tag_live = true
	guilds().send_guild_data(guild)
	client.step(2)
	assert_eq(str((own_lines.call()[1] as Array)[0]), "Cosmic", "the guild's name, once the tag is live")
	var other_id: int = 0
	for member: Dictionary in client.field.guild_client.get_members():
		if str(member["name"]) == "Second":
			other_id = int(member["character_id"])
	var remote: RemoteCharacter = client.field.remote_characters.get(other_id)
	assert_not_null(remote, "the other member stands in the same map")
	assert_eq(str((remote.name_tag.lines[1] as Array)[0]), "Cosmic", "and under theirs too")
	guild.tag_live = false
	guilds().send_guild_data(guild)
	client.step(2)
	assert_eq(str((own_lines.call()[1] as Array)[0]), "", "the tag running out takes it away again")
	assert_eq(str((remote.name_tag.lines[1] as Array)[0]), "")


func test_the_minimap_marks_the_guild_master_and_the_members() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild(Guilds.RANKS, ["Boss", "Mate"])
	client.step(2)
	var markers: PackedStringArray = []
	for other: Array in client.field.remotes.get_minimap_others():
		markers.append(str(other[0]))
	markers.sort()
	assert_eq(markers, PackedStringArray(["guild", "guildmaster"]), "its own dot for each")


func test_the_character_card_shows_the_guild_it_is_in() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild()
	client.field.hud.windows.toggle_own_character_info()
	client.step(3)
	var card: CharacterInfoWindow = client.field.hud.windows.character_info_window
	assert_not_null(card, "the card opened")
	assert_eq(card.guild_name, "Cosmic")
	assert_true(" ".join(HudHelpers.texts_of(card)).contains("Cosmic"), "in the GUILD row")


func test_guild_chat_goes_to_every_member_who_is_online() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild(Guilds.MASTER_RANK, ["Second"])
	client.field.guild_client.send_chat("Raid at eight.")
	client.step(2)
	var sent: Array[Dictionary] = client.sent_with_op(Packet.GROUP_CHAT)
	assert_eq(sent.size(), 1)
	assert_eq(int(sent[0]["kind"]), ChatPackets.GROUP_GUILD)
	assert_eq((sent[0]["recipients"] as Array).size(), 2, "both members, the sender included")
