

-- AUTO DISTRACT - UPDATED VERSION
-- Client-side testing for an experience you own or are authorized to test.
-- Noclip and CFrame movement remain client-side and cannot override server rules.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
if not player then return end

local playerGui = player:WaitForChild("PlayerGui")

-- SETTINGS
local FLOOR_CHECK_DELAY = 0.5
local ENCOUNTER_DELAY = 3
local ENCOUNTER_VISIT_TIME = 0.5
local HIDE_GLIDE_TIME = 1.2
local ENCOUNTER_HEIGHT = 25

-- STATE
local safeHide = false
local autoEncounter = false
local manualNoclip = false
local detectedFloor = nil

local hiddenObject = nil
local hiddenCFrame = nil
local autoStartPending = false
local encounterBusy = false
local running = true

local originalCollisions = {}

-- TWISTED NAMES
local twistedNames = {
    "Boxten", "Brusha", "Cosmo", "Eggson", "Looey",
    "Poppy", "Ribecca", "Rudie", "Shrimpo", "Tisha",
    "Yatta", "Brightney", "Connie", "Finn", "Flyte",
    "Ginger", "Razzle", "Dazzle", "Rodger",
    "Soulvester", "Teagan", "Toodles", "Blot",
    "Coal", "Cocoa", "Eclipse", "Flutter", "Gigi",
    "Glisten", "Goob", "Scraps", "Squirm", "Waxwell",
    "Astro", "Bassie", "Bobette", "Gourdy",
    "Pebble", "Shelly", "Sprout", "Vee",
    "Dandy", "Dyle", "Dessa", "Dioda"
}

local twistedLookup = {}

for _, name in ipairs(twistedNames) do
    twistedLookup[string.lower(name)] = true
end

-- CHARACTER
local function getCharacter()
    return player.Character
end

local function getRoot()
    local char = getCharacter()
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end

-- GUI
local oldGui = playerGui:FindFirstChild("AutoDistractGUI")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AutoDistractGUI"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(290, 300)
frame.Position = UDim2.new(0.04, 0, 0.3, 0)
frame.BackgroundColor3 = Color3.fromRGB(28, 20, 38)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(130, 75, 150)
stroke.Thickness = 1.5
stroke.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 42)
title.BackgroundTransparency = 1
title.Text = "AUTO DISTRACT"
title.TextColor3 = Color3.fromRGB(255, 90, 110)
title.TextSize = 20
title.Font = Enum.Font.GothamBold
title.Parent = frame

local floorLabel = Instance.new("TextLabel")
floorLabel.Size = UDim2.new(1, -20, 0, 25)
floorLabel.Position = UDim2.fromOffset(10, 43)
floorLabel.BackgroundTransparency = 1
floorLabel.Text = "Floor: Waiting..."
floorLabel.TextColor3 = Color3.fromRGB(220, 210, 230)
floorLabel.TextSize = 13
floorLabel.Parent = frame

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 35)
status.Position = UDim2.fromOffset(10, 70)
status.BackgroundTransparency = 1
status.Text = "Ready"
status.TextColor3 = Color3.fromRGB(190, 180, 200)
status.TextSize = 12
status.TextWrapped = true
status.Parent = frame

local function makeButton(text, y)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -30, 0, 38)
    button.Position = UDim2.fromOffset(15, y)
    button.BackgroundColor3 = Color3.fromRGB(65, 45, 80)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 13
    button.Font = Enum.Font.GothamBold
    button.Text = text
    button.Parent = frame

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 7)
    c.Parent = button

    return button
end

local hideButton = makeButton("Safe Hide: OFF", 115)
local encounterButton = makeButton("Auto Encounter: OFF", 160)
local noclipButton = makeButton("Noclip: OFF", 205)
local stopButton = makeButton("STOP ALL", 250)

local function updateButtons()
    hideButton.Text = "Safe Hide: " .. (safeHide and "ON" or "OFF")
    encounterButton.Text = "Auto Encounter: " ..
        (autoEncounter and "ON" or "OFF")
    noclipButton.Text = "Noclip: " ..
        (manualNoclip and "ON" or "OFF")

    hideButton.BackgroundColor3 = safeHide
        and Color3.fromRGB(45, 125, 85)
        or Color3.fromRGB(65, 45, 80)

    encounterButton.BackgroundColor3 = autoEncounter
        and Color3.fromRGB(45, 125, 85)
        or Color3.fromRGB(65, 45, 80)

    noclipButton.BackgroundColor3 = manualNoclip
        and Color3.fromRGB(45, 125, 85)
        or Color3.fromRGB(65, 45, 80)
end

-- DRAGGABLE GUI
local dragging = false
local dragStart
local startPosition

title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = frame.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- NOCLIP
-- Client-side only: the server may still enforce collisions.
local function setNoclip(enabled)
    local char = getCharacter()
    if not char then return end

    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if enabled then
                if originalCollisions[part] == nil then
                    originalCollisions[part] = part.CanCollide
                end
                part.CanCollide = false
            else
                local oldValue = originalCollisions[part]
                if oldValue ~= nil then
                    part.CanCollide = oldValue
                    originalCollisions[part] = nil
                end
            end
        end
    end
end

local function shouldNoclip()
    return safeHide or manualNoclip
end

-- Reapply locally every simulation step and to newly-added character parts.
-- This cannot override server-authoritative collision or movement checks.
RunService.Stepped:Connect(function()
    if running and shouldNoclip() then
        setNoclip(true)
    end
end)

local function hookCharacter(char)
    char.DescendantAdded:Connect(function(part)
        if part:IsA("BasePart") and shouldNoclip() then
            if originalCollisions[part] == nil then
                originalCollisions[part] = part.CanCollide
            end
            part.CanCollide = false
        end
    end)
    task.defer(function()
        if shouldNoclip() then setNoclip(true) end
    end)
end

if player.Character then hookCharacter(player.Character) end
player.CharacterAdded:Connect(hookCharacter)

-- MOVEMENT HELPERS
local function stopVelocity()
    local root = getRoot()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
end

local function glideTo(target, duration)
    local root = getRoot()
    if not root then return false end

    -- Noclip is enabled before movement.
    setNoclip(shouldNoclip())

    local tween = TweenService:Create(
        root,
        TweenInfo.new(
            duration,
            Enum.EasingStyle.Sine,
            Enum.EasingDirection.InOut
        ),
        {CFrame = target}
    )

    tween:Play()
    local result = tween.Completed:Wait()

    stopVelocity()

    return result == Enum.PlaybackState.Completed
end

-- DIRECT RETURN WITH VERIFICATION
local function returnToHide()
    if not hiddenObject or not hiddenObject.Parent then
        return false
    end

    if not hiddenCFrame then
        return false
    end

    local root = getRoot()
    if not root then return false end

    setNoclip(true)

    -- Retry the return movement if the first attempt fails.
    for attempt = 1, 4 do
        root = getRoot()
        if not root then return false end

        root.CFrame = hiddenCFrame
        stopVelocity()

        task.wait(0.2)

        root = getRoot()
        if root and
            (root.Position - hiddenCFrame.Position).Magnitude < 4 then
            return true
        end
    end

    return false
end

-- FIND A COVERED PHYSICAL OBJECT
local function isElevatorObject(object)
    local node = object
    while node and node ~= workspace do
        local name = string.lower(node.Name)
        if string.find(name, "elevator", 1, true)
            or string.find(name, "lift", 1, true) then
            return true
        end
        node = node.Parent
    end
    return false
end

local function hasNearbyCover(object)
    -- Reject objects sitting in a wide-open area. Check four horizontal
    -- directions for nearby map geometry, excluding the candidate itself.
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local exclusions = {object}
    local char = getCharacter()
    if char then table.insert(exclusions, char) end
    params.FilterDescendantsInstances = exclusions
    params.IgnoreWater = true

    local directions = {
        Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0),
        Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
    }
    local blocked = 0
    local origin = object.Position
    local half = object.Size * 0.5

    for _, direction in ipairs(directions) do
        local extent = math.abs(direction.X) * half.X
            + math.abs(direction.Z) * half.Z
        local startPosition = origin + direction * (extent + 0.25)
        local result = workspace:Raycast(startPosition, direction * 12, params)
        if result then blocked += 1 end
    end

    return blocked >= 2
end

local function findNearestObject()
    local root = getRoot()
    if not root then return nil end

    local nearest = nil
    local nearestDistance = math.huge
    local char = getCharacter()

    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("BasePart") and object.Parent
            and (object.CanCollide or object.CanQuery)
            and object ~= root
            and not (char and object:IsDescendantOf(char))
            and not isElevatorObject(object) then

            local size = object.Size
            local largest = math.max(size.X, size.Y, size.Z)
            local smallest = math.min(size.X, size.Y, size.Z)

            if smallest >= 2 and largest <= 40 then
                local isCharacterPart = false
                local ancestor = object.Parent
                while ancestor and ancestor ~= workspace do
                    if ancestor:FindFirstChildOfClass("Humanoid") then
                        isCharacterPart = true
                        break
                    end
                    ancestor = ancestor.Parent
                end

                if not isCharacterPart then
                    local distance = (root.Position - object.Position).Magnitude
                    if distance < nearestDistance and hasNearbyCover(object) then
                        nearestDistance = distance
                        nearest = object
                    end
                end
            end
        end
    end

    return nearest
end

-- SAFE HIDE: place the root at the physical object's centre, not above it.
local function findAndEnterHide()
    local object = findNearestObject()
    if not object or not object.Parent then return false end

    hiddenObject = object
    hiddenCFrame = nil
    setNoclip(true)
    status.Text = "Entering covered hiding object..."

    local target = object.CFrame
    local success = glideTo(target, HIDE_GLIDE_TIME)
    local root = getRoot()
    if not success or not root or not object.Parent then
        hiddenObject = nil
        return false
    end

    -- Verify the server has not immediately corrected the local movement.
    -- A client-side position check cannot prove the game considers this safe.
    local function rootIsInside(part, characterRoot)
        if not part or not part.Parent or not characterRoot then return false end
        local localPosition = part.CFrame:PointToObjectSpace(characterRoot.Position)
        local half = part.Size * 0.5
        local margin = 0.75
        return math.abs(localPosition.X) <= half.X + margin
            and math.abs(localPosition.Y) <= half.Y + margin
            and math.abs(localPosition.Z) <= half.Z + margin
    end

    if not rootIsInside(object, root) then
        hiddenObject = nil
        hiddenCFrame = nil
        status.Text = "Could not enter object - retrying..."
        return false
    end

    task.wait(0.6)
    root = getRoot()
    if not rootIsInside(object, root) then
        hiddenObject = nil
        hiddenCFrame = nil
        status.Text = "Position was corrected - retrying..."
        return false
    end

    hiddenCFrame = root.CFrame
    status.Text = "Position held inside object (local check)."
    return true
end

task.spawn(function()
    while running do
        if safeHide and not encounterBusy then
            if not hiddenObject or not hiddenObject.Parent then
                hiddenObject = nil
                hiddenCFrame = nil

                status.Text = "Searching for a covered hiding object..."

                if not findAndEnterHide() then
                    status.Text = "No covered spot yet - searching again..."
                    task.wait(1.2)
                end
            else
                -- Keep noclip active while hiding.
                setNoclip(true)
                if not hasNearbyCover(hiddenObject) then
                    hiddenObject = nil
                    hiddenCFrame = nil
                    status.Text = "Hiding spot exposed - finding another..."
                end
            end
        end

        task.wait(0.4)
    end
end)

-- TWISTED DETECTION
local function isTwisted(model)
    if not model:IsA("Model") then return false end

    if CollectionService:HasTag(model, "Twisted") then
        return true
    end

    local strippedName =
        string.match(string.lower(model.Name), "^twisted%s+(.+)$")

    return strippedName ~= nil and twistedLookup[strippedName] == true
end

local function getTwistedPart(model)
    return model:FindFirstChild("HumanoidRootPart")
        or model.PrimaryPart
        or model:FindFirstChild("Head")
        or model:FindFirstChildWhichIsA("BasePart", true)
end

local function getTwisteds()
    local found = {}

    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("Model") and isTwisted(object) then
            local part = getTwistedPart(object)

            if part and part:IsA("BasePart") then
                table.insert(found, {
                    model = object,
                    part = part
                })
            end
        end
    end

    return found
end

-- AUTO ENCOUNTER
local function visitTwisted(twisted)
    if not safeHide or not autoEncounter then
        return
    end

    if not hiddenObject or not hiddenObject.Parent or not hiddenCFrame then
        status.Text = "No saved hiding position!"
        return
    end

    local root = getRoot()
    local part = twisted.part

    if not root or not part or not part.Parent then
        return
    end

    encounterBusy = true

    -- Save the original hiding position for this visit.
    local savedHidePosition = hiddenCFrame

    setNoclip(true)
    status.Text = "Visiting " .. twisted.model.Name

    -- Move higher above the Twisted to reduce contact with its hitbox.
    -- This remains a client-side CFrame change; the server may correct it.
    local encounterPosition = part.Position + Vector3.new(0, ENCOUNTER_HEIGHT, 0)
    root.CFrame = CFrame.lookAt(encounterPosition, part.Position)
    stopVelocity()

    task.wait(ENCOUNTER_VISIT_TIME)

    -- Always attempt to return before the next visit.
    status.Text = "Returning to hiding position..."

    local returned = false

    for attempt = 1, 4 do
        root = getRoot()
        if not root then break end

        root.CFrame = savedHidePosition
        stopVelocity()

        task.wait(0.2)

        root = getRoot()

        if root and
            (root.Position - savedHidePosition.Position).Magnitude < 4 then
            returned = true
            break
        end
    end

    encounterBusy = false

    if returned then
        status.Text = "Returned to hiding position!"
    else
        status.Text = "Return failed - stopping encounters!"
        autoEncounter = false
        updateButtons()
    end
end

task.spawn(function()
    while running do
        if autoEncounter and safeHide and hiddenObject
            and hiddenObject.Parent and hiddenCFrame
            and not encounterBusy then

            local twisteds = getTwisteds()

            if #twisteds == 0 then
                status.Text = "Waiting for Twisteds..."
                task.wait(1)
            else
                for _, twisted in ipairs(twisteds) do
                    if not autoEncounter or not safeHide then
                        break
                    end

                    if hiddenObject and hiddenObject.Parent then
                        visitTwisted(twisted)
                    else
                        autoEncounter = false
                        updateButtons()
                        break
                    end

                    task.wait(ENCOUNTER_DELAY)
                end
            end
        else
            task.wait(0.2)
        end
    end
end)

-- FLOOR DETECTION
-- Scan PlayerGui and CoreGui because some experiences place HUDs in either.
local function getDisplayedFloor()
    local roots = {playerGui}
    local ok, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and coreGui then table.insert(roots, coreGui) end

    for _, guiRoot in ipairs(roots) do
        local okItems, items = pcall(function()
            return guiRoot:GetDescendants()
        end)
        if okItems and items then
            for _, item in ipairs(items) do
                if item:IsA("TextLabel") or item:IsA("TextButton")
                    or item:IsA("TextBox") then
                    local okText, rawText = pcall(function() return item.Text end)
                    if okText and type(rawText) == "string" then
                        local text = string.upper(rawText)
                        text = string.gsub(text, "<[^>]->", "")
                        local number = string.match(text, "FLOOR%s*[:%-]?%s*(%d+)")
                        if number then return tonumber(number) end
                    end
                end
            end
        end
    end
    return nil
end

local function onNewFloor(floorNumber)
    detectedFloor = floorNumber

    floorLabel.Text = "Floor: " .. tostring(floorNumber)
    status.Text = "New floor detected!"

    autoEncounter = false
    hiddenObject = nil
    hiddenCFrame = nil

    safeHide = true
    autoStartPending = true
    setNoclip(true)

    updateButtons()

    print("New floor:", floorNumber)
end

task.spawn(function()
    while running do
        local floorNumber = getDisplayedFloor()

        if floorNumber and (
            detectedFloor == nil or floorNumber > detectedFloor
        ) then
            onNewFloor(floorNumber)
        end

        task.wait(FLOOR_CHECK_DELAY)
    end
end)

-- AUTOMATIC ENCOUNTER START
task.spawn(function()
    while running do
        if autoStartPending and safeHide
            and hiddenObject and hiddenObject.Parent
            and hiddenCFrame then

            autoStartPending = false
            task.wait(0.5)

            if safeHide and hiddenObject and hiddenObject.Parent then
                autoEncounter = true
                updateButtons()

                status.Text = "Auto Encounter started!"
                print("Encounter started on floor:", detectedFloor)
            end
        end

        task.wait(0.2)
    end
end)

-- BUTTONS
hideButton.MouseButton1Click:Connect(function()
    safeHide = not safeHide

    if safeHide then
        hiddenObject = nil
        hiddenCFrame = nil
        setNoclip(true)
        status.Text = "Safe Hide enabled..."
    else
        autoEncounter = false
        hiddenObject = nil
        hiddenCFrame = nil
        setNoclip(manualNoclip)
        status.Text = "Safe Hide disabled."
    end

    updateButtons()
end)

encounterButton.MouseButton1Click:Connect(function()
    if not autoEncounter then
        safeHide = true
        autoStartPending = false

        if not hiddenObject or not hiddenObject.Parent then
            hiddenObject = nil
            hiddenCFrame = nil
            status.Text = "Finding hiding position first..."
        else
            autoEncounter = true
            status.Text = "Auto Encounter enabled!"
        end
    else
        autoEncounter = false
        status.Text = "Auto Encounter disabled."
    end

    updateButtons()
end)

noclipButton.MouseButton1Click:Connect(function()
    manualNoclip = not manualNoclip
    setNoclip(shouldNoclip())
    updateButtons()
end)

stopButton.MouseButton1Click:Connect(function()
    safeHide = false
    autoEncounter = false
    manualNoclip = false
    autoStartPending = false

    hiddenObject = nil
    hiddenCFrame = nil

    setNoclip(false)
    updateButtons()

    status.Text = "All features stopped."
end)

-- RESPAWN HANDLING
player.CharacterAdded:Connect(function()
    hiddenObject = nil
    hiddenCFrame = nil
    originalCollisions = {}

    if safeHide then
        status.Text = "Respawned - finding hiding object..."
    end
end)

-- INITIALISE
updateButtons()
status.Text = "AutoDistract ready!"

print("AutoDistract updated successfully!")
