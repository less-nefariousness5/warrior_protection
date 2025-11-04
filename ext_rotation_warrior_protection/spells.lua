--[[
    Protection Warrior - Spells

    This file defines all spell objects using izi.spell().
    Spells are organized by category for easy reference.
]]

local izi = require("common/izi_sdk")

local M = {}

-- ============================================================================
-- BUILDERS (Generate Rage)
-- ============================================================================

M.SHIELD_SLAM = izi.spell(23922)
M.THUNDER_CLAP = izi.spell(6343)

-- ============================================================================
-- SPENDERS (Cost Rage)
-- ============================================================================

M.EXECUTE = izi.spell(163201)
M.REVENGE = izi.spell(6572)
M.IGNORE_PAIN = izi.spell(190456)
M.THUNDER_BLAST = izi.spell(435607)  -- Mountain Thane
M.DEMOLISH = izi.spell(436358)       -- Colossus (replaces Revenge at 3+ Colossal Might stacks)
M.DEVASTATE = izi.spell(20243)       -- Filler spender (30 rage) - only use if Devastator talent NOT taken
M.IMPENDING_VICTORY = izi.spell(202168)

-- ============================================================================
-- COOLDOWNS
-- ============================================================================

M.AVATAR = izi.spell(107574)
M.RAVAGER = izi.spell(228920)
M.LAST_STAND = izi.spell(12975)
M.SHIELD_WALL = izi.spell(871)
M.DEMORALIZING_SHOUT = izi.spell(1160)
M.SPELL_REFLECTION = izi.spell(23920)
M.CHAMPIONS_SPEAR = izi.spell(376079)
M.THUNDEROUS_ROAR = izi.spell(384318)

-- ============================================================================
-- UTILITIES
-- ============================================================================

M.CHARGE = izi.spell(100)
M.SHIELD_CHARGE = izi.spell(385952)
M.SHIELD_BLOCK = izi.spell(2565)

-- Stances
M.BATTLE_STANCE = izi.spell(386164)
M.DEFENSIVE_STANCE = izi.spell(386208)

-- Utility Spells
M.TAUNT = izi.spell(355)
M.HEROIC_THROW = izi.spell(57755)
M.SHATTERING_THROW = izi.spell(64382)
M.INTERVENE = izi.spell(3411)
M.HEROIC_LEAP = izi.spell(6544)
M.SHOCKWAVE = izi.spell(46968)
M.INTIMIDATING_SHOUT = izi.spell(5246)
M.RALLYING_CRY = izi.spell(97462)
M.BATTLE_SHOUT = izi.spell(6673)
M.BERSERKER_RAGE = izi.spell(18499)
M.PUMMEL = izi.spell(6552)
M.DISRUPTING_SHOUT = izi.spell(424752)
M.STORM_BOLT = izi.spell(107570)

-- ============================================================================
-- RACIAL ABILITIES
-- ============================================================================

M.BLOOD_FURY = izi.spell(20572)          -- Orc
M.BERSERKING = izi.spell(26297)          -- Troll
M.ARCANE_TORRENT = izi.spell(69179)      -- Blood Elf
M.LIGHTS_JUDGMENT = izi.spell(255647)    -- Lightforged Draenei
M.FIREBLOOD = izi.spell(265221)          -- Dark Iron Dwarf
M.ANCESTRAL_CALL = izi.spell(274738)     -- Mag'har Orc
M.BAG_OF_TRICKS = izi.spell(312411)      -- Vulpera

-- ============================================================================
-- LEGION REMIX SPELLS
-- ============================================================================

M.TWISTED_CRUSADE = izi.spell(1237711)
M.FELSPIKE = izi.spell(1242973)
M.REMIX_TIME = izi.spell(4598228)

return M
