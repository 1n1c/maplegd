## Builds a UI window's scene from its converted [UiLayoutData], ready to play or to save as an editable scene
## (res://ui/<client>/<name>.tscn): in the image's order (its draw order, back to front), each canvas becomes a
## [TextureRect], each animation a [UiAnimation], each button a [TextureButton] with its state textures, and each
## "vector:" point an empty [Control] marking it; nested image nodes become [Control] groups. Every piece sits at
## −(its origin) (decomp/spec/ui.md "Layout" 1). Node names are the image's names with the characters node names
## can't hold replaced ("canvas:backgrnd1" → "canvas_backgrnd1"). Character sets (fonts) stay in the layout.
class_name UiSceneBuilder
extends RefCounted

## Folder of the saved (editable, tracked) UI scenes, one subfolder per client.
const SCENE_FOLDER: String = "res://ui"

## The saved scenes loaded so far, by path (see [method instantiate]).
static var _scenes: Dictionary[String, PackedScene] = { }


## Window [param ui_name]'s saved scene (res://ui/<client>/<name>.tscn, made by the importer) for the current asset
## root, instanced; null when it hasn't been saved (the caller builds the window itself then).
static func instantiate(ui_name: String) -> Node:
	var path: String = get_scene_path(Assets.root, ui_name)
	var scene: PackedScene = _scenes.get(path)
	if scene == null:
		if not ResourceLoader.exists(path):
			return null
		scene = load(path) as PackedScene
		if scene == null:
			return null
		_scenes[path] = scene
	return scene.instantiate()


## Fills [param root] with the pieces of [param layout]; every node is owned by [param root], so it can be packed
## and saved. Returns [param root].
static func build(layout: UiLayoutData, root: Control) -> Control:
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for path: String in layout.order:
		if _is_inside_piece(layout, path):
			continue
		var node: Control = _make_piece(layout, path)
		if node == null:
			continue
		node.name = get_node_name(path.get_file())
		_get_group(root, path.get_base_dir()).add_child(node)
		_own(node, root)
	root.size = _get_bounds(layout).size
	return root


## The node name of image node [param image_name].
static func get_node_name(image_name: String) -> String:
	return image_name.validate_node_name().replace(":", "_")


## The node path of image path [param path] (e.g. "gauge/layer:gaugeHp" → "gauge/layer_gaugeHp").
static func get_node_path(path: String) -> NodePath:
	return NodePath("/".join(Array(path.split("/")).map(get_node_name)))


static func get_scene_path(asset_root: String, ui_name: String) -> String:
	return "%s/%s/%s.tscn" % [SCENE_FOLDER, Assets.get_client_name(asset_root), ui_name]


## Whether [param path] is a frame of an animation or a glyph of a set (drawn by that piece, not on its own).
static func _is_inside_piece(layout: UiLayoutData, path: String) -> bool:
	var parent: String = path.get_base_dir()
	while not parent.is_empty():
		if layout.animations.has(parent) or layout.sets.has(parent):
			return true
		parent = parent.get_base_dir()
	return false


static func _make_piece(layout: UiLayoutData, path: String) -> Control:
	if layout.canvases.has(path):
		var canvas: SpriteData = layout.get_canvas(path)
		var rect := TextureRect.new()
		rect.texture = canvas.texture
		rect.position = -Vector2(canvas.origin)
		rect.size = canvas.texture.get_size() if canvas.texture != null else Vector2.ZERO
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rect
	if layout.animations.has(path):
		var animation := UiAnimation.new()
		animation.animation = layout.get_animation(path)
		return animation
	if layout.buttons.has(path):
		return _make_button(layout, path)
	if layout.vectors.has(path):
		var marker := Control.new()
		marker.position = Vector2(layout.get_vector(path))
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return marker
	return null


## A button from a plain state group like Basic's "BtClose" (each state a one-frame animation, not a "button:"
## widget).
static func make_state_button(layout: UiLayoutData, path: String) -> TextureButton:
	var button := TextureButton.new()
	# CW buttons take the keyboard focus only from code.
	button.focus_mode = Control.FOCUS_NONE
	var normal: SpriteData = first_frame(layout.get_animation(path + "/normal"))
	if normal != null:
		button.texture_normal = normal.texture
	button.texture_pressed = _texture_of(layout.get_animation(path + "/pressed"))
	button.texture_hover = _texture_of(layout.get_animation(path + "/mouseOver"))
	button.texture_disabled = _texture_of(layout.get_animation(path + "/disabled"))
	button.texture_focused = _texture_of(layout.get_animation(path + "/keyFocused"))
	return button


## A [TextureRect] showing canvas [param path] of [param layout] at its own size (at the origin; callers place it).
static func make_canvas(layout: UiLayoutData, path: String) -> TextureRect:
	var rect := TextureRect.new()
	# The modes first: with the default expand mode a later smaller size would be clamped to the texture's.
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		rect.texture = canvas.texture
		rect.size = canvas.texture.get_size()
	return rect


## The canvas of [param layout] at [param path] drawn tiled over the node's size (the texture's size until
## resized).
static func make_tiled_canvas(layout: UiLayoutData, path: String) -> TiledTextureRect:
	var rect := TiledTextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		rect.texture = canvas.texture
		rect.size = canvas.texture.get_size()
	return rect


## A node a script builds for itself, which [method own_all] leaves out of the saved scene. A class whose
## constructor adds its own children puts them in this group: saved, they would be instantiated beside the pair
## the constructor makes again, leaving the copies parented but unreferenced.
const SCRIPT_BUILT_GROUP: StringName = &"script_built"


## Keeps [param node] out of a scene saved from the tree it is in. Call it on a child a script builds itself.
static func keep_out_of_scene(node: Node) -> void:
	node.add_to_group(SCRIPT_BUILT_GROUP)


## Makes [param root] the owner of every node under it that has none (so a scene built in code can be saved).
## A node in [constant SCRIPT_BUILT_GROUP] and its own children stay unowned, which leaves them unsaved.
static func own_all(root: Node, node: Node = null) -> void:
	for child: Node in (node if node != null else root).get_children():
		if child.is_in_group(SCRIPT_BUILT_GROUP):
			continue
		if child.owner == null:
			child.owner = root
		own_all(root, child)


## A "button:" widget of [param layout] at [param path] (its state looks and id), at −(its origin).
static func make_button(layout: UiLayoutData, path: String) -> TextureButton:
	return _make_button(layout, path)


static func _make_button(layout: UiLayoutData, path: String) -> TextureButton:
	var states: Dictionary = layout.get_button(path)
	var button := TextureButton.new()
	# CW buttons take the keyboard focus only from code.
	button.focus_mode = Control.FOCUS_NONE
	var normal: SpriteData = first_frame(states.get("normal"))
	if normal != null:
		button.texture_normal = normal.texture
		button.position = -Vector2(normal.origin)
	button.texture_pressed = _texture_of(states.get("pressed"))
	button.texture_hover = _texture_of(states.get("mouseOver"))
	button.texture_disabled = _texture_of(states.get("disabled"))
	button.texture_focused = _texture_of(states.get("keyFocused"))
	button.set_meta(&"id", layout.button_ids.get(path, 0))
	return button


## Draws [param button]'s states where each frame's own origin puts them, for a button whose moused-over art is
## not the same size or place as its plain one.
##
## A [TextureButton] draws every state into the rect the plain frame sets, so art that is taller or sits higher -
## the guild scroll's glowing Accept measures 94 x 87 against the plain 85 x 48 and 25 px above it - comes out
## squashed and shifted. Call this once, after the button is in its window: it swaps the art by hand instead and
## moves the button to the frame's own origin while the pointer is on it. The plain and pressed frames share an
## origin everywhere this is used, so the press simply puts the plain geometry back.
static func follow_own_origin(button: TextureButton, layout: UiLayoutData, path: String) -> void:
	if layout == null:
		return
	var states: Dictionary = layout.get_button(path)
	var plain: SpriteData = first_frame(states.get("normal"))
	var over: SpriteData = first_frame(states.get("mouseOver"))
	if plain == null or over == null or plain.origin == over.origin:
		return
	var home: Vector2 = button.position
	# Godot would stretch this one into the plain rect, so the swaps below are what draw it.
	button.texture_hover = null
	var wear := func(frame: SpriteData) -> void:
		button.texture_normal = frame.texture
		button.position = home + Vector2(plain.origin) - Vector2(frame.origin)
		button.size = frame.texture.get_size()
	button.mouse_entered.connect(wear.bind(over))
	button.mouse_exited.connect(wear.bind(plain))
	button.button_down.connect(wear.bind(plain))
	button.button_up.connect(
		func() -> void:
			wear.call(over if button.is_hovered() else plain),
	)


## The first frame of [param animation] (null when it's null or has none).
static func first_frame(animation: SpriteAnimationData) -> SpriteData:
	return animation.frames[0] if animation != null and not animation.frames.is_empty() else null


static func _texture_of(animation: SpriteAnimationData) -> Texture2D:
	var frame: SpriteData = first_frame(animation)
	return frame.texture if frame != null else null


## The group node for image path [param path] under [param root], made as needed.
static func _get_group(root: Control, path: String) -> Control:
	var group: Control = root
	if path.is_empty():
		return group
	for part: String in path.split("/"):
		var child: Control = group.get_node_or_null(NodePath(get_node_name(part))) as Control
		if child == null:
			child = Control.new()
			child.name = get_node_name(part)
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
			group.add_child(child)
			_own(child, root)
		group = child
	return group


static func _own(node: Node, root: Node) -> void:
	node.owner = root


## The rect the top-level canvases cover (the window's size).
static func _get_bounds(layout: UiLayoutData) -> Rect2:
	var bounds := Rect2()
	for path: String in layout.canvases:
		var canvas: SpriteData = layout.get_canvas(path)
		if "/" not in path and canvas.texture != null:
			bounds = bounds.merge(Rect2(-Vector2(canvas.origin), canvas.texture.get_size()))
	return bounds
