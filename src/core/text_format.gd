## Text formats shared by the UI and the server's scripts: grouped numbers, text cut to a width, dates.
class_name TextFormat
extends RefCounted

const ELLIPSIS: String = "..."


## [param value] with commas every three digits ("97,097", "-1,234"), as the client's FormatInt64Commas.
static func group_digits(value: int) -> String:
	var text: String = str(absi(value))
	var grouped: String = ""
	while text.length() > 3:
		grouped = "," + text.right(3) + grouped
		text = text.left(-3)
	return ("-" if value < 0 else "") + text + grouped


## [param text] cut to [param width] px in [param font] at [param font_size]: the whole text when it fits (or there
## is no font), else characters dropped from the end until the rest plus [param ellipsis] fits (at least one
## character stays), with [param ellipsis] added. An empty [param ellipsis] just cuts.
## [param strip_trailing] follows the client's Font::TruncateWithEllipsis instead: the text may be cut to nothing,
## and the trailing whitespace of what's left goes before the ellipsis is added (it's measured with it).
static func cut_to_width(
	text: String,
	font: Font,
	font_size: int,
	width: float,
	ellipsis: String = ELLIPSIS,
	strip_trailing: bool = false,
) -> String:
	if font == null or text_width(font, text, font_size) <= width:
		return text
	var keep: int = 0 if strip_trailing else 1
	var shown: String = text
	while shown.length() > keep and text_width(font, shown + ellipsis, font_size) > width:
		shown = shown.left(-1)
	if strip_trailing:
		shown = shown.strip_edges(false, true)
	return shown + ellipsis


## Like [method cut_to_width], but each try is trimmed of whitespace at both ends before it's measured. When not even
## one character plus [param ellipsis] fits, the first character alone is returned (no ellipsis).
static func cut_to_width_trimmed(
	text: String,
	font: Font,
	font_size: int,
	width: float,
	ellipsis: String = ELLIPSIS,
) -> String:
	if font == null or text_width(font, text, font_size) <= width:
		return text
	var shown: String = text
	while shown.length() > 1:
		shown = shown.left(-1)
		var cut: String = shown.strip_edges() + ellipsis
		if text_width(font, cut, font_size) <= width:
			return cut
	return shown


## [param seconds] as the client's duration text (0x14096AAD0, shared by ten callers: the item tooltip's cooldown
## line, both upgrade-scroll paths and seven more). The parts "%dh", "%dm" and "%ds" follow in that order, each only
## when its value is above zero and with nothing between them, so 30 reads "30s", 90 "1m30s", 3600 "1h" and 3661
## "1h1m1s". The callers split the seconds themselves and pass days as 0, so a day or more reads as hours: 86400 is
## "24h", not "1d".
##
## Zero reads "0s", which is this clone's choice: the client's formatter returns an empty string there, and its
## callers answer that case with a line of their own ("The Cooldown is currently active." on the refusal path). No
## live item has a zero cooldown and the wait line is only drawn while more than a millisecond is left, so nothing
## reaches it today; a countdown that runs to zero would want the switch rather than this fallback.
static func duration(seconds: int) -> String:
	var left: int = maxi(seconds, 0)
	var text: String = ""
	for part: Array in [[3600, "h"], [60, "m"], [1, "s"]]:
		var unit: int = int(part[0])
		@warning_ignore("integer_division")
		var value: int = left / unit
		left -= value * unit
		if value > 0:
			text += "%d%s" % [value, part[1]]
	return text if not text.is_empty() else "0s"


## [param unix] (seconds since the Unix epoch, UTC) as "MM/DD/YYYY", which is the date the guild's own
## lines and its journal are drawn in (live CW, 2026-12-09).
static func date(unix: int) -> String:
	var parts: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%02d/%02d/%d" % [parts["month"], parts["day"], parts["year"]]


## [param unix] (seconds since the Unix epoch, UTC) as "hh:mm", which the guild's journal puts before every
## line of a day (live CW, the guild guide's 2026-12-09 capture).
static func clock(unix: int) -> String:
	var parts: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%02d:%02d" % [parts["hour"], parts["minute"]]


## [param unix_ms] (ms since the Unix epoch, UTC) as "YYYY-MM-DD hh:mm".
static func date_time(unix_ms: int) -> String:
	@warning_ignore("integer_division")
	var at: Dictionary = Time.get_datetime_dict_from_unix_time(unix_ms / 1000)
	return "%d-%02d-%02d %02d:%02d" % [at["year"], at["month"], at["day"], at["hour"], at["minute"]]


## How wide [param text] is in [param font] at [param font_size] (0 without a font).
static func text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0
