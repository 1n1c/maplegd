## The guild's journal (decomp/spec/guild.md 21; UI/UserList.img/Guild/GuildJournal, 276 x 297): the guild's own
## history, newest first, in the text area (8, 34)-(250, 273) with a VScr4 bar at (254, 34), 239 long. Each day's
## rows sit under that day's "date" plate, whose date is drawn over it.
## Nine kinds of line (SP 6106-6117), one of which carries two texts: kind 3's count is a reason flag, 1 for an
## expulsion and anything else for a member who left, and kinds 8 and 9 read differently the first time than they
## do afterwards.
## The page the server sends is what the window shows; its last row's id is the cursor the next page is asked
## from, which the bar reaching the bottom does ([method GuildClient.ask_journal]).
## Assumed: Arial 12 in black over the plate's own date in white, 16 px a line and a plate between days, rows cut
## to the area's width rather than wrapped (no capture shows a long one), and the window closing on Esc.
## Its scene (res://ui/<client>/GuildJournalWindow.tscn, made by [method build_extras]) holds the background, the
## rows' holder, the plate and date templates, the scroll bar and Close.
class_name GuildJournalWindow
extends Control

const UI_NAME: String = "UserList"
const SCENE_NAME: String = "GuildJournalWindow"
const ROOT: String = "Guild/GuildJournal/"
## SP 6106-6117, in the order guild.md 21's table gives them.
const FOUNDED: String = "%s founded the guild."
const JOINED: String = "%s joined the guild."
const LEFT: String = "%s left the guild."
const EXPELLED: String = "%s was expelled from the guild."
const NEW_MASTER: String = "%s became the Guild Master."
const CAPACITY: String = "%s increased the guild capacity to %d members."
const DAYS: String = "The guild reached %d days since its founding."
const ANNIVERSARY: String = "The guild celebrated its %d-year anniversary."
const BOSS_FIRST: String = "The guild defeated %s for the first time."
const BOSS_AGAIN: String = "The guild defeated %s %d times in total. (Party: %s)"
const QUEST_FIRST: String = "The guild cleared %s for the first time."
const QUEST_AGAIN: String = "The guild cleared %s %d times in total. (Party: %s)"
const TEXT_COLOR := Color.BLACK
const DATE_COLOR := Color.WHITE
const FONT_SIZE: int = 12
const LINE_PITCH: float = 16.0
const DATE_PITCH: float = 20.0
const DATE_TEXT_AT := Vector2(8, 2)
const WINDOW_SIZE := Vector2(276, 297)
const SCROLL_WIDTH: float = 15.0
const BACKGROUND: NodePath = ^"Background"
const ROWS: NodePath = ^"Rows"
const SCROLL: NodePath = ^"Scroll"
const CLOSE: NodePath = ^"Close"

var layout: UiLayoutData
var guild_client: GuildClient
## The rows the window has, newest first, and the id the next page is asked from (0: no more).
var rows: Array = []
var cursor: int = 0
var _first: int = 0
var _asked: bool = false
## One pooled piece per line in view: its date plate and its text.
var _pool: Array[Control] = []


static func create() -> GuildJournalWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildJournalWindow
	if window == null:
		window = GuildJournalWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background, the rows' holder, the scroll bar and Close.
func build_extras() -> void:
	size = WINDOW_SIZE
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "backgrnd")
	background.name = String(BACKGROUND)
	add_child(background)
	var holder := Control.new()
	holder.name = String(ROWS)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2(art.get_vector(ROOT + "vector:text_lt"))
	holder.size = Vector2(art.get_vector(ROOT + "vector:text_rb")) - holder.position
	holder.clip_contents = true
	add_child(holder)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(art.get_vector(ROOT + "scroll:journal/lt"))
	scroll.size = Vector2(SCROLL_WIDTH, float(art.get_value(ROOT + "scroll:journal/length", 239)))
	add_child(scroll)
	var close: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:close")
	close.name = String(CLOSE)
	add_child(close)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	(get_node(CLOSE) as TextureButton).pressed.connect(queue_free)
	(get_node(SCROLL) as UiScrollBar).scrolled.connect(
		func(first: int) -> void:
			_first = first
			_show_rows(),
	)
	if guild_client != null:
		guild_client.journal_arrived.connect(_on_page)
		ask_page()
	refresh()


## Asks the server for the page after the ones already held (the first page while there are none).
func ask_page() -> void:
	if guild_client == null or _asked:
		return
	_asked = true
	guild_client.ask_journal(cursor)


## A page from the server: its rows go under the ones already shown, and its own cursor says whether more wait.
func _on_page(page: Array, next_cursor: int) -> void:
	_asked = false
	rows.append_array(page)
	cursor = next_cursor
	refresh()


func refresh() -> void:
	var lines: Array = _get_lines()
	(get_node(SCROLL) as UiScrollBar).set_range(lines.size(), _get_visible_rows(), _first)
	_show_rows()


## The lines to draw, each [kind, text]: a date plate before each day's own rows.
func _get_lines() -> Array:
	var lines: Array = []
	var day: String = ""
	for row: Variant in rows:
		var record: Dictionary = row
		var date: String = TextFormat.date(int(record.get("at", 0)))
		if date != day:
			day = date
			lines.append([true, date])
		lines.append([false, get_line(record)])
	return lines


## One journal row as its own line (guild.md 21's nine kinds).
static func get_line(row: Dictionary) -> String:
	var who: String = str(row.get("name", ""))
	var count: int = int(row.get("count", 0))
	var subject: String = str(row.get("subject", ""))
	var party: String = str(row.get("party", ""))
	match int(row.get("kind", 0)):
		GuildPackets.JOURNAL_FOUNDED:
			return FOUNDED % who
		GuildPackets.JOURNAL_JOINED:
			return JOINED % who
		GuildPackets.JOURNAL_GONE:
			# This kind's number is a reason, not a count.
			return (EXPELLED if count == GuildPackets.GONE_EXPELLED else LEFT) % who
		GuildPackets.JOURNAL_MASTER:
			return NEW_MASTER % who
		GuildPackets.JOURNAL_CAPACITY:
			return CAPACITY % [who, count]
		GuildPackets.JOURNAL_DAYS:
			return DAYS % count
		GuildPackets.JOURNAL_ANNIVERSARY:
			return ANNIVERSARY % count
		GuildPackets.JOURNAL_BOSS:
			return BOSS_FIRST % subject if count <= 1 else BOSS_AGAIN % [subject, count, party]
		GuildPackets.JOURNAL_PARTY_QUEST:
			return QUEST_FIRST % subject if count <= 1 else QUEST_AGAIN % [subject, count, party]
	return ""


## The lines of the page in view, each over a pooled piece; a date line draws its plate under its own text.
func _show_rows() -> void:
	var holder: Control = get_node(ROWS)
	var lines: Array = _get_lines()
	var font: Font = Assets.ui_font(FONT_SIZE)
	var plate: SpriteData = layout.get_canvas(ROOT + "date") if layout != null else null
	var page: int = _get_visible_rows()
	while _pool.size() < page:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(row)
		UiNodeCanvas.pooled_texture(row)
		UiNodeCanvas.pooled_text(row)
		_pool.append(row)
	for index: int in page:
		var row: Control = _pool[index]
		var picture: TextureRect = row.get_child(0)
		var text: UiText = row.get_child(1)
		var line_index: int = _first + index
		if line_index >= lines.size():
			picture.visible = false
			text.visible = false
			continue
		var line: Array = lines[line_index]
		var is_date: bool = bool(line[0])
		var at := Vector2(0, index * LINE_PITCH)
		picture.visible = is_date and plate != null
		if picture.visible:
			UiNodeCanvas.show_texture(picture, plate.texture, at)
		UiNodeCanvas.show_text(
			text,
			font,
			at + _get_text_at(is_date, font),
			str(line[1]),
			FONT_SIZE,
			DATE_COLOR if is_date else TEXT_COLOR,
		)
	# The end of what is held is where the next page is asked for.
	if cursor > 0 and _first + page >= lines.size():
		ask_page()


## Where a line's own baseline sits inside its row: a date inside its plate, a row's line on its own baseline.
static func _get_text_at(is_date: bool, font: Font) -> Vector2:
	var ascent: float = font.get_ascent(FONT_SIZE)
	return Vector2(DATE_TEXT_AT.x, DATE_TEXT_AT.y + ascent) if is_date else Vector2(0, ascent)


## How many lines the text area has room for.
func _get_visible_rows() -> int:
	return int((get_node(ROWS) as Control).size.y / LINE_PITCH)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
