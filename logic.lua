-- ======================================================================
-- Miracle Hub — logic.lua  [VIOLENCE DISTRICT]
-- Game logic + automation + ESP module.
-- ======================================================================

return function(ctx)
    local Players          = ctx.Players
    local Colors           = ctx.Colors
    local States           = ctx.States
    local player           = ctx.player
    local playerGui        = ctx.playerGui
    local UserInputService = ctx.UserInputService
    local RunService       = ctx.RunService
    local CollectionService = ctx.CollectionService
    local SESSION          = ctx.SESSION

    local Notify   = ctx.UI.Notify
    local humanoid = ctx.humanoid

    local Logic = {}

    local VIM = nil
    pcall(function() VIM = game:GetService("VirtualInputManager") end)

    -- ====================== DESKTOP CURSOR UNLOCK (IN-MATCH) ======================
    -- Violence District locks MouseBehavior=LockCenter & MouseIconEnabled=false in-match.
    -- Automatically unlock & show cursor while MiracleHub MainFrame is visible on Desktop,
    -- and restore LockCenter seamlessly when minimized ([Insert] or minimize button).
    if not ctx.isMobile then
        local cursorBindName = "MiracleVD_Cursor_" .. tostring(SESSION)
        local modalBtn = nil
        local wasUnlocked = false

        local function ensureModalBtn()
            if modalBtn and modalBtn.Parent then return modalBtn end
            local mf = ctx.MainFrame
            if not mf or not mf.Parent then return nil end
            local existing = mf:FindFirstChild("MiracleCursorModal")
            if existing then
                modalBtn = existing
                return modalBtn
            end
            local btn = Instance.new("TextButton")
            btn.Name = "MiracleCursorModal"
            btn.Size = UDim2.new(0, 1, 0, 1)
            btn.Position = UDim2.new(0, 0, 0, 0)
            btn.BackgroundTransparency = 1
            btn.Text = ""
            btn.Active = false
            btn.Selectable = false
            btn.AutoButtonColor = false
            btn.Modal = true
            btn.Visible = false
            btn.ZIndex = 1
            btn.Parent = mf
            modalBtn = btn
            return modalBtn
        end

        local function restoreGameCursorIfInMatch()
            local teamName = player.Team and player.Team.Name or ""
            if teamName == "Survivors" or teamName == "Killer" then
                pcall(function()
                    UserInputService.MouseIconEnabled = false
                    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
                end)
            end
        end

        RunService:BindToRenderStep(cursorBindName, Enum.RenderPriority.Last.Value + 5, function()
            local guiAlive = ctx.ScreenGui and ctx.ScreenGui.Parent ~= nil
            if _G._MiracleHubSession ~= SESSION or not guiAlive then
                pcall(function() RunService:UnbindFromRenderStep(cursorBindName) end)
                if modalBtn then
                    pcall(function() modalBtn:Destroy() end)
                    modalBtn = nil
                end
                if wasUnlocked then
                    wasUnlocked = false
                    restoreGameCursorIfInMatch()
                end
                return
            end

            local mf = ctx.MainFrame
            local isHubOpen = mf ~= nil and mf.Parent ~= nil and mf.Visible and (not ctx.Sidebar or ctx.Sidebar.Visible)

            if States.unlockCursor and isHubOpen then
                local btn = ensureModalBtn()
                if btn then
                    btn.Modal = true
                    btn.Visible = true
                end
                UserInputService.MouseIconEnabled = true
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                wasUnlocked = true
            else
                if modalBtn and modalBtn.Parent then
                    modalBtn.Modal = false
                    modalBtn.Visible = false
                end
                if wasUnlocked then
                    wasUnlocked = false
                    restoreGameCursorIfInMatch()
                end
            end
        end)
    end

    -- ====================== AUTO PARRY (PARRYING DAGGER) ======================
    local Data = ctx.Data
    local ReplicatedStorage = ctx.ReplicatedStorage
    local parryCooldownUntil = 0
    local parryPermanentLock = false
    local lastParryFire = 0

    local function GetParryRemotes()
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local items = remotes and remotes:FindFirstChild("Items")
        local dagger = items and items:FindFirstChild("Parrying Dagger")
        if not dagger then return nil, nil end
        return dagger:FindFirstChild("parry"), dagger:FindFirstChild("parryResult")
    end

    -- Track server parry cooldown & results
    do
        local _, parryResult = GetParryRemotes()
        if parryResult and parryResult:IsA("RemoteEvent") then
            local prConn
            prConn = parryResult.OnClientEvent:Connect(function(success, cooldown, permanent, cleared, targetChar)
                if _G._MiracleHubSession ~= SESSION then
                    if prConn then prConn:Disconnect() end
                    return
                end
                if targetChar and player.Character and targetChar ~= player.Character then return end
                if cleared == true then
                    parryPermanentLock = false
                    parryCooldownUntil = 0
                    return
                end
                if permanent == true then
                    parryPermanentLock = true
                    return
                end
                local cd = tonumber(cooldown)
                if cd and cd > 0 then
                    parryCooldownUntil = os.clock() + cd
                end
                if success == true and States.autoParry then
                    Notify("Auto Parry", "Parry landed!", Colors.Success, 2)
                end
            end)
        end
    end

    local function HasParryingDagger(char)
        if not char then return false end
        for _, c in ipairs(char:GetChildren()) do
            if (c:IsA("Tool") or c:IsA("Model")) and (c.Name:lower():find("parry") or c.Name:lower():find("dagger")) then
                return true
            end
        end
        return player:GetAttribute("EquippedItem") == "Parrying Dagger"
    end

    local function CanUseParry(char)
        if not char or not char.Parent then return false end
        local teamName = player.Team and player.Team.Name or ""
        if teamName ~= "Survivors" then return false end
        if not HasParryingDagger(char) then return false end
        if parryPermanentLock or os.clock() < parryCooldownUntil then return false end
        if (os.clock() - lastParryFire) < 0.45 then return false end

        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then return false end
        if hum.Health < hum.MaxHealth * 0.5 then return false end

        if char:GetAttribute("Trapped")
            or player:GetAttribute("IsDead")
            or char:GetAttribute("IsCarried")
            or char:GetAttribute("IsHooked")
            or (CollectionService and (CollectionService:HasTag(char, "Silenced") or CollectionService:HasTag(root, "doing action"))) then
            return false
        end

        local ci = char:FindFirstChild("CheckInterractable")
        if ci then
            for _, attr in ipairs({
                "isVaulting", "isSliding", "isDroppingPallet",
                "isRepairing", "isHealing", "isUnhooking", "isExiting",
            }) do
                if ci:GetAttribute(attr) then return false end
            end
        end
        return true
    end

    local function TriggerParry(killerChar, maxDistOverride)
        local char = player.Character
        if not CanUseParry(char) then return false end
        local parryEvent = GetParryRemotes()
        if not parryEvent then return false end

        local myRoot = char:FindFirstChild("HumanoidRootPart")
        local limit = maxDistOverride or States.parryRange or 11
        if killerChar and myRoot then
            local kRoot = killerChar:FindFirstChild("HumanoidRootPart")
            if not kRoot then return false end
            local dist = (kRoot.Position - myRoot.Position).Magnitude
            if dist > limit then return false end
        end

        local function doFire()
            local c = player.Character
            if not CanUseParry(c) then return end
            local r = c:FindFirstChild("HumanoidRootPart")
            if killerChar and r then
                local kr = killerChar:FindFirstChild("HumanoidRootPart")
                if kr and States.parryFaceKiller then
                    local lookAt = Vector3.new(kr.Position.X, r.Position.Y, kr.Position.Z)
                    if (lookAt - r.Position).Magnitude > 0.1 then
                        pcall(function()
                            r.CFrame = CFrame.new(r.Position, lookAt)
                        end)
                    end
                end
            end
            lastParryFire = os.clock()
            pcall(function()
                parryEvent:FireServer(c)
            end)
        end

        local delaySec = tonumber(States.parryDelay) or 0
        if delaySec > 0.005 then
            lastParryFire = os.clock()
            task.delay(delaySec, function()
                if _G._MiracleHubSession == SESSION and States.autoParry then
                    lastParryFire = 0
                    doFire()
                end
            end)
            return true
        else
            doFire()
            return true
        end
    end

    local function WatchLungeAndParry(kChar, track)
        task.spawn(function()
            local deadline = os.clock() + 0.72
            local closeDist = math.min(States.parryRange or 11, 9.5)
            while _G._MiracleHubSession == SESSION and States.autoParry and os.clock() < deadline do
                if not kChar or not kChar.Parent then return end
                local myChar = player.Character
                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                local kRoot = kChar:FindFirstChild("HumanoidRootPart")
                if myRoot and kRoot then
                    local dist = (kRoot.Position - myRoot.Position).Magnitude
                    if dist <= closeDist then
                        TriggerParry(kChar, closeDist)
                        return
                    end
                end
                if track and not track.IsPlaying then
                    -- Lunge hold ended into swing release
                    TriggerParry(kChar, States.parryRange or 11)
                    return
                end
                task.wait(0.025)
            end
        end)
    end

    function Logic.ManualParry()
        local char = player.Character
        local parryEvent = GetParryRemotes()
        if not char or not parryEvent then
            Notify("Parry", "Character or Parry remote not ready!", Colors.Error, 2.5)
            return
        end
        lastParryFire = os.clock()
        local ok = pcall(function() parryEvent:FireServer(char) end)
        Notify("Parry", ok and "Fired Parrying Dagger!" or "Failed to fire parry.", ok and Colors.Success or Colors.Error, 2)
    end

    -- Detector 1: PlaySoundClient on Killer Right Arm / Left Arm / Weapon (basic attack swing)
    do
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local playSoundClient = remotes and remotes:FindFirstChild("PlaySoundClient")
        if playSoundClient and playSoundClient:IsA("RemoteEvent") then
            local psConn
            psConn = playSoundClient.OnClientEvent:Connect(function(_, targetPart)
                if _G._MiracleHubSession ~= SESSION then
                    if psConn then psConn:Disconnect() end
                    return
                end
                if not States.autoParry then return end
                if typeof(targetPart) ~= "Instance" or not targetPart:IsA("BasePart") then return end

                local pname = targetPart.Name
                local isArmOrWeapon = pname == "Right Arm" or pname == "Left Arm" or targetPart:FindFirstAncestor("Weapon") ~= nil
                if not isArmOrWeapon then return end

                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= player and p.Team and p.Team.Name == "Killer" and p.Character and targetPart:IsDescendantOf(p.Character) then
                        TriggerParry(p.Character)
                        break
                    end
                end
            end)
        end
    end

    -- Detector 2 & 3: Killer Animator.AnimationPlayed (Attack vs Lunge) + SwingTrail Watcher
    local hookedKillers = {}
    local function HookKillerCharacter(kChar)
        if not kChar or hookedKillers[kChar] then return end
        hookedKillers[kChar] = true

        local hum = kChar:FindFirstChildOfClass("Humanoid")
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if animator then
            local animConn
            animConn = animator.AnimationPlayed:Connect(function(track)
                if _G._MiracleHubSession ~= SESSION or not kChar.Parent then
                    if animConn then animConn:Disconnect() end
                    return
                end
                if not States.autoParry then return end
                local anim = track and track.Animation
                local animId = anim and anim.AnimationId or ""
                local animName = (track and track.Name or ""):lower()

                -- Ignore known non-attack animations (kick, stun, wipe, vault, carry)
                if (Data.PARRY_IGNORE_ANIMS and Data.PARRY_IGNORE_ANIMS[animId])
                    or animName:find("kick") or animName:find("stun") or animName:find("wipe")
                    or animName:find("vault") or animName:find("carry") or animName:find("hook") then
                    return
                end

                -- Lunge hold: wait until Killer closes distance instead of parrying too early!
                if (Data.PARRY_LUNGE_ANIMS and Data.PARRY_LUNGE_ANIMS[animId]) or animName:find("lunge") then
                    WatchLungeAndParry(kChar, track)
                    return
                end

                -- Direct attack animation
                local isAttack = (Data.PARRY_ATTACK_ANIMS and Data.PARRY_ATTACK_ANIMS[animId])
                    or animName:find("attack")
                    or animName:find("slash")
                    or animName:find("swing")
                    or animName:find("strike")

                if not isAttack and track then
                    local prio = track.Priority
                    if prio == Enum.AnimationPriority.Action
                        or prio == Enum.AnimationPriority.Action2
                        or prio == Enum.AnimationPriority.Action3
                        or prio == Enum.AnimationPriority.Action4 then
                        local myChar = player.Character
                        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                        local kRoot = kChar:FindFirstChild("HumanoidRootPart")
                        if myRoot and kRoot then
                            local toMe = myRoot.Position - kRoot.Position
                            local dist = toMe.Magnitude
                            local limit = States.parryRange or 11
                            -- Within 10 studs, ignore facing angle (handles Killer flicks/spins)
                            if dist <= math.min(limit, 10) then
                                isAttack = true
                            elseif dist <= limit and dist > 0.1 then
                                local dot = kRoot.CFrame.LookVector:Dot(toMe.Unit)
                                if dot > 0.05 then
                                    isAttack = true
                                end
                            end
                        end
                    end
                end

                if isAttack then
                    TriggerParry(kChar)
                end
            end)
        end

        -- Watch SwingTrail on Killer's Weapon
        for _, d in ipairs(kChar:GetDescendants()) do
            if d:IsA("Trail") and d:GetAttribute("SwingTrail") then
                local tConn
                tConn = d:GetPropertyChangedSignal("Enabled"):Connect(function()
                    if _G._MiracleHubSession ~= SESSION or not d.Parent then
                        if tConn then tConn:Disconnect() end
                        return
                    end
                    if States.autoParry and d.Enabled then
                        TriggerParry(kChar)
                    end
                end)
            end
        end
    end

    -- Detector 4: Universal Killer Lunge Velocity Surge (works for ALL Killers regardless of anim ID)
    local lungeVelConn
    lungeVelConn = RunService.Heartbeat:Connect(function()
        if _G._MiracleHubSession ~= SESSION then
            if lungeVelConn then lungeVelConn:Disconnect() end
            return
        end
        if not States.autoParry then return end

        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then return end
        local closeDist = math.min(States.parryRange or 11, 9.5)

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player and p.Team and p.Team.Name == "Killer" and p.Character then
                local kChar = p.Character
                if not kChar:GetAttribute("IsStunned") and not kChar:GetAttribute("IsCarrying") then
                    local kRoot = kChar:FindFirstChild("HumanoidRootPart")
                    if kRoot then
                        local toMe = myRoot.Position - kRoot.Position
                        local dist = toMe.Magnitude
                        if dist <= closeDist and dist > 0.1 then
                            local vel = kRoot.AssemblyLinearVelocity
                            local horizVel = Vector3.new(vel.X, 0, vel.Z)
                            if horizVel.Magnitude >= 23.5 then
                                local toMeHoriz = Vector3.new(toMe.X, 0, toMe.Z)
                                if toMeHoriz.Magnitude > 0.1 and horizVel.Unit:Dot(toMeHoriz.Unit) > 0.55 then
                                    TriggerParry(kChar, closeDist)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoParry then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= player and p.Team and p.Team.Name == "Killer" and p.Character then
                        pcall(HookKillerCharacter, p.Character)
                    end
                end
            end
            task.wait(1)
        end
    end)

    -- ====================== KILLER AUTO SWING / LUNGE ======================
    local lastKillerAttack = 0

    local function FindNearestAliveSurvivor(maxRange)
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then return nil, math.huge end

        local bestChar, bestDist = nil, maxRange or math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player and p.Team and p.Team.Name == "Survivors" and p.Character then
                local sc = p.Character
                local sHum = sc:FindFirstChildOfClass("Humanoid")
                local sRoot = sc:FindFirstChild("HumanoidRootPart")
                if sHum and sRoot and sHum.Health > 0
                    and not sc:GetAttribute("Knocked")
                    and not sc:GetAttribute("IsHooked")
                    and not sc:GetAttribute("IsCarried") then
                    local d = (sRoot.Position - myRoot.Position).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestChar = sc
                    end
                end
            end
        end
        return bestChar, bestDist
    end

    function Logic.TeleportToNearestSurvivor()
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then
            Notify("Killer", "Character not ready!", Colors.Error, 2.5)
            return
        end
        local target, dist = FindNearestAliveSurvivor(math.huge)
        if target then
            local tRoot = target:FindFirstChild("HumanoidRootPart")
            if tRoot then
                myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3.5)
                Notify("Killer", string.format("Teleported to %s (%.0fm)", target.Name, dist), Colors.Success, 2.5)
                return
            end
        end
        Notify("Killer", "No valid Survivor found.", Colors.Warning, 2.5)
    end

    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            if States.autoKillerAttack and VIM then
                local teamName = player.Team and player.Team.Name or ""
                local myChar = player.Character
                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                local mf = ctx.MainFrame
                local hubBlocking = (not ctx.isMobile) and mf ~= nil and mf.Parent ~= nil and mf.Visible and (not ctx.Sidebar or ctx.Sidebar.Visible)

                if teamName == "Killer" and myChar and myRoot and not hubBlocking
                    and not myChar:GetAttribute("IsStunned")
                    and not myChar:GetAttribute("IsCarrying")
                    and not myChar:GetAttribute("Immobile")
                    and (os.clock() - lastKillerAttack) >= 1.35 then
                    local target = FindNearestAliveSurvivor(States.killerAttackRange or 13)
                    if target then
                        local tRoot = target:FindFirstChild("HumanoidRootPart")
                        if tRoot then
                            lastKillerAttack = os.clock()
                            if States.killerAutoFace then
                                local lookAt = Vector3.new(tRoot.Position.X, myRoot.Position.Y, tRoot.Position.Z)
                                if (lookAt - myRoot.Position).Magnitude > 0.1 then
                                    pcall(function() myRoot.CFrame = CFrame.new(myRoot.Position, lookAt) end)
                                end
                            end

                            local cam = workspace.CurrentCamera
                            local vx = cam and math.floor(cam.ViewportSize.X * 0.5) or 500
                            local vy = cam and math.floor(cam.ViewportSize.Y * 0.5) or 300
                            local isLunge = States.killerAttackMode ~= "Quick Swing (Tap)"

                            pcall(function()
                                VIM:SendMouseButtonEvent(vx, vy, 0, true, game, 1)
                            end)

                            if isLunge then
                                local tEnd = os.clock() + 0.36
                                while os.clock() < tEnd and _G._MiracleHubSession == SESSION do
                                    if States.killerAutoFace and myRoot.Parent and tRoot.Parent then
                                        local lAt = Vector3.new(tRoot.Position.X, myRoot.Position.Y, tRoot.Position.Z)
                                        if (lAt - myRoot.Position).Magnitude > 0.1 then
                                            pcall(function() myRoot.CFrame = CFrame.new(myRoot.Position, lAt) end)
                                        end
                                    end
                                    task.wait(0.03)
                                end
                            else
                                task.wait(0.04)
                            end

                            pcall(function()
                                VIM:SendMouseButtonEvent(vx, vy, 0, false, game, 1)
                            end)
                        end
                    end
                end
            end
            task.wait(0.08)
        end
    end)

    -- ====================== AUTO SKILL CHECK ======================
    local function GetSkillCheckKeyCode()
        local attr = player:GetAttribute("kb_skillcheck")
        if type(attr) == "string" and #attr > 0 then
            local ok, kc = pcall(function() return Enum.KeyCode[attr] end)
            if ok and kc then return kc end
        end
        return Enum.KeyCode.Space
    end

    local lastSkillFire = 0
    local skillConn
    skillConn = RunService.RenderStepped:Connect(function()
        if _G._MiracleHubSession ~= SESSION then
            if skillConn then skillConn:Disconnect() end
            return
        end
        if not States.autoSkillCheck then return end

        local gui = playerGui:FindFirstChild("SkillCheckPromptGui")
        local check = gui and gui:FindFirstChild("Check")
        if not check or not check.Visible then return end

        local line = check:FindFirstChild("Line")
        local goal = check:FindFirstChild("Goal")
        if not line or not goal then return end

        local rot = line.Rotation
        local goalRot = goal.Rotation
        local minRot, maxRot
        if States.skillCheckMode == "Good (116-159)" then
            minRot = 117 + goalRot
            maxRot = 155 + goalRot
        else
            minRot = 103 + goalRot
            maxRot = 115 + goalRot
        end

        if rot >= minRot and rot <= maxRot and (os.clock() - lastSkillFire) > 0.35 then
            lastSkillFire = os.clock()
            if VIM then
                local kc = GetSkillCheckKeyCode()
                pcall(function()
                    VIM:SendKeyEvent(true, kc, false, game)
                end)
                task.delay(0.03, function()
                    pcall(function()
                        VIM:SendKeyEvent(false, kc, false, game)
                    end)
                end)
            end
        end
    end)

    -- ====================== UNIVERSAL MAP OBJECT SCANNER ======================
    local _mapCache = {
        mapRef = nil,
        lastScan = 0,
        Generators = {},
        Pallets = {},
        Hooks = {},
        Windows = {},
        Gates = {},
    }

    local function RefreshMapCache(force)
        local map = game.Workspace:FindFirstChild("Map")
        if not map or #map:GetChildren() == 0 then
            _mapCache.mapRef = nil
            _mapCache.Generators = {}
            _mapCache.Pallets = {}
            _mapCache.Hooks = {}
            _mapCache.Windows = {}
            _mapCache.Gates = {}
            return _mapCache
        end

        local now = os.clock()
        if not force and _mapCache.mapRef == map and (now - _mapCache.lastScan) < 2.5 then
            return _mapCache
        end

        local gens, pallets, hooks, windows, gates = {}, {}, {}, {}, {}
        local seen = {}

        local function addUnique(list, obj)
            if obj and obj.Parent and not seen[obj] then
                seen[obj] = true
                table.insert(list, obj)
            end
        end

        -- 1. CollectionService tags (fast & reliable across maps)
        if CollectionService then
            pcall(function()
                for _, obj in ipairs(CollectionService:GetTagged("Generator")) do
                    if obj:IsA("Model") and obj:IsDescendantOf(map) then
                        addUnique(gens, obj)
                    end
                end
                for _, obj in ipairs(CollectionService:GetTagged("pallet")) do
                    if obj:IsA("Model") and obj:IsDescendantOf(map) then
                        addUnique(pallets, obj)
                    end
                end
            end)
        end

        -- 2. Universal descendant scan (supports both Map.resources and flat/custom maps)
        for _, d in ipairs(map:GetDescendants()) do
            if d:IsA("Model") and not seen[d] then
                local n = d.Name:lower()
                if n == "generator" or d:GetAttribute("RepairProgress") ~= nil then
                    addUnique(gens, d)
                elseif n:find("pallet") then
                    addUnique(pallets, d)
                elseif n == "hook" then
                    addUnique(hooks, d)
                elseif n == "window" then
                    addUnique(windows, d)
                elseif n == "gate" or n == "exitlever" or n:find("exitgate") then
                    -- Prefer parent Gate model over nested ExitLever to avoid duplicate markers
                    if not (d.Parent and d.Parent:IsA("Model") and d.Parent.Name:lower() == "gate") then
                        addUnique(gates, d)
                    end
                end
            end
        end

        _mapCache.mapRef = map
        _mapCache.lastScan = now
        _mapCache.Generators = gens
        _mapCache.Pallets = pallets
        _mapCache.Hooks = hooks
        _mapCache.Windows = windows
        _mapCache.Gates = gates
        return _mapCache
    end

    function Logic.GetMapObjects(category, force)
        local cache = RefreshMapCache(force)
        return cache[category] or {}
    end

    -- ====================== TELEPORT HELPERS ======================
    local function GetModelPos(obj)
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Model") then
            if obj.PrimaryPart then return obj.PrimaryPart.Position end
            local ok, cf = pcall(function() return obj:GetPivot() end)
            if ok and cf then return cf.Position end
            local part = obj:FindFirstChildWhichIsA("BasePart", true)
            if part then return part.Position end
        end
        return nil
    end

    function Logic.TeleportToNearest(category, label, filterFn)
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then
            Notify("Teleport", "Character not ready!", Colors.Error, 3)
            return
        end

        local list = Logic.GetMapObjects(category, true)
        if #list == 0 then
            Notify("Teleport", label .. " not found (not in match?)", Colors.Warning, 3)
            return
        end

        local bestObj, bestDist = nil, math.huge
        for _, obj in ipairs(list) do
            if obj.Parent and (not filterFn or filterFn(obj)) then
                local pos = GetModelPos(obj)
                if pos then
                    local d = (pos - root.Position).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestObj = obj
                    end
                end
            end
        end

        if bestObj then
            local pos = GetModelPos(bestObj)
            if pos then
                root.CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0))
                Notify("Teleport", string.format("Teleported to %s (%.0fm)", label, bestDist), Colors.Success, 2.5)
                return
            end
        end
        Notify("Teleport", "No valid " .. label .. " found.", Colors.Warning, 3)
    end

    -- ====================== PALLET STATE HELPER ======================
    function Logic.GetPalletState(pallet)
        if not pallet or not pallet.Parent then return "BROKEN" end
        local attr = pallet:GetAttribute("PalletState")
        if type(attr) == "string" then
            local low = attr:lower()
            if low == "broken" or low == "destroyed" then return "BROKEN" end
            if low == "dropped" or low == "down" or low == "used" then return "DROPPED" end
            if low == "intact" or low == "up" or low == "standing" then return "INTACT" end
        end
        if pallet:GetAttribute("BreakthroughSmashed") or pallet:GetAttribute("PursuitSmashed") or pallet:GetAttribute("Broken") == true then
            return "BROKEN"
        end
        if pallet:GetAttribute("Dropped") == true or pallet:GetAttribute("IsDropped") == true then
            return "DROPPED"
        end
        local intactModel = pallet:FindFirstChild("Intact")
        if intactModel then
            local anyVisible = false
            for _, d in ipairs(intactModel:GetDescendants()) do
                if d:IsA("BasePart") and d.Transparency < 0.95 then
                    anyVisible = true
                    break
                end
            end
            if not anyVisible then return "BROKEN" end
        end
        return "INTACT"
    end

    -- ====================== ESP & CHAMS HELPERS ======================
    local ESP_TAG   = "MiracleVD_ESP"
    local CHAMS_TAG = "MiracleVD_Chams"

    local function SetBillboardESP(adornee, tagName, text, color)
        if not adornee or not adornee.Parent then return end
        local bb = adornee:FindFirstChild(tagName)
        if not bb then
            bb = Instance.new("BillboardGui")
            bb.Name = tagName
            bb.Size = UDim2.new(0, 165, 0, 36)
            bb.AlwaysOnTop = true
            bb.StudsOffset = Vector3.new(0, 2.5, 0)
            bb.Adornee = adornee
            bb.Parent = adornee

            local lbl = Instance.new("TextLabel")
            lbl.Name = "Label"
            lbl.Size = UDim2.new(1, 0, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.TextStrokeTransparency = 0.2
            lbl.TextSize = 12
            lbl.Font = Enum.Font.GothamBold
            lbl.Parent = bb
        end
        local lbl = bb:FindFirstChild("Label")
        if lbl then
            lbl.Text = text
            lbl.TextColor3 = color
        end
    end

    local function SetHighlightESP(targetModel, color, fillTrans)
        if not targetModel or not targetModel.Parent then return end
        local hl = targetModel:FindFirstChild(CHAMS_TAG)
        if not hl then
            hl = Instance.new("Highlight")
            hl.Name = CHAMS_TAG
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.OutlineTransparency = 0.05
            hl.Adornee = targetModel
            hl.Parent = targetModel
        end
        hl.FillColor = color
        hl.OutlineColor = color
        hl.FillTransparency = fillTrans or 0.55
    end

    local function RemoveHighlightESP(targetModel)
        if not targetModel then return end
        local hl = targetModel:FindFirstChild(CHAMS_TAG)
        if hl then pcall(function() hl:Destroy() end) end
    end

    local function ClearESPIn(container)
        if not container then return end
        for _, d in ipairs(container:GetDescendants()) do
            if d.Name == ESP_TAG or d.Name == CHAMS_TAG then
                pcall(function() d:Destroy() end)
            end
        end
    end

    local function UpdateAllESP()
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local myPos = myRoot and myRoot.Position

        -- 1. Player ESP + Chams (Killer & Survivors)
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player and p.Character then
                local char = p.Character
                local root = char:FindFirstChild("HumanoidRootPart")
                local teamName = p.Team and p.Team.Name or ""
                local showKiller = States.espKiller and teamName == "Killer"
                local showSurv = States.espSurvivors and teamName == "Survivors"

                if root and (showKiller or showSurv) then
                    local distStr = myPos and string.format(" [%.0fm]", (root.Position - myPos).Magnitude) or ""
                    if showKiller then
                        local kCol = Color3.fromRGB(255, 65, 65)
                        SetBillboardESP(root, ESP_TAG, "[KILLER] " .. p.DisplayName .. distStr, kCol)
                        if States.espChams then
                            SetHighlightESP(char, kCol, 0.45)
                        else
                            RemoveHighlightESP(char)
                        end
                    else
                        local knocked = char:GetAttribute("Knocked")
                        local hooked = char:GetAttribute("IsHooked")
                        local hooks = char:GetAttribute("HookCount") or 0
                        local status = hooked and " (HOOKED)" or (knocked and " (DOWN)" or (hooks > 0 and (" (H" .. hooks .. ")") or ""))
                        local sCol = hooked and Colors.Rainbow or (knocked and Colors.Warning or Colors.Success)
                        SetBillboardESP(root, ESP_TAG, p.DisplayName .. status .. distStr, sCol)
                        if States.espChams then
                            SetHighlightESP(char, sCol, 0.55)
                        else
                            RemoveHighlightESP(char)
                        end
                    end
                else
                    if root then
                        local old = root:FindFirstChild(ESP_TAG)
                        if old then old:Destroy() end
                    end
                    RemoveHighlightESP(char)
                end
            end
        end

        -- 2. Map Object ESP + Chams (Universal across all maps)
        local map = game.Workspace:FindFirstChild("Map")
        if not map or #map:GetChildren() == 0 then return end

        local cache = RefreshMapCache(false)

        local function handleCategory(list, enabled, allowChams, formatFn)
            for _, obj in ipairs(list) do
                if obj and obj.Parent then
                    local part = obj:IsA("BasePart") and obj or (obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)))
                    if part then
                        if not enabled then
                            local old = part:FindFirstChild(ESP_TAG)
                            if old then old:Destroy() end
                            RemoveHighlightESP(obj)
                        else
                            local distStr = myPos and string.format(" [%.0fm]", (part.Position - myPos).Magnitude) or ""
                            local text, col = formatFn(obj, distStr)
                            if text then
                                SetBillboardESP(part, ESP_TAG, text, col)
                                if allowChams and States.espChams then
                                    SetHighlightESP(obj, col, 0.65)
                                else
                                    RemoveHighlightESP(obj)
                                end
                            else
                                local old = part:FindFirstChild(ESP_TAG)
                                if old then old:Destroy() end
                                RemoveHighlightESP(obj)
                            end
                        end
                    end
                end
            end
        end

        handleCategory(cache.Generators, States.espGenerators, true, function(gen, dist)
            local completed = gen:GetAttribute("Completed") == true
            local pct = math.floor(tonumber(gen:GetAttribute("RepairProgress")) or 0)
            if completed or pct >= 100 then
                return "GEN [DONE]" .. dist, Colors.Success
            end
            return string.format("GEN [%d%%]%s", pct, dist), Colors.Warning
        end)

        handleCategory(cache.Pallets, States.espPallets, true, function(pallet, dist)
            local st = Logic.GetPalletState(pallet)
            if st == "BROKEN" then
                if States.hideBrokenPallets then return nil, nil end
                return "PALLET [BROKEN]" .. dist, Colors.TextMuted
            elseif st == "DROPPED" then
                return "PALLET [DROPPED]" .. dist, Colors.Warning
            end
            return "PALLET [INTACT]" .. dist, Colors.Gold
        end)

        handleCategory(cache.Hooks, States.espHooks, false, function(_, dist)
            return "HOOK" .. dist, Colors.Rainbow
        end)

        handleCategory(cache.Windows, States.espWindows, false, function(_, dist)
            return "WINDOW" .. dist, Colors.Electric
        end)

        handleCategory(cache.Gates, States.espGates, true, function(_, dist)
            return "EXIT GATE" .. dist, Colors.Frozen
        end)
    end

    task.spawn(function()
        while _G._MiracleHubSession == SESSION do
            pcall(UpdateAllESP)
            task.wait(0.4)
        end
        -- Cleanup ESP on session end
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character then ClearESPIn(p.Character) end
        end
        local map = game.Workspace:FindFirstChild("Map")
        if map then ClearESPIn(map) end
    end)

    -- ====================== NO DARKNESS + VISUALS + MOVEMENT LOCK ======================
    local wasNoDarkness    = false
    local wasFullBright    = false
    local wasNoFog         = false
    local wasNoShadows     = false
    local wasLockWalkSpeed = false
    local wasLockJumpPower = false

    local heartbeatConn
    heartbeatConn = RunService.Heartbeat:Connect(function()
        if _G._MiracleHubSession ~= SESSION then
            if heartbeatConn then heartbeatConn:Disconnect() end
            return
        end

        -- No Darkness GUI (only touch when ON, restore once on OFF)
        local darkGui = playerGui:FindFirstChild("Darkness")
        if States.noDarkness then
            if darkGui and darkGui:IsA("ScreenGui") then
                darkGui.Enabled = false
            end
            wasNoDarkness = true
        elseif wasNoDarkness then
            wasNoDarkness = false
            if darkGui and darkGui:IsA("ScreenGui") then
                darkGui.Enabled = true
            end
        end

        local lighting = game:GetService("Lighting")
        if States.fullBright then
            if not wasFullBright then
                Logic._brightDefaults = {
                    Brightness     = lighting.Brightness,
                    Ambient        = lighting.Ambient,
                    OutdoorAmbient = lighting.OutdoorAmbient,
                }
            end
            lighting.Brightness     = States.brightness
            lighting.Ambient        = Color3.fromRGB(255, 255, 255)
            lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
            wasFullBright = true
        elseif wasFullBright then
            wasFullBright = false
            if Logic._brightDefaults then
                lighting.Brightness     = Logic._brightDefaults.Brightness
                lighting.Ambient        = Logic._brightDefaults.Ambient
                lighting.OutdoorAmbient = Logic._brightDefaults.OutdoorAmbient
            end
        end

        local atm = lighting:FindFirstChildOfClass("Atmosphere")
        if States.noFog then
            if not wasNoFog then
                Logic._fogDefaults = {
                    FogStart = lighting.FogStart,
                    FogEnd   = lighting.FogEnd,
                }
                if atm then
                    Logic._atmosphereDefaults = {
                        ref     = atm,
                        Density = atm.Density,
                        Haze    = atm.Haze,
                        Glare   = atm.Glare,
                    }
                end
            end
            lighting.FogEnd   = 100000
            lighting.FogStart = 100000
            if atm then
                atm.Density = 0
                atm.Haze    = 0
                atm.Glare   = 0
            end
            wasNoFog = true
        elseif wasNoFog then
            wasNoFog = false
            if Logic._fogDefaults then
                lighting.FogEnd   = Logic._fogDefaults.FogEnd
                lighting.FogStart = Logic._fogDefaults.FogStart
            end
            if atm and Logic._atmosphereDefaults and Logic._atmosphereDefaults.ref == atm then
                atm.Density = Logic._atmosphereDefaults.Density
                atm.Haze    = Logic._atmosphereDefaults.Haze
                atm.Glare   = Logic._atmosphereDefaults.Glare
            end
        end

        if States.noShadows then
            if not wasNoShadows then
                Logic._shadowDefault = lighting.GlobalShadows
            end
            lighting.GlobalShadows = false
            wasNoShadows = true
        elseif wasNoShadows then
            wasNoShadows = false
            if Logic._shadowDefault ~= nil then
                lighting.GlobalShadows = Logic._shadowDefault
            end
        end

        -- Movement Lock: ONLY touch Humanoid.WalkSpeed / JumpPower when toggle is ON!
        -- Restoring every frame when OFF breaks Shift-sprint & dynamic game speed.
        if States.lockWalkSpeed and humanoid then
            if not wasLockWalkSpeed then
                Logic._walkSpeedDefault = humanoid.WalkSpeed
            end
            humanoid.WalkSpeed = States.walkSpeed
            wasLockWalkSpeed = true
        elseif wasLockWalkSpeed then
            wasLockWalkSpeed = false
            if humanoid and Logic._walkSpeedDefault then
                humanoid.WalkSpeed = Logic._walkSpeedDefault
            end
        end

        if States.lockJumpPower and humanoid then
            if not wasLockJumpPower then
                Logic._jumpDefaults = {
                    JumpPower    = humanoid.UseJumpPower and humanoid.JumpPower or nil,
                    JumpHeight   = (not humanoid.UseJumpPower) and humanoid.JumpHeight or nil,
                    UseJumpPower = humanoid.UseJumpPower,
                }
            end
            if humanoid.UseJumpPower then
                humanoid.JumpPower = States.jumpPower
            else
                humanoid.JumpHeight = (States.jumpPower * States.jumpPower) / (2 * 196.2)
            end
            wasLockJumpPower = true
        elseif wasLockJumpPower then
            wasLockJumpPower = false
            if humanoid and Logic._jumpDefaults then
                if humanoid.UseJumpPower and Logic._jumpDefaults.JumpPower then
                    humanoid.JumpPower = Logic._jumpDefaults.JumpPower
                elseif not humanoid.UseJumpPower and Logic._jumpDefaults.JumpHeight then
                    humanoid.JumpHeight = Logic._jumpDefaults.JumpHeight
                end
            end
        end
    end)

    -- ====================== FLY (GENERIC) ======================
    local flyBody = nil
    local flyConn
    flyConn = RunService.Heartbeat:Connect(function()
        if _G._MiracleHubSession ~= SESSION then
            if flyBody then flyBody:Destroy() flyBody = nil end
            if flyConn then flyConn:Disconnect() end
            return
        end
        if States.fly and player.Character then
            local root = player.Character:FindFirstChild("HumanoidRootPart")
            if root then
                if not flyBody or not flyBody.Parent then
                    flyBody = Instance.new("BodyVelocity")
                    flyBody.MaxForce = Vector3.new(1e6, 1e6, 1e6)
                    flyBody.Parent = root
                end
                local vel = Vector3.new()
                local cam = game:GetService("Workspace").CurrentCamera
                local cf = cam.CFrame
                if not ctx.isMobile then
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then vel += cf.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then vel -= cf.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then vel -= cf.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then vel += cf.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vel += Vector3.new(0, 1, 0) end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then vel -= Vector3.new(0, 1, 0) end
                end
                flyBody.Velocity = vel.Magnitude > 0 and vel.Unit * States.flySpeed or Vector3.new()
            end
        else
            if flyBody then flyBody:Destroy() flyBody = nil end
        end
    end)

    -- Infinite jump
    UserInputService.JumpRequest:Connect(function()
        if _G._MiracleHubSession == SESSION and States.infiniteJump and humanoid then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)

    -- ====================== ANTI AFK (GENERIC) ======================
    local VirtualUser = game:GetService("VirtualUser")
    Logic._antiAfkStats = {
        lastTriggerTime = 0,
        triggerCount    = 0,
        lastMethod      = "none",
        active          = false,
        nextTriggerIn   = 60,
        skippedActive   = 0,
    }
    local _afkStats = Logic._antiAfkStats
    local _lastRealInput = os.clock()
    local _IDLE_THRESHOLD = 300

    UserInputService.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.Keyboard
            or t == Enum.UserInputType.MouseButton1
            or t == Enum.UserInputType.MouseButton2
            or t == Enum.UserInputType.MouseButton3
            or t == Enum.UserInputType.Touch
            or t == Enum.UserInputType.Gamepad1 then
            _lastRealInput = os.clock()
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseMovement
            or t == Enum.UserInputType.MouseWheel
            or t == Enum.UserInputType.Touch then
            _lastRealInput = os.clock()
        end
    end)

    local function TriggerAntiAfk()
        local success = false
        if VIM then
            pcall(function()
                VIM:SendKeyEvent(true,  Enum.KeyCode.LeftShift, false, game)
                task.wait(0.05)
                VIM:SendKeyEvent(false, Enum.KeyCode.LeftShift, false, game)
                success = true
                _afkStats.lastMethod = "VirtualInputManager"
            end)
        end
        if not success then
            pcall(function()
                local cam = workspace.CurrentCamera
                if cam then
                    if VirtualUser.CaptureController then
                        VirtualUser:CaptureController()
                    end
                    VirtualUser:Button2Down(Vector2.new(0, 0), cam.CFrame)
                    task.wait(0.05)
                    VirtualUser:Button2Up(Vector2.new(0, 0), cam.CFrame)
                    success = true
                    _afkStats.lastMethod = "VirtualUser.Button2"
                end
            end)
        end
        if success then
            _afkStats.lastTriggerTime = os.clock()
            _afkStats.triggerCount    = _afkStats.triggerCount + 1
        end
    end

    local ANTI_AFK_INTERVAL = 60
    task.spawn(function()
        _afkStats.active = true
        local countdown  = ANTI_AFK_INTERVAL

        while _G._MiracleHubSession == SESSION do
            task.wait(1)
            if States.antiAfk then
                countdown = countdown - 1
                _afkStats.nextTriggerIn = math.max(countdown, 0)
                if countdown <= 0 then
                    countdown = ANTI_AFK_INTERVAL
                    local idleSec = os.clock() - _lastRealInput
                    if idleSec >= _IDLE_THRESHOLD then
                        TriggerAntiAfk()
                    else
                        _afkStats.skippedActive = _afkStats.skippedActive + 1
                    end
                end
            else
                countdown = ANTI_AFK_INTERVAL
                _afkStats.nextTriggerIn = ANTI_AFK_INTERVAL
            end
        end
        _afkStats.active = false
    end)

    player.Idled:Connect(function()
        if _G._MiracleHubSession == SESSION and States.antiAfk then
            TriggerAntiAfk()
        end
    end)

    ctx._triggerAntiAfk = TriggerAntiAfk

    -- ====================== CHARACTER RESPAWN HANDLER ======================
    player.CharacterAdded:Connect(function(char)
        if _G._MiracleHubSession ~= SESSION then return end
        ctx.character = char
        humanoid = char:WaitForChild("Humanoid")
        ctx.humanoid = humanoid
        flyBody = nil
        Logic._walkSpeedDefault = nil
        Logic._jumpDefaults = nil
        parryCooldownUntil = 0
        parryPermanentLock = false
    end)

    ctx.Logic = Logic
    return ctx
end
