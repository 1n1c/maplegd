## The craft gauge over the crafting character (ui-windows.md 84 "Crafting"; UI/Crafting.img/Guage): Guage/1's
## frame at −origin with its 1 × 5 fill stretched from x 2, y 3 up to 36 px at [member progress] (the RE, audit
## P56-12), a width crop left to right at full height; [method finish] then shows Guage/2's frame and fill for
## flashTime, switches them off again and holds the finished Guage/1 for [constant HOLD_MS] before the gauge goes.
## Nothing fades: the client hides the layers outright. Its position is the top of the character's head (assumed).
## Its scene (res://ui/<client>/CraftingGauge.tscn, made by [method build_extras]) holds the frame and the fill.
class_name CraftingGauge
extends Control

const UI_NAME: String = "Crafting"
const SCENE_NAME: String = "CraftingGauge"
const FILL_AT := Vector2(2, 3)
const FILL_WIDTH: float = 36.0
const FLASH_MS: float = 300.0
## The wait between the flash going off and the gauge going, hard-coded in the client beside flashTime.
const HOLD_MS: float = 200.0
const FRAME: NodePath = ^"Frame"
const FILL: NodePath = ^"Fill"

## 0 … 1.
var progress: float = 0.0:
	set(value):
		progress = value
		_update()

var _layout: UiLayoutData
var _finishing: bool = false
var _flashing: bool = false


## The craft's end: bar 2 for [constant FLASH_MS], bar 1 again for [constant HOLD_MS], then gone.
func finish() -> void:
	if _finishing:
		return
	_finishing = true
	_flashing = true
	progress = 1.0
	var tween: Tween = create_tween()
	tween.tween_interval(FLASH_MS / 1000.0)
	tween.tween_callback(_stop_flash)
	tween.tween_interval(HOLD_MS / 1000.0)
	tween.tween_callback(queue_free)


func _stop_flash() -> void:
	_flashing = false
	_update()


static func create() -> CraftingGauge:
	var gauge := UiSceneBuilder.instantiate(SCENE_NAME) as CraftingGauge
	if gauge != null:
		return gauge
	gauge = CraftingGauge.new()
	gauge.build_extras()
	return gauge


## Adds the gauge's nodes (saved with its scene): the frame and the stretched fill.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var frame: TextureRect = UiSceneBuilder.make_canvas(layout, "Guage/1/graduation")
	frame.name = String(FRAME)
	add_child(frame)
	var fill: TextureRect = UiSceneBuilder.make_canvas(layout, "Guage/1/gauge")
	fill.name = String(FILL)
	var inner: SpriteData = layout.get_canvas("Guage/1/graduation")
	if inner != null:
		fill.position = -Vector2(inner.origin) + FILL_AT
	add_child(fill)


func _ready() -> void:
	_layout = Assets.ui_layout(UI_NAME)
	_update()


func _update() -> void:
	if _layout == null or not is_node_ready():
		return
	var bar: int = 2 if _flashing else 1
	var frame: SpriteData = _layout.get_canvas("Guage/%d/graduation" % bar)
	var fill: SpriteData = _layout.get_canvas("Guage/%d/gauge" % bar)
	var frame_rect: TextureRect = get_node(FRAME)
	var fill_rect: TextureRect = get_node(FILL)
	frame_rect.visible = frame != null and fill != null
	fill_rect.visible = frame_rect.visible
	if not frame_rect.visible:
		return
	frame_rect.texture = frame.texture
	frame_rect.position = -Vector2(frame.origin)
	frame_rect.size = frame.texture.get_size()
	var width: float = floorf(FILL_WIDTH * clampf(progress, 0.0, 1.0))
	fill_rect.visible = width > 0.0
	fill_rect.texture = fill.texture
	fill_rect.size = Vector2(width, fill.texture.get_height())
