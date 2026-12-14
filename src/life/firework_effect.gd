## The squibs a firework throws around a character ([Fireworks]): the weather art's squib0-4, each played once at
## a random spot within [constant Fireworks.SPREAD] of the character and [constant Fireworks.HEIGHT] above its
## feet, on the field's free effect layer so they stay where they went off rather than following anyone.
## [br]What CW draws is its server's business and nobody has read it, so the art is the firework art the client
## has (the Fireworks weather item's) and the arrangement is the clone's own.
class_name FireworkEffect
extends RefCounted

const ART: String = "MapHelper"


## Throws [param bursts] squibs around [param at] on [param parent].
static func play(parent: Node2D, at: Vector2, bursts: int) -> void:
	if parent == null or bursts <= 0:
		return
	var layout: UiLayoutData = Assets.ui_layout(ART)
	if layout == null:
		return
	for index: int in bursts:
		var squib: SpriteAnimationData = _get_squib(layout, index % Fireworks.SQUIBS)
		var spread := Vector2(Fireworks.SPREAD)
		var spot := Vector2(randf_range(-spread.x, spread.x), -Fireworks.HEIGHT - randf_range(0.0, spread.y))
		OneShotEffect.play(parent, squib, at + spot)


## Squib [param index]'s frames as a one-shot animation, or null when the art has none.
static func _get_squib(layout: UiLayoutData, index: int) -> SpriteAnimationData:
	var frames: Array[SpriteData] = []
	var frame: int = 0
	while true:
		var canvas: SpriteData = layout.get_canvas("%s/%d" % [Fireworks.SQUIB_PATH % index, frame])
		if canvas == null:
			break
		frames.append(canvas)
		frame += 1
	if frames.is_empty():
		return null
	var animation := SpriteAnimationData.new()
	animation.frames = frames
	return animation
