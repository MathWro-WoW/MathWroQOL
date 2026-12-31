# MathWro QOL

Quality-of-life tweaks for WoW Retail and WoW Forever. Configure features with `/mqol`. Click an enabled tracker in Blizzard Edit Mode to change its layout, size and text, or drag to move it. Tracker settings are shared across characters and layouts on the same client.

## General

- **Game Menu:** resize and drag the Escape menu, with a position reset.
- **Cooldown Manager shortcuts:** enable the Game Menu button, `/wa` and `/cm` independently.
- **Auction House filters:** automatically enable current-expansion and usable-item filters.
- **Auction House totals:** enable **Show auction totals** in General to see pending proceeds and active buyouts beside Refresh in All Auctions.
- **Hearthstone destination:** show the destination zone in its tooltip after observing a bind at an inn.
- **Combat logging:** automatically log selected instance types, with optional maximum-level gating.
- **Camera distance:** optionally restore the client's maximum camera zoom.
- **Spell Queue Window:** capture and preserve your preferred queue window.
- **Edit Mode nudge:** position frames precisely with arrow buttons and a coordinate readout.
- **Taint diagnostics:** optional bounded troubleshooting captures through `/mqoltaint`; disabled by default. See the [action-bar taint reference](docs/ACTION_BAR_TAINT.md).

## Trackers

- **Combat Tracker:** display racial, on-use trinket, and consumable cooldowns with configurable groups, ordering, text, exclusions, and Masque skinning.
- **Consumables:** under **Combat Tracker → Consumables**, drag visible items into order or click an item and then its destination. Uncheck **Show only items currently on your tracker** to arrange missing items and hidden ranks. **Show only the strongest rank** hides weaker potions and Healthstones. Ordinary Retail Healthstones dim when used in combat; the countdown starts afterward.
- **Food & Water:** automatically select usable bag refreshments, with mage-food preference, buff-food filtering, optional clickable icons, a separate display, and managed food/water macros.
- **Bandages:** choose **Create Bandage Macro** under **Combat Tracker → Consumables**. Drag **MQOL Bandage** from General Macros to your bar. It uses your highest-level usable bandage on a living friendly target, otherwise on you.
- **External Tracker:** choose spells and alerts under **Buff Trackers** on Retail or **External Tracker** on Forever. Show duration icons, play sounds, or both when buffs are applied to you.
- **Bloodlust Tracker — Retail:** independently track Bloodlust variants and drums with a duration icon.

## Integrations

- **ElvUI:** keep selected action bars visible during vehicle/override states and color health bars for configured player-cast buffs.
- **EllesmereUI:** keep selected action bars visible during vehicle/override states and add precise Unlock Mode nudge controls.
- **Centered Cooldown Manager:** enable Masque skinning for Essential, Utility, and Buff icon viewers.
- **Heroic Strike companion — Retail:** show an Arms proc icon beside native or EllesmereUI cooldown buff icons, with placement and glow options.
- **PallyPower auto-hide — Forever:** hide the buff bar when your assigned blessings are confirmed, reveal it when rebuffing is needed, and preserve access in combat.
- **RestedXP — Forever:** a cyan dot marks upcoming turn-ins, **?** marks missing or conditional ones, and **!** marks ones you passed. Hover for the next step or detour in Blizzard or EllesmereUI tooltips.

## Folio Equipment Sets — Retail

Save full Omnium Folio setups to equipment sets and restore them when switching gear. Saved-stat badges and attached Save, Apply, and Clear controls help manage each setup.

---

*This addon is developed with the assistance of AI.*
