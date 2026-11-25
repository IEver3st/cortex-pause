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

Config.Help = {
    { title = 'Getting started', body = 'Press Z to look at your HUD. F1 opens the radial menu and Tab your inventory.' },
    { title = 'Rules', body = 'Respect other players. No random deathmatch. Stay in character.' },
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
    { id = 'vehicles', label = 'Vehicles', icon = 'car', icons = { 'car', 'wrench', 'fuel', 'truck', 'plane', 'heli', 'anchor', 'train' },
        sprites = { 50, 72, 100, 357, 361, 402, 446, 524, 569 } },
    { id = 'weapons', label = 'Weapons', icon = 'gun', icons = { 'gun', 'target' }, sprites = { 110, 313, 566 } },
    { id = 'style', label = 'Style', icon = 'shirt', icons = { 'shirt', 'mask', 'scissors', 'drop' }, sprites = { 71, 73, 75, 362 } },
    { id = 'food', label = 'Food and drink', icon = 'food', icons = { 'food', 'glass' }, sprites = { 93 } },
    { id = 'leisure', label = 'Leisure', icon = 'star', icons = { 'gym', 'film', 'music', 'dice', 'flag', 'leaf', 'star' } },
    { id = 'work', label = 'Work', icon = 'job', icons = { 'job', 'box', 'office' }, sprites = { 473, 475, 477, 478 } },
}

Config.Minimap = {
    enabled = true,
    default = true,
    fps = 90,
    zoomOnFoot = 17.2,
    zoomDriving = 17.0,
    zoomFast = 16.3,
}
