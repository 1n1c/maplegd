## The boss HP bar at the top of the screen (mobs.md 15) on Kerning PQ's last stage, where King Slime stands: the
## only two mobs in Classic World that can show one are King Slime and Darkwood, both since v3.0 put `hpTagColor`
## and `hpTagBgcolor` in their data. The client checks that data itself, so a bar asked for a mob without the keys
## draws nothing, and the gauge takes the buff icons' row down with it while it shows.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

## Kerning PQ's "Last Stage", where King Slime is placed.
const BOSS_STAGE: int = 80000400
const KING_SLIME: int = 800003
## A mob of the same map without the tag colors.
const PLAIN_MOB: int = 800002
const COLOR: int = 1
const BG_COLOR: int = 5

var client: ClientFixture


func before_each() -> void:
	seed(43)
	ClientRandom.reseed(43)
	client = ClientFixture.new(self)
	client.start("Gauger", BOSS_STAGE)


func after_each() -> void:
	client.free_field()


func _gauge() -> BossHpGauge:
	return client.field.hud.boss_hp_gauge


## A bar message put on the wire the way the server sends it, for the client-side cases.
func _send_gauge(template_id: int, hp: int, max_hp: int = 4200) -> void:
	var session: ClientSession = client.own_session()
	session.send_to_client(
		FieldEffectPackets.boss_hp_gauge(template_id, hp, max_hp, COLOR, BG_COLOR, "King Slime")
	)
	client.step(2)


func test_the_boss_on_the_map_gets_a_bar() -> void:
	assert_eq(_gauge().template_id, 0, "no bar before the server asks for one")
	_send_gauge(KING_SLIME, 4200)
	assert_eq(_gauge().template_id, KING_SLIME, "King Slime's bar is up")
	assert_true(_gauge().visible, "and on the screen")


## The bar is rebuilt per message and the client hides it once the HP reaches zero (0x1416E6ED8), so a kill needs
## no message of its own.
func test_zero_hp_takes_the_bar_away() -> void:
	_send_gauge(KING_SLIME, 2100)
	assert_eq(_gauge().template_id, KING_SLIME)
	_send_gauge(KING_SLIME, 0)
	assert_eq(_gauge().template_id, 0, "the bar is gone")
	assert_false(_gauge().visible)


## The client re-checks the template's own data (0x14170192D): without both tag colors there is no bar, however
## the message is addressed.
func test_a_mob_without_the_colors_draws_nothing() -> void:
	_send_gauge(PLAIN_MOB, 500)
	assert_eq(_gauge().template_id, 0, "a mob without the tag colors gets no bar")


## `CMobPool__FindBossByTemplate_q` finds nothing for a template that is not on the field, and then nothing happens.
func test_a_boss_that_is_not_here_draws_nothing() -> void:
	_send_gauge(800035, 1000)
	assert_eq(_gauge().template_id, 0, "Darkwood is not on this map")


## While the gauge shows, the buff icons move down by its height and go 13 to a row (ui-drawing.md "Buff icon
## tray"); hiding it puts them back.
func test_the_buff_icons_move_out_of_the_way() -> void:
	var tray: BuffTray = client.field.hud.buff_tray
	assert_eq(tray.top_offset, 0.0, "the icons start at the top")
	_send_gauge(KING_SLIME, 4200)
	assert_eq(tray.top_offset, _gauge().get_band_height(), "pushed down by the gauge's height")
	assert_gt(tray.top_offset, 0.0, "which is the plate's height, not zero")
	_send_gauge(KING_SLIME, 0)
	assert_eq(tray.top_offset, 0.0, "and back once the bar goes")


## The server's own send: a boss whose data carries both tag colors gets the bar broadcast to the map, and the
## client draws it from that message alone. A mob without the colors is refused at the server, so nothing is sent.
func test_the_server_broadcasts_the_bar_for_a_tagged_boss() -> void:
	var field: ServerField = client.harness.server.get_field(BOSS_STAGE)
	var boss: ServerMob = null
	var plain: ServerMob = null
	for mob: ServerMob in field.mobs.values():
		if mob.data.id == KING_SLIME and boss == null:
			boss = mob
		elif int(mob.data.get_info("hpTagColor", 0)) == 0 and plain == null:
			plain = mob
	assert_not_null(boss, "King Slime stands on the Last Stage")
	field.show_boss_gauge(boss)
	client.step(2)
	assert_eq(_gauge().template_id, KING_SLIME, "the server's own message raises the bar")
	assert_almost_eq(_gauge().get_hp_ratio(), 1.0, 0.001, "at the mob's full HP")
	client.field.hud.hide_boss_hp_gauge()
	if plain != null:
		field.show_boss_gauge(plain)
		client.step(2)
		assert_eq(_gauge().template_id, 0, "a mob without the tag colors is never sent")
