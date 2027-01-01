Config = {}

Config.ReplaceNative = true

Config.Brand = {
    image = nil,
    monogram = 'CX',
    name = nil,
    color = nil,
}

Config.Menu = { 'map', 'character', 'server', 'store', 'help', 'settings', 'leave' }

Config.Look = {
    design = 'cortex',
    lockDesign = false,
    mirror = false,
    backdrop = 'blurred',
    hideMoney = false,
    openOn = 'menu',
    anim = 'map',
}

Config.AdminAce = 'cortex.pause.admin'

Config.AdminGroups = { 'admin', 'god' }

Config.Postals = 'auto'

Config.Map = {
    driftMountain = 'KC_3_KushPark',
    roxwood = 'amb-roxwood',
    style = 'auto',
    waypointColor = 'accent',
    buildings = true,
    zoomSpeed = 'normal',
}

Config.Art = nil

Config.PoseSuggestions = { 'phone', 'coffee', 'lean3', 'crossarms', 'guard' }

Config.StoreUrl = 'https://gsdmods.com'

Config.Links = {
    { label = 'Discord', url = 'https://discord.gg/' },
    { label = 'Website', url = 'https://gsdmods.com' },
}

Config.DutyCounts = {
    { label = 'Police', type = 'leo' },
    { label = 'EMS', type = 'ems' },
    { label = 'Mechanics', job = 'mechanic' },
}

Config.News = {
    { id = 'welcome', tag = 'Update', date = 'Today', title = 'Welcome to the city', body = 'Press Escape to browse your character, server status, guides, and settings. Press P for the full 3D city map.' },
}

Config.Rules = {
    { id = 'respect', title = 'Respect other players', body = 'Keep roleplay constructive. Harassment, slurs, and out-of-character toxicity are not allowed.' },
    { id = 'rdm', title = 'No RDM or VDM', body = 'Do not attack or run over players without clear roleplay initiation and reason.' },
    { id = 'ic', title = 'Stay in character', body = 'Keep OOC chatter out of voice. Use /report or open a Discord ticket if something goes wrong.' },
}

Config.Help = {
    { title = 'Getting started', body = 'Press Z to look at your HUD. F1 opens the radial menu and Tab your inventory.' },
    { title = 'Map shortcuts', body = 'Press T on the map to switch styles, L to hide the legend, V for 2D/3D view, and G for the standard GTA map.' },
    { title = 'Report a problem', body = 'Use /report in chat, or open a ticket on our Discord.' },
}

Config.Music = true

Config.MuffleScene = 'PAUSE_MENU_SCENE'

Config.BlurScale = 8.0

Config.Categories = {
    { id = 'personal', label = 'Personal', icon = 'nav', icons = { 'house', 'person', 'waypoint' }, sprites = { 40, 350, 374, 375, 492 } },
    { id = 'emergency', label = 'Emergency', icon = 'police', icons = { 'police', 'medical', 'fire' }, sprites = { 60, 61, 526 } },
    { id = 'money', label = 'Money', icon = 'money', icons = { 'bank', 'money' }, sprites = { 108, 207, 500, 272 } },
    { id = 'shops', label = 'Shops', icon = 'cart', icons = { 'cart', 'pill' }, sprites = { 52, 59 } },
    { id = 'vehicles', label = 'Vehicles', icon = 'car', icons = { 'car', 'garage', 'spraycan', 'wrench', 'fuel', 'truck', 'bike', 'plane', 'heli', 'anchor', 'train' },
        sprites = { 50, 72, 100, 357, 361, 402, 446, 524, 569 } },
    { id = 'weapons', label = 'Weapons', icon = 'gun', icons = { 'gun', 'target' }, sprites = { 110, 313, 566 } },
    { id = 'style', label = 'Style', icon = 'shirt', icons = { 'shirt', 'mask', 'scissors', 'tattoo', 'drop' }, sprites = { 71, 73, 75, 362 } },
    { id = 'food', label = 'Food and drink', icon = 'food', icons = { 'food', 'glass' }, sprites = { 93 } },
    { id = 'leisure', label = 'Leisure', icon = 'star', icons = { 'gym', 'film', 'music', 'dice', 'flag', 'leaf', 'star' } },
    { id = 'work', label = 'Work', icon = 'job', icons = { 'job', 'box', 'office' }, sprites = { 473, 475, 477, 478 } },
}

Config.Minimap = {
    enabled = true,
    default = true,
    fps = 240,
    zoomOnFoot = 17.2,
    zoomDriving = 17.0,
    zoomFast = 16.3,
}
