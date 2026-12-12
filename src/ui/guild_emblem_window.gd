## The emblem builder (decomp/spec/guild.md 10, 19 and 25; UI/Guild.img/guildEmblem, 250 x 343): four spinners -
## background, background color, mark, mark color - over the emblem they make, with the mark's category picked
## beside them.
## The window holds no catalogue of its own. Every range it steps through comes from the guild system's
## configuration ([member GuildClient.config], guild.md 24): the background's first and last id, how many colors
## there are, each category's own first and last mark, and the ids a picked emblem may not take, which are the
## ones only a random roll reaches. Stepping wraps at each end and skips a blocked id, giving up after a whole
## turn around the range (guild.md 25).
## Accept asks for the fee first (SP 6159 with a fee, SP 6160 without) and only then seals the contract the
## server opened; Decline closes that contract, as every guild window does.
## A panel shows nothing of its own: its name is drawn into the art (FRAME, FRAME COLOR, SYMBOL, SYMBOL COLOR),
## with the two arrows in the band under it, so the emblem is only ever seen whole in the preview.
## Assumed: the window closes on Esc.
## Its scene (res://ui/<client>/GuildEmblemWindow.tscn, made by [method build_extras]) holds the background, the
## title, the four panels with their arrows, the preview, the category box and the two buttons.
class_name GuildEmblemWindow
extends Control

## Accept, with the four numbers picked.
signal picked(emblem: Dictionary)
## Decline or Esc: the contract behind the window is closed.
signal declined

const UI_NAME: String = GuildEmblem.UI_NAME
const SCENE_NAME: String = "GuildEmblemWindow"
const ROOT: String = GuildEmblem.ROOT
## The window's own picture is the last frame of its opening animation.
const BACKGROUND_FRAME: String = ROOT + "backgrnd/14"
const WINDOW_SIZE := Vector2(250, 343)
## The four spinners, in the order the client dispatches their arrows (guild.md 25: control ids 3000-3007 as
## `(id - 3000) / 2`), which is also the reading order of the four panels.
const BACKGROUND_SPINNER: int = 0
const BACKGROUND_COLOR_SPINNER: int = 1
const MARK_SPINNER: int = 2
const MARK_COLOR_SPINNER: int = 3
const SPINNERS: int = 4
const CATEGORY_SIZE: int = 12
const TITLE: NodePath = ^"Title"
const PREVIEW_BACKGROUND: NodePath = ^"PreviewBackground"
const PREVIEW_MARK: NodePath = ^"PreviewMark"
const CATEGORY: NodePath = ^"Category"
const CONFIRM: NodePath = ^"Confirm"
const CANCEL: NodePath = ^"Cancel"

var layout: UiLayoutData
var guild_client: GuildClient
## What the fee is, as the contract that opened the window gave it (0: nothing to pay).
var fee: int = 0
## The four numbers the spinners stand on.
var emblem: Dictionary = { }


static func create(contract: Dictionary = { }) -> GuildEmblemWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildEmblemWindow
	if window == null:
		window = GuildEmblemWindow.new()
		window.build_extras()
	window.fee = int(contract.get("fee", 0))
	return window


## Adds the window's nodes (saved with its scene): the picture, the title, the four panels with their arrows and
## samples, the preview, the category box and Accept / Decline.
func build_extras() -> void:
	size = WINDOW_SIZE
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(art, BACKGROUND_FRAME)
	background.name = "Background"
	add_child(background)
	var title: TextureRect = UiSceneBuilder.make_canvas(art, ROOT + "title")
	title.name = String(TITLE)
	var title_art: SpriteData = art.get_canvas(ROOT + "title")
	title.position = -Vector2(title_art.origin) if title_art != null else Vector2.ZERO
	add_child(title)
	var prev_offset := Vector2(art.get_vector(ROOT + "vector:prev_offset"))
	var next_offset := Vector2(art.get_vector(ROOT + "vector:next_offset"))
	for spinner: int in SPINNERS:
		var panel: SpriteData = art.get_canvas("%sitem/%d" % [ROOT, spinner])
		var at := -Vector2(panel.origin) if panel != null else Vector2.ZERO
		var box: TextureRect = UiSceneBuilder.make_canvas(art, "%sitem/%d" % [ROOT, spinner])
		box.name = "Panel%d" % spinner
		box.position = at
		add_child(box)
		for step: Array in [["Prev", "prev", prev_offset], ["Next", "next", next_offset]]:
			var button: TextureButton = UiSceneBuilder.make_button(art, "%sbutton:%s" % [ROOT, str(step[1])])
			button.name = "%s%d" % [str(step[0]), spinner]
			button.position = at + (step[2] as Vector2)
			add_child(button)
	for entry: Array in [[PREVIEW_BACKGROUND, "PreviewBackground"], [PREVIEW_MARK, "PreviewMark"]]:
		var part := TextureRect.new()
		part.name = str(entry[1])
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.position = Vector2(art.get_vector(ROOT + "vector:preview"))
		part.size = GuildEmblem.PART_SIZE
		add_child(part)
	var category_lt := Vector2(art.get_vector(ROOT + "vector:category_lt"))
	var category_rb := Vector2(art.get_vector(ROOT + "vector:category_rb"))
	var category := UiComboBox.new(GuildEmblem.CATEGORY_LABELS, category_rb - category_lt)
	category.name = String(CATEGORY)
	category.pieces_ui = UI_NAME
	category.pieces = ROOT + "comboBox/normal/"
	category.font_size = CATEGORY_SIZE
	category.position = category_lt
	add_child(category)
	for entry: Array in [[CONFIRM, "confirm"], [CANCEL, "cancel"]]:
		var button: TextureButton = UiSceneBuilder.make_button(art, ROOT + "button:" + str(entry[1]))
		button.name = String(entry[0])
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = WINDOW_SIZE
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	for spinner: int in SPINNERS:
		(get_node("Prev%d" % spinner) as TextureButton).pressed.connect(_step.bind(spinner, -1))
		(get_node("Next%d" % spinner) as TextureButton).pressed.connect(_step.bind(spinner, 1))
	(get_node(CATEGORY) as UiComboBox).chosen.connect(_on_category)
	for entry: Array in [[CONFIRM, "confirm"], [CANCEL, "cancel"]]:
		var button: TextureButton = get_node(NodePath(str(entry[0])))
		button.pressed.connect(_confirm if entry[0] == CONFIRM else _decline)
		# Its moused-over art has its own origin, as the contract scroll's buttons do.
		UiSceneBuilder.follow_own_origin(button, layout, ROOT + "button:" + str(entry[1]))
	if emblem.is_empty() or int(emblem.get("background", 0)) <= 0 or int(emblem.get("mark", 0)) <= 0:
		emblem = _get_first_allowed()
	_show_emblem()


## The emblem the window opens on: the guild's own, when every part of it may still be picked by hand, and
## otherwise the first pick each spinner allows.
func _get_first_allowed() -> Dictionary:
	var held: Dictionary = guild_client.guild if guild_client != null else { }
	# A guild that has never worn one carries zeros rather than nothing at all, and zero is no part's id: those
	# read as "not picked yet" here, so the builder opens on the first pick each spinner allows.
	var background: int = int(held.get("background", 0))
	var background_color: int = int(held.get("background_color", 0))
	var mark: int = int(held.get("mark", 0))
	var mark_color: int = int(held.get("mark_color", 0))
	var start := Guilds.describe_emblem(
		background if background > 0 else int(_get_range(BACKGROUND_SPINNER)[0]),
		background_color if background_color > 0 else Guilds.FIRST_COLOR,
		mark if mark > 0 else int(_get_range(MARK_SPINNER)[0]),
		mark_color if mark_color > 0 else Guilds.FIRST_COLOR,
	)
	for spinner: int in SPINNERS:
		if _is_blocked(spinner, _get_value(start, spinner)):
			var span: Array = _get_range(spinner)
			_set_value(start, spinner, int(span[0]))
			if _is_blocked(spinner, int(span[0])):
				_set_value(start, spinner, _get_next(spinner, int(span[0]), 1))
	return start


## Steps [param spinner] by [param direction], wrapping at its own ends and skipping what is blocked.
func _step(spinner: int, direction: int) -> void:
	_set_value(emblem, spinner, _get_next(spinner, _get_value(emblem, spinner), direction))
	_show_emblem()


## The next value [param spinner] takes from [param value] going [param direction], wrapping past either end and
## passing over any id the configuration blocks; [param value] itself when a whole turn finds nothing (guild.md 25).
func _get_next(spinner: int, value: int, direction: int) -> int:
	var span: Array = _get_range(spinner)
	var first: int = int(span[0])
	var last: int = int(span[1])
	var count: int = last - first + 1
	if count <= 0:
		return value
	var candidate: int = value
	for _try: int in count:
		candidate += direction
		if candidate > last:
			candidate = first
		elif candidate < first:
			candidate = last
		if not _is_blocked(spinner, candidate):
			return candidate
	return value


## The first and last id [param spinner] may stand on, as the configuration gives them.
func _get_range(spinner: int) -> Array:
	var config: Dictionary = guild_client.config if guild_client != null else { }
	match spinner:
		BACKGROUND_SPINNER:
			return [
				int(config.get("background_first", Guilds.BACKGROUND_FIRST)),
				int(config.get("background_last", Guilds.BACKGROUND_LAST)),
			]
		MARK_SPINNER:
			var categories: Array = config.get("mark_categories", Guilds.MARK_CATEGORIES)
			var category: int = maxi(GuildEmblem.get_category_of(int(emblem.get("mark", 0))), 0)
			if category < categories.size():
				var span: Array = categories[category]
				return [int(span[0]), int(span[1])]
			return [Guilds.MARK_CATEGORIES[0][0], Guilds.MARK_CATEGORIES[0][1]]
	var colors: int = int(config.get("colors", Guilds.COLORS))
	return [Guilds.FIRST_COLOR, Guilds.FIRST_COLOR + colors - 1]


## Whether the configuration keeps [param value] out of [param spinner]'s reach, as the random-only parts are.
func _is_blocked(spinner: int, value: int) -> bool:
	var config: Dictionary = guild_client.config if guild_client != null else { }
	match spinner:
		MARK_SPINNER:
			return value in Array(config.get("blocked_marks", Guilds.RANDOM_ONLY_MARKS))
		BACKGROUND_COLOR_SPINNER, MARK_COLOR_SPINNER:
			return value in Array(config.get("blocked_colors", Guilds.RANDOM_ONLY_COLORS))
	return value in Array(config.get("blocked_backgrounds", []))


static func _get_value(held: Dictionary, spinner: int) -> int:
	match spinner:
		BACKGROUND_SPINNER:
			return int(held.get("background", 0))
		BACKGROUND_COLOR_SPINNER:
			return int(held.get("background_color", Guilds.FIRST_COLOR))
		MARK_SPINNER:
			return int(held.get("mark", 0))
	return int(held.get("mark_color", Guilds.FIRST_COLOR))


static func _set_value(held: Dictionary, spinner: int, value: int) -> void:
	match spinner:
		BACKGROUND_SPINNER:
			held["background"] = value
		BACKGROUND_COLOR_SPINNER:
			held["background_color"] = value
		MARK_SPINNER:
			held["mark"] = value
		_:
			held["mark_color"] = value


## Draws the emblem as it stands: the preview and the mark's category. The panels carry no sample of
## their own - the data gives one "vector:preview" and nothing per spinner.
func _show_emblem() -> void:
	GuildEmblem.show_on(
		get_node(PREVIEW_BACKGROUND),
		get_node(PREVIEW_MARK),
		emblem,
		Vector2(layout.get_vector(ROOT + "vector:preview")) if layout != null else Vector2.ZERO,
	)
	var category: int = maxi(GuildEmblem.get_category_of(int(emblem["mark"])), 0)
	(get_node(CATEGORY) as UiComboBox).selected = category


## Another category: the mark spinner moves to that category's first pick it is allowed.
func _on_category(category: int) -> void:
	var categories: Array = (
		guild_client.config.get("mark_categories", Guilds.MARK_CATEGORIES)
		if guild_client != null
		else Guilds.MARK_CATEGORIES
	)
	if category < 0 or category >= categories.size():
		return
	var first: int = int((categories[category] as Array)[0])
	emblem["mark"] = first if not _is_blocked(MARK_SPINNER, first) else _get_next(MARK_SPINNER, first, 1)
	_show_emblem()


## Accept: the fee is said first, and the contract is sealed only once that box says yes.
func _confirm() -> void:
	var ask: String = (
		GuildClient.ASK_EMBLEM_FREE
		if fee <= 0
		else GuildClient.ASK_EMBLEM % TextFormat.group_digits(fee)
	)
	var picked_emblem: Dictionary = emblem.duplicate()
	var hud: Hud = _get_hud()
	if hud == null:
		picked.emit(picked_emblem)
		queue_free()
		return
	hud.ask_yes_no(
		ask,
		func() -> void:
			picked.emit(picked_emblem)
			queue_free(),
	)


func _decline() -> void:
	declined.emit()
	queue_free()


func _get_hud() -> Hud:
	return guild_client.hud if guild_client != null else null


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_decline()
		get_viewport().set_input_as_handled()
