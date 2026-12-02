local AddName, Ns = ...
local L = Ns.L
local issecretvalue = Ns.issecretvalue
local Safe = Ns.Safe

------------------------------
--		Options Equates		--
------------------------------
local Both, MainHand, OffHand, SameLevel, BossLevel, Auto, Enhanced, Base, Value, Rating = 3, 1, 2, 1, 2, 3, 1, 2, 1, 2
local Percentage = 1

------------------------------
--		Weapon Skills		--
------------------------------

local UNARMED_SKILL = 162
local FERAL_COMBAT_SKILL = 3014
local WEAPON_SKILL_ID = {
	[Enum.ItemWeaponSubclass.Sword1H] = 43,
	[Enum.ItemWeaponSubclass.Axe1H] = 44,
	[Enum.ItemWeaponSubclass.Bows] = 45,
	[Enum.ItemWeaponSubclass.Guns] = 46,
	[Enum.ItemWeaponSubclass.Mace1H] = 54,
	[Enum.ItemWeaponSubclass.Sword2H] = 55,
	[Enum.ItemWeaponSubclass.Staff] = 136,
	[Enum.ItemWeaponSubclass.Mace2H] = 160,
	[Enum.ItemWeaponSubclass.Axe2H] = 172,
	[Enum.ItemWeaponSubclass.Dagger] = 173,
	[Enum.ItemWeaponSubclass.Thrown] = 176,
	[Enum.ItemWeaponSubclass.Crossbow] = 226,
	[Enum.ItemWeaponSubclass.Wand] = 228,
	[Enum.ItemWeaponSubclass.Polearm] = 229,
	[Enum.ItemWeaponSubclass.Unarmed] = 162,
}

local function GetSkillRank(skillID)
	local skillInfo = C_SkillInfo.GetSkillLineInfoByID(skillID)
	if skillInfo then
		return skillInfo.rank + skillInfo.modifier
	end
	return (Ns.playerLevel or 0) * 5
end

local function GetWeaponSkill(slot)
	if Ns.classFilename == "DRUID" and GetShapeshiftForm() ~= 0 then
		return GetSkillRank(FERAL_COMBAT_SKILL)
	end

	local skillID = UNARMED_SKILL
	local itemID = GetInventoryItemID("player", slot)
	if itemID then
		local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
		if classID == Enum.ItemClass.Weapon then
			skillID = WEAPON_SKILL_ID[subclassID] or UNARMED_SKILL
		end
	end

	return GetSkillRank(skillID)
end

local function HasOffhandWeapon()
	local itemID = GetInventoryItemID("player", 17)
	if not itemID then return false end
	local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemID)
	return classID == Enum.ItemClass.Weapon
end

local function FloorValue(value)
	if issecretvalue(value) then return value end
	return math.floor(value)
end

local cachedHitModifier = 0

local function GetSafeHitModifier()
	local hitChance = GetHitModifier()
	if hitChance ~= nil and not issecretvalue(hitChance) then
		cachedHitModifier = hitChance
	end
	return cachedHitModifier
end

------------------------------
--		Global Updater		--
------------------------------

Ns.missMod, Ns.meleeSameLevel, Ns.meleeBossLevel = 0,0,0

function Ns.MeleeUpdate()

 	Ns.targetLevel = Ns.playerLevel + 3
	if UnitCanAttack("player", "target") then
		Ns.targetLevel = UnitLevel("target")
		if Ns.targetLevel <= 0 then
			Ns.targetLevel = Ns.playerLevel + 3
		end
	end

	-- Miss
	Ns.meleeSameLevel = 0
	Ns.meleeBossLevel = 0
	local mWeaponSkill = GetWeaponSkill(16)
	local levelDiffDef = 0
	levelDiffDef = Ns.targetLevel - Ns.playerLevel
	local liveDefense = Ns.playerLevel * 5
	local bossDefense = (Ns.playerLevel + levelDiffDef) * 5
	local meleeSkillDiff = liveDefense - mWeaponSkill
	local bossSkillDiff = bossDefense - mWeaponSkill
	local bossSkillMod = bossDefense - mWeaponSkill
	Ns.missMod = 0
	local isOffHand = HasOffhandWeapon()
	local hitChance = GetSafeHitModifier()

	if isOffHand then
		if meleeSkillDiff > 10 then
			Ns.meleeSameLevel = (26 + ((meleeSkillDiff - 10) * 0.4))
			Ns.meleeSameLevel = Ns.meleeSameLevel - hitChance
		elseif meleeSkillDiff <= 10 then
			Ns.meleeSameLevel = (24 + ((meleeSkillDiff) * 0.1))
			Ns.meleeSameLevel = Ns.meleeSameLevel - hitChance
		end
		if bossSkillDiff > 10 then
			Ns.meleeBossLevel = (26 + ((bossSkillDiff - 10) * 0.4))
			Ns.meleeBossLevel = Ns.meleeBossLevel - hitChance
			Ns.missMod = (26 + ((bossSkillMod - 10) * 0.4))
			Ns.missMod = Ns.missMod - hitChance
		elseif bossSkillDiff <= 10 then
			Ns.meleeBossLevel = (24 + ((bossSkillDiff) * 0.1))
			Ns.meleeBossLevel = Ns.meleeBossLevel - hitChance
			Ns.missMod = (26 + ((bossSkillMod - 10) * 0.4))
			Ns.missMod = Ns.missMod - hitChance
		end
	else
		if Ns.shapeshitCheck() then
			Ns.meleeSameLevel = 5 - hitChance
			Ns.meleeBossLevel = 9 - hitChance
		else
			if meleeSkillDiff > 10 then
				Ns.meleeSameLevel = (7 + ((meleeSkillDiff - 10) * 0.4))
				Ns.meleeSameLevel = Ns.meleeSameLevel - hitChance
			elseif meleeSkillDiff <= 10 then
				Ns.meleeSameLevel = (5 + ((meleeSkillDiff) * 0.1))
				Ns.meleeSameLevel = Ns.meleeSameLevel - hitChance
			end
			if bossSkillDiff > 10 then
				Ns.meleeBossLevel = (7 + ((bossSkillDiff - 10) * 0.4))
				Ns.meleeBossLevel = Ns.meleeBossLevel - hitChance
				Ns.missMod = (7 + ((bossSkillMod - 10) * 0.4))
				Ns.missMod = Ns.missMod - hitChance
			elseif bossSkillDiff <= 10 then
				Ns.meleeBossLevel = (5 + ((bossSkillDiff) * 0.1))
				Ns.meleeBossLevel = Ns.meleeBossLevel - hitChance
				Ns.missMod = (5 + ((bossSkillMod - 10) * 0.1))
				Ns.missMod = Ns.missMod - hitChance
			end
		end
	end

	if Ns.meleeSameLevel < 0 then
		Ns.meleeSameLevel = 0
	elseif Ns.meleeSameLevel > 100 then
		Ns.meleeSameLevel = 100
	end
	if Ns.meleeBossLevel < 0 then
		Ns.meleeBossLevel = 0
	elseif Ns.meleeBossLevel > 100 then
		Ns.meleeBossLevel = 100
	end

end
------------------------------------------------

-- Attack Power
function Ns.FunctionList.AP(HUD, data, options, ...)

	local base, posBuff, negBuff = UnitAttackPower("player")
	local attackPower
	if not issecretvalue(base) and not issecretvalue(posBuff) and not issecretvalue(negBuff) then
		attackPower = base + posBuff + negBuff
	else
		attackPower = base
	end
	local debuffColor = ""

	if negBuff ~= nil and not issecretvalue(negBuff) and negBuff < 0 then
		debuffColor = Ns.redText
	end

	HUD:UpdateText(data, debuffColor .. Ns.DecimalNumber(options.Decimals_Default, attackPower))
end
------------------------------------------------

-- Attack Power vs Undead
local cachedUndeadAP = 0

function Ns.FunctionList.APUD(HUD, data, options, ...)

	local udTrinket = 0
	local markTrinket = 0
	local mhEnchant = 0
	local ohEnchant = 0
	local slayerSet = 0
	local trinketCheck = GetInventoryItemID("player", 13);
	local trinketCheck2 = GetInventoryItemID("player", 14);
	local glovesCheck = GetInventoryItemID("player", 10);
	local bracersCheck = GetInventoryItemID("player", 9);
	local chestCheck = GetInventoryItemID("player", 5);
	local mainHandEnchant = C_PaperDollInfo.GetTemporaryEnchantmentInfo(INVSLOT_MAINHAND)
	local offHandEnchant = C_PaperDollInfo.GetTemporaryEnchantmentInfo(INVSLOT_OFFHAND)
	local mainHandEnchantID = mainHandEnchant and mainHandEnchant.enchantID
	local offHandEnchantId = offHandEnchant and offHandEnchant.enchantID
	if trinketCheck == 13209 or trinketCheck2 == 13209 then
		udTrinket = 81
	end
	if trinketCheck == 23206 or trinketCheck2 == 23206 then
		markTrinket = 150
	end
	if (mainHandEnchantID == 2684) then
		mhEnchant = 100
	end
	if (offHandEnchantId == 2684) then
		ohEnchant = 100
	end
	if glovesCheck == 23078 or glovesCheck == 23081 then
		slayerSet = slayerSet + 60
	end
	if bracersCheck == 23093 or bracersCheck == 23090 then
		slayerSet = slayerSet + 45
	end
	if chestCheck == 23087 or chestCheck == 23089 then
		slayerSet = slayerSet + 81
	end

	local base, posBuff, negBuff = UnitAttackPower("player")
	local undeadAP
	if not issecretvalue(base) and not issecretvalue(posBuff) and not issecretvalue(negBuff) then
		undeadAP = base + posBuff + negBuff + mhEnchant + ohEnchant + udTrinket + markTrinket + slayerSet
		cachedUndeadAP = undeadAP
	else
		undeadAP = cachedUndeadAP ~= 0 and cachedUndeadAP or base
	end

	HUD:UpdateText(data, Ns.DecimalNumber(options.Decimals_Default, undeadAP))
end
------------------------------------------------

-- Damage
function Ns.FunctionList.DMG(HUD, data, options, ...)

	local EB = options.Main_Off_Auto
	local lowDmg, hiDmg, offlowDmg, offhiDmg, _, negBuff, _ = UnitDamage("player")
	local hasOffhand = HasOffhandWeapon()
	local maxDamage = hiDmg
	local lowDamage = lowDmg
	local maxDamageOH = offhiDmg
	local lowDamageOH = offlowDmg
	local debuffColor = ""
	local returnText

	if options.Display_Average then
		if not issecretvalue(maxDamage) and not issecretvalue(lowDamage) then
			maxDamage = (maxDamage + lowDamage) / 2
		end
		if not issecretvalue(maxDamageOH) and not issecretvalue(lowDamageOH) then
			maxDamageOH = (maxDamageOH + lowDamageOH) / 2
		end
	end

	local maxDamageAlt = maxDamageOH

	if hasOffhand then
		maxDamageOH = "/" .. Ns.DecimalNumber(options.Decimals_Default, FloorValue(maxDamageOH))
	else
		maxDamageOH = ""
	end

	 if negBuff ~= nil and not issecretvalue(negBuff) and negBuff < 0 then
		debuffColor = Ns.redText
	end

	if Ns.Band(EB, MainHand) then
		returnText = debuffColor .. Ns.DecimalNumber(options.Decimals_Default, FloorValue(maxDamage))
	end
	if  Ns.Band(EB, OffHand) then
		returnText = Ns.DecimalNumber(options.Decimals_Default, FloorValue(maxDamageAlt))
	end
	if Ns.Band(EB, Auto) then
		returnText = Ns.DecimalNumber(options.Decimals_Default, FloorValue(maxDamage)) .. maxDamageOH
	end

	if returnText == nil then
		returnText = ""
	end

	HUD:UpdateText(data, returnText)
end
------------------------------------------------

-- DPS
local cachedMeleeDPS, cachedMeleeDPSOH = 0, 0

function Ns.FunctionList.mDPS(HUD, data, options, ...)

	local EB = options.Main_Off_Auto
	local lowDmg, hiDmg, offlowDmg, offhiDmg, _, negBuff, _ = UnitDamage("player")
	local hasOffhand = HasOffhandWeapon()
	local mainSpeed= UnitAttackSpeed("player")
	local maxDamage = hiDmg
	local lowDamage = lowDmg
	local maxDamageOH = offhiDmg
	local lowDamageOH = offlowDmg
	local DPS = 0
	local DPSOH = 0
	local debuffColor = ""
	local returnText

	if options.Display_Average then
		if not issecretvalue(maxDamage) and not issecretvalue(lowDamage) then
			maxDamage = (maxDamage + lowDamage) / 2
		end
		if not issecretvalue(maxDamageOH) and not issecretvalue(lowDamageOH) then
			maxDamageOH = (maxDamageOH + lowDamageOH) / 2
		end
	end

	if not issecretvalue(mainSpeed) and mainSpeed ~= 0
		and not issecretvalue(lowDamage) and not issecretvalue(maxDamage)
		and not issecretvalue(lowDamageOH) and not issecretvalue(maxDamageOH) then
		DPS = ((lowDamage + maxDamage) / 2) / mainSpeed
		DPSOH = ((lowDamageOH + maxDamageOH) / 2) / mainSpeed
		cachedMeleeDPS, cachedMeleeDPSOH = DPS, DPSOH
	else
		DPS, DPSOH = cachedMeleeDPS, cachedMeleeDPSOH
	end

	local DPSOH2 = DPSOH

	if hasOffhand then
		DPSOH = "/" .. Ns.DecimalNumber(options.Decimals_Default, math.floor(DPSOH+1))
	else
		DPSOH = ""
	end

	if negBuff ~= nil and not issecretvalue(negBuff) and negBuff < 0 then debuffColor = Ns.redText end

	if Ns.Band(EB, MainHand) then returnText = debuffColor .. Ns.DecimalNumber(options.Decimals_Default, math.floor(DPS+1)) end
	if Ns.Band(EB, OffHand) then returnText = Ns.DecimalNumber(options.Decimals_Default, math.floor(DPSOH2+1)) end
	if Ns.Band(EB, Auto) then returnText = Ns.DecimalNumber(options.Decimals_Default, math.floor(DPS+1)) .. DPSOH end
	if returnText == nil then returnText = "" end

	HUD:UpdateText(data, returnText)
end
------------------------------------------------

-- Critical
function Ns.FunctionList.Crit(HUD, data, options, ...)

	local EB = options.Level_Same_Boss
	local critChance = GetCritChance()
	local critBoss = critChance
	local levelDifference = 0
	local critAura = 0
	local capColor = ""
	local statusbar = 0
	local returnText
	local decimals = Ns.DecimalFormat(options.Decimals_Two, "%%")
	levelDifference = Ns.targetLevel - Ns.playerLevel

	if levelDifference <= 0 then
		levelDifference = 0
		critAura = 0
	elseif levelDifference >= 3 then
		critAura = 1.8
	end

	if not issecretvalue(critChance) then
		critBoss = critChance - levelDifference - critAura
		if critChance < 0 then
			critChance = 0
		end
		if critBoss < 0 then
			critBoss = 0
		end
	else
		critBoss = critChance
	end

	local cap = options.Cap_Percent or 100
	if cap > 0 and Safe(critChance) >= cap then capColor = Ns.greenText end
	if cap == 0 then capColor = "" end

	if Ns.Band(EB, SameLevel) then
		returnText = capColor .. (decimals):format(critChance); statusbar = critChance
	end
	if  Ns.Band(EB, BossLevel) then
		returnText = capColor .. (decimals):format(critBoss); statusbar = critBoss
	end
	if  Ns.Band(EB, Both) then
		returnText = capColor .. (decimals):format(critChance) .. "|r (" .. (decimals):format(critBoss) .. ")"; statusbar = critChance
	end

	HUD:UpdateText(data, returnText)
	HUD:UpdateBar(data, statusbar)
end
------------------------------------------------

-- Critical Cap
function Ns.FunctionList.CritCap(HUD, data, options, ...)

	local mWeaponSkill = GetWeaponSkill(16)
	if HasOffhandWeapon() then
		mWeaponSkill = math.min(mWeaponSkill, GetWeaponSkill(17))
	end

	local critChance = GetCritChance()
	local skillDiff = 315 - mWeaponSkill
	local critSupp = 4.8
	local dodgeBoss = 5 + (skillDiff * 0.1)
	local glancingBoss = 40
	local extraWeaponSkill = mWeaponSkill - 300
	local mcritCap = 100 - Ns.missMod - dodgeBoss - glancingBoss + critSupp + (extraWeaponSkill * 0.04)
	local debuffColor = ""

	if not issecretvalue(critChance) then
		if critChance < 0 then
			critChance = 0
		end

		if critChance > mcritCap then
			debuffColor = Ns.redText
		elseif critChance == mcritCap then
			debuffColor = Ns.orangeText
		else
			debuffColor = Ns.greenText
		end
	end

	if mcritCap > 100 then
		mcritCap = 100
	elseif mcritCap < 0 then
		mcritCap = 0
	end

	HUD:UpdateText(data, debuffColor .. Ns.DecimalFormat(options.Decimals_Two, "%%"):format(mcritCap))
	HUD:UpdateBar(data, critChance, mcritCap)
end
------------------------------------------------

-- Hit
local cachedHitChance = 0   -- frozen sum shown when CombatMode is off

function Ns.FunctionList.Hit(HUD, data, options, ...)

	local EB = options.Percent_Rating or 1
	local hitMod = GetHitModifier()
	local hitBonus = GetCombatRatingBonus(CR_HIT_MELEE)
	local hitRating = GetCombatRating(CR_HIT_MELEE)
	local returnText, decimals, statusbar
	local capColor, endColor, rateColor = "", "", ""
	local combatSecret = false
	local totalHit = 0

	if not issecretvalue(hitMod) and not issecretvalue(hitBonus) then
		totalHit = hitMod + hitBonus
		cachedHitChance = totalHit
	else
		combatSecret = true
		if options.CombatMode then
			totalHit = hitMod
		else
			totalHit = cachedHitChance
		end
	end

	local rating = hitRating

	decimals = Ns.DecimalFormat(options.Decimals_Two, "%%")

	if Safe(totalHit) >= options.Cap_Percent then capColor = Ns.greenText end
	if capColor ~= "" then endColor = "|r" end

	if Safe(rating) >= options.Cap_Rating then rateColor = Ns.greenText end

	if options.Cap_Percent == 0 then capColor = "" end
	if options.Cap_Rating == 0 then rateColor = "" end

	local bonusText = ""
	if options.CombatMode and combatSecret then
		bonusText = endColor .. " +" .. (decimals):format(hitBonus)
	end

	if Ns.Band(EB, Percentage) then
		returnText = capColor .. (decimals):format(totalHit) .. bonusText
		statusbar = totalHit
	end
	if Ns.Band(EB, Rating) then
		returnText = rateColor .. rating
		statusbar = rating
	end
	if Ns.Band(EB, Both) then
		returnText = capColor .. (decimals):format(totalHit) .. endColor .. " (" .. rateColor .. rating .. endColor .. ")"
		statusbar = totalHit
	end

	HUD:UpdateText(data, returnText)
	HUD:UpdateBar(data, statusbar)
end
------------------------------------------------

-- Haste
function Ns.FunctionList.HasteMelee(HUD, data, options, ...)

	local EB = options.Percent_Rating or 1
	local haste = GetMeleeHaste()
	local rating = GetCombatRating(CR_HASTE_MELEE)
	local returnText, decimals, statusbar
	local capColor, endColor, rateColor = "", "", ""

	decimals = Ns.DecimalFormat(options.Decimals_Two, "%%")

	if Safe(haste) >= options.Cap_Percent then capColor = Ns.greenText end
	if capColor ~= "" then endColor = "|r" end

	if Safe(rating) >= options.Cap_Rating then rateColor = Ns.greenText end

	if options.Cap_Percent == 0 then capColor = "" end
	if options.Cap_Rating == 0 then rateColor = "" end

	if not issecretvalue(rating) then rating = BreakUpLargeNumbers(rating) end

	if Ns.Band(EB, Percentage) then returnText = capColor .. (decimals):format(haste); statusbar = haste end
	if Ns.Band(EB, Rating) then returnText = rateColor .. rating; statusbar = rating end
	if Ns.Band(EB, Both) then returnText = capColor .. (decimals):format(haste) .. endColor .. "/" .. rateColor .. rating .. endColor; statusbar = haste end

	HUD:UpdateText(data, returnText)
	HUD:UpdateBar(data, statusbar)
end
------------------------------------------------

-- Attack Speed
function Ns.FunctionList.weaponSpeed(HUD, data, options, ...)

	local EB = options.Main_Off_Auto
	local mainSpeed, offSpeed = UnitAttackSpeed("player")
	local hasOffhand = HasOffhandWeapon()
	local returnText
	local decimals = Ns.DecimalFormat(options.Decimals_Two)

	if offSpeed == nil then
		offSpeed = 0
	end

	local offHandSpeed = offSpeed
	local offHandAuto = offSpeed

	if hasOffhand then offHandSpeed = "/" .. (decimals):format(offHandSpeed)
	else offHandSpeed = "" end

	if Ns.Band(EB, MainHand) then returnText = (decimals):format(mainSpeed) end
	if Ns.Band(EB, OffHand) then returnText = (decimals):format(offHandAuto) end
	if Ns.Band(EB, Auto) then returnText = (decimals):format(mainSpeed) .. offHandSpeed end
	if returnText == nil then returnText = "" end

	HUD:UpdateText(data, returnText)
end
------------------------------------------------

-- Expertise
function Ns.FunctionList.Expertise(HUD, data, options, ...)

	local EB = options.Value_Rating
	local expertisePercent, offhandExpertisePercent = GetExpertisePercent()
	local expertiseRating = GetCombatRating(CR_EXPERTISE)

	if not issecretvalue(expertiseRating) and expertiseRating == nil then
		expertiseRating = 0
	end

	local returnText, decimals, decimalsV, statusbar
	local cc, ratingColor, ec = "", "", ""
	local mainHandFormat, offHandFormat = "", ""

	if options.Decimals_Default == 0 then decimals = "%.0f%%"; decimalsV = "%.0f"
	elseif options.Decimals_Default == 1 then decimals = "%.1f%%"; decimalsV = "%.1f"
	elseif options.Decimals_Default == 2 then decimals = "%.2f%%"; decimalsV = "%.2f"
	else decimals = "%.3f%%"; decimalsV = "%.3f" end

	if not issecretvalue(expertiseRating) and expertiseRating >= 781 then ratingColor = Ns.greenText end
	if not issecretvalue(expertisePercent) and expertisePercent >= (options.Cap_Melee_Exp or 6.5) then cc = Ns.greenText end

	if cc ~= "" then ec = "|r" end

	if options.Display_Expertise then
		mainHandFormat = (decimals):format(expertisePercent)
	else
		mainHandFormat = (decimalsV):format(expertisePercent)
	end

	if not options.Display_MainHand and not issecretvalue(offhandExpertisePercent) and offhandExpertisePercent > 0 then
		local ohID = GetInventoryItemID("player", 17)
		local classID = ohID and select(6, C_Item.GetItemInfoInstant(ohID))
		if classID == Enum.ItemClass.Weapon then
			if options.Display_Expertise then
				offHandFormat = "/" .. (decimals):format(offhandExpertisePercent)
			else
				offHandFormat = "/" .. (decimalsV):format(offhandExpertisePercent)
			end
		end
	end

	if Ns.Band(EB, Value) then returnText = cc .. mainHandFormat .. offHandFormat end
	if Ns.Band(EB, Rating) then returnText = ratingColor .. expertiseRating end
	if Ns.Band(EB, Both) then returnText = cc .. mainHandFormat .. offHandFormat .. ec .. " (" .. ratingColor .. expertiseRating .. "|r)" end

	if returnText == nil then returnText = "" end

	HUD:UpdateText(data, returnText)
	HUD:UpdateBar(data, statusbar)
end
------------------------------------------------

-- Miss
function Ns.FunctionList.MeleeMiss(HUD, data, options, ...)

	local EB, enhancedStat, baseStat = options.Level_Same_Boss
	local decimals = Ns.DecimalFormat(options.Decimals_Two, "%%")
	local capColor = ""
	local statusbar = 0

	if Ns.Band(EB, SameLevel) then
		enhancedStat = Ns.meleeSameLevel
	end
	if  Ns.Band(EB, BossLevel) then
		baseStat = Ns.meleeBossLevel
	end

	local missValue = enhancedStat or baseStat
	local cap = options.Cap_Percent
	if cap > 0 and missValue <= cap then capColor = Ns.greenText end
	if cap == 0 and missValue <= 0 then capColor = Ns.greenText end

	statusbar = math.max(0, 100 - missValue)

	local returnText
	if Ns.Band(EB, Both) then
		returnText = capColor .. (decimals):format(enhancedStat and enhancedStat or baseStat) .. "/" .. (decimals):format(baseStat)
	else
		returnText = capColor .. (decimals):format(enhancedStat and enhancedStat or baseStat)
	end

	HUD:UpdateText(data, returnText)
	HUD:UpdateBar(data, statusbar)
end
------------------------------------------------

