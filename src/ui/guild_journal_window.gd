## The guild's journal (decomp/spec/guild.md 21; UI/UserList.img/Guild/GuildJournal, 276 x 297): the guild's own
## history, newest first, in the text area (8, 34)-(250, 273) with a VScr4 bar at (254, 34), 239 long. Each day's
## rows sit under that day's "date" plate, whose date is drawn over it.
## Every line is preceded by the time of day it happened, and a day's rows sit under that day's plate.
## Nine kinds of line (SP 6106-6117), one of which carries two texts: kind 3's count is a reason flag, 1 for an
## expulsion and anything else for a member who left, and kinds 8 and 9 read differently the first time than they
## do afterwards.
## The page the server sends is what the window shows; its last row's id is the cursor the next page is asked
## from, which the bar reaching the bottom does ([method GuildClient.ask_journal]).
## Assumed: Arial 12 in black over the plate's own date in white, 16 px a line and a plate between days, rows cut
## to the area's width rather than wrapped (no capture shows a long one), and the window closing on Esc.
## Its scene (res://ui/<client>/GuildJournalWindow.tscn, made by [method build_extras]) holds the background, the
## rows' holder, the plate and date templates, the scroll bar and Close.
## It has no Esc of its own: it belongs to the user list, so Esc there closes the pair, and its X closes it
## alone.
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
## The day's own plate draws its date in the window's dark blue, past the bullet the art already carries, and
## every line under it starts with the time it happened in the gray the lists use for what is dimmed.
const DATE_COLOR := UiColors.TEXT_DARK
## The time each row happened at, in live's own gray rather than the lists' dimmed one (measured flat, with no
## antialiasing, on the 2026-12-09_21-15-08 capture).
const TIME_COLOR := Color8(0x71, 0x79, 0x82)
const FONT_SIZE: int = 12
const LINE_PITCH: float = 16.0
## The extra space a new row opens over the line before it. Measured on the 2026-12-09_21-15-08 capture, where a
## row's carried second line sits 16 px under its first and the next row's first line 19 px under that.
const ROW_GAP: float = 3.0
## Where a date sits inside its plate, clear of the bullet drawn into the art (M, measured on the plate itself).
## Measured on the 2026-12-09_21-15-08 capture, in the rows holder's own coordinates: a row's time and any line
## carried under it start 5 px in, the row's own text 42 px in, and a day's date 16 px into its plate.
const TEXT_LEFT: float = 4.0
const DATE_TEXT_AT := Vector2(15, 2)
## How far into a row its line starts, leaving the time its own column (M: the guide's capture puts the lines of
## a day in one column, so the time is not simply a prefix).
const TIME_COLUMN: float = 41.0
## How far short of the text area's own right edge a line stops. Live carries "%s increased the guild capacity
## to %d members." over at "capacity", which pins this between 8 and 54 px; 8 mirrors the area's own left inset.
## It is not this window's own number: the shortfall sits in the client's shared rich-text layout, which takes
## the rect's full width from the window and then keeps something back, so every box that wraps comes up short
## by the same amount. The guild contract brackets it at 14.5-16 px, which this bound contains. Whoever reads
## that layout should settle both at once rather than fit a second number here (M).
const RIGHT_MARGIN: float = 8.0
## What a drawn line is: the day's plate, a row with its time, or the rest of a row that did not fit.
const DATE_LINE: int = 0
const ROW_LINE: int = 1
const CARRIED_LINE: int = 2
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


## Where the line at [param index] sits, counted from the first line of the page: every line is a pitch apart,
## and a line that starts a row of its own opens the gap live leaves over it.
static func _get_line_top(lines: Array, index: int) -> float:
	var top: float = 0.0
	for walked: int in mini(index, lines.size()):
		top += LINE_PITCH
		if walked + 1 < lines.size() and int((lines[walked + 1] as Array)[0]) == ROW_LINE:
			top += ROW_GAP
			# The first row under a day's own plate is held off by that gap twice over.
			if int((lines[walked] as Array)[0]) == DATE_LINE:
				top += ROW_GAP
	return top


## The lines to draw, each [kind, time, text]: a date plate before each day's own rows, every row under it
## carrying the time it happened, and a row too long for its width going on over as many lines as it needs.
func _get_lines() -> Array:
	var lines: Array = []
	var day: String = ""
	var font: Font = Assets.ui_font(FONT_SIZE)
	var width: float = (get_node(ROWS) as Control).size.x - RIGHT_MARGIN if is_inside_tree() else 0.0
	for row: Variant in rows:
		var record: Dictionary = row
		var at: int = int(record.get("at", 0))
		var date: String = TextFormat.date(at)
		if date != day:
			day = date
			lines.append([DATE_LINE, "", date])
		var carried: PackedStringArray = wrap_line(get_line(record), font, width - TIME_COLUMN, width)
		for index: int in carried.size():
			lines.append([ROW_LINE if index == 0 else CARRIED_LINE, TextFormat.clock(at) if index == 0 else "",
				carried[index]])
	return lines


## [param text] broken into the lines it takes: the first fits [param first] (the time holds the rest of its row),
## the ones after it [param rest], since a carried line starts back at the row's own left. Whole words, and a word
## too long for a line of its own still takes one.
static func wrap_line(text: String, font: Font, first: float, rest: float) -> PackedStringArray:
	if font == null or first <= 0.0:
		return PackedStringArray([text])
	var lines := PackedStringArray()
	var left: String = text
	while not left.is_empty():
		var width: float = first if lines.is_empty() else rest
		if TextFormat.text_width(font, left, FONT_SIZE) <= width:
			lines.append(left)
			break
		var cut: int = left.length()
		while cut > 1 and TextFormat.text_width(font, left.left(cut), FONT_SIZE) > width:
			cut -= 1
		var space: int = left.left(cut).rfind(" ")
		if space > 0:
			cut = space
		lines.append(left.left(cut).strip_edges(false, true))
		left = left.substr(cut).strip_edges(true, false)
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
	var date_font: Font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	var plate: SpriteData = layout.get_canvas(ROOT + "date") if layout != null else null
	var page: int = _get_visible_rows()
	while _pool.size() < page:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(row)
		UiNodeCanvas.pooled_texture(row)
		UiNodeCanvas.pooled_text(row)
		UiNodeCanvas.pooled_text(row)
		_pool.append(row)
	for index: int in page:
		var row: Control = _pool[index]
		var picture: TextureRect = row.get_child(0)
		var time: UiText = row.get_child(1)
		var text: UiText = row.get_child(2)
		var line_index: int = _first + index
		if line_index >= lines.size():
			picture.visible = false
			time.visible = false
			text.visible = false
			continue
		var line: Array = lines[line_index]
		var kind: int = int(line[0])
		var at := Vector2(0, _get_line_top(lines, line_index) - _get_line_top(lines, _first))
		var baseline: float = font.get_ascent(FONT_SIZE)
		picture.visible = kind == DATE_LINE and plate != null
		if picture.visible:
			UiNodeCanvas.show_texture(picture, plate.texture, at)
		time.visible = kind == ROW_LINE
		if time.visible:
			UiNodeCanvas.show_text(
				time, font, at + Vector2(TEXT_LEFT, baseline), str(line[1]), FONT_SIZE, TIME_COLOR
			)
		# A carried line starts back at the row's own left, under its time.
		var text_at: Vector2 = DATE_TEXT_AT if kind == DATE_LINE else Vector2(
			TIME_COLUMN if kind == ROW_LINE else TEXT_LEFT, 0.0
		)
		# A day's own date is the one piece live writes bold and antialiased; its rows, times included, are the
		# plain aliased face (strokes measured at 2 px against the rows' 1 px on the same capture).
		UiNodeCanvas.show_text(
			text,
			date_font if kind == DATE_LINE else font,
			at + text_at + Vector2(0, baseline),
			str(line[2]),
			FONT_SIZE,
			DATE_COLOR if kind == DATE_LINE else TEXT_COLOR,
		)
	# The end of what is held is where the next page is asked for.
	if cursor > 0 and _first + page >= lines.size():
		ask_page()


## How many lines the text area has room for.
func _get_visible_rows() -> int:
	return int((get_node(ROWS) as Control).size.y / LINE_PITCH)

