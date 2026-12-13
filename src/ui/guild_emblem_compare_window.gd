## The new-emblem window (decomp/spec/guild.md 22; UI/Guild.img/guildEmblemRandom, 250 x 260): the emblem the
## guild had beside the one it just rolled, with the server's own message under them.
## It stands in front of everything until it is closed, and closing it tells the server so - the client sends that
## acknowledgement whatever the window was used for, since there is nothing here to decide.
## Assumed: Arial 12 black, the message wrapped at its box with each line centered in it, and Esc closing the
## window as Confirm does.
## Its scene (res://ui/<client>/GuildEmblemCompareWindow.tscn, made by [method build_extras]) holds the picture,
## the title, the two emblems and Confirm.
class_name GuildEmblemCompareWindow
extends Control

## The window was closed, however it was closed.
signal closed

const UI_NAME: String = GuildEmblem.UI_NAME
const SCENE_NAME: String = "GuildEmblemCompareWindow"
const ROOT: String = "guildEmblemRandom/"
## SP 6105, the line the clone's server sends with a rolled emblem.
const CREATED: String = "Your guild's new emblem has been created!"
const WINDOW_SIZE := Vector2(250, 260)
const TEXT_COLOR := Color.BLACK
## Written on the same scroll the contracts use, in the same bold antialiased face (the owner's reading of
## live; the contract's own was measured on the 2026-12-09_21-11-47 capture).
const FACE: String = "arial"
const FONT_SIZE: int = 12
const LINE_PITCH: float = 16.0
## What stands between the two emblems: the client draws this literal rather than any art (guild.md 22).
const ARROW: String = ">"
const ARROW_AT := Vector2(-8, 0)
const TITLE: NodePath = ^"Title"
const MESSAGE: NodePath = ^"Message"
const CONFIRM: NodePath = ^"Confirm"

var layout: UiLayoutData
## The emblem the guild had, and the one it has now.
var before: Dictionary = { }
var after: Dictionary = { }
## The server's own lines for this window (guild.md 22: the packet carries them).
var message: PackedStringArray = PackedStringArray()


static func create(message_lines: PackedStringArray, old: Dictionary, new: Dictionary) -> GuildEmblemCompareWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildEmblemCompareWindow
	if window == null:
		window = GuildEmblemCompareWindow.new()
		window.build_extras()
	window.message = message_lines
	window.before = old
	window.after = new
	return window


## Adds the window's nodes (saved with its scene): the picture, the title, both emblems' parts, the message's
## holder and Confirm.
func build_extras() -> void:
	size = WINDOW_SIZE
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	var title: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "title")
	title.name = String(TITLE)
	var title_art: SpriteData = art.get_canvas(ROOT + "title")
	title.position = -Vector2(title_art.origin) if title_art != null else Vector2.ZERO
	add_child(title)
	for side: String in ["Before", "After"]:
		for part: String in ["Background", "Mark"]:
			var rect := TextureRect.new()
			rect.name = side + part
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.size = GuildEmblem.PART_SIZE
			add_child(rect)
	var before_at := Vector2(art.get_vector(ROOT + "vector:compare_before"))
	var after_at := Vector2(art.get_vector(ROOT + "vector:compare_after"))
	var arrow := UiText.new()
	arrow.name = "Arrow"
	arrow.font = Assets.ui_font(FONT_SIZE, true, FACE, true)
	arrow.font_size = FONT_SIZE
	arrow.color = TEXT_COLOR
	arrow.text = ARROW
	arrow.position = Vector2((before_at.x + GuildEmblem.PART_SIZE.x + after_at.x) / 2.0, before_at.y) + ARROW_AT
	add_child(arrow)
	var holder := Control.new()
	holder.name = String(MESSAGE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2(art.get_vector(ROOT + "vector:message_lt"))
	holder.size = Vector2(art.get_vector(ROOT + "vector:message_rb")) - holder.position
	holder.clip_contents = true
	add_child(holder)
	var confirm: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:confirm")
	confirm.name = String(CONFIRM)
	add_child(confirm)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	var confirm: TextureButton = get_node(CONFIRM)
	confirm.pressed.connect(_close)
	# Its moused-over art is taller and sits higher, as the scroll's own buttons do.
	UiSceneBuilder.follow_own_origin(confirm, layout, ROOT + "button:confirm")
	GuildEmblem.show_on(
		get_node(^"BeforeBackground"),
		get_node(^"BeforeMark"),
		before,
		Vector2(layout.get_vector(ROOT + "vector:compare_before")),
	)
	GuildEmblem.show_on(
		get_node(^"AfterBackground"),
		get_node(^"AfterMark"),
		after,
		Vector2(layout.get_vector(ROOT + "vector:compare_after")),
	)
	_show_message()


## The server's lines, each centered across the message's own box.
func _show_message() -> void:
	var holder: Control = get_node(MESSAGE)
	UiNodeCanvas.clear(holder)
	var font: Font = Assets.ui_font(FONT_SIZE, true, FACE, true)
	if font == null:
		return
	var row: int = 0
	for line: String in message:
		for runs: Array in UiRichText.wrap_window(line, TEXT_COLOR, font, FONT_SIZE, holder.size.x):
			var shown: String = ""
			for run: Array in runs:
				shown += str(run[0])
			var width: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			UiNodeCanvas.text(
				holder,
				font,
				Vector2((holder.size.x - width) / 2.0, LINE_PITCH * row + font.get_ascent(FONT_SIZE)),
				shown,
				FONT_SIZE,
				TEXT_COLOR,
			)
			row += 1


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
