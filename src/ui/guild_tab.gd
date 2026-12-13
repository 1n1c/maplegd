## The user list's Guild tab (decomp/spec/guild.md; ui-drawing.md "Guild tab", build 2026-12-09;
## UI/UserList.img/Guild), in window coordinates — the page's own origin (7, 50) is already in the data's
## positions:
## - its bottom panel "layer:back_guild" (308 × 57) at (2, 330) under the two button rows: talk (24, 345),
##   journal (24, 364), invite (88, 345), leave (88, 364), promote (152, 345), demote (152, 364),
##   expel (216, 345) and transfer (216, 364), each taking its own place from its art;
## - the name plate "guild_name" at (8, 53) with the guild's name at "guild_name_lt" (13, 58), the member count
##   "n/capacity" in the number font right-aligned at "member_count_rb" (259, 72) — no brackets, which the party
##   and buddy counts have — and the management button at the plate's right end;
## - the first notice line in its box "notice_lt"–"notice_rb" (12, 84)–(281, 97), with the notice button (the
##   pencil) at its right;
## - the member list (8, 102)–(289, 326): "list_head" (the NAME / JOB / LV / RANK header), then one 18 px row per
##   member over "list_body" with "list_selected" under the selected one, then "list_tail". A row draws the name
##   at (6, 3) cut to 88 px, the job at (101, 3) cut to 60, the level at (168, 3) and the rank's name at (208, 3)
##   cut to 68; its VScr4 bar is at (292, 102), 224 long;
## - with no guild, "no_guild" (Mariel) at (132, 112) and SP 6090 wrapped in (20, 196)–(292, 250); the plate,
##   the notice box and the list go, taking the management button and the pencil with them, and the bottom
##   panel's eight stay drawn but dead.
## A click selects a member, a click on empty list space clears the selection. The buttons follow the rank's own
## permissions (guild.md 4), which is why a Recruit sees only talk, journal and leave lit.
## Assumed: the name is drawn at 14 px, which is what the live plate measures; rows scroll 18 px a step.
## The list's nodes are made once on its "Rows" holder, as the Buddy tab's are.
class_name GuildTab
extends Control

## The player wants to say something to the guild (the chat input's own target).
signal chat_wanted
## One of the windows this tab opens: the journal, the info and notice editor, the authority grid.
signal journal_wanted
signal info_wanted
signal management_wanted
signal question_wanted(text: String, on_yes: Callable)
signal invite_wanted

## One member's row: the pieces under it and its four columns.
class RowView:
	var body: TextureRect
	var highlight: TextureRect
	var name_text: UiText
	var job: UiText
	var level: UiText
	var rank: UiText

	func _init(holder: Control) -> void:
		body = UiNodeCanvas.pooled_texture(holder)
		highlight = UiNodeCanvas.pooled_texture(holder)
		name_text = UiNodeCanvas.pooled_text(holder)
		job = UiNodeCanvas.pooled_text(holder)
		level = UiNodeCanvas.pooled_text(holder)
		rank = UiNodeCanvas.pooled_text(holder)

	func clear() -> void:
		for node: CanvasItem in [body, highlight, name_text, job, level, rank]:
			node.visible = false


const ROOT: String = "Guild/"
const PANEL: String = "layer:back_guild"
## The two that do not live on the bottom panel: one on the name plate, one beside the notice box.
const PLATE_BUTTONS: Array[String] = ["guild_management", "guild_notice"]
## The count's own ink, measured inside the plate's white box on the 2026-12-09_21-14-53 capture: the dark
## blue this window writes its labels in.
const COUNT_COLOR := UiColors.TEXT_DARK
const COUNT_SIZE: int = 12
## How much lower than the font box's own middle live sets the count, the same offset its management grid
## uses for every cell (measured on the 2026-12-09_21-14-47 capture).
const COUNT_DROP: float = 2.0
const NAME_PLATE: String = "guild_name"
const NO_GUILD_ART: String = "no_guild"
const LIST_RECT := Rect2(8, 102, 281, 224)
const ROW_HEIGHT: float = 18.0
const HEAD_HEIGHT: float = 21.0
const TAIL_HEIGHT: float = 6.0
const FONT_SIZE: int = 12
## The guild's own name, which is drawn larger than a row (M: the live plate measures about this).
const NAME_FONT_SIZE: int = 14
const SCROLL_LENGTH: int = 224
const BUTTONS: Array[String] = [
	"guild_talk",
	"guild_journal",
	"guild_invite",
	"guild_leave",
	"guild_promote",
	"guild_demote",
	"guild_expel",
	"guild_transfer",
	"guild_management",
	"guild_notice",
]
const NAME_LABEL: NodePath = ^"GuildName"
## The emblem drawn in front of the name, its box the same 17 x 17 the builder previews.
const EMBLEM_BACKGROUND: String = "EmblemBackground"
const EMBLEM_MARK: String = "EmblemMark"
## The gap the pen leaves between the emblem and the name it walks on to (guild.md, read in the client).
const EMBLEM_GAP: float = 3.0
## How far above the name's own top the emblem's box starts, so the two sit level on the plate.
const EMBLEM_RISE: float = 2.0
const NOTICE_HOLDER: NodePath = ^"NoticeBox"
const NOTICE_LINE_NAME: String = "NoticeLine"
const NOTICE_LABEL: NodePath = ^"NoticeBox/NoticeLine"
## The notice's three lines are joined by five spaces and crawl as one (guild.md "Notice", 0x141203530).
const NOTICE_JOIN: String = "     "
## One pixel every 30 ms, right to left, with no pause and no regard for how wide the text is. The clock is
## read rather than advanced, so a frame longer than 30 ms carries no debt and the crawl quantizes to the frame
## grid, exactly as live's does (about 30 px/s at 60 fps rather than the 33.3 the step alone would give).
const NOTICE_STEP_MS: int = 30
const NO_GUILD_LABEL: NodePath = ^"NoGuildText"
const ROWS: NodePath = ^"Rows"
const SCROLL: NodePath = ^"ScrollBar"
const COUNT_FORMAT: String = "%d/%d"

var guild_client: GuildClient
## The member whose row is selected (0: none).
var selected_id: int = 0

var _rows: Array[RowView] = []
var _head: TextureRect
var _tail: TextureRect
var _count_label: UiText = null
## The notice's crawl: how far its line has walked, how wide it measures, and when it last stepped.
var _notice_offset: float = 0.0
var _notice_width: float = 0.0
var _notice_stepped_ms: int = 0
var _layout: UiLayoutData
var _font: Font


## Adds the tab's nodes (saved with the window's scene).
func build_extras(layout: UiLayoutData) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = get_parent_control().size
	for entry: Array in [["Panel", PANEL], ["NamePlate", NAME_PLATE], ["NoGuild", NO_GUILD_ART]]:
		var piece: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + entry[1])
		piece.name = entry[0]
		piece.position = -Vector2(layout.get_canvas(ROOT + entry[1]).origin)
		add_child(piece)
	var rows := Control.new()
	rows.name = String(ROWS)
	rows.position = LIST_RECT.position
	rows.size = LIST_RECT.size
	rows.clip_contents = true
	add_child(rows)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = "VScr4"
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:list_scroll/lt"))
	scroll.size = Vector2(15, int(layout.get_value(ROOT + "scroll:list_scroll/length", SCROLL_LENGTH)))
	add_child(scroll)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name.capitalize()
		add_child(button)
	var guild_name := UiText.new()
	guild_name.name = String(NAME_LABEL)
	guild_name.font = Assets.ui_font(NAME_FONT_SIZE)
	guild_name.font_size = NAME_FONT_SIZE
	guild_name.color = Color.BLACK
	# v2.0.0 anchored the name centered at "guild_name_center" (120, 58); v3.0 deleted that node and put
	# "guild_name_lt" (13, 58) in its place, so the name sits at the plate's left on purpose. The guild's emblem
	# goes in front of it, in a 17 x 17 box at that same left, with the name starting where the box ends
	# (measured on the 2026-12-12_13-03-17 capture: the box spans y 56 to 73 and the name's ink starts at x 30).
	guild_name.position = Vector2(layout.get_vector(ROOT + "guild_name_lt"))
	guild_name.size = Vector2(
		layout.get_vector(ROOT + "member_count_lt").x - layout.get_vector(ROOT + "guild_name_lt").x,
		NAME_FONT_SIZE,
	)
	guild_name.max_width = int(guild_name.size.x)
	add_child(guild_name)
	for part_name: String in [EMBLEM_BACKGROUND, EMBLEM_MARK]:
		var part := TextureRect.new()
		part.name = part_name
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.visible = false
		add_child(part)
	var notice_box := Rect2(
		Vector2(layout.get_vector(ROOT + "notice_lt")),
		Vector2(layout.get_vector(ROOT + "notice_rb") - layout.get_vector(ROOT + "notice_lt")),
	)
	# The notice crawls inside its box, so it is drawn into a holder clipped to that box exactly, the way live
	# builds a 269 x 13 canvas for it and copies that over (guild.md "Notice", 0x14120455A).
	var notice_holder := Control.new()
	notice_holder.name = String(NOTICE_HOLDER)
	notice_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_holder.position = notice_box.position
	notice_holder.size = notice_box.size
	notice_holder.clip_contents = true
	add_child(notice_holder)
	var notice := UiText.new()
	notice.name = NOTICE_LINE_NAME
	notice.font = Assets.ui_font(FONT_SIZE)
	notice.font_size = FONT_SIZE
	notice.color = Color.BLACK
	# Live draws it at the box's top, not centered down its 13 px.
	notice.position = Vector2.ZERO
	notice_holder.add_child(notice)
	var empty := Control.new()
	empty.name = String(NO_GUILD_LABEL)
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty.position = Vector2(layout.get_vector(ROOT + "no_guild_text_lt"))
	empty.size = Vector2(layout.get_vector(ROOT + "no_guild_text_rb") - layout.get_vector(ROOT + "no_guild_text_lt"))
	add_child(empty)


func _ready() -> void:
	_layout = Assets.ui_layout(UserListWindow.UI_NAME)
	_font = Assets.ui_font(FONT_SIZE)
	var rows: Control = get_node(ROWS)
	_head = UiNodeCanvas.pooled_texture(rows)
	_tail = UiNodeCanvas.pooled_texture(rows)
	rows.gui_input.connect(_on_rows_input)
	(get_node(SCROLL) as UiScrollBar).scrolled.connect(
		func(_first: int) -> void:
			_show_rows(),
	)
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name.capitalize())
		button.pressed.connect(_on_button.bind(button_name))


## Redraws the whole tab: the plate, the notice, the list and every button's state.
func refresh() -> void:
	if not is_inside_tree() or guild_client == null or _layout == null:
		return
	var in_guild: bool = guild_client.has_guild()
	var members: Array = guild_client.get_members()
	if not in_guild:
		selected_id = 0
	var name_label: UiText = get_node(NAME_LABEL)
	name_label.text = guild_client.get_guild_name() if in_guild else ""
	name_label.visible = in_guild
	_show_emblem(in_guild, name_label)
	(get_node("NamePlate") as TextureRect).visible = in_guild
	_show_notice(in_guild)
	(get_node("NoGuild") as TextureRect).visible = not in_guild
	_show_no_guild_line(in_guild)
	var scroll: UiScrollBar = get_node(SCROLL)
	scroll.set_range(members.size(), _get_visible_rows(), mini(scroll.first, maxi(members.size() - 1, 0)))
	scroll.visible = in_guild
	_show_count(in_guild)
	_show_rows()
	_update_buttons()


## The guild's own emblem in front of its name, and the name pushed clear of it. A guild wearing none leaves the
## box empty and the name at the plate's own left.
func _show_emblem(in_guild: bool, name_label: UiText) -> void:
	var background: TextureRect = get_node(NodePath(EMBLEM_BACKGROUND))
	var mark: TextureRect = get_node(NodePath(EMBLEM_MARK))
	var left := Vector2(_layout.get_vector(ROOT + "guild_name_lt"))
	var held: Dictionary = guild_client.guild if in_guild else { }
	var worn: bool = in_guild and int(held.get("background", 0)) > 0
	if not worn:
		background.visible = false
		mark.visible = false
		name_label.position.x = left.x
		return
	GuildEmblem.show_on(background, mark, held, Vector2(left.x, left.y - EMBLEM_RISE))
	# The pen walks on by the emblem's own width and a 3 px gap (guild.md: lt.x + width + 3, 0x141204142).
	var worn_width: float = GuildEmblem.PART_SIZE.x
	if background.texture != null:
		worn_width = float(background.texture.get_width())
	name_label.position.x = left.x + worn_width + EMBLEM_GAP


## The notice crawling across its box: the three lines joined into one, stepped a pixel at a time.
##
## It runs whatever the text measures - live compares nothing against the box's width - and only a notice that
## differs from the one already crawling starts over, so re-receiving the same one does not jerk it back.
func _show_notice(in_guild: bool) -> void:
	var holder: Control = get_node(NOTICE_HOLDER)
	var line: UiText = get_node(NOTICE_LABEL)
	var joined: String = ""
	if in_guild:
		var written: PackedStringArray = []
		for notice: Variant in (guild_client.guild.get("notices", []) as Array):
			if not str(notice).is_empty():
				written.append(str(notice))
		joined = NOTICE_JOIN.join(written)
	holder.visible = in_guild and not joined.is_empty()
	if joined == line.text:
		return
	line.text = joined
	_notice_width = TextFormat.text_width(line.font, joined, FONT_SIZE)
	# A notice that has just changed starts off the box's right edge and walks in.
	_notice_offset = holder.size.x
	_notice_stepped_ms = Time.get_ticks_msec()
	line.position.x = _notice_offset


## Walks the notice one pixel left every 30 ms, putting it back at the box's right edge once its last pixel has
## left on the other side. [param now_ms] is the clock it reads; the stored time is set to it rather than
## advanced by the step, as live's is, so a long frame carries no debt.
##
## It walks only while the Guild tab is the selected one, which is this node's own visibility (guild.md
## "Notice" 6, read in the client). Another tab leaves the offset and the last step's time where they are, so
## coming back carries on from there - one step at once, the wait being long past, then the usual cadence.
func step_notice(now_ms: int) -> void:
	if not visible:
		return
	var holder: Control = get_node_or_null(NOTICE_HOLDER)
	if holder == null or not holder.visible:
		return
	if now_ms - _notice_stepped_ms < NOTICE_STEP_MS:
		return
	var now: int = now_ms
	_notice_stepped_ms = now
	_notice_offset -= 1.0
	if _notice_offset < -_notice_width:
		_notice_offset = holder.size.x
	(get_node(NOTICE_LABEL) as UiText).position.x = _notice_offset


func _process(_delta: float) -> void:
	step_notice(Time.get_ticks_msec())


## How many rows the list has room for under its head.
func _get_visible_rows() -> int:
	return int((LIST_RECT.size.y - HEAD_HEIGHT - TAIL_HEIGHT) / ROW_HEIGHT)


## The member the row at [param index] shows, empty past the end.
func _get_member(index: int) -> Dictionary:
	var members: Array = guild_client.get_members()
	return members[index] as Dictionary if index >= 0 and index < members.size() else { }


## Draws the rows in sight, from the scroll bar's first.
func _show_rows() -> void:
	var rows: Control = get_node(ROWS)
	var in_guild: bool = guild_client.has_guild()
	var members: Array = guild_client.get_members()
	var first: int = (get_node(SCROLL) as UiScrollBar).first
	var shown: int = mini(_get_visible_rows(), maxi(members.size() - first, 0)) if in_guild else 0
	if in_guild:
		_show_canvas(_head, ROOT + "list_head", Vector2.ZERO)
	else:
		_head.visible = false
	while _rows.size() < shown:
		_rows.append(RowView.new(rows))
	for index: int in _rows.size():
		if index >= shown:
			_rows[index].clear()
			continue
		_show_row(_rows[index], members[first + index] as Dictionary, HEAD_HEIGHT + ROW_HEIGHT * index)
	if in_guild:
		_show_canvas(_tail, ROOT + "list_tail", Vector2(0, HEAD_HEIGHT + ROW_HEIGHT * shown))
	else:
		_tail.visible = false


## One member's row at [param top]: its stripe, the selection under it and the four columns.
func _show_row(row: RowView, member: Dictionary, top: float) -> void:
	_show_canvas(row.body, ROOT + "list_body", Vector2(0, top))
	var selected: bool = int(member.get("character_id", 0)) == selected_id
	if selected:
		_show_canvas(row.highlight, ROOT + "list_selected", Vector2(2, top))
	else:
		row.highlight.visible = false
	var online: bool = int(member.get("channel", Guilds.OFFLINE)) != Guilds.OFFLINE
	var color: Color = Color.WHITE if selected else (Color.BLACK if online else UiColors.TEXT_DISABLED)
	var at := Vector2(0, top + float(_layout.get_value(ROOT + "Member/marginY", 3)))
	_show_column(row.name_text, str(member.get("name", "")), "name", "nameWidth", at, color)
	var job: String = str(CharacterStats.JOB_NAMES.get(int(member.get("job", 0)), ""))
	_show_column(row.job, job, "job", "jobWidth", at, color)
	_show_column(row.level, str(int(member.get("level", 0))), "level", "", at, color)
	var rank: String = guild_client.get_rank_name(int(member.get("rank", Guilds.JOIN_RANK)))
	_show_column(row.rank, rank, "rank", "rankWidth", at, color)


## One column of a row: at the column's own x, cut to the width the data gives it.
func _show_column(label: UiText, text: String, column: String, width_key: String, at: Vector2, color: Color) -> void:
	var left: float = float(_layout.get_vector(ROOT + "Member/" + column).x)
	var width: float = float(_layout.get_value(ROOT + "Member/" + width_key, 0)) if not width_key.is_empty() else 0.0
	var shown: String = TextFormat.cut_to_width(text, _font, FONT_SIZE, width) if width > 0.0 else text
	UiNodeCanvas.show_text(
		label, _font, Vector2(left, at.y + _font.get_ascent(FONT_SIZE)), shown, FONT_SIZE, color
	)


func _show_canvas(shown_rect: TextureRect, path: String, at: Vector2) -> void:
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null:
		UiNodeCanvas.show_texture(shown_rect, canvas.texture, at)


## SP 6090 in the middle of the empty tab, wrapped to its box and each line centered in it.
func _show_no_guild_line(in_guild: bool) -> void:
	var holder: Control = get_node(NO_GUILD_LABEL)
	UiNodeCanvas.hide_from(holder, 0)
	if in_guild:
		return
	var lines: Array[Array] = UiRichText.wrap_window(
		guild_client.get_no_guild_line(), Color.BLACK, _font, FONT_SIZE, holder.size.x
	)
	var line_height: float = _font.get_height(FONT_SIZE)
	for index: int in lines.size():
		var text: String = ""
		for run: Variant in lines[index]:
			text += str((run as Array)[0]) if run is Array else str(run)
		var width: float = TextFormat.text_width(_font, text, FONT_SIZE)
		var label: UiText = UiNodeCanvas.pooled_text(holder)
		UiNodeCanvas.show_text(
			label,
			_font,
			Vector2(floorf((holder.size.x - width) / 2.0), line_height * index + _font.get_ascent(FONT_SIZE)),
			text,
			FONT_SIZE,
			Color.BLACK,
		)


## "n/capacity", centered in the box "member_count_lt" - "member_count_rb" draws. The Guild tab writes this
## as text, not from the
## "number/*" art the buddy and party lists use for their own bracketed counts: live's digits stand 9 px tall
## against that art's 7, with 1 px strokes and no antialiasing, in the dark blue of the window's labels
## (measured on the 2026-12-09_21-14-47 capture, 2x).
func _show_count(in_guild: bool) -> void:
	if _count_label == null:
		_count_label = UiNodeCanvas.pooled_text(self)
	if not in_guild:
		_count_label.visible = false
		return
	var font: Font = Assets.ui_font(COUNT_SIZE)
	var shown: String = "%d/%d" % [guild_client.get_members().size(), int(guild_client.guild.get("capacity", 0))]
	var width: float = TextFormat.text_width(font, shown, COUNT_SIZE)
	var left_top := Vector2(_layout.get_vector(ROOT + "member_count_lt"))
	var right_bottom := Vector2(_layout.get_vector(ROOT + "member_count_rb"))
	var box: Vector2 = right_bottom - left_top
	# Centered in its box, across and down, rather than pushed against either edge.
	var at := Vector2(
		left_top.x + floorf((box.x - width) / 2.0),
		left_top.y + floorf((box.y - font.get_height(COUNT_SIZE)) / 2.0) + font.get_ascent(COUNT_SIZE) + COUNT_DROP,
	)
	UiNodeCanvas.show_text(_count_label, font, at, shown, COUNT_SIZE, COUNT_COLOR)


## Each button follows the rank's own permissions, and the ones about a member need one selected (guild.md 4).
func _update_buttons() -> void:
	var in_guild: bool = guild_client.has_guild()
	var picked: bool = in_guild and not guild_client.find_member(selected_id).is_empty()
	var others: bool = picked and selected_id != guild_client.field.get_own_character_id()
	var enabled: Dictionary[String, bool] = {
		"guild_talk": in_guild,
		"guild_journal": in_guild,
		"guild_invite": in_guild and guild_client.can(Guilds.CAN_INVITE),
		"guild_leave": in_guild and not guild_client.is_master(),
		"guild_promote": others and guild_client.can(Guilds.CAN_CHANGE_RANK),
		"guild_demote": others and guild_client.can(Guilds.CAN_CHANGE_RANK),
		"guild_expel": others and guild_client.can(Guilds.CAN_EXPEL),
		"guild_transfer": others and guild_client.is_master(),
		# The management button opens a grid that greys whatever the rank may not change, so the button itself
		# is not gated: a live capture of a guild with no Officers (2026-12-09_21-14-53) has a Recruit, with
		# no rights at all, seeing MANAGE lit beside a greyed INVITE, PROMOTE, DEMOTE, EXPEL and TRANSFER.
		"guild_management": in_guild,
		"guild_notice": in_guild and guild_client.can(Guilds.CAN_NOTICE),
	}
	for button_name: String in BUTTONS:
		var button: TextureButton = get_node(button_name.capitalize())
		# The bottom panel's eight are drawn at every moment and merely go dead without a guild, while the two
		# that sit on the plate and the notice box leave with them - there is no MANAGE and no pencil to press
		# when there is nothing for them to open (live, the Guild tab captured in both states on 2026-12-09).
		button.visible = in_guild or not PLATE_BUTTONS.has(button_name)
		button.disabled = not enabled[button_name]


## A click picks the member under it, or clears the selection off the rows.
func _on_rows_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var index: int = int((click.position.y - HEAD_HEIGHT) / ROW_HEIGHT)
	if click.position.y < HEAD_HEIGHT:
		index = -1
	else:
		index += (get_node(SCROLL) as UiScrollBar).first
	var member: Dictionary = _get_member(index)
	selected_id = int(member.get("character_id", 0))
	refresh()


func _on_button(button_name: String) -> void:
	var picked: String = str(guild_client.find_member(selected_id).get("name", ""))
	match button_name:
		"guild_talk":
			chat_wanted.emit()
		"guild_journal":
			journal_wanted.emit()
		"guild_invite":
			invite_wanted.emit()
		"guild_leave":
			question_wanted.emit(
				GuildClient.LEAVE_CONFIRM % guild_client.get_guild_name(), guild_client.leave
			)
		"guild_promote":
			guild_client.change_rank(selected_id, GuildPackets.PROMOTE)
		"guild_demote":
			guild_client.change_rank(selected_id, GuildPackets.DEMOTE)
		"guild_expel":
			question_wanted.emit(
				GuildClient.EXPEL_CONFIRM % picked, guild_client.expel.bind(selected_id)
			)
		"guild_transfer":
			question_wanted.emit(
				GuildClient.MASTER_CONFIRM % picked, guild_client.transfer_master.bind(selected_id)
			)
		"guild_management":
			management_wanted.emit()
		"guild_notice":
			info_wanted.emit()
