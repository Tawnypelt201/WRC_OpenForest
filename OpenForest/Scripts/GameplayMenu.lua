-- Native Gameplay selector, using the same widget and navigation as ForestCycle.
return function(mode,applyMode,log)
local function valid(o) return o and o:IsValid() end
local modes={"Off","On","Debug"}
local menus = {}
local row, delay = nil, 0
local function labelOption(option, value)
    for _, state in ipairs({"Normal", "Selected"}) do
        local title = option["mcGuiTextTitle" .. state]
        local choice = option["mcGuiTextOption" .. state]
        if valid(title) then title:SetText(FText("Open Forest")) end
        if valid(choice) then choice:SetText(FText(value)) end
    end
end

local function connectNavigation(panel, option)
    local scars = panel.mcGuiInjurySystem
    local connected
    for _, field in ipairs({"NavControls", "CurrentNav"}) do
        local nav = panel[field]
        local list = nav.ControlsNavigation
        local controls, anchor, existing = {}, nil, false
        list:ForEach(function(_, entry)
            local control = entry:get()
            assert(valid(control), "Invalid Gameplay navigation entry")
            controls[#controls + 1] = control
            if control:GetAddress() == scars:GetAddress() then anchor = #controls end
            if control:GetAddress() == option:GetAddress() then existing = true end
        end)
        if anchor then
            if not existing then
                -- Grow and verify the array before shifting any native entries.
                local count = #controls
                list[count + 1] = controls[count]
                assert(#list == count + 1, "Gameplay navigation array did not grow")
                for i = count, anchor + 2, -1 do list[i] = controls[i - 1] end
                list[anchor + 1] = option
                local checked = 0
                list:ForEach(function(_, entry)
                    checked = checked + 1
                    local expected = checked <= anchor and controls[checked]
                        or checked == anchor + 1 and option or controls[checked - 1]
                    assert(entry:get():GetAddress() == expected:GetAddress(), "Navigation order mismatch")
                end)
                log("Gameplay navigation " .. field .. " verified after Scars at index " .. (anchor + 1))
            end
            connected = nav
        end
    end
    assert(connected, "Scars missing from Gameplay navigation")
    return connected
end

local function updateMenu()
    local open = row and valid(row.option) and valid(row.popup) and row.popup:IsInViewport()
        and row.popup:IsVisible() and valid(row.panel) and row.panel:IsVisible()
    if row and row.pending and not open then
        local wanted = row.pending
        row.pending = nil
        applyMode(wanted)
    end
    if open then
        local selected = row.option.CanvasSelected:IsVisible()
        if row.nav and valid(row.nav.CurrentControl) then
            selected = row.nav.CurrentControl:GetAddress() == row.option:GetAddress()
        end
        if selected ~= row.selected then
            log("Gameplay selected=" .. tostring(selected))
            row.selected = selected
        end
        for _, input in ipairs(row.keys) do
            local held = row.player:IsInputKeyDown(input.key)
            local pressed = held or row.player:WasInputKeyJustPressed(input.key)
            if selected and pressed and not input.down then
                local current = row.pending or mode()
                local i = current == "Off" and 1 or current == "On" and 2 or 3
                row.pending = modes[(i - 1 + input.step) % 3 + 1]
            end
            input.down = pressed
        end
        local value = row.pending or mode()
        local title = row.option.mcGuiTextTitleNormal
        local choice = row.option.mcGuiTextOptionNormal
        if row.mode ~= value or title:GetText():ToString() ~= "Open Forest"
            or choice:GetText():ToString() ~= value then
            labelOption(row.option, value)
            row.mode = value
        end
        return
    end
    row = nil
    if delay > 0 then delay = delay - 1; return end
    delay = 6
    for address, cached in pairs(menus) do
        if not valid(cached.popup) then menus[address] = nil end
    end
    for _, popup in ipairs(FindAllOf("WBP_GuiPopupGameSettings_C") or {}) do
        if valid(popup) and popup:IsInViewport() then
            local cached = menus[popup:GetAddress()]
            if cached and valid(cached.option) then
                if cached.panel:IsVisible() then row = cached end
                return
            end
            local panel = popup.mcGuiPanelGameplay
            if valid(panel) and panel:IsVisible() and not cached then
                menus[popup:GetAddress()] = {popup=popup}
                local box = panel.mcGuiInjurySystem:GetParent()
                assert(box:IsA("/Script/UMG.VerticalBox"), "Unexpected Gameplay layout")
                local scars = panel.mcGuiInjurySystem
                local library = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
                local player = popup:GetOwningPlayer()
                assert(valid(player), "Settings player unavailable")
                local option = library:Create(player, scars:GetClass(), player)
                assert(valid(option) and valid(option.mcGuiTextTitleNormal)
                    and valid(option.mcGuiTextOptionNormal), "Native option labels unavailable")
                labelOption(option, mode())
                local slot = box:AddChildToVerticalBox(option)
                assert(valid(slot), "Gameplay row could not be added")
                row = {popup=popup, panel=panel, option=option, player=player, keys={}}
                menus[popup:GetAddress()] = row
                for _, name in ipairs({"Left", "Right", "Enter", "Gamepad_DPad_Left", "Gamepad_DPad_Right"}) do
                    table.insert(row.keys, {key={KeyName=FName(name)}, step=name:find("Left") and -1 or 1})
                end
                -- Construction can reset text when the widget joins the panel.
                labelOption(option, mode())
                local pad = scars.Slot.Padding
                slot:SetPadding({Left=pad.Left,Top=0,Right=pad.Right,Bottom=pad.Bottom})
                slot:SetHorizontalAlignment(scars.Slot.HorizontalAlignment)
                slot:SetVerticalAlignment(scars.Slot.VerticalAlignment)
                -- Preserve trailing widgets and their slot settings, including hidden spacers.
                local tail, pastScars = {}, false
                for i = 0, box:GetChildrenCount() - 2 do
                    local child = box:GetChildAt(i)
                    if pastScars then
                        local sl = child.Slot
                        local margin, size = sl.Padding, sl.Size
                        tail[#tail+1] = {child=child, h=sl.HorizontalAlignment, v=sl.VerticalAlignment,
                            pad={Left=margin.Left, Top=margin.Top, Right=margin.Right, Bottom=margin.Bottom},
                            size={Value=size.Value, SizeRule=size.SizeRule}}
                    end
                    if child:GetAddress() == scars:GetAddress() then pastScars = true end
                end
                for _, item in ipairs(tail) do
                    box:RemoveChild(item.child)
                    local sl = box:AddChildToVerticalBox(item.child)
                    sl:SetPadding(item.pad)
                    sl:SetSize(item.size)
                    sl:SetHorizontalAlignment(item.h)
                    sl:SetVerticalAlignment(item.v)
                end
                local ok, nav = pcall(connectNavigation, panel, option)
                if ok then row.nav = nav else log("Gameplay navigation error: " .. tostring(nav)) end
                local styled, why = pcall(function()
                    slot:SetSize({Value=1, SizeRule=0})
                    option:SetRenderTransformPivot(scars.RenderTransformPivot)
                    option:SetRenderTransform(scars.RenderTransform)
                end)
                if not styled then log("Gameplay layout copy: " .. tostring(why)) end
                log("Gameplay row added: " .. mode())
                return
            end
        end
    end
end

LoopInGameThreadWithDelay(16, function()
    local ok, err = pcall(updateMenu)
    if not ok then
        log("Gameplay row error: " .. tostring(err))
        row = nil
    end
end)

end
