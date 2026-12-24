# 📜 Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---
## [1.2.11-core] (Current) - 2026-12-24

#### 🔌 API Additions

- 🎁 **Custom per-instance data on `PPRuntimeItem`.** Store data that belongs to one item instance and must travel with it (who crafted it, a use counter, ...): `get_custom(key, default)`, `set_custom(key, value)` (null removes the key), `erase_custom(key)`, `has_custom(key)`, `has_custom_data()`, `get_custom_data()` (deep copy) and the `custom_data_changed(key, value)` signal.
- Saved by `to_dict()` as `custom_data` only when set, so existing saves don't change. Values go through the save as JSON, so numbers come back as float.
- Items with custom data stack only with items holding the **same** custom data (deep comparison; `2` and `2.0` count as equal, since saves turn numbers into floats). Items with different data, or with a custom name, keep their own slot. Splitting one piece off a stack (`PPInventorySlot.create_single_slot()`) now keeps the data on both stacks: the new slot gets a `clone()` of the runtime item.
- New `PPRuntimeItem.clone()`: an independent deep copy with a new `runtime_id`.
- New `PPRuntimeItem.has_same_custom_data(other)`.

#### 🐛 Bug Fixes

- 🔧 **Saves no longer grow every time a `PPRuntimeItem` is saved and loaded.** Each save/load cycle (and each `clone()`) stored the item's whole previous record inside `item_data`, one level deeper every time, until the save could become too deep for JSON to read. `item_data` now holds only the cached entity data, including any keys you added to it yourself. Existing saves are flattened when loaded, keeping the current values; no migration needed.
- 🔧 **`PPQuestManager.is_quest_active()` no longer returns `true` for completed or failed quests.** It looked the quest up in every list, so a closed quest still counted as active. It now checks only the active quests; use `find_quest()` to look a quest up in any state.

---
## [1.2.10-core] - 2026-10-04

#### 🐛 Bug Fixes

- 🔧 **Quests keep their "Auto Complete" and "Hidden" options after a reload.** `PPQuest.save_data()` never wrote `auto_complete` or `hidden`, so on reload they fell back to their defaults: a quest meant to be completed by hand (e.g. by talking to its giver) auto-completed as soon as its objectives were done, and hidden quests became visible. Both are now always saved. Quests saved before this fix still need the options re-set once and the data saved again.

---
## [1.2.9-core] - 2026-09-28

#### 🐛 Bug Fixes

- 🔧 **Critical hits deal 150% damage again when `crit_damage` is 0.** `PPCombatCalculator` fell back to a built-in base of `1.5` instead of `150` (the `crit_damage_base` setting is a percentage), so when the setting was left at its default — which Godot does not write to `project.godot` — a critical hit dealt 1.5% of the damage instead of 150%. The fallback now matches the setting's default.
  **Upgrade note:** `PPCombatCalculator.CRIT_DAMAGE_BASE` is a percentage (`150` = x1.5). Code that reads it directly as a multiplier must divide it by 100.
- 🔧 **`DEFENSE_REDUCTION_FACTOR` fallback aligned with its project setting** (`0.5` instead of `0.01`). The value is not used by the current damage formulas, so damage is unchanged — this only keeps the property consistent for code that reads it.

---
## [1.2.8-core] - 2026-08-10

#### 🔧 Maintenance

- 🧹 Maintenance release — version bump and internal tooling updates. No functional changes to the addon API.

---
## [1.2.7-core] - 2026-05-13

#### ✨ Enhancements

- ✨ **`PPRuntimeStats.get_effective_stat()` accepts an optional `exclude_source_prefix`** — pass e.g. `"status_"` to compute the effective max excluding status-induced modifiers (useful for HUD limitator bar overlays). Empty prefix (default) uses the cached fast path; non-empty bypasses cache and computes on demand. Modifier source convention: use prefixes like `"status_"`, `"equipment_"`, `"buff_"` etc. for clean filtering.
- ✨ **`PPNPCEntity.get_loot_table()` + `has_loot_table()`** — new built-in API for NPC drop tables. The `loot_table` array property (of `item_drop_property`) is now configured by `plugin.gd` on the NPCs Pandora category, with default `Category Filter` set to Items. Replaces the pattern of stashing mob drops in `custom_data` arrays — discoverable, type-safe, editable in Pandora UI.
- ✨ **`PPRecipeUtils.find_matching_recipe(inventory, recipe_type)`** — new convenience method returning the first recipe craftable from a given inventory, optionally filtered by recipe type ("Crafting", "Smithing", "Alchemy", or custom). Replaces ~10 lines of manual filtering on crafting UI panels.

#### 🐛 Bug Fixes

- 🔧 **`PPRuntimeStats._init()` else branch no longer drops default stats** — the no-argument constructor called `_create_default_stats_data()` but discarded its return value, leaving `base_stats_data = {}` instead of the 8-stat baseline. Projects using `PPRuntimeStats.new()` without parameters previously had to set `base_stats_data` manually as a workaround. Now `PPRuntimeStats.new()` correctly initializes with health=100, mana=100, defense=5, attack=5, att_speed=1.0, crit_rate=0, crit_damage=0, mov_speed=10.
- 🔧 **Fixed corrupted "undefined" extension properties surviving across plugin reinstalls** — when migrating an existing project to Pandora+, extension-typed properties (`stats_property`, `quest_property`, `recipe_property`) that had been previously saved with type `"undefined"` (from a corrupted prior install) were not being repaired. The migration code's `if not has_entity_property()` check returned `true` for these corrupted properties, so they were silently kept and never replaced.
- 🔧 New helper `_ensure_property()` in `plugin.gd` now detects and repairs `undefined`-typed extension properties on every plugin load — deletes the broken entry and recreates it with the correct type. Applies automatically; users only need to update Pandora+ and restart Godot.
- 🔧 Affected migration paths: NPC `base_stats`, Quests `quest_data`, Recipes `recipe_property`.

---
## [1.2.6-core] - 2026-04-12

#### ✨ New Features

- 🎁 **Option Property** — New generic dropdown extension property with per-instance configurable options managed via Pandora's lateral property settings panel. Options are set as a comma-separated string in the "Options" setting

#### 🐛 Bug Fixes

- 🔧 Fixed `owner.get_parent()` null crash on editor startup in all window-based UI components (`rewards_window.gd`, `objectives_window.gd`, `ingredients_window.gd`) — added null guard for `owner`
- 🔧 Fixed `option_property` dropdown not updating when editing options in the settings panel — `refresh()` now uses `call_deferred()` to avoid `add_child()` conflict during parent node setup
- 🔧 Fixed focus loss when editing string-type settings in the property settings panel — replaced `text_changed` with `text_submitted` + `focus_exited` to prevent UI rebuild on every keystroke

---
## [1.2.5-core] - 2026-03-28

#### ✨ New Features

- 🎁 **Recipe Discovery System** — New methods in `PPRecipeUtils` for managing unlocked recipes:
  - `get_unlocked_recipes()` — Returns only recipes the player has unlocked
  - `get_unlocked_recipes_by_type(recipe_type)` — Unlocked recipes filtered by type (Crafting, Smithing, etc.)
  - `get_craftable_recipes(inventory)` — Unlocked recipes the player can currently craft
  - `unlock_recipe(recipe)` — Unlocks a recipe for the player
  - `is_recipe_unlocked(recipe)` — Checks if a recipe is unlocked
- Integrates with `PPPlayerManager` for persistence via `PPPlayerData.unlocked_recipes`

#### 🐛 Bug Fixes

- 🔧 Fixed `PPRuntimeNPC.get_available_quests()` not filtering completed quests — was comparing `quest_entity.get_entity_id()` (Pandora internal ID) against `completed_quest_ids` which stores `quest_data.get_quest_id()` (user-defined Quest ID). Quests were always re-offered after completion

---
## [1.2.4-core] - 2026-03-13

#### 🐛 Bug Fixes

- 🔧 Fixed extension properties (recipe_property, etc.) not appearing on new project installations — extensions directory was registered in `_enable_plugin()` which runs AFTER `_ready()`, causing property types to resolve as `UndefinedType` and be permanently saved with type `"undefined"`. Moved registration to `_enter_tree()` via idempotent `_ensure_extensions_dir()` method

---
## [1.2.3-core] - 2026-03-09

#### 🐛 Bug Fixes

- 🔧 Fixed quest property objectives/rewards not saving when adding new items — `_add_new_item()` now creates proper default instances (`PPQuestReward.new()` / `PPQuestObjective.new()`) instead of relying on null `get_default_value()`
- 🔧 Fixed quest property objectives/rewards not saving when removing items — removal now uses index-based approach (`item.get_index()` + `remove_*_at()`) instead of reference-based `erase()` which failed after `duplicate()` broke reference equality
- 🔧 Removed leftover debug `print()` from `quest_property.gd`
- 🔧 Fixed quest deserialization crash: `_delivered_rewards` typed array assignment now uses `assign()` pattern instead of direct assignment (prevents `Invalid assignment` error with `Array[String]`)
- 🔧 Fixed `quest_manager.gd` `load_state()` / `save_state()` with redundant guards on PPGameState Resource properties (`.has()` is invalid on Resources)

---
## [1.2.2-core] - 2026-03-01

#### 🐛 Bug Fixes

**First-Installation Error Elimination**
- 🔧 Fixed persistent `entity_picker.gd` crash (`Invalid access to property or key`) caused by rarity category being set as default value for rarity reference property — removed `set_default_value(rarity_category)` from `plugin.gd`
- 🔧 Fixed `entity_picker.gd` `select()` crashing when passed entities not in its filtered list — added null and existence guard
- 🔧 Fixed `property_bar.gd` crash on unknown property types (`Invalid access to property or key 'undefined'`) — `get_scene_by_type()` now returns `null` safely for unregistered types
- 🔧 Fixed `property_editor.gd` crash (`Nonexistent function 'instantiate' in base 'Nil'`) when extension types not yet loaded — added null scene guard
- 🔧 Fixed extension property types (quest, recipe, stats, etc.) not appearing on first installation due to plugin initialization order — added `ensure_extensions_loaded()` lazy-loading in `PropertyBar`
- 🔧 Fixed `array_field_settings.gd` crash when ARRAY fields lack `"type"` in settings — added guard for missing key
- 🔧 Fixed `reference_field_settings.gd` crash on empty or invalid entity IDs in extension configurations — added `is_empty()` and null checks
- 🔧 Fixed `configuration.json` "Rewards" and "Prerequisites" fields in quest_property having REFERENCE-style settings instead of ARRAY-style (`"type": "quest_reward_property"` / `"type": "quest_property"`)
- 🔧 Cleared hardcoded developer-specific entity IDs from `configuration.json` that caused errors on new installations
- 🔧 Removed leftover debug `print()` from `property_control.gd`

---
## [1.2.1-core] - 2026-02-23

#### ✨ New Features

- 🎁 **Auto-grant Rewards on Quest Completion** — `complete_quest()` now automatically grants rewards to the player's inventory
  - New ProjectSetting `pandora_plus/config/quest/auto_grant_rewards` (default: `true`) — toggle auto-granting on/off
  - New ProjectSetting `pandora_plus/config/quest/inventory_full_behavior` — choose behavior when inventory is full:
    - `BLOCK_COMPLETION`: Quest stays active, emits `quest_completion_blocked` signal
    - `COMPLETE_AND_NOTIFY`: Quest completes, non-item rewards granted, emits `quest_rewards_pending` signal with pending items for developer handling
  - New signal `quest_completion_blocked(quest_id, runtime_quest)` on PPQuestManager
  - New signal `quest_rewards_pending(quest_id, runtime_quest, pending_item_rewards)` on PPQuestManager
  - New signal `quest_ready_to_auto_complete()` on PPRuntimeQuest — intercepted by quest manager for reward processing
  - New helper methods on PPQuestUtils: `get_item_reward_objects()`, `can_inventory_hold_item_rewards()`, `grant_non_item_rewards()`

---
## [1.2.0-core] - 2026-02-22

#### ⚠️ Breaking Changes

- **Removed Equipment System from Core** — Equipment System (PPEquipmentEntity, PPEquipmentUtils, equipment slots, equip/unequip API) was erroneously included in Core but is a **Premium-only feature**. The v1.1.x Core release contained incomplete and non-functional equipment code that has now been properly removed.
  - Removed `PPEquipmentEntity` class (`entities/equipment_entity.gd`)
  - Removed `PPEquipmentUtils` autoload (`autoloads/PPEquipmentUtils.gd`)
  - Removed equipment signals, methods, and properties from `PPPlayerManager`
  - Removed `equipped_stats` from `PPPlayerData`
  - Removed `equipped_items`, equipment slots, and equipment signals from `PPInventory`
  - Removed Equipment sub-category setup from `plugin.gd`
  - **Migration**: If you were using any equipment API in Core, upgrade to [Pandora+ Premium](https://trobugno.itch.io/pandora-plus-premium) for full Equipment System support

---
## [1.1.2-core] - 2026-02-17

#### 🐛 Bug Fixes

- 🔧 Fixed Equipment sub-category not inheriting Items fields when categories are created from scratch (timing issue with intermediate `save_data()` calls)
- 🔧 Fixed `PPNPCUtils.gd` compile error: autoload self-reference in signal emissions (`npc_died`, `npc_revived`)

---
## [1.1.1-core] - 2026-02-12

#### 🐛 Bug Fixes

- 🔧 Fixed update system ZIP extraction for distribution packages with `addons/pandora_plus/` structure

---
## [1.1.0-core] - 2026-02-11

#### ✨ New Features

**In-Editor Update System**
- ✨ Automatic update checking from GitHub Pages version manifest
- ✨ Update dialog with changelog display, progress bar, and version comparison
- ✨ One-click download and installation from GitHub Releases
- ✨ Automatic preservation of `configuration.json` during updates
- ✨ "Skip This Version" and "Remind Me Later" (24h) options
- ✨ Configurable auto-check interval via Project Settings (`pandora_plus/config/updates/`)

---
## [1.0.0-core] - 2026-02-03

#### 🎯 Major Features

**Quest System**
- ✨ Complete quest management system with entities, runtime tracking, and serialization
- ✨ Quest objectives with three core types: COLLECT, KILL, and TALK
- ✨ Quest rewards system with multiple reward types (items, currency, experience)
- ✨ Quest prerequisites and level requirements
- ✨ Auto-complete and hidden quest support
- ✨ Progress tracking with percentage calculation
- ✨ Quest status management (NOT_STARTED, ACTIVE, COMPLETED, FAILED, ABANDONED)
- ✨ Quest integration with NPC system for quest givers

**NPC System**
- ✨ NPC entity system with full runtime support
- ✨ Combat system with health tracking and stat modifiers
- ✨ Hostile/friendly NPC classification
- ✨ Quest giver capabilities with level-based quest filtering
- ✨ Dialogue and interaction support
- ✨ Location tracking
- ✨ Complete serialization/deserialization

**Equipment System**
- ✨ Equipment system with slot-based item management
- ✨ Equipped stats calculation and bonuses
- ✨ Equipment utilities for managing equipped items

**Save/Load System**
- ✨ Complete save/load system with slot management
- ✨ Player data serialization
- ✨ NPC state persistence
- ✨ Quest progress saving
- ✨ Inventory and equipment state preservation
- ✨ Multiple save slots support

**Player Management**
- ✨ Player data container with complete state tracking
- ✨ Player manager autoload for centralized operations
- ✨ Health and mana management
- ✨ Position and scene tracking
- ✨ Progress tracking (unlocked recipes, discovered locations, achievements)

**Utilities & Autoloads**
- ✨ PPQuestUtils autoload for quest management (start, complete, fail, abandon quests)
- ✨ PPNPCUtils autoload for NPC interactions and combat
- ✨ PPEquipmentUtils autoload for equipment management
- ✨ Reward delivery system with validation
- ✨ Comprehensive utility functions for all core systems

**UI Components**
- ✨ Quest property editor with visual interface
- ✨ Quest objective editor with type selection
- ✨ Quest reward editor with type selection
- ✨ Objectives window for managing quest objectives
- ✨ Rewards window for managing quest rewards

**Assets & Resources**
- ✨ 60+ custom icons for game elements (weapons, items, characters, effects, etc.)
- ✨ Quest entity category
- ✨ Quest objective entity
- ✨ Reward entity
- ✨ NPC entity
- ✨ Item entity

#### 🐛 Bug Fixes

**Critical Fixes**
- 🔧 Fixed inverted logic in `PPInventoryUtils.calculate_total_value()` and `calculate_total_weight()` that caused 100% crash rate
- 🔧 Fixed incorrect quantity calculation in `PPInventorySlot.merge_with()` that produced negative values
- 🔧 Fixed 34 array index out of bounds errors in save_data() methods across:
  - `PPItemDrop` (3 fixes)
  - `PPRecipe` (4 fixes)
  - `PPStats` (8 fixes)
  - `PPStatusEffect` (7 fixes)

**High Severity Fixes**
- 🔧 Fixed null slot access in `compact_inventory()`
- 🔧 Fixed null slot access in `can_craft()`

**Medium Severity Fixes**
- 🔧 Fixed uninitialized variables in `PPCombatCalculator` with sensible defaults
- 🔧 Added inventory space validation in `grant_reward()`
- 🔧 Added null checks in `inventory_data.has_item()`

**Other Fixes**
- 🔧 Minor bug fixing to improve performance

---

### [0.3.0-beta] - 2025-12-14

**Core Systems**
- ✅ Runtime Stats System
- ✅ Inventory System with weight and value tracking
- ✅ Recipe/Crafting System
- ✅ Stats Modifier System
- ✅ CombatCalculator
- ✅ GDUnit testing framework
- ✅ Documentation via GitHub Pages

---
## [0.2.0-alpha] - 2025-11-30
### What's new?
- Created **configuration.json** following the new **Custom Extensions Settings** introduced by me in Pandora addon.
- Renamed all property types adding the suffix **_property** to aligned them with new settings.
- Done a fixes to autoloads when the plugin is enabled.

### Notes
- This build uses an unapproved version of the Pandora addon. To view the PR I created, follow the [link](https://github.com/bitbrain/pandora/pull/230)

---
## [0.1.0-alpha] - 2025-11-10
### Added
- **Initial public release** of Pandora+.
- Integration with the Pandora ecosystem.
- Added core properties:
  - `PPStats`
  - `PPStatusEffect`
  - `PPItemDrop`
  - `PPIngredient`
  - `PPRecipe`
- Added autoload utilities:
  - `StatsUtils` (damage calculation)
  - `RecipeUtils` (crafting validation)
- Automatic registration of **Pandora categories**: `Rarity` and `Items`.
- Complete documentation in `README.md`.

### Notes
- This is the first public version (alpha) of Pandora+.
- Requires **Pandora** to be installed and enabled.
- Designed for **Godot 4.5+**.

---

## [Unreleased]
### Planned Features
- Additional quest objective types
- Enhanced NPC behaviors
- More utility functions
- Extended UI components
