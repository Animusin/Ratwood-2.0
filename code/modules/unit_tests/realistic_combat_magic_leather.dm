/// Verifies M6 Follow-Up Mechanics:
/// - F17: Magic combat realism (energy projectiles, Bardic, Case M, Bronze/gambeson thermal, lightning conductivity, pain/adrenaline)
/// - F18: Multi-tier thick leather & hides (0..6 rigidity, slash glancing, blunt damping, gap_chance, slowdown, tanning/drops/recipes/pricing)
/// - F19: Magical armor & barrier spells (is_magical_ward, TRAIT_MAGEARMOR/SCALEARMOR fixes, Stoneskin, magic armor ratings, enchantments)
/// - 100% OFF parity when realistic_combat = FALSE.
/datum/unit_test/realistic_combat_magic_leather
	var/saved_realistic_combat
	var/has_saved = FALSE

/datum/unit_test/realistic_combat_magic_leather/Destroy()
	if(has_saved && !isnull(saved_realistic_combat))
		CONFIG_SET(flag/realistic_combat, saved_realistic_combat)
	return ..()

/datum/unit_test/realistic_combat_magic_leather/proc/equip_full_plate(mob/living/carbon/human/H, padded = FALSE)
	var/obj/item/clothing/suit/roguetown/armor/plate/full/P = allocate(/obj/item/clothing/suit/roguetown/armor/plate/full)
	var/obj/item/clothing/head/roguetown/helmet/heavy/helm = allocate(/obj/item/clothing/head/roguetown/helmet/heavy)
	H.equip_to_slot_or_del(P, SLOT_ARMOR, TRUE)
	H.equip_to_slot_or_del(helm, SLOT_HEAD, TRUE)
	if(padded)
		var/obj/item/clothing/suit/roguetown/armor/gambeson/G = allocate(/obj/item/clothing/suit/roguetown/armor/gambeson)
		H.equip_to_slot_or_del(G, SLOT_SHIRT, TRUE)
	return P

/datum/unit_test/realistic_combat_magic_leather/Run()
	saved_realistic_combat = CONFIG_GET(flag/realistic_combat)
	has_saved = TRUE

	// ============================================================
	// 1. OFF Parity (REALISTIC_COMBAT = FALSE)
	// ============================================================
	CONFIG_SET(flag/realistic_combat, FALSE)

	var/mob/living/carbon/human/consistent/off_plate_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	off_plate_mob.set_species(/datum/species/human/northern)
	off_plate_mob.mind_initialize()
	off_plate_mob.cmode = FALSE
	var/obj/item/clothing/suit/roguetown/armor/plate/full/off_fp = equip_full_plate(off_plate_mob, FALSE)
	off_plate_mob.stamina = 0
	var/off_elec = off_plate_mob.electrocute_act(20, null, 1, SHOCK_NOSTUN)
	TEST_ASSERT_EQUAL(off_elec, 20, "OFF mode electrocute_act must not apply realistic metallic conductivity scaling.")
	TEST_ASSERT_EQUAL(off_plate_mob.stamina, 0, "OFF mode electrocute_act must not apply conductive stamina shock.")
	TEST_ASSERT_NULL(off_plate_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline), "OFF mode electrocute_act must not trigger combat_adrenaline.")
	TEST_ASSERT_EQUAL(off_plate_mob.combat_shock, 0, "OFF mode electrocute_act must not add combat_shock.")

	var/obj/projectile/energy/divineblast/off_div = allocate(/obj/projectile/energy/divineblast)
	off_plate_mob.bullet_act(off_div, BODY_ZONE_CHEST)
	TEST_ASSERT_NULL(off_plate_mob.active_hit_context, "OFF mode projectile must not populate active_hit_context.")
	TEST_ASSERT(off_fp.obj_integrity < off_fp.max_integrity, "OFF mode vanilla Divine Blast still runs vanilla armor check against plate.")

	var/mob/living/carbon/human/consistent/off_leath_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	off_leath_mob.set_species(/datum/species/human/northern)
	off_leath_mob.cmode = FALSE
	var/speed_bare_off = off_leath_mob.equipped_speed_mods() || 0
	var/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear/off_dbear = allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear)
	off_leath_mob.equip_to_slot_or_del(off_dbear, SLOT_ARMOR, TRUE)
	TEST_ASSERT_EQUAL(off_leath_mob.equipped_speed_mods() || 0, speed_bare_off, "OFF mode must not apply realistic_slowdown on thick/T4 leather.")
	TEST_ASSERT_EQUAL(off_dbear.get_hide_magic_resist(), 0, "OFF mode must leave rare hide resistance inactive.")
	TEST_ASSERT_EQUAL(off_leath_mob.get_heavy_armor_load(), 0, "OFF mode must report 0 heavy armor load.")

	// ============================================================
	// 2. F18: Multi-Tier Thick Leather, Rigidity, Slowdown, Combat & Economy
	// ============================================================
	CONFIG_SET(flag/realistic_combat, TRUE)

	// The hide bonus is proportional, local to the worn suit and never added
	// to lightning insulation or to an existing stronger magic rating.
	var/list/hide_blocks = list(
		/obj/item/clothing/suit/roguetown/armor/leather = 4,
		/obj/item/clothing/suit/roguetown/armor/leather/heavy = 6,
		/obj/item/clothing/suit/roguetown/armor/leather/heavy/chitin = 10,
		/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear = 12,
		/obj/item/clothing/suit/roguetown/armor/leather/heavy/troll = 14,
		/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/upgraded = 0,
		/obj/item/clothing/suit/roguetown/armor/plate/full = 0,
	)
	for(var/armor_type in hide_blocks)
		var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
		wearer.set_species(/datum/species/human/northern)
		wearer.equip_to_slot_or_del(new armor_type(wearer), SLOT_ARMOR, TRUE)
		TEST_ASSERT(istype(wearer.wear_armor, armor_type), "Missing [armor_type] on magic test wearer.")
		var/resisted = wearer.run_armor_check(BODY_ZONE_CHEST, "magic", damage = 40)
		TEST_ASSERT_EQUAL(resisted, hide_blocks[armor_type], "Wrong magic resistance for [armor_type].")
		wearer.clear_active_hit_context()
		TEST_ASSERT_EQUAL(wearer.resolve_realistic_armor_hit(BODY_ZONE_HEAD, "magic", 40), 0, "A suit must not protect the uncovered head.")
		wearer.clear_active_hit_context()

	var/obj/projectile/magic/lightning/hide_bolt = allocate(/obj/projectile/magic/lightning)
	TEST_ASSERT_EQUAL(off_leath_mob.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "magic", 40, used_weapon = hide_bolt), 12, "Insulation must not stack with direbear hide.")
	off_leath_mob.clear_active_hit_context()
	off_dbear.armor = off_dbear.armor.modifyRating(magic = 20)
	TEST_ASSERT_EQUAL(off_leath_mob.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "magic", 40), 20, "Keep a stronger magic rating without adding the hide bonus.")
	off_leath_mob.clear_active_hit_context()
	off_dbear.obj_integrity = 0
	TEST_ASSERT_EQUAL(off_leath_mob.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "magic", 40), 0, "Broken armor must lose both forms of protection.")
	off_leath_mob.clear_active_hit_context()

	// Rigidity tiers & macros
	TEST_ASSERT_EQUAL(ARMOR_RIGIDITY_THICK_LEATHER, 3, "THICK_LEATHER must be 3.")
	TEST_ASSERT_EQUAL(ARMOR_RIGIDITY_REINFORCED_LEATHER, 4, "REINFORCED_LEATHER must be 4.")
	TEST_ASSERT_EQUAL(ARMOR_RIGIDITY_MAILLE, 5, "MAILLE must be 5.")
	TEST_ASSERT_EQUAL(ARMOR_RIGIDITY_PLATE, 6, "PLATE must be 6.")
	TEST_ASSERT(ARMOR_IS_THICK_LEATHER(ARMOR_RIGIDITY_THICK_LEATHER), "ARMOR_IS_THICK_LEATHER true for T2.")
	TEST_ASSERT(ARMOR_IS_THICK_LEATHER(ARMOR_RIGIDITY_REINFORCED_LEATHER), "ARMOR_IS_THICK_LEATHER true for T3/T4.")
	TEST_ASSERT(!ARMOR_IS_THICK_LEATHER(ARMOR_RIGIDITY_CLOTH_LEATHER), "ARMOR_IS_THICK_LEATHER false for T1.")
	TEST_ASSERT(!ARMOR_IS_THICK_LEATHER(ARMOR_RIGIDITY_GAMBESON), "ARMOR_IS_THICK_LEATHER false for Gambeson.")
	TEST_ASSERT(!ARMOR_IS_METALLIC(ARMOR_RIGIDITY_REINFORCED_LEATHER), "REINFORCED_LEATHER must NOT be ARMOR_IS_METALLIC.")

	var/obj/item/clothing/suit/roguetown/armor/leather/t1_leath = allocate(/obj/item/clothing/suit/roguetown/armor/leather)
	var/obj/item/clothing/suit/roguetown/armor/leather/heavy/t2_heavy = allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy)
	var/obj/item/clothing/suit/roguetown/armor/leather/studded/t3_studded = allocate(/obj/item/clothing/suit/roguetown/armor/leather/studded)
	var/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear/t4_direbear = allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear)
	var/obj/item/clothing/suit/roguetown/armor/leather/heavy/troll/t4_troll = allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy/troll)
	var/obj/item/clothing/suit/roguetown/armor/leather/heavy/chitin/t4_chitin = allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy/chitin)
	var/obj/item/clothing/head/roguetown/helmet/bascinet/atgervi/hammerhold/rav_helm = allocate(/obj/item/clothing/head/roguetown/helmet/bascinet/atgervi/hammerhold)
	var/obj/item/clothing/head/roguetown/helmet/bascinet/atgervi/hammerhold/ownel/ownel_helm = allocate(/obj/item/clothing/head/roguetown/helmet/bascinet/atgervi/hammerhold/ownel)

	TEST_ASSERT_EQUAL(t1_leath.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "T1 leather must be CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(t2_heavy.get_armor_rigidity(), ARMOR_RIGIDITY_THICK_LEATHER, "T2 hardened leather must be THICK_LEATHER.")
	TEST_ASSERT_EQUAL(t3_studded.get_armor_rigidity(), ARMOR_RIGIDITY_REINFORCED_LEATHER, "T3 studded leather must be REINFORCED_LEATHER.")
	TEST_ASSERT_EQUAL(t3_studded.has_metal_reinforcement, TRUE, "T3 studded leather must have has_metal_reinforcement = TRUE.")
	TEST_ASSERT_EQUAL(t4_direbear.get_armor_rigidity(), ARMOR_RIGIDITY_REINFORCED_LEATHER, "T4 direbear must be REINFORCED_LEATHER.")
	TEST_ASSERT_EQUAL(t4_direbear.has_metal_reinforcement, FALSE, "T4 direbear must have has_metal_reinforcement = FALSE.")
	TEST_ASSERT_EQUAL(t4_direbear.seamless_hide, TRUE, "T4 direbear must have seamless_hide = TRUE.")
	TEST_ASSERT_EQUAL(t4_troll.armor.getRating("acid"), 30, "T4 trollskin must retain 30 acid resistance.")
	TEST_ASSERT_EQUAL(t4_chitin.armor.getRating("fire"), 35, "T4 chitin scale must retain 35 fire resistance.")
	TEST_ASSERT_EQUAL(rav_helm.get_armor_rigidity(), ARMOR_RIGIDITY_REINFORCED_LEATHER, "Ravager helm must be REINFORCED_LEATHER.")
	TEST_ASSERT_EQUAL(rav_helm.blocksound, SOFTHIT, "Ravager helm must use SOFTHIT.")
	TEST_ASSERT_EQUAL(ownel_helm.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Ownel helmet must remain PLATE.")
	TEST_ASSERT_EQUAL(ownel_helm.blocksound, PLATEHIT, "Ownel helmet must remain PLATEHIT.")

	// Slash glancing vs T2/T4 vs T1 vs heavy chop breakthrough
	var/mob/living/carbon/human/consistent/leather_def = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	leather_def.set_species(/datum/species/human/northern)
	leather_def.cmode = FALSE
	leather_def.equip_to_slot_or_del(t2_heavy, SLOT_ARMOR, TRUE)
	var/obj/item/bodypart/ld_chest = leather_def.get_bodypart(BODY_ZONE_CHEST)
	var/t2_slash_block = leather_def.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "slash", 25, 20, BCLASS_CUT)
	TEST_ASSERT(t2_slash_block >= 100, "T2 hardened leather must glance a 25-dmg 20-AP slash (block=[t2_slash_block]).")
	TEST_ASSERT_EQUAL(leather_def.active_hit_context.effective_d_type, "blunt", "T2 glanced slash must convert effective_d_type to blunt.")
	TEST_ASSERT(leather_def.active_hit_context.converted_blunt_damage > 0, "T2 glanced slash must produce converted_blunt_damage > 0.")
	TEST_ASSERT_EQUAL(leather_def.active_hit_context.is_plate_hit, FALSE, "T2 glanced slash must NOT set is_plate_hit.")
	leather_def.clear_active_hit_context()

	// Verify live spec_attacked_by delivers converted blunt damage on T2 glanced slash
	var/mob/living/carbon/human/consistent/slasher = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	slasher.set_species(/datum/species/human/northern)
	var/obj/item/rogueweapon/sword/arming/test_sword = allocate(/obj/item/rogueweapon/sword/arming)
	slasher.put_in_active_hand(test_sword)
	slasher.update_a_intents()
	var/datum/intent/sword/cut/cut_int = locate(/datum/intent/sword/cut) in slasher.possible_a_intents
	if(cut_int)
		slasher.a_intent = cut_int
		slasher.used_intent = cut_int
		cut_int.afterchange()
	var/brute_before_glance = ld_chest.brute_dam
	leather_def.dna.species.spec_attacked_by(test_sword, slasher, ld_chest, slasher.used_intent, leather_def, BODY_ZONE_CHEST)
	if(leather_def.last_hit_context?.effective_d_type == "blunt" && leather_def.last_hit_context.converted_blunt_damage > 0)
		TEST_ASSERT(ld_chest.brute_dam > brute_before_glance, "Live glanced slash on T2 leather must deliver converted blunt damage to chest.")
	leather_def.clear_active_hit_context()

	// Heavy BCLASS_CHOP breakthrough on T2
	var/t2_chop_block = leather_def.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "slash", 40, 40, BCLASS_CHOP)
	TEST_ASSERT(t2_chop_block < 100, "Heavy 40-dmg 40-AP BCLASS_CHOP must break through T2 slash glancing (block=[t2_chop_block]).")
	leather_def.clear_active_hit_context()

	// Blunt damping progression & cuirbouilli underlayer
	var/mob/living/carbon/human/consistent/blunt_t1 = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/blunt_t2 = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/blunt_t3 = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/blunt_t4 = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	blunt_t1.set_species(/datum/species/human/northern)
	blunt_t2.set_species(/datum/species/human/northern)
	blunt_t3.set_species(/datum/species/human/northern)
	blunt_t4.set_species(/datum/species/human/northern)
	blunt_t1.equip_to_slot_or_del(t1_leath, SLOT_ARMOR, TRUE)
	blunt_t2.equip_to_slot_or_del(allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy), SLOT_ARMOR, TRUE)
	blunt_t3.equip_to_slot_or_del(t3_studded, SLOT_ARMOR, TRUE)
	blunt_t4.equip_to_slot_or_del(t4_direbear, SLOT_ARMOR, TRUE)

	blunt_t1.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "blunt", 30, BLUNT_DEFAULT_PENFACTOR, BCLASS_BLUNT)
	blunt_t2.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "blunt", 30, BLUNT_DEFAULT_PENFACTOR, BCLASS_BLUNT)
	blunt_t3.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "blunt", 30, BLUNT_DEFAULT_PENFACTOR, BCLASS_BLUNT)
	blunt_t4.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "blunt", 30, BLUNT_DEFAULT_PENFACTOR, BCLASS_BLUNT)
	var/trans_t1 = blunt_t1.active_hit_context.converted_blunt_damage
	var/trans_t2 = blunt_t2.active_hit_context.converted_blunt_damage
	var/trans_t3 = blunt_t3.active_hit_context.converted_blunt_damage
	var/trans_t4 = blunt_t4.active_hit_context.converted_blunt_damage
	TEST_ASSERT(trans_t1 > trans_t2 && trans_t2 > trans_t3 && trans_t3 > trans_t4, "Blunt transmission must decrease T1([trans_t1]) > T2([trans_t2]) > T3([trans_t3]) > T4([trans_t4]).")

	// Gap chance & heavy armor load / slowdown
	TEST_ASSERT_EQUAL(blunt_t1.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_CLOTH_LEATHER, null, null, null, FALSE, t1_leath), 0, "T1 gap_chance must be 0.")
	TEST_ASSERT_EQUAL(blunt_t2.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_THICK_LEATHER, null, null, null, FALSE, t2_heavy), 0, "T2 gap_chance must be 0.")
	TEST_ASSERT_EQUAL(blunt_t4.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_REINFORCED_LEATHER, null, null, null, FALSE, t4_direbear), 0, "T4 seamless direbear gap_chance must be 0.")
	TEST_ASSERT(blunt_t3.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_REINFORCED_LEATHER, null, null, null, FALSE, t3_studded) > 0, "T3 studded leather must have small >0 gap_chance.")
	TEST_ASSERT(blunt_t4.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_REINFORCED_LEATHER, null, null, null, FALSE, t4_chitin) > 0, "T4 chitin scale must have small >0 gap_chance.")

	TEST_ASSERT_EQUAL(blunt_t1.get_heavy_armor_load(), 0, "T1 leather must have 0 heavy armor load.")
	TEST_ASSERT_EQUAL(blunt_t2.get_heavy_armor_load(), 0, "T2 hardened leather must have 0 heavy armor load.")
	TEST_ASSERT(blunt_t3.get_heavy_armor_load() > 0 && blunt_t3.get_heavy_armor_load() < 2, "T3 studded chest must have mild 0.75 heavy load (< 2 regen threshold).")
	TEST_ASSERT((blunt_t4.equipped_speed_mods() || 0) > speed_bare_off, "ON mode T4 direbear must apply realistic_slowdown.")

	// Tanning, drops, recipes, pricing
	var/obj/item/natural/hide/direbear/raw_dbear = allocate(/obj/item/natural/hide/direbear)
	var/obj/item/natural/hide/troll/raw_troll = allocate(/obj/item/natural/hide/troll)
	var/obj/item/natural/hide/cured/boiled/boiled_item = allocate(/obj/item/natural/hide/cured/boiled)
	TEST_ASSERT_EQUAL(raw_dbear.cured_type, /obj/item/natural/hide/cured/direbear, "Direbear hide cured_type must be /cured/direbear.")
	TEST_ASSERT_EQUAL(raw_troll.cured_type, /obj/item/natural/hide/cured/troll, "Troll hide cured_type must be /cured/troll.")

	var/obj/machinery/tanningrack/rack = allocate(/obj/machinery/tanningrack)
	var/mob/living/carbon/human/consistent/tanner = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	rack.attackby(boiled_item, tanner)
	TEST_ASSERT_NULL(rack.hide, "Tanning rack must reject already-cured/boiled leather.")
	rack.attackby(raw_dbear, tanner)
	TEST_ASSERT_EQUAL(rack.hide, raw_dbear, "Tanning rack must accept raw direbear hide.")
	rack.hide = null

	var/datum/crafting_recipe/boiled_rec = locate(/datum/crafting_recipe/roguetown/leather/boiled_leather) in GLOB.crafting_recipes
	var/datum/crafting_recipe/dbear_rec = locate(/datum/crafting_recipe/roguetown/leather/armor/direbear_coat) in GLOB.crafting_recipes
	var/datum/crafting_recipe/troll_rec = locate(/datum/crafting_recipe/roguetown/leather/armor/trollskin_jerkin) in GLOB.crafting_recipes
	var/datum/crafting_recipe/chitin_rec = locate(/datum/crafting_recipe/roguetown/leather/armor/chitin_armor) in GLOB.crafting_recipes
	var/datum/anvil_recipe/sbikini_rec = locate(/datum/anvil_recipe/armor/studdedbikini) in GLOB.anvil_recipes
	TEST_ASSERT_NOTNULL(boiled_rec, "boiled_leather recipe must exist in GLOB.crafting_recipes.")
	TEST_ASSERT_EQUAL(boiled_rec.subtype_reqs, FALSE, "boiled_leather recipe must set subtype_reqs = FALSE.")
	TEST_ASSERT_NOTNULL(dbear_rec, "direbear_coat recipe must exist.")
	TEST_ASSERT_NOTNULL(troll_rec, "trollskin_jerkin recipe must exist.")
	TEST_ASSERT_NOTNULL(chitin_rec, "chitin_armor recipe must exist.")
	TEST_ASSERT(/obj/item/clothing/suit/roguetown/armor/leather/bikini in sbikini_rec.additional_items, "studdedbikini anvil recipe must require leather/bikini.")

	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/natural/hide/cured/boiled], 12, "Boiled leather baseline must be 12.")
	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/natural/hide/direbear], 25, "Direbear hide baseline must be 25.")
	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/natural/hide/cured/direbear], 16, "Cured direbear hide baseline must be 16.")
	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/natural/hide/troll], 35, "Troll hide baseline must be 35.")
	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/natural/hide/cured/troll], 22, "Cured troll hide baseline must be 22.")
	TEST_ASSERT(GLOB.derived_sellprices[/obj/item/clothing/suit/roguetown/armor/leather/heavy] > GLOB.derived_sellprices[/obj/item/clothing/suit/roguetown/armor/leather], "Derived sellprice of T2 hardened leather must exceed T1 leather.")
	TEST_ASSERT(GLOB.derived_sellprices[/obj/item/clothing/suit/roguetown/armor/leather/studded] > GLOB.derived_sellprices[/obj/item/clothing/suit/roguetown/armor/leather/heavy], "Derived sellprice of T3 studded leather must exceed T2 hardened leather.")

	// ============================================================
	// 3. F17: Magic Combat Realism (Projectiles, Case M, Conductivity, Pain)
	// ============================================================
	var/mob/living/carbon/human/consistent/plate_mage_target = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	plate_mage_target.set_species(/datum/species/human/northern)
	plate_mage_target.mind_initialize()
	plate_mage_target.cmode = FALSE
	plate_mage_target.STACON = 12
	plate_mage_target.STAWIL = 12
	var/obj/item/clothing/suit/roguetown/armor/plate/full/pm_plate = equip_full_plate(plate_mage_target, FALSE)

	// Energy projectiles & Resonating Rhythm must NOT bounce for 0 off plate
	var/obj/projectile/energy/divineblast/p_div = allocate(/obj/projectile/energy/divineblast)
	var/obj/projectile/energy/unholyblast/p_unh = allocate(/obj/projectile/energy/unholyblast)
	var/obj/projectile/energy/airblade/p_air_cut = allocate(/obj/projectile/energy/airblade)
	var/obj/projectile/energy/airblade/stab/p_air_stab = allocate(/obj/projectile/energy/airblade/stab)
	var/obj/projectile/energy/airblade/blunt/p_air_blunt = allocate(/obj/projectile/energy/airblade/blunt)

	var/brute_before = plate_mage_target.getBruteLoss()
	plate_mage_target.bullet_act(p_div, BODY_ZONE_CHEST)
	TEST_ASSERT(plate_mage_target.getBruteLoss() > brute_before, "Divine Blast must NOT bounce for 0 off steel plate.")

	brute_before = plate_mage_target.getBruteLoss()
	plate_mage_target.bullet_act(p_unh, BODY_ZONE_CHEST)
	TEST_ASSERT(plate_mage_target.getBruteLoss() > brute_before, "Unholy Blast must NOT bounce for 0 off steel plate.")

	brute_before = plate_mage_target.getBruteLoss()
	plate_mage_target.bullet_act(p_air_cut, BODY_ZONE_CHEST)
	TEST_ASSERT(plate_mage_target.getBruteLoss() > brute_before, "Air Blade (Cut) must NOT bounce for 0 off steel plate.")

	brute_before = plate_mage_target.getBruteLoss()
	plate_mage_target.bullet_act(p_air_stab, BODY_ZONE_CHEST)
	TEST_ASSERT(plate_mage_target.getBruteLoss() > brute_before, "Air Blade (Stab) must NOT bounce for 0 off steel plate.")

	brute_before = plate_mage_target.getBruteLoss()
	plate_mage_target.bullet_act(p_air_blunt, BODY_ZONE_CHEST)
	TEST_ASSERT(plate_mage_target.getBruteLoss() > brute_before, "Air Blade (Blunt) must NOT bounce for 0 off steel plate.")

	var/obj/effect/proc_holder/spell/self/rhythm/resonating/res_spell = allocate(/obj/effect/proc_holder/spell/self/rhythm/resonating)
	brute_before = plate_mage_target.getBruteLoss()
	res_spell.apply_rhythm(plate_mage_target, slasher)
	TEST_ASSERT(plate_mage_target.getBruteLoss() > brute_before, "Resonating Rhythm must NOT bounce for 0 off steel plate.")

	// Case M: Fireball vs mundane steel plate (0 plate wear) + fate_weaver ward
	plate_mage_target.fully_heal(TRUE)
	var/plate_int_before_fire = pm_plate.obj_integrity
	var/obj/item/clothing/ring/fate_weaver/fw_ring = allocate(/obj/item/clothing/ring/fate_weaver)
	plate_mage_target.equip_to_slot_or_del(fw_ring, SLOT_RING, TRUE)
	var/fw_int_before_fire = fw_ring.obj_integrity
	var/obj/projectile/magic/aoe/fireball/rogue/p_fire = allocate(/obj/projectile/magic/aoe/fireball/rogue)
	plate_mage_target.bullet_act(p_fire, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(pm_plate.obj_integrity, plate_int_before_fire, "Fireball must deal 0 wear to mundane (magic=0) steel plate.")
	TEST_ASSERT(fw_ring.obj_integrity < fw_int_before_fire, "Fireball must rank & wear fate_weaver under mundane plate.")
	TEST_ASSERT(plate_mage_target.combat_shock > 0, "Fireball must apply burn trauma shock.")

	// Bronze thermal fire rule
	var/mob/living/carbon/human/consistent/bronze_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	bronze_mob.set_species(/datum/species/human/northern)
	var/obj/item/clothing/suit/roguetown/armor/plate/scale/bronze/brz = allocate(/obj/item/clothing/suit/roguetown/armor/plate/scale/bronze)
	bronze_mob.equip_to_slot_or_del(brz, SLOT_ARMOR, TRUE)
	var/brz_fire_block = bronze_mob.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "magic", 50, 0, null, 0, 1, p_fire)
	TEST_ASSERT(brz_fire_block >= 40, "Bronze lamellar must apply fire thermal mitigation against Fireball (got [brz_fire_block]).")
	bronze_mob.clear_active_hit_context()

	// Conductivity scaling: unpadded plate (1.35) > padded plate (1.0) > non-metallic leather (0.75)
	var/mob/living/carbon/human/consistent/cond_unpad = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/cond_pad = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/cond_leath = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	cond_unpad.set_species(/datum/species/human/northern)
	cond_pad.set_species(/datum/species/human/northern)
	cond_leath.set_species(/datum/species/human/northern)
	cond_unpad.mind_initialize()
	cond_pad.mind_initialize()
	cond_leath.mind_initialize()
	equip_full_plate(cond_unpad, FALSE)
	equip_full_plate(cond_pad, TRUE)
	cond_leath.equip_to_slot_or_del(allocate(/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear), SLOT_ARMOR, TRUE)

	TEST_ASSERT_EQUAL(cond_unpad.get_realistic_shock_conductivity(BODY_ZONE_CHEST), METALLIC_CONDUCTIVITY_UNPADDED, "Unpadded plate conductivity must be 1.35.")
	TEST_ASSERT_EQUAL(cond_pad.get_realistic_shock_conductivity(BODY_ZONE_CHEST), METALLIC_CONDUCTIVITY_PADDED, "Padded plate conductivity must be 1.0.")
	TEST_ASSERT_EQUAL(cond_leath.get_realistic_shock_conductivity(BODY_ZONE_CHEST), SOFT_INSULATION_CONDUCTIVITY, "Non-metallic direbear hide conductivity must be 0.75.")
	TEST_ASSERT_EQUAL(blunt_t3.get_realistic_shock_conductivity(BODY_ZONE_CHEST), REINFORCED_CONDUCTIVITY_UNPADDED, "Unpadded studded leather conductivity must be 1.15.")

	var/dmg_unpad = cond_unpad.electrocute_act(40, null, 1, SHOCK_NOSTUN)
	var/dmg_pad = cond_pad.electrocute_act(40, null, 1, SHOCK_NOSTUN)
	var/dmg_leath = cond_leath.electrocute_act(40, null, 1, SHOCK_NOSTUN)
	TEST_ASSERT(dmg_unpad > dmg_pad && dmg_pad > dmg_leath, "Lightning damage must scale unpadded([dmg_unpad]) > padded([dmg_pad]) > leather([dmg_leath]).")
	TEST_ASSERT(cond_unpad.combat_shock > 0, "Thunderstrike-level electrocute_act must add combat_shock.")
	TEST_ASSERT_NOTNULL(cond_unpad.has_status_effect(/datum/status_effect/buff/combat_adrenaline), "High electrocute_act must trigger combat_adrenaline.")

	// Bolt of Lightning uses LIGHTNING shock profile (matching electrocute_act(40) == 33) and does NOT double/triple-shock from cosmetic electrocute_act(1)
	var/mob/living/carbon/human/consistent/bolt_target = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	bolt_target.set_species(/datum/species/human/northern)
	bolt_target.mind_initialize()
	bolt_target.STACON = 12
	equip_full_plate(bolt_target, TRUE)
	bolt_target.stamina = 0
	var/obj/projectile/magic/lightning/p_lbolt = allocate(/obj/projectile/magic/lightning)
	bolt_target.bullet_act(p_lbolt, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(bolt_target.combat_shock, 49.5, "Bolt of Lightning (60 dmg) vs padded plate must apply LIGHTNING shock profile (49.5), got [bolt_target.combat_shock].")
	TEST_ASSERT_EQUAL(bolt_target.stamina, 49, "Bolt of Lightning vs padded plate must apply 24 conductive + 25 lightningstruck stamina without cosmetic +1 from electrocute_act(1), got [bolt_target.stamina].")

	var/mob/living/carbon/human/consistent/wet_bolt_target = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	wet_bolt_target.set_species(/datum/species/human/northern)
	wet_bolt_target.mind_initialize()
	wet_bolt_target.STACON = 12
	wet_bolt_target.physiology.siemens_coeff = 2.0
	equip_full_plate(wet_bolt_target, FALSE)
	wet_bolt_target.stamina = 0
	var/obj/projectile/magic/lightning/p_wet_lbolt = allocate(/obj/projectile/magic/lightning)
	wet_bolt_target.bullet_act(p_wet_lbolt, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(wet_bolt_target.combat_shock, 66.825, "Wet unpadded plate Bolt of Lightning must apply single scaled LIGHTNING shock (66.825) without triple-shocking, got [wet_bolt_target.combat_shock].")

	var/mob/living/carbon/human/consistent/frost_target = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	frost_target.set_species(/datum/species/human/northern)
	frost_target.mind_initialize()
	frost_target.STACON = 12
	frost_target.stamina = 0
	var/obj/projectile/magic/frostbolt/p_fbolt = allocate(/obj/projectile/magic/frostbolt)
	frost_target.bullet_act(p_fbolt, BODY_ZONE_CHEST)
	TEST_ASSERT(frost_target.combat_shock > 0 && frost_target.combat_shock <= 6, "FrostBolt must apply COLD shock profile (<= 6), got [frost_target.combat_shock].")
	TEST_ASSERT(frost_target.stamina >= 7, "FrostBolt must apply cold stamina drain (>= 7), got [frost_target.stamina].")

	// ============================================================
	// 4. F19: Magical Armor, Barriers, TRAIT_MAGEARMOR & Stoneskin
	// ============================================================
	var/obj/item/clothing/suit/roguetown/armor/manual/arcyne_ward/barrier/w_barrier = allocate(/obj/item/clothing/suit/roguetown/armor/manual/arcyne_ward/barrier)
	var/obj/item/clothing/suit/roguetown/armor/manual/arcyne_ward/dragonhide/w_dhide = allocate(/obj/item/clothing/suit/roguetown/armor/manual/arcyne_ward/dragonhide)
	var/obj/item/clothing/suit/roguetown/armor/manual/arcyne_ward/crystalhide/w_chide = allocate(/obj/item/clothing/suit/roguetown/armor/manual/arcyne_ward/crystalhide)
	var/obj/item/clothing/neck/roguetown/dragon_scale/w_dscale = allocate(/obj/item/clothing/neck/roguetown/dragon_scale)
	var/obj/item/clothing/ring/fate_weaver/w_fw = allocate(/obj/item/clothing/ring/fate_weaver)

	TEST_ASSERT_EQUAL(w_barrier.is_magical_ward, TRUE, "arcyne_ward/barrier must set is_magical_ward = TRUE.")
	TEST_ASSERT_EQUAL(w_dhide.is_magical_ward, TRUE, "arcyne_ward/dragonhide must set is_magical_ward = TRUE.")
	TEST_ASSERT_EQUAL(w_chide.is_magical_ward, TRUE, "arcyne_ward/crystalhide must set is_magical_ward = TRUE.")
	TEST_ASSERT_EQUAL(w_dscale.is_magical_ward, TRUE, "dragon_scale must set is_magical_ward = TRUE.")
	TEST_ASSERT_EQUAL(w_fw.is_magical_ward, TRUE, "fate_weaver must set is_magical_ward = TRUE.")
	TEST_ASSERT_EQUAL(w_fw.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "fate_weaver must report ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(w_dhide.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "arcyne_ward/dragonhide must report ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(w_chide.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "arcyne_ward/crystalhide must report ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(w_dscale.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "dragon_scale must report ARMOR_RIGIDITY_NONE.")

	// fate_weaver promotes over gambeson for slash (100 > 40) and defers to gambeson for blunt (10 < 70)
	var/mob/living/carbon/human/consistent/ward_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	ward_mob.set_species(/datum/species/human/northern)
	var/obj/item/clothing/suit/roguetown/armor/gambeson/w_gamb = allocate(/obj/item/clothing/suit/roguetown/armor/gambeson)
	ward_mob.equip_to_slot_or_del(w_gamb, SLOT_ARMOR, TRUE)
	ward_mob.equip_to_slot_or_del(w_fw, SLOT_RING, TRUE)
	var/list/slash_ward_layers = ward_mob.get_layered_armor(BODY_ZONE_CHEST, "slash")
	var/list/blunt_ward_layers = ward_mob.get_layered_armor(BODY_ZONE_CHEST, "blunt")
	TEST_ASSERT_EQUAL(slash_ward_layers["outer"], w_fw, "fate_weaver must promote over gambeson for slash.")
	TEST_ASSERT_EQUAL(slash_ward_layers["under"], w_gamb, "fate_weaver promotion must demote SLOT_ARMOR gambeson to underlayer.")
	TEST_ASSERT_EQUAL(blunt_ward_layers["outer"], w_gamb, "gambeson must beat fate_weaver for blunt.")

	// TRAIT_MAGEARMOR expiry reset & light-armor gating + check_scale_armor fix
	var/mob/living/carbon/human/consistent/mage_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	mage_mob.set_species(/datum/species/human/northern)
	ADD_TRAIT(mage_mob, TRAIT_MAGEARMOR, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/clothing/suit/roguetown/shirt/robe/wizard/wiz_robe = allocate(/obj/item/clothing/suit/roguetown/shirt/robe/wizard)
	mage_mob.equip_to_slot_or_del(wiz_robe, SLOT_ARMOR, TRUE)
	TEST_ASSERT_EQUAL(wiz_robe.armor.getRating("magic"), 25, "wizard robe must have magic = 25.")
	TEST_ASSERT_EQUAL(mage_mob.can_trigger_mage_armor(), TRUE, "TRAIT_MAGEARMOR must be allowed in wizard robes.")
	TEST_ASSERT_EQUAL(mage_mob.check_mage_armor(), TRUE, "check_mage_armor must trigger in wizard robes.")
	TEST_ASSERT_EQUAL(mage_mob.magearmor, 1, "check_mage_armor must set magearmor = 1.")
	mage_mob.remove_status_effect(/datum/status_effect/buff/magearmor)
	TEST_ASSERT_EQUAL(mage_mob.magearmor, 0, "magearmor status effect on_remove must reset owner.magearmor = 0.")

	var/mob/living/carbon/human/consistent/mage_plate_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	mage_plate_mob.set_species(/datum/species/human/northern)
	ADD_TRAIT(mage_plate_mob, TRAIT_MAGEARMOR, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/clothing/suit/roguetown/armor/plate/full/mage_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate/full)
	mage_plate_mob.equip_to_slot_or_del(mage_plate, SLOT_ARMOR, TRUE)
	TEST_ASSERT_EQUAL(mage_plate_mob.can_trigger_mage_armor(), FALSE, "TRAIT_MAGEARMOR must be blocked in heavy plate.")

	ADD_TRAIT(mage_mob, TRAIT_SCALEARMOR, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(mage_mob.check_scale_armor(), TRUE, "check_scale_armor must trigger with TRAIT_SCALEARMOR.")
	TEST_ASSERT_EQUAL(mage_mob.scalearmor, 1, "check_scale_armor must set scalearmor = 1 (not magearmor).")
	TEST_ASSERT_NOTNULL(mage_mob.has_status_effect(/datum/status_effect/buff/scalearmor), "check_scale_armor must apply /datum/status_effect/buff/scalearmor.")

	// Enchantments & magic gear ratings
	var/obj/item/clothing/suit/roguetown/armor/leather/enc_armor = allocate(/obj/item/clothing/suit/roguetown/armor/leather)
	var/base_enc_magic = enc_armor.armor.getRating("magic")
	var/base_enc_fire = enc_armor.armor.getRating("fire")
	enc_armor.AddComponent(/datum/component/magic_item, new /datum/magic_item/superior/unbreaking())
	enc_armor.AddComponent(/datum/component/magic_item, new /datum/magic_item/superior/fireresist())
	TEST_ASSERT_EQUAL(enc_armor.armor.getRating("magic"), base_enc_magic + 10, "unbreaking enchant must add +10 magic armor.")
	TEST_ASSERT_EQUAL(enc_armor.armor.getRating("fire"), base_enc_fire + 25, "fireresist enchant must add +25 fire armor.")

	return TRUE
