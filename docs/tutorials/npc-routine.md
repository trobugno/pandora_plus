# 💎 NPC Routine System Tutorial

**Level:** Intermediate
**Time:** ~45 minutes
**Premium Feature:** This tutorial covers the NPC Schedule & Routine system, which is only available in **Pandora+ Premium**.

---

## Overview

Learn how to give NPCs realistic daily routines with the **PPNPCSchedule** system. NPCs move between locations and change activity based on the time of day — down to the minute (`08:30 – 17:45`) since **Premium 1.5.0**.

**What You'll Build:**
- 🕐 Time-based NPC schedules, with minute precision
- 🗺️ Location transitions driven by the schedule
- 💼 Activity-based interactions (working, sleeping, trading…)
- 🔄 Automatic schedule updates as game time passes

**Prerequisites:**
- Completed "Create Your First RPG" tutorial
- Familiarity with Pandora entities, `PPNPCEntity` and `PPRuntimeNPC`
- Basic knowledge of [PPTimeManager](../core-systems/time-manager.md)

---

## Part 1: Understanding NPC Schedules

An NPC schedule defines **where** an NPC should be and **what** they should be doing at each moment of the day.

**PPNPCSchedule components:**
- **Enabled** — turns the routine on/off
- **Default Location** — where the NPC goes when no entry is active
- **Entries** (`PPScheduleEntry`) — each one has:
  - **Start / End time** — hour (0-23) and minute (0-59)
  - **Location** — a Location entity
  - **Activity** — e.g. `work`, `sleep`, `patrol`, `idle`, `guard`, `trade`
  - **Priority** — resolves overlapping entries (highest wins)

**Rules:**
- Ranges are **start-inclusive, end-exclusive**: `08:30 – 12:00` is active at 08:30 and at 11:59, not at 12:00.
- Ranges can **wrap around midnight**: `22:30 – 06:15`.
- Outside every entry the NPC is at the default location with activity `"idle"`.

### Example Schedule

A blacksmith's daily routine:

```
06:30 – 12:00 → Blacksmith Shop (work)
12:00 – 12:45 → Tavern          (idle)
12:45 – 18:00 → Blacksmith Shop (trade)
18:00 – 22:30 → Home            (idle)
22:30 – 06:30 → Home            (sleep)
```

---

## Part 2: Creating Location Entities

Pandora+ creates a **Locations** category for you (with `name`, `description`, `position`, `area_name`, `location_type`, `is_safe_zone`).

Create three locations in the Pandora editor:

| Entity | `name` | `position` |
|--------|--------|------------|
| Blacksmith Shop | "Blacksmith Shop" | your shop coordinates |
| Tavern | "The Prancing Pony" | your tavern coordinates |
| Blacksmith Home | "Blacksmith's Home" | your home coordinates |

**Why entities?** Schedules reference reusable location data, so you can move a building without touching any NPC schedule.

---

## Part 3: Configuring the Schedule in the Editor

Every entity in the **NPCs** category already has a `schedule` property — no need to add it yourself.

1. Open your NPC entity (e.g. *Blacksmith*) in the Pandora editor.
2. In the `schedule` property:
   - Check **Enabled**.
   - Pick the **Default Location** (e.g. *Blacksmith Home*).
3. Click the edit button next to **Entries** to open the *Schedule Entries Manager*.
4. Click **Add Entry +** for each time slot and fill in:
   - **Start** hour + minute, **End** hour + minute (the minute arrows step by 15; you can type any value)
   - **Location**, **Activity**, **Priority**
5. Close the window — the entry count updates and the data is saved with your Pandora data.

> **Hour-only schedules:** if you don't need minutes, open the Pandora **Settings → Extensions**, select `PPScheduleEntry` and disable the **Minutes** field. The minute boxes disappear and times are stored on the hour.

> **Custom activities:** the activity list comes from the `PPScheduleEntry` **Activity** field settings — add your own options there (e.g. `eat`, `pray`, `farm`).

---

## Part 4: Time Progression

You don't need your own clock: **PPTimeManager** (autoload) tracks world time, and every time the **game minute** changes it calls `PPNPCManager.update_all_schedules(hour, minute)`, which updates every spawned NPC.

Configure the clock in **Project Settings → `pandora_plus/config/time_manager/`**:

| Setting | Example | Meaning |
|---------|---------|---------|
| `starting_hour` | `6` | New games start at 06:00 |
| `time_scale_default` | `60.0` | 1 real second = 1 game minute |

```gdscript
# Useful while testing
PPTimeManager.set_time(1, 12, 30)      # Day 1, 12:30
PPTimeManager.advance_minutes(15)      # Skip 15 minutes
print(PPTimeManager.get_formatted_time())  # "12:45"
```

---

## Part 5: Spawning a Scheduled NPC

Spawn the NPC through **PPNPCManager** so it receives automatic schedule updates, then react to the runtime NPC's signals:

- `activity_changed(old_activity, new_activity)`
- `schedule_location_changed(target_location: PandoraReference)`

These are emitted **only when something actually changes**, so per-minute updates don't spam your handlers.

**Scene structure (2D):**
```
ScheduledNPC (CharacterBody2D)
├── CollisionShape2D
├── AnimatedSprite2D
├── Label (shows current activity)
└── NavigationAgent2D
```

Create `res://scripts/scheduled_npc.gd`:

```gdscript
class_name ScheduledNPC
extends CharacterBody2D

@export var npc_entity_id: String = "NPC_BLACKSMITH"
@export var movement_speed: float = 80.0

@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D
@onready var activity_label: Label = $Label
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var npc_entity: PPNPCEntity
var runtime_npc: PPRuntimeNPC

func _ready() -> void:
	npc_entity = Pandora.get_entity(npc_entity_id) as PPNPCEntity
	runtime_npc = PPNPCManager.spawn_npc(npc_entity)

	runtime_npc.activity_changed.connect(_on_activity_changed)
	runtime_npc.schedule_location_changed.connect(_on_schedule_location_changed)

	# Apply the schedule immediately instead of waiting for the next game minute
	runtime_npc.update_schedule(PPTimeManager.get_current_hour(), PPTimeManager.get_current_minute())

func _physics_process(_delta: float) -> void:
	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		return
	var next_position := nav_agent.get_next_path_position()
	velocity = global_position.direction_to(next_position) * movement_speed
	move_and_slide()

func _on_schedule_location_changed(target_location: PandoraReference) -> void:
	var location := target_location.get_entity()
	if location:
		nav_agent.target_position = location.get_vector2("position")

func _on_activity_changed(_old_activity: String, new_activity: String) -> void:
	activity_label.text = new_activity.capitalize()
	match new_activity:
		"work", "trade":
			sprite.play("work")
		"sleep":
			sprite.play("sleep")
		_:
			sprite.play("idle")
```

---

## Part 6: Activity-Based Interactions

Use the current activity to drive dialogue and services:

```gdscript
func on_player_interact() -> void:
	if runtime_npc.get_current_activity() == "sleep":
		show_message("Zzz… Come back in the morning.")
		return

	# Also refuses dead, hostile and sleeping NPCs
	if not PPNPCUtils.can_interact_with_npc(runtime_npc):
		return

	match runtime_npc.get_current_activity():
		"trade":
			if runtime_npc.is_merchant():
				open_merchant_ui()
		"work":
			show_message("Busy at the forge — the shop opens at 12:45.")
		_:
			show_message("Hello there!")
```

`PPNPCUtils.can_interact_with_npc()` and `PPNPCUtils.can_start_quest_at_time()` already refuse sleeping NPCs.

---

## Part 7: Querying Schedules

The schedule can be queried for any time of day — handy for tooltips, maps and quest hints.

```gdscript
var schedule := npc_entity.get_schedule()

# Where will the blacksmith be at 12:30?
var location := schedule.get_location_at_time(12, 30)
var activity := schedule.get_activity_at_time(12, 30)

# Which entry is active right now?
var entry := schedule.get_entry_at_time(PPTimeManager.get_current_hour(), PPTimeManager.get_current_minute())
```

**When will the NPC be at the tavern?**

```gdscript
var tavern := PandoraReference.new(tavern_entity.get_entity_id(), PandoraReference.Type.ENTITY)
var next := PPNPCUtils.get_next_available_minute(runtime_npc, tavern, PPTimeManager.get_minute_of_day())
if next >= 0:
	hint_label.text = "Usually at the tavern from %02d:%02d" % [next / 60, next % 60]
```

**Schedule preview for a UI panel** (48 half-hour slots):

```gdscript
for slot in PPNPCUtils.get_schedule_preview(runtime_npc, 30):
	var location: PandoraReference = slot["location"]
	print("%02d:%02d  %-6s  %s" % [
		slot["hour"], slot["minute"], slot["activity"],
		location.get_entity().get_string("name") if location else "-"
	])
```

> `get_schedule()` returns a **copy** of the schedule stored in the NPC entity: changing it from code does not alter the NPC's routine. Design routines in the Pandora editor.

---

## Part 8: Priorities & Overlaps

Overlapping entries are resolved by **priority**. Use this for short breaks on top of a long shift:

| Entry | Time | Activity | Priority |
|-------|------|----------|----------|
| Shift | 08:00 – 18:00 | work | 0 |
| Lunch | 12:30 – 13:15 | idle @ Tavern | 5 |

- At 12:29 → `work`
- At 12:30 → `idle` at the Tavern (priority 5 > 0)
- At 13:15 → back to `work`

With equal priorities the first matching entry in the list wins — avoid equal-priority overlaps.

---

## Testing Checklist

**Schedule setup:**
- [ ] Location entities exist and have a `position`
- [ ] The NPC's schedule is **Enabled** and has a **Default Location**
- [ ] Entries cover the times you care about (gaps fall back to the default location / `idle`)
- [ ] Half-hour boundaries behave as expected (start-inclusive, end-exclusive)

**Runtime:**
- [ ] NPC is spawned with `PPNPCManager.spawn_npc()`
- [ ] `activity_changed` / `schedule_location_changed` fire at the right minute
- [ ] Overnight entries (e.g. `22:30 – 06:30`) work across midnight
- [ ] Interactions respect the current activity

---

## Troubleshooting

### The `schedule` property shows a plain resource picker

Projects created before the schedule migration stored `schedule` as a plain `resource`. Since **1.5.0** the plugin converts it automatically on load — disable and re-enable Pandora+ (or restart the editor) once.

### Schedule not updating

- Make sure the NPC was spawned through `PPNPCManager` (NPCs created with `PPRuntimeNPC.new()` or `PPNPCUtils.spawn_npc()` are not tracked — call `PPNPCManager.add_existing_npc()` or update them yourself with `PPNPCUtils.update_all_schedules()`).
- Check that time is running: `PPTimeManager.is_paused()` and `PPTimeManager.get_time_scale()`.
- Check that the schedule is enabled: `npc_entity.has_schedule()`.

### Entry never active

An entry with the same start and end time (e.g. `08:00 – 08:00` or `00:00 – 00:00`) is never active. For an all-day entry split it in two (`00:00 – 12:00` + `12:00 – 00:00`), or simply rely on the default location.

---

## See Also

- [PPNPCEntity](../entities/npc-entity.md) — `PPNPCSchedule` & `PPScheduleEntry` reference
- [PPNPCUtils](../utilities/npc-utils.md) — schedule utilities
- [PPNPCManager](../api/npc-manager.md) — spawned NPCs and schedule updates
- [Time Manager](../core-systems/time-manager.md) — world clock and `minute_changed`

---

*Tutorial for Pandora+ Premium v1.5.0*
