class_name PPRuntimeItem extends Resource

## Runtime item instance that tracks dynamic state during gameplay
## Base class providing core functionality for per-instance item data
##
## Features:
## - Per-instance identification with unique runtime_id
## - Custom naming support
## - Custom per-instance data (crafter, use counters, ...)
## - Full serialization for save/load
## - Delegate pattern to underlying PPItemEntity

# ============================================================================
# SIGNALS
# ============================================================================

## Emitted when the custom name changes
signal custom_name_changed(old_name: String, new_name: String)

## Emitted when a custom data key is set or removed (value is null when removed)
signal custom_data_changed(key: String, value: Variant)

# ============================================================================
# CORE DATA
# ============================================================================

## Fields of a saved record (see to_dict) that hold instance state, not entity data
const _RECORD_STATE_KEYS: Array[String] = [
	"item_data", "runtime_id", "custom_name", "custom_data"
]

## Serialized item entity data (cached for quick access)
@export var item_data: Dictionary = {}

## Unique instance identifier
var _runtime_id: String = ""

## Reference to the static item entity template
var _item_entity: PPItemEntity

## Custom display name (empty = use entity name)
var _custom_name: String = ""

## Game-defined per-instance data (e.g. "crafted_by", "uses").
## Values must be JSON/save friendly (String, numbers, bool, Array, Dictionary).
var _custom_data: Dictionary = {}

# ============================================================================
# INITIALIZATION
# ============================================================================

func _init(p_item_data: Variant = null) -> void:
	if p_item_data is PPItemEntity:
		# Initialize from entity
		_item_entity = p_item_data
		item_data = _serialize_entity_data(p_item_data)
		_runtime_id = _generate_runtime_id()
	elif p_item_data is Dictionary:
		# Initialize from dictionary (deserialization)
		item_data = _extract_item_data(p_item_data)
		_restore_from_dict(p_item_data)


## Returns the cached entity data of a saved record, without the instance state.
## Older saves nested the whole record inside "item_data" at every save: walk down
## all the levels, the outermost value of each key wins.
static func _extract_item_data(record: Dictionary) -> Dictionary:
	var result := {}
	var level: Variant = record
	while level is Dictionary:
		for key in level:
			if key not in _RECORD_STATE_KEYS and not result.has(key):
				result[key] = level[key]
		level = level.get("item_data")
	return result


func _serialize_entity_data(entity: PPItemEntity) -> Dictionary:
	return {
		"entity_id": entity.get_entity_id(),
		"name": entity.get_item_name(),
		"stackable": entity.is_stackable(),
		"value": entity.get_value(),
		"weight": entity.get_weight()
	}


func _restore_from_dict(data: Dictionary) -> void:
	# Restore runtime ID
	_runtime_id = data.get("runtime_id", _generate_runtime_id())

	# Restore entity reference
	var entity_id = data.get("entity_id", item_data.get("entity_id", ""))
	if entity_id:
		var entity_ref = PandoraReference.new(entity_id, PandoraReference.Type.ENTITY)
		_item_entity = entity_ref.get_entity() as PPItemEntity
		if not _item_entity:
			push_error("PPRuntimeItem: Failed to restore item entity with ID '%s'. Entity may have been deleted." % entity_id)

	# Restore custom name
	_custom_name = data.get("custom_name", "")

	# Restore custom data
	var custom_data = data.get("custom_data", {})
	_custom_data = custom_data.duplicate(true) if custom_data is Dictionary else {}


func _generate_runtime_id() -> String:
	return str(Time.get_unix_time_from_system()) + "_" + str(randi())

# ============================================================================
# INSTANCE IDENTIFICATION
# ============================================================================

## Returns the unique runtime ID (instance ID)
func get_runtime_id() -> String:
	return _runtime_id


## Returns true if this is a valid runtime item with an entity
func is_valid() -> bool:
	return _item_entity != null

# ============================================================================
# CUSTOM NAME
# ============================================================================

## Sets a custom display name for this item instance
func set_custom_name(new_name: String) -> void:
	var old_name = _custom_name
	_custom_name = new_name
	custom_name_changed.emit(old_name, new_name)


## Gets the custom name (empty if not set)
func get_custom_name() -> String:
	return _custom_name


## Returns true if this item has a custom name
func has_custom_name() -> bool:
	return not _custom_name.is_empty()


## Gets the display name (custom name if set, otherwise entity name)
func get_display_name() -> String:
	if has_custom_name():
		return _custom_name
	return get_item_name()

# ============================================================================
# CUSTOM DATA
# ============================================================================

## Gets a custom data value, or `default` when the key is not set
func get_custom(key: String, default: Variant = null) -> Variant:
	return _custom_data.get(key, default)


## Sets a custom data value. Setting null removes the key.
func set_custom(key: String, value: Variant) -> void:
	if value == null:
		erase_custom(key)
		return
	_custom_data[key] = value
	custom_data_changed.emit(key, value)


## Removes a custom data key (no-op if not set)
func erase_custom(key: String) -> void:
	if _custom_data.erase(key):
		custom_data_changed.emit(key, null)


## Returns true if the custom data key is set
func has_custom(key: String) -> bool:
	return _custom_data.has(key)


## Returns true if the item has any custom data
func has_custom_data() -> bool:
	return not _custom_data.is_empty()


## Returns a deep copy of all custom data
func get_custom_data() -> Dictionary:
	return _custom_data.duplicate(true)


## Returns true if both items hold the same custom data (deep comparison;
## int and float are equal when their values are, since saves go through JSON)
func has_same_custom_data(other: PPRuntimeItem) -> bool:
	if not other:
		return false
	return _values_equal(_custom_data, other._custom_data)


static func _values_equal(a: Variant, b: Variant) -> bool:
	var a_num := typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT
	var b_num := typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT
	if a_num and b_num:
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	if a is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _values_equal(a[i], b[i]):
				return false
		return true
	if a is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not _values_equal(a[key], b[key]):
				return false
		return true
	return a == b

# ============================================================================
# ENTITY ACCESSORS (Delegate to _item_entity)
# ============================================================================

## Gets the underlying item entity
func get_item_entity() -> PPItemEntity:
	return _item_entity


## Gets the entity ID
func get_entity_id() -> String:
	if _item_entity:
		return _item_entity.get_entity_id()
	return item_data.get("entity_id", "")


## Gets the item name from entity
func get_item_name() -> String:
	if _item_entity:
		return _item_entity.get_item_name()
	return item_data.get("name", "Unknown Item")


## Gets the item description
func get_description() -> String:
	if _item_entity:
		return _item_entity.get_description()
	return ""


## Gets the item texture
func get_texture() -> Texture:
	if _item_entity:
		return _item_entity.get_texture()
	return null


## Returns true if the item is stackable
func is_stackable() -> bool:
	if _item_entity:
		return _item_entity.is_stackable()
	return item_data.get("stackable", false)


## Gets the item value
func get_value() -> float:
	if _item_entity:
		return _item_entity.get_value()
	return item_data.get("value", 0.0)


## Gets the item weight
func get_weight() -> float:
	if _item_entity:
		return _item_entity.get_weight()
	return item_data.get("weight", 0.0)


## Gets the item rarity
func get_rarity() -> PPRarityEntity:
	if _item_entity:
		return _item_entity.get_rarity()
	return null

# ============================================================================
# COMPARISON
# ============================================================================

## Returns true if two runtime items are the same instance
func is_same_instance(other: PPRuntimeItem) -> bool:
	if not other:
		return false
	return _runtime_id == other._runtime_id


## Returns true if two runtime items reference the same entity type
func is_same_item_type(other: PPRuntimeItem) -> bool:
	if not other:
		return false
	return get_entity_id() == other.get_entity_id()


## Returns true if this item can stack with another
## Override in subclass to add additional conditions (e.g., same enchantments)
func can_stack_with(other: PPRuntimeItem) -> bool:
	if not other:
		return false
	if not is_stackable():
		return false
	if not is_same_item_type(other):
		return false
	# Base implementation: same type, no custom names and the same custom data
	if has_custom_name() or other.has_custom_name():
		return false
	return has_same_custom_data(other)

# ============================================================================
# SERIALIZATION
# ============================================================================

## Converts runtime item to dictionary for saving
func to_dict() -> Dictionary:
	var data = {
		"entity_id": get_entity_id(),
		"runtime_id": _runtime_id,
		"custom_name": _custom_name,
		"item_data": item_data
	}

	# Save custom data (only when set, so existing saves don't change)
	if not _custom_data.is_empty():
		data["custom_data"] = _custom_data.duplicate(true)

	return data


## Creates runtime item from dictionary (deserialization)
static func from_dict(data: Dictionary) -> PPRuntimeItem:
	var runtime = PPRuntimeItem.new(data)
	return runtime


## Returns an independent copy of this instance with a new runtime_id
## (custom data is deep-copied).
func clone() -> PPRuntimeItem:
	var data := to_dict().duplicate(true)
	data["runtime_id"] = _generate_runtime_id()
	return PPRuntimeItem.from_dict(data)

# ============================================================================
# STRING REPRESENTATION
# ============================================================================

func _to_string() -> String:
	var name = get_display_name()
	return "<PPRuntimeItem:%s [%s]>" % [name, _runtime_id.substr(0, 8)]
