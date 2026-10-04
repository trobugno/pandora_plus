# PPCurrencyUtils 💎

Utility autoload for the multi-currency system: currency lookups, conversion within
denomination families, formatting, and reading/writing currency on an inventory.

**Availability:** 💎 Premium only · **Access:** `PPCurrencyUtils` (globally available)

---

## Overview

`PPCurrencyUtils` resolves the currencies defined in the `Currencies` Pandora category and
provides the plumbing for wallets. Single-currency games do not need it directly — they
use `PPPlayerManager.add_currency()` and `inventory.game_currency`, which route through the
default currency. If the `Currencies` category is missing, every call degrades gracefully
and the default wallet is used.

See the [Currency System](../core-systems/currency-system.md) guide for concepts.

---

## Lookups

```gdscript
PPCurrencyUtils.get_all_currencies() -> Array          # every PPCurrencyEntity
PPCurrencyUtils.get_default_currency() -> PPCurrencyEntity
PPCurrencyUtils.get_default_code() -> String           # "" if none flagged
PPCurrencyUtils.get_currency_by_code(code) -> PPCurrencyEntity   # null if unknown
PPCurrencyUtils.is_default_code(code) -> bool           # true for "" (empty = default)
PPCurrencyUtils.get_family_currencies(family) -> Array  # sorted largest tier first
```

---

## Conversion

```gdscript
# Value of `amount` of `code` in its family's smallest unit (amount * base_value).
PPCurrencyUtils.to_base(amount: int, code: String) -> int

# Convert within the SAME family (fixed rate). Cross-family / independent currencies
# are not convertible: returns 0 and pushes a warning. Integer division truncates.
PPCurrencyUtils.convert(amount: int, from_code: String, to_code: String) -> int
```

```gdscript
PPCurrencyUtils.to_base(2, "GOLD")               # 20000 (in Copper)
PPCurrencyUtils.convert(150, "COPPER", "SILVER") # 1  (50 Copper remainder dropped)
PPCurrencyUtils.convert(5, "GEM", "GOLD")        # 0  (not the same family) + warning
```

---

## Formatting

```gdscript
# Split a base-unit amount into its family's tiers, largest first.
# Returns Array of {code, display_name, amount} for each non-zero tier.
PPCurrencyUtils.split_into_tiers(base_amount: int, family: String) -> Array[Dictionary]

# "12 Silver, 34 Copper"
PPCurrencyUtils.format(base_amount: int, family: String, separator := ", ") -> String

# "5 Gems" — single currency, uses display_name (falls back to the code)
PPCurrencyUtils.format_amount(amount: int, code: String) -> String
```

---

## Inventory wallet access

Route currency amounts to the right storage on a `PPInventory`: the default currency lives
in `game_currency`, every other currency in `extra_currencies`. An **empty code = default**.

```gdscript
# Read (0 if the inventory is null)
PPCurrencyUtils.get_inventory_amount(inventory: PPInventory, code := "") -> int

# Write (clamped to >= 0). Returns the amount actually stored.
PPCurrencyUtils.set_inventory_amount(inventory: PPInventory, code: String, amount: int) -> int

# Storage key for a non-default currency (resolved code, or the trimmed code if unknown).
PPCurrencyUtils.storage_key(code: String) -> String
```

```gdscript
var amount := PPCurrencyUtils.get_inventory_amount(inv, "GEM")
PPCurrencyUtils.set_inventory_amount(inv, "GEM", amount + 5)
```

---

## Exchange

```gdscript
# Total of a denomination family in the base unit (the family's shared balance).
PPCurrencyUtils.get_family_total(inventory: PPInventory, family: String) -> int

# Base-accurate delta (units of `code`, may be negative). Preferred over set for changes.
PPCurrencyUtils.add_inventory_amount(inventory: PPInventory, code: String, delta: int) -> int

# Move money between two DIFFERENT wallets at an explicit rate (to_code per 1 from_code):
# credits int(amount*rate), debits `amount`. Tiers of the same family share one balance,
# so they resolve to the same wallet and this returns false. Returns false (no change)
# if not affordable, no positive rate, or same wallet.
PPCurrencyUtils.exchange_inventory(inventory: PPInventory, from_code: String, to_code: String, amount: int, rate := -1.0) -> bool
```

```gdscript
PPCurrencyUtils.exchange_inventory(inv, "GEM", "GOLD", 3, 50.0)    # money-changer, 50:1
PPCurrencyUtils.format(PPCurrencyUtils.get_family_total(inv, "coins"), "coins")
```

---

## Cache

Currency definitions are cached on first use (they are static at runtime). If you edit
currencies at runtime, refresh:

```gdscript
PPCurrencyUtils.refresh()
```

---

## See Also

- [Currency System](../core-systems/currency-system.md) — concepts & setup
- [PPPlayerManager](../api/player-manager.md) — `add_currency` / `remove_currency` / `get_currency`
- [PPInventory](../api/inventory.md) — `game_currency` / `extra_currencies`

---

*Premium feature — Pandora+ v1.5.0-premium*
