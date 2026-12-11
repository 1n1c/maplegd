## The house mailbox's balloon (decomp/spec/housing.md 7; UI/Housing.img/PostBox): the "w" / "d" (stretched) / "c"
## (the tail, centered) / "d" / "e" frame 36 px tall with its tail pointing down at the mailbox, the owner's citizenship
## badge on the left, the home name (Arial 12 white) over the owner's name (Arial 11 #40ACF4) 4 px apart, then the like
## button with the heart and the like count (Arial 11 white, 3 px after the heart) under it; 5 px padding, 8 px between
## the names and the like column. The like button sends a like (500 ms apart). Its scene
## (res://ui/<client>/PostBoxBalloon.tscn, made by [method build_extras]) holds the frame pieces, the badge, both
## names, the heart, the count and the like button; [method _lay_out] sizes them to the names.
class_name PostBoxBalloon
extends Control

signal like_pressed

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "PostBoxBalloon"
const ROOT: String = "PostBox/"
const NAME_COLOR := Color8(0x40, 0xAC, 0xF4)
const HEIGHT: float = 36.0
## A notice swaps the frame for its second set, which is drawn 77 px tall against the plain set's 36 ("w2" / "d2" /
## "c2" / "e2"): the notice is written under the two name rows inside that taller frame (housing.md 7a).
const NOTICE_HEIGHT: float = 77.0
## The frame's floor once a notice is in it. housing.md 7a reads the site as the names' own area taking the larger
## of what the two rows need and this less the left inset, which is what this follows; whether live means the
## whole balloon instead is M, and the two differ by the badge and the like column.
const NOTICE_WIDTH: float = 294.0
const NOTICE_SIZE: int = 12
## The breaker is asked for two rows first and three only if that overflowed, each with its own margin and top
## offset ("noticeLineMargin" / "noticeOffsetT" against the "3" pair); a notice too long for three rows is cut.
const NOTICE_ROWS: int = 2
const NOTICE_ROWS_MOST: int = 3
const TAIL: float = 5.0
const BADGE_SIZE: float = 28.0
const LIKE_GAP_MS: int = 500
const NAME_SIZE: int = 12
const RESIDENT_SIZE: int = 11
const MIN_LIKE_WIDTH: float = 20.0
const HEART_DROP: float = 1.0
## Live's balloon is 4 px narrower than the pieces add up to (audit P56-14; M: which gap is smaller).
const WIDTH_FIX: float = 4.0
const FRAME_PIECES: Array[Array] = [["W", "w"], ["LeftFill", "d"], ["Tail", "c"], ["RightFill", "d"], ["E", "e"]]
const NOTICE_PIECES: Array[Array] = [
	["W2", "w2"],
	["LeftFill2", "d2"],
	["Tail2", "c2"],
	["RightFill2", "d2"],
	["E2", "e2"],
]
const BADGE: NodePath = ^"Badge"
const HOME_NAME: NodePath = ^"HomeName"
const RESIDENT: NodePath = ^"Resident"
const HEART: NodePath = ^"Heart"
const LIKES: NodePath = ^"Likes"
const LIKE_BUTTON: NodePath = ^"Like"
const NOTICE_NODE: NodePath = ^"Notice"

var house: Dictionary = { }
var _last_like_ms: int = -LIKE_GAP_MS


static func create(shown: Dictionary) -> PostBoxBalloon:
	var balloon := UiSceneBuilder.instantiate(SCENE_NAME) as PostBoxBalloon
	if balloon == null:
		balloon = PostBoxBalloon.new()
		balloon.build_extras()
	balloon.house = shown
	return balloon


## Adds the balloon's nodes (saved with its scene) at their heights: the frame, the badge, the names, the heart and
## count, and the like button.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var top: float = -HEIGHT - TAIL
	for set_index: int in 2:
		var pieces: Array[Array] = FRAME_PIECES if set_index == 0 else NOTICE_PIECES
		var height: float = HEIGHT if set_index == 0 else NOTICE_HEIGHT
		for piece: Array in pieces:
			var path: String = ROOT + str(piece[1])
			var rect: Control
			if str(piece[1]).begins_with("d"):
				rect = UiSceneBuilder.make_tiled_canvas(layout, path)
				rect.size.y = height
			else:
				rect = UiSceneBuilder.make_canvas(layout, path)
			rect.name = str(piece[0])
			rect.position.y = -height - TAIL
			add_child(rect)
	var badge := TextureRect.new()
	badge.name = String(BADGE)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	var pad: float = float(Vector2(layout.get_vector(ROOT + "OffsetLT")).x)
	var name_top: float = top + pad
	var second: float = name_top + NAME_SIZE + float(layout.get_value(ROOT + "nameOffset", 4))
	add_child(_make_text(String(HOME_NAME), NAME_SIZE, Color.WHITE, name_top))
	add_child(_make_text(String(RESIDENT), RESIDENT_SIZE, NAME_COLOR, second))
	var heart: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "icon_like")
	heart.name = String(HEART)
	heart.position.y = second + HEART_DROP
	add_child(heart)
	add_child(_make_text(String(LIKES), RESIDENT_SIZE, Color.WHITE, second))
	var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:like")
	button.name = String(LIKE_BUTTON)
	button.position.y = top + pad
	add_child(button)
	var notice := Control.new()
	notice.name = String(NOTICE_NODE)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notice)


func _ready() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null or not has_node(LIKE_BUTTON):
		return
	(get_node(LIKE_BUTTON) as TextureButton).pressed.connect(
		func() -> void:
			var now: int = Time.get_ticks_msec()
			if now - _last_like_ms >= LIKE_GAP_MS:
				_last_like_ms = now
				like_pressed.emit(),
	)
	_lay_out(layout)


static func _make_text(text_name: String, font_size: int, color: Color, top: float) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size)
	line.font_size = font_size
	line.color = color
	line.position.y = top
	return line


## Fills the names, badge, count and notice, and sizes the frame around them, centered on the tail.
func _lay_out(layout: UiLayoutData) -> void:
	var home_name: UiText = get_node(HOME_NAME)
	var resident: UiText = get_node(RESIDENT)
	var likes: UiText = get_node(LIKES)
	home_name.text = str(house.get("home_name", ""))
	resident.text = str(house.get("resident_name", ""))
	likes.text = str(int(house.get("likes", 0)))
	var pad: float = float(Vector2(layout.get_vector(ROOT + "OffsetLT")).x)
	var names_width: float = maxf(_width(home_name, NAME_SIZE), _width(resident, RESIDENT_SIZE))
	# The notice is broken against the width it will be given, not the one the names alone would have asked for.
	var lines: PackedStringArray = _wrap_notice(
		str(house.get("notice", "")), maxf(names_width, NOTICE_WIDTH - pad)
	)
	# One flag carries both the frame and the floor, as the client's own does: a notice that produced no line at
	# all - nothing but spaces - leaves the balloon exactly as it would have been without one.
	var with_notice: bool = not lines.is_empty()
	if with_notice:
		names_width = maxf(names_width, NOTICE_WIDTH - pad)
	var height: float = NOTICE_HEIGHT if with_notice else HEIGHT
	var top: float = -height - TAIL
	var heart: TextureRect = get_node(HEART)
	var heart_width: float = heart.size.x if heart.texture != null else 11.0
	var heart_gap: float = float(layout.get_value(ROOT + "heartIconTextGap", 3))
	var like_width: float = maxf(MIN_LIKE_WIDTH, heart_width + 3.0 + _width(likes, RESIDENT_SIZE))
	var width: float = (
		pad + BADGE_SIZE + pad + names_width + float(layout.get_value(ROOT + "midSpacing", 8)) + like_width + pad
		- WIDTH_FIX
	)
	var button: TextureButton = get_node(LIKE_BUTTON)
	button.position.x = width / 2.0 - pad - like_width + WIDTH_FIX
	button.position.y = top + pad
	# Your own house's like button is gray (live; audit P56-14).
	button.disabled = bool(house.get("is_owner", false))
	var left: float = -floorf(width / 2.0)
	_lay_out_frame(left, left + width, with_notice)
	var grade: int = int(house.get("badge", house.get("grade", 0)))
	var badges: UiLayoutData = Assets.ui_layout("Citizenship")
	var badge: SpriteData = badges.get_canvas("badge/%d" % maxi(grade - 1, 0)) if badges != null else null
	var badge_rect: TextureRect = get_node(BADGE)
	badge_rect.visible = badge != null
	if badge != null:
		badge_rect.texture = badge.texture
		badge_rect.size = badge.texture.get_size()
		# The badge stays beside the names rather than in the middle of a frame the notice made taller (M).
		badge_rect.position = Vector2(left + pad, top + floorf((HEIGHT - badge.texture.get_height()) / 2.0))
	var name_top: float = top + pad
	var second: float = name_top + NAME_SIZE + float(layout.get_value(ROOT + "nameOffset", 4))
	home_name.position = Vector2(left + pad + BADGE_SIZE + pad, name_top)
	resident.position = Vector2(home_name.position.x, second)
	heart.position = Vector2(button.position.x, second + HEART_DROP)
	likes.position = Vector2(heart.position.x + heart.size.x + heart_gap, second)
	heart.visible = heart.texture != null
	likes.visible = heart.visible
	_show_notice(layout, lines, home_name.position.x, second + RESIDENT_SIZE)


## [param text] broken into at most [constant NOTICE_ROWS_MOST] whole-word lines that fit [param width], or no
## line at all when there is no notice to draw.
func _wrap_notice(text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var font: Font = Assets.ui_font(NOTICE_SIZE)
	if text.is_empty() or font == null or width <= 0.0:
		return lines
	var line: String = ""
	for word: String in text.split(" ", false):
		var joined: String = word if line.is_empty() else line + " " + word
		if font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, NOTICE_SIZE).x <= width or line.is_empty():
			line = joined
			continue
		lines.append(line)
		line = word
		if lines.size() == NOTICE_ROWS_MOST:
			return lines
	if not line.is_empty():
		lines.append(line)
	return lines


## Draws [param lines] down from [param top] at [param left], with the margin and top offset the data keeps for
## two rows or for three.
func _show_notice(layout: UiLayoutData, lines: PackedStringArray, left: float, top: float) -> void:
	var holder: Control = get_node(NOTICE_NODE)
	UiNodeCanvas.clear(holder)
	holder.visible = not lines.is_empty()
	var font: Font = Assets.ui_font(NOTICE_SIZE)
	if lines.is_empty() or font == null:
		return
	var three: bool = lines.size() > NOTICE_ROWS
	var margin: float = float(layout.get_value(ROOT + ("noticeLineMargin3" if three else "noticeLineMargin"), 0))
	var offset: float = float(layout.get_value(ROOT + ("noticeOffsetT3" if three else "noticeOffsetT"), 5))
	holder.position = Vector2(left, top + offset)
	# The data writes a color ARGB, which Godot reads as RGBA.
	var argb: String = str(layout.get_value(ROOT + "font:notice/fontColor", "ffffffff"))
	var color: Color = Color.from_string(argb.substr(2) + argb.substr(0, 2), Color.WHITE)
	for index: int in lines.size():
		var baseline := Vector2(0, (NOTICE_SIZE + margin) * index + font.get_ascent(NOTICE_SIZE))
		UiNodeCanvas.text(holder, font, baseline, lines[index], NOTICE_SIZE, color)


## The frame from [param left] to [param right]: "w", "d" up to the centered tail "c", "d" again and "e", in the
## set [param with_notice] picks; the other set is hidden.
func _lay_out_frame(left: float, right: float, with_notice: bool) -> void:
	for set_index: int in 2:
		var pieces: Array[Array] = FRAME_PIECES if set_index == 0 else NOTICE_PIECES
		var shown: bool = with_notice == (set_index == 1)
		var w: TextureRect = get_node(NodePath(str(pieces[0][0])))
		var left_fill: Control = get_node(NodePath(str(pieces[1][0])))
		var tail: TextureRect = get_node(NodePath(str(pieces[2][0])))
		var right_fill: Control = get_node(NodePath(str(pieces[3][0])))
		var e: TextureRect = get_node(NodePath(str(pieces[4][0])))
		for piece: Control in [w, left_fill, tail, right_fill, e]:
			piece.visible = shown
		if not shown:
			continue
		w.position.x = left
		var inner_left: float = left + w.size.x
		var tail_left: float = -floorf(tail.size.x / 2.0)
		left_fill.position.x = inner_left
		left_fill.size.x = tail_left - inner_left
		tail.position.x = tail_left
		var after_tail: float = tail_left + tail.size.x
		right_fill.position.x = after_tail
		right_fill.size.x = right - e.size.x - after_tail
		e.position.x = right - e.size.x


static func _width(line: UiText, font_size: int) -> float:
	return (
		line.font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if line.font != null else 0.0
	)
