## The guild's authority grid (decomp/spec/guild.md 4; UI/UserList.img/Guild/GuildManagement, 535 x 250): the
## five ranks across the top and the six rights down the side, a check box where a rank holds a right.
## The grid starts at (9, 32); the left column is 117 px wide, each rank's 80, the header 19 px tall, the rank
## name row 37 and every right's row 20. The header reads "Authority" (SP 6179) over "Rank Name" (6181) with
## "Rank %d" (6180) over each column, and the rows are "Invite", "Promote / Demote", "Expel", "Notice",
## "Emblem" and "Management" (6183-6188). Rank 1 is the Guild Master, whose rights are its own and never change.
## Each rank carries its own edit button under its name, which renames it through [GuildRenameRankWindow]
## (SP 6182). Confirm stays grey until the grid differs from the record.
## Confirm sends the five names and the five masks together ([method GuildClient.save_ranks]); Cancel and Close
## drop the lot.
## Assumed (guild.md 4 says the row order is solid but not which bit drives which row): the rows are read in
## [constant Guilds.PERMISSION_BITS] order, Arial 12 in black, and the window closes on Esc.
## Its scene (res://ui/<client>/GuildManagementWindow.tscn, made by [method build_extras]) holds the background,
## the header and row labels, a name button per rank, a check box per cell, and the four buttons.
class_name GuildManagementWindow
extends Control

const UI_NAME: String = "UserList"
const SCENE_NAME: String = "GuildManagementWindow"
const ROOT: String = "Guild/GuildManagement/"
## SP 6179-6181 and 6183-6188.
const AUTHORITY: String = "Authority"
const RANK_NAME: String = "Rank Name"
const RANK: String = "Rank %d"
const RIGHTS: Array[String] = ["Invite", "Promote / Demote", "Expel", "Notice", "Emblem", "Management"]
## Measured off the live window (2026-12-09_21-15-21, 2x): the header row writes white on its blue, the labels
## down the left in a dark navy, and each rank's own name in black. All of it is bold and antialiased.
const HEADER_COLOR := Color.WHITE
const LABEL_COLOR := Color8(0x24, 0x47, 0x6B)
const TEXT_COLOR := Color.BLACK
const FONT_SIZE: int = 12
const WINDOW_SIZE := Vector2(535, 250)
## Where a cell starts and how wide it is, kept on its own text so a new name can be centered again.
const CELL_LEFT: StringName = &"cell_left"
const CELL_WIDTH: StringName = &"cell_width"
## How much lower than the font box's own middle the live grid sets its text, measured across both row
## heights on the 2026-12-09_21-15-21 capture: the same offset in the 20 px rows and the 37 px name row.
const CELL_NUDGE: float = 1.5
const CELL_TOP: StringName = &"cell_top"
const CELL_HEIGHT: StringName = &"cell_height"
## The name row holds the rank's name over its own edit button, so the name takes the top of it.
const NAME_HEIGHT: float = 17.0
const EDIT_GAP: float = 2.0
const BACKGROUND: NodePath = ^"Background"
const CONFIRM: NodePath = ^"Confirm"
const CANCEL: NodePath = ^"Cancel"
const CLOSE: NodePath = ^"Close"

var layout: UiLayoutData
var guild_client: GuildClient
## The names and masks as the window has them, which only Confirm sends.
var rank_names := PackedStringArray(["", "", "", "", ""])
var rank_masks := PackedInt32Array([0, 0, 0, 0, 0])


static func create() -> GuildManagementWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildManagementWindow
	if window == null:
		window = GuildManagementWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the background, the headers, a name button per rank, a check
## box per right and rank, and Confirm / Cancel / Close / Edit.
func build_extras() -> void:
	size = WINDOW_SIZE
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "backgrnd")
	background.name = String(BACKGROUND)
	add_child(background)
	var grid := Vector2(art.get_vector(ROOT + "vector:grid_lt"))
	var label_width: float = float(art.get_value(ROOT + "labelWidth", 117))
	var column: float = float(art.get_value(ROOT + "columnWidth", 80))
	var header: float = float(art.get_value(ROOT + "headerHeight", 19))
	var name_row: float = float(art.get_value(ROOT + "nameRowHeight", 37))
	var row: float = float(art.get_value(ROOT + "rowHeight", 20))
	add_child(_make_text("Authority", AUTHORITY, grid, label_width, header, HEADER_COLOR))
	add_child(
		_make_text("RankNameLabel", RANK_NAME, grid + Vector2(0, header), label_width, name_row, LABEL_COLOR)
	)
	for rank: int in Guilds.RANKS:
		var left: float = grid.x + label_width + column * rank
		add_child(
			_make_text(
				"Rank%dHeader" % (rank + 1), RANK % (rank + 1), Vector2(left, grid.y), column, header, HEADER_COLOR
			)
		)
		add_child(
			_make_text("Rank%dName" % (rank + 1), "", Vector2(left, grid.y + header), column, NAME_HEIGHT)
		)
		# Each rank carries its own edit button, under its name (the guild guide's 2026-12-09 capture).
		var edit: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:edit")
		edit.name = "Edit%d" % (rank + 1)
		edit.position = Vector2(
			left + (column - edit.size.x) / 2.0, grid.y + header + NAME_HEIGHT + EDIT_GAP
		)
		add_child(edit)
		for right: int in RIGHTS.size():
			var box := UiCheckBox.new()
			box.name = "Rank%dRight%d" % [rank + 1, right]
			box.position = Vector2(
				left + (column - box.size.x) / 2.0,
				grid.y + header + name_row + row * right + (row - box.size.y) / 2.0,
			)
			add_child(box)
	for right: int in RIGHTS.size():
		add_child(
			_make_text(
				"Right%dLabel" % right,
				RIGHTS[right],
				grid + Vector2(0, header + name_row + row * right),
				label_width,
				row,
				LABEL_COLOR,
			)
		)
	for entry: Array in [[CONFIRM, "confirm"], [CANCEL, "cancel"], [CLOSE, "close"]]:
		var button: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:" + str(entry[1]))
		button.name = String(entry[0])
		add_child(button)


## A cell's own text, centered across [param width] and down [param height] as the live grid centers every one.
static func _make_text(
	text_name: String, text: String, at: Vector2, width: float, height: float, color: Color = TEXT_COLOR
) -> UiText:
	var label := UiText.new()
	label.name = text_name
	label.set_meta(CELL_LEFT, at.x)
	label.set_meta(CELL_WIDTH, width)
	label.set_meta(CELL_TOP, at.y)
	label.set_meta(CELL_HEIGHT, height)
	label.font = Assets.ui_font(FONT_SIZE, true, "arial", true)
	label.font_size = FONT_SIZE
	label.color = color
	label.text = text
	label.position = at
	label.size = Vector2(width, height)
	_center_text(label)
	return label


## Centers [param label] in the cell it was given, across and down: the live grid puts every one of them in the
## middle of its box, measured on the 2026-12-09_21-15-21 capture, where the rows' own text sits 4 px lower than
## a top-aligned one would and the taller Rank Name row's 11 px lower.
static func _center_text(label: UiText) -> void:
	var cell: float = float(label.get_meta(CELL_WIDTH, label.size.x))
	var left: float = float(label.get_meta(CELL_LEFT, label.position.x))
	label.position.x = left + (cell - TextFormat.text_width(label.font, label.text, label.font_size)) / 2.0
	var height: float = float(label.get_meta(CELL_HEIGHT, label.size.y))
	var top: float = float(label.get_meta(CELL_TOP, label.position.y))
	label.position.y = floorf(top + (height - label.font.get_height(label.font_size)) / 2.0 + CELL_NUDGE)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	for path: NodePath in [CLOSE, CANCEL]:
		(get_node(path) as TextureButton).pressed.connect(queue_free)
	(get_node(CONFIRM) as TextureButton).pressed.connect(_confirm)
	for rank: int in Guilds.RANKS:
		(get_node("Edit%d" % (rank + 1)) as TextureButton).pressed.connect(_rename_rank.bind(rank + 1))
		for right: int in RIGHTS.size():
			var box: UiCheckBox = get_node("Rank%dRight%d" % [rank + 1, right])
			box.clicked.connect(_on_clicked.bind(rank, right))
	refresh()


## Fills the grid from the guild the client holds. The Guild Master's own rank is shown but never changed.
func refresh() -> void:
	if guild_client == null or not guild_client.has_guild():
		return
	rank_names = PackedStringArray(guild_client.guild.get("rank_names", []))
	rank_masks = PackedInt32Array(guild_client.guild.get("rank_masks", []))
	# The Management right opens the window; changing what it holds is the Master's alone. Live showed an Officer
	# of a guild whose Officers hold that right the whole grid in its disabled faces, buttons included.
	var may_change: bool = guild_client.is_master()
	for rank: int in Guilds.RANKS:
		var name_text: UiText = get_node("Rank%dName" % (rank + 1))
		name_text.text = guild_client.get_rank_name(rank + 1)
		_center_text(name_text)
		for right: int in RIGHTS.size():
			var box: UiCheckBox = get_node("Rank%dRight%d" % [rank + 1, right])
			box.checked = (int(rank_masks[rank]) & Guilds.PERMISSION_BITS[right]) != 0
			# The Master holds everything, by the rule rather than by the record.
			box.disabled = not may_change or rank + 1 == Guilds.MASTER_RANK
	for rank: int in Guilds.RANKS:
		(get_node("Edit%d" % (rank + 1)) as TextureButton).disabled = not may_change
	_show_confirm()


## Confirm only lives while the grid says something the record does not (live greys it out otherwise), which is
## also what keeps an unchanged grid from being sent at all.
func _show_confirm() -> void:
	var held_names := PackedStringArray(guild_client.guild.get("rank_names", []))
	var held_masks := PackedInt32Array(guild_client.guild.get("rank_masks", []))
	var unchanged: bool = rank_names == held_names and rank_masks == held_masks
	(get_node(CONFIRM) as TextureButton).disabled = unchanged or not guild_client.is_master()


## A box clicked: the rank keeps or loses that right, in the window's own copy until Confirm sends it.
func _on_clicked(rank: int, right: int) -> void:
	var box: UiCheckBox = get_node("Rank%dRight%d" % [rank + 1, right])
	box.checked = not box.checked
	var mask: int = int(rank_masks[rank])
	rank_masks[rank] = mask | Guilds.PERMISSION_BITS[right] if box.checked else mask & ~Guilds.PERMISSION_BITS[right]
	_show_confirm()


## Renames [param renamed_rank] in its own box (SP 6182), which every rank's own button opens.
func _rename_rank(renamed_rank: int) -> void:
	var window: GuildRenameRankWindow = GuildRenameRankWindow.create(
		renamed_rank, rank_names[renamed_rank - 1] if renamed_rank - 1 < rank_names.size() else ""
	)
	window.confirmed.connect(
		func(rank: int, new_name: String) -> void:
			rank_names[rank - 1] = new_name
			var name_text: UiText = get_node("Rank%dName" % rank)
			name_text.text = new_name
			_center_text(name_text)
			_show_confirm(),
	)
	# Over the grid that opened it, in the middle of the window rather than the screen's top-left corner, which
	# is where a sibling with no place of its own lands.
	add_sibling(window)
	window.position = position + (size - window.size) / 2.0


## Sends the five names and the five masks together, as the server takes them.
func _confirm() -> void:
	if guild_client != null:
		guild_client.save_ranks(rank_names, rank_masks)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
