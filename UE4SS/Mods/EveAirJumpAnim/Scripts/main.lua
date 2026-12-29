-- EveAirJumpAnim
-- Performs the game's own double jump (movement, animation and sound) while Eve is airborne.
-- Triggered by the custom event "EveAirJump" in the InfiniteJump Blueprint mod.
-- The Blueprint must NOT also call Launch Character, or the two jumps stack.

local UEHelpers = require("UEHelpers")

local EVENT_NAME = "EveAirJump"
local ENABLE_TEST_KEY = false -- set to true to trigger an air jump with F9
local MIN_INTERVAL = 0.15    -- seconds; ignores a duplicate trigger from the same press
local RESTORE_DELAY_MS = 100 -- the jump is consumed within a frame or two

local originalMax = nil -- JumpMaxCount to put back; nil when nothing is pending
local jumpId = 0
local lastJump = -1

local function Log(fmt, ...)
    print(string.format("[EveAirJumpAnim] " .. fmt .. "\n", ...))
end

local function GetEve()
    local pawn = UEHelpers.GetPlayer()
    if pawn and pawn:IsValid() and pawn:IsA("/Script/SB.SBCharacter") then return pawn end
    return nil
end

local function RestoreLater(id)
    ExecuteWithDelay(RESTORE_DELAY_MS, function()
        ExecuteInGameThread(function()
            -- A newer air jump has its own restore pending.
            if id ~= jumpId or originalMax == nil then return end
            local max = originalMax
            originalMax = nil
            local eve = GetEve()
            if eve then
                eve:StopJumping()
                eve.JumpMaxCount = max
            end
        end)
    end)
end

local function AirJump(source)
    local eve = GetEve()
    if not eve or not eve.CharacterMovement:IsFalling() then return end

    local now = os.clock()
    if lastJump >= 0 and now - lastJump < MIN_INTERVAL then return end
    lastJump = now

    if originalMax == nil then originalMax = eve.JumpMaxCount end
    jumpId = jumpId + 1

    -- Tell the game one jump was used and one is left, then use it.
    eve:StopJumping()
    eve.JumpMaxCount = 2
    eve.JumpCurrentCount = 1
    eve:Jump()
    RestoreLater(jumpId)
    Log("Air jump from %s", source)
end

local function SafeAirJump(source)
    local ok, err = pcall(AirJump, source)
    if not ok then Log("ERROR %s", tostring(err)) end
end

RegisterCustomEvent(EVENT_NAME, function() SafeAirJump("Blueprint") end)

if ENABLE_TEST_KEY then
    RegisterKeyBind(Key.F9, function()
        ExecuteInGameThread(function() SafeAirJump("F9") end)
    end)
end

Log("Release build loaded, waiting for event '%s'", EVENT_NAME)
