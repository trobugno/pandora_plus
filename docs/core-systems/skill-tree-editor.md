# 💎 Skill Tree Editor

A complete in-editor tool for authoring character progression — **Talents** (passive perk trees) and **Abilities** (active skills) — no code required. Design perk graphs, define reusable effects and conditions, validate your data, balance it, and simulate allocation, all from within Godot. You can also give **NPCs** their own talents and abilities.

**Availability:** 💎 Premium (v1.4.0+)

---

## Overview

The Skill Tree Editor lives inside the **Pandora+** main-screen tab and is organized into four sub-tabs:

- **Talents** — Passive perk trees: an XP curve, a max level, per-level perk points, and a graph of perks players unlock and rank up
- **Abilities** — Active skills: cost, cooldown, duration, usage-based leveling, and an optional parent Talent (dual-XP)
- **Effect Types** — Schema-driven, reusable effect definitions assigned to perks/abilities (e.g. *Damage*, *Heal*, *Stat %*)
- **NPCs** — Give NPCs a static loadout of talents/abilities (see [NPC Skills](/core-systems/skill-tree-editor?id=npc-skills))

> 💡 **Design principle — resolver, not applier.** Pandora+ owns the skill-tree *state* (XP, levels, perk points, allocation) and *resolves* effect values at the current rank. **Your game applies** those numbers in its own combat/crafting/gameplay logic. Pandora+ never applies an effect itself.

<!-- Screenshot: Skill Tree Editor with the Talents sub-tab selected, talent list on the left, form on the right -->
![Skill Tree Editor — Talents](../assets/screenshots/skill_tree.png)

---

## Getting Started

1. Enable **Pandora+** in *Project Settings → Plugins*
2. Click the **Pandora+** tab in the main editor toolbar
3. Click **🌳 Skill Tree** in the navigation bar
4. Pick a sub-tab (**Talents**, **Abilities**, **Effect Types**, **NPCs**) and click **+ New**

Entities are named after the display name you set, so they read clearly in Pandora's own entity tree.

---

## Talents

A **Talent** is a passive perk tree. Its form lets you configure:

- **Name & description** and an optional **icon**
- **Base max level** and an **XP-per-level** curve (the XP needed to advance each level)
- **Perks** — the nodes of the tree (see below)
- **XP sources** — declarative rules that grant XP from in-game actions (e.g. *kill*, *craft*), with an optional target filter and a multiplier variable
- **Unlock conditions** — gate the whole talent behind [conditions](/core-systems/skill-tree-editor?id=conditions)

Each **level gained** grants one perk point, and a talent starts with one point when it is learned (level 1). Players spend points to raise perk ranks. *(v1.6.0+)* The starting point is configurable: set **Project Settings > pandora_plus/config/skill_tree/starting_points** to `0` so points come only from the levels gained.

### Perks

A **perk** is a node with:

- A **perk_id** (referenced by other perks' prerequisites)
- A **name** and an optional **description** shown to the player (see [Perk Descriptions](/core-systems/skill-tree-editor?id=perk-descriptions))
- A **category** (Foundation / Technique / Capstone) and an optional **branch group** (to mark [forks/"bivii"](/core-systems/skill-tree-editor?id=forks-bivii))
- A **max rank**
- A **grant mode** - how the perk gets its rank: bought with points (default), automatic, or from the talent level (see [Perk Grant Modes](/core-systems/skill-tree-editor?id=perk-grant-modes))
- **Prerequisites** (other perk_ids that must be ranked first)
- **Effects** — one or more [Effect Types](/core-systems/skill-tree-editor?id=effect-types) with values per rank
- **Unlock conditions**

### Perk Descriptions

*(v1.6.1+)* The **Description** field in the perk dialog holds the player-facing text of the perk. Write it in the source language and use placeholders for the numbers, so the text always matches the perk's effects:

| Placeholder | Replaced by |
|---|---|
| `{field}` | the value of `field` at the shown rank, from the **first** effect that has that field |
| `{field.N}` | the value of `field` from the **N-th** effect of the perk (1-based) |

For example, with an effect whose `value` field is `5, 10, 15` over three ranks:

```
Gather {value}% more from plants, trees and crops.
```

reads *"Gather 15% more from plants, trees and crops."* at rank 3. Whole numbers are shown without decimals, other numbers with up to 2. A placeholder that matches nothing (unknown field, `N` out of range, no value for that rank) is left as it is, so a typo is easy to spot in the game UI.

The description is optional and is saved only when set, so existing project files don't change.

**Localization.** Perk names and descriptions are collected by the [Translation Editor](/core-systems/translation-editor) like every other entity string. Keys use the perk id, so they survive reordering the perks:

```
pp.<talent_id>.talent_data.perks.<perk_id>.perk_name
pp.<talent_id>.talent_data.perks.<perk_id>.description
```

Keep the placeholders in the translated descriptions too: they are filled after the translation, so each language can put the number where its grammar needs it. At runtime, read the text through `PPPerk` (see [Runtime](/core-systems/skill-tree-editor?id=runtime)).

### Perk Grant Modes

*(v1.6.0+)* Not every perk has to be bought. The **Grant Mode** in the perk dialog decides where a perk's rank comes from:

| Grant Mode | Rank |
|---|---|
| `POINTS` (default) | Bought with perk points, as always. |
| `AUTO` | Switches on by itself at its **max rank** as soon as its prerequisites and unlock conditions are met, and back off if they stop being met (e.g. after a respec). |
| `TALENT_LEVEL` | Grows with the **talent level**. Optional **Level Thresholds** set the talent level that reaches each rank: `1, 3, 6, 9` = rank 1 at level 1, rank 2 at level 3, and so on. Left empty, the rank follows the talent level up to the max rank. Prerequisites and unlock conditions still apply. |

`AUTO` and `TALENT_LEVEL` ranks are **derived**:

- they never cost points and don't count in the points budget (`get_points_spent()`, `TREE_POINTS_SPENT`, respec);
- they are never stored in the save: they are recomputed from the current state, so changing a perk's design never leaves stale ranks behind;
- they **do** count as taken for prerequisites and conditions, and their effects are resolved like any other perk's;
- [fork](/core-systems/skill-tree-editor?id=forks-bivii) exclusivity ignores them (it is about where points are spent).

Typical uses: a **foundation** perk that improves as the talent levels up (`TALENT_LEVEL`), and **masteries** unlocked by reaching rank 16 in a path (`AUTO` with a `PERK_RANK >= 16` condition). Combined with the [`PERK_RANK_COUNT`](/core-systems/skill-tree-editor?id=conditions) condition, an `AUTO` perk can reward breadth too ("at least 2 paths at rank 6").

Derived perks are tagged `[AUTO]` / `[LEVEL]` in the Perk Graph. Validation warns about an `AUTO` perk with no prerequisites or conditions (always on), level thresholds that are not ascending or outnumber the max rank, and derived perks that depend on each other in a cycle (they resolve to rank 0).

### Perk Graph

Switch the right-pane view to **Graph** to see a Talent's perk topology:

- Nodes are perks; edges are prerequisites
- **Drag** from one node's output to another's input to create a prerequisite; press **Delete** or use the context menu to remove
- Branch groups are tinted so forks read at a glance; perk icons are shown on the nodes
- **Auto-Layout All** arranges the tree (Sugiyama layered layout); circular dependencies are highlighted in red

<!-- Screenshot: Perk Graph view showing several perk nodes connected by prerequisite edges with branch tinting -->
![Skill Tree Editor — Perk Graph](../assets/screenshots/skill_tree_graph.png)

### Forks (Bivii)

*(v1.4.3+)* A **fork** (Italian *bivio*) is a branching choice in a Talent: perks the player picks **between**, not all of. Perks that share the same **branch group** belong to the same fork.

**Exclusivity.** Once the player spends a point in one branch of a fork, the rival branches **lock** and stay unavailable until the Talent is respec'd. This is enforced by the runtime (`can_allocate`) — you don't script it yourself.

**Two fork shapes.** A branch group uses an optional `bivio:branch` syntax:

- **Single-perk alternatives** — give each rival perk the *same* branch group (e.g. `mastery` on three perks). Each perk is its own branch, so the player picks exactly one.
- **Multi-perk branches** — use `bivio:branch` (e.g. `mastery:fire` on the fire perks, `mastery:ice` on the ice perks). Perks in the *same* branch coexist; the two branches exclude each other.

Existing branch groups keep working unchanged — no data migration.

> **Tip - perks that coexist.** Perks with the *same* `bivio:branch` value never exclude each other: they are on the same side of the fork. If a group has only **one** branch (e.g. four paths all marked `paths:all`), nothing is exclusive at all - the group just ties those perks together visually, and the validator reminds you that this fork offers no real choice.

**Fork-aware prerequisites.** Prerequisites are **AND** across the tree, but **OR within a fork** ("at least one branch"). This lets a **Capstone** list the whole tree as prerequisites without demanding *both* sides of a fork the player can never take together — one branch of each fork is enough.

**Where you see it:**

- **Perk Graph** — after simulating, allocated perks are flagged and fork-locked perks are dimmed with a **LOCKED (fork)** tag.
- **Allocation Simulator** — a disabled **+1** explains *why* (fork-locked, missing prerequisite, no points, maxed…), inline and as a tooltip.
- **Validation** — a fork with only one branch is flagged (no real choice), and a perk that requires a rival branch of its own fork is an error (it could never be allocated).

---

## Abilities

An **Ability** is an active skill. Its form configures:

- **Name & description** and an optional **icon**
- **Cost** (type + per-level amounts), **cooldown**, **duration**
- **Usage-per-level** curve (level up by use) and a **max ability level**
- An optional **parent Talent** — using the ability can also grant the parent Talent XP (dual-XP)
- **Effects** and **unlock conditions**

> Timing values like cooldown/duration and "after N seconds" thresholds are **data** the game reads and applies — Pandora+ resolves the numbers, your game runs the timers.

---

## Effect Types

An **Effect Type** is a reusable, schema-driven effect definition. Instead of hard-coded effect kinds, you declare:

- A **type_id** (e.g. `DAMAGE`) and a **display name**
- **Fields** — your own parameters, each with a value kind (Float / Int / Percent / …) and a **per-rank** flag (an array of per-rank values) or a scalar
- An **effect nature** — Buff / Malus / Damage / Heal / Utility (routing metadata used by the Balance view)
- An **application mode** — Deterministic or Probabilistic

Assign Effect Types to a perk's (or ability's) effects and fill in the values; at runtime Pandora+ resolves them at the current rank.

**12 presets** are seeded automatically: Stat %, Flat Value, Stat Penalty, Damage, Heal, Chance, Chance-with-Pity, Cost Reduction, Drop Multiplier, plus timing presets **Pause Bonus**, **Timed Buff**, and **Channel**.

<!-- Screenshot: Effect Types sub-tab showing the field builder for a Damage effect -->
![Skill Tree Editor — Effect Types](../assets/screenshots/skill_tree_effects.png)

---

## Conditions

Conditions are reusable predicates used by **unlock_conditions** (on talents, perks, abilities). Supported types:

`TALENT_LEVEL`, `PERK_RANK`, `TREE_POINTS_SPENT`, `ABILITY_LEVEL`, `QUEST_COMPLETED`, `ITEM_OWNED`, `STAT_THRESHOLD`, `FLAG_SET`, `CUSTOM_EXPRESSION`, `PERK_RANK_COUNT`.

Conditions in a list are combined with **AND**.

**`PERK_RANK_COUNT`** *(v1.6.0+)* counts how many perks of a talent reach a rank, e.g. *"at least 2 of these 4 paths at rank 6 or more"*:

- **Target** - the talent;
- **Target Key** - the perk_ids to count, comma-separated (`path_a, path_b, path_c, path_d`); empty = every perk of the talent;
- **Rank Threshold** - the rank a perk needs to be counted (here `6`);
- **Operator / Compare Value** - the comparison on the **count** (here `>= 2`).

Inventory/stat/flag/quest checks are answered by your game through a **state provider** (see [Runtime](/core-systems/skill-tree-editor?id=runtime)).

---

## Validation, Balance & Simulator

- **Validation Panel** (collapsible, spans the module bottom) — project-wide checks: missing IDs, broken prerequisite references, cycles, perks/abilities with unconfigured effects, conditions missing a target/compare value, plus [fork](/core-systems/skill-tree-editor?id=forks-bivii) checks (a single-branch fork, or a perk that requires a rival branch of its own fork). Double-click an issue to navigate to it.
- **Balance View** (Talents) — effect distribution per Talent, grouped by effect nature, so you can spot lopsided trees.
- **Allocation Simulator** (Talents) — grant XP, spend points, and watch the runtime resolver compute effect values live, exactly as they would be in-game. A disabled **+1** tells you *why* it's blocked (fork-locked, missing prerequisite, no points, maxed). [Derived perks](/core-systems/skill-tree-editor?id=perk-grant-modes) show their computed rank and *"Granted automatically"* instead of a **+1**.

<!-- Screenshot: Allocation Simulator with a talent partially allocated and resolved effect values -->
![Skill Tree Editor — Simulator](../assets/screenshots/skill_tree_simulator.png)

---

## NPC Skills

NPCs — enemies **and** companions — can have talents and abilities, configured from the **NPCs** sub-tab.

- **Static loadout** — Select an NPC, then add Talents (and set a rank for each of their perks) and Abilities (with a rank). No JSON by hand. Icons set on talents, perks and abilities are shown next to them for quick recognition. [Derived perks](/core-systems/skill-tree-editor?id=perk-grant-modes) (`AUTO` / `TALENT_LEVEL`) are not editable here: their rank is computed at runtime.
- **Level** — An optional character level (used for scaling/conditions/display).
- **Can level** — Off by default (fixed loadout). Turn it on for NPCs that should gain skill XP and level up at runtime.

<!-- Screenshot: NPCs sub-tab showing an NPC's loadout with talents, per-perk ranks, and abilities -->
![Skill Tree Editor — NPC Loadout](../assets/screenshots/npc_talents_and_skills.png)

---

## Runtime

The skill system is driven by the **`PPSkillTreeUtils`** autoload (the player) and **`PPSkillTreeState`** instances (per actor).

### Player

```gdscript
# Grant XP, allocate perks, read resolved effect values
PPSkillTreeUtils.grant_xp(talent_id, 100)
if PPSkillTreeUtils.can_allocate(talent_id, "p_damage"):
    PPSkillTreeUtils.allocate_perk_point(talent_id, "p_damage")

var dmg = PPSkillTreeUtils.get_effect_value(talent_id, "p_damage", "DAMAGE", "amount")
# ... your game applies `dmg` to its combat logic

# All active effects on a talent, for bulk application:
for e in PPSkillTreeUtils.get_resolved_effects(talent_id):
    print(e.effect_type, e.effect_nature, e.values)
```

To reflect [fork](/core-systems/skill-tree-editor?id=forks-bivii) state in your own UI, `is_perk_branch_locked(talent_id, perk_id)` reports whether a rival branch has locked a perk, and `allocation_block_reason(talent_id, perk_id)` returns a short human-readable reason `can_allocate()` is false (empty string when the perk *is* allocatable):

```gdscript
if not PPSkillTreeUtils.can_allocate(talent_id, "p_ice"):
    var why = PPSkillTreeUtils.allocation_block_reason(talent_id, "p_ice")
    # e.g. "Locked: another branch of this fork is taken"
```

Provide a **state provider** so condition checks that need per-player data work:

```gdscript
PPSkillTreeUtils.set_state_provider(my_provider)
# my_provider may implement: get_flag(name), get_var(name),
# get_item_count(item_id), get_stat(stat_id), get_quest_completed(quest_id)
```

Persist/restore with `save_state()` / `load_state(dict)`.

*(v1.6.0+)* For [derived perks](/core-systems/skill-tree-editor?id=perk-grant-modes), `get_perk_rank()` returns the computed rank, while `get_allocated_rank()` returns only the ranks bought with points. Listen to `perk_auto_granted` to react when a derived perk turns on, changes rank or turns off:

```gdscript
PPSkillTreeUtils.perk_auto_granted.connect(func(talent_id, perk_id, new_rank):
    print("%s is now rank %d" % [perk_id, new_rank]))   # 0 = switched off

# Derived ranks are refreshed after every XP gain, allocation, respec and load.
# If a condition depends on your game's state (quests, flags, items, stats),
# refresh them yourself when that state changes:
PPSkillTreeUtils.refresh_auto_perks()

# Learn a talent without granting XP (e.g. from a trainer), so its derived perks resolve:
PPSkillTreeUtils.learn_talent(talent_id)
```

*(v1.6.1+)* `talent_learned(talent_id)` fires once when a talent is learned (first XP, `learn_talent()` or an NPC loadout), before any `talent_leveled_up` of the same call. It is not emitted when a save is loaded. Use it for a "You learned X" notification:

```gdscript
PPSkillTreeUtils.talent_learned.connect(func(talent_id):
    show_toast("You learned %s" % Pandora.get_entity(talent_id).get_talent_name()))
```

*(v1.6.1+)* To show a perk in your UI, use its translated name and description. `get_display_description()` fills the [placeholders](/core-systems/skill-tree-editor?id=perk-descriptions) with the values of the given rank and returns `""` when the perk has no description, so you can fall back to listing its effects:

```gdscript
var talent: PPTalentEntity = Pandora.get_entity(talent_id)
var perk: PPPerk = talent.get_talent_data().get_perk_by_id("p_gathering")
var rank = max(PPSkillTreeUtils.get_perk_rank(talent_id, perk.get_perk_id()), 1)

name_label.text = perk.get_display_name(talent_id)
desc_label.text = perk.get_display_description(talent_id, rank)

# Fill the placeholders of any text, e.g. a preview of the next rank:
var next = perk.format_description(perk.get_description(), rank + 1)
```

| Method | Returns |
|---|---|
| `get_description()` / `set_description(text)` | The source text, placeholders included |
| `get_display_name(talent_id)` | Translated name, falling back to the source name |
| `get_display_description(talent_id, rank = 1)` | Translated description with the rank's values, `""` if empty |
| `format_description(text, rank = 1)` | `text` with the placeholders filled |
| `get_i18n_path(field)` | Key path of a perk string: `talent_data.perks.<perk_id>.<field>` |

### NPCs

Each `PPRuntimeNPC` builds its own skill state from the entity's loadout on spawn:

```gdscript
# Resolved effects/abilities for an NPC:
for e in runtime_npc.get_skill_effects():
    apply_effect(e)                       # your game applies it
if runtime_npc.has_skill_ability(ability_id):
    use_ability(ability_id)

# Dynamic leveling (only if the NPC has can_level = true):
runtime_npc.grant_skill_xp(talent_id, 50)
```

The NPC's loadout and progression are serialized with the NPC's `to_dict()` / `from_dict()`.

---

*Complete Guide for Pandora+ v1.6.1-premium*
