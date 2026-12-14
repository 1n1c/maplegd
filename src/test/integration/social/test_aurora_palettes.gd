## Aurora Stamps and palettes (server/server_aurora.gd,
## server/server_palettes.gd; items.md "Aurora Stamps", "Palettes"): trading
## an exchangeable crate item for a stamp, the stamp coupons, and dyeing /
## cleansing Deco items with their refusals.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## A dyeable cash hat (cash, colorvar 1).
const HAT: int = 1007002
## A cash item without colorvar.
const PLAIN_HAT: int = 1007039
## A dyeable cash weapon (the Weapon Effect Prism's only target kind).
const WEAPON: int = 1702003
const DECO: int = ItemData.Tab.DECO
const USE: int = ItemData.Tab.USE
const CASH: int = ItemData.Tab.CASH

var harness: Harness
var ann: ClientSession


func before_each() -> void:
	harness = Harness.new()
	ann = Social.join_all(harness, ["Ann"])[0]


func after_each() -> void:
	# Dye.random uses the global generator.
	randomize()


func act(action: int, extra: Dictionary) -> Array[Dictionary]:
	harness.send(ann, CashShopPackets.cash_shop(action, extra))
	return harness.step(ann)


func put_deco(item_id: int, data: Dictionary, slot: int = 1) -> int:
	ann.character.inventory.tabs[DECO][slot] = [item_id, 1, data]
	return slot


## Sends a color picked in the picker window for Cash slot [param palette_slot] on Deco slot [param deco_slot].
func pick(palette_slot: int, deco_slot: int, mode: int, dye: Dictionary) -> Array[Dictionary]:
	return act(
		CashShopRules.Action.PICK_PALETTE_COLOR,
		{ "palette_slot": palette_slot, "deco_slot": deco_slot, "mode": mode, "dye": dye },
	)


## What a refused palette answers with.
func refusal_replies() -> Array[Dictionary]:
	var replies: Array[Dictionary] = [
		CashShopPackets.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }),
		CharacterPackets.stat_changed({ }, true),
	]
	return replies


func test_an_exchangeable_crate_item_trades_for_one_stamp() -> void:
	var slot: int = put_deco(HAT, { Crates.EXCHANGEABLE_KEY: true })
	var replies: Array[Dictionary] = act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": slot })
	assert_false(ann.character.inventory.tabs[DECO].has(slot))
	assert_eq(ann.character.inventory.count_item(Aurora.STAMP), 1)
	assert_eq(
		Harness.with_op(replies, Packet.INVENTORY_OPERATION),
		[
			InventoryPackets.inventory_operation(DECO, { slot: [HAT, 0] }),
			InventoryPackets.inventory_operation(USE, { 1: [Aurora.STAMP, 1] }, true),
		],
	)


func test_a_bound_item_or_a_full_use_tab_keeps_it() -> void:
	var bound: int = put_deco(HAT, { })
	var refused: Array[Dictionary] = [CharacterPackets.stat_changed({ }, true)]
	assert_eq(act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": bound }), refused)
	var crate_item: int = put_deco(HAT, { Crates.EXCHANGEABLE_KEY: true }, 2)
	Social.fill_tab(ann, USE, Social.RED_POTION)
	assert_eq(act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": crate_item }), refused)
	assert_true(ann.character.inventory.tabs[DECO].has(crate_item))
	assert_false(Aurora.is_exchangeable([HAT, 1]))
	assert_true(Aurora.is_exchangeable([HAT, 1, { Crates.EXCHANGEABLE_KEY: true }]))


func test_stamps_cannot_be_exchanged_inside_the_cash_shop() -> void:
	var slot: int = put_deco(HAT, { Crates.EXCHANGEABLE_KEY: true })
	ann.in_cash_shop = true
	assert_eq(act(CashShopRules.Action.EXCHANGE_STAMP, { "slot": slot }), [] as Array[Dictionary])


func test_a_palette_coupon_gives_a_30_day_mystery_palette() -> void:
	var slot: int = Social.give(ann, Aurora.PALETTE_COUPON)
	var before: int = int(Time.get_unix_time_from_system() * 1000.0)
	act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })
	assert_false(ann.character.inventory.has(Aurora.PALETTE_COUPON))
	var entry: Array = ann.character.inventory.tabs[CASH][1]
	assert_eq(int(entry[0]), ServerAurora.MYSTERY_PALETTE)
	var lasts: int = int(entry[2][CashShopRules.EXPIRE_KEY]) - before
	assert_between(lasts, 30 * ServerCashShop.DAY_MS - 5000, 30 * ServerCashShop.DAY_MS + 5000)


func test_a_cleanser_coupon_with_a_full_cash_tab_says_so() -> void:
	var slot: int = Social.give(ann, Aurora.CLEANSER_COUPON)
	Social.fill_tab(ann, CASH, 5120001)
	var replies: Array[Dictionary] = act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })
	assert_eq(Harness.with_op(replies, Packet.NOTICE_LINE).size(), 1)
	assert_true(ann.character.inventory.has(Aurora.CLEANSER_COUPON))


func test_the_stamps_open_the_stamp_shop() -> void:
	var slot: int = Social.give(ann, Aurora.STAMP)
	var replies: Array[Dictionary] = act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })
	assert_eq(Harness.with_op(replies, Packet.NPC_DIALOG).size(), 1)


func test_other_use_items_only_free_the_client() -> void:
	var slot: int = Social.give(ann, Social.RED_POTION)
	assert_eq(act(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot }), [CharacterPackets.stat_changed({ }, true)])


func test_a_mystery_palette_dyes_a_bound_dyeable_item() -> void:
	seed(2024)
	var palette: int = Social.give(ann, Palettes.MYSTERY_PALETTE)
	var deco: int = put_deco(HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	var result: Dictionary = Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)
	assert_eq(int(result["item_id"]), HAT)
	assert_eq(result["old"], { })
	assert_false((result["new"] as Dictionary).is_empty())
	assert_eq(ann.character.inventory.tabs[DECO][deco][2][Dye.DATA_KEY], result["new"])
	assert_false(ann.character.inventory.has(Palettes.MYSTERY_PALETTE))


## The three palettes whose color the player picks store exactly what the picker sent: the server rolls nothing
## (items.md 10 "The picker window", "The request").
func test_a_premium_palette_stores_the_picked_color() -> void:
	var palette: int = Social.give(ann, Palettes.PREMIUM_PALETTE)
	var deco: int = put_deco(HAT, { })
	var picked: Dictionary = { "range": 3, "tone": 200, "chroma": 150, "brightness": 60 }
	var replies: Array[Dictionary] = pick(palette, deco, 2, picked)
	var result: Dictionary = Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)
	assert_eq(int(result["palette_id"]), Palettes.PREMIUM_PALETTE)
	assert_eq(result["new"], Dye.flagged(picked, Dye.FLAG_ITEM))
	assert_eq(result["new_effect"], Dye.flagged(picked, Dye.FLAG_ITEM_EFFECT), "the item's effect too")
	assert_eq(ann.character.inventory.tabs[DECO][deco][2][Dye.DATA_KEY], result["new"])
	assert_false(ann.character.inventory.has(Palettes.PREMIUM_PALETTE))


## Type 4 writes the effect dye alone and leaves the weapon's own color where it was.
func test_the_weapon_effect_prism_dyes_only_the_effect() -> void:
	var palette: int = Social.give(ann, Palettes.WEAPON_EFFECT_PRISM)
	var worn: Dictionary = { "range": 1, "tone": 10, "chroma": 100, "brightness": 100 }
	var deco: int = put_deco(WEAPON, { Dye.DATA_KEY: worn })
	var picked: Dictionary = { "range": 5, "tone": 99, "chroma": 120, "brightness": 80 }
	var replies: Array[Dictionary] = pick(palette, deco, 3, picked)
	var result: Dictionary = Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)
	assert_eq(result["new"], worn, "the weapon keeps its own dye")
	assert_eq(result["new_effect"], Dye.flagged(picked, Dye.FLAG_ITEM_EFFECT | Dye.FLAG_WEAPON_EFFECT))
	assert_true(Dye.is_weapon_effect(ann.character.inventory.tabs[DECO][deco][2][Dye.EFFECT_KEY]))


## Re-dyeing an item that already carries a weapon-effect dye keeps it in mode 1 and drops it in mode 4.
func test_keeping_or_re_dyeing_a_weapon_effect() -> void:
	var effect: Dictionary = Dye.flagged({ "range": 0, "tone": 77, "chroma": 100, "brightness": 100 }, 6)
	var picked: Dictionary = { "range": 0, "tone": 12, "chroma": 100, "brightness": 100 }
	var kept: int = Social.give(ann, Palettes.COLORING_PRISM)
	var deco: int = put_deco(HAT, { Dye.EFFECT_KEY: effect })
	var replies: Array[Dictionary] = pick(kept, deco, 1, picked)
	assert_eq(
		Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)["new_effect"],
		effect,
	)
	var redye: int = Social.give(ann, Palettes.COLORING_PRISM)
	var other: int = put_deco(HAT, { Dye.EFFECT_KEY: effect }, 2)
	replies = pick(redye, other, 4, picked)
	assert_eq(
		Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)["new_effect"],
		Dye.flagged(picked, Dye.FLAG_ITEM_EFFECT),
	)


func test_a_picked_color_is_clamped() -> void:
	var palette: int = Social.give(ann, Palettes.PREMIUM_PALETTE)
	var deco: int = put_deco(HAT, { })
	var replies: Array[Dictionary] = pick(palette, deco, 2, { "range": 40, "tone": -3, "brightness": 900 })
	var result: Dictionary = Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)
	assert_eq(
		result["new"],
		{ "range": 6, "tone": 0, "chroma": 100, "brightness": 199, Dye.FLAGS_KEY: Dye.FLAG_ITEM },
	)


## Each kind of palette takes its own request: the two that need no color refuse a picked one and the three that
## do refuse the plain use.
func test_each_palette_takes_its_own_request() -> void:
	var mystery: int = Social.give(ann, Palettes.MYSTERY_PALETTE)
	var deco: int = put_deco(HAT, { })
	assert_eq(pick(mystery, deco, 2, { "tone": 5 }), refusal_replies())
	assert_true(ann.character.inventory.has(Palettes.MYSTERY_PALETTE))
	var premium: int = Social.give(ann, Palettes.PREMIUM_PALETTE)
	assert_eq(
		act(CashShopRules.Action.USE_PALETTE, { "palette_slot": premium, "deco_slot": deco }),
		refusal_replies(),
	)
	assert_true(ann.character.inventory.has(Palettes.PREMIUM_PALETTE))


func test_palette_types() -> void:
	assert_eq(Palettes.get_type(Palettes.COLORING_PRISM), 1)
	assert_eq(Palettes.get_type(Palettes.PALETTE_CLEANSER), 2)
	assert_eq(Palettes.get_type(Palettes.PREMIUM_PALETTE), 3)
	assert_eq(Palettes.get_type(Palettes.WEAPON_EFFECT_PRISM), 4)
	assert_eq(Palettes.get_type(Palettes.MYSTERY_PALETTE), 100)
	assert_eq(Palettes.get_type(HAT), 0)
	for palette: int in [Palettes.COLORING_PRISM, Palettes.PREMIUM_PALETTE, Palettes.WEAPON_EFFECT_PRISM]:
		assert_true(Palettes.picks_color(palette))
		assert_true(Palettes.dyes(palette))
	assert_false(Palettes.picks_color(Palettes.MYSTERY_PALETTE))
	assert_false(Palettes.picks_color(Palettes.PALETTE_CLEANSER))


func test_a_premium_palette_refuses_an_item_without_the_badge() -> void:
	var palette: int = Social.give(ann, Palettes.PREMIUM_PALETTE)
	var deco: int = put_deco(PLAIN_HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	assert_eq(
		replies,
		[
			CashShopPackets.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }),
			CharacterPackets.stat_changed({ }, true),
		],
	)
	assert_true(ann.character.inventory.has(Palettes.PREMIUM_PALETTE))


func test_a_cleanser_takes_the_dye_off() -> void:
	seed(7)
	var dye: Dictionary = Dye.random()
	var cleanser: int = Social.give(ann, Palettes.PALETTE_CLEANSER)
	var deco: int = put_deco(HAT, { Dye.DATA_KEY: dye })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": cleanser, "deco_slot": deco },
	)
	var result: Dictionary = Social.event(replies, Packet.CASH_SHOP_EVENT, CashShopRules.Event.PALETTE_RESULT)
	assert_eq(result["old"], dye)
	assert_eq(result["new"], { })
	assert_false((ann.character.inventory.tabs[DECO][deco][2] as Dictionary).has(Dye.DATA_KEY))


func test_palette_refusals() -> void:
	var label: String = Palettes.NOT_MYSTERY_LABEL
	assert_eq(Palettes.get_refusal(Palettes.MYSTERY_PALETTE, []), label)
	assert_eq(Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [HAT, 1, { }]), "")
	assert_eq(
		Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [HAT, 1, { Crates.EXCHANGEABLE_KEY: true }]),
		label,
		"still exchangeable",
	)
	assert_eq(
		Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [HAT, 1, { CashShopRules.EXPIRE_KEY: 5 }]),
		label,
		"time-limited",
	)
	assert_eq(Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [PLAIN_HAT, 1, { }]), label, "not dyeable")
	assert_eq(Palettes.get_refusal(Palettes.MYSTERY_PALETTE, [Social.SWORD, 1, { }]), label, "not cash")
	assert_eq(Palettes.get_refusal(Palettes.PALETTE_CLEANSER, [HAT, 1, { }]), Palettes.NOT_DYED)
	assert_eq(Palettes.get_refusal(Palettes.PREMIUM_PALETTE, [HAT, 1, { }]), "")
	assert_eq(
		Palettes.get_refusal(Palettes.PREMIUM_PALETTE, [PLAIN_HAT, 1, { }]),
		Palettes.NOT_DECORATION,
		"no Starlight badge",
	)
	assert_true(Palettes.is_palette(Palettes.PREMIUM_PALETTE))
	assert_true(Palettes.dyes(Palettes.PREMIUM_PALETTE))
	assert_false(Palettes.dyes(Palettes.PALETTE_CLEANSER))
	# The Weapon Effect Prism dyes a weapon's effect, so only a weapon will do.
	assert_eq(Palettes.get_refusal(Palettes.WEAPON_EFFECT_PRISM, [WEAPON, 1, { }]), "")
	assert_eq(
		Palettes.get_refusal(Palettes.WEAPON_EFFECT_PRISM, [HAT, 1, { }]),
		Palettes.NOT_EFFECT_WEAPON,
		"not a weapon",
	)
	assert_eq(Palettes.get_refusal(Palettes.COLORING_PRISM, [HAT, 1, { }]), "")
	assert_eq(Palettes.get_refusal(Palettes.COLORING_PRISM, [PLAIN_HAT, 1, { }]), Palettes.NOT_LABEL)
	# The Cleanser also takes an effect dye off, so an item carrying only that one is its target too.
	assert_eq(Palettes.get_refusal(Palettes.PALETTE_CLEANSER, [HAT, 1, { Dye.EFFECT_KEY: { "tone": 3 } }]), "")


func test_a_refused_palette_is_kept() -> void:
	var palette: int = Social.give(ann, Palettes.MYSTERY_PALETTE)
	var deco: int = put_deco(PLAIN_HAT, { })
	var replies: Array[Dictionary] = act(
		CashShopRules.Action.USE_PALETTE,
		{ "palette_slot": palette, "deco_slot": deco },
	)
	assert_eq(
		replies,
		[
			CashShopPackets.cash_shop_event(CashShopRules.Event.PALETTE_FAILED, { }),
			CharacterPackets.stat_changed({ }, true),
		],
	)
	assert_true(ann.character.inventory.has(Palettes.MYSTERY_PALETTE))


## The exchange coupons hand over what they promise. The Turkey deals (2026-11-23) rotated out before the clone
## listed them, so only their coupons are built; the holiday ones (2026-12-09) are on the shop's menu as well.
func test_the_exchange_coupons_give_what_they_promise() -> void:
	var priced: Dictionary[int, int] = { }
	for good: Array in AuroraStampShopScript.GOODS:
		priced[int(good[0])] = int(good[2])
	for deal: Array in [
		# The Turkey rotation: its coupons work, but the shop no longer sells them.
		[2430066, 0, 5000018],
		[2430067, 0, 1802010],
		[2430068, 0, 3015043],
		[AuroraStampShopScript.GREEN_CHAIR_COUPON, 150, 3015050],
		[AuroraStampShopScript.RED_CHAIR_COUPON, 150, 3015051],
		[AuroraStampShopScript.TREE_COUPON, 200, 5010009],
		[AuroraStampShopScript.SNOWMAN_COUPON, 200, 5010010],
	]:
		var coupon: int = int(deal[0])
		assert_eq(priced.get(coupon, 0), int(deal[1]), "coupon %d costs its stamps" % coupon)
		var slot: int = Social.give(ann, coupon)
		harness.send(ann, InventoryPackets.script_item(ItemData.Tab.USE, slot, coupon))
		harness.step(ann)
		assert_true(ann.character.inventory.has(int(deal[2])), "coupon %d gives item %d" % [coupon, int(deal[2])])
	# The Turkey is a pet, so its slot carries a pet record with its own 30 days, not a bare stack.
	for entry: Variant in (ann.character.inventory.tabs[ItemData.Tab.CASH] as Dictionary).values():
		if entry is Array and int(entry[0]) == 5000018:
			var pet: Dictionary = entry[2] if (entry as Array).size() > 2 else { }
			assert_gt(int(pet.get("serial", 0)), 0, "the Turkey has a pet record")
			assert_gt(int(pet.get("expire", 0)), 0, "and its own life")


## The Maplemas Furniture Box offers its six pieces and gives the one picked (CW v3.0, the box's own description).
func test_the_maplemas_box_gives_the_piece_picked() -> void:
	var slot: int = Social.give(ann, 2430070)
	harness.send(ann, InventoryPackets.script_item(ItemData.Tab.USE, slot, 2430070))
	var menu: Dictionary = Harness.first_op(harness.step(ann), Packet.NPC_DIALOG)
	assert_eq(int(menu["type"]), NpcDialogs.ASK_MENU, "it asks which piece")
	for piece: int in [3000092, 3000093, 3000094, 3000095, 3000096, 3000097]:
		assert_string_contains(str(menu["text"]), "#t%d#" % piece)
	harness.send(ann, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 2))
	harness.step(ann)
	assert_true(ann.character.inventory.has(3000094), "the third piece arrives")
	assert_false(ann.character.inventory.has(3000092), "and only that one")
	assert_false(ann.character.inventory.has(2430070), "the box is used up")


## The Mysterious Love Letter gives the 27 Fame it promises, and says so the way a quest's fame reward does.
func test_the_love_letter_gives_its_fame() -> void:
	var before: int = ann.character.stats.fame
	var slot: int = Social.give(ann, 2430072)
	harness.send(ann, InventoryPackets.script_item(ItemData.Tab.USE, slot, 2430072))
	var replies: Array[Dictionary] = harness.step(ann)
	assert_eq(ann.character.stats.fame, before + 27, "the fame arrives")
	var messages: Array[Dictionary] = Harness.with_op(replies, Packet.MESSAGE).filter(
		func(message: Dictionary) -> bool:
			return int(message.get("type", -1)) == MessagePackets.INC_FAME,
	)
	assert_eq(messages.size(), 1, "and is announced")
	assert_false(ann.character.inventory.has(2430072), "the letter is used up")


## The two event boxes give one of their own pool (Nexon's December patch notes): the Winter Box a snowboard or a
## winter treat, Maple Claws' Gift Box a treat, an ornament or the Snowball.
func test_the_event_boxes_give_one_of_their_pool() -> void:
	for box: Array in [
		[2430069, [1442014, 1442015, 1442016, 2020032, 2020038, 2020039, 2020040, 2020041, 2020042]],
		[
			2430071,
			[
				2020032,
				2020033,
				2020034,
				2020035,
				2020036,
				2020037,
				2070008,
				3992000,
				3992001,
				3992003,
				3992004,
				3992024,
				3992025,
				3992026,
				3992035,
				3992036,
				3992037,
			],
		],
	]:
		var pool: Array = box[1]
		var slot: int = Social.give(ann, int(box[0]))
		harness.send(ann, InventoryPackets.script_item(ItemData.Tab.USE, slot, int(box[0])))
		harness.step(ann)
		var got: Array = pool.filter(
			func(item_id: int) -> bool:
				return ann.character.inventory.has(item_id),
		)
		assert_eq(got.size(), 1, "box %d gave one of its pool, not %s" % [int(box[0]), got])
		assert_false(ann.character.inventory.has(int(box[0])), "box %d is used up" % int(box[0]))
		for item_id: int in got:
			ann.character.inventory.take_item(item_id, 99)
