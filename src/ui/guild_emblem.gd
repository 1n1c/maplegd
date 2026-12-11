## A guild's emblem, drawn from the client's own catalogue (UI/Guild.img/guildEmblem): one background and one
## mark, each in one of sixteen colors, every part a 17 x 17 picture.
## The catalogue keys a part by its id written out in eight digits and its color by the color's own number, which
## starts at 1 ([constant Guilds.FIRST_COLOR]). A mark sits under its category's node, which the data names Animal,
## Plant, Pattern, Letter and Etc while the window labels the last one Other.
## The guild record carries the four numbers (guild.md 17, record +24 .. +30), so anything that shows an emblem -
## the builder, the comparison window, the name tag under a live Guild Tag - draws it through here.
class_name GuildEmblem
extends RefCounted

const UI_NAME: String = "Guild"
const ROOT: String = "guildEmblem/"
const BACKGROUNDS: String = ROOT + "BackGround/%08d/%d"
const MARKS: String = ROOT + "Mark/%s/%08d/%d"
## The node each mark category sits under, in the order [constant Guilds.MARK_CATEGORIES] holds them.
const CATEGORY_NODES: Array[String] = ["Animal", "Plant", "Pattern", "Letter", "Etc"]
## The five labels the window puts on them (SP 6169-6173), where the data's Etc reads as Other.
const CATEGORY_LABELS: Array[String] = ["Animal", "Plant", "Pattern", "Letter", "Other"]
const PART_SIZE := Vector2(17, 17)


## The background [param background] in color [param color], or null when the catalogue has no such part.
static func get_background(background: int, color: int) -> Texture2D:
	return _get_part(BACKGROUNDS % [background, color])


## The mark [param mark] in color [param color], found under whichever category holds that id.
static func get_mark(mark: int, color: int) -> Texture2D:
	var category: int = get_category_of(mark)
	if category < 0:
		return null
	return _get_part(MARKS % [CATEGORY_NODES[category], mark, color])


## Which category of [constant Guilds.MARK_CATEGORIES] holds [param mark] (-1: none does).
static func get_category_of(mark: int) -> int:
	for index: int in Guilds.MARK_CATEGORIES.size():
		var category: Array = Guilds.MARK_CATEGORIES[index]
		if mark >= int(category[0]) and mark <= int(category[1]):
			return index
	return -1


## Shows [param emblem]'s background and mark over each other with their top-left at [param at], on the two
## [TextureRect]s given. A part the catalogue lacks (the "no background" and "no mark" entries among them) simply
## leaves its own picture out.
static func show_on(background_rect: TextureRect, mark_rect: TextureRect, emblem: Dictionary, at: Vector2) -> void:
	background_rect.texture = get_background(
		int(emblem.get("background", 0)), int(emblem.get("background_color", Guilds.FIRST_COLOR))
	)
	mark_rect.texture = get_mark(int(emblem.get("mark", 0)), int(emblem.get("mark_color", Guilds.FIRST_COLOR)))
	for rect: TextureRect in [background_rect, mark_rect]:
		rect.size = rect.texture.get_size() if rect.texture != null else PART_SIZE
		rect.position = place(at, rect.texture)
		rect.visible = rect.texture != null


## Where [param part] goes for an emblem whose own top-left is [param at]. Backgrounds fill the 17 x 17 square,
## but a mark is whatever size it was drawn (7 x 15 to 17 x 17 across the catalogue) and carries no origin, so it
## is centered in the square rather than stretched to it (M: which of the two the client does is unread, and a
## stretch is the one thing the pictures rule out).
static func place(at: Vector2, part: Texture2D) -> Vector2:
	if part == null:
		return at
	return at + ((PART_SIZE - part.get_size()) / 2.0).floor()


static func _get_part(path: String) -> Texture2D:
	var art: UiLayoutData = Assets.ui_layout(UI_NAME)
	if art == null:
		return null
	var sprite: SpriteData = art.get_canvas(path)
	return sprite.texture if sprite != null else null
