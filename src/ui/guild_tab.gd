## The user list's Guild tab (decomp/spec/guild.md; ui-drawing.md "Guild tab", build 2026-12-09;
## UI/UserList.img/Guild), in window coordinates — the page's own origin (7, 50) is already in the data's
## positions:
## - its bottom panel "layer:back_guild" (308 × 57) at (2, 330) under the two button rows: talk (24, 345),
##   journal (24, 364), invite (88, 345), leave (88, 364), promote (152, 345), demote (152, 364),
##   expel (216, 345) and transfer (216, 364), each taking its own place from its art;
## - the name plate "guild_name" at (8, 53) with the guild's own emblem at "guild_name_lt" (13, 58) and its name
##   19 px past that, the member count
##   "n/capacity" in the number font right-aligned at "member_count_rb" (259, 72) — no brackets, which the party
##   and buddy counts have — and the management button at the plate's right end;
## - the first notice line in its box "notice_lt"–"notice_rb" (12, 84)–(281, 97), with the notice button (the
##   pencil) at its right;
## - the member list (8, 102)–(289, 326): "list_head" (the NAME / JOB / LV / RANK header), then one 18 px row per
##   member over "list_body" with "list_selected" under the selected one, then "list_tail". A row draws the name
##   at (6, 3) cut to 88 px, the job at (101, 3) cut to 60, the level at (168, 3) and the rank's name at (208, 3)
##   cut to 68; its VScr4 bar is at (292, 102), 224 long;
## - with no guild, "no_guild" (Mariel) at (132, 112) and SP 6090 wrapped in (20, 196)–(292, 250), every button
##   off.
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
const EMBLEM_BACKGROUND: String = "EmblemBackground"
const EMBLEM_MARK: String = "EmblemMark"
## How far past the plate's own origin the name starts, leaving the emblem its square (M: 19 px, measured on the
## guild guide's capture of the live tab; the data carries no vector of its own for either).
const EMBLEM_GAP: float = 19.0
const NOTICE_LABEL: NodePath = ^"NoticeLine"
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
var _count_glyphs: Array[TextureRect] = []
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
	var plate_at := Vector2(layout.get_vector(ROOT + "guild_name_lt"))
	# The guild wears its own emblem at the head of its plate, with the name beside it.
	for part_name: String in [EMBLEM_BACKGROUND, EMBLEM_MARK]:
		var part := TextureRect.new()
		part.name = part_name
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.position = plate_at
		part.size = GuildEmblem.PART_SIZE
		add_child(part)
	var guild_name := UiText.new()
	guild_name.name = String(NAME_LABEL)
	guild_name.font = Assets.ui_font(NAME_FONT_SIZE)
	guild_name.font_size = NAME_FONT_SIZE
	guild_name.color = Color.BLACK
	guild_name.position = plate_at + Vector2(EMBLEM_GAP, 0)
	guild_name.size = Vector2(
		layout.get_vector(ROOT + "member_count_lt").x - plate_at.x - EMBLEM_GAP,
		NAME_FONT_SIZE,
	)
	guild_name.max_width = int(guild_name.size.x)
	add_child(guild_name)
	var notice_box := Rect2(
		Vector2(layout.get_vector(ROOT + "notice_lt")),
		Vector2(layout.get_vector(ROOT + "notice_rb") - layout.get_vector(ROOT + "notice_lt")),
	)
	var notice := UiText.new()
	notice.name = String(NOTICE_LABEL)
	notice.font = Assets.ui_font(FONT_SIZE)
	notice.font_size = FONT_SIZE
	notice.color = Color.BLACK
	notice.position = notice_box.position
	notice.size = Vector2(notice_box.size.x, FONT_SIZE)
	notice.max_width = int(notice_box.size.x)
	add_child(notice)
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
	(get_node(NAME_LABEL) as UiText).text = guild_client.get_guild_name() if in_guild else ""
	(get_node(NAME_LABEL) as UiText).visible = in_guild
	(get_node("NamePlate") as TextureRect).visible = in_guild
	GuildEmblem.show_on(
		get_node(EMBLEM_BACKGROUND),
		get_node(EMBLEM_MARK),
		guild_client.guild if in_guild else {},
		Vector2(_layout.get_vector(ROOT + "guild_name_lt")),
	)
	var notices: Array = guild_client.guild.get("notices", []) as Array
	var notice: UiText = get_node(NOTICE_LABEL)
	notice.text = str(notices[0]) if in_guild and not notices.is_empty() else ""
	notice.visible = in_guild
	(get_node("NoGuild") as TextureRect).visible = not in_guild
	_show_no_guild_line(in_guild)
	var scroll: UiScrollBar = get_node(SCROLL)
	scroll.set_range(members.size(), _get_visible_rows(), mini(scroll.first, maxi(members.size() - 1, 0)))
	scroll.visible = in_guild
	_show_count(in_guild)
	_show_rows()
	_update_buttons()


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
	var lines: Array[Array] = UiRichText.wrap(
		guild_client.get_no_guild_line(), Color.BLACK, _font, FONT_SIZE, holder.size.x, true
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


## "n/capacity" in the number font, right-aligned at "member_count_rb" — live draws no brackets around it.
func _show_count(in_guild: bool) -> void:
	var glyphs: Array[String] = []
	if in_guild:
		for digit: String in str(guild_client.get_members().size()):
			glyphs.append(digit)
		glyphs.append("slash")
		for digit: String in str(int(guild_client.guild.get("capacity", 0))):
			glyphs.append(digit)
	var textures: Array[Texture2D] = []
	var width: float = 0.0
	for glyph: String in glyphs:
		var canvas: SpriteData = _layout.get_canvas("number/" + glyph)
		if canvas != null:
			textures.append(canvas.texture)
			width += canvas.texture.get_width()
	var rows: Control = get_node(ROWS)
	while _count_glyphs.size() < textures.size():
		_count_glyphs.append(UiNodeCanvas.pooled_texture(rows))
	var right: Vector2 = Vector2(_layout.get_vector(ROOT + "member_count_rb")) - LIST_RECT.position
	var x: float = right.x - width
	for index: int in _count_glyphs.size():
		if index >= textures.size():
			_count_glyphs[index].visible = false
			continue
		var top: float = right.y - textures[index].get_height()
		UiNodeCanvas.show_texture(_count_glyphs[index], textures[index], Vector2(x, top))
		x += textures[index].get_width()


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
		"guild_management": in_guild and guild_client.can(Guilds.CAN_MANAGE),
		"guild_notice": in_guild and guild_client.can(Guilds.CAN_NOTICE),
	}
	for button_name: String in BUTTONS:
		(get_node(button_name.capitalize()) as TextureButton).disabled = not enabled[button_name]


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
