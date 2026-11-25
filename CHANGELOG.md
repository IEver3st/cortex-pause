# Changelog

All notable changes to cortex-pause are listed here. Versions follow semantic versioning.

## 1.0.0 - 2026-11-24

First release.

### Added
- A pause menu that replaces GTA's on Escape: Map, Character, Server, Store, Help, Settings and Leave, in two designs (Cortex down one side, Leonida in tabs across the top), mirrored if you like, over a blurred, sharp or dimmed world. `Config.ReplaceNative = false` keeps GTA's menu.
- A full 3D map of Los Santos on P, with buildings, roads and terrain, a 2D view, search, place categories and routes from any place or blip. Other resources add their own places with `addPlace`.
- A Character page with your portrait, ID card, job, gang, licences and money, and a pose picker with Cortex Multicharacter and Cortex Emote Studio. Hide my money keeps cash and bank off every page.
- A Server page with players online, your ID, uptime, duty counts and the server's links.
- One searchable Settings page for GTA's graphics, display, audio, voice chat, camera and controls, with a note on what each setting does and a video memory meter, the Cortex settings from cortex-lib, and a key binding page for every script key on the server, with share-or-take when a key is already used.
- An optional 3D minimap that replaces the radar: tilted, turning with you, with zoom, pull back at speed and lock north up. With Cortex HUD it fills the HUD's radar frame.
- Full controller support.
- Client exports `open`, `openMap`, `close`, `isOpen`, `openSettings`, `closeSettings`, `addPlace` and `removePlace`, and the `cortex-pause:changed` and `cortex-pause:lookChanged` events.
