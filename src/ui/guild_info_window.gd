## The guild's own page (decomp/spec/guild.md 4 and 17; UI/UserList.img/Guild/GuildInfo, 276 x 297): who the
## Guild Master is (SP 6174 "Master"), when the guild was founded (6175) and, only while its Guild Tag is live,
## when that runs out (6176); then the description (6177) over two rows and the three notice lines (6178
## "Notice %d"), each in the edit the data places and sizes, 150 characters each.
## The notice right is what makes the edits editable: without it the window only shows what is there, and
## Confirm sends all four at once ([method GuildClient.save_notice]), since the server takes them together.
## The labels stand in the middle of their plates and the values at their boxes' left, both centered down the
## box the data gives them; Confirm and Cancel are always drawn, Confirm lit only once a line differs from the
## record (2026-12-09 capture, the Guild Master's own window). Assumed: Arial 12, the window closing on Esc,
## and that a line typed back to what it was puts Confirm out again.
## Its scene (res://ui/<client>/GuildInfoWindow.tscn, made by [method build_extras]) holds the background, the
## labels and values, the three notice edits, the description edit with its scroll bar, and the three buttons.
class_name GuildInfoWindow
extends Control

const UI_NAME: String = "UserList"
const SCENE_NAME: String = "GuildInfoWindow"
const ROOT: String = "Guild/GuildInfo/"
## SP 6174-6178, the labels the window draws down its left side.
const MASTER: String = "Master"
const FOUNDED: String = "Founded"
const TAG_EXPIRES: String = "Guild Tag Expires"
const DESCRIPTION: String = "Description"
const NOTICE: String = "Notice %d"
const NOTICES: int = Guilds.NOTICE_LINES
## The labels are written on the plates the art already carries - the five pink ones and the notices' green -
## so they are white, the way the character card writes its own labels over the same pink. Arial 11 for them
## (the client makes one font for the lot, UIFont__Create_q at 0x14026EF65) and Arial 12 for the values it
## draws, which stand on the window's own parchment.
const LABEL_COLOR := Color.WHITE
## The drawn values are black on the window's own parchment: FontType 2 is Arial 12 0xFF000000, set at
## 0x142868B7C, as the labels' white is at 0x14286A782.
const VALUE_COLOR := Color.BLACK
const LABEL_SIZE: int = 11
const FONT_SIZE: int = 12
## Centering down a box goes on a line two pixels shorter than the font's own height - the leading the glyphs
## leave above their caps, which live doesn't count - and a half pixel falls downwards. Measured off every row
## of the 2026-12-09 capture, whose tall boxes (the tag's expiry, the description) are where it shows.
const LINE_TRIM: float = 2.0
const WINDOW_SIZE := Vector2(276, 297)
const SCROLL_WIDTH: float = 15.0
const BACKGROUND: NodePath = ^"Background"
const CONFIRM: NodePath = ^"Confirm"
const CANCEL: NodePath = ^"Cancel"
const CLOSE: NodePath = ^"Close"
const SCROLL: NodePath = ^"Scroll"
const DESCRIPTION_EDIT: NodePath = ^"Description"
const DESCRIPTION_ROWS_NODE: NodePath = ^"DescriptionRows"
## The description's own rows: as many as the data's maxRow, each one line of the edit's wrap.
const DESCRIPTION_ROW: float = 16.0
## Each row of the head: the vector pair that places it, its node's own name and its label.
const ROWS: Array[Array] = [
	["master", "Master", MASTER],
	["founded", "Founded", FOUNDED],
	["tagExpires", "TagExpires", TAG_EXPIRES],
]

var layout: UiLayoutData
var guild_client: GuildClient
## The four lines as the record holds them, which Confirm is weighed against.
var _written := PackedStringArray()


static func create() -> GuildInfoWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildInfoWindow
	if window == null:
		window = GuildInfoWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background, every label and value, the notice edits, the
## description edit with its bar, and Confirm / Cancel / Close.
func build_extras() -> void:
	size = WINDOW_SIZE
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "backgrnd")
	background.name = String(BACKGROUND)
	add_child(background)
	for row: Array in ROWS:
		var key: String = str(row[0])
		var node_name: String = str(row[1])
		add_child(_make_text(art, node_name + "Label", str(row[2]), "%s_label" % key))
		add_child(_make_text(art, node_name + "Value", "", "%s_value" % key, true))
	add_child(_make_text(art, "DescriptionLabel", DESCRIPTION, "description_label"))
	_add_description(art)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = _get_vector(art, "scroll:description/lt")
	scroll.size = Vector2(SCROLL_WIDTH, float(art.get_value(ROOT + "scroll:description/length", 36)))
	add_child(scroll)
	for index: int in NOTICES:
		var key: String = "notice%d" % (index + 1)
		var node_name: String = "Notice%d" % (index + 1)
		add_child(_make_text(art, node_name + "Label", NOTICE % (index + 1), "%s_label" % key))
		_add_edit(art, node_name, "edit:" + key)
	for entry: Array in [[CONFIRM, "confirm"], [CANCEL, "cancel"], [CLOSE, "close"]]:
		var button: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:" + str(entry[1]))
		button.name = String(entry[0])
		add_child(button)


func _get_vector(art: UiLayoutData, path: String) -> Vector2:
	return Vector2(art.get_vector(ROOT + path))


## The description's own box: a [TextEdit] wrapped at the data's maxLineWidth, showing only its caret, with the
## rows drawn over it as the Report window's details are (a TextEdit's own rows would clip the glyphs).
func _add_description(art: UiLayoutData) -> void:
	var left_top: Vector2 = _get_vector(art, "mledit:description/lt")
	var edit := TextEdit.new()
	edit.name = String(DESCRIPTION_EDIT)
	UiTheme.apply(edit, UiTheme.CARET_ONLY_TEXT_EDIT)
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.scroll_fit_content_height = false
	edit.position = left_top
	edit.size = _get_vector(art, "mledit:description/rb") - left_top
	add_child(edit)
	var rows := Control.new()
	rows.name = String(DESCRIPTION_ROWS_NODE)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.position = left_top
	add_child(rows)


## The description as its wrapped rows, drawn over the edit; made again on every change.
func _show_description() -> void:
	var edit: TextEdit = get_node(DESCRIPTION_EDIT)
	var holder: Control = get_node(DESCRIPTION_ROWS_NODE)
	UiNodeCanvas.clear(holder)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var row: int = 0
	var most: int = int(layout.get_value(ROOT + "mledit:description/maxRow", 2)) if layout != null else 2
	for line: int in edit.get_line_count():
		for part: String in edit.get_line_wrapped_text(line):
			if row >= most:
				return
			var baseline := Vector2(0, DESCRIPTION_ROW * row + font.get_ascent(FONT_SIZE))
			UiNodeCanvas.text(holder, font, baseline, part, FONT_SIZE, VALUE_COLOR)
			row += 1


## An edit over the rect the data gives [param key] (its "lt" / "rb" and its own length).
func _add_edit(art: UiLayoutData, edit_name: String, key: String) -> void:
	var left_top: Vector2 = _get_vector(art, key + "/lt")
	var edit := LineEdit.new()
	edit.name = edit_name
	UiTheme.apply(edit, UiTheme.HINT_EDIT)
	edit.max_length = int(art.get_value(ROOT + key + "/maxlen", 150))
	edit.position = left_top
	edit.size = _get_vector(art, key + "/rb") - left_top
	add_child(edit)


## One label or value in the box [param key] names ("vector:<key>_lt" and "_rb"). A label stands in the middle
## of the plate the art draws under it, across and down; a value starts at its box's left and stands in the
## middle of its height. The tall rows (the tag's expiry, the description) are where the two part ways: live
## centers their labels in the whole plate rather than hanging them from its top (2026-12-09 capture).
static func _make_text(art: UiLayoutData, text_name: String, text: String, key: String, value: bool = false) -> UiText:
	var label := UiText.new()
	label.name = text_name
	var height: int = FONT_SIZE if value else LABEL_SIZE
	label.font = Assets.ui_font(height)
	label.font_size = height
	label.color = VALUE_COLOR if value else LABEL_COLOR
	label.text = text
	var left_top := Vector2(art.get_vector(ROOT + "vector:%s_lt" % key))
	var box: Vector2 = Vector2(art.get_vector(ROOT + "vector:%s_rb" % key)) - left_top
	var across: float = 0.0
	if not value and label.font != null:
		across = floorf((box.x - TextFormat.text_width(label.font, text, height)) / 2.0)
	var line: float = label.font.get_height(height) - LINE_TRIM if label.font != null else 0.0
	var down: float = roundf((box.y - line) / 2.0) if label.font != null else 0.0
	label.position = left_top + Vector2(maxf(across, 0.0), maxf(down, 0.0))
	return label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	for edit: Node in get_children():
		if edit is LineEdit:
			TextFilter.guard(edit)
			(edit as LineEdit).text_changed.connect(
				func(_line: String) -> void:
					_update_confirm(),
			)
	(get_node(CLOSE) as TextureButton).pressed.connect(queue_free)
	(get_node(CANCEL) as TextureButton).pressed.connect(queue_free)
	(get_node(CONFIRM) as TextureButton).pressed.connect(_confirm)
	var description: TextEdit = get_node(DESCRIPTION_EDIT)
	TextFilter.guard(description)
	description.text_changed.connect(_show_description)
	description.text_changed.connect(_update_confirm)
	refresh()


## Fills the window from the guild the client holds, and locks the edits unless the rank may write a notice.
func refresh() -> void:
	if guild_client == null or not guild_client.has_guild():
		return
	var guild: Dictionary = guild_client.guild
	var master: Dictionary = guild_client.find_member(int(guild.get("master_id", 0)))
	var tag_live: bool = bool(guild.get("tag_live", false))
	var values: Array[String] = [
		str(master.get("name", "")),
		TextFormat.date(int(guild.get("founded", 0))),
		TextFormat.date(int(guild.get("tag_expires", 0))) if tag_live else "",
	]
	for index: int in ROWS.size():
		(get_node(str(ROWS[index][1]) + "Value") as UiText).text = values[index]
	# A guild with no tag never shows the expiry row at all (guild.md 17).
	(get_node("TagExpiresLabel") as CanvasItem).visible = tag_live
	var notices: Array = guild.get("notices", []) as Array
	for index: int in NOTICES:
		var edit: LineEdit = get_node("Notice%d" % (index + 1))
		edit.text = str(notices[index]) if index < notices.size() else ""
	(get_node(DESCRIPTION_EDIT) as TextEdit).text = str(guild.get("description", ""))
	_show_description()
	var may_write: bool = guild_client.can(Guilds.CAN_NOTICE)
	for edit: Node in get_children():
		if edit is LineEdit:
			(edit as LineEdit).editable = may_write
	(get_node(DESCRIPTION_EDIT) as TextEdit).editable = may_write
	_written = _get_written()
	_update_confirm()


## The four lines as the edits hold them now: the three notices and the description.
func _get_written() -> PackedStringArray:
	var written := PackedStringArray()
	for index: int in NOTICES:
		written.append((get_node("Notice%d" % (index + 1)) as LineEdit).text)
	written.append((get_node(DESCRIPTION_EDIT) as TextEdit).text)
	return written


## Confirm is lit only once the window holds something the record does not. Live greys it on a window just
## opened even for the Guild Master, who may write every line of it (2026-12-09 capture), so it answers to the
## change rather than to the rank; a rank that may not write can make no change and so never lights it.
func _update_confirm() -> void:
	(get_node(CONFIRM) as TextureButton).disabled = _get_written() == _written


## Sends the three notice lines and the description together, as the server takes them.
func _confirm() -> void:
	if guild_client == null:
		return
	var notices := PackedStringArray()
	for index: int in NOTICES:
		notices.append((get_node("Notice%d" % (index + 1)) as LineEdit).text)
	guild_client.save_notice(notices, (get_node(DESCRIPTION_EDIT) as TextEdit).text)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
