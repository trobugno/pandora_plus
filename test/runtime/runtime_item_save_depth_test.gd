class_name PPRuntimeItemSaveDepthTest
extends GdUnitTestSuite
## Saving and loading a runtime item must not nest its record inside itself.
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

const __source: String = 'res://addons/pandora_plus/runtime/runtime_item.gd'

const ROUND_TRIPS := 6
const OLD_SAVE_DEPTH := 34

var _category: PandoraCategory
var _knife: PPItemEntity


func before_test() -> void:
	_category = Pandora.create_category("GDUNIT_SD_TOOLS", Pandora.get_category(PandoraCategories.ITEMS))
	_knife = Pandora.create_entity("GDUNIT_SD_KNIFE", _category).instantiate() as PPItemEntity
	_knife.set_string("name", "Hunting Knife")


func after_test() -> void:
	Pandora.delete_category(_category)


## How many item_data records sit one inside the other.
func _depth(record: Dictionary) -> int:
	var depth := 0
	while record.get("item_data") is Dictionary:
		record = record["item_data"]
		depth += 1
	return depth


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _json_round_trip(item: PPRuntimeItem) -> PPRuntimeItem:
	return PPRuntimeItem.from_dict(_through_json(item.to_dict()))


func _named_knife() -> PPRuntimeItem:
	var item := PPRuntimeItem.new(_knife)
	item.set_custom_name("Old Knife")
	item.set_custom("crafted_by", "player")
	return item


func _assert_live_values(item: PPRuntimeItem) -> void:
	assert_bool(item.is_valid()).is_true()
	assert_str(item.get_entity_id()).is_equal(_knife.get_entity_id())
	assert_str(item.get_custom_name()).is_equal("Old Knife")
	assert_str(item.get_custom("crafted_by")).is_equal("player")


func test_round_trips_keep_depth_and_size() -> void:
	var source := _named_knife()
	# First load turns ints into floats, so compare sizes from there
	var item := _json_round_trip(source)
	var size := JSON.stringify(item.to_dict()).length()
	for i in ROUND_TRIPS:
		item = _json_round_trip(item)
		assert_int(_depth(item.to_dict())).is_equal(1)
		assert_int(JSON.stringify(item.to_dict()).length()).is_equal(size)
	assert_str(item.get_runtime_id()).is_equal(source.get_runtime_id())
	_assert_live_values(item)


## A record as the old code wrote it: every level a full copy, inner ones out of date.
func test_old_nested_save_loads_flat() -> void:
	var source := _named_knife()
	var record := source.to_dict()
	record["custom_name"] = "Stale"
	for i in OLD_SAVE_DEPTH - 1:
		var level := source.to_dict()
		level["custom_name"] = "Stale"
		level["item_data"] = record
		record = level
	record["custom_name"] = "Old Knife"
	assert_int(_depth(record)).is_equal(OLD_SAVE_DEPTH)

	var restored := PPRuntimeItem.from_dict(_through_json(record))
	assert_int(_depth(restored.to_dict())).is_equal(1)
	assert_str(restored.get_runtime_id()).is_equal(source.get_runtime_id())
	_assert_live_values(restored)
	assert_array(restored.item_data.keys()).contains_exactly_in_any_order(source.item_data.keys())
	assert_str(restored.item_data["name"]).is_equal("Hunting Knife")


func test_clones_of_clones_do_not_nest() -> void:
	var source := _named_knife()
	var copy := source
	for i in ROUND_TRIPS:
		copy = copy.clone()
	assert_int(_depth(copy.to_dict())).is_equal(1)
	assert_str(copy.get_runtime_id()).is_not_equal(source.get_runtime_id())
	assert_dict(copy.item_data).is_equal(source.item_data)
	_assert_live_values(copy)


## item_data is exported: keys a game added to it by hand survive the save.
func test_extra_item_data_keys_survive() -> void:
	var item := _named_knife()
	item.item_data["origin"] = "forge"
	for i in ROUND_TRIPS:
		item = _json_round_trip(item)
	assert_str(item.item_data.get("origin", "")).is_equal("forge")
	assert_int(_depth(item.to_dict())).is_equal(1)
