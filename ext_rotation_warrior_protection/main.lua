--[[
    Protection Warrior - Main Rotation

    Flat structure following CLAUDE.md reference pattern.
    All rotation logic is inline with helper functions.

    Features:
    - Near 100% Shield Block uptime
    - Intelligent Ignore Pain for rage dump and shield maintenance
    - Predictive defensives with incoming damage forecasting
    - TTD optimization for cooldown usage
    - Talent detection (Bolster, Mountain Thane, Booming Voice)
    - Smart rage management and priority system
]]

-- Import dependencies
local SPELLS = require("spells")
local menu = require("menu")
local izi = require("common/izi_sdk")
local enums = require("common/enums")
local legion_esp = require("modules/qol/legion_remix_esp")
local legion_remix = require("modules/qol/legion_remix")
local auto_loot = require("modules/qol/auto_loot")
local anti_afk = require("modules/qol/anti_afk")
local health_potion = require("modules/qol/health_potion")

-- Apply IZI SDK patches
izi.apply()

-- Constants
local BUFFS = enums.buff_db

-- Configuration
local CONFIG = {
    -- Rage management
    RAGE_CAP = 100,
    SHIELD_BLOCK_COST = 30,
    IGNORE_PAIN_COST = 35,

    -- Shield Block
    SHIELD_BLOCK_REFRESH_WINDOW = 1.0,  -- Refresh when < 1s remaining

    -- Ignore Pain
    IGNORE_PAIN_MAX_ABSORB_PCT = 0.30,  -- 30% max HP cap

    -- AOE
    AOE_SPLASH_RADIUS = 8,

    -- Prediction
    DEFENSIVE_PREDICTION_WINDOW = 2.0,  -- Look ahead 2 seconds

    -- Remix Time
    MINIMUM_COOLDOWN_SEC = 30,  -- Minimum cooldown time to consider remix time
}

-- Remix Time constants
local REMIX_CASTING_MOVE_BUFF_IDS = {
    1242563,  -- Storm Surger
    12343774, -- Storm Surger
    1258589   -- Brewing storm
}

-- Cached state variables (updated each frame)
local ping_ms = 0
local ping_sec = 0
local game_time_ms = 0
local gcd = 0
local rage = 0
local shield_block_charges = 0
local shield_block_cooldown = 0
local shield_block_remaining = 0
local ignore_pain_remaining = 0
local ignore_pain_absorb_amount = 0

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

---Update cached state variables
---@param me game_object
local function update_cached_state(me)
    ping_ms = core.get_ping()
    ping_sec = ping_ms / 1000
    game_time_ms = izi.now_game_time_ms()
    gcd = me:gcd()
    rage = me:get_power(enums.power_type.RAGE)

    -- Shield Block state
    shield_block_charges = SPELLS.SHIELD_BLOCK:charges()
    shield_block_cooldown = SPELLS.SHIELD_BLOCK:cooldown_remains()
    shield_block_remaining = me:buff_remains_sec(BUFFS.SHIELD_BLOCK)

    -- Ignore Pain state
    ignore_pain_remaining = me:buff_remains_sec(BUFFS.IGNORE_PAIN)
    -- TODO: Track actual absorb amount if needed
end

---Check if target TTD is valid for cooldown usage
---@param target game_object
---@return boolean valid
local function is_ttd_valid_for_cooldown(target)
    if not menu.USE_TTD_OPTIMIZATION:get_state() then
        return true
    end

    local ttd = target:time_to_die()
    local threshold = menu.TTD_COOLDOWN_THRESHOLD:get()
    return ttd > threshold
end

---Check if we have Bolster talent
---@return boolean
local function has_bolster_talent()
    return core.spell_book.is_spell_learned(390675)  -- Bolster talent ID
end

---Check if we have Booming Voice talent
---@return boolean
local function has_booming_voice_talent()
    return core.spell_book.is_spell_learned(202743)  -- Booming Voice talent ID
end

---Check if we have Mountain Thane talents
---@return boolean
local function has_mountain_thane()
    return SPELLS.THUNDER_BLAST:is_learned()
end

---Get rage reservation for Shield Block
---@return number rage_to_reserve
local function get_shield_block_rage_reservation()
    -- Reserve rage if Shield Block is about to expire and no charges available
    if shield_block_charges == 0 and shield_block_remaining < 2.0 then
        return CONFIG.SHIELD_BLOCK_COST
    end
    return 0
end

---Calculate current Ignore Pain absorb as percentage of max HP
---@param me game_object
---@return number absorb_pct (0-100)
local function get_ignore_pain_absorb_pct(me)
    if ignore_pain_remaining <= 0 then
        return 0
    end

    -- Estimate: Each IP cast absorbs ~11% max HP
    -- This is simplified; actual tracking would require combat log parsing
    local max_hp = me:get_max_health()
    local estimated_absorb = ignore_pain_absorb_amount or 0

    return (estimated_absorb / max_hp) * 100
end

-- ============================================================================
-- UTILITY FUNCTION
-- ============================================================================

---Handles utility actions (QoL modules, consumables)
---@param me game_object
---@return boolean success
local function utility(me)
    -- Auto loot
    if menu.AUTO_LOOT:get_state() and not me:affecting_combat() then
        auto_loot.update(me, menu)
    end

    -- Anti-AFK (always runs when enabled, not just in combat)
    anti_afk.update(me, menu)

    -- Health potion
    health_potion.update(me, menu)

    -- Remix Time - automatically refresh cooldowns when they're on CD
    if me:affecting_combat() then
        -- Check if player has artifact trait that allows casting while moving
        local can_cast_while_moving = me:has_aura(REMIX_CASTING_MOVE_BUFF_IDS)
        
        -- Check if we should remix time (simplified - always true for warriors)
        local remix_time_valid = can_cast_while_moving or true
        
        if remix_time_valid then
            -- Check cooldowns are active
            local has_avatar = me:has_buff(BUFFS.AVATAR)
            local has_shield_wall = me:has_buff(BUFFS.SHIELD_WALL)
            local has_last_stand = me:has_buff(BUFFS.LAST_STAND)
            local has_twisted_crusade = me:has_buff(SPELLS.TWISTED_CRUSADE:id())
            
            -- Make sure no cooldowns are active
            local cooldowns_inactive = not has_avatar and not has_shield_wall 
                and not has_last_stand and not has_twisted_crusade
            
            -- If cooldowns are inactive we can check if we should remix time
            if cooldowns_inactive then
                -- Get the cooldown remaining time for each CD
                local avatar_cooldown_sec = SPELLS.AVATAR:cooldown_remains()
                local shield_wall_cooldown_sec = SPELLS.SHIELD_WALL:cooldown_remains()
                local last_stand_cooldown_sec = SPELLS.LAST_STAND:cooldown_remains()
                local twisted_crusade_cooldown_sec = SPELLS.TWISTED_CRUSADE:cooldown_remains()
                
                -- Get the highest cooldown remaining time
                local max_cooldown_sec = math.max(
                    avatar_cooldown_sec,
                    shield_wall_cooldown_sec,
                    last_stand_cooldown_sec,
                    twisted_crusade_cooldown_sec
                )
                
                -- Check if the highest cooldown remaining time is greater than or equal to the minimum cooldown time
                local should_remix_time = max_cooldown_sec >= CONFIG.MINIMUM_COOLDOWN_SEC
                
                -- If the highest cooldown remaining time is greater than or equal to the minimum cooldown time, cast Remix Time
                if should_remix_time then
                    if SPELLS.REMIX_TIME:cast_safe(nil, "Remix Time (Refresh Cooldowns)") then
                        return true
                    end
                end
            end
        end
    end

    return false
end

-- ============================================================================
-- DEFENSIVE FUNCTIONS
-- ============================================================================

---Manage Shield Block for 100% uptime
---@param me game_object
---@return boolean success
local function maintain_shield_block(me)
    if not menu.SHIELD_BLOCK_CHECK:get_state() then
        return false
    end

    if not me:affecting_combat() then
        return false
    end

    if rage < CONFIG.SHIELD_BLOCK_COST then
        return false
    end

    -- Priority 1: Emergency - no charges and not active
    if shield_block_charges == 0 and shield_block_remaining <= 0 then
        local success = SPELLS.SHIELD_BLOCK:cast_safe(me, "EMERGENCY: No Shield Block, no charges")
        return success
    end

    -- Priority 2: About to expire with no charges
    if shield_block_remaining < 1.5 and shield_block_charges == 0 then
        local success = SPELLS.SHIELD_BLOCK:cast_safe(me, string.format("URGENT: Expiring in %.1fs, no charges", shield_block_remaining))
        return success
    end

    -- Priority 3: Refresh window (< 1s remaining)
    if shield_block_remaining > 0 and shield_block_remaining < CONFIG.SHIELD_BLOCK_REFRESH_WINDOW and shield_block_charges > 0 then
        local success = SPELLS.SHIELD_BLOCK:cast_safe(me, string.format("Refresh (%.1fs remaining)", shield_block_remaining))
        return success
    end

    -- Priority 4: Not active but have charges
    if shield_block_remaining <= 0 and shield_block_charges > 0 then
        local success = SPELLS.SHIELD_BLOCK:cast_safe(me, "Activate Shield Block")
        return success
    end

    -- Priority 5: Prevent charge capping
    if shield_block_charges >= 2 and shield_block_cooldown < 3.0 then
        local success = SPELLS.SHIELD_BLOCK:cast_safe(me, string.format("Prevent cap (%d charges, recharge in %.1fs)", shield_block_charges, shield_block_cooldown))
        return success
    end

    return false
end

---Manage Ignore Pain for rage dump and shield maintenance
---@param me game_object
---@return boolean success
local function manage_ignore_pain(me)
    if not menu.IGNORE_PAIN_CHECK:get_state() then
        return false
    end

    if not me:affecting_combat() then
        return false
    end

    -- Check rage availability (reserve for Shield Block if needed)
    local rage_reservation = get_shield_block_rage_reservation()
    local available_rage = rage - rage_reservation

    if available_rage < CONFIG.IGNORE_PAIN_COST then
        return false
    end

    -- Check if at absorb cap (30% max HP)
    local current_absorb_pct = get_ignore_pain_absorb_pct(me)
    if current_absorb_pct >= 30 then
        return false  -- At cap, don't waste rage
    end

    -- Get rage dump threshold from menu
    local rage_dump_threshold = menu.IGNORE_PAIN_RAGE_DUMP:get()

    -- Priority 1: Rage dump to prevent capping
    if available_rage >= rage_dump_threshold then
        local success = SPELLS.IGNORE_PAIN:cast_safe(me, string.format("Rage dump (%.0f rage)", rage))
        return success
    end

    -- Priority 2: Maintain shield during active tanking
    if shield_block_remaining > 0 and current_absorb_pct < 20 then
        local success = SPELLS.IGNORE_PAIN:cast_safe(me, "Maintain shield during Shield Block")
        return success
    end

    return false
end

---Execute Last Stand logic
---@param me game_object
---@param target game_object
---@return boolean success
local function execute_last_stand(me, target)
    if not menu.LAST_STAND_CHECK:get_state() then
        return false
    end

    if me:has_buff(BUFFS.LAST_STAND) then
        return false
    end

    -- Check TTD
    if target and target:is_valid() and target:is_alive() then
        if not is_ttd_valid_for_cooldown(target) then
            return false
        end
    end

    local hp_pct = me:get_health_percentage()
    local has_bolster = has_bolster_talent()

    -- Bolster synergy: Use when Shield Block active and low charges
    if has_bolster and menu.LAST_STAND_WITH_BOLSTER:get_state() then
        if me:has_buff(BUFFS.SHIELD_BLOCK) and shield_block_charges <= 1 then
            local success = SPELLS.LAST_STAND:cast_safe(me, "Bolster synergy (free 15s Shield Block)")
            return success
        end
    end

    -- Emergency usage
    local emergency_hp = menu.LAST_STAND_MAX_HP:get()
    if hp_pct <= emergency_hp then
        local success = SPELLS.LAST_STAND:cast_safe(me, string.format("Emergency (%.1f%% HP)", hp_pct))
        return success
    end

    -- Preemptive usage (predicted HP)
    local future_hp = me:get_health_percentage_inc(CONFIG.DEFENSIVE_PREDICTION_WINDOW)
    local preemptive_hp = menu.LAST_STAND_FUTURE_HP:get()
    if future_hp <= preemptive_hp and not me:has_buff(BUFFS.SHIELD_WALL) then
        local success = SPELLS.LAST_STAND:cast_safe(me, string.format("Preemptive (predicted %.1f%% HP)", future_hp))
        return success
    end

    return false
end

---Execute Shield Wall logic
---@param me game_object
---@return boolean success
local function execute_shield_wall(me)
    if not menu.SHIELD_WALL_CHECK:get_state() then
        return false
    end

    if me:has_buff(BUFFS.SHIELD_WALL) then
        return false
    end

    local hp_pct = me:get_health_percentage()
    local future_hp = me:get_health_percentage_inc(CONFIG.DEFENSIVE_PREDICTION_WINDOW)

    -- Use if current HP below threshold
    local hp_threshold = menu.SHIELD_WALL_MAX_HP:get()
    if hp_pct <= hp_threshold then
        local success = SPELLS.SHIELD_WALL:cast_safe(me, string.format("HP threshold (%.1f%% HP)", hp_pct))
        return success
    end

    -- Use if predicted HP below threshold
    local future_hp_threshold = menu.SHIELD_WALL_FUTURE_HP:get()
    if future_hp <= future_hp_threshold then
        local success = SPELLS.SHIELD_WALL:cast_safe(me, string.format("Predicted HP (%.1f%% future HP)", future_hp))
        return success
    end

    return false
end

---Execute Spell Reflection logic
---@param me game_object
---@param target game_object
---@return boolean success
local function execute_spell_reflection(me, target)
    if not menu.SPELL_REFLECTION_CHECK:get_state() then
        return false
    end

    if me:has_buff(BUFFS.SPELL_REFLECTION) then
        return false
    end

    -- Don't overlap with Shield Wall (Shield Wall is stronger)
    if me:has_buff(BUFFS.SHIELD_WALL) then
        return false
    end

    -- Cache menu values
    local last_second_threshold = menu.SPELL_REFLECTION_LAST_SECOND_PCT:get()
    
    -- Priority 1A: Last-second interrupt (backup if interrupts missed)
    -- Check cast percentage for near-completion casts (80-99% by default)
    if target and target:is_valid() and target:is_alive() and target:is_casting() then
        local cast_pct = target:get_channeling_or_casting_pct()  -- 0-100% progress
        local remaining_sec = target:get_cast_remaining_sec()
        
        -- Last-second backup: Cast is near completion (configurable threshold, default 80%)
        -- This catches casts that weren't interrupted in time
        if cast_pct >= last_second_threshold and cast_pct < 100 and remaining_sec <= 0.5 then
            local success = SPELLS.SPELL_REFLECTION:cast_safe(me, string.format("LAST SECOND: Reflect (%.0f%% cast, %.2fs)", cast_pct, remaining_sec))
            if success then
                return true
            end
        end
    end

    -- Check all enemies for last-second casts
    local enemies = izi.enemies(30)
    for i = 1, #enemies do
        local enemy = enemies[i]
        if enemy and enemy:is_valid() and enemy:is_alive() and enemy:is_casting() then
            local cast_pct = enemy:get_channeling_or_casting_pct()
            local remaining_sec = enemy:get_cast_remaining_sec()
            
            if cast_pct >= last_second_threshold and cast_pct < 100 and remaining_sec <= 0.5 and enemy:distance() <= 40 then
                local success = SPELLS.SPELL_REFLECTION:cast_safe(me, string.format("LAST SECOND: Enemy cast (%.0f%%)", cast_pct))
                if success then
                    return true
                end
            end
        end
    end

    -- Priority 1B: Reactive - Reflect enemy casts (early/intermediate timing)
    -- Check primary target first
    if target and target:is_valid() and target:is_alive() and target:is_casting() then
        local remaining_sec = target:get_cast_remaining_sec()
        local cast_pct = target:get_channeling_or_casting_pct()
        
        -- Only reflect if we have enough time and cast isn't too late (avoid duplicates with Priority 1A)
        if remaining_sec > (ping_sec + 0.2) and remaining_sec < 2.0 and cast_pct < last_second_threshold then
            local success = SPELLS.SPELL_REFLECTION:cast_safe(me, string.format("Reflect cast (%.1fs remaining, %.0f%%)", remaining_sec, cast_pct))
            if success then
                return true
            end
        end
    end

    -- Check all nearby enemies for magic casts (early/intermediate timing)
    local enemies_for_early = izi.enemies(30)  -- Check up to 30 yards
    for i = 1, #enemies_for_early do
        local enemy = enemies_for_early[i]
        if enemy and enemy:is_valid() and enemy:is_alive() and enemy:is_casting() then
            local remaining_sec = enemy:get_cast_remaining_sec()
            local cast_pct = enemy:get_channeling_or_casting_pct()
            
            -- Only reflect if timing is right, enemy is in range, and cast isn't too late
            if remaining_sec > (ping_sec + 0.2) and remaining_sec < 2.0 and enemy:distance() <= 40 and cast_pct < last_second_threshold then
                local success = SPELLS.SPELL_REFLECTION:cast_safe(me, string.format("Reflect enemy cast (%.1fs, %.0f%%)", remaining_sec, cast_pct))
                if success then
                    return true
                end
            end
        end
    end

    -- Priority 2: Proactive - Magic damage reduction using cast_defensive API
    -- This uses the SDK's built-in magic damage threshold filtering
    local magic_threshold = menu.SPELL_REFLECTION_MAGIC_PCT:get()
    
    ---@type defensive_filters
    local defensive_filters = {
        block_time = 2.0,  -- Prevent rapid re-casting
        health_percentage_threshold_raw = 100,  -- Don't trigger on current HP alone
        health_percentage_threshold_incoming = 100,  -- Always allow if magic damage threshold met
        magical_damage_percentage_threshold = magic_threshold  -- Key: only cast if magic dmg % >= threshold
    }
    
    -- Use cast_defensive for intelligent magic damage filtering
    local success = SPELLS.SPELL_REFLECTION:cast_defensive(me, defensive_filters, "Spell Reflection (Magic Damage)", { skip_gcd = true })
    if success then
        return true
    end

    return false
end

---Execute Demoralizing Shout logic
---@param me game_object
---@return boolean success
local function execute_demoralizing_shout(me)
    -- Don't use with Shield Wall active
    if me:has_buff(BUFFS.SHIELD_WALL) then
        return false
    end

    local has_booming_voice = has_booming_voice_talent()

    if has_booming_voice then
        -- With Booming Voice: Use on cooldown for damage/rage
        local enemies = izi.enemies(15)
        if #enemies > 0 then
            local success = SPELLS.DEMORALIZING_SHOUT:cast_safe(me, "On cooldown (Booming Voice)")
            return success
        end
    else
        -- Without Booming Voice: Defensive usage
        local hp_pct = me:get_health_percentage()
        if hp_pct <= 70 then
            local enemies = izi.enemies(15)
            if #enemies > 0 then
                local success = SPELLS.DEMORALIZING_SHOUT:cast_safe(me, string.format("Defensive (%.1f%% HP)", hp_pct))
                return success
            end
        end
    end

    return false
end

---Execute Impending Victory logic
---@param me game_object
---@return boolean success
local function execute_impending_victory(me)
    if not menu.IMPENDING_VICTORY_CHECK:get_state() then
        return false
    end

    local hp_pct = me:get_health_percentage()
    local threshold = menu.IMPENDING_VICTORY_MAX_HP:get()

    if hp_pct <= threshold then
        local success = SPELLS.IMPENDING_VICTORY:cast_safe(me, string.format("Self-heal (%.1f%% HP)", hp_pct))
        return success
    end

    return false
end

---Master defensives function
---@param me game_object
---@param target game_object
---@return boolean success
local function defensives(me, target)
    -- Priority order: Emergency > Proactive > Reactive

    if execute_last_stand(me, target) then return true end
    if execute_shield_wall(me) then return true end
    if execute_spell_reflection(me, target) then return true end
    if execute_demoralizing_shout(me) then return true end
    if execute_impending_victory(me) then return true end

    return false
end

-- ============================================================================
-- ROTATION FUNCTIONS
-- ============================================================================

---Single target rotation
---@param me game_object
---@param target game_object
---@return boolean success
local function single_target(me, target)
    local ttd = target:time_to_die()

    -- Cooldowns (if enabled and TTD valid)
    if menu:are_cooldowns_enabled() and is_ttd_valid_for_cooldown(target) then
        -- Avatar
        if menu.AVATAR_CHECK:get_state() then
            if SPELLS.AVATAR:cast_safe(me, "Major cooldown") then
                return true
            end
        end

        -- Ravager
        if menu.RAVAGER_CHECK:get_state() then
            if SPELLS.RAVAGER:cast_safe(me, "AoE damage + rage") then
                return true
            end
        end

        -- Thunderous Roar
        if menu.THUNDEROUS_ROAR_CHECK:get_state() then
            if SPELLS.THUNDEROUS_ROAR:cast_safe(me, "AoE bleed") then
                return true
            end
        end

        -- Champion's Spear
        if menu.CHAMPIONS_SPEAR_CHECK:get_state() then
            if SPELLS.CHAMPIONS_SPEAR:cast_safe(target, "Damage + rage") then
                return true
            end
        end
    end

    -- Legion Remix abilities (Twisted Crusade + Felspike)
    if legion_remix.Execute(legion_remix, me, target, menu) then
        return true
    end

    -- Shield Slam (primary builder)
    if SPELLS.SHIELD_SLAM:cast_safe(target, "Primary builder") then
        return true
    end

    -- Thunder Blast (Mountain Thane - high priority spender)
    if has_mountain_thane() and SPELLS.THUNDER_BLAST:charges() > 0 then
        if SPELLS.THUNDER_BLAST:cast_safe(me, "Mountain Thane spender") then
            return true
        end
    end

    -- Execute (with Sudden Death proc or rage dump)
    if me:has_buff(BUFFS.SUDDEN_DEATH) then
        if SPELLS.EXECUTE:cast_safe(target, "Sudden Death proc (free)") then
            return true
        end
    end

    -- Thunder Clap (builder + debuff)
    if SPELLS.THUNDER_CLAP:cast_safe(me, "Builder + debuff") then
        return true
    end

    -- Revenge (with proc or rage dump)
    if me:has_buff(BUFFS.REVENGE) then
        if SPELLS.REVENGE:cast_safe(target, "Revenge proc (free)") then
            return true
        end
    end

    -- Rage dump spenders (when rage high and shield not at cap)
    local rage_reservation = get_shield_block_rage_reservation()
    local available_rage = rage - rage_reservation

    if available_rage >= 80 then
        -- Execute for rage dump
        if SPELLS.EXECUTE:cast_safe(target, "Rage dump Execute") then
            return true
        end

        -- Revenge for rage dump
        if SPELLS.REVENGE:cast_safe(target, "Rage dump Revenge") then
            return true
        end
    end

    -- Devastate (filler if Devastator talent NOT taken)
    if SPELLS.DEVASTATE:is_learned() and not core.spell_book.is_spell_learned(236279) then
        if SPELLS.DEVASTATE:cast_safe(target, "Filler spender") then
            return true
        end
    end

    return false
end

---AoE rotation
---@param me game_object
---@param target game_object
---@param enemies number
---@return boolean success
local function aoe(me, target, enemies)
    local ttd = target:time_to_die()

    -- Cooldowns (if enabled and TTD valid)
    if menu:are_cooldowns_enabled() and is_ttd_valid_for_cooldown(target) then
        if menu.AVATAR_CHECK:get_state() then
            if SPELLS.AVATAR:cast_safe(me, "AoE cooldown") then
                return true
            end
        end

        if menu.RAVAGER_CHECK:get_state() then
            if SPELLS.RAVAGER:cast_safe(me, "AoE damage") then
                return true
            end
        end

        if menu.THUNDEROUS_ROAR_CHECK:get_state() then
            if SPELLS.THUNDEROUS_ROAR:cast_safe(me, "AoE bleed") then
                return true
            end
        end
    end

    -- Legion Remix abilities (Twisted Crusade + Felspike)
    if legion_remix.Execute(legion_remix, me, target, menu) then
        return true
    end

    -- Thunder Blast (AoE spender)
    if has_mountain_thane() and SPELLS.THUNDER_BLAST:charges() > 0 then
        if SPELLS.THUNDER_BLAST:cast_safe(me, "AoE Thunder Blast") then
            return true
        end
    end

    -- Thunder Clap (AoE builder)
    if SPELLS.THUNDER_CLAP:cast_safe(me, "AoE builder") then
        return true
    end

    -- Shield Slam
    if SPELLS.SHIELD_SLAM:cast_safe(target, "AoE Shield Slam") then
        return true
    end

    -- Revenge (AoE damage)
    if SPELLS.REVENGE:cast_safe(target, "AoE Revenge") then
        return true
    end

    return false
end

-- ============================================================================
-- MAIN UPDATE CALLBACK
-- ============================================================================

core.register_on_update_callback(function()
    -- Check if rotation is enabled
    if not menu:is_rotation_enabled() then
        return
    end

    -- Get player
    local me = izi.me()
    if not (me and me.is_valid and me:is_valid()) then
        return
    end

    -- Update cached state
    update_cached_state(me)

    -- Skip if mounted
    if me:is_mounted() then
        return
    end

    -- Utility first (QoL modules)
    if utility(me) then
        return
    end

    -- Skip rotation if not in combat
    if not me:affecting_combat() then
        return
    end

    -- Get targets from target selector
    local targets = izi.get_ts_targets()
    if not targets or #targets == 0 then
        return
    end

    -- Main target
    local target = targets[1]
    if not (target and target:is_valid()) then
        return
    end

    -- Skip immune or weak CC targets
    if target:is_damage_immune(target.DMG.ANY) then
        return
    end
    if target:is_cc_weak() then
        return
    end

    -- Shield Block maintenance (highest priority after targeting)
    if maintain_shield_block(me) then
        return
    end

    -- Ignore Pain management (rage dump + shield maintenance)
    if manage_ignore_pain(me) then
        return
    end

    -- Defensive cooldowns
    if defensives(me, target) then
        return
    end

    -- Determine AoE vs Single Target
    local enemy_count = target:get_enemies_in_splash_range_count(CONFIG.AOE_SPLASH_RADIUS)
    local aoe_threshold = menu.AOE_THRESHOLD:get()
    local is_aoe = enemy_count >= aoe_threshold

    -- Execute rotation
    if is_aoe then
        if aoe(me, target, enemy_count) then
            return
        end
    else
        if single_target(me, target) then
            return
        end
    end
end)

-- ============================================================================
-- ESP MODULE REGISTRATION
-- ============================================================================

-- Initialize ESP module
if legion_esp then
    legion_esp:Initialize()
end

-- Initialize QoL modules
if anti_afk then
    anti_afk:Initialize()
end

if health_potion then
    health_potion:Initialize()
end

-- Register ESP update callback (runs every frame)
core.register_on_update_callback(function()
    -- Only run ESP when enabled in menu
    if menu.LEGION_REMIX:get_state() then
        legion_esp:OnUpdate()
    end
end)

-- Register ESP render callback (runs every frame for drawing)
core.register_on_render_callback(function()
    -- Only run ESP when enabled in menu
    if menu.LEGION_REMIX:get_state() then
        legion_esp:OnRender()
    end
end)
