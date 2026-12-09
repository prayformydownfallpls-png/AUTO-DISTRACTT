
-- FLOOR DETECTION
-- Detects FLOOR 1, FLOOR 2, FLOOR 18, etc.
-- Only activates when the floor number increases.

local function getDisplayedFloor()
    local playerGui = player:FindFirstChild("PlayerGui")
    if not playerGui then return nil end

    for _, item in ipairs(playerGui:GetDescendants()) do
        if item:IsA("TextLabel")
            or item:IsA("TextButton")
            or item:IsA("TextBox") then

            local text = string.upper(item.Text)

            local number = string.match(
                text,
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

    -- Stop previous encounter cycle
    autoEncounter = false

    -- Reset hiding object
    hiddenObject = nil

    -- Enable Safe Hide
    safeHide = true

    -- Wait for a new hiding object
    autoStartPending = true

    updateButtons()

    print("New floor detected:", floorNumber)
end

-- FLOOR SCANNER

task.spawn(function()
    while true do

        local floorNumber = getDisplayedFloor()

        if floorNumber then

            if detectedFloor == nil then
                onNewFloor(floorNumber)

            elseif floorNumber > detectedFloor then
                onNewFloor(floorNumber)
            end

        end

        task.wait(FLOOR_CHECK_DELAY)
    end
end)

-- AUTOMATIC ENCOUNTER START

task.spawn(function()
    while true do

        if autoStartPending
            and safeHide
            and hiddenObject
            and hiddenObject.Parent then

            autoStartPending = false

            task.wait(0.5)

            if safeHide and hiddenObject and hiddenObject.Parent then

                autoEncounter = true

                updateButtons()

                status.Text = "Auto Encounter started!"

                print("Auto Encounter enabled for floor:", detectedFloor)
            end
        end

        task.wait(0.2)
    end
end)
