# 💎 Item & Equipment Effects

Attach schema-driven **effects** to items and equipment — passive stat bonuses that apply
automatically when equipped, and active combat effects (on-hit poison, life steal, …) that
your game applies through a resolver — with **translated, auto-formatted descriptions**.

**Availability:** 💎 Premium

---

## Overview

Items (and equipment, which extends items) can now carry a list of **effects**, reusing the
same schema-driven effect system that powers perks and abilities in the Skill Tree.

An effect is an **`effect_property`** (`PPEffect`) that references an **EffectType** entity —
the *schema* that declares which fields the effect has (`chance`, `damage`, …), its
`effect_nature` (BUFF / MALUS / DAMAGE / HEAL / UTILITY), its `application_mode`
(DETERMINISTIC / PROBABILISTIC) and a `description_template`.

Effects split into **two channels**, decided automatically by whether the EffectType exposes
a **`stat`** field:

| Channel | Recognized by | What happens |
|---------|---------------|--------------|
| **Passive stat** | EffectType **has a `stat` field** (e.g. `STAT_PERCENT`, `FLAT_BONUS`, `STAT_MALUS`) | Converted to a `PPStatModifier` and **applied automatically** on equip; removed on unequip. The Combat Calculator sees it for free via `get_effective_stat()`. |
| **Active / combat** | EffectType has **no `stat` field** (e.g. `DAMAGE`, `HEAL`, `CHANCE`, `POISON_ON_HIT`) | **Not** applied automatically. Surfaced as data through `get_resolved_equipment_effects()`; **your game** applies it when it makes sense (on-hit, on-use, …). |

> **Design principle — resolver, not applier.** Pandora+ *resolves* effects into ready-to-use
> data; the game decides *when and how* to apply active ones. The addon never auto-applies
> active effects and never mutates combat on its own — exactly like the Skill Tree resolver.

**Components:**

- **`PPItemEntity` / `PPEquipmentEntity`** — carry the `effects` list.
- **`PPEffect`** — one effect instance; renders its own translated description.
- **`PPEffectTypeEntity`** — the effect schema (fields, template, nature).
- **`PPEquipmentUtils`** — auto-applies passive stat effects on equip; exposes the resolver.
- **`PPStatusEffect`** — DOT/HOT status; can be built from an effect's values (the bridge).
- **`PPRuntimeItem`** — runtime instance; delegates effect access to its template.

---

## Setup

### 1. Add the `effects` field to your Items category

In the Pandora editor, on the **Items** category (and it is inherited by **Equipment**), add
a property:

- **Name:** `effects`
- **Type:** `Array`
- **Array Type:** `effect_property`

> The bundled demo `data.pandora` already ships this field on the Items category.

### 2. Author an EffectType

EffectTypes are authored in the **Skill Tree Editor → Effect Types** panel. Each one declares:

- `type_id` — stable id (e.g. `POISON_ON_HIT`)
- `effect_nature` — `BUFF` / `MALUS` / `DAMAGE` / `HEAL` / `UTILITY`
- `application_mode` — `DETERMINISTIC` / `PROBABILISTIC`
- `fields` — JSON schema, one entry per field:
  `{"field_id","label","value_kind":"FLOAT|PERCENT|INT|STRING","per_rank":false}`
- `description_template` — text with `$field_id` placeholders (this string is translatable)

**Passive stat effects must include a `stat` field** naming the target stat (`attack`,
`defense`, …). That single field is what routes the effect to the auto-apply channel.

---

## Descriptions & translations

Every `PPEffect` renders itself into a UI-ready string:

```gdscript
var text := effect.get_description()   # rank defaults to 1 (items have no ranks)
```

`get_description()`:

1. Takes the EffectType's `description_template`, routed through the i18n system via
   `I18nKeyGenerator.get_translated(effect_type, "description_template")` — so it returns the
   **translated** template for the current locale, falling back to the raw template.
2. Replaces every `$field_id` placeholder with this effect's resolved value
   (whole numbers drop their `.0`; longer field ids are substituted first so shared prefixes
   like `$damage` / `$damage_type` never collide).
3. A non-empty per-instance **description override** wins over the template (used as-is).

**Translations are free:** `description_template` is a plain string property, so the
**Translation Editor** already scans it. Translate it once — keeping the `$placeholders`
inside — and `get_description()` picks the right locale automatically. The substituted numbers
are locale-independent.

Item-level convenience (one string per effect, ideal for a tooltip):

```gdscript
for line in sword.get_effect_descriptions():
    tooltip += line + "\n"
```

---

## Passive stat effects (automatic)

When an equipment piece carries an effect whose EffectType has a **`stat`** field,
`PPEquipmentUtils.equip_item()` converts it into a `PPStatModifier` automatically:

- `value_kind = FLOAT`  → flat modifier (`create_flat`)
- `value_kind = PERCENT` → additive % modifier (`create_percent`)
- `effect_nature = MALUS` → value applied as **negative** (templates author it as a positive
  magnitude, e.g. `-$value%`)
- tagged with `source = "equipment_effect_<slot>"`, so `unequip_item()` removes it cleanly

No combat code changes: `PPCombatCalculator` already reads effective stats.

```gdscript
# A ring whose EffectType STAT_PERCENT has stat="attack", value=10, value_kind=PERCENT
PPEquipmentUtils.equip_item(player.inventory, ring, player.runtime_stats)
# player.runtime_stats.get_effective_stat("attack") now includes +10%
```

> ⚠️ **Avoid double-counting.** If a piece already grants a stat through its `stats_property`
> (`PPStats`), don't *also* grant the same stat via an effect — they stack. Pick one channel
> per base stat.

---

## Active effects (resolver)

Effects without a `stat` field are never auto-applied. Aggregate every effect on the currently
equipped items with:

```gdscript
var effects := PPEquipmentUtils.get_resolved_equipment_effects(player.inventory)
```

Each entry is a dictionary:

| Key | Meaning |
|-----|---------|
| `slot` | Equipment slot the effect comes from |
| `item_id` | Entity id of the equipped item |
| `effect_type` | EffectType `type_id` (e.g. `POISON_ON_HIT`) |
| `effect_nature` | `BUFF` / `MALUS` / `DAMAGE` / `HEAL` / `UTILITY` |
| `application_mode` | `DETERMINISTIC` / `PROBABILISTIC` |
| `is_stat` | `true` for passive stat effects (already auto-applied), `false` for active |
| `stat` | Target stat name (empty for active effects) |
| `values` | `{field_id: value}` resolved at rank 1 |
| `description` | The rendered, translated description |

Filter `is_stat == false` to get just the effects your combat loop must apply.

---

## The status bridge: `PPStatusEffect.from_effect_values()`

A DOT like poison can be **described** by an effect and **applied** as a `PPStatusEffect`
(the runtime DOT/HOT model saved in `PPPlayerData.active_status_effects`). To keep a **single
source of truth**, store the numbers only on the item's effect and build the status *from those
same values* — description and gameplay can never drift:

```gdscript
var status := PPStatusEffect.from_effect_values(resolved.values)
player.player_data.active_status_effects.append(status)
```

Recognized keys in `values` (all optional):

| Key | Type | Meaning |
|-----|------|---------|
| `duration` | float | Total duration (s) |
| `interval` | float | Seconds between ticks → `ticks = round(duration / interval)` |
| `ticks` | int | Explicit tick count (used when `interval` is absent) |
| `damage` / `value_per_tick` | float | Amount per tick |
| `status_key` | String\|int | `"POISONING"…` or a `PPStatusEffect.StatusKey` value (default `POISONING`) |
| `tick_type` | String\|int | `"DAMAGE"…` or a `PPStatusEffect.TickType` value (default `DAMAGE`) |
| `value_in_percentage` | bool | Per-tick value is a percentage |
| `status_id` | String | Optional instance id |

> Note the field bridge: templates usually read "every `$interval` seconds", while
> `PPStatusEffect` stores a **tick count**. `from_effect_values()` converts one into the other.

---

## Complete example — a poison sword

**Goal:** a sword with *"You have a 15% chance to inflict poison damage (the enemy takes 3
damage every 2 seconds for 10 seconds)"*, translatable, with the poison actually applied in
combat from the exact same numbers.

### Step 1 — EffectType `POISON_ON_HIT`

In **Effect Types**, create an EffectType:

- `type_id`: `POISON_ON_HIT`
- `effect_nature`: `DAMAGE`
- `application_mode`: `PROBABILISTIC`
- `fields`:

```json
[
  {"field_id":"chance",   "label":"Chance (%)",      "value_kind":"PERCENT", "per_rank":false},
  {"field_id":"damage",   "label":"Damage / tick",   "value_kind":"FLOAT",   "per_rank":false},
  {"field_id":"interval", "label":"Interval (s)",    "value_kind":"FLOAT",   "per_rank":false},
  {"field_id":"duration", "label":"Duration (s)",    "value_kind":"FLOAT",   "per_rank":false}
]
```

- `description_template`:

```
You have a $chance% chance to inflict poison damage (the enemy takes $damage damage every $interval seconds for $duration seconds)
```

*(No `stat` field → this is an active effect.)*

### Step 2 — The sword

Create an **Equipment** entity (slot `WEAPON`). In its `effects` array, add one effect
referencing `POISON_ON_HIT` with `chance = 15`, `damage = 3`, `interval = 2`, `duration = 10`.

### Step 3 — Tooltip

```gdscript
var sword := Pandora.get_entity("POISON_SWORD") as PPEquipmentEntity
for line in sword.get_effect_descriptions():
    print(line)
# → "You have a 15% chance to inflict poison damage
#    (the enemy takes 3 damage every 2 seconds for 10 seconds)"
```

Translate `description_template` in the Translation Editor and the same call renders the
localized sentence — the numbers stay intact.

### Step 4 — Apply the poison in combat (on-hit)

```gdscript
func _on_player_hit(target) -> void:
    for fx in PPEquipmentUtils.get_resolved_equipment_effects(player.inventory):
        if fx.is_stat:
            continue  # passive stat bonuses are already applied on equip
        match fx.effect_type:
            "POISON_ON_HIT":
                if randf() * 100.0 < float(fx.values["chance"]):
                    var status := PPStatusEffect.from_effect_values(fx.values)
                    target.player_data.active_status_effects.append(status)
                    # your DOT ticker reads status.get_value_per_tick(),
                    # status.get_ticks(), status.get_tick_interval(), status.get_duration()
            # other active effects: "LIFE_STEAL", "BURN_ON_HIT", ...
```

### Step 5 — A passive stat piece (for contrast)

A ring with an EffectType `STAT_PERCENT` (fields `value` + **`stat`**), instance
`stat = "attack"`, `value = 10`:

```gdscript
PPEquipmentUtils.equip_item(player.inventory, ring, player.runtime_stats)
# +10% attack applied automatically; no combat code, removed on unequip
```

---

## API additions

**`PPItemEntity`** (inherited by `PPEquipmentEntity`)

| Method | Returns | Description |
|--------|---------|-------------|
| `get_effects()` | `Array` (of `PPEffect`) | Effects on the item (`[]` if none) |
| `has_effects()` | `bool` | Whether the item declares any effect |
| `get_effect_descriptions(rank := 1)` | `Array[String]` | Rendered, translated descriptions |

**`PPRuntimeItem`** — `get_effects()`, `has_effects()`, `get_effect_descriptions(rank := 1)`
(delegate to the underlying template).

**`PPEffect`** — `get_description(rank := 1) -> String`.

**`PPEquipmentUtils`** — `get_resolved_equipment_effects(inventory) -> Array`. Passive stat
effects are applied/removed automatically inside `equip_item()` / `unequip_item()`.

**`PPStatusEffect`**

| Member | Description |
|--------|-------------|
| `enum StatusKey { POISONING, BLEEDING, BURNING, HEALING, RECOVER }` | Matches the Status Key options |
| `enum TickType { DAMAGE, HEALING, RECOVER }` | Matches the Tick Type options |
| `from_effect_values(values) -> PPStatusEffect` | Static bridge from resolved effect values |
| `get_status_id/get_status_key/get_description/get_duration/get_value_per_tick/is_value_in_percentage/get_ticks/get_tick_type/get_tick_interval` | Getters |

---

## See also

- [Equipment System](/core-systems/equipment-system.md)
- [Skill Tree Editor](/core-systems/skill-tree-editor.md) — authoring EffectTypes and effects
- [Translation Editor](/core-systems/translation-editor.md) — translating `description_template`
- [PPStatusEffect](/properties/status-effect.md)
- [PPRuntimeStats](/core-systems/runtime-stats.md) · [PPStatModifier](/api/stat-modifier.md)
