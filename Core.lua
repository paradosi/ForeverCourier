---- Core — Forever Courier: mail crafting materials to the alts who use them
--
-- Written for WoW Forever only (16001, Retail 12's API on Vanilla content).
--
-- Rules say who gets what: a Trade Goods category (Herbs -> the alchemist,
-- Leather -> the leatherworker) or one item (Iron Ore -> the engineer, or
-- "keep" to never send it). At a mailbox a panel beside the mail window shows
-- what the bags would send to whom; one button sends it all, 12 attachments a
-- letter, one letter after the other (Send.lua). Rules.lua decides, Send.lua
-- mails, MailUI.lua is the panel, RulesUI.lua the window that edits rules.
--
-- Forever names are "First Last": UnitName returns them as two values, and a
-- realm is never part of the name (GetRealmName() is "" there).

local addonName, ns = ...

ns.defaults = {
    panel = true,        -- show the courier panel beside the mail window
    tooltip = true,      -- "Courier: to <name>" on item tooltips
    minimap = true,      -- the button on the minimap's edge (Minimap.lua)
    minimapAngle = 265,  -- where on the edge, in degrees (drag the button to move it)
    altKeep = true,      -- Alt-click an item in the bags: keep it (never mailed), again to undo
}

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe3b664Courier:|r " .. msg)
end
ns.Print = Print

---- Names

-- "Pella Doss", "pella doss", "Pella-Doss" and "  Pella  Doss " all name the same character
function ns.Normal(name)
    return ((name or ""):lower():gsub("%-", " "):gsub("%s+", " "):match("^%s*(.-)%s*$"))
end

-- How a name is shown and mailed: words capitalised, single spaces
function ns.Tidy(name)
    local s = (name or ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
    return (s:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

function ns.PlayerName()
    local first, last = UnitName("player")
    if last and last ~= "" then return first .. " " .. last end
    return first or ""
end

function ns.IsMe(name)
    return ns.Normal(name) == ns.Normal(ns.PlayerName())
end

---- Characters ForeverAlts knows about (optional): name, class and professions

-- { { name, class, level, profs = { [skillLine] = rank }, profText = "Alchemy 75, …" }, … },
-- sorted by name.
-- Empty when ForeverAlts isn't installed or has never seen a character.
function ns.KnownAlts()
    local list = {}
    local fa = type(ForeverAltsDB) == "table" and ForeverAltsDB.chars
    if type(fa) ~= "table" then return list end
    for _, c in pairs(fa) do
        if type(c) == "table" and type(c.name) == "string" and c.name ~= "" then
            local profs, names = {}, {}
            for _, p in ipairs(c.profs or {}) do
                if p.skillLine then profs[p.skillLine] = p.rank or 0 end
                if p.name then table.insert(names, p.name .. " " .. (p.rank or 0)) end
            end
            table.insert(list, { name = c.name, class = c.class, level = c.level, profs = profs,
                                 profText = table.concat(names, ", ") })
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

---- Database

local function InitDB()
    ForeverCourierDB = ForeverCourierDB or {}
    local db = ForeverCourierDB
    db.version = 1
    db.categories = db.categories or {}   -- Trade Goods subclassID -> recipient name
    db.items = db.items or {}             -- itemID -> recipient name, or false: keep it
    -- db.boe: recipient of unbound bind on equip gear (green and better), or nil
    db.settings = db.settings or {}
    for k, v in pairs(ns.defaults) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    ns.db, ns.settings = db, db.settings
end

---- Events: one frame, each event handled by ns[event]

local events = CreateFrame("Frame")
ns.events = events
function ns:On(event, fn)
    ns[event] = fn
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if ns[event] then ns[event](ns, ...) end
end)

ns:On("ADDON_LOADED", function(_, name)
    if name ~= addonName then return end
    events:UnregisterEvent("ADDON_LOADED")
    InitDB()
    if ns.OnLoad then ns.OnLoad() end
end)

-- A first run with ForeverAlts installed gets rules proposed from its professions.
-- PLAYER_LOGIN, not ADDON_LOADED: ForeverAlts' saved data may load after ours.
ns:On("PLAYER_LOGIN", function()
    if ns.CreateMinimapButton then ns.CreateMinimapButton() end
    if not ns.db.suggested and next(ns.db.categories) == nil then
        local filled = ns.Suggest and ns.Suggest() or 0
        if filled > 0 then
            ns.db.suggested = true
            Print(("filled %d category rule%s from Forever Alts' professions. /courier to check them.")
                :format(filled, filled == 1 and "" or "s"))
        end
    end
end)

---- Slash command and the addon compartment

function ForeverCourier_OnCompartmentClick()
    if ns.ToggleRules then ns.ToggleRules() end
end

local HELP = "/courier opens the rules · /courier send · /courier stop · "
    .. "/courier item [item] Name|keep|clear · /courier boe Name|clear · /courier altclick · /courier panel · /courier tooltip · /courier minimap"

SLASH_FOREVERCOURIER1 = "/courier"
SLASH_FOREVERCOURIER2 = "/forevercourier"
SlashCmdList.FOREVERCOURIER = function(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" or cmd == "rules" then
        ns.ToggleRules()
    elseif cmd == "send" then
        ns.StartSending()
    elseif cmd == "stop" then
        ns.StopSending("stopped.")
    elseif cmd == "item" then
        local id = tonumber(rest:match("|Hitem:(%d+)") or rest:match("^(%d+)"))
        local who = rest:gsub("|c%x+|Hitem:.-|h.-|h|r", ""):gsub("^%d+", ""):match("^%s*(.-)%s*$")
        if not id or who == "" then
            Print("/courier item [shift-click an item] Name   (or keep, or clear)")
            return
        end
        ns.SetItemRule(id, who)
    elseif cmd == "boe" then
        if rest == "" then
            Print(ns.db.boe and ("bind on equip gear goes to " .. ns.db.boe .. ". /courier boe clear to stop.")
                or "/courier boe Name   sends unbound bind on equip gear (green and better) to Name.")
            return
        end
        ns.SetBoERule(rest)
        Print(ns.db.boe and ("bind on equip gear goes to " .. ns.db.boe .. ".") or "bind on equip rule cleared.")
    elseif cmd == "panel" then
        ns.settings.panel = not ns.settings.panel
        Print("mailbox panel " .. (ns.settings.panel and "on" or "off") .. ".")
        if ns.RefreshPanel then ns.RefreshPanel() end
    elseif cmd == "minimap" then
        ns.settings.minimap = not ns.settings.minimap
        ns.UpdateMinimapButton()
        Print("minimap button " .. (ns.settings.minimap and "shown" or "hidden") .. ".")
        if ns.RefreshRules then ns.RefreshRules() end
    elseif cmd == "altclick" then
        ns.settings.altKeep = not ns.settings.altKeep
        Print("Alt-click to keep " .. (ns.settings.altKeep and "on" or "off") .. ".")
    elseif cmd == "tooltip" then
        ns.settings.tooltip = not ns.settings.tooltip
        Print("tooltip line " .. (ns.settings.tooltip and "on" or "off") .. ".")
    else
        Print(HELP)
    end
end
