-- ======================================================================
-- Miracle Hub — pages.lua  [VIOLENCE DISTRICT]
-- All page builders registered via ctx.registerPage.
-- ======================================================================

return function(ctx)
    local Colors = ctx.Colors
    local Data   = ctx.Data
    local UI     = ctx.UI
    local Logic  = ctx.Logic

    local Notify             = UI.Notify
    local CreateSectionCard  = UI.CreateSectionCard
    local CreateToggle       = UI.CreateToggle
    local CreateSlider       = UI.CreateSlider
    local CreateActionButton = UI.CreateActionButton
    local CreateDropdown     = UI.CreateDropdown
    local CreateInfoText     = UI.CreateInfoText

    -- ====================== PAGE 1: SURVIVOR ======================
    ctx.registerPage("Survivor", function()
        local _, skillContent = CreateSectionCard(" Auto Skill Check", 1, Colors.Success)
        CreateToggle(skillContent, "Auto Skill Check", "autoSkillCheck",
            "Automatically hits Generator & Healing skill checks")
        CreateDropdown(skillContent, "Skill Check Zone", Data.SKILL_CHECK_MODES, "skillCheckMode")

        local _, parryContent = CreateSectionCard(" Auto Parry (Parrying Dagger)", 2, Colors.Gold)
        CreateToggle(parryContent, "Auto Parry", "autoParry",
            "Auto-parries nearby Killer swings & lunges using Parrying Dagger")
        CreateSlider(parryContent, "Parry Range", 5, 18, "parryRange", "m")
        CreateSlider(parryContent, "Parry Delay", 0, 0.25, "parryDelay", "s")
        CreateToggle(parryContent, "Auto Face Killer", "parryFaceKiller",
            "Faces the Killer before triggering parry")
        CreateActionButton(parryContent, "Test Parry Now", function()
            Logic.ManualParry()
        end, Colors.Gold)

        local _, tpContent = CreateSectionCard(" Map Teleports", 3, Colors.Electric)
        CreateActionButton(tpContent, "Teleport to Nearest Unfinished Gen", function()
            Logic.TeleportToNearest("Generators", "Unfinished Generator", function(gen)
                return gen:GetAttribute("Completed") ~= true
            end)
        end, Colors.Warning)
        CreateActionButton(tpContent, "Teleport to Nearest Pallet", function()
            Logic.TeleportToNearest("Pallets", "Intact Pallet", function(pallet)
                if ctx.States.hideBrokenPallets then
                    return Logic.GetPalletState(pallet) ~= "BROKEN"
                end
                return true
            end)
        end, Colors.Gold)
        CreateActionButton(tpContent, "Teleport to Nearest Window", function()
            Logic.TeleportToNearest("Windows", "Window")
        end, Colors.Electric)
        CreateActionButton(tpContent, "Teleport to Nearest Hook", function()
            Logic.TeleportToNearest("Hooks", "Hook")
        end, Colors.Rainbow)
        CreateActionButton(tpContent, "Teleport to Nearest Exit Gate", function()
            Logic.TeleportToNearest("Gates", "Exit Gate")
        end, Colors.Frozen)
    end)

    -- ====================== PAGE 2: KILLER ======================
    ctx.registerPage("Killer", function()
        local _, atkContent = CreateSectionCard(" Auto Swing / Auto Lunge", 1, Colors.Error)
        CreateToggle(atkContent, "Auto Swing / Lunge", "autoKillerAttack",
            "Automatically swings or lunges when a Survivor enters range (minimized)")
        CreateDropdown(atkContent, "Attack Mode", Data.KILLER_ATTACK_MODES, "killerAttackMode")
        CreateSlider(atkContent, "Attack Range", 5, 22, "killerAttackRange", "m")
        CreateToggle(atkContent, "Auto Face Survivor", "killerAutoFace",
            "Faces target Survivor during swing / lunge")

        local _, utilContent = CreateSectionCard(" Killer Teleports", 2, Colors.Warning)
        CreateActionButton(utilContent, "Teleport to Nearest Survivor", function()
            Logic.TeleportToNearestSurvivor()
        end, Colors.Error)
        CreateActionButton(utilContent, "Teleport to Nearest Unfinished Gen", function()
            Logic.TeleportToNearest("Generators", "Unfinished Generator", function(gen)
                return gen:GetAttribute("Completed") ~= true
            end)
        end, Colors.Warning)
    end)

    -- ====================== PAGE 3: VISUALS & ESP ======================
    ctx.registerPage("Visuals", function()
        local _, playerEspContent = CreateSectionCard(" Player ESP & Chams", 1, Colors.Error)
        CreateToggle(playerEspContent, "Highlight / Chams (Through Walls)", "espChams",
            "Adds glowing through-wall silhouettes to active ESP targets")
        CreateToggle(playerEspContent, "Killer ESP", "espKiller",
            "Shows Killer name and distance through walls")
        CreateToggle(playerEspContent, "Survivor ESP", "espSurvivors",
            "Shows Survivors, Downed/Hooked status, and distance")

        local _, objEspContent = CreateSectionCard(" Object ESP", 2, Colors.Warning)
        CreateToggle(objEspContent, "Generator ESP (with %)", "espGenerators",
            "Shows Generator repair progress % and completion status")
        CreateToggle(objEspContent, "Pallet ESP (Intact / Dropped)", "espPallets",
            "Shows pallet state: [INTACT], [DROPPED], or [BROKEN]")
        CreateToggle(objEspContent, "Hide Broken Pallets", "hideBrokenPallets",
            "Hides broken pallets from ESP and Pallet Teleport")
        CreateToggle(objEspContent, "Hook ESP", "espHooks")
        CreateToggle(objEspContent, "Window ESP", "espWindows")
        CreateToggle(objEspContent, "Exit Gate ESP", "espGates")

        local _, worldContent = CreateSectionCard(" World & Lighting", 3, Colors.Electric)
        CreateToggle(worldContent, "No Darkness Overlay", "noDarkness",
            "Disables the Darkness screen overlay")
        CreateToggle(worldContent, "Full Bright", "fullBright")
        CreateSlider(worldContent, "Brightness", 1, 10, "brightness")
        CreateToggle(worldContent, "No Fog", "noFog")
        CreateToggle(worldContent, "No Shadows", "noShadows")
    end)

    -- ====================== PAGE 3: MISC (GENERIC) ======================
    ctx.registerPage("Misc", function()
        local _, moveContent = CreateSectionCard(" Movement", 1, Colors.Electric)
        CreateToggle(moveContent, "Lock WalkSpeed", "lockWalkSpeed")
        CreateSlider(moveContent, "WalkSpeed", 1, 200, "walkSpeed")
        CreateToggle(moveContent, "Lock JumpPower", "lockJumpPower")
        CreateSlider(moveContent, "JumpPower", 1, 200, "jumpPower")
        CreateToggle(moveContent, "Infinite Jump", "infiniteJump")

        local _, flyContent = CreateSectionCard(" Fly", 2, Colors.TextSecondary)
        CreateInfoText(flyContent, "Controls", "[F] Toggle Fly | [W/A/S/D] Move | [Space] Up | [Ctrl] Down")
        local _, _, setFlyVisual = CreateToggle(flyContent, "Fly", "fly",
            "Hold WASD to fly, Space=up, Ctrl=down",
            function(state)
                if ctx.ToggleFly then
                    ctx.ToggleFly(state)
                else
                    Notify("Misc", "Fly " .. (state and "ON" or "OFF"), state and Colors.Success or Colors.TextMuted)
                end
            end)
        ctx._setFlyVisual = setFlyVisual
        CreateSlider(flyContent, "Fly Speed", 1, 300, "flySpeed")
    end)

    -- ====================== PAGE 4: SETTINGS ======================
    ctx.registerPage("Settings", function()
        local _, genContent = CreateSectionCard(" General", 1, Colors.Accent)
        CreateToggle(genContent, "Unlock Cursor When Hub Open", "unlockCursor",
            "Shows & unlocks mouse cursor on Desktop while Hub is open ([Insert] to toggle)")
        CreateToggle(genContent, "Show Notifications", "showNotifications")
        CreateToggle(genContent, "Minimize to Tray (close button)", "minimizeToTray")

        if ctx.UltraLow then
            CreateActionButton(genContent, "Enable Ultra Low Graphics", function()
                ctx.UltraLow.Apply()
            end, Colors.Warning)
        end
    end)

    return ctx
end
