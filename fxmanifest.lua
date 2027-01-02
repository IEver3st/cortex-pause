fx_version 'cerulean'
game 'gta5'
game 'gta5enhanced'
lua54 'yes'

author 'GSDMODS/CORTEX'
description 'Cortex Pause: a modern pause screen, 3D city map and settings hub'
version '1.11.1'

shared_scripts {
    'config.lua',
    'locales/en.lua',
}

client_scripts {
    '@cortex-lib/presentation-client.lua',
    'client/data.lua',
    'client/look.lua',
    'client/blur.lua',
    'client/blips_manager.lua',
    'client/anim.lua',
    'client/postals.lua',
    'client/map.lua',
    'client/minimap.lua',
    'client/game.lua',
    'client/keys.lua',
    'client/settings.lua',
    'client/stage.lua',
    'client/main.lua',
}

server_scripts {
    'server/admin.lua',
    'server/blips.lua',
    'server/content.lua',
    'server/main.lua',
}

ui_page 'web/dist/index.html'

files {
    'data/postals.json',
    'web/dist/index.html',
    'web/dist/assets/*',
    'web/dist/map/*',
    'audio/*.rel',
}

data_file 'AUDIO_SOUNDDATA' 'audio/cortex_pause_sounds.dat'

dependency 'cortex-lib'

escrow_ignore {
    'fxmanifest.lua',
    'config.lua',
    'locales/*.lua',
    'data/*.json',
}
