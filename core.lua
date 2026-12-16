-- ======================================================================
-- Miracle Hub — core.lua  [VIOLENCE DISTRICT]
-- Foundation module: services, player refs, Colors, game Data, States.
-- ======================================================================

return function(ctx)
    -- ====================== SERVICES ======================
    local Players           = game:GetService("Players")
    local TweenService      = game:GetService("TweenService")
    local UserInputService  = game:GetService("UserInputService")
    local RunService        = game:GetService("RunService")
    local CollectionService = game:GetService("CollectionService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local TeleportService   = game:GetService("TeleportService")
    local HttpService       = game:GetService("HttpService")

    ctx.Players           = Players
    ctx.TweenService      = TweenService
    ctx.UserInputService  = UserInputService
    ctx.RunService        = RunService
    ctx.CollectionService = CollectionService
    ctx.ReplicatedStorage = ReplicatedStorage
    ctx.TeleportService   = TeleportService
    ctx.HttpService       = HttpService

    -- ====================== PLATFORM DETECTION ======================
    ctx.isMobile = _G._MiracleHubIsMobile
    if ctx.isMobile == nil then
        ctx.isMobile = UserInputService.TouchEnabled
        _G._MiracleHubIsMobile = ctx.isMobile
    end

    -- ====================== PLAYER REFS ======================
    local player    = Players.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")
    local character = player.Character or player.CharacterAdded:Wait()
    local humanoid  = character:WaitForChild("Humanoid")

    ctx.player    = player
    ctx.playerGui = playerGui
    ctx.character = character
    ctx.humanoid  = humanoid

    -- ====================== SESSION GUARD ======================
    _G._MiracleHubSession = (_G._MiracleHubSession or 0) + 1
    ctx.SESSION = _G._MiracleHubSession

    local existingGui = playerGui:FindFirstChild("MiracleHub")
    if existingGui then existingGui:Destroy() end

    -- ====================== COLORS (NEO DEFAULT) ======================
    ctx.Colors = {
        Background        = Color3.fromRGB(12, 12, 14),
        BackgroundLight   = Color3.fromRGB(20, 20, 24),
        BackgroundLighter = Color3.fromRGB(30, 30, 36),
        Surface           = Color3.fromRGB(40, 40, 48),
        SurfaceLight      = Color3.fromRGB(55, 55, 65),
        Border            = Color3.fromRGB(60, 60, 72),
        BorderLight       = Color3.fromRGB(80, 80, 95),
        TextPrimary       = Color3.fromRGB(255, 255, 255),
        TextSecondary     = Color3.fromRGB(180, 180, 190),
        TextMuted         = Color3.fromRGB(120, 120, 135),
        Accent            = Color3.fromRGB(200, 200, 210),
        AccentHover       = Color3.fromRGB(220, 220, 230),
        ToggleOn          = Color3.fromRGB(80, 200, 120),
        ToggleOnDark      = Color3.fromRGB(40, 100, 60),
        ToggleOff         = Color3.fromRGB(40, 40, 48),
        ToggleKnob        = Color3.fromRGB(255, 255, 255),
        SliderTrack       = Color3.fromRGB(40, 40, 48),
        SliderFill        = Color3.fromRGB(200, 200, 210),
        Success           = Color3.fromRGB(50, 255, 100),
        Error             = Color3.fromRGB(180, 80, 80),
        Warning           = Color3.fromRGB(255, 200, 60),
        Gold              = Color3.fromRGB(255, 215, 0),
        Electric          = Color3.fromRGB(80, 160, 255),
        Rainbow           = Color3.fromRGB(255, 100, 200),
        Frozen            = Color3.fromRGB(100, 210, 255),
        BadgeRare         = Color3.fromRGB(60, 120, 255),
        BadgeLegend       = Color3.fromRGB(200, 100, 255),
    }

    -- ====================== HUB & GAME METADATA ======================
    ctx.GAME_NAME  = "Violence District"
    ctx.HubVersion = "v2.0.1"

    -- ====================== NAVIGATION DEFINITION (DATA-DRIVEN) ======================
    ctx.PAGES_CONFIG = {
        { name = "Survivor", icon = "rbxassetid://94453083847569",  unicode = "\226\154\153", section = "MAIN" },
        { name = "Killer",   icon = "rbxassetid://138507780718324", unicode = "\226\154\148", section = "MAIN" },
        { name = "Visuals",  icon = "rbxassetid://119728161663428", unicode = "\226\151\142", section = "MAIN" },
        { name = "Misc",     icon = "rbxassetid://84735219386165",  unicode = "\226\152\134", section = "MISC" },
        { name = "Settings", icon = "rbxassetid://70852659887126",  unicode = "\226\154\153", section = "MISC" },
    }

    -- ====================== SEARCH KEYWORDS ======================
    ctx.SEARCH_ITEMS = {
        {"skill", "Survivor"}, {"check", "Survivor"}, {"parry", "Survivor"}, {"dagger", "Survivor"}, {"tangkis", "Survivor"}, {"gen", "Survivor"}, {"generator", "Survivor"}, {"pallet", "Survivor"}, {"gate", "Survivor"}, {"exit", "Survivor"}, {"teleport", "Survivor"},
        {"swing", "Killer"}, {"lunge", "Killer"}, {"attack", "Killer"}, {"killer", "Killer"},
        {"esp", "Visuals"}, {"chams", "Visuals"}, {"highlight", "Visuals"}, {"survivor", "Visuals"}, {"hook", "Visuals"}, {"window", "Visuals"}, {"gate", "Visuals"}, {"broken", "Visuals"}, {"darkness", "Visuals"}, {"bright", "Visuals"},
        {"walk", "Misc"}, {"speed", "Misc"}, {"fly", "Misc"}, {"jump", "Misc"},
        {"settings", "Settings"}, {"config", "Settings"}, {"ultralow", "Settings"}, {"cursor", "Settings"}, {"mouse", "Settings"},
    }

    -- ====================== ACTIVE LOOPS TRACKING ======================
    ctx.ACTIVE_LOOP_KEYS = {
        "autoSkillCheck", "autoParry", "autoKillerAttack",
        "espChams", "espKiller", "espSurvivors", "espGenerators", "espPallets", "espHooks", "espWindows", "espGates",
        "noDarkness", "fullBright", "noFog", "noShadows",
        "fly", "lockWalkSpeed", "lockJumpPower", "infiniteJump", "antiAfk",
    }
    ctx.ACTIVE_LOOP_LABELS = {
        autoSkillCheck   = "Auto Skill Check",
        autoParry        = "Auto Parry",
        autoKillerAttack = "Auto Swing / Lunge",
        espChams         = "Highlight / Chams",
        espKiller        = "Killer ESP",
        espSurvivors     = "Survivor ESP",
        espGenerators    = "Generator ESP",
        espPallets       = "Pallet ESP",
        espHooks         = "Hook ESP",
        espWindows       = "Window ESP",
        espGates         = "Exit Gate ESP",
        noDarkness       = "No Darkness",
        fullBright       = "Full Bright",
        noFog            = "No Fog",
        noShadows        = "No Shadows",
        fly              = "Fly",
        lockWalkSpeed    = "Lock Walk Speed",
        lockJumpPower    = "Lock Jump Power",
        infiniteJump     = "Infinite Jump",
        antiAfk          = "Anti AFK",
    }

    -- ====================== GAME DATA (VERIFIED VIA MCP) ======================
    local Data = {}
    Data.SKILL_CHECK_MODES = {
        "Great (102-116)",
        "Good (116-159)",
    }
    Data.KILLER_ATTACK_MODES = {
        "Lunge (Hold)",
        "Quick Swing (Tap)",
    }
    Data.PARRY_ATTACK_ANIMS = {
        ["rbxassetid://113691709436161"] = true, -- Slasher swing
        ["rbxassetid://75618342544502"]  = true, -- Killer basic attack
        ["rbxassetid://79310600168078"]  = true, -- Killer frenzy attack
    }
    Data.PARRY_LUNGE_ANIMS = {
        ["rbxassetid://129626174716003"] = true, -- Slasher lunge hold
        ["rbxassetid://93902163029544"]  = true, -- Killer lunge hold
        ["rbxassetid://104540716539347"] = true, -- Killer frenzy lunge hold
    }
    Data.PARRY_IGNORE_ANIMS = {
        ["rbxassetid://111387253672755"] = true, -- Slasher kick
        ["rbxassetid://114434795600925"] = true, -- Killer kick
        ["rbxassetid://98704572602731"]  = true, -- Slasher stun
    }
    ctx.Data = Data

    -- ====================== REMOTE REFERENCES ======================
    ctx.RemotesFolder = ReplicatedStorage:WaitForChild("Remotes", 10)
    ctx.PacketRemote  = nil
    ctx.Networking    = nil

    -- ====================== STATES ======================
    ctx.States = {
        -- Survivor
        autoSkillCheck  = false,
        skillCheckMode  = "Great (102-116)",
        autoParry       = false,
        parryRange      = 11,
        parryDelay      = 0,
        parryFaceKiller = true,
        -- Killer
        autoKillerAttack  = false,
        killerAttackMode  = "Lunge (Hold)",
        killerAttackRange = 13,
        killerAutoFace    = true,
        -- Visuals / ESP
        espChams          = false,
        espKiller         = false,
        espSurvivors      = false,
        espGenerators     = false,
        espPallets        = false,
        hideBrokenPallets = true,
        espHooks          = false,
        espWindows        = false,
        espGates          = false,
        noDarkness      = false,
        fullBright      = false,
        brightness      = 5,
        noFog           = false,
        noShadows       = false,
        -- Misc / Generic
        lockWalkSpeed     = false,
        walkSpeed         = 16,
        lockJumpPower     = false,
        jumpPower         = 50,
        infiniteJump      = false,
        fly               = false,
        flySpeed          = 25,
        antiAfk           = true,
        minimizeToTray    = false,
        showNotifications = true,
        unlockCursor      = true,
    }

    return ctx
end
