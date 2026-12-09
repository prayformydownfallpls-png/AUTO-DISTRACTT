
--[[
    AUTODISTRACT
    Client-side testing script for your own Roblox game.
]]

-- SERVICES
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
local ENCOUNTER_VISIT_TIME = 0.2
local HIDE_GLIDE_TIME = 1.2
local ENCOUNTER_HEIGHT = 10

-- STATE
local safeHide = false
local autoEncounter = false
local manualNoclip = false
local noclipActive = false

local detectedFloor = nil
local hiddenObject = nil
local hiddenCFrame = nil
local autoStartPending = false

local character = player.Character
local originalCollisions = {}
local running = true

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

-- CHARACTER HELPERS
local function getCharacter()
    character = player.Character
    return character
end

local function getRoot()
    local char = getCharacter()
    if not char then return nil end

    return char:FindFirstChild("HumanoidRootPart")
end

player.CharacterAdded:Connect(function(newCharacter)
    character = newCharacter
    originalCollisions = {}
    hiddenObject = nil
    hiddenCFrame = nil
end)

-- GUI
local oldGui = playerGui:FindFirstChild("AutoDistractGUI")
if oldGui then
    oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "AutoDistractGUI"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 290, 0, 300)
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
floorLabel.Position = UDim2.new(0, 10, 0, 43)
floorLabel.BackgroundTransparency = 1
floorLabel.Text = "Floor: Waiting..."
floorLabel.TextColor3 = Color3.fromRGB(220, 210, 230)
floorLabel.TextSize = 13
floorLabel.Font = Enum.Font.Gotham
floorLabel.Parent = frame

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 35)
status.Position = UDim2.new(0, 10, 0, 70)
status.BackgroundTransparency = 1
status.Text = "Status: Ready"
status.TextColor3 = Color3.fromRGB(190, 180, 200)
status.TextSize = 12
status.Font = Enum.Font.Gotham
status.TextWrapped = true
status.Parent = frame

local function makeButton(text, y)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -30, 0, 38)
    button.Position = UDim2.new(0, 15, 0, y)
    button.BackgroundColor3 = Color3.fromRGB(65, 45, 80)
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.TextSize = 13
    button.Font = Enum.Font.GothamBold
    button.Text = text
    button.AutoButtonColor = true
    button.Parent = frame

    local buttonCorner = Instance.new("UICorner")
    buttonCorner.CornerRadius = UDim.new(0, 7)
    buttonCorner.Parent = button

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
local function setNoclip(enabled)
    noclipActive = enabled

    local char = getCharacter()
    if not char then return end

    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if enabled then
                if originalCollisions[part] == nil then
                    originalCollisions[part] = part.CanCollide
                end
                part.CanCollide = false
            elseif originalCollisions[part] ~= nil then
                part.CanCollide = originalCollisions[part]
                originalCollisions[part] = nil
            end
        end
    end
end

RunService.Stepped:Connect(function()
    if not running then return end

    setNoclip(safeHide or manualNoclip)
end)

-- GLIDE MOVEMENT
local function glideTo(targetCFrame, duration)
    local root = getRoot()
    if not root then return false end

    local tween = TweenService:Create(
        root,
        TweenInfo.new(
            duration,
            Enum.EasingStyle.Sine,
            Enum.EasingDirection.InOut
        ),
        {CFrame = targetCFrame}
    )

    tween:Play()
    tween.Completed:Wait()

    return true
end

-- FIND A SUITABLE PHYSICAL OBJECT
local function findNearestObject()
    local root = getRoot()
    if not root then return nil end

    local nearest = nil
    local nearestDistance = math.huge
    local char = getCharacter()

    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("BasePart")
            and object.Parent
            and object.CanQuery
            and object ~= root
            and not (char and object:IsDescendantOf(char)) then

            -- Avoid tiny pieces and enormous map surfaces.
            local size = object.Size
            local largest = math.max(size.X, size.Y, size.Z)
            local smallest = math.min(size.X, size.Y, size.Z)

            if smallest >= 2 and largest <= 40 then
                local belongsToCharacter = false

                local ancestor = object.Parent
                while ancestor and ancestor ~= workspace do
                    if ancestor:FindFirstChildOfClass("Humanoid") then
                        belongsToCharacter = true
                        break
                    end
                    ancestor = ancestor.Parent
                end

                if not belongsToCharacter then
                    local distance =
                        (root.Position - object.Position).Magnitude

                    if distance < nearestDistance then
                        nearestDistance = distance
                        nearest = object
                    end
                end
            end
        end
    end

    return nearest
end

-- SAFE HIDE LOOP
task.spawn(function()
    while running do
        if safeHide then
            local root = getRoot()

            if root then
                if not hiddenObject or not hiddenObject.Parent then
                    hiddenObject = nil
                    hiddenCFrame = nil

                    status.Text = "Searching for a hiding object..."

                    local object = findNearestObject()

                    if object and object.Parent then
                        hiddenObject = object

                        -- Glide into the middle of the object's hitbox.
                        local target = object.CFrame

                        glideTo(target, HIDE_GLIDE_TIME)

                        root = getRoot()
                        if root and hiddenObject and hiddenObject.Parent then
                            hiddenCFrame = root.CFrame
                            status.Text = "Hidden inside object!"
                        end
                    end
                end
            end
        end

        task.wait(0.5)
    end
end)

-- FIND TWISTED MODELS
local function isTwisted(model)
    if not model:IsA("Model") then return false end

    if CollectionService:HasTag(model, "Twisted") then
        return true
    end

    local name = string.lower(model.Name)
    local strippedName = string.match(name, "^twisted%s+(.+)$")

    if strippedName and twistedLookup[strippedName] then
        return true
    end

    return false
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

-- AUTO ENCOUNTER LOOP
task.spawn(function()
    while running do
        if autoEncounter and safeHide and hiddenObject
            and hiddenObject.Parent and hiddenCFrame then

            local twisteds = getTwisteds()

            if #twisteds == 0 then
                status.Text = "Waiting for Twisteds..."
                task.wait(1)
            else
                for _, twisted in ipairs(twisteds) do
                    if not running or not autoEncounter or not safeHide then
                        break
                    end

                    local root = getRoot()
                    local part = twisted.part

                    if root and part and part.Parent
                        and hiddenObject and hiddenObject.Parent then

                        local encounterPosition =
                            part.Position + Vector3.new(0, ENCOUNTER_HEIGHT, 0)

                        -- Visit the Twisted.
                        root.CFrame = CFrame.new(encounterPosition)

                        task.wait(ENCOUNTER_VISIT_TIME)

                        -- Return to the hiding position.
                        root = getRoot()

                        if root and hiddenCFrame then
                            root.CFrame = hiddenCFrame
                        end
                    end

                    task.wait(ENCOUNTER_DELAY)
                end
            end
        else
            task.wait(0.3)
        end
    end
end)

-- FLOOR DETECTION
local function getDisplayedFloor()
    for _, item in ipairs(playerGui:GetDescendants()) do
        if item:IsA("TextLabel")
            or item:IsA("TextButton")
            or item:IsA("TextBox") then

            local number = string.match(
                string.upper(item.Text),
                "FLOOR%s*(%d+)"
            )

            if number then
                return tonumber(number)
            end
        end
    end

    return nil
end

-- NEW FLOOR HANDLER
local function onNewFloor(floorNumber)
    detectedFloor = floorNumber

    floorLabel.Text = "Floor: " .. tostring(floorNumber)
    status.Text = "New floor detected!"

    autoEncounter = false
    hiddenObject = nil
    hiddenCFrame = nil

    safeHide = true
    autoStartPending = true

    updateButtons()

    print("AutoDistract: New floor detected:", floorNumber)
end

-- FLOOR SCANNER
task.spawn(function()
    while running do
        local floorNumber = getDisplayedFloor()

        if floorNumber then
            if detectedFloor == nil
                or floorNumber > detectedFloor then
                onNewFloor(floorNumber)
            end
        end

        task.wait(FLOOR_CHECK_DELAY)
    end
end)

-- AUTOMATIC ENCOUNTER START
task.spawn(function()
    while running do
        if autoStartPending
            and safeHide
            and hiddenObject
            and hiddenObject.Parent
            and hiddenCFrame then

            autoStartPending = false

            task.wait(0.5)

            if safeHide and hiddenObject and hiddenObject.Parent then
                autoEncounter = true

                updateButtons()
                status.Text = "Auto Encounter started!"

                print(
                    "AutoDistract: Encounter enabled on floor:",
                    detectedFloor
                )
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
        status.Text = "Searching for a hiding object..."
    else
        autoEncounter = false
        hiddenObject = nil
        hiddenCFrame = nil
        status.Text = "Safe Hide disabled."
    end

    updateButtons()
end)

encounterButton.MouseButton1Click:Connect(function()
    autoEncounter = not autoEncounter

    if autoEncounter then
        safeHide = true
        autoStartPending = false
        status.Text = "Waiting for hiding position..."
    else
        status.Text = "Auto Encounter disabled."
    end

    updateButtons()
end)

noclipButton.MouseButton1Click:Connect(function()
    manualNoclip = not manualNoclip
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

-- INITIALISE
updateButtons()

status.Text = "AutoDistract ready!"
print("AutoDistract loaded successfully!")
