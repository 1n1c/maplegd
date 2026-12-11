## The house mailbox's balloon (field/post_box_balloon.gd): the frame set a notice swaps in, and the rows it is
## written on (decomp/spec/housing.md 7a).
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const HOUSE: Dictionary = {
	"owner": 1,
	"home_name": "Yellow Mushroom House",
	"resident_name": "Tester",
	"likes": 3,
	"badge": 2,
}


func _show(notice: String) -> PostBoxBalloon:
	var house: Dictionary = HOUSE.duplicate()
	house["notice"] = notice
	var balloon: PostBoxBalloon = PostBoxBalloon.create(house)
	await UiFixtures.show(self, balloon)
	return balloon


## The pieces of the frame set that is drawn, by name.
static func _frame(balloon: PostBoxBalloon) -> Array[String]:
	var shown: Array[String] = []
	for pieces: Array in [PostBoxBalloon.FRAME_PIECES, PostBoxBalloon.NOTICE_PIECES]:
		for piece: Array in pieces:
			var node: Control = balloon.get_node(NodePath(str(piece[0])))
			if node.visible:
				shown.append(str(piece[0]))
	return shown


static func _rows(balloon: PostBoxBalloon) -> Array[String]:
	var rows: Array[String] = []
	for row: Node in balloon.get_node(PostBoxBalloon.NOTICE_NODE).get_children():
		if row is UiText:
			rows.append((row as UiText).text)
	return rows


## Without a notice the balloon is the 36 px frame it always was.
func test_a_house_with_no_notice_keeps_the_plain_frame() -> void:
	var balloon: PostBoxBalloon = await _show("")
	assert_eq(_frame(balloon), ["W", "LeftFill", "Tail", "RightFill", "E"] as Array[String])
	assert_eq(_rows(balloon), [] as Array[String], "nothing written")
	assert_eq((balloon.get_node(^"W") as Control).position.y, -PostBoxBalloon.HEIGHT - PostBoxBalloon.TAIL)


## A notice swaps in the second set, which is drawn taller, and is written under the two name rows.
func test_a_notice_swaps_the_frame_and_is_written_under_the_names() -> void:
	var balloon: PostBoxBalloon = await _show("Tea at eight.")
	assert_eq(_frame(balloon), ["W2", "LeftFill2", "Tail2", "RightFill2", "E2"] as Array[String])
	assert_eq(_rows(balloon), ["Tea at eight."] as Array[String])
	var top: float = -PostBoxBalloon.NOTICE_HEIGHT - PostBoxBalloon.TAIL
	assert_eq((balloon.get_node(^"W2") as Control).position.y, top, "the taller frame")
	var resident: UiText = balloon.get_node(PostBoxBalloon.RESIDENT)
	var notice: Control = balloon.get_node(PostBoxBalloon.NOTICE_NODE)
	assert_gt(notice.position.y, resident.position.y, "below the owner's name")
	assert_eq(notice.position.x, resident.position.x, "and at the same left")


## The balloon takes the notice's floor width, so a short name no longer decides how wide it is.
func test_a_notice_widens_a_balloon_a_short_name_would_have_kept_narrow() -> void:
	var narrow: PostBoxBalloon = await _show("")
	var wide: PostBoxBalloon = await _show("Tea at eight.")
	var measure := func(balloon: PostBoxBalloon) -> float:
		var e: Control = balloon.get_node(^"E" if balloon.get_node(^"E").visible else ^"E2")
		var w: Control = balloon.get_node(^"W" if balloon.get_node(^"W").visible else ^"W2")
		return e.position.x + e.size.x - w.position.x
	assert_gt(measure.call(wide), measure.call(narrow))
	assert_gte(measure.call(wide), PostBoxBalloon.NOTICE_WIDTH - 1.0, "at least the floor the data keeps")


## A notice too long for two rows is laid out again for three, and never takes a fourth.
func test_a_long_notice_takes_three_rows_at_the_most() -> void:
	var balloon: PostBoxBalloon = await _show("Everyone is welcome here, so do come in and sit down for a while.")
	var rows: Array[String] = _rows(balloon)
	assert_between(rows.size(), 1, PostBoxBalloon.NOTICE_ROWS_MOST)
	assert_eq(" ".join(rows).length() > 0, true, "something was written")
	for row: String in rows:
		assert_false(row.begins_with(" "), "no row starts on a space")
