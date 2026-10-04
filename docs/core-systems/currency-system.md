# Currency System 💎

Give your game one currency or many — including fixed-rate denominations like copper/silver/gold — with a single, opt-in system.

**Availability:** 💎 Premium only

---

## Overview

By default a Pandora+ game has **one** currency and nothing to configure: the player's
`inventory.game_currency` is that wallet, exactly as before. The Currency System lets you
go further **without changing anything for single-currency games**:

- **Denomination families** — currencies with a *fixed conversion rate*, like
  `100 Copper = 1 Silver`, `100 Silver = 1 Gold`. There is one underlying value; the tiers
  are just how it is displayed. (WoW-style copper/silver/gold.)
- **Independent currencies** — separate, *non-convertible* wallets like Gold + Gems +
  faction tokens. Each is its own economy.

You can mix both. If you never create extra currencies, everything behaves exactly like a
single-currency project — the feature is fully opt-in.

---

## Defining currencies

Currencies are ordinary **Pandora entities** in the `Currencies` category (created for you
when the plugin is enabled, with a default `Gold` currency). Add currencies from the
Pandora editor like any other entity.

| Property | Type | Meaning |
|---|---|---|
| `code` | String | Machine code, e.g. `GOLD`, `GEM`. Uppercase, unique, no spaces. |
| `display_name` | String | Shown in UI (translatable via the Translation Editor). |
| `icon` | resource | UI icon. |
| `family` | String | Denomination family id. **Empty = independent currency.** |
| `base_value` | int | Value of one unit in the family's smallest unit. Base tier = `1`. |
| `is_default` | bool | Exactly one currency is the default. |

> 📌 **One entity per denomination.** Each *tier* is its own currency entity — there is no
> single "3-tier currency" object. The `family` string is what groups tiers into one
> currency: entities sharing a `family` are tiers of the same money; an **empty** `family`
> is a standalone currency. So a three-tier currency = **three entities** with the same
> `family`, and a separate currency = **one more entity** with a different (or empty) `family`.

### Example: a tiered currency **and** an independent one

Say your game uses Copper/Silver/Gold as one currency (3 tiers) plus Gems on the side.
That's **4 entities** in the `Currencies` category:

| code | display_name | family | base_value | is_default |
|---|---|---|---|---|
| `COPPER` | Copper | `coins` | `1` | ✅ |
| `SILVER` | Silver | `coins` | `100` | |
| `GOLD` | Gold | `coins` | `10000` | |
| `GEM` | Gems | *(empty)* | `1` | |

- `COPPER` / `SILVER` / `GOLD` share `family = coins` → **one currency, three tiers, one
  shared balance** (stored in Copper). Conversion is pure multiplication:
  `1 Silver = 100 Copper`, `1 Gold = 10000 Copper`.
- `GEM` has an empty `family` → a **separate wallet**, never converted to or from coins.

A family is one balance shown as tiers, so it doesn't matter which tier a price is quoted
in — the whole balance pays it. Earn 3 Silver and 50 Copper and you have **350 Copper**,
which covers a `350 Copper` price *and* a `3 Silver` price; Gems stay independent:

```gdscript
PPPlayerManager.add_currency(3, "SILVER")   # +300 to the coins balance
PPPlayerManager.add_currency(50, "COPPER")  # +50  -> 350 Copper total
PPPlayerManager.get_currency("COPPER")      # 350
PPPlayerManager.get_currency("SILVER")      # 3    (whole Silver the balance represents)

PPPlayerManager.add_currency(10, "GEM")     # separate wallet
PPPlayerManager.get_currency("GEM")         # 10   (unrelated to coins)

PPCurrencyUtils.format(PPCurrencyUtils.get_family_total(inv, "coins"), "coins")
# -> "3 Silver, 50 Copper"
```

Need a *second* tiered currency (say a Bronze/Silver/Gold medal set separate from coins)?
Same recipe: more entities with a different `family` id. Move value between different
currencies with `exchange_inventory()` (see [Exchanging currency](#exchanging-currency)).

> ℹ️ Exactly **one** currency in the whole project is the default, and it must be
> **standalone or the base tier** of its family (`base_value = 1`) — usually the smallest
> coin (Copper here). The validator flags a non-base default.

> 💡 **Validation.** On startup Pandora+ checks your currencies and warns in the editor
> Output if: no (or several) `is_default`, a non-base default, duplicate/empty `code`, a
> non-positive `base_value`, or a family without a base unit (`base_value = 1`).

---

## The wallet

A `PPInventory` holds:

```gdscript
inventory.game_currency        # int  — the DEFAULT currency wallet (unchanged from before)
inventory.extra_currencies     # Dictionary slot -> int — other wallets, in base units
```

The default currency lives in `game_currency`; other wallets live in `extra_currencies`.
A denomination family is stored **once**, in its base unit, under a single slot — its
tiers are read/written through conversion, never as separate piles. You rarely touch these
fields directly: use `PPCurrencyUtils` or `PPPlayerManager`, which route (and convert)
automatically.

> ♻️ **Backward compatible.** Old saves (which only had `game_currency`) load unchanged —
> they simply keep an empty `extra_currencies`. Existing code that reads or writes
> `inventory.game_currency` keeps working.

---

## Reading & writing currency

Use `PPPlayerManager` for the player, or `PPCurrencyUtils` for any inventory. An **empty
code means the default currency**.

```gdscript
# Player (default currency)
PPPlayerManager.add_currency(100)              # +100 default
PPPlayerManager.remove_currency(50)            # -50 default (false if not enough)
var gold := PPPlayerManager.get_currency()     # default amount

# Player (a specific currency)
PPPlayerManager.add_currency(5, "GEM")
var gems := PPPlayerManager.get_currency("GEM")

# Any inventory directly
PPCurrencyUtils.set_inventory_amount(inv, "SILVER", 120)
var silver := PPCurrencyUtils.get_inventory_amount(inv, "SILVER")
```

### The `currency_changed` signal

```gdscript
# NOTE: signature changed in 1.5.0 to include the currency code.
signal currency_changed(currency_code: String, old_amount: int, new_amount: int)

PPPlayerManager.currency_changed.connect(func(code, old, new):
    print("%s: %d -> %d" % [code, old, new]))
```

---

## Conversion & formatting

`PPCurrencyUtils` resolves currencies and formats denominations:

```gdscript
# Convert WITHIN a family (fixed rate). Cross-family/independent returns 0 + warning.
PPCurrencyUtils.convert(150, "COPPER", "SILVER")   # -> 1  (truncates the remainder)
PPCurrencyUtils.to_base(2, "GOLD")                 # -> 20000 (Gold -> Copper)

# Format a base-unit amount as its family's tiers
PPCurrencyUtils.format(1234, "coins")              # -> "12 Silver, 34 Copper"
PPCurrencyUtils.split_into_tiers(1234, "coins")    # -> [{code, display_name, amount}, ...]

# Format a single (independent) currency
PPCurrencyUtils.format_amount(5, "GEM")            # -> "5 Gems"

# Consolidated family total (base unit) + formatted for display
PPCurrencyUtils.get_family_total(inv, "coins")     # -> 20530
PPCurrencyUtils.format(PPCurrencyUtils.get_family_total(inv, "coins"), "coins")
```

---

## Exchanging currency

Within a family there's nothing to exchange — the tiers already share one balance.
`exchange_inventory()` is for moving money **between different currencies** (families or
independent) at a rate **you** set — a money-changer vendor:

```gdscript
# 3 Gems -> 150 Gold at 50:1 (rate = to_code units per 1 from_code)
PPCurrencyUtils.exchange_inventory(inv, "GEM", "GOLD", 3, 50.0)
```

It credits `int(amount * rate)`, debits `amount`, and returns `false` (changing nothing)
if the inventory can't afford `amount`, if no positive `rate` is given, or if both codes
resolve to the same wallet (e.g. two tiers of one family). Use the `rate` to model a
vendor's spread or commission.

---

## Items & merchants

An item's price is a single number (`value`) expressed in the item's **currency**:

```gdscript
item.get_value()          # the numeric price
item.get_currency_code()  # "" = default currency; e.g. "GEM" for a gem-priced item
```

Set an item's `currency` from the Pandora editor (the picker is filtered to the Currencies
category). Leave it empty to price the item in the default currency.

Merchants trade in the item's own currency automatically — buying and selling move the
correct wallet on both the player and the merchant:

```gdscript
PPNPCUtils.buy_from_merchant(merchant, player_inventory, gem_item, 1)   # pays Gems
merchant.get_merchant_currency("GEM")                                    # merchant's Gem wallet
```

The merchant's `merchant_currency` entity property still seeds its **default** wallet;
non-default wallets fill up as the player sells items priced in those currencies.

---

## Quest rewards

A `CURRENCY` quest reward can target any currency. In the **Visual Quest Editor**, the
reward dialog shows a currency dropdown ("Default" + every currency). At completion the
reward is granted to the matching wallet:

```gdscript
reward.get_currency_amount()   # how much
reward.get_currency_code()     # "" = default, else a currency code
```

The **Reward Balance** and **Progression Simulator** normalize denomination-family amounts
to their base unit so totals stay comparable.

> Rewards edited from the *inline* Pandora reward editor (rather than the Visual Quest
> Editor) use the default currency.

---

## i18n

A currency's `display_name` is a normal Pandora string property, so it is picked up by the
**Translation Editor** automatically — no extra work to localize currency names.

---

## See Also

- [PPCurrencyUtils](../utilities/currency-utils.md) — the currency utility API
- [Inventory System](inventory-system.md) — where the wallet lives
- [NPC System](npc-system.md) — merchants & trading
- [Visual Quest Editor](visual-quest-editor.md) — currency rewards

---

*Premium feature — Pandora+ v1.5.0-premium*
