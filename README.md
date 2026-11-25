# Cortex Pause

[![Cortex Pause](https://raw.githubusercontent.com/IEver3st/gsd-tebex-media/main/heroes/pause.jpg)](https://gsdmods.com/scripts/cortex-pause?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause)

**[Download Latest Release (v1.0.0)](https://github.com/IEver3st/cortex-pause/releases/latest)** · [Product Page](https://gsdmods.com/scripts/cortex-pause?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [All 36 Cortex Scripts](https://gsdmods.com/scripts?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [Docs](https://gsdmods.com/docs?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [Discord](https://discord.com/invite/gsdmods)

> **Free direct download — no Tebex checkout or Asset Escrow required.** Download the ready-to-drop `cortex-pause-1.0.0.zip` from [GitHub Releases](https://github.com/IEver3st/cortex-pause/releases/latest) and extract `cortex-pause` into your FiveM `resources/` folder.

Version 1.0.0

A pause screen built for roleplay servers. Escape opens a menu with your character, the server and your settings; P opens a full 3D map of Los Santos with search, categories and routes. Out of the menu, an optional 3D minimap replaces the GTA radar.

## Requirements

- `cortex-lib` 4.1.0 or newer

Optional, picked up when they are started:

- Qbox (`qbx_core`): duty counts on the Server page, and the job, gang, licences and money on the Character page.
- `cortex-hud`: the pause menu hides the HUD while it is open, and the 3D minimap sits in the HUD's radar frame. The 3D minimap needs the Cortex HUD update after 3.0.0; with Cortex HUD 3.0.0 the HUD's own radar stays and everything else works.
- `cortex-multicharacter` and `cortex-emotemenu`: the pose picker on the Character page.

## Install

1. Put the `cortex-pause` folder in your resources. Do not rename it, and do not delete or move the `.fxap` file inside it.
2. In `server.cfg`, start it after cortex-lib, and after cortex-hud if you run it:

```
ensure cortex-lib
ensure cortex-hud
ensure cortex-pause
```

There is no database and nothing to import. The server name on the menu comes from `sv_projectName` (or `sv_hostname`).

## Configure

Everything a server owner changes is in `config.lua`, which is left readable. Text is in `locales/en.lua`.

| Setting | What it does |
|---|---|
| `Config.ReplaceNative` | `true` opens Cortex Pause on the GTA pause keys. `false` leaves GTA's pause menu alone; the commands and exports still open Cortex Pause. |
| `Config.Brand` | The mark on the menu: an `image` (https URL), or a `monogram` of up to 3 letters, plus a `name` and `color`. |
| `Config.Menu` | Which pages the menu lists and in what order: `map`, `character`, `server`, `store`, `help`, `settings`, `leave`. |
| `Config.Look` | Defaults for each player: `design` (`cortex` or `leonida`), `mirror`, `backdrop` (`blurred`, `sharp` or `dimmed`), `hideMoney`, and `openOn` (`menu` or `map`). `lockDesign = true` stops players changing the design. |
| `Config.Art` | Background art behind the menu: one https URL, or a table with a `default` and one per page (`{ default = '...', map = '...' }`). `nil` shows the world behind the menu. |
| `Config.StoreUrl`, `Config.Links` | The Store page and the links on the Server page. They open in the player's browser. |
| `Config.DutyCounts` | The counts on the Server page, by duty type (`leo`, `ems`) or by job name. |
| `Config.Help` | The cards on the Help page. |
| `Config.Categories` | The place categories on the map, with the blip sprites that fall in each. |
| `Config.Minimap` | The 3D minimap: `enabled`, `default` (on for new players), `fps`, and the zoom on foot, driving and at speed. |
| `Config.Music`, `Config.MuffleScene`, `Config.BlurScale` | Pause music, the audio scene that muffles the world, and how strong the blur is. |

## For players

- **Escape** opens the menu, **P** opens the map. Settings > Pause menu > Pause key opens can send Escape straight to the map too.
- **Map**: drag to pan, scroll to zoom, switch between the 3D and 2D view, search places, filter by category and set a route from any place or blip.
- **Character**: your portrait, ID card details, job, gang, licences and money. Settings > Pause menu > Hide my money keeps cash and bank off every page, for streamers.
- **Server**: players online, your ID, uptime, who is on duty, and the server's links.
- **Settings**: one searchable list of GTA's own settings (graphics, display, audio, voice chat, camera, controls) with a plain note on what each does, the Cortex settings from cortex-lib, and every key binding the server's scripts use. Pick an action and press a key to rebind it; when the key is already taken you choose to share it or take it.
- **3D minimap**: Settings > 3D minimap turns it on or off, with zoom, pull back at speed and lock north up.
- A controller works everywhere: the d-pad moves, A selects, B goes back, the bumpers switch tabs.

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
| `removePlace(id)` | Removes a place your resource added. Stopping your resource removes them all. |

Client events: `cortex-pause:changed` (`mode`) fires when the menu opens, closes or changes page, and `cortex-pause:lookChanged` (`key, value`) when a player changes a pause setting. `LocalPlayer.state.cortexPauseOpen` is `true` while it is open.

Commands: `/cortexpausemenu` and `/cortexpausemap` open the menu and the map.

## Troubleshooting

- `You lack the required entitlement`: the server's license key is not owned by the Cfx.re account that bought the script.
- `Failed to verify protected resource`: files were damaged in transfer. Upload again in binary mode, or download a fresh copy from your Cfx.re portal.
- GTA's own pause menu still opens: check `Config.ReplaceNative` is `true`, and that no other resource replaces the pause menu.
- No 3D minimap with Cortex HUD: update Cortex HUD past 3.0.0. Until then the HUD's radar stays.

Third-party notices are in `docs/THIRD-PARTY-NOTICES.md`. Not approved, sponsored, or endorsed by Rockstar Games.

## More from Cortex

Cortex Pause is free and stays free. All 36 Cortex scripts share one free library ([`cortex-lib`](https://github.com/IEver3st/cortex-lib)) and one consistent UI, with native cross-script integrations and zero conflicts.

### Flagship Paid Suites & Scripts

| Police & Tactical | Economy & World | Core UI & Vehicles |
| --- | --- | --- |
| [**Cortex MDT**](https://gsdmods.com/scripts/cortex-mdt?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Full police MDT + Dispatch included free | [**Cortex Banking**](https://gsdmods.com/scripts/cortex-banking?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): 4 banks, rebuilt 3D ATMs, cards, credit scores & loans | [**Cortex HUD**](https://gsdmods.com/scripts/cortex-hud?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): HUD Studio with Cortex, Lore Friendly & VI layouts |
| [**Cortex PolCam**](https://gsdmods.com/scripts/cortex-polcam?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): FLIR helicopter camera with tracking & ground link | [**Cortex Vending**](https://gsdmods.com/scripts/cortex-vending?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Player-owned vending machines with 105 3D products | [**Cortex Handling**](https://gsdmods.com/scripts/cortex-handling?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Live in-game vehicle handling editor & exporter |
| [**Cortex Dispatch**](https://gsdmods.com/scripts/cortex-dispatch?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Live alerts, unit routing & panic calls | [**Cortex Caseboard**](https://gsdmods.com/scripts/cortex-caseboard?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Detective corkboards with red strings & 18 card types | [**Cortex Multicharacter**](https://gsdmods.com/scripts/cortex-multicharacter?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Character roster, dossier & ID registration |
| [**Cortex Radar**](https://gsdmods.com/scripts/cortex-radar?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Handheld 3D police radar gun | [**Cortex Whiteboard**](https://gsdmods.com/scripts/cortex-whiteboard?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): 28 drawable boards with city maps & physics | [**Cortex Rewind**](https://gsdmods.com/scripts/cortex-rewind?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): Forza-style vehicle rewind in FiveM |
| [**Cortex Arges**](https://gsdmods.com/scripts/cortex-arges?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [**Radio**](https://gsdmods.com/scripts/cortex-radio?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [**SceneKit**](https://gsdmods.com/scripts/cortex-scenekit?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) | [**Cortex Computer**](https://gsdmods.com/scripts/cortex-computer?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause): In-world playable computers & monitors | [**Cortex Chat**](https://gsdmods.com/scripts/cortex-chat?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [**Spawn**](https://gsdmods.com/scripts/cortex-spawn?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) · [**Emote Studio**](https://gsdmods.com/scripts/cortex-emote-studio?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) |

### Save with Bundles (One-Time or All-Access)

- [**Cortex Complete**](https://gsdmods.com/scripts/cortex-complete?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) — One-time lifetime bundle, no subscription.
- [**Cortex LEO Kit**](https://gsdmods.com/scripts/cortex-leo-kit?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) — Complete unified police stack (`MDT`, `Dispatch`, `PolCam`, `Radar`, `ALPR`, `Arges`, `Radio`, `SceneKit`, `Caseboard`, `Whiteboard`, `Flashlight`, `Binoculars`).
- [**Cortex Interface Kit**](https://gsdmods.com/scripts/cortex-interface-kit?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) — Complete core UI stack (`HUD`, `Chat`, `Spawn`, `Multicharacter`, `Loading Screen`).
- [**Cortex All-Access**](https://gsdmods.com/scripts/cortex-all-access?utm_source=github&utm_medium=readme&utm_campaign=cortex-pause) — Every current paid script + every future release on day one.

### All Free Cortex Scripts on GitHub

[`cortex-pause`](https://github.com/IEver3st/cortex-pause) · [`cortex-alpr`](https://github.com/IEver3st/cortex-alpr) · [`cortex-newspaper`](https://github.com/IEver3st/cortex-newspaper) · [`cortex-gunsmith`](https://github.com/IEver3st/cortex-gunsmith) · [`cortex-echo`](https://github.com/IEver3st/cortex-echo) · [`cortex-drone`](https://github.com/IEver3st/cortex-drone) · [`cortex-droneraces`](https://github.com/IEver3st/cortex-droneraces) · [`cortex-thrusters`](https://github.com/IEver3st/cortex-thrusters) · [`cortex-megaphone`](https://github.com/IEver3st/cortex-megaphone) · [`cortex-minigames`](https://github.com/IEver3st/cortex-minigames) · [`cortex-admin`](https://github.com/IEver3st/cortex-admin-releases) · [`cortex-atmrobbery`](https://github.com/IEver3st/cortex-atmrobbery) · [`cortex-vendrobbery`](https://github.com/IEver3st/cortex-vendrobbery) · [`cortex-lib`](https://github.com/IEver3st/cortex-lib)
