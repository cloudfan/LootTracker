# Loot Tracker

What you loot and from what, for World of Warcraft: Forever (`## Interface: 16001`) and Midnight (Retail, 12.1: `120100`, `120105`, `120107`). Standalone: needs no other addon. It is the standalone version of CRPGui's Loot Tracker module (in [Pillars UI](https://github.com/cloudfan/PillarsUI)); with that module, or Pillars UI's own, turned on, this addon stays off (use one of the two).

- **Sources:** creatures (each looted corpse a kill, grouped by creature or listed one by one), their skinning and pickpocketing (their own entries, or in the creature's), chests, lockboxes, resource nodes (Copper Veins together, Peaceblooms together, and the Small, Rich, Ooze Covered and Ooze Covered Rich Thorium Veins as one Thorium Vein, loot gathered before included; each gathering of a node counts, so an ore vein's several loots all do) and fishing (by zone, or schools by type). No combat log: the loot window says where each item and coin came from.
- **Value:** gold beside each source's name, with its items' vendor value, or their auction value from a scan of your realm's auction house (once every 15 minutes, at the auction house). Optionally, prices from [Auctionator](https://www.curseforge.com/wow/addons/auctionator)'s database instead (Price Source): Loot Tracker then only shows Auctionator's prices, keeping none of its own, and its own scanning and price learning pause.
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

Options > AddOns > Loot Tracker, or `/lt`. A row per setting, as the game's own settings, in Blizzard's own dropdowns, sliders and checkboxes.

| Section | Setting | Default | What it does |
|---|---|---|---|
| Window | Style | Loot History | Loot History, Quest Tracker, RuneLite or FlareUI (above). Also in the title bar's menu, and `/lt style`. |
| Window | Show | All Time | All Time, This Session (since login; a reload keeps it going) or This Instance (the current run). Also in the title bar's menu. |
| Window | Session Timer | On | While the window shows This Session: how long the session has run and its value per hour (1:02:05  57g/h). Pause it from the title bar's menu, the Pause Timer button or `/lt pause`. Not in the RuneLite style. |
| Window | Lock Window | Off | Stops the window from being moved or resized. Also the lock in its title bar, and `/lt lock` / `/lt unlock`. |
| Window | Creature Portraits | On | A small 3D model of each creature beside its name. Loot History style only. |
| Window | Minimize Toward | Top | Where a minimized window keeps its header: at its top or its bottom. Quest Tracker and FlareUI styles only. |
| Window | Show / Hide Window, Reset Position |  | Shows or hides the window (also `/lt show`); moves it back to its starting place on the right of the screen. |
| Loot List | Group Loot | By Source | One row per source, or one per loot (Each Loot, the last 300). Also in the title bar's menu. |
| Loot List | Sort Sources, Sort Items | Newest First, By Quality | Newest First / By Value; By Quality / Newest First / By Value. |
| Loot List | Show Items As | List | A line per item in its quality's color, or a grid of item icons with their counts. Also in the title bar's menu. |
| Loot List | Item Icons in List | On | Each item's icon before its name, in the list. |
| Loot List | Icon Size | 24 | How large the item icons are (16 to 48). |
| Loot List | Stack Value on Icons | Off | Each icon's stack value in its corner (gray: a vendor price). |
| Text | Font, Text Shadow | Default (Friz Quadrata), Default (Soft) | Any font, the game's or one SharedMedia packs add; None, Soft, Outline, Thick Outline. |
| Text | Text Size | Auto | Auto, or 1 to 24: the item lines' size, names, values and totals following. |
| Gold and Value | Item Value | Auction | Auction (the last scan's lowest buyout), Vendor or None. |
| Gold and Value | Vendor Price When Unlisted | On | Items with no auction price count at their vendor price. |
| Gold and Value | Gold Display | Style Default | Each style's own (12g on rows, coins on totals), Coin Icons everywhere, or G.S.C (12.34.56, each part in its coin's color, the points white). Also in the title bar's menu. |
| Gold and Value | Short Values on Icons | On | Stack values on icons in their largest coin only, such as 12g. |
| Auction House | Price Source | Loot Tracker | Loot Tracker's own scans, or Auctionator's price database (Auctionator installed and enabled). With Auctionator, Loot Tracker only relays its prices (items it has none for count at their vendor price, with Vendor Price When Unlisted), and its own Scan button, scans and learning while browsing pause. Also in the title bar's menu. |
| Auction House | Scan Button | On | A Scan button on the auction house's Buy page, counting down the game's 15 minutes between scans. |
| Auction House | Scan When It Opens | Off | A full scan each time the auction house opens (it can freeze the game a moment). |
| Auction House | Learn Prices While Browsing | On | Every item the Buy page shows, and every listing you open, updates its price. |
| Auction House | Scan Now |  | At the auction house: a full scan (the game allows one every 15 minutes). |
| Tooltips | Auction Price on Tracked Items | On | The auction price under Sell Price, in the tooltip of an item in the window. |
| Tooltips | Auction Price on All Items | Off | The same lines in bags, links and every other item tooltip. |
| Tooltips | Stack Price, Price Age | On | The looted stack's price as well (Auction Price (x4)); how long ago the price was seen. |
| Tracking | Only What You Receive | On | Items count once the game says you received them, and gold once it reaches your bags, so lost rolls and others' shares never count. Where the game hides those lines, your bag counts stand in. |
| Tracking | Creatures, Chests, Lockboxes, Disenchanting, Resource Nodes, Fishing | On | What is tracked. Disenchanting's loot goes into one Disenchanted row. |
| Tracking | Skinning / Pickpocketing Under the Creature | Off | Into the creature's row instead of a row of their own. |
| Tracking | Skinning in One Row | Off | Every creature's skinning loot in one Skinning row (over Skinning Under the Creature), loot skinned before included. |
| Tracking | Mining in One Row, Herbalism in One Row | Off | Every mining node in one Mining row; every herb in one Herbalism row; loot gathered before included. |
| Tracking | Fishing Rows | By Zone | By Zone, or By School. |
| Chat | Condense Loot Messages | Off | One chat line for what you loot at once (You receive loot: [Linen Cloth]x2, [Wolf Meat], 1 Silver 4 Copper.) instead of a line for each item and the gold. Other players' loot is left alone. |
| Data | New Session, Pause Timer |  | Starts This Session over (its timer too) while everything looted stays in the all-time totals; asks first. Also in the title bar's menu and `/lt new`. Pauses or resumes the session timer. |
| Data | Export, Export Names |  | The rows the window shows as text to copy; the learned creature and object names. |
| Data | Reset Loot, Reset Settings |  | Forget everything tracked on this character; every setting back to its default (both ask first). |

## Slash commands

- `/lt` or `/loottracker`: settings.
- `/lt show`, `/lt hide`, `/lt toggle`: the tracker.
- `/lt unlock`, `/lt lock`: let the window be dragged by its title and resized, or not.
- `/lt style blizzard`, `quest`, `runelite`, `flare`: the window's style.
- `/lt new`: start a new session (This Session empties; the all-time totals keep everything).
- `/lt pause`: pause or resume the session timer.
- `/lt export`: the entries in a copy box.
- `/lt memory`: how much memory Loot Tracker holds now, and how many times its list was rebuilt since login.
- `/lt scan`: scan the auction house (it must be open).
- `/lt probe`: what this client offers, in a copy box.

## Install

With an addon manager: in WoWDeck (or WowUp), install from GitHub with `cloudfan/LootTracker`. Each release carries a `release.json` naming its zip for WoW Forever (flavor `forever`) and Midnight (flavor `mainline`), so both find it and keep it updated.

By hand: copy the `LootTracker` folder (the one holding `LootTracker.toc`) into `World of Warcraft\_forever_\Interface\AddOns\` (Forever; `_classic_beta_` for Forever Beta) or `World of Warcraft\_retail_\Interface\AddOns\` (Midnight) and restart the client.

## Credits

The FlareUI style uses [FlareUI](https://github.com/malkkav/FlareUI)'s own art by Malkkav, under its MIT License: its frame border, its filter icon and its settings gear (`LootTracker/Media/FlareUI-Frames.tga`, `FlareUI-Filter.tga`, `FlareUI-Settings.tga`; the license is in `LootTracker/Media/FlareUI-LICENSE.txt`). Its portrait ring (`FlareUI-Ring.tga`) is Blizzard's WoW Forever unit frame art as FlareUI cut it out; World of Warcraft (c) Blizzard Entertainment, Inc.
