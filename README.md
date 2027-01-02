# Cortex Pause

[![Cortex Pause](https://raw.githubusercontent.com/IEver3st/gsd-tebex-media/main/heroes/pause.jpg)](https://gsdmods.com/scripts/cortex-pause?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11)

**[GitHub releases](https://github.com/IEver3st/cortex-pause/releases/latest)** · [Product Page](https://gsdmods.com/scripts/cortex-pause?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [All Cortex Scripts](https://gsdmods.com/scripts?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [Docs](https://gsdmods.com/docs?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [Discord](https://discord.com/invite/gsdmods)

> The [Cortex Pause Free Use License](LICENSE) allows use on servers you own or administer, including commercial servers. Share the official link instead of redistributing files.
>
> **Free direct download, no Tebex checkout or Asset Escrow required.** Download the ready-to-drop `cortex-pause` zip from [GitHub Releases](https://github.com/IEver3st/cortex-pause/releases/latest) and extract `cortex-pause` into your FiveM `resources/` folder.

Version 1.11.1

A pause screen and native-geometry 3D city map built for roleplay servers. Escape opens a menu with your character, live server status, news, rules, guides, and settings over the world behind you; P opens a full 3D map of Los Santos with multi-level highways, bridges, 3D landmarks, 6 styles, custom waypoint colours, hover labels, an in-game admin Blip Manager, and full player and script job GPS routing. Out of the menu, an optional 3D minimap replaces the GTA radar.

In Cfx Portal, open Granted Assets and download the build that matches your server. Both GTA V Legacy and Enhanced use the same configuration. If another menu ignores clicks when Pause starts, replace the full resource, run `refresh` and `ensure cortex-pause`, then try that menu before and after opening Pause.

## Requirements

- `cortex-lib` 4.1.0 or newer

Optional, picked up when they are started:

- Qbox (`qbx_core`): duty counts on the Server page, admin group checks, job-only blips, and job, gang, licences, and money on the Character page (QBCore job and permission checks are also supported for admin tools and job-only blips).
- `cortex-hud`: the pause menu hides the HUD while it is open, and the 3D minimap sits in the HUD's radar frame. The 3D minimap needs the Cortex HUD update after 3.0.0; with Cortex HUD 3.0.0 the HUD's own radar stays and everything else works.
- `cortex-multicharacter` and `cortex-emotemenu`: the pose picker on the Character page.

## Install

1. Download the release zip and place the `cortex-pause` folder in your `resources/` directory. Do not rename the folder. (If you installed the optional Cfx.re portal mirror, keep its `.fxap` file inside the folder.)
2. In `server.cfg`, start it after `cortex-lib`, and after `cortex-hud` if you run it:

```cfg
ensure cortex-lib
ensure cortex-hud
ensure cortex-pause
```

3. Optional: grant admin access to the in-game Blip Manager (`F2` / `/blipcreator`) and live News, Rules, and Guides editors via ACE permission or framework group:

```cfg
add_ace group.admin cortex.pause.admin allow
```

There is no database and nothing to import. Custom blips, overrides, and live content save to `data/blips.json` and `data/content.json`. The server name on the menu comes from `sv_projectName` (or `sv_hostname`).

## Configure

Everything a server owner changes is in `config.lua`. Text is in `locales/en.lua`.

| Setting | What it does |
|---|---|
| `Config.ReplaceNative` | `true` opens Cortex Pause on the GTA pause keys. `false` leaves GTA's pause menu alone; the commands and exports still open Cortex Pause. |
| `Config.Brand` | The mark on the menu: an `image` (https URL), or a `monogram` of up to 3 letters, plus a `name` and `color`. |
| `Config.Menu` | Which pages the menu lists and in what order: `map`, `character`, `server`, `store`, `help`, `settings`, `leave`. |
| `Config.Look` | Defaults for each player: `design` (`cortex` or `tabbed`), `lockDesign`, `mirror`, `backdrop` (`blurred`, `sharp` or `dimmed`), `hideMoney`, `openOn` (`menu` or `map`), and `anim` (`off`, `map`, `tablet`, `phone`, `clipboard`). |
| `Config.AdminAce`, `Config.AdminGroups` | Permission gate for the in-game Blip Manager and live News, Rules, and Guides editors. Fails closed by default (`cortex.pause.admin`, `{ 'admin', 'god' }`). |
| `Config.Map` | Default map preferences: `style` (`auto`, `light`, `dark`, `silver`, `atlas`, `colour`), `waypointColor` (`accent`, preset name, or `#rrggbb`), `buildings` (`true`/`false`), and `zoomSpeed` (`slow`, `normal`, `fast`). |
| `Config.Map.driftMountain` | Optional Drift Mountain map layer for the full map and 3D minimap, supporting [Kush Park Drift Island v1.6](https://forum.cfx.re/t/release-map-free-kush-park-drift-island/4910369) (installed separately). Default `KC_3_KushPark` shows the layer only while that resource runs. If renamed, set the string to the exact new resource name. Use `true` to force visibility or `false` to disable. |
| `Config.Map.roxwood` | Optional Roxwood map layer for the full map, 3D minimap and GPS, for servers running Ambitioneers' Roxwood (installed separately). Default `amb-roxwood` shows the layer only while that resource runs. If renamed, set the string to the exact new resource name. Use `true` to force visibility or `false` to disable. Hills and building heights are approximate. |
| `Config.Art` | Background art behind the menu: one https URL, or a table with a `default` and one per page (`{ default = '...', map = '...' }`). `nil` shows the world behind the menu. |
| `Config.StoreUrl`, `Config.Links` | The Store page and the links on the Server page. They open in the player's browser. |
| `Config.DutyCounts` | The counts on the Server page, by duty type (`leo`, `ems`) or by job name. |
| `Config.News`, `Config.Rules`, `Config.Help` | Seed entries for Server News, Rules, and Guides. Once edited live in game, saved entries persist in `data/content.json`. |
| `Config.Categories` | The place categories on the map, with the blip sprites that fall in each. |
| `Config.Minimap` | The 3D minimap: `enabled`, `default` (on for new players), `fps`, and the zoom on foot, driving, and at speed. |
| `Config.Music`, `Config.MuffleScene`, `Config.BlurScale` | Pause music, the audio scene that muffles the world, and how strong the blur is. |

## Postals

Cortex Pause does not bundle a postal grid. With `Config.Postals = 'auto'` in `config.lua`, it uses optional local `data/postals.json` first (`[]` by default), then any running resource declaring `postal_file` such as `nearest-postal` (including renamed copies and its selected OCRP, new, or old grid), and otherwise a single unambiguous client-listed postal JSON. Grids are never mixed.

Set an explicit source or disable postals with `false`.

```lua
Config.Postals = { resource = 'my-hud', file = 'data/grid.json' }
Config.Postals = { resource = 'my-hud', export = 'getPostals' }
Config.Postals = { points = { ['0042'] = vec2(123.0, -456.0) } }
Config.Postals = false
```

Explicit files must be client-listed, and client exports must return the full grid. JSON files accept an array with `code`, `x`, and `y`, or code-keyed coordinates including nested `coords` or `position`. Quote codes with leading zeros. A compass-only nearest-code export or texture still needs a matching coordinate list. Restart `cortex-pause` after edits.

Players press `P` to open the 2D or 3D full map and zoom in for more codes. Clicking a postal label sets GPS, while `/` or `Ctrl+F` followed by a code and `Enter` sets a waypoint. Hovered or selected blips and route distance show the nearby postal. Nothing appears on the standard GTA map or HUD.

## For players

- **Escape** opens the menu, **P** opens the 3D map. `Settings > Pause menu > Pause key opens` can send Escape straight to the map too.
- **3D Map**: drag to pan, scroll to zoom, and hover any blip for its name, area and distance. Filter by category, press **/** or **Ctrl+F** to search places, categories and areas, and click or press **Enter** to set a route.
  - **T** cycles between all 6 map styles (`Auto`, `Light`, `Dark`, `Silver`, `Atlas`, `Colour`).
  - **L** toggles the legend rail.
  - **V** switches between 3D and 2D view.
  - **G** opens the standard GTA map.
  - **F2** (or `/blipcreator`) opens the admin Blip Manager for authorized staff.
- **Script & Job GPS Routes**: reads player waypoints alongside script blip routes (`SetBlipRoute`) and multi-routes so bus, delivery, and job scripts route stop to stop on both the 3D map and 3D minimap.
- **Character**: your portrait, ID card details, job, gang, licences, money, and pose picker. `Settings > Pause menu > Hide my money` keeps cash and bank off every page for streamers. Choose a pause animation (`Tourist map`, `Tablet`, `Phone`, `Clipboard`, or `Off`) under `Settings > Pause menu`.
- **Server**: players online, your ID, uptime, department duty counts, links, and live Server News (with an in-game `Edit` button for admins).
- **Help**: Guides and Rules tabs (both editable live in game for admins).
- **Settings**: one searchable hub for Map settings (style, waypoint colour swatches and custom `#rrggbb`, 3D buildings, zoom speed, 3D minimap), GTA's own settings (graphics, display, audio, voice chat, camera, controls) with plain notes and a video memory meter, Cortex script settings from `cortex-lib`, and a visual keyboard for rebinding server keys with share-or-take conflict prompts. Settings tabs are grouped under "Server scripts" and "GTA", and pressing G jumps to the last tab you had open in the other group unless you're searching.
- Full controller support everywhere: d-pad moves, A selects, B goes back, bumpers switch tabs.

## For admins

- **Blip Manager (`F2` on map or `/blipcreator`)**:
  - **Custom Blips**: place blips at the map crosshair or your current coordinates, pick a GTA sprite or a custom `https://` image, choose colour swatches or `#rrggbb`, adjust scale (`0.5x` to `2.0x`), toggle short-range, assign a legend category, and restrict visibility by job.
  - **Existing Blip Overrides**: rename, replace GTA sprite ID or custom image URL, recolor, regroup, rescale, or hide any stock or script GTA blip by coordinate radius or sprite ID.
  - Changes save to `data/blips.json` and broadcast immediately to all connected players.
- **Live News, Rules & Guides**: click `Edit` on the Server or Help tab to add, edit, reorder, or remove entries. Changes save to `data/content.json` and update live for everyone.

## For developers

Client exports:

| Export | What it does |
|---|---|
| `open()` | Opens the menu. |
| `openMap()` | Opens the map. |
| `close()` | Closes whatever is open. |
| `isOpen()` | `true` while the menu or map is open. |
| `openSettings()` / `closeSettings()` | Opens or closes the Settings page directly. |
| `addPlace({ id, label, x, y, category, sprite, color })` | Adds a place to the map's search and categories. `color` is `#rrggbb`. Returns `true`, or `false, reason`. |
| `getRouteDistance(x, y)` | Metres left by road to a point when the trip uses an add-on map, such as Roxwood. Returns `false` when GTA's own GPS covers the trip and `nil` while the route is being worked out. |
| `removePlace(id)` | Removes a place your resource added. Stopping your resource removes them all. |

Client events: `cortex-pause:changed` (`mode`) fires when the menu opens, closes, or changes page, and `cortex-pause:lookChanged` (`key, value`) when a player changes a pause setting. `LocalPlayer.state.cortexPauseOpen` is `true` while it is open.

Commands: `/cortexpausemenu`, `/cortexpausemap`, and `/blipcreator` (admin-only).

## Troubleshooting

- GTA's own pause menu still opens: check `Config.ReplaceNative` is `true`, and that no other resource replaces the pause menu.
- Admin Edit or Blip Manager does not show: grant `add_ace group.admin cortex.pause.admin allow` (matching `Config.AdminAce`) or verify your framework permission matches `Config.AdminGroups`.
- No 3D minimap with Cortex HUD: update Cortex HUD past 3.0.0. Until then the HUD's radar stays.
- Portal mirror entitlement error (`You lack the required entitlement`): make sure your server license key belongs to the Cfx.re account that claimed the package, or use the free direct GitHub release.

Third-party notices are in `docs/THIRD-PARTY-NOTICES.md`. Not approved, sponsored, or endorsed by Rockstar Games.

## More from Cortex

Cortex Pause is free and stays free. All Cortex scripts share one free library ([`cortex-lib`](https://github.com/IEver3st/cortex-lib)) and one consistent UI, with native cross-script integrations and zero conflicts.

### Flagship Paid Suites & Scripts

| Police & Tactical | Economy & World | Core UI & Vehicles |
| --- | --- | --- |
| [**Cortex MDT**](https://gsdmods.com/scripts/cortex-mdt?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Full police MDT + Dispatch included free | [**Cortex Banking**](https://gsdmods.com/scripts/cortex-banking?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): 4 banks, rebuilt 3D ATMs, cards, credit scores & loans | [**Cortex HUD**](https://gsdmods.com/scripts/cortex-hud?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): HUD Studio with three built-in layouts |
| [**Cortex PolCam**](https://gsdmods.com/scripts/cortex-polcam?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): FLIR helicopter camera with tracking & ground link | [**Cortex Vending**](https://gsdmods.com/scripts/cortex-vending?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Player-owned vending machines with 105 3D products | [**Cortex Handling**](https://gsdmods.com/scripts/cortex-handling?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Live in-game vehicle handling editor & exporter |
| [**Cortex Dispatch**](https://gsdmods.com/scripts/cortex-dispatch?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Live alerts, unit routing & panic calls | [**Cortex Caseboard**](https://gsdmods.com/scripts/cortex-caseboard?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Detective corkboards with red strings & 18 card types | [**Cortex Multicharacter**](https://gsdmods.com/scripts/cortex-multicharacter?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Character roster, dossier & ID registration |
| [**Cortex Radar**](https://gsdmods.com/scripts/cortex-radar?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Handheld 3D police radar gun | [**Cortex Whiteboard**](https://gsdmods.com/scripts/cortex-whiteboard?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): 28 drawable boards with city maps & physics | [**Cortex Rewind**](https://gsdmods.com/scripts/cortex-rewind?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Forza-style vehicle rewind in FiveM |
| [**Cortex Arges**](https://gsdmods.com/scripts/cortex-arges?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [**Radio**](https://gsdmods.com/scripts/cortex-radio?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [**SceneKit**](https://gsdmods.com/scripts/cortex-scenekit?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) | [**Cortex Computer**](https://gsdmods.com/scripts/cortex-computer?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): In-world playable computers & monitors | [**Cortex Chat**](https://gsdmods.com/scripts/cortex-chat?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [**Spawn**](https://gsdmods.com/scripts/cortex-spawn?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) · [**Emote Studio**](https://gsdmods.com/scripts/cortex-emote-studio?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11) |

### Save with Bundles (One-Time or All-Access)

- [**Cortex Complete**](https://gsdmods.com/scripts/cortex-complete?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): One-time lifetime bundle, no subscription.
- [**Cortex LEO Kit**](https://gsdmods.com/scripts/cortex-leo-kit?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Complete unified police stack (`MDT`, `Dispatch`, `PolCam`, `Radar`, `ALPR`, `Arges`, `Radio`, `SceneKit`, `Caseboard`, `Whiteboard`, `Flashlight`, `Binoculars`).
- [**Cortex Interface Kit**](https://gsdmods.com/scripts/cortex-interface-kit?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Complete core UI stack (`HUD`, `Chat`, `Spawn`, `Multicharacter`, `Loading Screen`).
- [**Cortex All-Access**](https://gsdmods.com/scripts/cortex-all-access?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause-1-11): Every current paid script + every future release on day one.

### All Free Cortex Scripts on GitHub

[`cortex-pause`](https://github.com/IEver3st/cortex-pause) · [`cortex-alpr`](https://github.com/IEver3st/cortex-alpr) · [`cortex-newspaper`](https://github.com/IEver3st/cortex-newspaper) · [`cortex-gunsmith`](https://github.com/IEver3st/cortex-gunsmith) · [`cortex-echo`](https://github.com/IEver3st/cortex-echo) · [`cortex-drone`](https://github.com/IEver3st/cortex-drone) · [`cortex-droneraces`](https://github.com/IEver3st/cortex-droneraces) · [`cortex-thrusters`](https://github.com/IEver3st/cortex-thrusters) · [`cortex-megaphone`](https://github.com/IEver3st/cortex-megaphone) · [`cortex-minigames`](https://github.com/IEver3st/cortex-minigames) · [`cortex-admin`](https://github.com/IEver3st/cortex-admin-releases) · [`cortex-atmrobbery`](https://github.com/IEver3st/cortex-atmrobbery) · [`cortex-vendrobbery`](https://github.com/IEver3st/cortex-vendrobbery) · [`cortex-lib`](https://github.com/IEver3st/cortex-lib)
