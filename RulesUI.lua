---- RulesUI — the window where rules are set (/courier, the addon compartment, Rules)
--
-- Top: one row per Trade Goods category, a name box each, and a ▾ menu of the
-- characters ForeverAlts knows (with their professions) when it's installed.
-- Suggest fills the empty rows from those professions.
-- Bottom: single-item rules. Drop an item on the slot, type a name (or "keep"),
-- Add. Each rule row can be renamed in place or removed with ×.
--
-- A name box saves on Enter or when it loses focus; an empty box clears the rule.

local _, ns = ...
local T = ns.T
local C = T.C

local W, H = 430, 620
local LABEL_W, BOX_W = 120, 200
local ITEM_ROW = 26

local win, content, scroll
local catRows, itemRows = {}, {}
local dropID   -- the item waiting in the drop slot

local function Section(parent, y, label)
    local text = T.Text(parent, T.display, 11, C.accent)
    text:SetPoint("TOPLEFT", T.PAD, y)
    text:SetText(label:upper())
    local line = T.Line(parent, C.divider)
    line:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -5)
    line:SetPoint("RIGHT", parent, "RIGHT", -T.PAD, 0)
    return text
end

local function NameBox(parent, width, onSave)
    local eb = CreateFrame("EditBox", nil, parent)
    eb:SetSize(width, 20)
    eb:SetFont(T.mono, 11, "")
    eb:SetTextColor(C.primary[1], C.primary[2], C.primary[3])
    eb:SetAutoFocus(false)
    eb:SetTextInsets(6, 6, 0, 0)
    eb:SetMaxLetters(48)
    local bg = eb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    T.Fill(bg, C.raised)
    T.Border(eb)
    eb.hint = T.Text(eb, T.mono, 10, C.muted)
    eb.hint:SetPoint("LEFT", 6, 0)
    local function Hint() eb.hint:SetShown(eb:GetText() == "" and not eb:HasFocus()) end
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self.cancel = true; self:ClearFocus() end)
    eb:SetScript("OnEditFocusGained", function() eb.hint:Hide() end)
    eb:SetScript("OnEditFocusLost", function(self)
        if self.cancel then self.cancel = nil; ns.RefreshRules() else onSave(self:GetText()) end
        Hint()
    end)
    eb:SetScript("OnTextChanged", Hint)
    function eb:SetHint(s) self.hint:SetText(s); Hint() end
    return eb
end

-- ▾ beside a name box: the characters ForeverAlts knows
local function AltMenu(owner, onPick)
    local alts = ns.KnownAlts()
    if #alts == 0 then
        ns.Print("Forever Alts isn't installed, or hasn't seen your characters yet: type the name.")
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Your characters")
        for _, a in ipairs(alts) do
            local label = a.name .. (a.profText ~= "" and ("  |cff969db3" .. a.profText .. "|r") or "")
            if ns.IsMe(a.name) then label = label .. "  |cff969db3(you)|r" end
            root:CreateButton(label, function() onPick(a.name) end)
        end
        root:CreateDivider()
        root:CreateButton("Clear", function() onPick("") end)
    end)
end

local function MenuButton(parent, box, onPick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(20, 20)
    b:SetPoint("LEFT", box, "RIGHT", 4, 0)
    local t = T.Text(b, T.display, 12, C.muted, "CENTER")
    t:SetPoint("CENTER")
    t:SetText("▾")
    b:SetScript("OnClick", function(self) AltMenu(self, onPick) end)
    b:SetScript("OnEnter", function() t:SetTextColor(C.accentHi[1], C.accentHi[2], C.accentHi[3]) end)
    b:SetScript("OnLeave", function() t:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end)
    return b
end

---- Single-item rule rows (in the scrolling list)

local function ItemRow(i)
    local r = CreateFrame("Frame", nil, content)
    r:SetSize(W - 2 * T.PAD - 8, ITEM_ROW)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ITEM_ROW)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20)
    r.icon:SetPoint("LEFT", 0, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name = T.Text(r, T.display, 11, C.secondary)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetWidth(LABEL_W + 20)
    r.box = NameBox(r, 150, function(text)
        if r.itemID and ns.Normal(text) ~= ns.Normal(r.shown) then ns.SetItemRule(r.itemID, text) end
    end)
    r.box:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
    r.box:SetHint("name or keep")
    r.del = T.Close(r, function() if r.itemID then ns.SetItemRule(r.itemID, "clear") end end)
    r.del:ClearAllPoints()
    r.del:SetPoint("LEFT", r.box, "RIGHT", 6, 0)
    -- the item's own tooltip over its icon and name
    local hit = CreateFrame("Frame", nil, r)
    hit:SetPoint("TOPLEFT", r.icon, "TOPLEFT")
    hit:SetPoint("BOTTOMRIGHT", r.name, "BOTTOMRIGHT")
    hit:SetScript("OnEnter", function(self)
        if not r.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(r.itemID)
        GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    itemRows[i] = r
    return r
end

---- The drop slot: an item from the bags (or anywhere) onto it

local function TakeCursorItem()
    local kind, id = GetCursorInfo()
    if kind ~= "item" or not id then return false end
    ClearCursor()
    dropID = id
    ns.RefreshRules()
    if win.dropBox then win.dropBox:SetFocus() end
    return true
end

local function AddDropped()
    if not dropID then return ns.Print("drop an item on the slot first.") end
    local who = win.dropBox:GetText()
    if ns.Normal(who) == "" then return ns.Print("type who gets it, or keep.") end
    ns.SetItemRule(dropID, who)
    dropID = nil
    win.dropBox:SetText("")
    ns.RefreshRules()
end

---- The window

local function Build()
    win = CreateFrame("Frame", "ForeverCourierRules", UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:Hide()
    table.insert(UISpecialFrames, "ForeverCourierRules")   -- Esc closes it
    local bg = win:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    T.Fill(bg, C.bg)
    T.Border(win)
    local title = T.Text(win, T.display, 15, C.accent)
    title:SetPoint("TOPLEFT", T.PAD, -12)
    title:SetText("COURIER RULES")
    T.Close(win, function() win:Hide() end)
    T.GoldLine(win, -36)

    -- Version and the support link, standard on every addon (W.CopyDialog: addons
    -- can't open a browser, so the address shows selected for Ctrl+C)
    local chip = T.Chip(win)
    chip:SetPoint("TOPRIGHT", win, "TOPRIGHT", -40, -15)
    chip:SetText("V" .. (ns.VERSION or "?"))
    if ns.WEBSITE then
        local help = T.Button(win, "Help", 56)
        help:SetHeight(20)
        help:SetPoint("RIGHT", chip, "LEFT", -16, 0)
        help:SetScript("OnClick", function() ns.W.CopyDialog("Help and bug reports", ns.WEBSITE) end)
    end

    -- Categories
    local sec = Section(win, -50, "By category (Trade Goods)")
    win.suggest = T.Button(win, "Suggest", 80)
    win.suggest:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", -T.PAD, -62)
    win.suggest:SetScript("OnClick", function()
        local n = ns.Suggest()
        ns.Print(n > 0 and ("filled %d empty rule%s from Forever Alts."):format(n, n == 1 and "" or "s")
            or "no empty rule matches a profession Forever Alts knows.")
    end)
    win.suggest:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Suggest")
        GameTooltip:AddLine("Fill empty rows with the character whose profession uses them "
            .. "(highest skill wins), from Forever Alts' saved data. Rows you set stay as they are.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    win.suggest:SetScript("OnLeave", function() GameTooltip:Hide() end)

    for i, cat in ipairs(ns.CATEGORIES) do
        local r = CreateFrame("Frame", nil, win)
        r:SetSize(W - 2 * T.PAD, 24)
        r:SetPoint("TOPLEFT", sec, "BOTTOMLEFT", 0, -12 - (i - 1) * 26)
        local label = T.Text(r, T.display, 11, C.secondary)
        label:SetPoint("LEFT", 0, 0)
        label:SetWidth(LABEL_W)
        label:SetText(ns.CategoryLabel(cat):upper())
        r.box = NameBox(r, BOX_W, function(text)
            if ns.Normal(text) ~= ns.Normal(ns.db.categories[cat.sub]) then ns.SetCategoryRule(cat.sub, text) end
        end)
        r.box:SetPoint("LEFT", label, "RIGHT", 6, 0)
        r.box:SetHint(cat.sub == 11 and "vials, dyes, flux, gems…" or "nobody")
        MenuButton(r, r.box, function(name) ns.SetCategoryRule(cat.sub, name) end)
        catRows[cat.sub] = r
    end

    -- Bind on equip gear: one more row under the categories
    do
        local r = CreateFrame("Frame", nil, win)
        r:SetSize(W - 2 * T.PAD, 24)
        r:SetPoint("TOPLEFT", sec, "BOTTOMLEFT", 0, -12 - #ns.CATEGORIES * 26 - 4)
        local label = T.Text(r, T.display, 11, C.secondary)
        label:SetPoint("LEFT", 0, 0)
        label:SetWidth(LABEL_W)
        label:SetText("BIND ON EQUIP")
        r.box = NameBox(r, BOX_W, function(text)
            if ns.Normal(text) ~= ns.Normal(ns.db.boe) then ns.SetBoERule(text) end
        end)
        r.box:SetPoint("LEFT", label, "RIGHT", 6, 0)
        r.box:SetHint("green+ gear, unbound")
        MenuButton(r, r.box, function(name) ns.SetBoERule(name) end)
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Bind on equip gear")
            GameTooltip:AddLine("Armour and weapons that bind when equipped, still unbound, green and better. "
                .. "A single-item rule (or keep) beats this.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        win.boeRow = r
    end

    -- Single items
    local items = Section(win, -62 - (#ns.CATEGORIES + 1) * 26 - 34, "Single items (beat the category)")
    local slot = CreateFrame("Button", nil, win)
    slot:SetSize(32, 32)
    slot:SetPoint("TOPLEFT", items, "BOTTOMLEFT", 0, -14)
    local sbg = slot:CreateTexture(nil, "BACKGROUND")
    sbg:SetAllPoints()
    T.Fill(sbg, C.raised)
    T.Border(slot, { C.accent[1], C.accent[2], C.accent[3], 0.35 })
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    slot.icon:SetPoint("TOPLEFT", 2, -2)
    slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.plus = T.Text(slot, T.display, 16, C.accent, "CENTER")
    slot.plus:SetPoint("CENTER")
    slot.plus:SetText("+")
    slot:SetScript("OnReceiveDrag", TakeCursorItem)
    slot:SetScript("OnClick", function()
        if not TakeCursorItem() and dropID then dropID = nil; ns.RefreshRules() end
    end)
    slot:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if dropID then GameTooltip:SetItemByID(dropID) else
            GameTooltip:SetText("Drop an item here")
            GameTooltip:AddLine("Then type who gets it (or keep, to never send it) and press Add.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.slot = slot

    win.dropName = T.Text(win, T.display, 11, C.muted)
    win.dropName:SetPoint("TOPLEFT", slot, "TOPRIGHT", 8, -1)
    win.dropName:SetWidth(BOX_W + 40)
    win.dropBox = NameBox(win, 170, function() end)
    win.dropBox:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 8, 0)
    win.dropBox:SetHint("name or keep")
    win.dropBox:SetScript("OnEnterPressed", function(self) self:ClearFocus(); AddDropped() end)
    local add = T.Button(win, "Add", 60)
    add:SetPoint("LEFT", win.dropBox, "RIGHT", 6, 0)
    add:SetScript("OnClick", AddDropped)

    scroll = CreateFrame("ScrollFrame", nil, win)
    scroll:SetPoint("TOPLEFT", slot, "BOTTOMLEFT", 0, -12)
    scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -T.PAD, T.PAD + 46)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 2 * T.PAD, 10)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * ITEM_ROW * 2)))
    end)
    win.noItems = T.Text(win, T.mono, 10, C.muted)
    win.noItems:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -4)
    win.noItems:SetText("No single-item rules.")

    -- The minimap button's on/off: a hairline box, gold square when on
    local tick = CreateFrame("Button", nil, win)
    tick:SetSize(W - 2 * T.PAD, 16)
    tick:SetPoint("BOTTOMLEFT", T.PAD, T.PAD + 20)
    local box = CreateFrame("Frame", nil, tick)
    box:SetSize(12, 12)
    box:SetPoint("LEFT")
    local boxBg = box:CreateTexture(nil, "BACKGROUND")
    boxBg:SetAllPoints()
    T.Fill(boxBg, C.raised)
    T.Border(box)
    local mark = tick:CreateTexture(nil, "OVERLAY")
    mark:SetPoint("TOPLEFT", box, 3, -3)
    mark:SetPoint("BOTTOMRIGHT", box, -3, 3)
    T.Fill(mark, C.accent)
    local tickText = T.Text(tick, T.display, 11, C.secondary)
    tickText:SetPoint("LEFT", box, "RIGHT", 8, 0)
    tickText:SetText("SHOW THE MINIMAP BUTTON")
    local tickNote = T.Text(tick, T.mono, 9, C.muted)
    tickNote:SetPoint("LEFT", tickText, "RIGHT", 10, 0)
    tickNote:SetText("left-click: these rules · right-click: what would go")
    function tick:SetChecked(on)
        self.checked = on and true or false
        mark:SetShown(self.checked)
    end
    tick:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        ns.settings.minimap = self.checked
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    end)
    tick:SetScript("OnEnter", function() tickText:SetTextColor(C.primary[1], C.primary[2], C.primary[3]) end)
    tick:SetScript("OnLeave", function() tickText:SetTextColor(C.secondary[1], C.secondary[2], C.secondary[3]) end)
    win.minimapTick = tick

    win.foot = T.Text(win, T.mono, 9, C.muted)
    win.foot:SetPoint("BOTTOMLEFT", T.PAD, T.PAD)
    win.foot:SetText("Alt-click an item in your bags to keep it (never sent); again to undo. Soulbound and quest items are never sent.")

    win:SetScript("OnShow", ns.RefreshRules)
end

function ns.RefreshRules()
    if not (win and win:IsShown()) then return end
    for sub, r in pairs(catRows) do
        if not r.box:HasFocus() then r.box:SetText(ns.db.categories[sub] or "") end
    end
    if not win.boeRow.box:HasFocus() then win.boeRow.box:SetText(ns.db.boe or "") end
    win.suggest:SetEnabled(#ns.KnownAlts() > 0)
    win.minimapTick:SetChecked(ns.settings.minimap)

    if dropID then
        win.slot.icon:SetTexture(C_Item.GetItemIconByID(dropID))
        win.slot.icon:Show(); win.slot.plus:Hide()
        win.dropName:SetText(C_Item.GetItemNameByID(dropID) or ("item " .. dropID))
        win.dropName:SetTextColor(C.primary[1], C.primary[2], C.primary[3])
    else
        win.slot.icon:Hide(); win.slot.plus:Show()
        win.dropName:SetText("Drop an item on the slot")
        win.dropName:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    end

    local list = {}
    for id, who in pairs(ns.db.items) do
        table.insert(list, { id = id, who = who, name = C_Item.GetItemNameByID(id) or ("item " .. id) })
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    for i = 1, math.max(#list, #itemRows) do
        local e = list[i]
        local r = itemRows[i] or (e and ItemRow(i))
        if r then
            if e then
                r.itemID = e.id
                r.shown = e.who == false and "keep" or e.who
                r.icon:SetTexture(C_Item.GetItemIconByID(e.id))
                r.name:SetText(e.name)
                if not r.box:HasFocus() then r.box:SetText(r.shown) end
                r:Show()
            else
                r.itemID = nil
                r:Hide()
            end
        end
    end
    content:SetHeight(math.max(10, #list * ITEM_ROW))
    win.noItems:SetShown(#list == 0)
end

function ns.ToggleRules()
    if not win then Build() end
    win:SetShown(not win:IsShown())
end

-- Item names arrive late for items never seen this session
ns:On("GET_ITEM_INFO_RECEIVED", function()
    if win and win:IsShown() then ns.RefreshRules() end
end)
