fx_version 'cerulean'
game 'gta5'

author 'Possible'
description 'Possible Pawnshop allows players to sell items through an ox_inventory sale stash. Sale stash logic originally from Renewed-Lib.'
version '1.0.0'

client_scripts {
    'client/*'
}

shared_scripts {
    'shared/*',
    '@ox_lib/init.lua'
}

server_scripts {
server_script 'shop_utils.lua'
    'server/*'
}

lua54 'yes'
use_experimental_fxv2_oal 'yes'
