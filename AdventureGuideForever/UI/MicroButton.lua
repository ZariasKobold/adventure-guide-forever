-- Our own Adventure Guide button on the menu bar (the micro menu).
-- Forever keeps Blizzard's EJMicroButton but leaves it off the bar, so we add a button of
-- our own, styled like its neighbours, at the end of the bar. It opens the
-- guide, shows a tooltip with the keybind, and looks pressed while the guide is open.

local _, AG = ...

-- Blizzard's micro menu art (Dragonflight and later). Each is checked before use.
local ATLAS = {
	normal    = "UI-HUD-MicroMenu-AdventureGuide-Up",
	pushed    = "UI-HUD-MicroMenu-AdventureGuide-Down",
	highlight = "UI-HUD-MicroMenu-AdventureGuide-Mouseover",
	disabled  = "UI-HUD-MicroMenu-AdventureGuide-Disabled",
}
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Book_09"

local function atlasExists(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function title()
	return ADVENTURE_JOURNAL or "Adventure Guide"
end

local function keyText()
	local key = GetBindingKey("TOGGLEENCOUNTERJOURNAL") or "SHIFT-J"
	return GetBindingText and GetBindingText(key) or key
end

local function showTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(string.format("%s %s(%s)|r", title(), NORMAL_FONT_COLOR_CODE or "", keyText()), 1, 1, 1)
	GameTooltip:AddLine("Dungeon and raid journal: bosses, strategy, and loot.", nil, nil, nil, true)
	GameTooltip:Show()
end

-- Forever's bar uses the older micro button art: each button is one picture with its frame
-- baked in. Texture:SetTexture accepts missing files, so only a file ID proves a file exists.
local probe = UIParent:CreateTexture()
local function fileExists(path)
	probe:SetTexture(nil)
	probe:SetTexture(path)
	local id = probe:GetTextureFileID()
	return type(id) == "number" and id > 0
end

local LEGACY_EJ = "Interface\\Buttons\\UI-MicroButton-EJ-"

-- A texture's look: its atlas, or its file and tex coords.
local function look(tex)
	if not tex then return nil end
	local atlas = tex.GetAtlas and tex:GetAtlas()
	if atlas and atlasExists(atlas) then return { atlas = atlas } end
	local file = tex:GetTextureFileID() or tex:GetTexture()
	if not file then return nil end
	return { file = file, coords = { tex:GetTexCoord() }, blend = tex:GetBlendMode() }
end

local function apply(tex, l)
	if l.atlas then
		tex:SetAtlas(l.atlas)
	else
		tex:SetTexture(l.file)
		if l.coords and #l.coords == 8 then tex:SetTexCoord(unpack(l.coords)) end
	end
end

local function setState(button, state, l)
	if not l then return end
	local setter = button["Set" .. state .. "Texture"]
	setter(button, l.atlas and "Interface\\Buttons\\WHITE8x8" or l.file)
	apply(button["Get" .. state .. "Texture"](button), l)
	if state == "Highlight" then button:GetHighlightTexture():SetBlendMode(l.blend or "ADD") end
end

local function copyButton(button, source)
	setState(button, "Normal", look(source:GetNormalTexture()))
	setState(button, "Pushed", look(source:GetPushedTexture()))
	setState(button, "Disabled", look(source:GetDisabledTexture()))
end

-- Dragonflight-style micro buttons draw their frame as two textures, Background and
-- PushedBackground. Copy them from a neighbour (same layer, size, and anchors), or fall
-- back to Blizzard's atlases by name.
local BACKGROUNDS = {
	Background = "UI-HUD-MicroMenu-ButtonBG-Up",
	PushedBackground = "UI-HUD-MicroMenu-ButtonBG-Down",
}

local function copyRegion(button, source, region, layer)
	local tex = button:CreateTexture(nil, layer or "BACKGROUND")
	if region then
		local l = look(region)
		if l then apply(tex, l) end
		tex:SetDrawLayer(region:GetDrawLayer())
		tex:SetSize(region:GetSize())
		for i = 1, region:GetNumPoints() do
			local point, rel, relPoint, x, y = region:GetPoint(i)
			tex:SetPoint(point, rel == source and button or rel, relPoint, x, y)
		end
		if tex:GetNumPoints() == 0 then tex:SetAllPoints() end
	end
	return tex
end

local function addBackgrounds(button, neighbour)
	for key, atlas in pairs(BACKGROUNDS) do
		local region = neighbour and neighbour[key]
		local tex
		if region and region.GetTexture then
			tex = copyRegion(button, neighbour, region)
		elseif atlasExists(atlas) then
			tex = button:CreateTexture(nil, "BACKGROUND")
			tex:SetAtlas(atlas)
			tex:SetAllPoints()
		end
		button[key] = tex
	end
	if not button.Background then return end
	if button.PushedBackground then button.PushedBackground:Hide() end
	-- Swap backgrounds while pressed, as Blizzard's buttons do.
	local function pressed(down)
		button.Background:SetShown(not down)
		if button.PushedBackground then button.PushedBackground:SetShown(down) end
	end
	button.SetPressedLook = function(_, down) pressed(down) end
	button:HookScript("OnMouseDown", function() pressed(true) end)
	button:HookScript("OnMouseUp", function() pressed(AG.frame and AG.frame:IsShown() or false) end)
end

-- Which picture to use, best first. AG.microStyle records the choice (/ag micro).
local function paint(button)
	local neighbour = CollectionsMicroButton or CharacterMicroButton
	local highlight = neighbour and look(neighbour:GetHighlightTexture())

	-- 1. Blizzard's Dragonflight-style Adventure Guide art. Those icons sit on a separate
	--    button background (the dark rounded frame), which we borrow from a neighbour.
	if atlasExists(ATLAS.normal) then
		button:SetNormalAtlas(ATLAS.normal)
		button:SetPushedAtlas(atlasExists(ATLAS.pushed) and ATLAS.pushed or ATLAS.normal)
		button:SetDisabledAtlas(atlasExists(ATLAS.disabled) and ATLAS.disabled or ATLAS.normal)
		if highlight then
			setState(button, "Highlight", highlight)
		elseif atlasExists(ATLAS.highlight) then
			button:SetHighlightAtlas(ATLAS.highlight, "ADD")
		end
		addBackgrounds(button, neighbour)
		AG.microStyle = "atlas" .. (button.Background and " + frame" or "")
		return
	end

	-- 2. Whatever Blizzard's own (hidden) Adventure Guide button wears, if it's real art.
	local ej = EJMicroButton and look(EJMicroButton:GetNormalTexture())
	if ej and (ej.atlas or (type(ej.file) == "number" and ej.file > 0)) then
		copyButton(button, EJMicroButton)
		setState(button, "Highlight", look(EJMicroButton:GetHighlightTexture()) or highlight)
		AG.microStyle = "EJMicroButton"
		return
	end

	-- 3. The older Adventure Guide micro button files, cut like their neighbours.
	if fileExists(LEGACY_EJ .. "Up") then
		local coords = neighbour and { neighbour:GetNormalTexture():GetTexCoord() }
		for state, suffix in pairs({ Normal = "Up", Pushed = "Down", Disabled = "Disabled" }) do
			local file = fileExists(LEGACY_EJ .. suffix) and LEGACY_EJ .. suffix or LEGACY_EJ .. "Up"
			setState(button, state, { file = file, coords = coords })
		end
		setState(button, "Highlight", highlight)
		AG.microStyle = "legacy EJ"
		return
	end

	-- 4. The Character button's empty frame with a book where its portrait sits.
	if CharacterMicroButton then
		copyButton(button, CharacterMicroButton)
		setState(button, "Highlight", highlight)
		local icon = button:CreateTexture(nil, "OVERLAY")
		icon:SetTexture(FALLBACK_ICON)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		local portrait = MicroButtonPortrait
		if portrait and portrait:GetNumPoints() > 0 then
			icon:SetSize(portrait:GetSize())
			for i = 1, portrait:GetNumPoints() do
				local point, rel, relPoint, x, y = portrait:GetPoint(i)
				icon:SetPoint(point, rel == CharacterMicroButton and button or rel, relPoint, x, y)
			end
		else
			icon:SetPoint("CENTER")
			icon:SetSize(button:GetWidth() * 0.62, button:GetWidth() * 0.62)
		end
		button.icon = icon
		button:HookScript("OnMouseDown", function() icon:SetVertexColor(0.6, 0.6, 0.6) end)
		button:HookScript("OnMouseUp", function() icon:SetVertexColor(1, 1, 1) end)
		AG.microStyle = "character frame + book"
		return
	end

	-- 5. Just the book.
	button:SetNormalTexture(FALLBACK_ICON)
	button:SetPushedTexture(FALLBACK_ICON)
	button:GetPushedTexture():SetVertexColor(0.7, 0.7, 0.7)
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	AG.microStyle = "book icon"
end

-- The bar's visible buttons at each end: leftmost, rightmost, and topmost.
local function barEnds(menu, except)
	local first, last, top
	for _, child in ipairs({ menu:GetChildren() }) do
		if child ~= except and child:IsShown() and child:IsObjectType("Button") then
			local l, r, t = child:GetLeft(), child:GetRight(), child:GetTop()
			if l and r and t then
				if not first or l < first:GetLeft() then first = child end
				if not last or r > last:GetRight() then last = child end
				if not top or t > top:GetTop() then top = child end
			end
		end
	end
	return first, last, top
end

-- We never join the bar's own layout (no layoutIndex, no MicroMenu:Layout()): that taints
-- Blizzard's sizing, and when Edit Mode re-lays out the bar in combat,
-- MicroMenuContainer:SetSize() gets blocked (ADDON_ACTION_BLOCKED).
--
-- Instead, after Blizzard lays the bar out, we re-space its buttons a little tighter so one
-- more fits in the same span, and put ours right after Collections. That only moves frames
-- (no Lua fields written on Blizzard's frames, no container resize), so their layout stays
-- clean. Forever's classic bar has action buttons on the left and bags right after the
-- last button, so there's no free space beside it: the row has to fit where it already is.
-- Its buttons overlap (frames ~32 wide, ~27 apart), so spacing comes from the pitch.

local pendingFit -- a re-spacing that waited for combat to end

-- The bar's visible Blizzard buttons, left to right.
local function rowOf(menu, except)
	local row = {}
	for _, child in ipairs({ menu:GetChildren() }) do
		if child ~= except and child:IsShown() and child:IsObjectType("Button") and child:GetLeft() then
			row[#row + 1] = child
		end
	end
	table.sort(row, function(a, b) return a:GetLeft() < b:GetLeft() end)
	return row
end

-- Spread the row (with ours inserted after Collections) across the bar's current span.
-- The first button's left and the last button's right stay put, so running this again
-- without a Blizzard layout in between gives the same result.
local function fitRow(menu, button, row, at)
	local first, last = row[1], row[#row]
	local span = last:GetRight() - first:GetLeft()
	local width = first:GetWidth()
	local pitch = (span - width) / #row -- #row + 1 buttons, #row steps
	local x0 = first:GetLeft() - menu:GetLeft()
	local slot = 0
	for i, child in ipairs(row) do
		child:ClearAllPoints()
		child:SetPoint("LEFT", menu, "LEFT", x0 + slot * pitch, 0)
		slot = slot + 1
		if i == at then
			button:ClearAllPoints()
			button:SetPoint("LEFT", menu, "LEFT", x0 + slot * pitch, 0)
			slot = slot + 1
		end
	end
end

-- Right after Collections. False if that can't be done (no Collections button on the bar,
-- or the bar isn't laid out yet).
local function placeInBar(button, menu)
	local after = CollectionsMicroButton
	if not (after and after:IsShown() and after:GetParent() == menu and after:GetLeft()) then
		return false
	end
	local row = rowOf(menu, button)
	local at
	for i, child in ipairs(row) do
		if child == after then at = i end
	end
	if not at or #row < 2 then return false end
	AG.microPlace = "after CollectionsMicroButton"
	if InCombatLockdown() then
		-- Moving Blizzard's buttons waits for combat to end; until then ours sits on top.
		button:ClearAllPoints()
		button:SetPoint("LEFT", after, "RIGHT", 0, 0)
		pendingFit = function() placeInBar(button, menu) end
	else
		fitRow(menu, button, row, at)
	end
	return true
end

-- Returns false when the bar hasn't been laid out yet (no positions to read).
local function place(button, menu)
	local first, last, top = barEnds(menu, button)
	if not first then return false end
	local vertical = (last:GetRight() - first:GetLeft()) < first:GetWidth() * 1.5
	if not vertical and placeInBar(button, menu) then return true end
	-- Fallback: beside the bar, on whichever end has room on screen.
	local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local screenW = UIParent:GetWidth()
	local w = button:GetWidth() * scale
	button:ClearAllPoints()
	if vertical then
		button:SetPoint("BOTTOM", top, "TOP", 0, 1)
		AG.microPlace = "above " .. (top:GetName() or "the top button")
	elseif first:GetLeft() * scale - w >= 0 then
		button:SetPoint("RIGHT", first, "LEFT", -1, 0)
		AG.microPlace = "left of " .. (first:GetName() or "the first button")
	elseif last:GetRight() * scale + w <= screenW then
		button:SetPoint("LEFT", last, "RIGHT", 1, 0)
		AG.microPlace = "right of " .. (last:GetName() or "the last button")
	else
		button:SetPoint("BOTTOM", top, "TOP", 0, 1)
		AG.microPlace = "above " .. (top:GetName() or "the top button")
	end
	return true
end

-- Finish a shift that had to wait for combat to end.
local events = CreateFrame("Frame")
local handlers = {
	PLAYER_REGEN_ENABLED = function()
		if pendingFit then
			local fit = pendingFit
			pendingFit = nil
			fit()
		end
	end,
}
for event in pairs(handlers) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)

-- Place now, or retry shortly if the bar isn't laid out yet (at login it often isn't).
local function placeSoon(button, menu, tries)
	if place(button, menu) then return end
	button:ClearAllPoints()
	button:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -320, 4)
	AG.microPlace = "waiting for the menu bar"
	if (tries or 0) < 10 and C_Timer then
		C_Timer.After(1, function() placeSoon(button, menu, (tries or 0) + 1) end)
	end
end

function AG:CreateMicroButton()
	if self.microButton then return end
	local menu = MicroMenu
	if not menu then return end

	local button = CreateFrame("Button", nil, menu)
	local model = CollectionsMicroButton or CharacterMicroButton
	local w, h = 32, 40
	if model then w, h = model:GetSize() end
	button:SetSize(w, h)
	paint(button)

	button:RegisterForClicks("AnyUp")
	button:SetScript("OnClick", function() AG:Toggle() end)
	button:SetScript("OnEnter", showTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)

	self.microButton = button
	placeSoon(button, menu)
	-- Follow the bar when Blizzard re-lays it out (Edit Mode, buttons shown or hidden).
	-- A post-hook runs after Blizzard's code and only moves our frame, so it adds no taint.
	if menu.Layout then
		hooksecurefunc(menu, "Layout", function() place(button, menu) end)
	end
	self:UpdateMicroButton()
end

-- Diagnostics for /ag micro: where our button is, what it sits under, and how Blizzard's
-- own (hidden) Adventure Guide button is set up. Reads only; changes nothing.
local function where(f)
	if not f then return "missing" end
	local l, b = f:GetLeft(), f:GetBottom()
	local parent = f:GetParent()
	return string.format("%s at %s,%s size %dx%d, %s, %s level %d, parent %s",
		f:IsVisible() and "visible" or (f:IsShown() and "shown but parent hidden" or "hidden"),
		l and string.format("%d", l) or "?", b and string.format("%d", b) or "?",
		f:GetWidth() or 0, f:GetHeight() or 0, string.format("scale %.2f", f:GetEffectiveScale()),
		f:GetFrameStrata() or "?", f:GetFrameLevel() or 0,
		parent and (parent:GetName() or "unnamed") or "none")
end

function AG:MicroReport()
	local lines = {}
	local menu = MicroMenu
	lines[#lines + 1] = "Our button: " .. where(self.microButton)
	lines[#lines + 1] = "MicroMenu: " .. where(menu)
	lines[#lines + 1] = "Character button: " .. where(CharacterMicroButton)
	lines[#lines + 1] = "Collections button: " .. where(CollectionsMicroButton)
	if menu then
		local first, last = barEnds(menu, self.microButton)
		lines[#lines + 1] = string.format("Bar ends: %s .. %s",
			first and (first:GetName() or "?") or "none", last and (last:GetName() or "?") or "none")
	end
	local ej = EJMicroButton
	if ej then
		lines[#lines + 1] = string.format("EJMicroButton: %s, layoutIndex %s, ignoreInLayout %s, enabled %s",
			where(ej), tostring(ej.layoutIndex), tostring(ej.ignoreInLayout), tostring(ej:IsEnabled()))
	else
		lines[#lines + 1] = "EJMicroButton: missing"
	end
	lines[#lines + 1] = string.format("Screen width %d.", UIParent:GetWidth() or 0)
	return lines
end

-- Pressed while the guide is open, like Blizzard's own micro buttons.
function AG:UpdateMicroButton()
	local open = self.frame and self.frame:IsShown()
	local button = self.microButton
	if not button then return end
	button:SetButtonState(open and "PUSHED" or "NORMAL", open)
	if button.SetPressedLook then button:SetPressedLook(open or false) end
end
