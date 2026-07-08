local config = require('shared.config')

--- Creates a map blip for a shop
---@param shop { label: string, coords: vector3, blip: { sprite: number, color: number, shortRange: boolean } }
local function createShopBlip(shop)
    local blipId = AddBlipForCoord(shop.coords.x, shop.coords.y, shop.coords.z)
    SetBlipSprite(blipId, shop.blip.sprite)
    SetBlipDisplay(blipId, 4)
    SetBlipColour(blipId, shop.blip.color)
    SetBlipScale(blipId, 0.7)
    SetBlipAsShortRange(blipId, shop.blip.shortRange)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(shop.label)
    EndTextCommandSetBlipName(blipId)
end

--- Creates an ox_target sphere zone for a shop
---@param shop { name: string, label: string, coords: vector3, radius: number, cashType: string, items: table<string, number> }
---@param shopIndex number Index of the shop in the config array
local function createShopTarget(shop, shopIndex)
    exports.ox_target:addSphereZone({
        coords = vec3(shop.coords.x, shop.coords.y, shop.coords.z),
        radius = shop.radius,
        debug = config.Debug,
        options = {
            {
                label = 'Sell Stuff',
                icon = 'fas fa-money-bill',
                distance = 2.5,
                onSelect = function()
                    if config.Debug then
                        print(('[possible-pawnshop] Opening shop %s (index: %d)'):format(shop.label, shopIndex))
                    end

                    TriggerServerEvent('possible-pawnshop:openShopStash', shopIndex)
                end
            }
        }
    })
end

CreateThread(function()
    for i, shop in ipairs(config.shops) do
        createShopBlip(shop)
        createShopTarget(shop, i)
    end
end)
