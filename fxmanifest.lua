fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'GSDMODS/CORTEX'
description 'Cortex Pause: a modern pause screen, 3D city map and settings hub'
version '1.0.0'

shared_scripts {
    'config.lua',
    'locales/en.lua',
}

client_scripts {
    '@cortex-lib/presentation-client.lua',
    'client/data.lua',
    'client/look.lua',
    'client/blur.lua',
    'client/map.lua',
    'client/minimap.lua',
    'client/game.lua',
    'client/keys.lua',
    'client/settings.lua',
    'client/stage.lua',
    'client/main.lua',
}

server_scripts {
    'server/main.lua',
}

ui_page 'web/dist/index.html'

files {
    'web/dist/index.html',
    'web/dist/assets/*',
    'web/dist/map/*',
}

dependency 'cortex-lib'

escrow_ignore {
    'fxmanifest.lua',
    'config.lua',
    'locales/*.lua',
}
