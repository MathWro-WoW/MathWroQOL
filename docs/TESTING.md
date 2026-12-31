# Testing MathWroQOL

Run commands from the repository root with Lua 5.1 installed. There is no build step or linter.

## Automated checks

Run every smoke script, then parse all addon and test Lua files:

```bash
set -e
for test in tests/*_smoke.lua; do
    lua "$test"
done
luac -p Core.lua Config.lua Config/*.lua Features/*.lua Features/CombatTracker/*.lua tests/*.lua
```

For focused changes, run the relevant feature smoke script. Client compatibility is covered by `tests/ClientFeatures_smoke.lua` and `tests/ForeverCatalogs_smoke.lua`. Native settings coverage lives in the `tests/Config_*_smoke.lua` scripts; tracker appearance controls are exercised by `tests/CombatTracker_EditMode_smoke.lua` and `tests/ExternalTracker_smoke.lua`.

These harnesses cover Lua behavior, saved values, provider/combat guards, and simulated UI interactions. They do not certify live Blizzard rendering, secure-frame taint, third-party provider compatibility, or real SavedVariables loading.

## In-game checks

Validate on each client affected by the change:

1. Load the addon, run `/reload`, and check the default error frame or BugGrabber/BugSack.
2. Open `/mqol` and inspect controls at the current UI scale: sliders, scrolling dropdowns, color selection, input dialogs, Defaults, unavailable providers, and combat locks.
3. Confirm Retail omits PallyPower and RestedXP, while Forever omits Bloodlust, Heroic Strike, and Folio. Check shared features against the character's actual spells, items, and installed providers.
4. Exercise combat entry/exit, Edit Mode selection and dragging, feature disable/re-enable, and missing dependencies.
5. Verify saved preferences after `/reload` and a full logout/relaunch on both clients. Their settings are stored separately.

The per-feature validation table in [AGENTS.md](../AGENTS.md#per-feature-validation) contains the broader gameplay checklist. Additional cases moved from the README:

### Tracker settings and consumables

- Under **Item Display Order**, verify the compact list matches the tracker except automatic food/water. Drag both ways, deplete an item, and add a missing item. Uncheck **Show only items currently on your tracker** and verify the highlighted description changes and hidden ranks and custom items are available. Click an item, scroll to the opposite end and click its destination. Check long names, rank badges, the insertion line, right-click and outside-drop cancellation, tooltips, recycled Remove buttons, empty categories, Reset Order and `/reload`. Automated coverage: `tests/Config_CombatTracker_smoke.lua`.

- In **Combat Tracker → Consumables**, carry three healing potion variants. Toggle **Show only the strongest rank** and verify one usable potion, correct count, automatic fallback on depletion, and restored ordering when turned off. Check equal-rank fleeting priority, distinct combat effects, a custom item and a level-restricted potion. A built-in ID cannot be added as custom.
- In Retail combat, use an ordinary Healthstone with charges remaining. It should dim immediately, stay dim after bag updates, then show the actual timer on leaving combat. Check with desaturation on and off, a combat `/reload`, and a Demonic Healthstone separately. Forever stones should keep their normal shared timer.
- Toggle Food and Water independently. Verify their preferences and macro button disappear only when both are off, retain choices and reject combat-locked actions. Check **Create Food & Water Macros** in General Macros.
- With both off, click **Create Bandage Macro**. Drag **MQOL Bandage** from General Macros to your bar. Check friendly and self targeting, First Aid eligibility, higher ranks, depletion, combat use and delayed updates, `/reload` and switching characters. Check that deleting the macro or removing its ownership marker prevents automatic replacement.
- On another character, open **Smart Macros** without clicking Create. Check that existing macros show **Active for all characters** even with empty bags. Delete one and reopen the page to check the recovery message.
- Click each highlighted tracker in Edit Mode. Try horizontal, vertical and grid, including grid columns and direction changes, then merge and unmerge. Only quantity-bearing sections should offer stack text. Verify text controls follow their own visibility toggles and the selected contributor. Check factory position resets after `/reload` in both Settings and Edit Mode.
- In **Buff Trackers** (Retail) or **External Tracker** (Forever), check the empty state, enabled count, individual output labels, and silent sound-only warning. Check independent Retail Bloodlust while externals are off.
- In **Integrations**, deselect vehicle Bar 1 and Holy Priest for Prayer of Mending. Confirm both stay off after `/reload`. In General, test `/cm` and `/wa` with the menu button off.

### Bounded taint capture

Keep global tracing off (`/console taintLog 0`); level 4 previously crashed the user's client and must not be retried for this investigation. Reload once to load updated diagnostic code, run `/mqoltaint on`, then `/reload` again so the probes precede other MathWroQOL feature initializers. The live capture reproduced the state transition at startup: for the current settings/cache investigation, log out after world entry without waiting for a combat error. Leave other feature settings unchanged. `/mqoltaint` reports status; `/mqoltaint off` stops collection without erasing evidence.

Inspect `_forever_/WTF/Account/<account>/SavedVariables/MathWroQOL.lua` (or the corresponding Retail path), under `MathWroQOLDB.taintDiagnostics.current` and `.previous`. Captures contain first-observed native snap/flyout taint stacks, `firstBarCacheCall`, native visibility-setting object ownership, first blocked-action details, build/settings context, and an occurrence count; they do not log every table access. Compare native input ownership in `initial` with the snapshots attached to `probes` and `firstBarCacheCall`. A setting marked `unavailable` was not registered at that checkpoint; `already-tainted` is not evidence of an originating caller. Disabled startup does no diagnostic work; repeated layout/cache calls and blocked actions must not append records or repeatedly build stacks.

For layout-input isolation, compare `initial.metadata` with `probes.*.frames.metadata`. `fields` lists only keys whose ownership is MathWroQOL; an empty list does not certify nested state or uninspected paths. Explicit nested snapshots cover active layout, main-bar system data, and preset anchors. `scanned` is capped at 512 string fields per named object, with `truncated` signalling an incomplete walk. No visible out-of-combat error is required: startup can introduce taint long before combat exposes it.

Automated coverage: `lua tests/TaintDiagnostics_smoke.lua` checks command enable/disable, preservation of modeled native behavior and cache API results, first-observation ownership and settings inputs, stack/retention bounds, repeated-error counting, and two-session persistence. The harness does not emulate engine taint isolation. The diagnostic alone is not a fix; the observed pre-/post-correction results are recorded in the [1.24.2 incident reference](ACTION_BAR_TAINT.md).

The callable-default registration correction is covered by `lua tests/Config_Taint_smoke.lua` and the existing selected-profile Defaults checks in `tests/Config_Profiles_smoke.lua`. For future regression verification, keep other toggles unchanged, enable the bounded logger, and reload with the current `Config/Native.lua`. Compare startup baseline and first-cache snapshots against the incident reference; check whether `probes` remains empty and native snap/flyout ownership remains clean, then test normal combat. Do not interpret a quiet out-of-combat session alone as a fix. Settings Defaults must still reset the selected buff's enable flag/color without changing another profile.

### Auction House totals

On Retail and Forever, enable **Show auction totals** in `/mqol` → General. In All Auctions, compare the totals' coin alignment, spacing, and sold/active styles against the native Buyout Price column. Check that both lines fit beside Refresh and labels stay clear when one amount is zero and the other has all three coin denominations. Sum sold Incoming Amount values once per row. For **Total For Sale**, multiply active commodity prices by their remaining quantities, count non-commodity buyouts once per listing, and exclude bid-only listings. Refresh after a partial sale, a full sale, and mail delivery. On a cold load, any `Loading...` placeholder should be replaced once the item data arrives. Switch to Bids, open an item-specific view, and close/reopen the Auction House. Both lines must appear only in All Auctions and respond to the toggle. Automated coverage: `lua tests/AuctionTotalIncoming_smoke.lua`.

### Hearthstone destination zone

Enable the feature, bind at an inn, travel away, and hover the Hearthstone from bags and action bars. Include an inn inside a keep/castle: its suffix must name the enclosing zone rather than the inn or keep. After upgrading from local-zone-only capture, bind again to replace the previously saved label. Check `/reload`, character isolation, stale or changed binds, and disable/re-enable. The zone must come from the observed bind, not the current location. Automated coverage: `tests/HearthstoneZone_smoke.lua` includes synthetic interior-to-zone map parents, direct zone maps, and unavailable-map/continent fallback cases on both clients; it does not certify the live map hierarchy.

### Heroic Strike companion

On Retail Arms, check repeated procs in combat, an Ellesmere Buffs row with no other buffs, and live icon-size/crop/border changes. The companion must remain adjacent, match the row's appearance, and disappear when consumed or its parent is hidden. Test native CDM and Ellesmere CDM independently. Automated coverage: `tests/HeroicStrike_smoke.lua`.

### RestedXP quest log

On Forever, enable `/mqol` → Integrations → RestedXP. With no guide selected, expect no marks. Load a leveling guide and check a side quest (gold ?), an earlier turn-in (red !), and current and later chapter turn-ins (cyan dot). Hover for the reason and any missing-chapter warning, without a current chapter heading. On the Speedrun route, check The Dragon's Journal before and after completion: the gold ? should say “Off route. Turn in on your own.” without a step, then change to a cyan dot with the Western Plaguelands turn-in step. Advance, rewind, switch guides, collapse headers, search and reopen the log. Check completed quests, long titles, POI and checkbox clearance, tracking clicks, combat exit, `/reload` and disabling. No quest should be abandoned. Automated coverage: `tests/RestedXP_smoke.lua` and `tests/Config_AddonTweaks_smoke.lua`.

With EllesmereUI absent, its quest log skin off, and its quest cards active, hover over quest titles. Check the first upcoming step, a later chapter's name and step, optional detours, passed steps, and quests that need a separate trip. Missing chapters must not imply a definite detour. Verify **?** and **!** sit under the quest bubbles with objectives both shown and hidden, without inline guidance. Check long wrapped card text, cached and pending rewards, moving between log rows and the standalone tracker, and disabling while a card is visible. No duplicate lines or extra height should remain.

### PallyPower auto-hide

On Forever, expand/collapse Integrations, confirm saved integration preferences, enable auto-hide, finish blessings, and remove one. The bar must return for missing or unknown buffs and at the four-minute refresh threshold. Check personal overrides, roster changes, death/resurrection, restricted/PvP state, entering combat while hidden, combat `/reload`, and disable/re-enable. Inspect native aura overlays as well as the secure casting buttons. Automated coverage: `tests/PallyPower_smoke.lua` and `tests/Config_AddonTweaks_smoke.lua`.

## Implementation references

Client-specific API baselines, ownership contracts, and source links are maintained in [Architecture](ARCHITECTURE.md). Use [Edit Mode settings](EDIT_MODE_SETTINGS.md) when changing tracker appearance controls and [food/water refresh notes](FOOD_WATER_REFRESH_NOTES.md) when investigating the unresolved Forever food-icon report.
