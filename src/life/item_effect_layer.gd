## A worn item's own effect on a character (`Effect/ItemEff.img/<id>`; avatar.md 33a): the state of the effect that
## matches the character's action ([ItemEffects]) loops beside the avatar, behind or in front of it by the state's
## own "z", at the head's brow point when the state has "pos" 1 and at the character's position otherwise
## (ui-windows.md "501xxxx effects": the equip effect layers are placed like the head layer).
##
## It is no part of the avatar, so it never counts towards [method Avatar.get_height], which the chat balloon and
## the quest bulb ride on. Hidden while transformed (avatar.md "Transformed characters" 1: a morph hides the equip
## effects).
@tool
class_name ItemEffectLayer
extends SpriteAnimationPlayer

## The avatar map point the head's states hang from.
const BROW: String = "brow"

## The worn item the effect belongs to.
var item_id: int = 0
## The converted set the states come from ([method Assets.item_effects]).
var effects: SpriteAnimationSetData
var avatar: Avatar
## Puts the layer among the character's layers for the shown state's "z" (set by [CharacterView]).
var place_by_z: Callable = func(_z: int) -> void:
	pass

## The "z" the layer is placed for; no state has this value, so the first state always places it.
var _placed_z: int = -0x7FFFFFFF

## [state instance id, dye] → the recolored copy ([method dyed]), emptied once it holds [constant CACHE_LIMIT].
static var _dyed: Dictionary = { }
const CACHE_LIMIT: int = 256


func _process(delta: float) -> void:
	super._process(delta)
	follow()


## Takes the state, the place and the facing the avatar's current frame calls for.
func follow() -> void:
	if avatar == null:
		return
	var shown: SpriteAnimationData = ItemEffects.get_animation(effects, item_id, avatar.action, avatar.effect_options)
	visible = shown != null and not avatar.is_morph_shown()
	if shown == null:
		return
	# A palette colors the effect as well as the item it belongs to (items.md 10: target flag 2).
	shown = dyed(shown, avatar.effect_dyes.get(item_id, { }))
	# Assigning restarts the animation, so only a state change may do it.
	if animation != shown:
		animation = shown
	var relative: int = int(shown.get_property("z", 0))
	if relative != _placed_z:
		_placed_z = relative
		place_by_z.call(relative)
	# The avatar's map points are unflipped; the layer mirrors exactly as the avatar does, so the climbing poses,
	# which show the character's back, are never mirrored.
	var head := Vector2(avatar.get_anchor(BROW))
	scale.x = avatar.scale.x
	position = Vector2(head.x * avatar.scale.x, head.y) if _is_on_head(shown) else Vector2.ZERO


## Builds a layer on [param parent] for every effect [param worn_by]'s look carries that has a state for its
## action, each placed by [param place] (its state's z, relative: below 0 behind the avatar), and returns them in
## the order worn. The caller frees the layers it had.
static func build_for(worn_by: Avatar, parent: Node, place: Callable = Callable()) -> Array[ItemEffectLayer]:
	var layers: Array[ItemEffectLayer] = []
	var set_data: SpriteAnimationSetData = Assets.item_effects()
	if set_data == null or worn_by == null:
		return layers
	for worn: int in worn_by.get_item_effect_ids():
		if ItemEffects.get_state(set_data, worn, worn_by.action).is_empty():
			continue
		var layer := ItemEffectLayer.new()
		layer.name = StringName("ItemEffect%d" % worn)
		layer.item_id = worn
		layer.effects = set_data
		layer.avatar = worn_by
		if place.is_valid():
			layer.place_by_z = func(relative: int) -> void:
				place.call(layer, relative)
		parent.add_child(layer)
		layers.append(layer)
	return layers


## [param shown] with every frame recolored by [param dye] ([Dye]), or [param shown] itself when undyed. The copy
## is kept, so the same state and dye give the same animation back and assigning it doesn't restart the loop.
static func dyed(shown: SpriteAnimationData, dye: Dictionary) -> SpriteAnimationData:
	if not Dye.is_dyed(dye):
		return shown
	var key: String = "%d:%s" % [shown.get_instance_id(), Dye.describe(dye)]
	if _dyed.has(key):
		return _dyed[key]
	var copy := SpriteAnimationData.new()
	copy.properties = shown.properties
	for piece: SpriteData in shown.frames:
		var recolored := SpriteData.new()
		recolored.texture = Dye.recolor(piece.texture, dye)
		recolored.origin = piece.origin
		recolored.z = piece.z
		recolored.delay = piece.delay
		recolored.properties = piece.properties
		copy.frames.append(recolored)
	if _dyed.size() >= CACHE_LIMIT:
		_dyed.clear()
	_dyed[key] = copy
	return copy


## Whether [param shown] hangs from the head ("pos" 1) rather than from the character's own position.
static func _is_on_head(shown: SpriteAnimationData) -> bool:
	return int(shown.get_property("pos", 0)) == ItemEffects.HEAD_POS
