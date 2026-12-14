## Personal shops' shared rules and wire values (social.md "Personal shops"): the shop states, the listings each
## permit allows, and the most per bundle and the highest total price. The shops themselves live on the server
## ([ServerPlayerShops]).
class_name PlayerShops
extends RefCounted

const SETUP: int = 1
const OPEN: int = 2
## The store permits' own ids (social.md 1): Regular 12 listings, the seasonal ones 18, Special 24, each from the
## item's own "maxEntityCount", so a permit a later patch adds needs nothing written here. The 50300xx merchants
## carry the same field for the hired merchant, which the clone doesn't have, so the range is what makes a permit.
const PERMIT_FIRST: int = 5140000
const PERMIT_LAST: int = 5140999
const LISTINGS_KEY: String = "maxEntityCount"
const MAX_PER_BUNDLE: int = 9999
const MAX_TOTAL_PRICE: int = 499_999_999_999


## How many listings [param item_id] allows at once, 0 for an item that is no store permit.
static func get_listings(item_id: int) -> int:
	if item_id < PERMIT_FIRST or item_id > PERMIT_LAST:
		return 0
	var item: ItemData = Assets.item(item_id)
	return maxi(int(item.info.get(LISTINGS_KEY, 0)), 0) if item != null else 0
