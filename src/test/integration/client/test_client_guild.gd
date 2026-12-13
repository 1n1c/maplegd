## The guild on the client-side Field (decomp/spec/guild.md; ui-drawing.md "Guild tab"): the user list's Guild
## tab with and without a guild, the lines the guild's own events print, what each rank's buttons may do, and the
## invitation, which arrives as a notice and is sealed on its own contract.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const HudHelpers := preload("res://test/integration/client/hud_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")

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
		var offered: TextureButton = button(tab, button_name)
		# Live keeps the bottom panel's row drawn and dead, and takes away only the two that hang on the plate
		# and the notice box, since neither has anything left to open.
		assert_eq(
			offered.visible,
			not GuildTab.PLATE_BUTTONS.has(button_name),
			"%s is drawn without a guild only off the plate" % button_name
		)
		assert_true(offered.disabled, "and none of them can be pressed")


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


## Live CW's own Recruit tab (2026-12-09, 12/35 under master Relleke) lights talk, journal and leave and greys
## the rest of the bottom row: leave is lit for every rank but the master, who transfers the guild on before
## going. MANAGE stays lit whatever the rank holds - the window it opens reads the roster, which every member
## may see - so only the notice's pencil goes grey up on the plate.
func test_the_buttons_follow_the_rank_that_holds_them() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild(Guilds.RANKS, ["Boss"])
	var tab: GuildTab = open_tab()
	assert_false(button(tab, "guild_talk").disabled, "a Recruit may still talk")
	assert_false(button(tab, "guild_journal").disabled, "and read the journal")
	assert_false(button(tab, "guild_leave").disabled, "and leave")
	assert_false(button(tab, "guild_management").disabled, "and open the management window")
	for button_name: String in ["guild_invite", "guild_expel", "guild_notice"]:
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


## [param lines] as one line, each run of spaces squeezed to one, for reading a wrapped scroll back.
func _one_line(lines: PackedStringArray) -> String:
	var joined: String = " ".join(lines)
	while joined.contains("  "):
		joined = joined.replace("  ", " ")
	return joined


func test_each_contract_is_drawn_on_its_own_scroll_with_the_servers_numbers() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var own: ClientSession = client.own_session()
	own.send_to_client(GuildPackets.guild_contract(GuildPackets.CONTRACT_FOUND, "", 500000))
	client.step(3)
	var window: GuildContractWindow = contract_window()
	assert_not_null(window, "the founding deed opened")
	# A line broken at a space keeps it, so the joined lines are read with their spaces squeezed to one.
	var text: String = _one_line(HudHelpers.texts_of(window))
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
	text = _one_line(HudHelpers.texts_of(contract_window()))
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
	assert_true(_one_line(HudHelpers.texts_of(window)).contains("cannot be undone"), "SP 6150")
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
	# Live's own violet, read off a guild line in a 2026-12-09 capture and hard-coded in the client's color table
	# rather than taken from the chat palette, whose three settings skip this type.
	assert_eq(ChatLog.TEXT_COLORS[ChatType.GUILD], Color(0xE1ACFEFF), "FFE1ACFE")
	assert_false(ChatLog.PALETTE.has(ChatLog.TEXT_COLORS[ChatType.GUILD]), "and not one of the palette's eight")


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


## Tab walks the user list's tabs one way only. The client's own handler reads no modifier before it cycles
## (CWvsContext__OnKey_q 0x142B2C4E0, the direction a literal 0 at 0x142B2C861), so Shift+Tab goes forward too.
func test_tab_walks_the_user_lists_tabs_forward_whether_shift_is_held_or_not() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var window: UserListWindow = client.field.hud.windows.user_list_window
	if window == null or not window.visible:
		client.field.hud.windows.toggle_user_list(UserListWindow.Tab.BUDDY)
		client.step(2)
		window = client.field.hud.windows.user_list_window
	window.select_tab(UserListWindow.Tab.BUDDY)
	var order: Array = UserListWindow.SHOWN_TABS
	for held: bool in [false, true]:
		var before: int = order.find(window.tab)
		_press_tab(held)
		await wait_process_frames(1)
		var after: int = order.find(window.tab)
		assert_eq(
			after,
			posmod(before + 1, order.size()),
			"Tab moves on by one%s" % (" with Shift held" if held else ""),
		)


func _press_tab(with_shift: bool) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_TAB
		key.physical_keycode = KEY_TAB
		key.shift_pressed = with_shift
		key.pressed = pressed
		get_viewport().push_input(key)


## Walking into another map builds the character and its tag afresh, and the guild line has to come back with
## them: nothing else redraws the own tag once the record has arrived.
func test_the_guild_name_follows_its_character_into_the_next_map() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	guild.tag_live = true
	guilds().send_guild_data(guild)
	client.step(2)
	var own_guild_line: Callable = func() -> String:
		return str((client.field.player_tag.lines[1] as Array)[0])
	assert_eq(own_guild_line.call(), "Cosmic", "it stands under the name to begin with")
	client.connection.send(ChatPackets.command("/goto kerning"))
	assert_true(await World.wait_for_map(client, World.KERNING), "the map changed")
	client.step(5)
	await wait_process_frames(2)
	assert_eq(own_guild_line.call(), "Cosmic", "and is still there in the next map")
	assert_false(client.field.player_tag.emblem.is_empty(), "with the emblem that hangs off it")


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


func test_the_journal_button_opens_the_history_and_asks_for_its_first_page() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	guild.record(GuildPackets.JOURNAL_FOUNDED, "Hero")
	guild.record(GuildPackets.JOURNAL_CAPACITY, "Hero", 25)
	var tab: GuildTab = open_tab()
	tab.journal_wanted.emit()
	client.step(3)
	var found: Array[Node] = HudHelpers.hud_nodes(client, "GuildJournalWindow")
	assert_false(found.is_empty(), "the journal opened")
	var text: String = " ".join(HudHelpers.texts_of(found[0] as CanvasItem))
	assert_true(text.contains("Hero founded the guild."), "SP 6106")
	assert_true(text.contains("Hero increased the guild capacity to 25 members."), "SP 6111")
	assert_true(text.contains(TextFormat.date(int(GameServer.get_unix_time()))), "under today's own date plate")


## Live CW's own journal (2026-12-09) carries "Relleke increased the guild capacity to 35 members." over at
## "capacity", the rest of it starting back under the time rather than beside it.
func test_a_row_too_long_for_its_width_carries_the_rest_under_its_time() -> void:
	var font: Font = Assets.ui_font(GuildJournalWindow.FONT_SIZE)
	var line: String = GuildJournalWindow.get_line(
		{ "kind": GuildPackets.JOURNAL_CAPACITY, "name": "Relleke", "count": 35 }
	)
	assert_eq(line, "Relleke increased the guild capacity to 35 members.", "the line live prints")
	var carried: PackedStringArray = GuildJournalWindow.wrap_line(line, font, 196.0, 234.0)
	assert_eq(carried.size(), 2, "it takes two lines")
	assert_eq(carried[0], "Relleke increased the guild", "breaking where live breaks")
	assert_eq(carried[1], "capacity to 35 members.", "and carrying the rest whole")
	var short: PackedStringArray = GuildJournalWindow.wrap_line("Hero founded the guild.", font, 196.0, 234.0)
	assert_eq(short.size(), 1, "a line that fits stays one")


func test_the_journal_tells_leaving_from_being_expelled_by_the_rows_own_flag() -> void:
	assert_eq(
		GuildJournalWindow.get_line(
			{ "kind": GuildPackets.JOURNAL_GONE, "name": "Second", "count": GuildPackets.GONE_EXPELLED }
		),
		"Second was expelled from the guild.",
		"SP 6109",
	)
	assert_eq(
		GuildJournalWindow.get_line(
			{ "kind": GuildPackets.JOURNAL_GONE, "name": "Second", "count": GuildPackets.GONE_LEFT }
		),
		"Second left the guild.",
		"SP 6108: the same kind, read by its own number",
	)


## Live CW's own notice page (2026-12-09, the Guild Master's own) draws both buttons and greys Confirm on a
## window just opened, though the Master may write every line of it: Confirm answers to the change, not to the
## rank. A Recruit, who may change nothing, never lights it.
func test_the_notice_page_lights_confirm_only_once_a_line_differs_from_the_record() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	guild.notices[0] = "Raid at eight."
	guilds().send_guild_data(guild)
	client.step(2)
	var tab: GuildTab = open_tab()
	tab.info_wanted.emit()
	client.step(3)
	var window: GuildInfoWindow = HudHelpers.hud_nodes(client, "GuildInfoWindow")[0]
	var confirm: TextureButton = window.get_node(window.CONFIRM)
	var cancel: TextureButton = window.get_node(window.CANCEL)
	assert_true(confirm.visible, "Confirm stays on the window")
	assert_true(cancel.visible, "and so does Cancel")
	assert_true(confirm.disabled, "greyed on a window the Master has only opened")
	assert_false(cancel.disabled, "Cancel closes it whatever was typed")
	var line: LineEdit = window.get_node("Notice2")
	assert_true(line.editable, "the Master writes every line of it")
	# A line given its text in code tells the window nothing, so the change is announced as typing announces it.
	line.text = "Bring potions."
	line.text_changed.emit(line.text)
	assert_false(confirm.disabled, "and lights once a line differs from the record")


## A rank that may not write a notice reads the page: its lines are locked, so Confirm never lights.
func test_the_notice_page_is_only_read_by_a_rank_that_may_not_write() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild(Guilds.RANKS, ["Boss"])
	var tab: GuildTab = open_tab()
	tab.info_wanted.emit()
	client.step(3)
	var window: GuildInfoWindow = HudHelpers.hud_nodes(client, "GuildInfoWindow")[0]
	assert_false((window.get_node("Notice1") as LineEdit).editable, "the lines are only read")
	assert_true((window.get_node(window.CONFIRM) as TextureButton).disabled, "and Confirm stays out")


func test_the_notice_page_shows_the_guild_and_saves_all_four_lines_together() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	guild.notices[0] = "Raid at eight."
	guild.description = "A quiet guild."
	guilds().send_guild_data(guild)
	client.step(2)
	var tab: GuildTab = open_tab()
	tab.info_wanted.emit()
	client.step(3)
	var window: GuildInfoWindow = HudHelpers.hud_nodes(client, "GuildInfoWindow")[0]
	assert_eq((window.get_node("Notice1") as LineEdit).text, "Raid at eight.")
	assert_eq((window.get_node("Description") as TextEdit).text, "A quiet guild.")
	assert_eq((window.get_node("MasterValue") as UiText).text, "Hero", "SP 6174's own row")
	assert_false((window.get_node("TagExpiresLabel") as CanvasItem).visible, "no tag, no expiry row")
	(window.get_node("Notice2") as LineEdit).text = "Bring potions."
	window.call(&"_confirm")
	client.step(2)
	assert_eq(Array(guild.notices), ["Raid at eight.", "Bring potions.", ""], "saved in one go")


## Live showed an Officer of a guild whose Officers hold the Management right every cell and button of the grid
## in its disabled faces (2026-12-09), so the right opens the window and the Master alone changes it.
func test_the_grid_is_the_masters_to_change_and_everyone_elses_to_read() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild(Guilds.MASTER_RANK + 1, ["Boss"])
	guild.rank_masks[Guilds.MASTER_RANK] = Guilds.ALL_PERMISSIONS
	guilds().send_guild_data(guild)
	client.step(2)
	var tab: GuildTab = open_tab()
	assert_false(button(tab, "guild_management").disabled, "an Officer still opens the grid")
	tab.management_wanted.emit()
	client.step(3)
	var window: GuildManagementWindow = HudHelpers.hud_nodes(client, "GuildManagementWindow")[0]
	assert_true(window.get_node("Rank3Right0").disabled, "but reads it rather than changes it")
	assert_true((window.get_node("Edit3") as TextureButton).disabled, "renames nothing")
	assert_true((window.get_node("Edit3") as CanvasItem).visible, "while the button is still drawn, greyed")
	assert_true((window.get_node(window.CONFIRM) as TextureButton).disabled, "and confirms nothing")


func test_the_authority_grid_sends_the_ranks_as_one() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	var tab: GuildTab = open_tab()
	tab.management_wanted.emit()
	client.step(3)
	var window: GuildManagementWindow = HudHelpers.hud_nodes(client, "GuildManagementWindow")[0]
	var text: String = " ".join(HudHelpers.texts_of(window))
	for label: String in ["Authority", "Rank Name", "Rank 1", "Invite", "Promote / Demote", "Management"]:
		assert_true(text.contains(label), label)
	assert_true(window.get_node("Rank1Right0").disabled, "the Master's own rights are never changed")
	# An Officer gains the emblem right it did not have.
	window.call(&"_on_clicked", Guilds.MASTER_RANK + 1, Guilds.PERMISSION_BITS.find(Guilds.CAN_EMBLEM))
	window.call(&"_confirm")
	client.step(2)
	var officer_mask: int = int(guild.rank_masks[Guilds.MASTER_RANK + 1])
	assert_true(officer_mask & Guilds.CAN_EMBLEM != 0, "the server took the whole grid")


## Live greys Confirm out while the grid still says what the record says.
func test_the_authority_grids_confirm_waits_for_a_change() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild()
	var tab: GuildTab = open_tab()
	tab.management_wanted.emit()
	client.step(3)
	var window: GuildManagementWindow = HudHelpers.hud_nodes(client, "GuildManagementWindow")[0]
	var confirm: TextureButton = window.get_node("Confirm")
	assert_true(confirm.disabled, "nothing differs yet")
	window.call(&"_on_clicked", Guilds.MASTER_RANK + 1, Guilds.PERMISSION_BITS.find(Guilds.CAN_EMBLEM))
	assert_false(confirm.disabled, "a right was taken or given")


func test_the_tabs_invite_button_asks_for_a_name_and_sends_it() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild()
	var tab: GuildTab = open_tab()
	tab.invite_wanted.emit()
	client.step(2)
	var dialog: BuddyDialog = HudHelpers.hud_nodes(client, "BuddyDialog")[0]
	dialog.confirmed.emit("Second", "")
	client.step(3)
	var sent: Array[Dictionary] = client.sent_with_op(Packet.GUILD_REQUEST)
	assert_false(sent.is_empty(), "the invitation went out")
	assert_eq(int(sent[-1].get("action", -1)), GuildPackets.INVITE)
	assert_eq(str(sent[-1].get("name", "")), "Second")


func test_the_tabs_talk_button_points_the_chat_box_at_the_guild() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild()
	var tab: GuildTab = open_tab()
	tab.chat_wanted.emit()
	client.step(2)
	assert_eq(client.field.hud.status_bar.chat_input.target, ChatInput.GUILD_TARGET)


func test_the_emblem_builder_steps_past_the_parts_held_back_for_a_roll() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	client.own_session().character.add_mesos(ServerGuilds.CUSTOM_EMBLEM_PRICE)
	guilds().offer_emblem(client.own_session(), guild)
	client.step(3)
	var window: GuildEmblemWindow = HudHelpers.hud_nodes(client, "GuildEmblemWindow")[0]
	# A blocked mark is never stood on, going either way around its category.
	window.emblem["mark"] = Guilds.RANDOM_ONLY_MARKS[0] - 1
	for _step: int in 4:
		window.call(&"_step", GuildEmblemWindow.MARK_SPINNER, 1)
		assert_false(int(window.emblem["mark"]) in Guilds.RANDOM_ONLY_MARKS, "a random-only mark was skipped")
	# The colors wrap at their own ends.
	window.emblem["background_color"] = Guilds.FIRST_COLOR
	window.call(&"_step", GuildEmblemWindow.BACKGROUND_COLOR_SPINNER, -1)
	assert_false(int(window.emblem["background_color"]) in Guilds.RANDOM_ONLY_COLORS, "and so are the colors")
	assert_true(Guilds.has_color(int(window.emblem["background_color"])), "it wrapped to a color that exists")
	# Another category moves the mark to that category's own first pick.
	window.call(&"_on_category", 1)
	assert_eq(int(window.emblem["mark"]), int(Guilds.MARK_CATEGORIES[1][0]), "the first of the Plant marks")


func test_the_emblem_builder_seals_the_contract_with_what_it_picked() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	client.own_session().character.add_mesos(ServerGuilds.CUSTOM_EMBLEM_PRICE)
	guilds().offer_emblem(client.own_session(), guild)
	client.step(3)
	var window: GuildEmblemWindow = HudHelpers.hud_nodes(client, "GuildEmblemWindow")[0]
	window.emblem = Guilds.describe_emblem(1004, 3, 4002, 5)
	window.picked.emit(window.emblem)
	client.step(3)
	assert_eq(guild.background, 1004)
	assert_eq(guild.background_color, 3)
	assert_eq(guild.mark, 4002)
	assert_eq(guild.mark_color, 5)


func test_the_other_two_emblem_kinds_ask_in_their_own_boxes() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	guilds().offer_emblem_clear(client.own_session(), guild)
	client.step(3)
	var asked: String = " ".join(HudHelpers.texts_of(HudHelpers.hud_nodes(client, "NoticeDialog")[0]))
	assert_true(asked.contains("Delete the guild emblem?"), "SP 6162: deleting costs nothing here")
	client.field.guild_client.close_contract()
	client.step(2)
	# A guild that already wears one is asked about replacing it, not about registering one. The question reads
	# the guild the client holds, so the record has to reach it first.
	guild.mark = 2001
	guilds().send_guild_data(guild)
	client.step(2)
	client.own_session().character.add_mesos(ServerGuilds.RANDOM_EMBLEM_PRICE)
	guilds().offer_emblem_random(client.own_session(), guild)
	client.step(3)
	var boxes: Array[Node] = HudHelpers.hud_nodes(client, "NoticeDialog")
	var rolled: String = " ".join(HudHelpers.texts_of(boxes[-1] as CanvasItem))
	assert_true(rolled.contains("Replace the current guild emblem"), "SP 6164")


func test_a_rolled_emblem_opens_the_window_that_shows_both() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var guild: ServerGuild = make_guild()
	guild.background = 1002
	guild.mark = 2001
	client.own_session().character.add_mesos(ServerGuilds.RANDOM_EMBLEM_PRICE)
	guilds().offer_emblem_random(client.own_session(), guild)
	client.step(2)
	client.field.guild_client.accept_contract()
	client.step(3)
	var found: Array[Node] = HudHelpers.hud_nodes(client, "GuildEmblemCompareWindow")
	assert_false(found.is_empty(), "the new emblem is shown beside the old one")
	var window: GuildEmblemCompareWindow = found[0]
	assert_eq(int(window.before.get("background", 0)), 1002, "the emblem the guild had")
	assert_eq(int(window.after.get("background", 0)), guild.background, "and the one it rolled")
	assert_true(" ".join(HudHelpers.texts_of(window)).contains("created"), "SP 6105")
	window.call(&"_close")
	client.step(2)
	var sent: Array[Dictionary] = client.sent_with_op(Packet.GUILD_REQUEST)
	assert_eq(int(sent[-1].get("action", -1)), GuildPackets.ACKNOWLEDGE, "closing it is acknowledged")


func test_guild_chat_goes_to_every_member_who_is_online() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_guild(Guilds.MASTER_RANK, ["Second"])
	client.field.guild_client.send_chat("Raid at eight.")
	client.step(2)
	var sent: Array[Dictionary] = client.sent_with_op(Packet.GROUP_CHAT)
	assert_eq(sent.size(), 1)
	assert_eq(int(sent[0]["kind"]), ChatPackets.GROUP_GUILD)
	assert_eq((sent[0]["recipients"] as Array).size(), 2, "both members, the sender included")


func test_the_notice_crawls_across_its_box_from_the_right() -> void:
	# One pixel every 30 ms, right to left, whatever the text measures against the box, and a notice that has
	# not changed never jerks back to the start (guild.md "Notice", read in the client).
	await client.start("Hero", ServerHarness.HENESYS)
	var tab: GuildTab = open_tab()
	tab.guild_client.guild = {
		"guild_id": 1,
		"name": "OSMS",
		"capacity": 35,
		"master_id": 1,
		"members": [],
		"notices": ["Keep it tidy", "", "and carry on"],
	}
	tab.refresh()
	var holder: Control = tab.get_node(GuildTab.NOTICE_HOLDER)
	var line: UiText = tab.get_node(GuildTab.NOTICE_LABEL)
	assert_true(holder.clip_contents, "the box clips what crawls through it")
	assert_eq(line.text, "Keep it tidy     and carry on", "the written lines join on five spaces")
	assert_eq(line.position.x, holder.size.x, "it starts off the box's right edge")
	var clock: int = Time.get_ticks_msec()
	tab.step_notice(clock + GuildTab.NOTICE_STEP_MS + 1)
	assert_eq(line.position.x, holder.size.x - 1.0, "and walks a pixel at a time")
	tab.step_notice(clock + GuildTab.NOTICE_STEP_MS + 1)
	assert_eq(line.position.x, holder.size.x - 1.0, "no faster than its own clock")
	# Far enough for its last pixel to leave on the left, which puts it back at the right edge.
	var walked: float = line.position.x
	var wrapped: bool = false
	for step: int in 2000:
		tab.step_notice(clock + (step + 2) * (GuildTab.NOTICE_STEP_MS + 1))
		if line.position.x > walked:
			wrapped = true
			break
		walked = line.position.x
	assert_true(wrapped, "the step past its last pixel puts it back at the right edge")
	assert_eq(line.position.x, holder.size.x, "at the box's right edge exactly")
	var held: float = line.position.x
	tab.refresh()
	assert_eq(line.position.x, held, "and the same notice over again leaves it where it was")


func test_the_notice_walks_only_while_the_guild_tab_is_the_chosen_one() -> void:
	# Live reads the guild page's own visibility, so another tab holds the notice still and coming back carries
	# on where it stopped (guild.md "Notice" 6, read in the client).
	await client.start("Hero", ServerHarness.HENESYS)
	var tab: GuildTab = open_tab()
	tab.guild_client.guild = {
		"guild_id": 1,
		"name": "OSMS",
		"capacity": 35,
		"master_id": 1,
		"members": [],
		"notices": ["Raid at eight"],
	}
	tab.refresh()
	var line: UiText = tab.get_node(GuildTab.NOTICE_LABEL)
	var clock: int = Time.get_ticks_msec()
	tab.step_notice(clock + GuildTab.NOTICE_STEP_MS + 1)
	var walked: float = line.position.x
	client.field.hud.windows.user_list_window.select_tab(UserListWindow.Tab.BLACKLIST)
	client.step(2)
	for step: int in 5:
		tab.step_notice(clock + (step + 2) * (GuildTab.NOTICE_STEP_MS + 1))
	assert_eq(line.position.x, walked, "another tab holds it still")
	client.field.hud.windows.user_list_window.select_tab(UserListWindow.Tab.GUILD)
	client.step(2)
	tab.step_notice(clock + 7 * (GuildTab.NOTICE_STEP_MS + 1))
	assert_eq(line.position.x, walked - 1.0, "and it carries on from there")
