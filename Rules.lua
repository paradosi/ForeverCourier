---- Rules — who gets an item, and what the bags would send right now
--
-- Categories are Trade Goods (item class 7) subclasses. The IDs are the ones
-- Forever's own item data uses (checked against wowdb.dev's copy of it,
-- 2026-11-26): Linen Cloth and Coarse Thread are 5, Light Leather and Salt 6,
-- Copper Ore and Rough Stone 7, Peacebloom 9. "Other" (11) is a grab-bag of
-- 244 items (vials, dyes, flux, gems), so it gets no suggestion: route those
-- one item at a time.
--
-- Bind on equip gear (jim, 2026-12-08) has one rule of its own: unbound
-- armour and weapons that bind when equipped, green (uncommon) and better, go
-- to one character. An item rule beats it; it only ever applies to a bag slot,
-- because whether a BoE is still unbound is a property of that copy.
--
-- An item rule beats a category rule. Never sent, whatever the rules say:
-- soulbound items (they can't be mailed), quest items, locked slots, and
-- anything addressed to the character you're playing.

local _, ns = ...

local TRADE_GOODS = 7
local QUEST = 12

-- skill = the profession whose characters Suggest() offers for it (skill line IDs, so
-- it works in any language); highest rank wins, then the second one if nobody has it
ns.CATEGORIES = {
    { sub = 9,  label = "Herbs",          skill = { 171 } },        -- Alchemy
    { sub = 5,  label = "Cloth",          skill = { 197 } },        -- Tailoring
    { sub = 6,  label = "Leather",        skill = { 165 } },        -- Leatherworking
    { sub = 7,  label = "Metal & Stone",  skill = { 164, 202 } },   -- Blacksmithing, Engineering
    { sub = 12, label = "Enchanting",     skill = { 333 } },        -- Enchanting
    { sub = 10, label = "Elemental",      skill = { 171, 164 } },   -- Alchemy, Blacksmithing
    { sub = 8,  label = "Cooking",        skill = { 185 } },        -- Cooking
    { sub = 1,  label = "Parts",          skill = { 202 } },        -- Engineering
    { sub = 11, label = "Other" },
}

-- The game's own name for a category when it has one, else ours
function ns.CategoryLabel(cat)
    local name = C_Item.GetItemSubClassInfo(TRADE_GOODS, cat.sub)
    if type(name) == "string" and name ~= "" then return name end
    return cat.label
end

---- Setting rules

-- who: a name, "keep" (never send it), or "clear"/"" (forget the rule)
function ns.SetItemRule(itemID, who)
    local w = ns.Normal(who)
    local name = C_Item.GetItemNameByID(itemID) or ("item " .. itemID)
    if w == "" or w == "clear" then
        ns.db.items[itemID] = nil
        ns.Print(name .. ": rule cleared.")
    elseif w == "keep" then
        ns.db.items[itemID] = false
        ns.Print(name .. ": kept, never sent.")
    else
        ns.db.items[itemID] = ns.Tidy(who)
        ns.Print(name .. " goes to " .. ns.db.items[itemID] .. ".")
    end
    ns.Changed()
end

function ns.SetBoERule(who)
    local w = ns.Normal(who)
    ns.db.boe = (w ~= "" and w ~= "clear") and ns.Tidy(who) or nil
    ns.Changed()
end

function ns.SetCategoryRule(sub, who)
    local w = ns.Normal(who)
    ns.db.categories[sub] = (w ~= "" and w ~= "clear") and ns.Tidy(who) or nil
    ns.Changed()
end

-- Something about the rules changed: redraw whatever shows them
function ns.Changed()
    if ns.RefreshPanel then ns.RefreshPanel() end
    if ns.RefreshRules then ns.RefreshRules() end
end

-- Fill empty category rules from ForeverAlts' professions. Returns how many it filled.
function ns.Suggest()
    local alts, filled = ns.KnownAlts(), 0
    for _, cat in ipairs(ns.CATEGORIES) do
        if cat.skill and not ns.db.categories[cat.sub] then
            for _, skill in ipairs(cat.skill) do
                local best, bestRank
                for _, a in ipairs(alts) do
                    local rank = a.profs[skill]
                    if rank and (not bestRank or rank > bestRank) then best, bestRank = a, rank end
                end
                if best then
                    ns.db.categories[cat.sub] = best.name
                    filled = filled + 1
                    break
                end
            end
        end
    end
    if filled > 0 then ns.Changed() end
    return filled
end

---- Routing

local WEAPON, ARMOR = 2, 4
local GREEN = 2   -- Enum.ItemQuality.Uncommon

-- An unbound copy of bind on equip gear, green or better. info: the bag slot's
-- C_Container.GetContainerItemInfo (its hyperlink, quality and isBound).
function ns.IsBoE(info)
    if not info or info.isBound or (info.quality or 0) < GREEN then return false end
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(info.itemID)
    if classID ~= WEAPON and classID ~= ARMOR then return false end
    local bindType = select(14, C_Item.GetItemInfo(info.hyperlink or info.itemID))
    return bindType == Enum.ItemBind.OnEquip
end

-- Who an item goes to, and why: name, "item" | "category" | "boe". false = kept
-- by rule. nil = no rule. slot: the bag slot's info, for the BoE rule (the
-- tooltip has none, so it never shows a BoE route).
function ns.Route(itemID, slot)
    local rule = ns.db.items[itemID]
    if rule ~= nil then return rule, "item" end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    if classID == TRADE_GOODS and subclassID then
        local who = ns.db.categories[subclassID]
        if who then return who, "category" end
    end
    if ns.db.boe and slot and ns.IsBoE(slot) then return ns.db.boe, "boe" end
end

local function Bags()
    local B = Enum.BagIndex
    return { B.Backpack, B.Bag_1, B.Bag_2, B.Bag_3, B.Bag_4, B.ReagentBag }
end

-- What the bags would send now: a list of { to = name, slots = { {bag, slot, itemID, count}, … },
-- items = { [itemID] = count } }, in a fixed order (by name) so the panel doesn't jump.
-- Skipped and why, for the panel: plan.skipped = { self = n }.
function ns.Plan()
    local byName, plan = {}, { skipped = { self = 0 } }
    for _, bag in ipairs(Bags()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isLocked and not info.isBound then
                local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
                local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(info.itemID)
                if classID ~= QUEST and not (quest and (quest.isQuestItem or quest.questID)) then
                    local who = ns.Route(info.itemID, info)
                    if who and ns.IsMe(who) then
                        plan.skipped.self = plan.skipped.self + 1
                    elseif who then
                        local key = ns.Normal(who)
                        local mail = byName[key]
                        if not mail then
                            mail = { to = who, slots = {}, items = {} }
                            byName[key] = mail
                            table.insert(plan, mail)
                        end
                        table.insert(mail.slots, { bag = bag, slot = slot, itemID = info.itemID,
                                                   count = info.stackCount or 1 })
                        mail.items[info.itemID] = (mail.items[info.itemID] or 0) + (info.stackCount or 1)
                    end
                end
            end
        end
    end
    table.sort(plan, function(a, b) return ns.Normal(a.to) < ns.Normal(b.to) end)
    return plan
end

-- Letters a recipient's share needs (12 attachments each)
function ns.Letters(mail)
    return math.ceil(#mail.slots / (ATTACHMENTS_MAX_SEND or 12))
end

---- Alt-click in the bags: keep it, or stop keeping it
--
-- Bag buttons send a modified click to Blizzard's HandleModifiedItemClick
-- (link, itemLocation); we hook it (hooksecurefunc, so Blizzard's own Shift
-- and Ctrl clicks are untouched) and act on Alt alone with the left button.

function ns.ToggleKeep(itemID)
    if ns.db.items[itemID] == false then
        ns.SetItemRule(itemID, "clear")
        return false
    end
    ns.SetItemRule(itemID, "keep")
    return true
end

local function AltClick(link, itemLocation)
    if not ns.settings.altKeep then return end
    if not (IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()) then return end
    if GetMouseButtonClicked() ~= "LeftButton" then return end
    if not (itemLocation and itemLocation.IsBagAndSlot and itemLocation:IsBagAndSlot()) then return end
    local id = type(link) == "string" and tonumber(link:match("|Hitem:(%d+)"))
    if id then ns.ToggleKeep(id) end
end

---- Tooltip: where this item would go

function ns.OnLoad()
    if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick", AltClick) end
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if not ns.settings.tooltip or tooltip ~= GameTooltip then return end
        local id = data and data.id
        if type(id) ~= "number" or not canaccessvalue(id) then return end
        local who, why = ns.Route(id)
        if who == false then
            tooltip:AddLine("|cffe3b664Courier:|r |cff969db3kept (item rule)|r")
        elseif who then
            local note = why == "item" and "item rule" or "category"
            tooltip:AddLine(("|cffe3b664Courier:|r to %s |cff969db3(%s)|r"):format(who, note))
        end
    end)
end
