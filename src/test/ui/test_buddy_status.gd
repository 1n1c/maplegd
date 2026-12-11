## Appearing offline from the Buddy tab (social.md "Buddy list"): the client turns its own flag over at the click
## and redraws from it, so "My Status" answers the button without waiting for the server, and the server has the
## change too.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


## The User List on its Buddy tab.
func open_buddy_tab() -> BuddyTab:
	client.field.hud.toggle_user_list(UserListWindow.Tab.BUDDY)
	await wait_process_frames(1)
	return client.field.hud.user_list_window.get_node(UserListWindow.BUDDY)


func status_of(tab: BuddyTab) -> String:
	return (tab.get_node(BuddyTab.STATUS_LABEL) as UiText).text


func test_appearing_offline_answers_the_click() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var session: ClientSession = client.own_session()
	var tab: BuddyTab = await open_buddy_tab()
	assert_eq(status_of(tab), BuddyTab.MY_STATUS % BuddyTab.ONLINE, "online to begin with")
	(tab.get_node(^"Mystatus") as TextureButton).pressed.emit()
	await wait_process_frames(1)
	assert_eq(status_of(tab), BuddyTab.MY_STATUS % BuddyTab.OFFLINE, "the footer reads offline at once")
	assert_true(client.field.buddy_client.invisible, "and the client holds it")
	client.step(3)
	assert_true(
		bool(ServerBuddies.get_social(session.character)["invisible"]),
		"the server was told as well",
	)
	assert_eq(status_of(tab), BuddyTab.MY_STATUS % BuddyTab.OFFLINE, "the list that came back agrees")
	(tab.get_node(^"Mystatus") as TextureButton).pressed.emit()
	await wait_process_frames(1)
	assert_eq(status_of(tab), BuddyTab.MY_STATUS % BuddyTab.ONLINE, "and back online")
	client.step(3)
	assert_false(bool(ServerBuddies.get_social(session.character)["invisible"]))


## The server's own list redraws the footer too, which is what a character logging in already invisible relies on.
func test_the_servers_list_redraws_the_footer() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var session: ClientSession = client.own_session()
	var tab: BuddyTab = await open_buddy_tab()
	ServerBuddies.get_social(session.character)["invisible"] = true
	client.harness.world.buddies.send_list(session)
	client.step(3)
	await wait_process_frames(1)
	assert_eq(status_of(tab), BuddyTab.MY_STATUS % BuddyTab.OFFLINE, "the footer followed the list")
