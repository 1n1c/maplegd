## The draw order inside a life container (field/life_draw_order.gd): what the sort does with a node whose
## owner is no longer there.
extends "res://test/fixtures/cw_test.gd"


## An effect drawn beside a mob is the container's own child, so it outlives a mob that dies while it is still
## playing - several at once when Heal clears a group of undead. The metadata then names a freed node, which the
## sort has to weigh without casting it, and the orphan falls back to its own key above the layer's life.
func test_an_effect_outliving_the_mob_it_was_pinned_to_is_still_sorted() -> void:
	var container := Node2D.new()
	add_child_autofree(container)
	var standing := Node2D.new()
	container.add_child(standing)
	var gone := Node2D.new()
	container.add_child(gone)
	var effect := Node2D.new()
	container.add_child(effect)
	effect.set_meta(LifeDrawOrder.OWNER_META, gone)
	effect.set_meta(LifeDrawOrder.SIDE_META, 1)
	container.remove_child(gone)
	gone.free()
	LifeDrawOrder.sort(container)
	assert_eq(container.get_child_count(), 2, "the mob is gone and the two others are left")
	assert_true(is_instance_valid(effect), "the effect plays on")
	assert_eq(effect.get_parent(), container, "still in the container it was put in")
	assert_eq(
		[container.get_child(0), container.get_child(1)],
		[standing, effect],
		"and it sorts by its own key, after the life of the layer",
	)
