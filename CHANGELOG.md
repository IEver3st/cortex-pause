# Changelog

All notable changes to cortex-pause are listed here. Versions follow semantic versioning.

## 1.11.1 (2027-01-01)

### Fixed
- Closing Pause no longer leaves its page on top of other scripts' menus, which could block mouse clicks while the radar was hidden.

## 1.11.0 (2027-01-01)

### Changed
- The Cfx package declares both Legacy and Enhanced.

### Fixed
- The minimap leaves other menus in control when Pause starts or closes.
- Returning from settings leaves any newly opened menu in control.

## 1.10.0 (2026-12-31)

### Roxwood on the map
Servers running Ambitioneers' Roxwood now get its roads, buildings, coastline and district names on the 2D and 3D pause map and the 3D minimap. GPS routes work between Los Santos and Roxwood in both directions. It turns on by itself while `amb-roxwood` is running. Hills and building heights are approximate, and Roxwood itself is a separate download.

### Added
- `Config.Map.roxwood`: set it to your resource's name if you renamed `amb-roxwood`, `true` to always show the map or `false` to turn it off. You only need to add it if you renamed the resource or want it off.
- `getRouteDistance(x, y)` client export, so other scripts can show the road distance left on add-on maps.

### Fixed
- Admins can now place custom blips on add-on map areas outside San Andreas.

## 1.9.1 (2026-12-29)

### Changed
- A spinning circle now appears on a GTA setting's row while the game applies it, replacing the "Updating graphics" text line.
- Texture, Shader, Particles, Grass Quality and Post FX now show a "Restarts GTA" tag in the Graphics list as well as the side panel, and players are still asked before GTA restarts.
- On the Graphics page, Soft Shadows, Reflection MSAA, MSAA, Grass Quality, Post FX and Tessellation now show their position (such as 2 / 6) and list every option in the side panel; Depth of field is now an on/off switch.
- Split the Settings tabs into "Server scripts" and "GTA" groups and added the G shortcut to jump to the last open tab in each, with no config changes required.

### Fixed
- "Interface size" now resizes the pause menu, settings and map from 80% to 130%, where previously only the number changed.
- The pause menu now uses the "Text size", "Surface opacity" and "Motion" settings too.
- On 4:3 screens, the logo in the Tabbed design no longer sits under the Q key.
- Changing a GTA setting (graphics, display, audio and so on) from the Cortex settings page no longer plays GTA's menu beeps on top of Cortex sounds.
- If GTA refuses a change or doesn't respond, any GTA setting now reverts to its real value with a "Not applied" tag instead of leaving an unconfirmed value on screen.

## 1.9.0 (2026-12-26)

### Added
- Added postal codes to the 2D and 3D pause map with automatic detection for existing postal grids, clickable code labels, postal search, and nearby postal readouts on blips and route distance.

## 1.8.0 (2026-12-26)

### Added
- Added optional Kush Park Drift Island v1.6 terrain, roads, and GPS waypoints to the 2D/3D pause map and 3D minimap when KC_3_KushPark is running, with Config.Map.driftMountain for renamed resources (addon installed separately).
- Graphics now lets you select resolution, screen type, aspect ratio, and refresh rate where GTA allows, apply with Enter, and confirm before automatic rollback.

### Fixed
- Graphics settings now start loading when Settings opens, removing the misleading Quality Settings shortcut that appeared before real options loaded.
- The displayed resolution now updates after arrow changes, resizes, and rollbacks, fixing delayed or stale values.
- Registered script settings now stay inside their assigned categories.

## 1.7.0 (2026-12-23)

### Added
- Search on the 3D map: press `/` or `Ctrl+F`, or click the magnifier, and type a place, category or area. Results sort by best match and then distance, the map moves to the selected result while dimming other markers, and pressing `Enter` sets the route.
- GPS routes now show faintly through buildings on both the 3D map and minimap.
- Distant parts of the tilted 3D map now fade into a light haze.

### Changed
- Roads on the 3D map and minimap are redrawn from the game's own road shapes with even widths, rounded kerbs, an edge line and lane dashes, including on bridges and freeways. Before, roads looked lumpy and uneven.
- Tall towers in the minimap now keep their real shape and stand taller than the buildings around them. Before, tall buildings were cut flat with torn roofs while driving downtown.
- A building covering the player's arrow in the minimap now turns see-through around it.
- Area names in light map styles now use light text with a dark outline so they stay readable over dark towers, and names no longer sit under the key hints.
- The player's arrow now stays clear of the map cursor.
- Long place lists now end on a whole row.
- The map now starts loading while the pause menu is open and appears once its land is ready, so slow loads no longer show roads and markers over open water.
- Marker refreshes now reuse markers that have not changed and look up the player's job only when a custom blip is limited to a job.

### Fixed
- The minimap now goes away as soon as another resource hides the HUD, such as when a helicopter camera opens, instead of staying on top for up to two seconds.
- White cracks no longer show in building walls, and most dark ticks are gone from freeway decks.
- The GPS route no longer breaks up where hilly ground covered it.
- Map files that fail to load are now retried instead of leaving part of the map missing until a restart.
- The map now redraws itself if the graphics card resets instead of staying blank blue until a restart.

### Updating
- Download `v1.7.0` from GitHub, replace the `cortex-pause` folder and restart it. Existing `config.lua`, `data/blips.json` and `data/content.json` files keep working, and there are no new config options.
- If you edited `locales/en.lua`, there is one new string: `area = 'Area'`.
- The ground map file is larger than before (9.5 MB to 11.9 MB), so the first download is slightly bigger.

## 1.6.0 (2026-12-16)

### Fixed
- The free download license now covers FiveM servers you own or administer, including commercial servers. No purchase or subscription is required.

## 1.5.0 (2026-12-12)

### Changed
- The pause map and vehicle minimap now draw lane-width roads from the same street paths at both zoom levels. Divided streets keep straight approaches, and bridges stay on their own layer.

### Fixed
- The minimap tracks camera turns at frame rate while stationary. It skips duplicate idle updates and refreshes the HUD layer when focus returns.
- Map marker refreshes spread work across frames. New waypoints, route clears and map openings still update immediately.
- The 3D buildings toggle now respects `Config.Map.buildings = false` on first use and when resetting map settings. Saved player choices still take priority.
- The minimap stays aligned with the HUD when the game reapplies its layout.
- Character tab: a refused switch no longer shows its reason twice. The reason stays on the character's line and flashes when you press Switch; a second, different reason (like being in a vehicle) still shows below it.

## 1.4.0 (2026-12-09)

### Changed
- Rebuilt the 3D city map from native GTA V collision and LOD world geometry: multi-level highway interchanges, overpasses, ramps, bridges, piers, rail decks, smooth 1m inland canals and waterways, bare-earth elevation, and 21,964 native 3D buildings including 19 skyline landmarks.
- Replaced runtime terrain rasterization with a static binary WebGL ground and heightfield renderer (`ground.bin` and `height.bin`) for smooth pan, zoom, and drag with zero dropped frames.
- Unified 3D and 2D GPS route ribbon rendering with hill densification and clean 2D flat depth ordering so roads, bridges, routes, and buildings stay crisp across both views.
- Reduced idle pause-key loop overhead and updated vehicle and style category icon mappings.

### Fixed
- Fixed the Server tab failing to show with a Svelte `each_key_duplicate` NUI error when `Config.DutyCounts` has duplicate or missing labels, `Config.Links` has duplicate or empty URLs, or `Config.News` has duplicate or empty IDs before server content sync completes.
- Normalized `Config.Links` and `Config.DutyCounts` entries in Lua and hardened list keys across Help, Content Editor, Key Hints, Character, Roster, Map, Blip Creator, and Settings so duplicate config, locale, or runtime entries cannot break rendering.

## 1.3.0 (2026-12-09)

### Changed
- Smooth menu motion and navigation: added GPU-composited gliding selection highlights, interruptible smooth list and tab scrolling, pointer jitter gating while navigating with keyboard, paced keyboard key-repeat, and held controller D-pad repeat in both the pause menu and 3D map.
- Updated 3D city map geometry and blip/category icon glyphs.

### Fixed
- Fixed Escape, P, /cortexpausemenu, /cortexpausemap, and hosted Settings silently failing to open on ESX, ox_core, standalone/vMenu, and custom Qbox/QBCore setups where LocalPlayer.state.isLoggedIn is nil. The logged-in gate now checks explicit isLoggedIn state first, falls back to qbx_core, qb-core, es_extended, or ox_core player state, and allows active standalone players (including while dead).

## 1.2.0 (2026-12-08)

### Added
- Custom sprite ID override support in the admin Blip Manager (Overrides tab): change any matched blip's displayed GTA sprite ID (1-966) via direct input or the 12-sprite quick picker with live coin preview, persisted as newSprite in data/blips.json.

### Fixed
- Fixed Safehouse and related blip names resolving to the wrong icon (e.g. Safehouse matching the Bank icon) and improved GTA sprite-to-icon mapping (including sprite 108 Bank, Subway, Sports Car, Downtown Cab Co., and Biker Clubhouse).
- Prioritized explicitly chosen custom and overridden sprite IDs over keyword matches in blip labels so changing a sprite ID always updates the rendered 3D map and minimap icon.
- Preserved original match sprite IDs when switching location overrides to All of this sprite or clicking sprite-overridden blips, aligned coordinate radius validation to 1-500m, refreshed the 3D map immediately after Blip Manager edits, and prevented numeric input coercion and glyph clipping.

## 1.1.0 (2026-12-07)

### Added
- Six 3D map styles (Auto, Light, Dark, Silver, Atlas, Colour) with one-key cycling (T) and Settings > Map selection, synced to both the 3D map and 3D minimap.
- Custom waypoint and GPS route colour picker (shared accent, 6 presets, or any #rrggbb hex) synced across the 3D map, 3D minimap, turn cards, and native GTA HUD colour 142.
- 3D buildings on/off toggle, map zoom speed (Slow, Normal, Fast), hover blip tooltips with name/area/distance, hideable legend rail (L), and one-key jump to the standard GTA map (G).
- In-game admin Blip Manager (F2 on map or /blipcreator) for creating custom blips (GTA sprites or https:// images, custom colours, scale 0.5x-2.0x, short-range, category, job-only rules) and Existing Blip Overrides (rename, recolor, regroup, rescale, or hide stock/script blips by coordinate radius or sprite ID), persisted to data/blips.json.
- Live in-game admin editor for Server News (Server tab) and Rules & Guides (Help tab), seeded from config.lua and persisted to data/content.json with live broadcast to all players.
- Pause character animations while browsing the menu or map (Tourist map, Tablet, Phone, Clipboard, or Off), pausing automatically when the Character portrait camera is active.

### Changed
- Redesigned Server and Help tabs (in both Cortex and Tabbed layouts) with aligned hero telemetry, full-width duty and link grids, structured news cards, Cortex skewed Help tabs with entry counts, and numbered Rules cards.
- Admin permissions fail closed and check Config.AdminAce (default cortex.pause.admin) or Config.AdminGroups (Qbox/QBCore).

### Fixed
- Script and job GPS routes (SetBlipRoute and StartGpsMultiRoute) now draw and advance cleanly stop to stop on both the 3D map and 3D minimap, including stationary re-routes when reaching a stop.
- Prevented stale async route calculations from overwriting newer waypoints and added periodic blip scanning so newly created script blips appear without reopening the map.

## 1.0.0 (2026-11-24)

First release.

### Added
- A pause menu that replaces GTA's on Escape: Map, Character, Server, Store, Help, Settings and Leave, in two designs (Cortex down one side, Tabbed across the top), mirrored if you like, over a blurred, sharp or dimmed world. `Config.ReplaceNative = false` keeps GTA's menu.
- A full 3D map of Los Santos on P, with buildings, roads and terrain, a 2D view, search, place categories and routes from any place or blip. Other resources add their own places with `addPlace`.
- A Character page with your portrait, ID card, job, gang, licences and money, and a pose picker with Cortex Multicharacter and Cortex Emote Studio. Hide my money keeps cash and bank off every page.
- A Server page with players online, your ID, uptime, duty counts and the server's links.
- One searchable Settings page for GTA's graphics, display, audio, voice chat, camera and controls, with a note on what each setting does and a video memory meter, the Cortex settings from cortex-lib, and a key binding page for every script key on the server, with share-or-take when a key is already used.
- An optional 3D minimap that replaces the radar: tilted, turning with you, with zoom, pull back at speed and lock north up. With Cortex HUD it fills the HUD's radar frame.
- Full controller support.
- Client exports `open`, `openMap`, `close`, `isOpen`, `openSettings`, `closeSettings`, `addPlace` and `removePlace`, and the `cortex-pause:changed` and `cortex-pause:lookChanged` events.
