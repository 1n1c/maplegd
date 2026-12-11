## The guild's authority grid (decomp/spec/guild.md 4; UI/UserList.img/Guild/GuildManagement, 535 x 250): the
## five ranks across the top and the six rights down the side, a check box where a rank holds a right.
## The grid starts at (9, 32); the left column is 117 px wide, each rank's 80, the header 19 px tall, the rank
## name row 37 and every right's row 20. The header reads "Authority" (SP 6179) over "Rank Name" (6181) with
## "Rank %d" (6180) over each column, and the rows are "Invite", "Promote / Demote", "Expel", "Notice",
## "Emblem" and "Management" (6183-6188). Rank 1 is the Guild Master, whose rights are its own and never change.
## The edit button renames the rank that is picked, through [GuildRenameRankWindow] (SP 6182).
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
const TEXT_COLOR := Color.BLACK
const FONT_SIZE: int = 12
const WINDOW_SIZE := Vector2(535, 250)
const CELL_INSET := Vector2(6, 2)
const BACKGROUND: NodePath = ^"Background"
const CONFIRM: NodePath = ^"Confirm"
const CANCEL: NodePath = ^"Cancel"
const CLOSE: NodePath = ^"Close"
const EDIT: NodePath = ^"Edit"

var layout: UiLayoutData
var guild_client: GuildClient
## The rank whose name the edit button renames (1-5).
var selected_rank: int = Guilds.MASTER_RANK + 1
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
	add_child(_make_text("Authority", AUTHORITY, grid + CELL_INSET))
	add_child(_make_text("RankNameLabel", RANK_NAME, grid + Vector2(0, header) + CELL_INSET))
	for rank: int in Guilds.RANKS:
		var left: float = grid.x + label_width + column * rank
		add_child(_make_text("Rank%dHeader" % (rank + 1), RANK % (rank + 1), Vector2(left, grid.y) + CELL_INSET))
		var name_text: UiText = _make_text(
			"Rank%dName" % (rank + 1), "", Vector2(left, grid.y + header) + CELL_INSET
		)
		add_child(name_text)
		for right: int in RIGHTS.size():
			var box := UiCheckBox.new()
			box.name = "Rank%dRight%d" % [rank + 1, right]
			box.position = Vector2(left, grid.y + header + name_row + row * right) + CELL_INSET
			add_child(box)
	for right: int in RIGHTS.size():
		add_child(
			_make_text(
				"Right%dLabel" % right,
				RIGHTS[right],
				grid + Vector2(0, header + name_row + row * right) + CELL_INSET,
			)
		)
	# The data leaves the edit button at the window's own origin, so the window places it itself: over the name
	# cell of the rank it renames (M, which is the only place it reads as).
	for entry: Array in [[CONFIRM, "confirm"], [CANCEL, "cancel"], [CLOSE, "close"], [EDIT, "edit"]]:
		var button: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:" + str(entry[1]))
		button.name = String(entry[0])
		add_child(button)


static func _make_text(text_name: String, text: String, at: Vector2) -> UiText:
	var label := UiText.new()
	label.name = text_name
	label.font = Assets.ui_font(FONT_SIZE)
	label.font_size = FONT_SIZE
	label.color = TEXT_COLOR
	label.text = text
	label.position = at
	return label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	for path: NodePath in [CLOSE, CANCEL]:
		(get_node(path) as TextureButton).pressed.connect(queue_free)
	(get_node(CONFIRM) as TextureButton).pressed.connect(_confirm)
	(get_node(EDIT) as TextureButton).pressed.connect(_rename_rank)
	for rank: int in Guilds.RANKS:
		for right: int in RIGHTS.size():
			var box: UiCheckBox = get_node("Rank%dRight%d" % [rank + 1, right])
			box.clicked.connect(_on_clicked.bind(rank, right))
	refresh()
	_place_edit()


## Puts the edit button over the picked rank's own name cell.
func _place_edit() -> void:
	if layout == null:
		return
	var grid := Vector2(layout.get_vector(ROOT + "vector:grid_lt"))
	var label_width: float = float(layout.get_value(ROOT + "labelWidth", 117))
	var column: float = float(layout.get_value(ROOT + "columnWidth", 80))
	var header: float = float(layout.get_value(ROOT + "headerHeight", 19))
	var name_row: float = float(layout.get_value(ROOT + "nameRowHeight", 37))
	var button: TextureButton = get_node(EDIT)
	button.position = Vector2(
		grid.x + label_width + column * (selected_rank - 1) + (column - button.size.x) / 2.0,
		grid.y + header + name_row - button.size.y - CELL_INSET.y,
	)


## Fills the grid from the guild the client holds. The Guild Master's own rank is shown but never changed.
func refresh() -> void:
	if guild_client == null or not guild_client.has_guild():
		return
	rank_names = PackedStringArray(guild_client.guild.get("rank_names", []))
	rank_masks = PackedInt32Array(guild_client.guild.get("rank_masks", []))
	var may_manage: bool = guild_client.can(Guilds.CAN_MANAGE)
	for rank: int in Guilds.RANKS:
		(get_node("Rank%dName" % (rank + 1)) as UiText).text = guild_client.get_rank_name(rank + 1)
		for right: int in RIGHTS.size():
			var box: UiCheckBox = get_node("Rank%dRight%d" % [rank + 1, right])
			box.checked = (int(rank_masks[rank]) & Guilds.PERMISSION_BITS[right]) != 0
			# The Master holds everything, by the rule rather than by the record.
			box.disabled = not may_manage or rank + 1 == Guilds.MASTER_RANK
	for path: NodePath in [CONFIRM, EDIT]:
		(get_node(path) as CanvasItem).visible = may_manage


## A box clicked: the rank keeps or loses that right, in the window's own copy until Confirm sends it.
func _on_clicked(rank: int, right: int) -> void:
	var box: UiCheckBox = get_node("Rank%dRight%d" % [rank + 1, right])
	box.checked = not box.checked
	var mask: int = int(rank_masks[rank])
	rank_masks[rank] = mask | Guilds.PERMISSION_BITS[right] if box.checked else mask & ~Guilds.PERMISSION_BITS[right]


## Renames the rank that is picked, in its own box (SP 6182).
func _rename_rank() -> void:
	var window: GuildRenameRankWindow = GuildRenameRankWindow.create(
		selected_rank, rank_names[selected_rank - 1] if selected_rank - 1 < rank_names.size() else ""
	)
	window.confirmed.connect(
		func(rank: int, new_name: String) -> void:
			rank_names[rank - 1] = new_name
			(get_node("Rank%dName" % rank) as UiText).text = new_name
			_place_edit(),
	)
	add_sibling(window)


## Sends the five names and the five masks together, as the server takes them.
func _confirm() -> void:
	if guild_client != null:
		guild_client.save_ranks(rank_names, rank_masks)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
