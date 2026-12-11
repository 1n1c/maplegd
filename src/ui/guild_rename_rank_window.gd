## The rank-renaming box (decomp/spec/guild.md 4 point 5; UI/UserList.img/Guild/GuildRenameRank, 271 x 119): the
## one guild window whose own text the client ships, SID_GUILD_RENAME_RANK_INPUT / SP 6182 "Enter a rank name."
## centered in (16, 29)-(250, 50) in white, over the name edit in (18, 53)-(249, 66).
## Confirm hands the typed name back to the grid that opened it ([GuildManagementWindow]), which only sends it
## with the rest; Cancel and Close drop it.
## Assumed: Arial 12, the edit taking a rank name's own length, and the box closing on Esc.
## Its scene (res://ui/<client>/GuildRenameRankWindow.tscn, made by [method build_extras]) holds the background,
## the prompt, the edit and the three buttons.
class_name GuildRenameRankWindow
extends Control

## Confirm was pressed: the rank (1-5) and the name typed for it.
signal confirmed(rank: int, rank_name: String)

const UI_NAME: String = "UserList"
const SCENE_NAME: String = "GuildRenameRankWindow"
const ROOT: String = "Guild/GuildRenameRank/"
const PROMPT: String = "Enter a rank name."
const PROMPT_COLOR := Color.WHITE
const FONT_SIZE: int = 12
const WINDOW_SIZE := Vector2(271, 119)
const BACKGROUND: NodePath = ^"Background"
const PROMPT_LABEL: NodePath = ^"Prompt"
const EDIT: NodePath = ^"Name"
const CONFIRM: NodePath = ^"Confirm"
const CANCEL: NodePath = ^"Cancel"
const CLOSE: NodePath = ^"Close"

var layout: UiLayoutData
## The rank being renamed (1-5) and the name it has now.
var rank: int = 1
var rank_name: String = ""


static func create(renamed_rank: int, current_name: String) -> GuildRenameRankWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildRenameRankWindow
	if window == null:
		window = GuildRenameRankWindow.new()
		window.build_extras()
	window.rank = renamed_rank
	window.rank_name = current_name
	return window


## Adds the box's nodes (saved with its scene): the background, the prompt, the edit and the three buttons.
func build_extras() -> void:
	size = WINDOW_SIZE
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "backgrnd")
	background.name = String(BACKGROUND)
	add_child(background)
	var prompt_at := Vector2(art.get_vector(ROOT + "staticText:message/lt"))
	var prompt_to := Vector2(art.get_vector(ROOT + "staticText:message/rb"))
	var prompt := UiText.new()
	prompt.name = String(PROMPT_LABEL)
	prompt.font = Assets.ui_font(FONT_SIZE)
	prompt.font_size = FONT_SIZE
	prompt.color = PROMPT_COLOR
	prompt.text = PROMPT
	var width: float = prompt.font.get_string_size(PROMPT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	prompt.position = Vector2(prompt_at.x + (prompt_to.x - prompt_at.x - width) / 2.0, prompt_at.y)
	add_child(prompt)
	var edit_at := Vector2(art.get_vector(ROOT + "name/lt"))
	var edit := LineEdit.new()
	edit.name = String(EDIT)
	UiTheme.apply(edit, UiTheme.HINT_EDIT)
	edit.max_length = Guilds.RANK_NAME_MAX_LENGTH
	edit.position = edit_at
	edit.size = Vector2(art.get_vector(ROOT + "name/rb")) - edit_at
	add_child(edit)
	for entry: Array in [[CONFIRM, "confirm"], [CANCEL, "cancel"], [CLOSE, "close"]]:
		var button: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:" + str(entry[1]))
		button.name = String(entry[0])
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	var edit: LineEdit = get_node(EDIT)
	TextFilter.guard(edit)
	edit.text = rank_name
	edit.caret_column = rank_name.length()
	edit.grab_focus.call_deferred()
	edit.text_submitted.connect(
		func(_text: String) -> void:
			_confirm(),
	)
	for path: NodePath in [CANCEL, CLOSE]:
		(get_node(path) as TextureButton).pressed.connect(queue_free)
	(get_node(CONFIRM) as TextureButton).pressed.connect(_confirm)


func _confirm() -> void:
	var typed: String = (get_node(EDIT) as LineEdit).text.strip_edges()
	if typed.is_empty():
		return
	confirmed.emit(rank, typed)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
