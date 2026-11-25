/// Verifies M2 realistic combat armor rigidity, visor sync, damage conversion,
/// sword alternate grips, gap mechanics, penetration exceptions, and vanilla preservation.
/datum/unit_test/realistic_combat_armor
	var/saved_realistic_combat
	var/has_saved = FALSE

/datum/unit_test/realistic_combat_armor/Destroy()
	if(has_saved && !isnull(saved_realistic_combat))
		CONFIG_SET(flag/realistic_combat, saved_realistic_combat)
	return ..()

/datum/unit_test/realistic_combat_armor/proc/select_intent_type(mob/living/carbon/human/user, intent_type)
	user.update_a_intents()
	for(var/datum/intent/I as anything in user.possible_a_intents)
		if(istype(I, intent_type))
			user.a_intent = I
			user.used_intent = I
			I.afterchange()
			return I
	return null

/datum/unit_test/realistic_combat_armor/Run()
	saved_realistic_combat = CONFIG_GET(flag/realistic_combat)
	has_saved = TRUE

	// 1. Macro & Rigidity classification checks
	TEST_ASSERT_EQUAL(ARMOR_IS_SOFT(ARMOR_RIGIDITY_NONE), FALSE, "ARMOR_IS_SOFT(ARMOR_RIGIDITY_NONE) must be FALSE.")
	TEST_ASSERT_EQUAL(ARMOR_IS_SOFT(null), FALSE, "ARMOR_IS_SOFT(null) must be FALSE.")
	TEST_ASSERT_EQUAL(ARMOR_IS_SOFT(ARMOR_RIGIDITY_CLOTH_LEATHER), TRUE, "ARMOR_IS_SOFT(CLOTH_LEATHER) must be TRUE.")
	TEST_ASSERT_EQUAL(ARMOR_IS_SOFT(ARMOR_RIGIDITY_GAMBESON), TRUE, "ARMOR_IS_SOFT(GAMBESON) must be TRUE.")
	TEST_ASSERT_EQUAL(ARMOR_IS_SOFT(ARMOR_RIGIDITY_MAILLE), FALSE, "ARMOR_IS_SOFT(MAILLE) must be FALSE.")

	var/obj/item/clothing/suit/roguetown/armor/plate/rig_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	var/obj/item/clothing/suit/roguetown/armor/brigandine/rig_brig = allocate(/obj/item/clothing/suit/roguetown/armor/brigandine)
	var/obj/item/clothing/suit/roguetown/armor/chainmail/rig_mail = allocate(/obj/item/clothing/suit/roguetown/armor/chainmail)
	var/obj/item/clothing/suit/roguetown/armor/gambeson/rig_gamb = allocate(/obj/item/clothing/suit/roguetown/armor/gambeson)
	var/obj/item/clothing/suit/roguetown/armor/leather/rig_leath = allocate(/obj/item/clothing/suit/roguetown/armor/leather)
	var/obj/item/clothing/suit/roguetown/armor/plate/scale/inqcoat/rig_inq = allocate(/obj/item/clothing/suit/roguetown/armor/plate/scale/inqcoat)
	var/obj/item/clothing/suit/roguetown/armor/plate/scale/inqcoat/armored/rig_inqa = allocate(/obj/item/clothing/suit/roguetown/armor/plate/scale/inqcoat/armored)
	var/obj/item/clothing/suit/roguetown/armor/plate/elven_plate/rig_elven = allocate(/obj/item/clothing/suit/roguetown/armor/plate/elven_plate)
	var/obj/item/clothing/head/roguetown/puritan/armored/rig_puritan = allocate(/obj/item/clothing/head/roguetown/puritan/armored)
	var/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/upgraded/rig_warden = allocate(/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/upgraded)
	var/obj/item/clothing/neck/roguetown/gorget/cursed_collar/rig_collar = allocate(/obj/item/clothing/neck/roguetown/gorget/cursed_collar)
	var/obj/item/clothing/suit/roguetown/shirt/rig_shirt = allocate(/obj/item/clothing/suit/roguetown/shirt)

	TEST_ASSERT_EQUAL(rig_plate.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Plate must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_brig.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Brigandine must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_mail.get_armor_rigidity(), ARMOR_RIGIDITY_MAILLE, "Chainmail must be ARMOR_RIGIDITY_MAILLE.")
	TEST_ASSERT_EQUAL(rig_gamb.get_armor_rigidity(), ARMOR_RIGIDITY_GAMBESON, "Gambeson must be ARMOR_RIGIDITY_GAMBESON.")
	TEST_ASSERT_EQUAL(rig_leath.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Leather armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_inq.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Unarmored inqcoat must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_inqa.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Armored inqcoat must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_elven.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Wood elven_plate must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_puritan.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Puritan armored hat must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_warden.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Warden upgraded brigandine must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_collar.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Cursed collar must be ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(rig_shirt.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Plain shirt must be ARMOR_RIGIDITY_NONE.")

	// 2. Vanilla preservation when REALISTIC_COMBAT is FALSE
	TEST_ASSERT(CONFIG_SET(flag/realistic_combat, FALSE), "Must disable realistic_combat for vanilla test.")
	var/mob/living/carbon/human/consistent/attacker = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	attacker.set_species(/datum/species/human/northern)
	var/mob/living/carbon/human/consistent/defender = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, EAST))
	defender.set_species(/datum/species/human/northern)
	defender.cmode = FALSE
	attacker.zone_selected = BODY_ZONE_CHEST

	var/obj/item/rogueweapon/sword/long/ls = allocate(/obj/item/rogueweapon/sword/long)
	TEST_ASSERT(ls.uses_stock_longsword_kit(), "Stock longsword kit must remain intact.")
	ADD_TRAIT(attacker, TRAIT_LONGSWORDSMAN, TRAIT_SOURCE_UNIT_TESTS)
	attacker.put_in_hands(ls)
	TEST_ASSERT(ls.master_training_active, "TRAIT_LONGSWORDSMAN must still activate master training when REALISTIC_COMBAT is FALSE.")
	REMOVE_TRAIT(attacker, TRAIT_LONGSWORDSMAN, TRAIT_SOURCE_UNIT_TESTS)
	ls.update_master_training(attacker, TRUE)

	var/obj/item/clothing/suit/roguetown/armor/plate/def_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	var/obj/item/clothing/suit/roguetown/armor/gambeson/def_gamb = allocate(/obj/item/clothing/suit/roguetown/armor/gambeson)
	defender.equip_to_slot_or_del(def_plate, SLOT_ARMOR)
	defender.equip_to_slot_or_del(def_gamb, SLOT_SHIRT)

	var/datum/intent/vanilla_cut = select_intent_type(attacker, /datum/intent/sword/cut)
	TEST_ASSERT(vanilla_cut, "Longsword must have cut intent.")
	var/obj/item/bodypart/chest_bp = defender.get_bodypart(BODY_ZONE_CHEST)
	defender.dna.species.spec_attacked_by(ls, attacker, chest_bp, vanilla_cut, defender, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(defender.last_hit_context), "last_hit_context must remain null when REALISTIC_COMBAT is FALSE.")
	TEST_ASSERT(isnull(defender.active_hit_context), "active_hit_context must remain null when REALISTIC_COMBAT is FALSE.")

	// 3. Enable REALISTIC_COMBAT = TRUE
	TEST_ASSERT(CONFIG_SET(flag/realistic_combat, TRUE), "Must enable realistic_combat for realism tests.")

	// 3a. Visor open/close dynamic coverage sync on EYES
	var/obj/item/clothing/head/roguetown/helmet/heavy/knight/helm = allocate(/obj/item/clothing/head/roguetown/helmet/heavy/knight)
	defender.equip_to_slot_or_del(helm, SLOT_HEAD)
	TEST_ASSERT_EQUAL(defender.head, helm, "Defender must equip knight helmet.")
	var/list/eye_closed_layers = defender.get_layered_armor(BODY_ZONE_PRECISE_R_EYE, "stab")
	var/obj/item/clothing/closed_eye_outer = eye_closed_layers["outer"]
	TEST_ASSERT_EQUAL(closed_eye_outer?.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Closed knight helmet must protect EYES with PLATE.")

	helm.attack_right(defender)
	var/list/eye_open_layers = defender.get_layered_armor(BODY_ZONE_PRECISE_R_EYE, "stab")
	TEST_ASSERT(isnull(eye_open_layers["outer"]), "Open visor must leave EYES unprotected by helmet.")
	var/list/head_open_layers = defender.get_layered_armor(BODY_ZONE_HEAD, "stab")
	var/obj/item/clothing/open_head_outer = head_open_layers["outer"]
	TEST_ASSERT_EQUAL(open_head_outer?.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Open visor must still protect HEAD with PLATE.")
	helm.attack_right(defender)

	// 3b. Half-sword & Mordhau grips + TRAIT_LONGSWORDSMAN + BCLASS_HALFSWORD wound
	TEST_ASSERT(ls.uses_stock_longsword_kit(), "uses_stock_longsword_kit() must remain TRUE under REALISTIC_COMBAT.")
	ADD_TRAIT(attacker, TRAIT_LONGSWORDSMAN, TRAIT_SOURCE_UNIT_TESTS)
	ls.update_master_training(attacker, TRUE)
	TEST_ASSERT(ls.master_training_active, "TRAIT_LONGSWORDSMAN must still activate under REALISTIC_COMBAT.")
	REMOVE_TRAIT(attacker, TRAIT_LONGSWORDSMAN, TRAIT_SOURCE_UNIT_TESTS)
	ls.update_master_training(attacker, TRUE)

	ls.rmb_self(attacker)
	TEST_ASSERT(ls.altgripped, "rmb_self must engage altgripped on longsword.")
	attacker.update_a_intents() // Verifies mob_helpers.dm checks altgripped before wielded
	var/datum/intent/halfsword_intent = select_intent_type(attacker, /datum/intent/sword/thrust/long/halfsword)
	var/datum/intent/mordhau_intent = select_intent_type(attacker, /datum/intent/sword/strike/mordhau)
	TEST_ASSERT(halfsword_intent, "Half-sword intent must be present in longsword alt_intents.")
	TEST_ASSERT_EQUAL(halfsword_intent.blade_class, BCLASS_HALFSWORD, "Half-sword intent must use BCLASS_HALFSWORD.")
	TEST_ASSERT_EQUAL(halfsword_intent.item_d_type, "stab", "Half-sword intent must use stab d_type.")
	TEST_ASSERT(mordhau_intent, "Mordhau intent must be present in longsword alt_intents.")
	TEST_ASSERT_EQUAL(mordhau_intent.blade_class, BCLASS_BLUNT, "Mordhau intent must use BCLASS_BLUNT.")
	TEST_ASSERT_EQUAL(mordhau_intent.item_d_type, "blunt", "Mordhau intent must use blunt d_type.")

	// Test BCLASS_HALFSWORD creates puncture wound on unarmored human
	var/mob/living/carbon/human/consistent/bare_target = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, SOUTH))
	bare_target.set_species(/datum/species/human/northern)
	bare_target.cmode = FALSE
	select_intent_type(attacker, /datum/intent/sword/thrust/long/halfsword)
	attacker.zone_selected = BODY_ZONE_CHEST
	var/obj/item/bodypart/bare_chest = bare_target.get_bodypart(BODY_ZONE_CHEST)
	bare_target.dna.species.spec_attacked_by(ls, attacker, bare_chest, halfsword_intent, bare_target, BODY_ZONE_CHEST)
	TEST_ASSERT(bare_chest.has_wound(/datum/wound/dynamic/puncture), "BCLASS_HALFSWORD must create a puncture wound.")
	ls.ungrip(attacker, FALSE)

	// Arming sword also gains Half-sword & Mordhau
	var/obj/item/rogueweapon/sword/arming = allocate(/obj/item/rogueweapon/sword)
	attacker.dropItemToGround(ls, TRUE)
	attacker.put_in_hands(arming)
	arming.rmb_self(attacker)
	TEST_ASSERT(arming.altgripped, "Arming sword must engage altgripped via rmb_self.")
	TEST_ASSERT(select_intent_type(attacker, /datum/intent/sword/thrust/halfsword), "Arming sword must expose 1H half-sword intent.")
	TEST_ASSERT(select_intent_type(attacker, /datum/intent/sword/strike/mordhau), "Arming sword must expose mordhau intent.")
	arming.ungrip(attacker, FALSE)
	attacker.dropItemToGround(arming, TRUE)
	attacker.put_in_hands(ls)

	// 4. Slash vs Plate + Gambeson vs Bare Plate (0 cuts/bleed, converted blunt + stamina)
	defender.stamina = 0
	var/initial_blood = defender.blood_volume
	var/datum/intent/cut_intent = select_intent_type(attacker, /datum/intent/sword/cut)
	attacker.zone_selected = BODY_ZONE_CHEST
	defender.dna.species.spec_attacked_by(ls, attacker, chest_bp, cut_intent, defender, BODY_ZONE_CHEST)
	TEST_ASSERT(defender.last_hit_context, "last_hit_context must be populated.")
	TEST_ASSERT(isnull(defender.active_hit_context), "active_hit_context must be cleared after spec_attacked_by.")
	TEST_ASSERT_EQUAL(defender.last_hit_context.gap_chance, 0, "Slash must have 0 gap_chance.")
	TEST_ASSERT_EQUAL(defender.last_hit_context.is_gap_hit, FALSE, "Slash must not trigger gap hit.")
	TEST_ASSERT(!chest_bp.has_wound(/datum/wound/dynamic/slash), "Slash vs plate must produce 0 slash wounds.")
	TEST_ASSERT_EQUAL(defender.blood_volume, initial_blood, "Slash vs plate must cause 0 bleeding.")
	TEST_ASSERT(defender.last_hit_context.converted_blunt_damage > 0, "Slash vs plate must convert kinetic energy to blunt damage.")
	TEST_ASSERT(defender.stamina > 0, "Slash vs plate must drain defender stamina.")
	var/gamb_slash_blunt = defender.last_hit_context.converted_blunt_damage
	var/gamb_slash_stam = defender.last_hit_context.stamina_drain

	// Compare with plate WITHOUT gambeson
	var/mob/living/carbon/human/consistent/bare_plate_target = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, NORTH))
	bare_plate_target.set_species(/datum/species/human/northern)
	bare_plate_target.cmode = FALSE
	var/obj/item/clothing/suit/roguetown/armor/plate/bp_armor = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	bare_plate_target.equip_to_slot_or_del(bp_armor, SLOT_ARMOR)
	TEST_ASSERT_EQUAL(bare_plate_target.wear_armor, bp_armor, "bare_plate_target must equip plate armor.")
	var/obj/item/bodypart/bp_chest = bare_plate_target.get_bodypart(BODY_ZONE_CHEST)
	bare_plate_target.dna.species.spec_attacked_by(ls, attacker, bp_chest, cut_intent, bare_plate_target, BODY_ZONE_CHEST)
	TEST_ASSERT(bare_plate_target.last_hit_context.converted_blunt_damage > gamb_slash_blunt, "Gambeson underlayer must damp slash->blunt conversion.")
	TEST_ASSERT(bare_plate_target.last_hit_context.stamina_drain > gamb_slash_stam, "Gambeson underlayer must damp slash stamina drain.")

	// 5. Stab vs Plate: Blocked vs Genuine Gap Hit vs Heavy Crossbow & Charging Spear
	// 5a. Normal stab blocked when force_gap = FALSE
	var/plate_int_before = def_plate.obj_integrity
	var/gamb_int_before = def_gamb.obj_integrity
	var/block_val = defender.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 30, BCLASS_STAB, 0, 1, ls, attacker, cut_intent, FALSE, FALSE)
	defender.clear_active_hit_context()
	TEST_ASSERT(block_val >= 100, "Non-gap non-exception stab vs plate must be blocked.")
	TEST_ASSERT_EQUAL(defender.last_hit_context.is_gap_hit, FALSE, "Forced non-gap must record is_gap_hit FALSE.")
	TEST_ASSERT_EQUAL(defender.last_hit_context.is_plate_penetration, FALSE, "Ordinary stab must not penetrate plate.")
	TEST_ASSERT(def_plate.obj_integrity < plate_int_before, "Blocked stab wears outer plate slightly.")

	// 5b. Genuine gap hit via high-gap situational stack (neck + rondel + prone + aggressive grab + exhausted + behind) OR force_gap
	plate_int_before = def_plate.obj_integrity
	gamb_int_before = def_gamb.obj_integrity
	defender.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 20, BCLASS_STAB, 0, 1, ls, attacker, cut_intent, FALSE, TRUE)
	defender.clear_active_hit_context()
	TEST_ASSERT_EQUAL(defender.last_hit_context.is_gap_hit, TRUE, "Gap hit must record is_gap_hit TRUE.")
	TEST_ASSERT_EQUAL(def_plate.obj_integrity, plate_int_before, "Gap hit must bypass outer plate with 0 outer integrity loss.")
	TEST_ASSERT(def_gamb.obj_integrity < gamb_int_before, "Gap hit must resolve against underlayer (gambeson).")

	// 5c. Heavy crossbow bolt penetration in bullet_act
	var/obj/projectile/bullet/reusable/heavy_bolt/hbolt = allocate(/obj/projectile/bullet/reusable/heavy_bolt)
	var/plate_hp_before_bolt = bp_armor.obj_integrity
	bare_plate_target.bullet_act(hbolt, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(bare_plate_target.active_hit_context), "bullet_act must clear active_hit_context.")
	TEST_ASSERT(bare_plate_target.last_hit_context.is_plate_penetration || bare_plate_target.last_hit_context.is_gap_hit, "Heavy bolt must either penetrate plate or slip a gap (never deflected).")
	// Deterministic check with force_gap = FALSE to verify plate penetration path directly
	plate_hp_before_bolt = bp_armor.obj_integrity
	bare_plate_target.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "piercing", hbolt.damage, hbolt.armor_penetration, hbolt.woundclass, 0, 1, hbolt, null, null, FALSE, FALSE)
	bare_plate_target.clear_active_hit_context()
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.is_plate_penetration, TRUE, "Heavy bolt must trigger is_plate_penetration.")
	TEST_ASSERT(bp_armor.obj_integrity < plate_hp_before_bolt, "Heavy bolt penetration must damage outer plate.")

	// 5d. Charging spear penetration
	var/obj/item/rogueweapon/spear/sp = allocate(/obj/item/rogueweapon/spear)
	attacker.dropItemToGround(ls, TRUE)
	attacker.put_in_hands(sp)
	var/datum/intent/spear_thrust = select_intent_type(attacker, /datum/intent/spear/thrust/oneh)
	attacker.m_intent = MOVE_INTENT_RUN
	attacker.sprinted_tiles = 3
	attacker.sprint_dir = attacker.dir
	attacker.last_sprint_move = world.time
	bare_plate_target.dna.species.spec_attacked_by(sp, attacker, bp_chest, spear_thrust, bare_plate_target, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.is_charge, TRUE, "Sprinting spearman must record is_charge TRUE.")
	TEST_ASSERT(bare_plate_target.last_hit_context.is_plate_penetration || bare_plate_target.last_hit_context.is_gap_hit, "Charging spear must either penetrate plate or hit a gap.")
	// Deterministic check with force_gap = FALSE to verify charging spear plate penetration directly
	bare_plate_target.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 25, spear_thrust.penfactor, BCLASS_STAB, 0, 1, sp, attacker, spear_thrust, FALSE, FALSE)
	bare_plate_target.clear_active_hit_context()
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.is_charge, TRUE, "Deterministic charging spear must record is_charge TRUE.")
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.is_plate_penetration, TRUE, "Charging spear must penetrate plate.")

	// 6. Blunt vs Plate vs Plate + Gambeson
	attacker.m_intent = MOVE_INTENT_WALK
	attacker.sprinted_tiles = 0
	attacker.dropItemToGround(sp, TRUE)
	attacker.put_in_hands(ls)
	ls.rmb_self(attacker)
	var/datum/intent/mordhau = select_intent_type(attacker, /datum/intent/sword/strike/mordhau)
	bare_plate_target.stamina = 0
	defender.stamina = 0
	bare_plate_target.dna.species.spec_attacked_by(ls, attacker, bp_chest, mordhau, bare_plate_target, BODY_ZONE_CHEST)
	var/unpadded_blunt_dam = bare_plate_target.last_hit_context.converted_blunt_damage
	var/unpadded_blunt_stam = bare_plate_target.last_hit_context.stamina_drain
	defender.dna.species.spec_attacked_by(ls, attacker, chest_bp, mordhau, defender, BODY_ZONE_CHEST)
	var/padded_blunt_dam = defender.last_hit_context.converted_blunt_damage
	var/padded_blunt_stam = defender.last_hit_context.stamina_drain
	TEST_ASSERT(padded_blunt_dam > 0, "Blunt vs plate+gambeson must still transmit blunt impulse.")
	TEST_ASSERT(unpadded_blunt_dam > padded_blunt_dam, "Gambeson underlayer must damp blunt damage vs bare plate.")
	TEST_ASSERT(unpadded_blunt_stam > padded_blunt_stam, "Gambeson underlayer must damp blunt stamina drain vs bare plate.")
	ls.ungrip(attacker, FALSE)

	// 7. calculate_gap_chance weapon & situational bonuses (including stamina direction!)
	var/obj/item/rogueweapon/huntingknife/dagger = allocate(/obj/item/rogueweapon/huntingknife)
	var/obj/item/rogueweapon/huntingknife/idagger/steel/rondel/rondel = allocate(/obj/item/rogueweapon/huntingknife/idagger/steel/rondel)
	var/obj/item/rogueweapon/estoc/estoc_w = allocate(/obj/item/rogueweapon/estoc)
	var/datum/intent/stab_int = allocate(/datum/intent/sword/thrust)

	TEST_ASSERT_EQUAL(defender.calculate_gap_chance(BODY_ZONE_CHEST, "slash", ARMOR_RIGIDITY_PLATE, attacker, rondel, stab_int), 0, "gap_chance must be 0 for slash.")
	TEST_ASSERT_EQUAL(defender.calculate_gap_chance(BODY_ZONE_CHEST, "blunt", ARMOR_RIGIDITY_PLATE, attacker, rondel, stab_int), 0, "gap_chance must be 0 for blunt.")
	TEST_ASSERT_EQUAL(defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_GAMBESON, attacker, rondel, stab_int), 0, "gap_chance must be 0 for gambeson.")

	defender.stamina = 0 // Rested! Must NOT get exhausted bonus
	defender.mobility_flags |= MOBILITY_STAND
	var/base_chest_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int)
	var/base_neck_gap = defender.calculate_gap_chance(BODY_ZONE_PRECISE_NECK, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int)
	TEST_ASSERT(base_chest_gap > 0, "Base stab gap_chance on plate chest must be > 0.")
	TEST_ASSERT(base_neck_gap > base_chest_gap, "Neck gap_chance must exceed chest gap_chance.")

	var/dagger_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, dagger, stab_int)
	var/rondel_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, rondel, stab_int)
	var/estoc_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, estoc_w, stab_int)
	var/spear_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, sp, stab_int)
	var/half_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, ls, halfsword_intent)
	TEST_ASSERT(dagger_gap > base_chest_gap, "Dagger must increase gap_chance.")
	TEST_ASSERT(rondel_gap > dagger_gap, "Rondel must give higher gap_chance than standard dagger.")
	TEST_ASSERT(estoc_gap > base_chest_gap, "Estoc must increase gap_chance.")
	TEST_ASSERT(spear_gap > base_chest_gap, "Spear must increase gap_chance.")
	TEST_ASSERT(half_gap > base_chest_gap, "Half-sword must increase gap_chance.")

	// Situational checks: rested vs exhausted, prone, counterattack, aimed
	var/rested_gap = base_chest_gap
	defender.stamina = defender.max_stamina
	var/exhausted_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int)
	TEST_ASSERT(exhausted_gap > rested_gap, "Exhausted target (stamina >= max_stamina) must increase gap_chance over rested (stamina == 0).")
	defender.stamina = 0

	defender.mobility_flags &= ~MOBILITY_STAND
	var/prone_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int)
	TEST_ASSERT(prone_gap > rested_gap, "Prone target must increase gap_chance.")
	defender.mobility_flags |= MOBILITY_STAND

	attacker.grant_counterattack_window(defender)
	var/counter_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int)
	TEST_ASSERT(counter_gap > rested_gap, "Counterattack window must increase gap_chance.")
	attacker.counterattack_window_until = 0

	var/aimed_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int, TRUE)
	TEST_ASSERT(aimed_gap > rested_gap, "Aimed strike must increase gap_chance.")

	// Backstab check: defender facing away from attacker (attacker is WEST of defender; defender facing EAST)
	var/old_def_dir = defender.dir
	defender.setDir(EAST)
	var/backstab_gap = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, null, stab_int)
	TEST_ASSERT(backstab_gap > rested_gap, "Strike from behind must increase gap_chance.")
	defender.setDir(old_def_dir)

	// 8. PvE simple_animal attack on armored human (zero runtimes)
	var/mob/living/simple_animal/hostile/retaliate/goat/test_goat = allocate(/mob/living/simple_animal/hostile/retaliate/goat, get_step(defender, SOUTH))
	if(test_goat)
		defender.attack_animal(test_goat)
		TEST_ASSERT(isnull(defender.active_hit_context), "attack_animal must clear active_hit_context.")

	// 9. Zero-damage bleed query safety (bodypart_wounds.dm:174)
	defender.stamina = 0
	var/plate_before_zero = def_plate.obj_integrity
	var/ctx_before_zero = defender.last_hit_context
	var/zero_prot = defender.run_armor_check(BODY_ZONE_CHEST, "slash", damage = 0, armor_penetration = 0)
	TEST_ASSERT(zero_prot > 0, "Zero-damage armor query must still return protection rating.")
	TEST_ASSERT_EQUAL(defender.stamina, 0, "Zero-damage armor query must not drain stamina.")
	TEST_ASSERT_EQUAL(def_plate.obj_integrity, plate_before_zero, "Zero-damage armor query must not damage armor integrity.")
	TEST_ASSERT_EQUAL(defender.last_hit_context, ctx_before_zero, "Zero-damage armor query must not mutate last_hit_context.")
	TEST_ASSERT(isnull(defender.active_hit_context), "Zero-damage armor query must leave active_hit_context null.")

	return TRUE
