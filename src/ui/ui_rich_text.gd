## One line of UI text in several colors: [member runs] of [text, color] drawn one after another from the node's
## top-left. The static helpers read Classic World's strings (decomp/spec/ui-drawing.md): a literal backslash-n
## breaks the line and "#c…#" marks a highlight.
##
## The client breaks lines on one set of marks for its tooltips and on another for its windows' own rich text, and
## so does this class; which way a given text goes is the client's to say, and ui-drawing.md's "Rich-text layout"
## names the owner of each.
##
## [method wrap] is the tooltips' way, and the one the canvas's own wrapped text follows ("Tooltip rich-text #
## rules"): it breaks once the pen passes the limit (tested before each character, so the last one may reach past
## it), back at the last space (dropped), after the last "," or "." or before the last ":" or ";" (none of them
## between digits), mid-word when there is none.
##
## [method wrap_window] is the windows' own ("Rich-text layout"): a line that doesn't fit is split against a
## budget 10 px short of the box and retreats to a space, keeping it, or failing that to a full stop.
class_name UiRichText
extends Control

## The highlight "#c…#" gives.
const HIGHLIGHT := Color8(0xFF, 0xCC, 0x00)
## A comma or a full stop is consumed into the line above the break; a colon or a semicolon is not, so it opens
## the line below instead.
const BREAK_AFTER: String = ",."
const BREAK_BEFORE: String = ":;"
## What the window layout holds back from the box before it looks for a break, and the marks it retreats to.
const SPLIT_RESERVE: float = 10.0
const WINDOW_BREAK_AFTER: String = "."
## "#xx" escapes for characters the codes use.
const HEX_ESCAPES: Dictionary[String, String] = { "23": "#", "5C": "\\", "3C": "<", "3E": ">", "26": "&" }
## The string pool's color run: "#fc0xAARRGGBB#" up to "#k".
const COLOR_RUN: String = "fc0x"

## [text, color] runs, left to right (exported, so a scene keeps lines built ahead).
@export var runs: Array[Array] = []:
	set(value):
		runs = value
		queue_redraw()
@export var font: Font
@export var font_size: int = 12


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if font == null:
		return
	var pen := Vector2(0.0, font.get_ascent(font_size))
	for run: Array in runs:
		draw_string(font, pen, run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, run[1])
		pen.x += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## [param text]'s paragraphs (split at its literal "\n"), each a list of [character, color] in [param color] with
## the highlights in [param highlight] (ui-drawing.md "Tooltip rich-text # rules"): "#c" starts one (the c
## consumed), "#" + any other letter starts one keeping that letter as its first glyph, the next "#" ends it (on a
## later line too: "#cAttack Power +50\nMagic Attack +50#" highlights both; live); "#l"
## (consumed) changes no color; "#23" / "#5C" / "#3C" / "#3E" / "#26" draw # \ < > &. A "#" is never drawn.
## The string pool's own color runs are read too: "#fc0xAARRGGBB#" paints what follows in that color until "#k"
## takes the text back to [param color] (guild.md 19's contract lines; the alpha byte is ignored, live drawing
## the glyphs opaque).
static func parse(text: String, color: Color, highlight: Color = HIGHLIGHT) -> Array[Array]:
	var paragraphs: Array[Array] = []
	var highlighted: bool = false
	# The color a "#fc" run put on, or null outside one.
	var painted: Variant = null
	# WZ strings break lines with a literal "\r\n" or "\n"; the "\r" draws nothing.
	for paragraph: String in text.replace("\\r", "").split("\\n"):
		var characters: Array = []
		var index: int = 0
		while index < paragraph.length():
			if paragraph[index] != "#":
				characters.append([paragraph[index], _pen_color(color, highlight, highlighted, painted)])
				index += 1
				continue
			if paragraph.substr(index + 1, 4).to_lower() == COLOR_RUN:
				var closed: int = paragraph.find("#", index + 1)
				if closed > index:
					painted = _read_color(paragraph.substr(index + 5, closed - index - 5))
					index = closed + 1
					continue
			var code: String = paragraph.substr(index + 1, 2).to_upper()
			if HEX_ESCAPES.has(code):
				characters.append([HEX_ESCAPES[code], _pen_color(color, highlight, highlighted, painted)])
				index += 3
				continue
			index += 1
			if highlighted:
				highlighted = false
				continue
			var letter: String = paragraph[index] if index < paragraph.length() else ""
			if letter == "k":
				painted = null
				index += 1
			elif letter == "c" or letter == "l":
				highlighted = letter == "c"
				index += 1
			elif not letter.is_empty() and letter != "#":
				highlighted = true
		paragraphs.append(characters)
	return paragraphs


## [param text] in [param text_font] laid out in lines at most [param width] px wide: each line its runs
## ([text, color]).
## [param reach]: break before the character that would reach past [param width] (dialog texts), instead of once
## the pen has passed it (tooltips). [param keep_space]: a break at a space keeps it at the next line's start (the
## tooltip's dye line, live).
static func wrap(
	text: String,
	color: Color,
	text_font: Font,
	text_size: int,
	width: float,
	reach: bool = false,
	keep_space: bool = false,
	highlight: Color = HIGHLIGHT,
) -> Array[Array]:
	var lines: Array[Array] = []
	for characters: Array in parse(text, color, highlight):
		var start: int = 0
		while true:
			var end: int = _fit(characters, start, text_font, text_size, width, reach)
			lines.append(_runs(characters.slice(start, end)))
			if end >= characters.size():
				break
			start = end
			# A break at a space drops it.
			if characters[start][0] == " " and not keep_space:
				start += 1
	return lines


## [param text] in [param text_font] laid out the way a window's own rich text is (ui-drawing.md "Rich-text
## layout"): each line its runs ([text, color]). A line that fits [param width] from [param margin] is kept whole;
## one that doesn't is cut at the last character to fit [constant SPLIT_RESERVE] short of the box, and that cut
## then retreats to the last space, which stays at the end of the upper line, or failing that to the last full
## stop. Only when neither is there does a word break mid-word.
##
## The reserve is what sets the three lines of a guild invitation: its opening reaches "join" within the box but
## not within the budget, and a word the budget ends before takes the next line whole.
static func wrap_window(
	text: String,
	color: Color,
	text_font: Font,
	text_size: int,
	width: float,
	margin: float = 0.0,
	highlight: Color = HIGHLIGHT,
) -> Array[Array]:
	var lines: Array[Array] = []
	for characters: Array in parse(text, color, highlight):
		var start: int = 0
		while true:
			var end: int = _fit_window(characters, start, text_font, text_size, width, margin)
			lines.append(_runs(characters.slice(start, end)))
			if end >= characters.size():
				break
			start = end
	return lines


## Where the window line starting at [param start] ends.
static func _fit_window(
	characters: Array, start: int, text_font: Font, text_size: int, width: float, margin: float
) -> int:
	# The pen starts at the margin and the box is measured from it, so both ends of the line count it.
	if margin * 2.0 + _advance(characters, start, characters.size(), text_font, text_size) <= width:
		return characters.size()
	var budget: float = width - margin * 2.0 - SPLIT_RESERVE
	var pen: float = 0.0
	var split: int = start
	for index: int in range(start, characters.size()):
		pen += _advance(characters, index, index + 1, text_font, text_size)
		if pen > budget:
			break
		split = index + 1
	for marks: String in [" ", WINDOW_BREAK_AFTER]:
		for index: int in range(split - 1, start - 1, -1):
			if characters[index][0] == marks:
				return index + 1
	return maxi(split, start + 1)


## What [param characters] from [param start] up to [param end] measure across.
static func _advance(characters: Array, start: int, end: int, text_font: Font, text_size: int) -> float:
	if text_font == null:
		return 0.0
	var line: String = ""
	for index: int in range(start, end):
		line += characters[index][0]
	return text_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x


## Where the line starting at [param start] ends: all of it when it fits, else back at the last break.
static func _fit(characters: Array, start: int, text_font: Font, text_size: int, width: float, reach: bool) -> int:
	var pen: float = 0.0
	var last_break: int = -1
	for index: int in range(start, characters.size()):
		var character: String = characters[index][0]
		var advance: float = 0.0
		if text_font != null:
			advance = text_font.get_string_size(character, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		if (pen + advance > width if reach else pen > width) and index > start:
			# A space right at the limit is the break itself.
			if character == " ":
				return index
			return last_break if last_break > start else index
		pen += advance
		if character == " ":
			last_break = index
		elif character in BREAK_AFTER and not _is_in_number(characters, index):
			last_break = index + 1
		elif character in BREAK_BEFORE and not _is_in_number(characters, index):
			last_break = index
	return characters.size()


## Whether the mark at [param index] sits between digits ("1.5x", "1,000"): no break there (live keeps "1.5x" whole).
static func _is_in_number(characters: Array, index: int) -> bool:
	return (
		index > 0 and index + 1 < characters.size() and (characters[index - 1][0] as String).is_valid_int()
		and (characters[index + 1][0] as String).is_valid_int()
	)


## [param characters] ([character, color]) joined into [text, color] runs.
static func _runs(characters: Array) -> Array[Array]:
	var joined: Array[Array] = []
	for entry: Array in characters:
		if not joined.is_empty() and joined[-1][1] == entry[1]:
			joined[-1][0] += entry[0]
		else:
			joined.append([entry[0], entry[1]])
	return joined


## The color a glyph is drawn in: a "#fc" run's own color, else the highlight while one is open, else the text's.
static func _pen_color(color: Color, highlight: Color, highlighted: bool, painted: Variant) -> Color:
	if painted != null:
		return painted
	return highlight if highlighted else color


## "AARRGGBB" as a color, opaque (live draws a color run's glyphs solid).
static func _read_color(digits: String) -> Color:
	if not digits.is_valid_hex_number():
		return Color.WHITE
	var value: int = digits.hex_to_int()
	return Color8((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)
