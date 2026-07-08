-- Sale stash logic originally from Renewed-Lib (https://github.com/Renewed-Scripts/Renewed-Lib)
-- Credit to the Renewed team for the original CreateSaleStash export

local config = require('shared.config')
local ox_inventory = exports.ox_inventory

---@type table<string, number> Tracks slot count per stash ID
local inventories = {}
---@type table<string, number> Maps stash ID to the player source that has it open
local openedBy = {}
---@type table<string, table<string, number>> Maps stash ID to sellable items and prices
local shops = {}
---@type table<string, string> Maps stash ID to the currency item name
local cashTypes = {}

--- Adds an item to the second slot after a short delay to avoid race conditions
---@param id string The stash inventory ID
---@param price number The cash amount to add
---@param payload table The swapItems hook payload
local function addItemToSecondSlot(id, price, payload)
    SetTimeout(50, function()
        local cashType = cashTypes[id] or 'money'
        local addMoney = ox_inventory:AddItem(id, cashType, price, nil, 1)

        if addMoney then
            ox_inventory:RemoveItem(payload.fromInventory, payload.fromSlot.name, payload.count, payload.fromSlot.metadata, payload.fromSlot.slot)
            ox_inventory:AddItem(id, payload.fromSlot.name, payload.count, payload.fromSlot.metadata, 2)

            inventories[id] += 1
            ox_inventory:SetSlotCount(id, inventories[id])
        end
    end)
end

--- Resets a stash inventory back to its default 2-slot state
---@param id string The stash inventory ID
local function resetInventory(id)
    SetTimeout(100, function()
        ox_inventory:ClearInventory(id)
        ox_inventory:SetSlotCount(id, 2)
        inventories[id] = 2
    end)
end

--- Registers and clears a stash, preparing it for first use
---@param id string The stash inventory ID
---@param label string Display label for the stash
---@param coords vector3? Optional world coordinates for the stash
local function prepStash(id, label, coords)
    ox_inventory:RegisterStash(id, label, 2, 9000000, nil, nil, coords and vec3(coords.x, coords.y, coords.z) or nil)
    ox_inventory:ClearInventory(id, false)
end

--- Creates a sale stash where players insert items and receive currency in return
---@param id string Unique stash identifier (will be prefixed with 'stashshop_')
---@param label string Display label for the stash
---@param items table<string, number> Map of item names to sell prices
---@param coords vector3? Optional world coordinates
---@param cashType string? Currency item name (defaults to 'money')
local function createSaleStash(id, label, items, coords, cashType)
    id = ('stashshop_%s'):format(id)

    if inventories[id] then
        return
    end

    prepStash(id, label, coords)

    inventories[id] = 2
    shops[id] = items
    cashTypes[id] = cashType or 'money'
end

-- Handles all item swap logic for sale stashes
ox_inventory:registerHook('swapItems', function(payload)
    local source = payload.source
    local item = payload.fromSlot.name:lower()
    local addItem = inventories[payload.toInventory]
    local inventory = payload.toInventory == source and payload.fromInventory or payload.toInventory

    if payload.toInventory == payload.fromInventory then
        return false
    end

    -- Player is withdrawing cash from the stash
    local cashType = cashTypes[inventory] or 'money'
    if item == cashType and not addItem then
        if payload.count < payload.fromSlot.count then
            return false
        end

        resetInventory(inventory)
        return true
    end

    if payload.action ~= 'move' then
        return false
    end

    -- Validate the item is sellable and the correct player has it open
    local price = shops?[inventory]?[item]
    if not price or openedBy[inventory] ~= source then
        return false
    end

    price *= payload.count

    local slotCount = inventories[inventory]

    -- Player is adding items to the stash
    if addItem then
        if payload.toSlot == 1 then
            addItemToSecondSlot(inventory, price, payload)
            return false
        else
            local ct = cashTypes[inventory] or 'money'
            local added = ox_inventory:AddItem(inventory, ct, price, nil, 1)

            if added then
                slotCount += 1
                ox_inventory:SetSlotCount(inventory, slotCount)
                inventories[inventory] = slotCount
            end

            return added
        end
    -- Player is removing items from the stash
    elseif payload.fromSlot.slot > 1 and payload.fromSlot.slot == slotCount - 1 then
        local ct = cashTypes[inventory] or 'money'
        local removed = ox_inventory:RemoveItem(inventory, ct, price, nil, 1)

        if removed then
            slotCount -= 1
            ox_inventory:SetSlotCount(inventory, slotCount)
            inventories[inventory] = slotCount
        end

        return removed
    end

    return false
end, {
    inventoryFilter = {
        '^stashshop_[%w]+'
    }
})

-- Track which player has a sale stash open (one player per stash)
AddEventHandler('ox_inventory:openedInventory', function(playerId, inventoryId)
    if inventories[inventoryId] and not openedBy[inventoryId] then
        openedBy[inventoryId] = playerId
    end
end)

AddEventHandler('ox_inventory:closedInventory', function(playerId, inventoryId)
    if openedBy[inventoryId] == playerId then
        openedBy[inventoryId] = nil
    end
end)

-- Clean up stash locks when a player disconnects
AddEventHandler('playerDropped', function()
    local playerId = source
    for inventory, src in pairs(openedBy) do
        if src == playerId then
            openedBy[inventory] = nil
        end
    end
end)

-- Client sends only the shop index; all items/prices are resolved server-side
RegisterNetEvent('possible-pawnshop:openShopStash', function(shopIndex)
    local source = source
    local shop = config.shops[shopIndex]

    if not shop then
        return print(('[possible-pawnshop] Invalid shop index %s from player %d'):format(tostring(shopIndex), source))
    end

    local playerName = GetPlayerName(source)
    if not playerName then return end

    local shopId = ('%s_%d_%s'):format(shop.name, shopIndex, playerName)
    local shopLabel = ('%s - %s'):format(shop.label, playerName)

    if config.Debug then
        print(('[possible-pawnshop] Player %s (%d) opening shop: %s'):format(playerName, source, shopLabel))
    end

    createSaleStash(shopId, shopLabel, shop.items, shop.coords, shop.cashType)
    ox_inventory:forceOpenInventory(source, 'stash', 'stashshop_' .. shopId)
end)
