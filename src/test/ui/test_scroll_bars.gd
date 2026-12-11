## How a scroll bar answers a click on its track (ui.md "Scroll bars"): every bar moves a sixteenth of its range,
## at least two rows, which is not the same as a visible page and is what makes a long list feel right. The two
## player-shop item lists are the exception and jump to where the track was clicked instead.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")


## A bar that takes a click from the test. GUT's own panel covers the fixture's holder, so a click pushed through
## the viewport lands on that instead of on the bar; this hands the event straight to the bar as the viewport would.
class ProbeBar:
	extends UiScrollBar

	func click_at(point: Vector2) -> void:
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.pressed = pressed
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = point
			click.global_position = point
			_gui_input(click)
## Rows enough that a sixteenth of the range is more than the minimum.
const MANY_ROWS: int = 200
const PAGE: int = 10


func _bar(rows: int, page: int = PAGE) -> ProbeBar:
	var bar := ProbeBar.new()
	bar.set_pieces(Assets.ui_layout("Basic"), "VScr4")
	bar.size = Vector2(16, 200)
	bar.set_range(rows, page, 0)
	return bar


func test_the_track_moves_a_sixteenth_of_the_range() -> void:
	var bar: ProbeBar = _bar(MANY_ROWS)
	# 200 rows with 10 showing leaves 190 to scroll through, so a sixteenth is 11.
	assert_eq(bar.get_last_first(), MANY_ROWS - PAGE)
	assert_eq(bar.get_page_step(), (MANY_ROWS - PAGE + 1) / UiScrollBar.TRACK_STEP_DIVISOR)
	assert_eq(bar.get_page_step(), 11, "a sixteenth of the range, not the ten rows on show")
	bar.free()


## A short list would get less than two rows out of the sixteenth, so the client keeps a floor of two.
func test_a_short_list_still_moves_two_rows() -> void:
	var bar: ProbeBar = _bar(PAGE + 3)
	assert_eq(bar.get_page_step(), UiScrollBar.TRACK_STEP_MIN, "the floor holds")
	bar.free()


## A caller may still set its own jump, which wins over the sixteenth.
func test_a_set_step_wins() -> void:
	var bar: ProbeBar = _bar(MANY_ROWS)
	bar.page_step = 5
	assert_eq(bar.get_page_step(), 5)
	bar.free()


## Paging is relative: a click below the thumb moves one step on from where the list is.
func test_a_track_click_pages_from_where_it_is() -> void:
	var bar: ProbeBar = _bar(MANY_ROWS)
	await UiFixtures.show(self, bar)
	var step: int = bar.get_page_step()
	_click_track(bar, 0.75)
	assert_eq(bar.first, step, "one step down")
	_click_track(bar, 0.75)
	assert_eq(bar.first, step * 2, "another step, not a jump to the click")


## The two player-shop item lists seek instead: the clicked point's share of the track, taken over the range. The
## same click that paged above lands three quarters of the way down here.
func test_a_seeking_bar_jumps_to_the_click() -> void:
	var bar: ProbeBar = _bar(MANY_ROWS)
	bar.seeks_on_track_click = true
	await UiFixtures.show(self, bar)
	_click_track(bar, 0.75)
	var reached: int = bar.first
	assert_gt(reached, bar.get_page_step() * 2, "much further than paging would have gone")
	assert_almost_eq(float(reached) / bar.get_last_first(), 0.75, 0.12, "about where it was clicked")
	_click_track(bar, 0.75)
	assert_eq(bar.first, reached, "the same click again stays put, as a seek does")


## Clicks [param share] of the way along [param bar]'s track.
func _click_track(bar: ProbeBar, share: float) -> void:
	bar.click_at(Vector2(8, bar.size.y * share))
