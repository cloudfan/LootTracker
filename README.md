# Loot Tracker

What you loot and from what, for World of Warcraft: Forever (`## Interface: 16001`) and Midnight (Retail, 12.1: `120100`, `120105`, `120107`). Standalone: needs no other addon. It is the standalone version of CRPGui's Loot Tracker module (in [Pillars UI](https://github.com/cloudfan/PillarsUI)); with that module, or Pillars UI's own, turned on, this addon stays off (use one of the two).

- **Sources:** creatures (each looted corpse a kill, grouped by creature or listed one by one), their skinning and pickpocketing (their own entries, or in the creature's), chests, lockboxes, resource nodes (Copper Veins together, Peaceblooms together; each gathering of a node counts, so an ore vein's several loots all do) and fishing (by zone, or schools by type). No combat log: the loot window says where each item and coin came from.
- **Value:** gold beside each source's name, with its items' vendor value, or their auction value from a scan of your realm's auction house (once every 15 minutes, at the auction house).
- **View:** items as a list colored by quality, or a grid of icons, each with its tooltip; any font (it bundles LibSharedMedia-3.0, so fonts SharedMedia packs and other addons register can be picked), shadow and size.
- **Window:** in the look of Blizzard's group loot history window: a flat panel with a scrolling list, a total at the bottom and a resize grip. In its title bar: a close button, a lock button (locked: no dragging by the title, no resizing) and an arrow that opens a menu of the settings used most. Each source has a row with its portrait (the creature's model) or an icon, its name and its value; each item has a row under it, colored by quality, with its tooltip and auction price.
- **Styles:** four looks for the window, picked under Style (settings, the arrow's menu or `/lt style`):
  - **Loot History** (the default): the window above.
  - **Quest Tracker:** in the look of the game's quest tracker: no panel, a "Loot" header with the total and a minimize button, each source as a quest title (its kill count in brackets at the right edge) with its loot under it as objectives ("- 4 Linen Cloth"), titles gold and brighter while hovered.
  - **RuneLite:** in the look of RuneLite's Loot Tracker: flat grays, a row of small controls (collapse or expand all, By Source, Each Loot, the menu), an overall box (total count, total value), then a box per source: its title bar (name, "x 13", value) over a grid of five slots a row, counts in yellow (white from 100K, green from 10M), money as a slot of coins.
  - **FlareUI:** built as FlareUI's quest tracker window, with FlareUI's frame border and icons: a dark panel in a thin bronze border with rounded corners; a header as FlareUI's ("Loot Tracker" and the number of sources, as its "Quests  24/40"; on the right its minimize button, its filter funnel, lit while This Session or This Instance shows, the filter named in its tooltip, a click going on to the next, and its gear for the menu); the list at FlareUI's spacing; each source's icon in a bronze ring, its count in orange brackets at the right edge; a footer with the total.
  In the three new styles a click on a source folds it, a right-click forgets it, and a right-click on the title bar (or header, or the controls' row) opens the menu; they share the Loot History window's place, size and lock.
- **Counts:** a source's count (its kills) sits at the right edge of its row in the Loot History, Quest Tracker and FlareUI styles; RuneLite keeps RuneLite's own "x 13" after the name.
- **Controller (WoW Forever's Gamepad UI):** the controller's navigation stays off Loot Tracker's windows (use the touch screen, trackpad or a mouse on them), its menus open as a list drawn like the game's own menus (the game's own menus can't be opened by an addon in the Gamepad UI), and its settings are opened from Options > AddOns > Loot Tracker with the controller (`/lt` and All Settings say so): the game's controller navigation breaks, and blocks actions, when an addon opens its menus or panels.
- **Names:** creatures and world objects are named by ID, account-wide, even when the game hides names in an instance; hovering a source shows its NPC, object or item ID.
- **Per entry:** a click on a source folds its loot; its X deletes it.
- **Menu (the arrow in the title bar):** this session or this instance only, grouping, item value, sorting, portraits, scan, export, export the name database, all settings, reset all.

Data is kept per character (`LootTrackerDB`: the last 300 loots, and totals that never drop); names and auction prices are account-wide (`LootTrackerNames`, `LootTrackerPrices`), settings too (`LootTrackerSettings`).

## Settings

Options > AddOns > Loot Tracker, or `/lt`.

| Section | Setting | Default | What it does |
|---|---|---|---|
| Window | Show or Hide the Window |  | Its close button hides it; this (or `/lt show`) brings it back. |
| Window | Lock the window | Off | No dragging by the title, no resizing. Also the lock button in its title bar, and `/lt lock` / `/lt unlock`. |
| Window | Creature portraits | On | A small 3D model of each creature beside its name. |
| Window | Shows | All Time | All Time, This Session (since login; a reload carries on) or This Instance (the current run). Also in the title bar's menu. |
| Window | Grouping | By Source | By Source (merged by ID) or Each Loot (the last 300). |
| Window | Sort Sources, Sort Items | Newest First, By Quality | Newest First / By Value; By Quality / Newest First / By Value. |
| View | Style | Loot History | Loot History, Quest Tracker, RuneLite or FlareUI (above). Also in the title bar's menu, and `/lt style`. |
| View | Minimize Toward | The Top | Quest Tracker and FlareUI: a minimized window keeps its header where the window's top was, or where its bottom was. |
| View | Gold Values | As the Style Shows | As each style shows gold (a short form such as 12g on rows, the coins on a total), with the coin icons everywhere, or G.S.C (12.34.56, each part in its coin's color, the points white). Also in the title bar's menu. |
| View | View | List | List (a line per item in its quality's color) or Icons (a grid of item icons with their counts). Also in the title bar's menu. |
| View | Item icons in the list | On | List view: each item's icon before its name. |
| View | Icon Size | 24 | Icons view. |
| View | Stack value on item icons | Off | Icons view: the stack's auction value on each icon (gray: vendor price). |
| Text | Font, Text Shadow | Friz Quadrata, Soft | Any font, the game's or one SharedMedia packs add; None, Soft, Outline, Thick Outline. |
| Text | Text Size | Auto | 0 (Auto) to 24: the item lines' size, the rest in step. |
| Window | Reset Position |  | The window back to the right of the screen. |
| What Is Tracked | Only what you receive | On | An item counts once the game says you received it, and gold once your purse grows, so lost rolls and others' shares never count. Where the game hides those lines, your bag counts stand in. |
| What Is Tracked | Creatures, Chests, Lockboxes, Disenchanting, Resource nodes, Fishing | On | What is tracked. Disenchanting's loot goes into one entry, Disenchanted. |
| What Is Tracked | Skinning / Pickpocketing in the creature's entry | Off | Into the creature's entry instead of their own. |
| What Is Tracked | Fishing Entries | By Zone | By Zone, or Schools Separately. |
| Value | Item Value | Auction | Auction (the last scan's lowest buyout, vendor value where there is none), Vendor or None. |
| Value | Scan Now |  | At the auction house: a full scan (the game allows one every 15 minutes). |
| Value | Scan button at the auction house | On | A Scan AH button left of the auction house's filter button, counting down the game's 15 minutes. |
| Value | Scan when the auction house opens | Off | A full scan each time it opens (it can stall the game a moment). |
| Value | Learn prices while browsing | On | Every item the Buy page shows, and the listings you open, update its price. |
| Value | Auction price in our item tooltips | On | Under the game's Sell Price, in the tooltip of an item in the tracker, with the stack's price and the price's age. |
| Value | Auction price in every item tooltip | Off | Those lines in bags, links and everywhere else too. |
| Data | Export, Export Name Database |  | A copy box of the entries; of the learned names. |
| Data | Reset All Loot, Reset All Settings |  | Forget everything tracked on this character; every setting back to its default (both ask first). |

## Slash commands

- `/lt` or `/loottracker`: settings.
- `/lt show`, `/lt hide`, `/lt toggle`: the tracker.
- `/lt unlock`, `/lt lock`: let the window be dragged by its title and resized, or not.
- `/lt style blizzard`, `quest`, `runelite`, `flare`: the window's style.
- `/lt export`: the entries in a copy box.
- `/lt scan`: scan the auction house (it must be open).
- `/lt probe`: what this client offers, in a copy box.

## Install

With an addon manager: in WoWDeck (or WowUp), install from GitHub with `cloudfan/LootTracker`. Each release carries a `release.json` naming its zip for WoW Forever (flavor `forever`) and Midnight (flavor `mainline`), so both find it and keep it updated.

By hand: copy the `LootTracker` folder (the one holding `LootTracker.toc`) into `World of Warcraft\_forever_\Interface\AddOns\` (Forever; `_classic_beta_` for Forever Beta) or `World of Warcraft\_retail_\Interface\AddOns\` (Midnight) and restart the client.

## Credits

The FlareUI style uses [FlareUI](https://github.com/malkkav/FlareUI)'s own art by Malkkav, under its MIT License: its frame border, its filter icon and its settings gear (`LootTracker/Media/FlareUI-Frames.tga`, `FlareUI-Filter.tga`, `FlareUI-Settings.tga`; the license is in `LootTracker/Media/FlareUI-LICENSE.txt`). Its portrait ring (`FlareUI-Ring.tga`) is Blizzard's WoW Forever unit frame art as FlareUI cut it out; World of Warcraft (c) Blizzard Entertainment, Inc.
