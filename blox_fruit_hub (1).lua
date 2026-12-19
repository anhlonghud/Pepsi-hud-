--[[ Blox Fruits Hub V1.0.0 | Rayfield | Menu tiếng Việt ]]
local VERSION = "V1.0.1"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VIM = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local mouse = LocalPlayer:GetMouse()

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

----------------------------------------------------------------
-- Cài đặt
----------------------------------------------------------------
local S = {
    farm = false, mastery = false, bring = true,
    speed = 250, height = 10,
    longAtk = true, atkRange = 150,
    weaponKind = "Melee", masteryKind = "Blox Fruit", hpPct = 30,
    aim = false, aimRange = 400, aimMode = "Cả hai",
    aimOverride = nil, curTarget = nil,
    espPlayer = false, espFruit = false, autoFruit = false, water = false,
}
local KIND = {
    ["Cận chiến"] = "Melee", ["Kiếm"] = "Sword",
    ["Súng"] = "Gun", ["Trái ác quỷ"] = "Blox Fruit",
}

----------------------------------------------------------------
-- Hàm tiện ích
----------------------------------------------------------------
local function hrp() local c = LocalPlayer.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = LocalPlayer.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function alive(m)
    local h = m:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0 and m:FindFirstChild("HumanoidRootPart") and h
end
local function pick(o) return type(o) == "table" and o[1] or o end

LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

local currentTween
local function goTo(cf)
    local r = hrp(); if not r then return end
    local d = (r.Position - cf.Position).Magnitude
    if d < 60 then
        if currentTween then currentTween:Cancel() currentTween = nil end
        r.CFrame = cf
        return
    end
    if currentTween then currentTween:Cancel() end
    currentTween = TweenService:Create(r, TweenInfo.new(d / S.speed, Enum.EasingStyle.Linear), {CFrame = cf})
    currentTween:Play()
end

local function equip(kind)
    local c, h = LocalPlayer.Character, hum()
    if not c or not h then return end
    local cur = c:FindFirstChildOfClass("Tool")
    if cur and cur.ToolTip == kind then return cur end
    for _, t in ipairs(LocalPlayer.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == kind then h:EquipTool(t) return t end
    end
end

local function click()
    local t = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
    if t then pcall(function() t:Activate() end) end
    VirtualUser:ClickButton1(Vector2.new(900, 500))
end

local function pressKey(key)
    VIM:SendKeyEvent(true, key, false, game)
    task.wait(0.05)
    VIM:SendKeyEvent(false, key, false, game)
end

----------------------------------------------------------------
-- Noclip + giữ lơ lửng khi đang farm / lụm trái
----------------------------------------------------------------
RunService.Stepped:Connect(function()
    local active = S.farm or S.mastery or S.autoFruit
    local c, r = LocalPlayer.Character, hrp()
    if not c or not r then return end
    if active then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
        if not r:FindFirstChild("HubBV") then
            local bv = Instance.new("BodyVelocity")
            bv.Name = "HubBV"; bv.Velocity = Vector3.zero
            bv.MaxForce = Vector3.new(1e5, 1e5, 1e5); bv.Parent = r
        end
    else
        local bv = r:FindFirstChild("HubBV")
        if bv then bv:Destroy() end
    end
end)

----------------------------------------------------------------
-- Tìm quái / spawn
----------------------------------------------------------------
local levelByName = {}
local function mobLevel(m)
    local h = m:FindFirstChildOfClass("Humanoid")
    local n = (h and h.DisplayName ~= "" and h.DisplayName) or m.Name
    return tonumber(n:match("%[Lv%. (%d+)%]"))
end

local function pickMob()
    local folder = workspace:FindFirstChild("Enemies")
    local r = hrp()
    if not folder or not r then return end
    local lvl = LocalPlayer.Data.Level.Value
    local best, bl, bd = nil, -1, math.huge
    for _, m in ipairs(folder:GetChildren()) do
        if alive(m) and not m.Name:find("Boss") then
            local l = mobLevel(m)
            if l then
                levelByName[m.Name] = l
                if l <= lvl then
                    local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
                    if l > bl or (l == bl and d < bd) then best, bl, bd = m, l, d end
                end
            end
        end
    end
    return best
end

local function pickSpawn()
    local sp = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("EnemySpawns")
    local r = hrp()
    if not sp or not r then return end
    local lvl = LocalPlayer.Data.Level.Value
    local best, bl, bd = nil, -1, math.huge
    for _, s in ipairs(sp:GetChildren()) do
        if s:IsA("BasePart") then
            local l = levelByName[s.Name] or 0
            if l <= lvl then
                local d = (s.Position - r.Position).Magnitude
                if l > bl or (l == bl and d < bd) then best, bl, bd = s, l, d end
            end
        end
    end
    return best
end

local function bringMobs(mob)
    local folder = workspace:FindFirstChild("Enemies")
    local mr = mob.HumanoidRootPart
    pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
    for _, m in ipairs(folder:GetChildren()) do
        if m.Name == mob.Name and alive(m) and m ~= mob then
            local p = m.HumanoidRootPart
            if (p.Position - mr.Position).Magnitude < 300 then
                p.CFrame = mr.CFrame
                p.CanCollide = false
                m.Humanoid.WalkSpeed = 0
            end
        end
    end
end

----------------------------------------------------------------
-- Auto farm level + thông thạo
----------------------------------------------------------------
-- Đánh xa: gửi đòn đánh tới mọi quái trong tầm, không cần đứng sát
local function longAttack()
    if not S.longAtk then return end
    pcall(function()
        local r, folder = hrp(), workspace:FindFirstChild("Enemies")
        if not r or not folder then return end
        local net = game:GetService("ReplicatedStorage").Modules.Net
        local list = {}
        for _, m in ipairs(folder:GetChildren()) do
            if alive(m) and (m.HumanoidRootPart.Position - r.Position).Magnitude <= S.atkRange then
                table.insert(list, {m, m:FindFirstChild("Head") or m.HumanoidRootPart})
            end
        end
        if #list == 0 then return end
        net["RE/RegisterAttack"]:FireServer(0)
        net["RE/RegisterHit"]:FireServer(list[1][2], list)
    end)
end

local function attackNow()
    equip(S.weaponKind); click(); longAttack()
end

local skillKeys = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}
local keyIdx = 0

local function farmStep()
    local r, h = hrp(), hum()
    if not r or not h or h.Health <= 0 then return end
    local mob = pickMob()
    if not mob then
        S.aimOverride = nil
        local sp = pickSpawn()
        if sp then goTo(sp.CFrame * CFrame.new(0, 30, 0)) end
        return
    end
    local mr = mob.HumanoidRootPart
    S.aimOverride = mr
    if S.bring then bringMobs(mob) end
    goTo(CFrame.new(mr.Position + Vector3.new(0, S.height, 0), mr.Position))

    if S.mastery then
        local mh = mob.Humanoid
        local pct = mh.Health / mh.MaxHealth * 100
        if pct > S.hpPct then
            attackNow()
        else
            local t = equip(S.masteryKind)
            if S.masteryKind == "Gun" then
                click()
            elseif t then
                keyIdx = keyIdx % #skillKeys + 1
                pressKey(skillKeys[keyIdx])
            end
        end
    else
        attackNow()
    end
end

task.spawn(function()
    while task.wait(0.1) do
        if S.farm or S.mastery then
            pcall(farmStep)
        elseif S.aimOverride then
            S.aimOverride = nil
        end
    end
end)

----------------------------------------------------------------
-- Aim bot (silent aim: đổi vị trí chuột khi tung chiêu)
----------------------------------------------------------------
local function findAim()
    local r = hrp(); if not r then return end
    local best, bd = nil, S.aimRange
    if S.aimMode ~= "Quái" then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and alive(p.Character) then
                local d = (p.Character.HumanoidRootPart.Position - r.Position).Magnitude
                if d < bd then best, bd = p.Character.HumanoidRootPart, d end
            end
        end
    end
    if S.aimMode ~= "Người chơi" and workspace:FindFirstChild("Enemies") then
        for _, m in ipairs(workspace.Enemies:GetChildren()) do
            if alive(m) then
                local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
                if d < bd then best, bd = m.HumanoidRootPart, d end
            end
        end
    end
    return best
end

task.spawn(function()
    while task.wait(0.1) do
        S.curTarget = S.aim and findAim() or nil
    end
end)

if hookmetamethod and newcclosure and checkcaller then
    local old
    old = hookmetamethod(game, "__index", newcclosure(function(self, key)
        if self == mouse and not checkcaller() and (key == "Hit" or key == "Target") then
            local t = S.aimOverride or S.curTarget
            if t and t.Parent then
                if key == "Hit" then return t.CFrame end
                return t
            end
        end
        return old(self, key)
    end))
end

----------------------------------------------------------------
-- ESP
----------------------------------------------------------------
local function tag(part, id, text, color)
    local g = part:FindFirstChild(id)
    if not g then
        g = Instance.new("BillboardGui")
        g.Name = id; g.AlwaysOnTop = true
        g.Size = UDim2.new(0, 150, 0, 28)
        g.StudsOffset = Vector3.new(0, 3, 0)
        g.Adornee = part; g.Parent = part
        local t = Instance.new("TextLabel", g)
        t.Name = "T"; t.BackgroundTransparency = 1
        t.Size = UDim2.fromScale(1, 1); t.TextScaled = true
        t.Font = Enum.Font.GothamBold; t.TextStrokeTransparency = 0
    end
    g.T.Text = text; g.T.TextColor3 = color
end
local function untag(part, id)
    local g = part and part:FindFirstChild(id)
    if g then g:Destroy() end
end

task.spawn(function()
    while task.wait(0.5) do
        pcall(function()
            local r = hrp()
            for _, p in ipairs(Players:GetPlayers()) do
                local root = p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if root then
                    if S.espPlayer then
                        local d = r and math.floor((root.Position - r.Position).Magnitude) or 0
                        tag(root, "HubESP_P", p.Name .. " [" .. d .. "m]", Color3.fromRGB(255, 80, 80))
                    else
                        untag(root, "HubESP_P")
                    end
                end
            end
            for _, v in ipairs(workspace:GetChildren()) do
                if v:IsA("Tool") and v.Name:find("Fruit") and v:FindFirstChild("Handle") then
                    if S.espFruit then
                        local d = r and math.floor((v.Handle.Position - r.Position).Magnitude) or 0
                        tag(v.Handle, "HubESP_F", v.Name .. " [" .. d .. "m]", Color3.fromRGB(255, 220, 60))
                    else
                        untag(v.Handle, "HubESP_F")
                    end
                end
            end
        end)
    end
end)

----------------------------------------------------------------
-- Auto lụm trái
----------------------------------------------------------------
task.spawn(function()
    while task.wait(0.3) do
        if S.autoFruit then
            pcall(function()
                local r = hrp(); if not r then return end
                for _, v in ipairs(workspace:GetChildren()) do
                    if v:IsA("Tool") and v.Name:find("Fruit") and v:FindFirstChild("Handle") then
                        goTo(v.Handle.CFrame)
                        if firetouchinterest then
                            firetouchinterest(r, v.Handle, 0)
                            firetouchinterest(r, v.Handle, 1)
                        end
                        break
                    end
                end
            end)
        end
    end
end)

----------------------------------------------------------------
-- Đi trên mặt nước
----------------------------------------------------------------
local origWater
local function setWater(on)
    local map = workspace:FindFirstChild("Map")
    local plane = map and map:FindFirstChild("WaterBase-Plane")
    if not plane then return end
    if on then
        origWater = origWater or plane.Size
        plane.Size = Vector3.new(1000, 112, 1000)
    elseif origWater then
        plane.Size = origWater
    end
end

----------------------------------------------------------------
-- Dịch chuyển đảo
----------------------------------------------------------------
local function islandNames()
    local names = {}
    local loc = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
    if loc then
        for _, v in ipairs(loc:GetChildren()) do table.insert(names, v.Name) end
    end
    table.sort(names)
    return names
end
local selectedIsland

----------------------------------------------------------------
-- Giao diện Rayfield
----------------------------------------------------------------
local Window = Rayfield:CreateWindow({
    Name = "Blox Fruits Hub " .. VERSION,
    LoadingTitle = "Blox Fruits Hub",
    LoadingSubtitle = VERSION,
    ConfigurationSaving = {Enabled = false},
    KeySystem = false,
})

-- Tab Auto Farm
local Farm = Window:CreateTab("Auto Farm", 4483362458)
Farm:CreateToggle({Name = "Auto farm level", CurrentValue = false, Callback = function(v)
    S.farm = v
    if v then S.mastery = false end
end})
Farm:CreateToggle({Name = "Gom quái lại một chỗ", CurrentValue = true, Callback = function(v) S.bring = v end})
Farm:CreateDropdown({Name = "Vũ khí đánh quái", Options = {"Cận chiến", "Kiếm", "Súng", "Trái ác quỷ"},
    CurrentOption = {"Cận chiến"}, MultipleOptions = false, Callback = function(o)
        S.weaponKind = KIND[pick(o)] or "Melee"
    end})
Farm:CreateSlider({Name = "Tốc độ bay", Range = {100, 400}, Increment = 10, Suffix = "", CurrentValue = 250,
    Callback = function(v) S.speed = v end})
Farm:CreateSlider({Name = "Độ cao so với quái", Range = {5, 30}, Increment = 1, Suffix = "", CurrentValue = 10,
    Callback = function(v) S.height = v end})

-- Tab Thông thạo
local Mas = Window:CreateTab("Thông thạo", 4483362458)
Mas:CreateToggle({Name = "Auto farm thông thạo", CurrentValue = false, Callback = function(v)
    S.mastery = v
    if v then S.farm = false end
end})
Mas:CreateDropdown({Name = "Vũ khí cần lên thông thạo", Options = {"Trái ác quỷ", "Kiếm", "Súng"},
    CurrentOption = {"Trái ác quỷ"}, MultipleOptions = false, Callback = function(o)
        S.masteryKind = KIND[pick(o)] or "Blox Fruit"
    end})
Mas:CreateSlider({Name = "Dùng chiêu khi máu quái dưới (%)", Range = {5, 80}, Increment = 5, Suffix = "%", CurrentValue = 30,
    Callback = function(v) S.hpPct = v end})
Mas:CreateLabel("Máu quái cao hơn mức này sẽ đánh bằng vũ khí ở tab Auto Farm")

-- Tab Chiến đấu
local Combat = Window:CreateTab("Chiến đấu", 4483362458)
Combat:CreateToggle({Name = "Aim bot (chiêu tự nhắm mục tiêu)", CurrentValue = false, Callback = function(v) S.aim = v end})
Combat:CreateDropdown({Name = "Mục tiêu", Options = {"Người chơi", "Quái", "Cả hai"},
    CurrentOption = {"Cả hai"}, MultipleOptions = false, Callback = function(o) S.aimMode = pick(o) end})
Combat:CreateSlider({Name = "Tầm aim", Range = {50, 1000}, Increment = 10, Suffix = " studs", CurrentValue = 400,
    Callback = function(v) S.aimRange = v end})

Combat:CreateToggle({Name = "Đánh xa (đánh quái từ xa)", CurrentValue = true, Callback = function(v) S.longAtk = v end})
Combat:CreateSlider({Name = "Tầm đánh xa", Range = {30, 300}, Increment = 10, Suffix = " studs", CurrentValue = 150,
    Callback = function(v) S.atkRange = v end})

-- Tab ESP & Dịch chuyển
local Esp = Window:CreateTab("ESP & Dịch chuyển", 4483362458)
Esp:CreateToggle({Name = "ESP người chơi", CurrentValue = false, Callback = function(v) S.espPlayer = v end})
Esp:CreateToggle({Name = "ESP trái ác quỷ", CurrentValue = false, Callback = function(v) S.espFruit = v end})
Esp:CreateToggle({Name = "Auto lụm trái", CurrentValue = false, Callback = function(v) S.autoFruit = v end})
local islandDD = Esp:CreateDropdown({Name = "Chọn đảo", Options = islandNames(), CurrentOption = {},
    MultipleOptions = false, Callback = function(o) selectedIsland = pick(o) end})
Esp:CreateButton({Name = "Dịch chuyển tới đảo", Callback = function()
    local loc = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
    local part = loc and selectedIsland and loc:FindFirstChild(selectedIsland)
    if part then
        S.autoFruit = false
        goTo(part.CFrame * CFrame.new(0, 150, 0))
    else
        Rayfield:Notify({Title = "Lỗi", Content = "Hãy chọn đảo trước", Duration = 3})
    end
end})
Esp:CreateButton({Name = "Làm mới danh sách đảo", Callback = function()
    if islandDD and islandDD.Refresh then islandDD:Refresh(islandNames()) end
end})

-- Tab Khác
local Misc = Window:CreateTab("Khác", 4483362458)
Misc:CreateToggle({Name = "Đi trên mặt nước", CurrentValue = false, Callback = function(v)
    S.water = v; setWater(v)
end})
Misc:CreateButton({Name = "Dừng mọi thứ", Callback = function()
    S.farm, S.mastery, S.autoFruit, S.aim = false, false, false, false
    if currentTween then currentTween:Cancel() end
end})

Rayfield:Notify({Title = "Blox Fruits Hub", Content = "Đã tải " .. VERSION, Duration = 4})
