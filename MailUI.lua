---- MailUI — the courier panel beside the mail window
--
-- Shows what the bags would send to whom (one row per recipient: letters,
-- item count, the items as icons) and the Send All button. Rebuilt from
-- ns.Plan() whenever the bags or the rules change. Closing it with × hides it
-- until the next mailbox; /courier panel turns it off for good, and the small
-- courier button on the mail window's edge brings it back.

local addonName, ns = ...
local T = ns.T
local C = T.C

local WIDTH, ROW_H, ICONS, ICON = 250, 50, 8, 22
local MAX_ROWS = 6

local panel, opener
local closedThisVisit = false
local rows = {}

local function MakeIcon(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ICON, ICON)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = T.Text(b, T.mono, 9, C.primary, "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", 1, 0)
    b.count:SetShadowOffset(1, -1)
    b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function MakeRow(i)
    local r = CreateFrame("Frame", nil, panel)
    r:SetSize(WIDTH - 2 * T.PAD, ROW_H)
    r:SetPoint("TOPLEFT", T.PAD, -44 - (i - 1) * (ROW_H + 6))
    r.name = T.Text(r, T.display, 12, C.primary)
    r.name:SetPoint("TOPLEFT", 0, 0)
    r.name:SetWidth(130)
    r.info = T.Text(r, T.mono, 10, C.muted, "RIGHT")
    r.info:SetPoint("TOPRIGHT", 0, 0)
    r.icons = {}
    for k = 1, ICONS do
        local ic = MakeIcon(r)
        ic:SetPoint("TOPLEFT", (k - 1) * (ICON + 4), -18)
        r.icons[k] = ic
    end
    r.more = T.Text(r, T.mono, 9, C.muted)
    r.more:SetPoint("TOPRIGHT", 0, -24)
    local line = T.Line(r, C.divider)
    line:SetPoint("BOTTOMLEFT", 0, -3)
    line:SetPoint("BOTTOMRIGHT", 0, -3)
    rows[i] = r
    return r
end

local function Build()
    panel = CreateFrame("Frame", "ForeverCourierPanel", MailFrame)
    panel:SetWidth(WIDTH)
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
    panel:SetPoint("BOTTOMLEFT", MailFrame, "BOTTOMRIGHT", 4, 0)
    panel:EnableMouse(true)
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    T.Fill(bg, C.bg)
    T.Border(panel)

    local title = T.Text(panel, T.display, 14, C.accent)
    title:SetPoint("TOPLEFT", T.PAD, -11)
    title:SetText("COURIER")
    T.Close(panel, function()
        closedThisVisit = true
        ns.RefreshPanel()
    end)
    T.GoldLine(panel, -34)

    panel.empty = T.Text(panel, T.display, 11, C.muted)
    panel.empty:SetPoint("TOPLEFT", T.PAD, -48)
    panel.empty:SetWidth(WIDTH - 2 * T.PAD)
    panel.empty:SetWordWrap(true)

    panel.send = T.Button(panel, "Send all", 120, "gold")
    panel.send:SetPoint("BOTTOMLEFT", T.PAD, T.PAD)
    panel.send:SetScript("OnClick", function()
        if ns.IsSending() then ns.StopSending("stopped.") else ns.StartSending() end
    end)
    panel.rules = T.Button(panel, "Rules", 80)
    panel.rules:SetPoint("BOTTOMRIGHT", -T.PAD, T.PAD)
    panel.rules:SetScript("OnClick", function() ns.ToggleRules() end)

    panel.status = T.Text(panel, T.mono, 10, C.secondary)
    panel.status:SetPoint("BOTTOMLEFT", panel.send, "TOPLEFT", 0, 10)
    panel.status:SetWidth(WIDTH - 2 * T.PAD)
    panel.status:SetWordWrap(true)

    -- On the mail window's edge, while the panel is closed
    opener = CreateFrame("Button", nil, MailFrame)
    opener:SetSize(30, 30)
    opener:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 2, -40)
    local obg = opener:CreateTexture(nil, "BACKGROUND")
    obg:SetAllPoints()
    T.Fill(obg, C.bg)
    T.Border(opener)
    local logo = opener:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("TOPLEFT", 3, -3)
    logo:SetPoint("BOTTOMRIGHT", -3, 3)
    logo:SetTexture("Interface\\AddOns\\" .. addonName .. "\\media\\textures\\logo")
    opener:SetScript("OnClick", function()
        closedThisVisit = false
        ns.settings.panel = true
        ns.RefreshPanel()
    end)
    opener:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Forever Mail Courier")
        GameTooltip:AddLine("Show what your bags would send to your alts.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    opener:SetScript("OnLeave", function() GameTooltip:Hide() end)
    T.HoverGlow(opener)
end

local function Fill(r, mail)
    r.name:SetText(mail.to)
    local letters = ns.Letters(mail)
    local total, kinds = 0, {}
    for id, n in pairs(mail.items) do
        total = total + n
        table.insert(kinds, { id = id, n = n })
    end
    table.sort(kinds, function(a, b) return a.n > b.n end)
    r.info:SetText(("%d letter%s · %d"):format(letters, letters == 1 and "" or "s", total))
    for k, ic in ipairs(r.icons) do
        local e = kinds[k]
        ic.itemID = e and e.id
        if e then
            ic.tex:SetTexture(C_Item.GetItemIconByID(e.id))
            ic.count:SetText(e.n > 1 and e.n or "")
            ic:Show()
        else
            ic:Hide()
        end
    end
    r.more:SetText(#kinds > ICONS and ("+" .. (#kinds - ICONS)) or "")
    r:Show()
end

function ns.RefreshPanel()
    if not MailFrame then return end
    if not panel then
        if not ns.IsMailOpen() then return end
        Build()
    end
    if not ns.IsMailOpen() then
        closedThisVisit = false     -- the next mailbox shows it again
        panel:Hide(); opener:Hide()
        return
    end
    local show = ns.settings.panel and not closedThisVisit
    panel:SetShown(show)
    opener:SetShown(not show)
    if not show then return end

    local plan = ns.Plan()
    local letters = 0
    for i = 1, math.max(#plan, #rows) do
        local r = rows[i] or (i <= MAX_ROWS and MakeRow(i))
        if r then
            if plan[i] and i <= MAX_ROWS then Fill(r, plan[i]) else r:Hide() end
        end
        if plan[i] then letters = letters + ns.Letters(plan[i]) end
    end

    if #plan == 0 then
        local anyRule = next(ns.db.categories) ~= nil or next(ns.db.items) ~= nil or ns.db.boe ~= nil
        panel.empty:SetText(anyRule and "Nothing in your bags matches a rule."
            or "No rules yet. Press Rules to say who gets your herbs, cloth, leather and ore.")
        panel.empty:Show()
    else
        panel.empty:Hide()
    end

    local status
    if ns.IsSending() then
        status = T.Hex(C.accentHi) .. "Sending…|r"
    elseif #plan > 0 then
        status = ("%d letter%s to %d character%s."):format(letters, letters == 1 and "" or "s",
            #plan, #plan == 1 and "" or "s")
        if #plan > MAX_ROWS then status = status .. (" %d more not shown."):format(#plan - MAX_ROWS) end
    else
        status = ""
    end
    if plan.skipped.self > 0 then
        status = status .. (status ~= "" and "\n" or "") .. T.Hex(C.muted)
            .. ("%d stack%s for this character: kept.|r"):format(plan.skipped.self,
                plan.skipped.self == 1 and " is" or "s are")
    end
    panel.status:SetText(status)
    panel.send:SetLabel(ns.IsSending() and "Stop" or "Send all")
    panel.send:SetEnabled(ns.IsSending() or #plan > 0)
end

-- Bags change while the mailbox is open: attachments, letters gone, loot
local pending = false
ns:On("BAG_UPDATE_DELAYED", function()
    if not ns.IsMailOpen() or pending then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        ns.RefreshPanel()
    end)
end)
