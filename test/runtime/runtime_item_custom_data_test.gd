class_name PPRuntimeItemCustomDataTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

const __source: String = 'res://addons/pandora_plus/runtime/runtime_item.gd'

var _potion: PPItemEntity
var _sword: PPItemEntity


func before_test() -> void:
	var items_category := Pandora.get_category(PandoraCategories.ITEMS)
	_potion = Pandora.create_entity("GDUNIT_CD_POTION", items_category).instantiate() as PPItemEntity
	_potion.set_string("name", "Potion")
	_potion.set_bool("stackable", true)
	_sword = Pandora.create_entity("GDUNIT_CD_SWORD", items_category).instantiate() as PPItemEntity
	_sword.set_string("name", "Sword")
	_sword.set_bool("stackable", false)


func after_test() -> void:
	var items_category := Pandora.get_category(PandoraCategories.ITEMS)
	for entity_name in ["GDUNIT_CD_POTION", "GDUNIT_CD_SWORD"]:
		for e in Pandora.get_all_entities(items_category).filter(
				func(e: PandoraEntity): return e.get_entity_name() == entity_name):
			Pandora.delete_entity(e)


func _json_round_trip(item: PPRuntimeItem) -> PPRuntimeItem:
	var parsed = JSON.parse_string(JSON.stringify(item.to_dict()))
	return PPRuntimeItem.from_dict(parsed)


func test_get_set_has_erase() -> void:
	var item := PPRuntimeItem.new(_potion)
	assert_bool(item.has_custom_data()).is_false()
	assert_that(item.get_custom("uses")).is_null()
	assert_int(item.get_custom("uses", 0)).is_equal(0)

	item.set_custom("crafted_by", "player")
	item.set_custom("uses", 3)
	assert_bool(item.has_custom("crafted_by")).is_true()
	assert_str(item.get_custom("crafted_by")).is_equal("player")
	assert_int(item.get_custom("uses")).is_equal(3)

	item.set_custom("uses", null)
	assert_bool(item.has_custom("uses")).is_false()
	item.erase_custom("crafted_by")
	item.erase_custom("missing")
	assert_bool(item.has_custom_data()).is_false()


func test_signal() -> void:
	var item := PPRuntimeItem.new(_potion)
	var events: Array = []
	item.custom_data_changed.connect(func(k, v): events.append([k, v]))
	item.set_custom("uses", 1)
	item.erase_custom("uses")
	item.erase_custom("uses")  # no-op, no signal
	assert_array(events).is_equal([["uses", 1], ["uses", null]])


func test_get_custom_data_is_a_copy() -> void:
	var item := PPRuntimeItem.new(_potion)
	item.set_custom("growth_steps", [1, 2])
	var copy := item.get_custom_data()
	copy["growth_steps"].append(3)
	copy["other"] = true
	assert_array(item.get_custom("growth_steps")).is_equal([1, 2])
	assert_bool(item.has_custom("other")).is_false()


func test_save_without_custom_data_has_no_key() -> void:
	var item := PPRuntimeItem.new(_sword)
	assert_bool(item.to_dict().has("custom_data")).is_false()
	var restored := _json_round_trip(item)
	assert_bool(restored.has_custom_data()).is_false()
	# Old saves (no key at all) load fine
	var data := item.to_dict()
	data.erase("custom_data")
	assert_bool(PPRuntimeItem.from_dict(data).has_custom_data()).is_false()


func test_save_load_with_custom_data() -> void:
	var item := PPRuntimeItem.new(_sword)
	item.set_custom("crafted_by", "player")
	item.set_custom("uses", 5)
	item.set_custom("growth_steps", [1, 2, 3])
	item.set_custom("meta", {"quality": "fine", "bonus": 2.5})

	var restored := _json_round_trip(item)
	assert_str(restored.get_custom("crafted_by")).is_equal("player")
	assert_float(float(restored.get_custom("uses"))).is_equal(5.0)
	assert_int(restored.get_custom("growth_steps").size()).is_equal(3)
	assert_str(restored.get_custom("meta")["quality"]).is_equal("fine")
	assert_float(restored.get_custom("meta")["bonus"]).is_equal(2.5)


func test_to_dict_is_deep_copy() -> void:
	var item := PPRuntimeItem.new(_sword)
	item.set_custom("growth_steps", [1])
	var data := item.to_dict()
	data["custom_data"]["growth_steps"].append(2)
	assert_array(item.get_custom("growth_steps")).is_equal([1])


func test_clone() -> void:
	var item := PPRuntimeItem.new(_sword)
	item.set_custom("growth_steps", [1])
	var copy := item.clone()
	assert_str(copy.get_entity_id()).is_equal(item.get_entity_id())
	assert_bool(copy.is_same_instance(item)).is_false()
	assert_array(copy.get_custom("growth_steps")).is_equal([1])
	copy.get_custom("growth_steps").append(2)
	copy.set_custom("uses", 1)
	assert_array(item.get_custom("growth_steps")).is_equal([1])
	assert_bool(item.has_custom("uses")).is_false()


func _camp_dish() -> PPRuntimeItem:
	var dish := PPRuntimeItem.new(_potion)
	dish.set_custom("crafted_by", "player")
	dish.set_custom("camp_effects", ["regen", "warmth"])
	dish.set_custom("camp_duration", 60.0)
	return dish


func test_custom_data_stacking_rules() -> void:
	var plain_a := PPRuntimeItem.new(_potion)
	var plain_b := PPRuntimeItem.new(_potion)
	assert_bool(plain_a.can_stack_with(plain_b)).is_true()

	var dish_a := _camp_dish()
	var dish_b := _camp_dish()
	# Different custom data (or none on one side): no stacking
	assert_bool(dish_a.can_stack_with(plain_a)).is_false()
	assert_bool(plain_a.can_stack_with(dish_a)).is_false()
	# Same custom data: stacks
	assert_bool(dish_a.can_stack_with(dish_b)).is_true()
	dish_b.set_custom("camp_effects", ["regen", "speed"])
	assert_bool(dish_a.can_stack_with(dish_b)).is_false()
	# A custom name still blocks stacking
	var named := _camp_dish()
	named.set_custom_name("Grandma's stew")
	assert_bool(dish_a.can_stack_with(named)).is_false()


func test_same_custom_data_after_json_load() -> void:
	var dish := _camp_dish()
	dish.set_custom("uses", 2)          # int in memory
	var loaded := _json_round_trip(dish) # float after JSON
	assert_bool(dish.has_same_custom_data(loaded)).is_true()
	# Same item with the JSON-loaded (float) values stacks with the original
	var other := PPRuntimeItem.new(_potion)
	var loaded_data := loaded.get_custom_data()
	for key in loaded_data:
		other.set_custom(key, loaded_data[key])
	assert_bool(other.can_stack_with(dish)).is_true()
	loaded.set_custom("uses", 2.5)
	assert_bool(dish.has_same_custom_data(loaded)).is_false()


func test_inventory_merges_identical_dishes() -> void:
	var inventory := PPInventory.new()
	inventory.add_item(_potion, 2)
	inventory.add_runtime_item(_camp_dish(), 1)
	inventory.add_runtime_item(_camp_dish(), 2)

	var slots := inventory.all_items.filter(func(s): return s != null)
	assert_int(slots.size()).is_equal(2)
	var dish_slot = slots.filter(func(s): return s.has_runtime_item())[0]
	assert_int(dish_slot.quantity).is_equal(3)
	assert_array(dish_slot.runtime_item.get_custom("camp_effects")).is_equal(["regen", "warmth"])


func test_split_keeps_data_on_both_stacks() -> void:
	var slot := PPInventorySlot.new()
	slot.item = _potion
	slot.runtime_item = _camp_dish()
	slot.quantity = 3

	var single := slot.create_single_slot()
	assert_int(slot.quantity).is_equal(2)
	assert_int(single.quantity).is_equal(1)
	assert_bool(slot.has_runtime_item()).is_true()
	assert_bool(single.has_runtime_item()).is_true()
	assert_bool(single.runtime_item.is_same_instance(slot.runtime_item)).is_false()
	assert_bool(single.runtime_item.has_same_custom_data(slot.runtime_item)).is_true()

	# Last piece: the runtime item moves to the new slot
	var one := PPInventorySlot.new()
	one.item = _sword
	var sword := PPRuntimeItem.new(_sword)
	sword.set_custom("crafted_by", "player")
	one.runtime_item = sword
	one.quantity = 1
	var moved := one.create_single_slot()
	assert_object(moved.runtime_item).is_same(sword)
	assert_bool(one.has_runtime_item()).is_false()


func test_inventory_keeps_crafted_item_separate() -> void:
	var inventory := PPInventory.new()
	inventory.add_item(_potion, 2)
	var crafted := PPRuntimeItem.new(_potion)
	crafted.set_custom("crafted_by", "player")
	inventory.add_runtime_item(crafted, 1)

	var slots := inventory.all_items.filter(func(s): return s != null)
	assert_int(slots.size()).is_equal(2)
	var crafted_slot = slots.filter(func(s): return s.has_runtime_item())[0]
	assert_str(crafted_slot.runtime_item.get_custom("crafted_by")).is_equal("player")
	assert_int(crafted_slot.quantity).is_equal(1)
