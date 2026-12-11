## Field effects' messages (field.md "Field effects and KPQ" 1): the subtypes and the builder.
## The ops stay in [Packet], the op registry.
class_name FieldEffectPackets
extends RefCounted

## The subtypes ("subtype").
const SUMMON: int = 0
const TREMBLE: int = 1
const OBJECT_SHOW: int = 2
const OBJECT_HIDE: int = 3
const SCREEN: int = 4
const SOUND: int = 7
## The boss HP bar at the top of the screen (mobs.md 15), the client's case 8.
const BOSS_HP_GAUGE: int = 8


## Field effect [param subtype] with its [param fields] (summon: n, x, y; tremble: heavy, delay_ms; object show /
## hide: name (and prefix); screen: path; sound: name, volume, delay_ms; boss HP gauge: template, hp, max_hp,
## color, bg_color, name).
static func field_effect(subtype: int, fields: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.FIELD_EFFECT, "subtype": subtype }
	message.merge(fields)
	return message


## The boss HP bar for [param template_id] at [param hp] of [param max_hp], in the mob's two `Gage` colors and under
## its [param boss_name]. HP at or below zero takes the bar off the screen, as the client's own show does.
static func boss_hp_gauge(
	template_id: int, hp: int, max_hp: int, color: int, bg_color: int, boss_name: String
) -> Dictionary:
	return field_effect(
		BOSS_HP_GAUGE,
		{
			"template": template_id,
			"hp": hp,
			"max_hp": max_hp,
			"color": color,
			"bg_color": bg_color,
			"name": boss_name,
		},
	)
