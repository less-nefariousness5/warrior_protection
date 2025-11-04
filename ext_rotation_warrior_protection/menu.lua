--[[
    Protection Warrior - Menu Configuration

    Menu system for Protection Warrior rotation with essential settings.
    Balanced between simplicity and configurability following reference pattern.
]]

---@meta menu
local m = core.menu
local key_helper = require("common/utility/key_helper")
local control_panel_helper = require("common/utility/control_panel_helper")

-- Constants
local PLUGIN_PREFIX = "prot_warrior"
local TTD_MIN = 1
local TTD_MAX = 120
local TTD_DEFAULT = 15
local HP_MIN = 1
local HP_MAX = 100

---Creates an ID with prefix for our rotation
---@param key string
local function id(key)
    return string.format("%s_%s", PLUGIN_PREFIX, key)
end

---@class prot_warrior_menu
local menu = {
    -- Global
    MAIN_TREE = m.tree_node(),
    GLOBAL_CHECK = m.checkbox(true, id("global_toggle")),

    -- Keybinds
    KEYBIND_TREE = m.tree_node(),
    ROTATION_KEYBIND = m.keybind(999, false, id("rotation_toggle")),
    COOLDOWNS_KEYBIND = m.keybind(999, false, id("cooldowns_toggle")),

    -- General
    GENERAL_TREE = m.tree_node(),
    AOE_THRESHOLD = m.slider_int(2, 10, 3, id("aoe_threshold")),
    USE_TTD_OPTIMIZATION = m.checkbox(true, id("use_ttd_optimization")),
    TTD_COOLDOWN_THRESHOLD = m.slider_int(TTD_MIN, TTD_MAX, 10, id("ttd_cooldown_threshold")),

    -- Cooldowns
    COOLDOWNS_TREE = m.tree_node(),

    AVATAR_TREE = m.tree_node(),
    AVATAR_CHECK = m.checkbox(true, id("avatar_toggle")),
    AVATAR_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("avatar_min_ttd")),

    RAVAGER_TREE = m.tree_node(),
    RAVAGER_CHECK = m.checkbox(true, id("ravager_toggle")),
    RAVAGER_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("ravager_min_ttd")),

    THUNDEROUS_ROAR_TREE = m.tree_node(),
    THUNDEROUS_ROAR_CHECK = m.checkbox(true, id("thunderous_roar_toggle")),
    THUNDEROUS_ROAR_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("thunderous_roar_min_ttd")),

    CHAMPIONS_SPEAR_TREE = m.tree_node(),
    CHAMPIONS_SPEAR_CHECK = m.checkbox(true, id("champions_spear_toggle")),
    CHAMPIONS_SPEAR_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("champions_spear_min_ttd")),

    -- Defensives
    DEFENSIVES_TREE = m.tree_node(),

    SHIELD_BLOCK_CHECK = m.checkbox(true, id("shield_block_toggle")),

    IGNORE_PAIN_TREE = m.tree_node(),
    IGNORE_PAIN_CHECK = m.checkbox(true, id("ignore_pain_toggle")),
    IGNORE_PAIN_RAGE_DUMP = m.slider_int(40, 100, 60, id("ignore_pain_rage_dump")),

    LAST_STAND_TREE = m.tree_node(),
    LAST_STAND_CHECK = m.checkbox(true, id("last_stand_toggle")),
    LAST_STAND_MAX_HP = m.slider_int(HP_MIN, HP_MAX, 40, id("last_stand_max_hp")),
    LAST_STAND_FUTURE_HP = m.slider_int(HP_MIN, HP_MAX, 60, id("last_stand_future_hp")),
    LAST_STAND_WITH_BOLSTER = m.checkbox(true, id("last_stand_with_bolster")),

    SHIELD_WALL_TREE = m.tree_node(),
    SHIELD_WALL_CHECK = m.checkbox(true, id("shield_wall_toggle")),
    SHIELD_WALL_MAX_HP = m.slider_int(HP_MIN, HP_MAX, 50, id("shield_wall_max_hp")),
    SHIELD_WALL_FUTURE_HP = m.slider_int(HP_MIN, HP_MAX, 50, id("shield_wall_future_hp")),

    SPELL_REFLECTION_TREE = m.tree_node(),
    SPELL_REFLECTION_CHECK = m.checkbox(true, id("spell_reflection_toggle")),
    SPELL_REFLECTION_MAGIC_PCT = m.slider_int(5, 30, 10, id("spell_reflection_magic_pct")),
    SPELL_REFLECTION_LAST_SECOND_PCT = m.slider_int(70, 99, 80, id("spell_reflection_last_second_pct")),

    IMPENDING_VICTORY_TREE = m.tree_node(),
    IMPENDING_VICTORY_CHECK = m.checkbox(true, id("impending_victory_toggle")),
    IMPENDING_VICTORY_MAX_HP = m.slider_int(HP_MIN, HP_MAX, 70, id("impending_victory_max_hp")),

    -- Utility
    UTILITY_TREE = m.tree_node(),
    AUTO_TAUNT = m.checkbox(true, id("auto_taunt")),
    AUTO_STANCE = m.checkbox(true, id("auto_stance")),
    DEFENSIVE_STANCE_HP = m.slider_int(HP_MIN, HP_MAX, 80, id("defensive_stance_hp")),

    -- QoL
    QOL_TREE = m.tree_node(),
    AUTO_LOOT = m.checkbox(false, id("auto_loot")),
    AUTO_POTION = m.checkbox(false, id("auto_potion")),
    POTION_HP_THRESHOLD = m.slider_int(HP_MIN, HP_MAX, 40, id("potion_hp_threshold")),
    ANTI_AFK = m.checkbox(false, id("anti_afk")),
    LEGION_REMIX = m.checkbox(false, id("legion_remix")),
}

---Returns true if the plugin is enabled
---@return boolean enabled
function menu:is_enabled()
    return self.GLOBAL_CHECK:get_state()
end

---Returns true if the plugin and rotation are enabled
---@return boolean enabled
function menu:is_rotation_enabled()
    return self.GLOBAL_CHECK:get_state() and self.ROTATION_KEYBIND:get_toggle_state()
end

---Returns true if cooldowns are enabled (no keybind = always enabled)
---@return boolean enabled
function menu:are_cooldowns_enabled()
    if self.COOLDOWNS_KEYBIND:get_key_code() == 999 then
        return true  -- No keybind = always enabled
    end
    return self.COOLDOWNS_KEYBIND:get_toggle_state()
end

---Alias our menu to M so its shorter when rendering
---@class prot_warrior_menu
local M = menu

-- Register menu render callback
core.register_on_render_menu_callback(function()
    M.MAIN_TREE:render("Protection Warrior", function()
        M.GLOBAL_CHECK:render("Plugin Enabled", "Global toggle for the plugin")

        if not M.GLOBAL_CHECK:get_state() then
            return
        end

        M.KEYBIND_TREE:render("Keybinds", function()
            M.ROTATION_KEYBIND:render("Rotation Enabled", "Toggles rotation on / off")
            M.COOLDOWNS_KEYBIND:render("Cooldowns Toggle", "Optional keybind to disable offensive cooldowns")
        end)

        M.GENERAL_TREE:render("General", function()
            M.AOE_THRESHOLD:render("AoE Threshold", "Number of enemies to switch to AoE rotation")
            M.USE_TTD_OPTIMIZATION:render("Use TTD Optimization", "Avoid wasting cooldowns on dying targets")

            if M.USE_TTD_OPTIMIZATION:get_state() then
                M.TTD_COOLDOWN_THRESHOLD:render("Min TTD for Cooldowns", "Don't use major cooldowns if target dies in X seconds")
            end
        end)

        M.COOLDOWNS_TREE:render("Offensive Cooldowns", function()
            M.AVATAR_TREE:render("Avatar", function()
                M.AVATAR_CHECK:render("Enabled", "Use Avatar on cooldown")
                if M.AVATAR_CHECK:get_state() then
                    M.AVATAR_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Avatar")
                end
            end)

            M.RAVAGER_TREE:render("Ravager", function()
                M.RAVAGER_CHECK:render("Enabled", "Use Ravager for AoE damage and rage generation")
                if M.RAVAGER_CHECK:get_state() then
                    M.RAVAGER_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Ravager")
                end
            end)

            M.THUNDEROUS_ROAR_TREE:render("Thunderous Roar", function()
                M.THUNDEROUS_ROAR_CHECK:render("Enabled", "Use Thunderous Roar for AoE bleed damage")
                if M.THUNDEROUS_ROAR_CHECK:get_state() then
                    M.THUNDEROUS_ROAR_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Thunderous Roar")
                end
            end)

            M.CHAMPIONS_SPEAR_TREE:render("Champion's Spear", function()
                M.CHAMPIONS_SPEAR_CHECK:render("Enabled", "Use Champion's Spear for damage and rage")
                if M.CHAMPIONS_SPEAR_CHECK:get_state() then
                    M.CHAMPIONS_SPEAR_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Champion's Spear")
                end
            end)
        end)

        M.DEFENSIVES_TREE:render("Defensive Cooldowns", function()
            M.SHIELD_BLOCK_CHECK:render("Shield Block", "Maintain 100% Shield Block uptime (30 rage, 2 charges)")

            M.IGNORE_PAIN_TREE:render("Ignore Pain", function()
                M.IGNORE_PAIN_CHECK:render("Enabled", "Auto manage Ignore Pain for rage dump and shield maintenance")
                if M.IGNORE_PAIN_CHECK:get_state() then
                    M.IGNORE_PAIN_RAGE_DUMP:render("Rage Dump Threshold", "Start dumping rage at this threshold to maintain shield")
                end
            end)

            M.LAST_STAND_TREE:render("Last Stand", function()
                M.LAST_STAND_CHECK:render("Enabled", "Use Last Stand for emergency or Bolster extension")
                if M.LAST_STAND_CHECK:get_state() then
                    M.LAST_STAND_MAX_HP:render("Emergency HP", "Emergency usage at this HP percentage")
                    M.LAST_STAND_FUTURE_HP:render("Predicted HP", "Preemptive usage at predicted HP percentage")
                    M.LAST_STAND_WITH_BOLSTER:render("Use with Bolster", "Cast when Shield Block active for free 15s Shield Block")
                end
            end)

            M.SHIELD_WALL_TREE:render("Shield Wall", function()
                M.SHIELD_WALL_CHECK:render("Enabled", "40% damage reduction for large spikes")
                if M.SHIELD_WALL_CHECK:get_state() then
                    M.SHIELD_WALL_MAX_HP:render("Max HP", "Use Shield Wall at this HP percentage")
                    M.SHIELD_WALL_FUTURE_HP:render("Predicted HP", "Use Shield Wall at predicted HP percentage")
                end
            end)

            M.SPELL_REFLECTION_TREE:render("Spell Reflection", function()
                M.SPELL_REFLECTION_CHECK:render("Enabled", "Reflect spells and reduce magic damage")
                if M.SPELL_REFLECTION_CHECK:get_state() then
                    M.SPELL_REFLECTION_MAGIC_PCT:render("Magic Damage %", "Use when taking X% of max HP in magic damage")
                    M.SPELL_REFLECTION_LAST_SECOND_PCT:render("Last Second Cast %", "Use at X% cast completion as backup interrupt (80% recommended)")
                end
            end)

            M.IMPENDING_VICTORY_TREE:render("Impending Victory", function()
                M.IMPENDING_VICTORY_CHECK:render("Enabled", "Self-heal that resets on kill")
                if M.IMPENDING_VICTORY_CHECK:get_state() then
                    M.IMPENDING_VICTORY_MAX_HP:render("Max HP", "Use when HP drops below this percentage")
                end
            end)
        end)

        M.UTILITY_TREE:render("Utility", function()
            M.AUTO_TAUNT:render("Auto Taunt", "Automatically taunt when losing threat")
            M.AUTO_STANCE:render("Auto Stance Swap", "Automatically swap Battle/Defensive Stance based on HP")
            if M.AUTO_STANCE:get_state() then
                M.DEFENSIVE_STANCE_HP:render("Defensive Stance HP", "Swap to Defensive Stance below this HP%")
            end
        end)

        M.QOL_TREE:render("Quality of Life", function()
            M.AUTO_LOOT:render("Auto Loot", "Automatically loot corpses out of combat")
            M.AUTO_POTION:render("Auto Health Potion", "Automatically use health potions")
            if M.AUTO_POTION:get_state() then
                M.POTION_HP_THRESHOLD:render("Potion HP Threshold", "Use potion when HP drops below this percentage")
            end
            M.ANTI_AFK:render("Anti-AFK", "Prevent AFK kick with tiny movements")
            M.LEGION_REMIX:render("Legion Remix", "Enable Twisted Crusade and Felspike abilities")
        end)
    end)
end)

-- Control panel callback
core.register_on_render_control_panel_callback(function()
    local elements = {}

    if not M.GLOBAL_CHECK:get_state() then
        return elements
    end

    control_panel_helper:insert_toggle(
        elements,
        {
            name = string.format("[Prot Warrior] Rotation (%s)",
                key_helper:get_key_name(M.ROTATION_KEYBIND:get_key_code())
            ),
            keybind = M.ROTATION_KEYBIND
        }
    )

    -- Only show cooldowns toggle if keybind is bound
    if M.COOLDOWNS_KEYBIND:get_key_code() ~= 999 then
        control_panel_helper:insert_toggle(
            elements,
            {
                name = string.format("[Prot Warrior] Cooldowns (%s)",
                    key_helper:get_key_name(M.COOLDOWNS_KEYBIND:get_key_code())
                ),
                keybind = M.COOLDOWNS_KEYBIND
            }
        )
    end

    return elements
end)

return menu
