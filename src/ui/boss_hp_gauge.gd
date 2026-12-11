## The boss HP bar across the top of the screen (decomp/spec/mobs.md 15), live in Classic World since v3.0 turned it
## on in the data: King Slime (Kerning PQ) and Darkwood (the Road Home PQ) are the only two mobs that carry the
## `hpTagColor` / `hpTagBgcolor` the bar needs.
##
## The frame is four pieces of `UI/BossMobHP.img/MobGage` on an 800-wide band: the portrait plate `backgrnd` (35x37)
## at the left, `backgrnd2` (3x20) against it, the track `backgrnd3` (1x20) repeated, and `backgrnd4` (5x20) closing
## it. The track is [constant FRAME_WIDTH] less the plate's width, so 758 px, and the fill is that many slices times
## HP over max HP, starting [constant FILL_INSET] past the plate. Both colors index `Gage`, which holds 20 numbered
## pairs: `/0` (1x8) is the fill and `/1` (1x10) the empty track - `hpTagBgcolor` picks a `Gage` slice and not, as it
## looks like it might, one of the ten `backgrnd` images. `backgrnd5` through `backgrnd10` belong to the alternate
## gauge of a later version, which Classic World does not ship.
##
## The client draws the track one pixel at a time; this uses [TiledTextureRect], which repeats the same slice over a
## width and so takes the fill's width rather than a slice count.
##
## Live places the pieces by x only, and every piece's origin is (0, 0), so the vertical offsets here are assumptions
## [M]: the plate and the frame sit at the top of the band, and each `Gage` slice is centered in the 20-px track. So
## is the portrait's placement in its plate, and the name's - the trace has the boss's name on the gauge but not
## where. Whether the band centers on a screen wider than 800 px is also an assumption [M]; a live screenshot at a
## higher resolution would settle it.
class_name BossHpGauge
extends NodeCanvasControl

## Shown or hidden, for whatever else moves out of the gauge's way (the buff icons).
signal shown_changed(shown: bool)

const UI: String = "BossMobHP"
const PLATE: String = "MobGage/backgrnd"
const LEFT_CAP: String = "MobGage/backgrnd2"
const TRACK: String = "MobGage/backgrnd3"
const RIGHT_CAP: String = "MobGage/backgrnd4"
## `Gage/<color>/<0 fill, 1 empty>`.
const GAGE: String = "MobGage/Gage/%d/%d"
const PORTRAIT: String = "MobGage/Mob/%d"
## The portrait the client falls back to for a boss without its own (0x1416E758A).
const FALLBACK_PORTRAIT: int = 2220000
## The frame's width before the plate is taken off it (0x1416E7838).
const FRAME_WIDTH: int = 793
## The fill starts this far past the plate (0x1416E7EDA).
const FILL_INSET: int = 2
## The band the gauge is laid out on (0x1416E7139).
const BAND_WIDTH: float = 800.0
## `Gage` holds this many numbered slices; a color outside it draws no bar.
const GAGE_COLORS: int = 20
const NAME_FONT_SIZE: int = 12

## The boss on the gauge, 0 while it is hidden.
var template_id: int = 0
var _hp: int = 0
var _max_hp: int = 0
var _color: int = 0
var _bg_color: int = 0
var _boss_name: String = ""
var _plate: TextureRect
var _portrait: TextureRect
var _left_cap: TextureRect
var _track: TiledTextureRect
var _empty: TiledTextureRect
var _fill: TiledTextureRect
var _right_cap: TextureRect
var _name_label: UiText


## Shows [param template_id]'s bar at [param hp] of [param max_hp] in the two `Gage` colors, named
## [param boss_name]. HP at or below zero hides it instead, as the client's own show does (0x1416E6ED8).
func show_boss(
	template: int, hp: int, max_hp: int, color: int, bg_color: int, boss_name: String = ""
) -> void:
	if hp <= 0:
		hide_boss()
		return
	var was_shown: bool = template_id != 0
	template_id = template
	_hp = hp
	_max_hp = maxi(max_hp, 1)
	_color = color
	_bg_color = bg_color
	_boss_name = boss_name
	visible = true
	queue_repaint()
	if not was_shown:
		shown_changed.emit(true)


## Takes the bar off the screen (`CField__HideMobHPTag_q`).
func hide_boss() -> void:
	if template_id == 0:
		return
	template_id = 0
	_hp = 0
	_max_hp = 0
	visible = false
	queue_repaint()
	shown_changed.emit(false)


## How much of the bar is filled, 0 while the gauge is hidden.
func get_hp_ratio() -> float:
	return 0.0 if template_id == 0 else _hp / float(_max_hp)


## The gauge's own height: the plate is its tallest piece.
func get_band_height() -> float:
	var plate: SpriteData = _get_piece(PLATE)
	return plate.texture.get_size().y if plate != null and plate.texture != null else 0.0


func _build_canvas() -> void:
	_plate = UiNodeCanvas.pooled_texture(_canvas)
	_portrait = UiNodeCanvas.pooled_texture(_canvas)
	_left_cap = UiNodeCanvas.pooled_texture(_canvas)
	_track = TiledTextureRect.new()
	_canvas.add_child(_track)
	_empty = TiledTextureRect.new()
	_canvas.add_child(_empty)
	_fill = TiledTextureRect.new()
	_canvas.add_child(_fill)
	_right_cap = UiNodeCanvas.pooled_texture(_canvas)
	_name_label = UiNodeCanvas.pooled_text(_canvas)


func _repaint() -> void:
	for node: Control in [_plate, _portrait, _left_cap, _track, _empty, _fill, _right_cap, _name_label]:
		node.visible = false
	if template_id == 0:
		return
	var plate: SpriteData = _get_piece(PLATE)
	var left: SpriteData = _get_piece(LEFT_CAP)
	var track: SpriteData = _get_piece(TRACK)
	var right: SpriteData = _get_piece(RIGHT_CAP)
	if plate == null or left == null or track == null or right == null:
		return
	var plate_size: Vector2 = plate.texture.get_size()
	var bar_height: float = track.texture.get_size().y
	# The band is centered on the screen; the pieces run left to right from its left edge.
	var band_left: float = maxf((size.x - BAND_WIDTH) * 0.5, 0.0)
	var track_width: float = FRAME_WIDTH - plate_size.x
	_place(_plate, plate, Vector2(band_left, 0.0))
	_place(_left_cap, left, Vector2(band_left + plate_size.x, 0.0))
	_track.texture = track.texture
	_track.position = Vector2(band_left + plate_size.x + left.texture.get_size().x, 0.0)
	_track.size = Vector2(track_width, bar_height)
	_track.visible = true
	_place(
		_right_cap,
		right,
		Vector2(band_left + plate_size.x + left.texture.get_size().x + track_width, 0.0),
	)
	_lay_out_gauge(band_left, plate_size.x, track_width, bar_height)
	_lay_out_portrait(band_left, plate_size)
	_lay_out_name(band_left + plate_size.x, track_width, bar_height)


## The boss's name over the bar, centered on the track. [M]: the trace has the name on the gauge but not where it
## sits or in which font, so this is the UI's own font at [constant NAME_FONT_SIZE].
func _lay_out_name(track_left: float, track_width: float, bar_height: float) -> void:
	if _boss_name.is_empty():
		return
	var font: Font = Assets.ui_font(NAME_FONT_SIZE, false)
	if font == null:
		return
	var width: float = font.get_string_size(_boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
	UiNodeCanvas.show_text(
		_name_label,
		font,
		Vector2(track_left + (track_width - width) * 0.5, bar_height + font.get_ascent(NAME_FONT_SIZE)),
		_boss_name,
		NAME_FONT_SIZE,
		Color.WHITE,
	)


## The empty track and the fill over it, both one-pixel `Gage` slices centered in the bar's height.
func _lay_out_gauge(band_left: float, plate_width: float, track_width: float, bar_height: float) -> void:
	var fill_left: float = band_left + plate_width + FILL_INSET
	var empty: SpriteData = _get_gage(_bg_color, 1)
	if empty != null:
		var empty_height: float = empty.texture.get_size().y
		_empty.texture = empty.texture
		_empty.position = Vector2(fill_left, (bar_height - empty_height) * 0.5)
		_empty.size = Vector2(track_width, empty_height)
		_empty.visible = true
	var fill: SpriteData = _get_gage(_color, 0)
	if fill == null:
		return
	# The fill is as many one-pixel slices as the HP ratio covers of the track (0x1416E78C3).
	var slices: int = int(track_width * _hp / float(_max_hp))
	if slices <= 0:
		return
	var fill_height: float = fill.texture.get_size().y
	_fill.texture = fill.texture
	_fill.position = Vector2(fill_left, (bar_height - fill_height) * 0.5)
	_fill.size = Vector2(slices, fill_height)
	_fill.visible = true


## The boss's portrait on its plate, the client's 2220000 standing in for a boss without one.
func _lay_out_portrait(band_left: float, plate_size: Vector2) -> void:
	var portrait: SpriteData = _get_piece(PORTRAIT % template_id)
	if portrait == null:
		portrait = _get_piece(PORTRAIT % FALLBACK_PORTRAIT)
	if portrait == null or portrait.texture == null:
		return
	var portrait_size: Vector2 = portrait.texture.get_size()
	_place(
		_portrait,
		portrait,
		Vector2(band_left, 0.0) + (plate_size - portrait_size) * 0.5,
		false,
	)


func _place(node: TextureRect, piece: SpriteData, at: Vector2, use_origin: bool = true) -> void:
	node.texture = piece.texture
	node.position = at - (Vector2(piece.origin) if use_origin else Vector2.ZERO)
	node.size = piece.texture.get_size()
	node.visible = true


func _get_gage(color: int, row: int) -> SpriteData:
	if color < 1 or color > GAGE_COLORS:
		return null
	return _get_piece(GAGE % [color, row])


func _get_piece(path: String) -> SpriteData:
	var layout: UiLayoutData = Assets.ui_layout(UI)
	if layout == null:
		return null
	var piece: SpriteData = layout.get_canvas(path)
	return piece if piece != null and piece.texture != null else null
