## The guild's contracts (decomp/spec/guild.md 19-20; UI/Guild.img): the scroll a guild deed is signed on. Six
## kinds over two pictures — founding, dissolution and the transfer of the title on
## "ContractDissolutionTransfer", the Guild Tag on the same picture with its own places, and the invitation and
## the expansion on "InvitationExpansion". Each lays out an opening line in its "intro" box, the guild's name in
## the "textBox" at "name_lt", and the terms in its "terms" box, over Accept and Decline.
## The lines are the string pool's own (SP 6147-6158), the fee's "#fc0xffac4124#" run painting the amount
## ([method UiRichText.parse] reads it). Founding is the one kind that asks for the name instead of showing it:
## the client builds an edit over the box and sends what was typed, the 4-12 characters and no spaces being the
## server's rule to enforce (guild.md 19).
## The live invitation scroll (2026-12-09 21:11, measured against the name box) pins the drawing: Arial 13 in
## #583327, left-aligned at the box's own left, 16 px a line, the first line's top at the box's top, and the
## guild's name centered in its box in the same font, with no brackets. The boxes are all 178 px wide and differ
## only in height, which is why each kind names its own vector set. Assumed: the window closes on Esc.
## Its scene (res://ui/<client>/GuildContractWindow.tscn, made by [method build_extras]) holds a group per
## picture with its background, every title, the name box and edit, the text groups and the two buttons.
class_name GuildContractWindow
extends Control

## Accept or Decline was pressed; [param guild_name] is what was typed when founding, else empty.
signal answered(accepted: bool, guild_name: String)

const UI_NAME: String = "Guild"
const SCENE_NAME: String = "GuildContractWindow"
## The two pictures, and which kinds each draws.
const DEED: String = "ContractDissolutionTransfer"
const INVITATION: String = "InvitationExpansion"
const PICTURES: Dictionary[int, String] = {
	GuildPackets.CONTRACT_FOUND: DEED,
	GuildPackets.CONTRACT_DISBAND: DEED,
	GuildPackets.CONTRACT_MASTER: DEED,
	GuildPackets.CONTRACT_TAG: DEED,
	GuildPackets.CONTRACT_EXPAND: INVITATION,
	GuildPackets.CONTRACT_INVITE: INVITATION,
}
## The title art of each kind, under its picture's "title".
const TITLES: Dictionary[int, String] = {
	GuildPackets.CONTRACT_FOUND: "title_create",
	GuildPackets.CONTRACT_DISBAND: "title_dissolution",
	GuildPackets.CONTRACT_MASTER: "title_transfer",
	GuildPackets.CONTRACT_TAG: "title_tag",
	GuildPackets.CONTRACT_EXPAND: "title_expansion",
	GuildPackets.CONTRACT_INVITE: "title_invitation",
}
## The vector prefix each kind's boxes carry: the deed's three kinds share the plain one, the tag and the two on
## the other picture have their own.
const BOXES: Dictionary[int, String] = {
	GuildPackets.CONTRACT_FOUND: "",
	GuildPackets.CONTRACT_DISBAND: "",
	GuildPackets.CONTRACT_MASTER: "",
	GuildPackets.CONTRACT_TAG: "tag_",
	GuildPackets.CONTRACT_EXPAND: "expand_",
	GuildPackets.CONTRACT_INVITE: "invite_",
}
## SP 6147 / 6149 / 6151 / 6153 / 6155 / 6157: the opening line, which the tag's and the expansion's run into
## their terms around the name. The invitation's carries its own break: 178 px hold it as far as "join", and
## live still sets "join the guild" on a row of its own.
const INTROS: Dictionary[int, String] = {
	GuildPackets.CONTRACT_FOUND: "Let it be known:\\nyou are about to found the guild",
	GuildPackets.CONTRACT_DISBAND: "Let it be known:\\nyou are about to dissolve the guild",
	GuildPackets.CONTRACT_MASTER: "Let it be known:\\nyou are about to receive the title of Guild Master of",
	GuildPackets.CONTRACT_TAG: "Let it be known:\\nthe name and emblem of",
	GuildPackets.CONTRACT_INVITE: "Let it be known:\\nyou have been invited to\\njoin the guild",
	GuildPackets.CONTRACT_EXPAND: "You wish to expand the guild",
}
## SP 6148 / 6150 / 6152 / 6154 / 6156 / 6158: the terms, with the fee (and the expansion's two sizes, and the
## tag's days) filled in.
const TERMS: Dictionary[int, String] = {
	GuildPackets.CONTRACT_FOUND: (
		"A registration fee of #fc0xffac4124#%s mesos#k shall be required to seal this contract."
		+ "\\n\\nDo you accept these terms?"
	),
	GuildPackets.CONTRACT_DISBAND: (
		"Once sealed, this contract #fc0xffac4124#cannot be undone#k. The guild shall cease to exist."
		+ "\\n\\nDo you accept these terms?"
	),
	GuildPackets.CONTRACT_MASTER: (
		"A fee of #fc0xffac4124#%s mesos#k shall be required to seal this contract."
		+ "\\n\\nDo you accept these terms?"
	),
	GuildPackets.CONTRACT_TAG: (
		"shall be shown beneath the names of all its members for %d days.\\n\\nA fee of "
		+ "#fc0xffac4124#%s mesos#k shall be required to seal this contract.\\n\\nDo you accept these terms?"
	),
	GuildPackets.CONTRACT_INVITE: "Do you accept these terms?",
	GuildPackets.CONTRACT_EXPAND: (
		"from %d to %d members.\\n\\nA fee of #fc0xffac4124#%s mesos#k shall be required upon signing."
	),
}
const NAME_HINT: String = "Please enter a guild name."
const TEXT_COLOR := Color8(0x58, 0x33, 0x27)
## The scroll writes in a bold antialiased face, which no other window of the clone's does: measured off the
## live contract, where the glyphs' mid tones outnumber their core two to one and the strokes run 2 px. The
## client asks for Arial 12 bold in #583327 (ui-drawing.md "Rich-text layout"), and live bears the size out:
## "Do you accept these terms?" measures 162 px across the capture against the face's own 161, and the 178 px
## the boxes are wide is to the pixel what "you are about to found the guild" needs.
const FACE: String = "arial"
const TEXT_SIZE: int = 12
const NAME_SIZE: int = 12
const LINE_PITCH: int = 16
const EDIT_SIZE := Vector2(136, 17)
const EDIT_INSET := Vector2(3, 1)
const NAME_DROP: float = 2.0
const INTRO: String = "Intro"
const NAME_BOX: String = "NameBox"
const NAME_EDIT: String = "NameEdit"
const NAME_TEXT: String = "NameText"
const TERMS_GROUP: String = "Terms"
const ACCEPT: String = "Accept"
const DECLINE: String = "Decline"

## The contract record the server sent ([method ServerGuilds.get_contract]'s fields): its "kind" and whatever
## numbers that kind's lines carry ("fee", "days", "from_members", "to_members", "name").
var contract: Dictionary = { }
var layout: UiLayoutData
var _answered: bool = false


static func create(contract_record: Dictionary) -> GuildContractWindow:
	var window := UiSceneBuilder.instantiate(SCENE_NAME) as GuildContractWindow
	if window == null:
		window = GuildContractWindow.new()
		window.build_extras()
	window.contract = contract_record
	return window


## Adds the window's nodes (saved with its scene): a group per picture, each with its background, its titles, the
## name box with its edit and its text, the intro and terms holders and Accept / Decline.
func build_extras() -> void:
	var art: UiLayoutData = layout if layout != null else Assets.ui_layout(UI_NAME)
	if art == null:
		return
	for picture: String in [DEED, INVITATION]:
		add_child(_build_picture(art, picture))


static func _build_picture(art: UiLayoutData, picture: String) -> Control:
	var holder := Control.new()
	holder.name = picture
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background: TextureRect = UiSceneBuilder.make_canvas(art, picture + "/backgrnd")
	background.name = "Background"
	var background_art: SpriteData = art.get_canvas(picture + "/backgrnd")
	if background_art != null:
		background.position = -Vector2(background_art.origin)
	holder.add_child(background)
	holder.size = background.position + background.size
	for kind: int in TITLES:
		if PICTURES[kind] != picture:
			continue
		var path: String = "%s/title/%s" % [picture, TITLES[kind]]
		var title: TextureRect = UiSceneBuilder.make_canvas(art, path)
		title.name = TITLES[kind]
		var title_art: SpriteData = art.get_canvas(path)
		if title_art != null:
			title.position = -Vector2(title_art.origin)
		title.visible = false
		holder.add_child(title)
	var box: TextureRect = UiSceneBuilder.make_canvas(art, picture + "/textBox")
	box.name = NAME_BOX
	holder.add_child(box)
	var edit := LineEdit.new()
	edit.name = NAME_EDIT
	UiTheme.apply(edit, UiTheme.HINT_EDIT)
	edit.placeholder_text = NAME_HINT
	edit.size = EDIT_SIZE
	edit.visible = false
	holder.add_child(edit)
	holder.add_child(_make_text(NAME_TEXT, NAME_SIZE))
	for group_name: String in [INTRO, TERMS_GROUP]:
		var group := Control.new()
		group.name = group_name
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(group)
	for entry: Array in [[ACCEPT, "button:accept"], [DECLINE, "button:decline"]]:
		var button: TextureButton = UiSceneBuilder.make_button(art, "%s/%s" % [picture, entry[1]])
		button.name = str(entry[0])
		holder.add_child(button)
	return holder


static func _make_text(text_name: String, font_size: int, bold: bool = true) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size, bold, FACE, true)
	line.font_size = font_size
	line.color = TEXT_COLOR
	return line


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if layout == null:
		layout = Assets.ui_layout(UI_NAME)
	var kind: int = int(contract.get("kind", GuildPackets.CONTRACT_FOUND))
	var picture: String = PICTURES.get(kind, DEED)
	# Only the picture this contract is written on stays: the other's edit must not take the focus.
	for each: String in [DEED, INVITATION]:
		if each != picture and has_node(NodePath(each)):
			get_node(NodePath(each)).queue_free()
	var holder: Control = get_node_or_null(NodePath(picture))
	if holder == null or layout == null:
		return
	size = holder.size
	for title_name: String in TITLES.values():
		var title: CanvasItem = holder.get_node_or_null(NodePath(str(title_name)))
		if title != null:
			title.visible = title_name == TITLES.get(kind, "")
	_show_name(holder, kind)
	_show_box(holder, kind, INTRO, "intro", _get_intro())
	_show_box(holder, kind, TERMS_GROUP, "terms", _get_terms())
	for entry: Array in [[ACCEPT, true], [DECLINE, false]]:
		var accepted: bool = bool(entry[1])
		var button: TextureButton = holder.get_node(NodePath(str(entry[0])))
		button.pressed.connect(
			func() -> void:
				_answer(accepted),
		)
		UiSceneBuilder.follow_own_origin(
			button, layout, "%s/button:%s" % [picture, "accept" if accepted else "decline"]
		)


## The name box: an edit to type in when founding, the guild's own name in brackets otherwise.
func _show_name(holder: Control, kind: int) -> void:
	var at := Vector2(layout.get_vector("%s/vector:%sname_lt" % [PICTURES[kind], BOXES[kind]]))
	var box: TextureRect = holder.get_node(NodePath(NAME_BOX))
	box.position = at
	var edit: LineEdit = holder.get_node(NodePath(NAME_EDIT))
	var text: UiText = holder.get_node(NodePath(NAME_TEXT))
	if kind == GuildPackets.CONTRACT_FOUND:
		edit.visible = true
		edit.position = at + EDIT_INSET
		TextFilter.guard(edit)
		edit.grab_focus.call_deferred()
		edit.text_submitted.connect(
			func(_text: String) -> void:
				_answer(true),
		)
		text.visible = false
		return
	edit.visible = false
	var shown: String = str(contract.get("name", ""))
	text.text = shown
	var width: float = text.font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	text.position = Vector2(at.x + (box.size.x - width) / 2.0, at.y + NAME_DROP)


## One of the two text boxes, wrapped to its own width and centered line by line.
func _show_box(holder: Control, kind: int, group_name: String, box: String, text: String) -> void:
	var group: Control = holder.get_node(NodePath(group_name))
	var prefix: String = "%s/vector:%s%s" % [PICTURES[kind], BOXES[kind], box]
	var left_top := Vector2(layout.get_vector(prefix + "_lt"))
	var right_bottom := Vector2(layout.get_vector(prefix + "_rb"))
	var width: float = right_bottom.x - left_top.x
	var font: Font = Assets.ui_font(TEXT_SIZE, true, FACE, true)
	var lines: Array[Array] = UiRichText.wrap(text, TEXT_COLOR, font, TEXT_SIZE, width, true)
	for index: int in lines.size():
		var runs: Array = lines[index]
		var pen: float = left_top.x
		for run: Array in runs:
			var piece: UiText = _make_text("%s%d_%d" % [group_name, index, runs.find(run)], TEXT_SIZE)
			piece.text = str(run[0])
			piece.color = run[1]
			piece.position = Vector2(pen, left_top.y + index * LINE_PITCH)
			group.add_child(piece)
			pen += font.get_string_size(str(run[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x


## The opening line, which carries no number of its own.
func _get_intro() -> String:
	return INTROS.get(int(contract.get("kind", GuildPackets.CONTRACT_FOUND)), "")


## The terms, with the numbers the server sent in them.
func _get_terms() -> String:
	var kind: int = int(contract.get("kind", GuildPackets.CONTRACT_FOUND))
	var terms: String = TERMS.get(kind, "")
	var fee: String = TextFormat.group_digits(int(contract.get("fee", 0)))
	match kind:
		GuildPackets.CONTRACT_FOUND, GuildPackets.CONTRACT_MASTER:
			return terms % fee
		GuildPackets.CONTRACT_TAG:
			return terms % [int(contract.get("days", 0)), fee]
		GuildPackets.CONTRACT_EXPAND:
			return terms % [int(contract.get("from_members", 0)), int(contract.get("to_members", 0)), fee]
	return terms


func _answer(accepted: bool) -> void:
	if _answered:
		return
	_answered = true
	var holder: Control = get_node_or_null(NodePath(PICTURES.get(int(contract.get("kind", 0)), DEED)))
	var typed: String = ""
	if holder != null:
		var edit: LineEdit = holder.get_node_or_null(NodePath(NAME_EDIT))
		typed = edit.text.strip_edges() if edit != null and edit.visible else ""
	answered.emit(accepted, typed)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_answer(false)
		get_viewport().set_input_as_handled()
