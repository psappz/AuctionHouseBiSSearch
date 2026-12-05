local _, ns = ...

-- Plain widgets of our own (no Blizzard button templates): a flat box with a
-- thin border, sized to its text so no language's label touches the edges.

local W = {}
ns.W = W

local WHITE = "Interface\\Buttons\\WHITE8x8"
W.GOLD = { 1, 0.82, 0 }
W.TEXT = { 0.91, 0.89, 0.83 }
W.DIM = { 0.73, 0.68, 0.58 }
W.BORDER = { 0.35, 0.29, 0.20 }
W.BG = { 0.16, 0.14, 0.09 }

function W.Box(frame, bg, border)
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    frame:SetBackdropColor(unpack(bg or W.BG))
    frame:SetBackdropBorderColor(unpack(border or W.BORDER))
end

local PAD = 20 -- (10 on each side of the text)

-- A button sized to `text`; `onClick(self, mouseButton)`.
function W.Button(parent, text, onClick, height)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetHeight(height or 22)
    W.Box(b)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER")
    function b:SetLabel(t)
        self.text:SetText(t)
        self:SetWidth(math.ceil(self.text:GetStringWidth()) + PAD)
    end
    b:SetLabel(text)
    b:SetScript("OnEnter", function(self)
        if self:IsEnabled() then self:SetBackdropBorderColor(unpack(W.GOLD)) end
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(unpack(self.selected and W.GOLD or W.BORDER))
        GameTooltip:Hide()
    end)
    b:SetMotionScriptsWhileDisabled(true)
    b:HookScript("OnDisable", function(self) self.text:SetTextColor(0.5, 0.5, 0.5) end)
    b:HookScript("OnEnable", function(self) self.text:SetTextColor(unpack(W.GOLD)) end)
    if onClick then b:SetScript("OnClick", onClick) end
    function b:SetSelected(on)
        self.selected = on
        self:SetBackdropBorderColor(unpack(on and W.GOLD or W.BORDER))
        self:SetBackdropColor(unpack(on and { 0.23, 0.17, 0.09 } or W.BG))
        self:SetAlpha(on and 1 or 0.6)
    end
    return b
end

-- A tick box with its label; `onChange(checked)`.
function W.Check(parent, text, onChange)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(18)
    c.box = CreateFrame("Frame", nil, c, "BackdropTemplate")
    c.box:SetSize(14, 14)
    c.box:SetPoint("LEFT")
    W.Box(c.box, { 0.06, 0.05, 0.04 })
    c.tick = c.box:CreateTexture(nil, "OVERLAY")
    c.tick:SetTexture(WHITE)
    c.tick:SetVertexColor(unpack(W.GOLD))
    c.tick:SetPoint("TOPLEFT", 3, -3)
    c.tick:SetPoint("BOTTOMRIGHT", -3, 3)
    c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.text:SetPoint("LEFT", c.box, "RIGHT", 6, 0)
    c.text:SetText(text)
    c:SetWidth(14 + 6 + math.ceil(c.text:GetStringWidth()) + 4)
    function c:SetChecked(on)
        self.checked = on and true or false
        self.tick:SetShown(self.checked)
    end
    c:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if onChange then onChange(self.checked) end
    end)
    c:SetScript("OnEnter", function(self) self.box:SetBackdropBorderColor(unpack(W.GOLD)) end)
    c:SetScript("OnLeave", function(self) self.box:SetBackdropBorderColor(unpack(W.BORDER)) end)
    c:SetChecked(false)
    return c
end

-- A small number box; `onChange(numberOrNil)` when Enter is pressed or it loses focus.
function W.NumberBox(parent, width, onChange)
    local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    e:SetSize(width, 20)
    W.Box(e, { 0.06, 0.05, 0.04 })
    e:SetFontObject("GameFontHighlightSmall")
    e:SetTextInsets(6, 6, 0, 0)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(6)
    local function Commit(self)
        self:ClearFocus()
        if onChange then onChange(tonumber(self:GetText())) end
    end
    e:SetScript("OnEnterPressed", Commit)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", function(self) if onChange then onChange(tonumber(self:GetText())) end end)
    return e
end

function W.Text(parent, template, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    if color then fs:SetTextColor(unpack(color)) end
    return fs
end

-- Money as text with coin icons.
function W.Money(copper)
    if GetMoneyString then return GetMoneyString(copper, true) end
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    return tostring(math.floor(copper / 10000)) .. "g"
end
