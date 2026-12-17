/// Verifies M4 realistic combat: contextual crits (6 contexts), 6 anatomical injuries,
/// 4-stage paincrit, adrenaline buffer & delayed shock, blunt vs slash/stab shock profiles,
/// civilian balance, heavy armor fatigue, PvE compatibility, OFF parity, and 0 harddels.
/datum/unit_test/realistic_combat_injuries_pain
	var/saved_realistic_combat
	var/has_saved = FALSE

/datum/unit_test/realistic_combat_injuries_pain/Destroy()
	if(has_saved && !isnull(saved_realistic_combat))
		CONFIG_SET(flag/realistic_combat, saved_realistic_combat)
	return ..()

/datum/unit_test/realistic_combat_injuries_pain/proc/select_intent_type(mob/living/carbon/human/user, intent_type)
	user.update_a_intents()
	for(var/datum/intent/I as anything in user.possible_a_intents)
		if(istype(I, intent_type))
			user.a_intent = I
			user.used_intent = I
			I.afterchange()
			return I
	return null

/datum/unit_test/realistic_combat_injuries_pain/Run()
	saved_realistic_combat = CONFIG_GET(flag/realistic_combat)
	has_saved = TRUE

	// ============================================================
	// 1. OFF Parity (REALISTIC_COMBAT = FALSE)
	// ============================================================
	CONFIG_SET(flag/realistic_combat, FALSE)

	var/mob/living/carbon/human/consistent/off_target = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	off_target.set_species(/datum/species/human/northern)
	off_target.mind_initialize()
	off_target.STACON = 10
	off_target.STAWIL = 10
	off_target.stamina = 0
	var/obj/item/clothing/suit/roguetown/armor/plate/off_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	off_target.equip_to_slot_or_del(off_plate, SLOT_ARMOR, TRUE)

	TEST_ASSERT_EQUAL(off_target.get_heavy_armor_load(), 0, "OFF mode must report get_heavy_armor_load() == 0.")
	off_target.Move(get_step(off_target, EAST), EAST)
	TEST_ASSERT_EQUAL(off_target.stamina, 0, "OFF mode must incur 0 heavy armor step stamina drain.")

	off_target.apply_damage(25, BRUTE, BODY_ZONE_CHEST, 0)
	TEST_ASSERT_NULL(off_target.has_status_effect(/datum/status_effect/buff/combat_adrenaline), "OFF mode must not grant combat_adrenaline.")
	TEST_ASSERT_EQUAL(off_target.combat_shock, 0, "OFF mode must not accumulate combat_shock.")
	TEST_ASSERT_EQUAL(off_target.pain_stage, PAIN_STAGE_NONE, "OFF mode must leave pain_stage == PAIN_STAGE_NONE.")

	var/obj/item/bodypart/off_arm = off_target.get_bodypart(BODY_ZONE_R_ARM)
	TEST_ASSERT_NOTNULL(off_arm, "off_target must have right arm.")
	var/datum/wound/off_crit = off_arm.bodypart_attacked_by(BCLASS_CUT, 20, null, BODY_ZONE_R_ARM, crit_message = FALSE)
	TEST_ASSERT(!istype(off_crit, /datum/wound/tendon), "OFF mode must not trigger contextual tendon crits below 75%.")

	// ============================================================
	// 2. Contextual Crits (All 6 Contexts, Armor Blocks & Floors)
	// ============================================================
	CONFIG_SET(flag/realistic_combat, TRUE)

	var/mob/living/carbon/human/consistent/attacker = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	attacker.set_species(/datum/species/human/northern)
	attacker.mind_initialize()
	attacker.STASTR = 10
	attacker.STAPER = 10
	attacker.STASPD = 10

	var/mob/living/carbon/human/consistent/victim = allocate(/mob/living/carbon/human/consistent, get_step(attacker, EAST))
	victim.set_species(/datum/species/human/northern)
	victim.mind_initialize()
	victim.STACON = 10
	victim.STAWIL = 10
	victim.setDir(WEST) // facing attacker initially

	var/obj/item/rogueweapon/sword/long/ls = allocate(/obj/item/rogueweapon/sword/long)
	attacker.put_in_hands(ls)
	var/datum/intent/sword_stab = select_intent_type(attacker, /datum/intent/sword/thrust)
	TEST_ASSERT_NOTNULL(sword_stab, "Longsword must have thrust intent.")

	// Verify all 6 context flags feed get_realistic_crit_context_bonus()
	var/obj/item/bodypart/v_chest = victim.get_bodypart(BODY_ZONE_CHEST)
	TEST_ASSERT_NOTNULL(v_chest, "victim must have chest bodypart.")

	// 2a. Bare flesh
	victim.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 20, 0, BCLASS_STAB, 0, 1, ls, attacker, sword_stab)
	TEST_ASSERT_EQUAL(victim.active_hit_context.is_bare_flesh, TRUE, "Unarmored hit must set is_bare_flesh.")
	TEST_ASSERT_EQUAL(victim.checkcritarmor(BODY_ZONE_CHEST, BCLASS_STAB), FALSE, "Bare flesh checkcritarmor must return FALSE.")
	TEST_ASSERT_EQUAL(v_chest.get_realistic_crit_context_bonus(BODY_ZONE_CHEST), REALISTIC_CRIT_BONUS_BARE_FLESH, "Bare flesh crit bonus mismatch.")
	victim.clear_active_hit_context()

	// 2b. Prone target + Backstab + Charge + Counterattack
	attacker.forceMove(run_loc_floor_bottom_left)
	victim.forceMove(get_step(run_loc_floor_bottom_left, EAST))
	victim.Knockdown(20) // prone
	victim.setDir(EAST) // facing away from attacker -> backstab
	attacker.grant_counterattack_window(victim)
	attacker.m_intent = MOVE_INTENT_RUN
	attacker.sprinted_tiles = 3
	attacker.sprint_dir = EAST
	attacker.setDir(EAST)
	attacker.last_sprint_move = world.time
	victim.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 20, 0, BCLASS_STAB, 0, 1, ls, attacker, sword_stab, TRUE)
	TEST_ASSERT_EQUAL(victim.active_hit_context.is_prone_target, TRUE, "Prone target must set is_prone_target.")
	TEST_ASSERT_EQUAL(victim.active_hit_context.is_backstab, TRUE, "Rear hit must set is_backstab (att=[attacker.x],[attacker.y] vic=[victim.x],[victim.y] vdir=[victim.dir]).")
	TEST_ASSERT_EQUAL(victim.active_hit_context.is_charge, TRUE, "Sprinting hit must set is_charge.")
	TEST_ASSERT_EQUAL(victim.active_hit_context.is_counterattack, TRUE, "Counter window hit must set is_counterattack.")
	var/expected_combo_bonus = REALISTIC_CRIT_BONUS_BARE_FLESH + REALISTIC_CRIT_BONUS_PRONE + REALISTIC_CRIT_BONUS_BACKSTAB + REALISTIC_CRIT_BONUS_CHARGE + REALISTIC_CRIT_BONUS_COUNTER + REALISTIC_CRIT_BONUS_AIMED
	TEST_ASSERT_EQUAL(v_chest.get_realistic_crit_context_bonus(BODY_ZONE_CHEST), expected_combo_bonus, "Combined tactical crit bonus mismatch.")
	victim.clear_active_hit_context()
	victim.SetKnockdown(0)
	victim.resting = FALSE
	victim.update_mobility()
	victim.setDir(WEST)
	attacker.counterattack_window_until = 0
	attacker.sprinted_tiles = 0
	attacker.m_intent = MOVE_INTENT_WALK

	// 2c. Gap hit vs intact plate & non-bypassed plate crit blocking
	var/obj/item/clothing/suit/roguetown/armor/plate/v_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	victim.equip_to_slot_or_del(v_plate, SLOT_ARMOR, TRUE)
	TEST_ASSERT_EQUAL(victim.wear_armor, v_plate, "victim must equip v_plate.")
	victim.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "slash", 30, 0, BCLASS_CUT, 0, 1, ls, attacker, sword_stab, FALSE, FALSE)
	TEST_ASSERT_EQUAL(victim.checkcritarmor(BODY_ZONE_CHEST, BCLASS_BLUNT), TRUE, "Intact plate must block converted blunt crits.")
	victim.clear_active_hit_context()

	victim.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 0, BCLASS_STAB, 0, 1, ls, attacker, sword_stab, FALSE, TRUE)
	TEST_ASSERT_EQUAL(victim.active_hit_context.is_gap_hit, TRUE, "Forced gap hit must set is_gap_hit.")
	TEST_ASSERT_EQUAL(victim.checkcritarmor(BODY_ZONE_CHEST, BCLASS_STAB), FALSE, "Gap hit without underlayer must bypass plate checkcritarmor.")
	TEST_ASSERT(v_chest.get_realistic_crit_context_bonus(BODY_ZONE_CHEST) >= REALISTIC_CRIT_BONUS_GAP, "Gap hit must contribute REALISTIC_CRIT_BONUS_GAP.")
	victim.clear_active_hit_context()
	victim.dropItemToGround(v_plate, TRUE)

	// Intact heavy helmet blocks head blunt/smash crits when not bypassed
	var/obj/item/clothing/head/roguetown/helmet/heavy/v_helm = allocate(/obj/item/clothing/head/roguetown/helmet/heavy)
	victim.equip_to_slot_or_del(v_helm, SLOT_HEAD, TRUE)
	TEST_ASSERT_EQUAL(victim.head, v_helm, "victim must equip v_helm.")
	victim.resolve_realistic_armor_hit(BODY_ZONE_HEAD, "blunt", 25, BLUNT_DEFAULT_PENFACTOR, BCLASS_SMASH, 0, 1)
	TEST_ASSERT_EQUAL(victim.checkcritarmor(BODY_ZONE_HEAD, BCLASS_SMASH), TRUE, "Intact heavy helmet must block BCLASS_SMASH crits.")
	victim.clear_active_hit_context()
	victim.dropItemToGround(v_helm, TRUE)

	// Civilian fistfight protection: 10-dmg punch and 3-dmg scratch below threshold must not trigger contextual crits
	var/obj/item/bodypart/v_head = victim.get_bodypart(BODY_ZONE_HEAD)
	victim.resolve_realistic_armor_hit(BODY_ZONE_HEAD, "blunt", 10, BLUNT_DEFAULT_PENFACTOR, BCLASS_PUNCH, 0, 1)
	var/datum/wound/jab_crit = v_head.bodypart_attacked_by(BCLASS_PUNCH, 10, attacker, BODY_ZONE_HEAD, crit_message = FALSE)
	TEST_ASSERT(!istype(jab_crit, /datum/wound/concussion) && !istype(jab_crit, /datum/wound/fracture), "10-dmg civilian jab must not crit below threshold.")
	victim.clear_active_hit_context()

	// 2d. Contextual crit triggers below 75% threshold when REALISTIC_COMBAT = TRUE
	var/obj/item/bodypart/v_arm = victim.get_bodypart(BODY_ZONE_R_ARM)
	TEST_ASSERT_NOTNULL(v_arm, "victim must have right arm.")
	var/datum/wound/ctx_wound = null
	for(var/attempt in 1 to 25)
		victim.fully_heal(TRUE)
		victim.setDir(EAST) // backstab
		victim.resolve_realistic_armor_hit(BODY_ZONE_R_ARM, "slash", 25, 0, BCLASS_CUT, 0, 1, ls, attacker, sword_stab, TRUE)
		ctx_wound = v_arm.bodypart_attacked_by(BCLASS_CUT, 25, attacker, BODY_ZONE_R_ARM, silent = TRUE, crit_message = FALSE)
		victim.clear_active_hit_context()
		if(istype(ctx_wound, /datum/wound/tendon) || istype(ctx_wound, /datum/wound/artery))
			break
	TEST_ASSERT(istype(ctx_wound, /datum/wound/tendon) || istype(ctx_wound, /datum/wound/artery), "Contextual backstab+aimed slash below 75% must trigger tendon or artery wound.")
	v_arm.remove_wound(ctx_wound)
	victim.fully_heal(TRUE)
	victim.setDir(WEST)

	// TRAIT_CRITICAL_RESISTANCE resists contextual crits
	ADD_TRAIT(victim, TRAIT_CRITICAL_RESISTANCE, TRAIT_SOURCE_UNIT_TESTS)
	victim.resolve_realistic_armor_hit(BODY_ZONE_HEAD, "blunt", 25, BLUNT_DEFAULT_PENFACTOR, BCLASS_SMASH, 0, 1)
	var/resisted = v_head.try_crit(BCLASS_SMASH, 25, attacker, BODY_ZONE_HEAD, silent = TRUE)
	TEST_ASSERT(!istype(resisted, /datum/wound), "TRAIT_CRITICAL_RESISTANCE must block/resist contextual wounds.")
	TEST_ASSERT_NULL(victim.has_wound(/datum/wound/concussion), "Resisted crit must not apply concussion.")
	victim.clear_active_hit_context()
	REMOVE_TRAIT(victim, TRAIT_CRITICAL_RESISTANCE, TRAIT_SOURCE_UNIT_TESTS)

	// 2e. Slash projectile vs fresh plate in bullet_act() applies converted_blunt_damage with 0 cut/bleed wounds
	var/mob/living/carbon/human/consistent/proj_victim = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	proj_victim.set_species(/datum/species/human/northern)
	proj_victim.mind_initialize()
	proj_victim.STACON = 10
	proj_victim.STAWIL = 10
	var/obj/item/clothing/suit/roguetown/armor/plate/proj_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	proj_victim.equip_to_slot_or_del(proj_plate, SLOT_ARMOR, TRUE)
	var/obj/projectile/slash_proj = allocate(/obj/projectile)
	slash_proj.damage = 30
	slash_proj.damage_type = BRUTE
	slash_proj.flag = "slash"
	slash_proj.woundclass = BCLASS_CUT
	slash_proj.accuracy = 100
	proj_victim.bullet_act(slash_proj, BODY_ZONE_CHEST)
	var/obj/item/bodypart/proj_chest = proj_victim.get_bodypart(BODY_ZONE_CHEST)
	TEST_ASSERT(proj_victim.getBruteLoss() > 0, "Slash projectile vs fresh plate must deal converted blunt damage.")
	TEST_ASSERT(proj_victim.combat_shock > 0, "Slash projectile converted blunt impact must accumulate combat_shock.")
	TEST_ASSERT_NULL(proj_victim.active_hit_context, "bullet_act() must clear active_hit_context.")
	TEST_ASSERT_EQUAL(proj_chest.bleeding, 0, "Slash projectile vs fresh plate must cause 0 bleeding.")
	TEST_ASSERT_NULL(proj_chest.has_wound(/datum/wound/dynamic/slash), "Slash projectile vs fresh plate must not inflict slash wounds.")
	TEST_ASSERT_NULL(proj_chest.has_wound(/datum/wound/artery), "Slash projectile vs fresh plate must not inflict artery wounds.")

	// 2f. Dullahan head /obj/item/bodypart/head/dullahan M4 concussion, contextual crits, and critical resistance
	var/mob/living/carbon/human/consistent/dullahan_mob = allocate(/mob/living/carbon/human/consistent, get_step(attacker, EAST))
	dullahan_mob.set_species(/datum/species/dullahan)
	dullahan_mob.mind_initialize()
	dullahan_mob.STACON = 10
	dullahan_mob.STAWIL = 10
	var/obj/item/bodypart/head/dullahan/d_head = dullahan_mob.get_bodypart(BODY_ZONE_HEAD)
	TEST_ASSERT(istype(d_head), "Dullahan species must have /obj/item/bodypart/head/dullahan head.")
	TEST_ASSERT_EQUAL(d_head.try_crit(null, 25, attacker, BODY_ZONE_HEAD), FALSE, "Dullahan try_crit() guard must reject null bclass.")
	var/datum/wound/d_conc = null
	for(var/attempt in 1 to 25)
		dullahan_mob.fully_heal(TRUE)
		dullahan_mob.setDir(EAST) // backstab relative to attacker at bottom_left
		dullahan_mob.resolve_realistic_armor_hit(BODY_ZONE_HEAD, "blunt", 25, BLUNT_DEFAULT_PENFACTOR, BCLASS_SMASH, 0, 1, ls, attacker, sword_stab, TRUE)
		d_conc = d_head.bodypart_attacked_by(BCLASS_SMASH, 25, attacker, BODY_ZONE_HEAD, silent = TRUE, crit_message = FALSE)
		dullahan_mob.clear_active_hit_context()
		if(istype(d_conc, /datum/wound/concussion))
			break
	TEST_ASSERT(istype(d_conc, /datum/wound/concussion), "Dullahan head must support M4 contextual concussion below 75% threshold.")
	d_head.remove_wound(d_conc)
	dullahan_mob.fully_heal(TRUE)
	ADD_TRAIT(dullahan_mob, TRAIT_CRITICAL_RESISTANCE, TRAIT_SOURCE_UNIT_TESTS)
	dullahan_mob.resolve_realistic_armor_hit(BODY_ZONE_HEAD, "blunt", 25, BLUNT_DEFAULT_PENFACTOR, BCLASS_SMASH, 0, 1)
	var/d_resisted = d_head.try_crit(BCLASS_SMASH, 25, attacker, BODY_ZONE_HEAD, silent = TRUE)
	TEST_ASSERT(!istype(d_resisted, /datum/wound), "Dullahan head must respect TRAIT_CRITICAL_RESISTANCE via try_resist_critical().")
	TEST_ASSERT_NULL(dullahan_mob.has_wound(/datum/wound/concussion), "Resisted dullahan crit must not apply concussion.")
	dullahan_mob.clear_active_hit_context()
	REMOVE_TRAIT(dullahan_mob, TRAIT_CRITICAL_RESISTANCE, TRAIT_SOURCE_UNIT_TESTS)

	// ============================================================
	// 3. All 6 Anatomical Injuries & Cleanup
	// ============================================================
	var/mob/living/carbon/human/consistent/inj_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	inj_mob.set_species(/datum/species/human/northern)
	inj_mob.mind_initialize()
	inj_mob.stamina = 50
	inj_mob.last_fatigued = 0
	inj_mob.update_stamina()
	var/base_regen_stam = inj_mob.stamina // e.g., 50 -> 0 after -50 regen

	// 3a. Severed tendon (leg & arm)
	var/obj/item/bodypart/inj_leg = inj_mob.get_bodypart(BODY_ZONE_L_LEG)
	var/obj/item/bodypart/inj_arm = inj_mob.get_bodypart(BODY_ZONE_R_ARM)
	var/obj/item/rogueweapon/sword/long/held_sword = allocate(/obj/item/rogueweapon/sword/long)
	inj_mob.swap_hand(2) // active_hand_index == 2 (right arm)
	inj_mob.put_in_hands(held_sword)
	TEST_ASSERT_EQUAL(inj_mob.get_active_held_item(), held_sword, "inj_mob must hold sword in right hand.")

	var/datum/wound/tendon/leg_tendon = inj_leg.add_wound(/datum/wound/tendon, silent = TRUE)
	TEST_ASSERT_NOTNULL(leg_tendon, "Severed tendon must apply to leg.")
	TEST_ASSERT(inj_mob.has_movespeed_modifier(MOVESPEED_ID_TENDON_LEFT_LEG), "Leg tendon must add movespeed slowdown modifier.")
	inj_mob.toggle_rogmove_intent(MOVE_INTENT_RUN, TRUE)
	TEST_ASSERT_NOTEQUAL(inj_mob.m_intent, MOVE_INTENT_RUN, "Leg tendon must block sprint intent.")
	leg_tendon.sew_wound()
	TEST_ASSERT(!inj_mob.has_movespeed_modifier(MOVESPEED_ID_TENDON_LEFT_LEG), "Sewing leg tendon must clear movespeed slowdown.")
	inj_leg.remove_wound(leg_tendon)

	var/datum/wound/tendon/arm_tendon = inj_arm.add_wound(/datum/wound/tendon, silent = TRUE)
	TEST_ASSERT_NOTNULL(arm_tendon, "Severed tendon must apply to arm.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_TENDON_ARM_R), "Right arm tendon must grant TRAIT_TENDON_ARM_R.")
	TEST_ASSERT_NULL(inj_mob.get_active_held_item(), "Right arm tendon must drop held item.")
	inj_mob.put_in_hands(held_sword)
	var/dmg_penalized = get_complex_damage(held_sword, inj_mob)
	arm_tendon.sew_wound()
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_TENDON_ARM_R), "Sewing arm tendon must remove TRAIT_TENDON_ARM_R.")
	var/dmg_normal = get_complex_damage(held_sword, inj_mob)
	TEST_ASSERT(dmg_penalized < dmg_normal, "Arm tendon must reduce attack damage ([dmg_penalized] < [dmg_normal]).")
	inj_arm.remove_wound(arm_tendon)

	// 3a-ii. Multi-limb tendon cleanup: healing/removing leg tendon must NOT clear arm tendon trait
	var/datum/wound/tendon/multi_leg = inj_leg.add_wound(/datum/wound/tendon, silent = TRUE)
	var/datum/wound/tendon/multi_arm = inj_arm.add_wound(/datum/wound/tendon, silent = TRUE)
	TEST_ASSERT_NOTNULL(multi_leg, "Multi-limb test leg tendon must apply.")
	TEST_ASSERT_NOTNULL(multi_arm, "Multi-limb test arm tendon must apply.")
	TEST_ASSERT(inj_mob.has_movespeed_modifier(MOVESPEED_ID_TENDON_LEFT_LEG), "Multi-limb leg tendon must set movespeed modifier.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_TENDON_ARM_R), "Multi-limb arm tendon must set TRAIT_TENDON_ARM_R.")
	multi_leg.heal_wound(multi_leg.whp) // triggers whp <= 0 -> remove_from_bodypart(force = TRUE) -> on_mob_loss(was_owner)
	TEST_ASSERT(!inj_mob.has_movespeed_modifier(MOVESPEED_ID_TENDON_LEFT_LEG), "Healing leg tendon must clear leg movespeed modifier.")
	inj_mob.toggle_rogmove_intent(MOVE_INTENT_RUN, TRUE)
	TEST_ASSERT_EQUAL(inj_mob.m_intent, MOVE_INTENT_RUN, "Healing leg tendon must restore sprint intent.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_TENDON_ARM_R), "Healing leg tendon must preserve TRAIT_TENDON_ARM_R on injured arm.")
	inj_arm.remove_wound(multi_arm)
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_TENDON_ARM_R), "Removing arm tendon must clear TRAIT_TENDON_ARM_R.")

	// 3b. Severed artery
	var/datum/wound/artery/art = inj_arm.add_wound(/datum/wound/artery, silent = TRUE)
	TEST_ASSERT_NOTNULL(art, "Severed artery must apply to arm.")
	TEST_ASSERT(inj_arm.bleeding > 0, "Severed artery must cause bleeding.")
	inj_arm.remove_wound(art)

	// 3c. Punctured lung
	var/obj/item/bodypart/inj_chest = inj_mob.get_bodypart(BODY_ZONE_CHEST)
	var/oxy_before = inj_mob.getOxyLoss()
	var/datum/wound/punctured_lung/lung = inj_chest.add_wound(/datum/wound/punctured_lung, silent = TRUE)
	TEST_ASSERT_NOTNULL(lung, "Punctured lung must apply to chest.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_PUNCTURED_LUNG), "Punctured lung must grant TRAIT_PUNCTURED_LUNG.")
	TEST_ASSERT(inj_mob.getOxyLoss() > oxy_before, "Punctured lung must inflict immediate oxy loss.")
	inj_mob.stamina = 60
	inj_mob.last_fatigued = 0
	inj_mob.update_stamina()
	TEST_ASSERT(inj_mob.stamina > base_regen_stam, "Punctured lung must reduce stamina regeneration.")
	TEST_ASSERT(!lung.is_sewn(), "Unsewn punctured lung must report is_sewn() == FALSE.")
	var/oxy_pre_life = inj_mob.getOxyLoss()
	lung.on_life()
	TEST_ASSERT(inj_mob.getOxyLoss() > oxy_pre_life, "Unsewn punctured lung on_life() must inflict oxyloss.")
	lung.sew_wound()
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_PUNCTURED_LUNG), "Sewing punctured lung must remove TRAIT_PUNCTURED_LUNG.")
	TEST_ASSERT(lung.is_sewn(), "Sewing punctured lung must mark is_sewn() == TRUE.")
	var/oxy_after_sew = inj_mob.getOxyLoss()
	lung.on_life()
	TEST_ASSERT_EQUAL(inj_mob.getOxyLoss(), oxy_after_sew, "Sewn punctured lung on_life() must inflict 0 additional oxyloss.")
	inj_chest.remove_wound(lung)

	// 3d. Concussion
	var/obj/item/bodypart/inj_head = inj_mob.get_bodypart(BODY_ZONE_HEAD)
	var/datum/wound/concussion/conc = inj_head.add_wound(/datum/wound/concussion, silent = TRUE)
	TEST_ASSERT_NOTNULL(conc, "Concussion must apply to head.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_CONCUSSED), "Concussion must grant TRAIT_CONCUSSED.")
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_PARALYSIS), "Concussion must be non-fatal and not apply TRAIT_PARALYSIS.")
	inj_head.remove_wound(conc)
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_CONCUSSED), "Removing concussion must clear TRAIT_CONCUSSED.")

	// 3e. Rib fracture
	var/datum/wound/fracture/chest/ribs = inj_chest.add_wound(/datum/wound/fracture/chest, silent = TRUE)
	TEST_ASSERT_NOTNULL(ribs, "Rib fracture must apply to chest.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_FRACTURED_RIBS), "Rib fracture must grant TRAIT_FRACTURED_RIBS.")
	ribs.set_bone()
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_FRACTURED_RIBS), "Setting rib fracture must clear TRAIT_FRACTURED_RIBS.")
	inj_chest.remove_wound(ribs)

	// 3f. Winded / knocked breath
	inj_mob.stamina = 0
	var/datum/wound/winded/wind = inj_chest.add_wound(/datum/wound/winded, silent = TRUE)
	TEST_ASSERT_NOTNULL(wind, "Winded must apply to chest.")
	TEST_ASSERT(HAS_TRAIT(inj_mob, TRAIT_WINDED), "Winded must grant TRAIT_WINDED.")
	TEST_ASSERT(inj_mob.has_movespeed_modifier(MOVESPEED_ID_WINDED), "Winded must add movespeed modifier.")
	TEST_ASSERT(inj_mob.stamina >= 20, "Winded must apply stamina shock.")
	wind.expire_winded()
	TEST_ASSERT(!HAS_TRAIT(inj_mob, TRAIT_WINDED), "Expiring winded must clear TRAIT_WINDED.")
	TEST_ASSERT(!inj_mob.has_movespeed_modifier(MOVESPEED_ID_WINDED), "Expiring winded must clear movespeed modifier.")

	// ============================================================
	// 4. Adrenaline Buffer, Anti-Refresh, Delayed Shock & 4 Pain Stages
	// ============================================================
	var/mob/living/carbon/human/consistent/pain_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	pain_mob.set_species(/datum/species/human/northern)
	pain_mob.mind_initialize()
	pain_mob.STACON = 10
	pain_mob.STAWIL = 10

	var/base_threshold = pain_mob.get_pain_threshold()
	pain_mob.apply_status_effect(/datum/status_effect/buff/battle_cry)
	TEST_ASSERT_EQUAL(pain_mob.get_pain_threshold(), base_threshold + 10, "Battle Cry must keep its pain threshold bonus.")
	pain_mob.remove_status_effect(/datum/status_effect/buff/battle_cry)

	// 4a. Civilian non-stunlock balance: 3-dmg scratch & 10-dmg punch
	pain_mob.apply_damage(3, BRUTE, BODY_ZONE_CHEST, 0)
	TEST_ASSERT_NULL(pain_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline), "3-dmg scratch must not trigger adrenaline.")
	TEST_ASSERT_EQUAL(pain_mob.pain_stage, PAIN_STAGE_NONE, "3-dmg scratch must stay in PAIN_STAGE_NONE.")
	pain_mob.fully_heal(TRUE)

	pain_mob.apply_damage(10, BRUTE, BODY_ZONE_CHEST, 0)
	var/datum/status_effect/buff/combat_adrenaline/adr = pain_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline)
	TEST_ASSERT_NOTNULL(adr, "10-dmg hit must trigger combat_adrenaline.")
	TEST_ASSERT(!HAS_TRAIT(pain_mob, TRAIT_ADRENALINE_RUSH), "combat_adrenaline must NEVER grant TRAIT_ADRENALINE_RUSH.")
	TEST_ASSERT_EQUAL(pain_mob.pain_stage, PAIN_STAGE_NONE, "Single 10-dmg hit on STACON=10/STAWIL=10 civilian must stay in PAIN_STAGE_NONE.")

	var/expected_pain = pain_mob.get_complex_pain() * ADRENALINE_PAIN_DAMPEN + pain_mob.combat_shock
	TEST_ASSERT(abs(pain_mob.get_effective_pain_percent() - expected_pain * 100 / pain_mob.get_pain_threshold()) < 0.01, "Adrenaline must not halve the immediate shock pool twice.")

	// Anti-refresh: second hit banks delayed_shock without extending duration
	var/initial_dur = adr.duration
	var/delayed_before = adr.delayed_shock
	pain_mob.apply_damage(20, BRUTE, BODY_ZONE_CHEST, 0)
	TEST_ASSERT_EQUAL(adr.duration, initial_dur, "combat_adrenaline must not refresh duration on subsequent hits.")
	TEST_ASSERT(adr.delayed_shock > delayed_before, "combat_adrenaline must bank delayed shock on subsequent hits.")

	// Natural expiry applies delayed shock & cooldown blocks immediate re-trigger
	var/shock_before_crash = pain_mob.combat_shock
	pain_mob.remove_status_effect(/datum/status_effect/buff/combat_adrenaline)
	TEST_ASSERT(pain_mob.combat_shock > shock_before_crash, "Natural removal of combat_adrenaline must apply delayed shock.")
	pain_mob.apply_damage(10, BRUTE, BODY_ZONE_CHEST, 0)
	TEST_ASSERT_NULL(pain_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline), "Cooldown must block immediate re-trigger of combat_adrenaline.")

	// fully_heal() clears shock, pain_stage, and suppresses crash
	pain_mob.fully_heal(TRUE)
	TEST_ASSERT_EQUAL(pain_mob.combat_shock, 0, "fully_heal() must clear combat_shock.")
	TEST_ASSERT_EQUAL(pain_mob.pain_stage, PAIN_STAGE_NONE, "fully_heal() must reset pain_stage.")

	// Zero-delayed_shock adrenaline fade adds 0 shock and stays in PAIN_STAGE_NONE
	var/datum/status_effect/buff/combat_adrenaline/zero_adr = pain_mob.apply_status_effect(/datum/status_effect/buff/combat_adrenaline)
	TEST_ASSERT_NOTNULL(zero_adr, "Direct combat_adrenaline application must succeed after fully_heal().")
	TEST_ASSERT_EQUAL(zero_adr.delayed_shock, 0, "Direct combat_adrenaline starts with 0 delayed_shock.")
	pain_mob.remove_status_effect(/datum/status_effect/buff/combat_adrenaline)
	TEST_ASSERT_EQUAL(pain_mob.combat_shock, 0, "Zero-delayed_shock adrenaline fade must add 0 combat_shock.")
	TEST_ASSERT_EQUAL(pain_mob.pain_stage, PAIN_STAGE_NONE, "Zero-delayed_shock adrenaline fade must leave pain_stage == PAIN_STAGE_NONE.")

	// 4b. 4-Stage Paincrit progression (STAWIL=10 -> pain_threshold=100)
	pain_mob.combat_shock = 55
	TEST_ASSERT_EQUAL(pain_mob.evaluate_realistic_pain_stage(), PAIN_STAGE_PAIN, "55% pain must enter Stage 1 (PAIN_STAGE_PAIN).")

	pain_mob.aimed_windup_active = TRUE
	pain_mob.combat_shock = 80
	TEST_ASSERT_EQUAL(pain_mob.evaluate_realistic_pain_stage(), PAIN_STAGE_SPASM, "80% pain must enter Stage 2 (PAIN_STAGE_SPASM).")
	TEST_ASSERT(pain_mob.mobility_flags & MOBILITY_STAND, "Stage 2 spasm must not knock target down.")
	TEST_ASSERT_EQUAL(pain_mob.aimed_windup_active, FALSE, "Stage 2 spasm must interrupt aimed windup.")

	pain_mob.combat_shock = 110
	TEST_ASSERT_EQUAL(pain_mob.evaluate_realistic_pain_stage(), PAIN_STAGE_PAINCRIT, "110% pain must enter Stage 3 (PAIN_STAGE_PAINCRIT).")
	TEST_ASSERT(pain_mob.IsStun(), "Stage 3 paincrit must stun.")
	TEST_ASSERT(!(pain_mob.mobility_flags & MOBILITY_STAND), "Stage 3 paincrit must drop target prone.")
	TEST_ASSERT_EQUAL(pain_mob.stat, CONSCIOUS, "Stage 3 paincrit must remain CONSCIOUS.")
	TEST_ASSERT(!pain_mob.IsUnconscious(), "Stage 3 paincrit must NOT make target unconscious.")

	pain_mob.combat_shock = 140
	TEST_ASSERT_EQUAL(pain_mob.evaluate_realistic_pain_stage(), PAIN_STAGE_SHOCK_KO, "140% pain must enter Stage 4 (PAIN_STAGE_SHOCK_KO).")
	TEST_ASSERT(pain_mob.IsUnconscious(), "Stage 4 shock KO must set Unconscious.")

	pain_mob.fully_heal(TRUE)

	// ============================================================
	// 5. Damage-Type Shock Profiles (Blunt vs Slash/Stab & Plate Blunt)
	// ============================================================
	var/mob/living/carbon/human/consistent/blunt_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	blunt_mob.set_species(/datum/species/human/northern)
	var/mob/living/carbon/human/consistent/slash_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	slash_mob.set_species(/datum/species/human/northern)
	var/mob/living/carbon/human/consistent/stab_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	stab_mob.set_species(/datum/species/human/northern)
	blunt_mob.stamina = 0
	slash_mob.stamina = 0
	stab_mob.stamina = 0

	blunt_mob.apply_realistic_trauma_shock(25, "blunt")
	slash_mob.apply_realistic_trauma_shock(25, "slash")
	stab_mob.apply_realistic_trauma_shock(25, "stab")

	var/datum/status_effect/buff/combat_adrenaline/b_adr = blunt_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline)
	var/datum/status_effect/buff/combat_adrenaline/s_adr = slash_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline)
	var/datum/status_effect/buff/combat_adrenaline/p_adr = stab_mob.has_status_effect(/datum/status_effect/buff/combat_adrenaline)

	TEST_ASSERT(blunt_mob.combat_shock > slash_mob.combat_shock, "25-dmg blunt must deal higher instant shock than 25-dmg slash.")
	TEST_ASSERT(blunt_mob.combat_shock > stab_mob.combat_shock, "25-dmg blunt must deal higher instant shock than 25-dmg stab.")
	TEST_ASSERT(blunt_mob.stamina > slash_mob.stamina, "25-dmg blunt must drain more stamina than 25-dmg slash.")
	TEST_ASSERT(s_adr.delayed_shock > b_adr.delayed_shock || p_adr.delayed_shock > b_adr.delayed_shock, "Slash/stab must bank more delayed shock relative to instant shock.")

	var/mob/living/carbon/human/consistent/conv_mob = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	conv_mob.set_species(/datum/species/human/northern)
	conv_mob.apply_realistic_trauma_shock(0, "blunt", 15)
	TEST_ASSERT(conv_mob.combat_shock > 0, "Plate converted blunt impact must accumulate combat_shock.")

	// ============================================================
	// 6. Heavy Armor Fatigue (Cloth/Leather 0 vs Heavy Plate Drain)
	// ============================================================
	var/turf/cloth_start = get_step(run_loc_floor_bottom_left, EAST)
	var/mob/living/carbon/human/consistent/cloth_mob = allocate(/mob/living/carbon/human/consistent, cloth_start)
	cloth_mob.set_species(/datum/species/human/northern)
	var/obj/item/clothing/suit/roguetown/shirt/c_shirt = allocate(/obj/item/clothing/suit/roguetown/shirt)
	var/obj/item/clothing/suit/roguetown/armor/leather/c_leather = allocate(/obj/item/clothing/suit/roguetown/armor/leather)
	cloth_mob.equip_to_slot_or_del(c_shirt, SLOT_SHIRT, TRUE)
	TEST_ASSERT_EQUAL(cloth_mob.get_heavy_armor_load(), 0, "Plain shirt must have 0 heavy armor load.")
	cloth_mob.equip_to_slot_or_del(c_leather, SLOT_ARMOR, TRUE)
	TEST_ASSERT_EQUAL(cloth_mob.get_heavy_armor_load(), 0, "Light leather must have 0 heavy armor load.")
	cloth_mob.stamina = 0
	var/turf/cloth_dest = get_step(cloth_start, EAST)
	cloth_mob.Move(cloth_dest, EAST)
	TEST_ASSERT_EQUAL(cloth_mob.loc, cloth_dest, "cloth_mob must complete its step EAST.")
	TEST_ASSERT_EQUAL(cloth_mob.stamina, 0, "Cloth + light leather Move() must incur 0 heavy armor fatigue.")

	var/turf/plate_start = get_step(run_loc_floor_bottom_left, NORTH)
	var/mob/living/carbon/human/consistent/plate_mob = allocate(/mob/living/carbon/human/consistent, plate_start)
	plate_mob.set_species(/datum/species/human/northern)
	var/obj/item/clothing/suit/roguetown/armor/plate/p_suit = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	var/obj/item/clothing/head/roguetown/helmet/heavy/p_helm = allocate(/obj/item/clothing/head/roguetown/helmet/heavy)
	plate_mob.equip_to_slot_or_del(p_suit, SLOT_ARMOR, TRUE)
	plate_mob.equip_to_slot_or_del(p_helm, SLOT_HEAD, TRUE)
	TEST_ASSERT(plate_mob.get_heavy_armor_load() > 0, "Full plate must report positive heavy armor load.")
	plate_mob.stamina = 0
	var/turf/plate_step1 = get_step(plate_start, NORTH)
	plate_mob.Move(plate_step1, NORTH)
	TEST_ASSERT_EQUAL(plate_mob.loc, plate_step1, "plate_mob must complete its untrained step NORTH.")
	var/untrained_drain = plate_mob.stamina
	TEST_ASSERT(untrained_drain > 0, "Full plate Move() must drain stamina.")

	ADD_TRAIT(plate_mob, TRAIT_HEAVYARMOR, TRAIT_SOURCE_UNIT_TESTS)
	plate_mob.stamina = 0
	var/turf/plate_step2 = get_step(plate_step1, NORTH)
	plate_mob.Move(plate_step2, NORTH)
	TEST_ASSERT_EQUAL(plate_mob.loc, plate_step2, "plate_mob must complete its trained step NORTH.")
	var/trained_drain = plate_mob.stamina
	TEST_ASSERT(trained_drain < untrained_drain, "TRAIT_HEAVYARMOR must reduce heavy armor movement drain.")

	ADD_TRAIT(plate_mob, TRAIT_INFINITE_STAMINA, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(plate_mob.get_heavy_armor_load(), 0, "TRAIT_INFINITE_STAMINA must zero heavy armor load.")

	// ============================================================
	// 7. PvE Compatibility (Human NPC !client & Simple Animal)
	// ============================================================
	var/mob/living/carbon/human/consistent/npc_human = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	npc_human.set_species(/datum/species/human/northern)
	npc_human.STACON = 5
	npc_human.STAWIL = 5
	npc_human.delimb_pain()
	TEST_ASSERT(npc_human.IsImmobilized() || npc_human.IsStun() || npc_human.has_status_effect(/datum/status_effect/buff/adrenaline_rush), "Clientless human NPC must run delimb_pain() under REALISTIC_COMBAT.")

	npc_human.fully_heal(TRUE)
	npc_human.STAWIL = 10
	npc_human.combat_shock = 110
	npc_human.evaluate_realistic_pain_stage()
	TEST_ASSERT_EQUAL(npc_human.pain_stage, PAIN_STAGE_PAINCRIT, "NPC human must reach Stage 3 PAIN_STAGE_PAINCRIT.")
	TEST_ASSERT_EQUAL(npc_human.IsDeadOrIncap(), TRUE, "Stage 3 paincrit must make NPC IsDeadOrIncap() == TRUE.")

	var/mob/living/simple_animal/hostile/retaliate/rogue/bigrat/rat = allocate(/mob/living/simple_animal/hostile/retaliate/rogue/bigrat, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/animal_target = allocate(/mob/living/carbon/human/consistent, get_step(rat, EAST))
	animal_target.set_species(/datum/species/human/northern)
	animal_target.attack_animal(rat)
	rat.attack_hand(animal_target)
	TEST_ASSERT(!QDELETED(rat), "Simple animal combat check must complete cleanly with zero runtimes.")

	// ============================================================
	// 8. 0-Harddel Sweep on M4 Adrenaline & Anatomical Wounds
	// ============================================================
	var/base_refs = baseline_refs()

	// 8a. Plain human baseline & combat_adrenaline
	var/mob/living/carbon/human/consistent/hd_plain = new(run_loc_floor_top_right)
	qdel(hd_plain)

	var/mob/living/carbon/human/consistent/hd_adr_mob = new(run_loc_floor_top_right)
	var/datum/status_effect/buff/combat_adrenaline/hp_adr = hd_adr_mob.apply_status_effect(/datum/status_effect/buff/combat_adrenaline)
	qdel(hd_adr_mob)
	TEST_ASSERT(refcount(hp_adr) <= base_refs, "combat_adrenaline status effect hard deleted after owner qdel ([refcount(hp_adr) - base_refs]).")

	// 8b. Anatomical wounds: tendon, concussion, winded, punctured_lung
	var/mob/living/carbon/human/consistent/hd_tendon = new(run_loc_floor_top_right)
	var/obj/item/bodypart/hd_t_arm = hd_tendon.get_bodypart(BODY_ZONE_R_ARM)
	var/datum/wound/tendon/w_tendon = hd_t_arm.add_wound(/datum/wound/tendon, silent = TRUE)
	qdel(hd_tendon)
	TEST_ASSERT(refcount(w_tendon) <= base_refs, "tendon wound hard deleted after owner qdel ([refcount(w_tendon) - base_refs]).")

	var/mob/living/carbon/human/consistent/hd_conc = new(run_loc_floor_top_right)
	var/obj/item/bodypart/hd_c_head = hd_conc.get_bodypart(BODY_ZONE_HEAD)
	var/datum/wound/concussion/w_conc = hd_c_head.add_wound(/datum/wound/concussion, silent = TRUE)
	qdel(hd_conc)
	TEST_ASSERT(refcount(w_conc) <= base_refs, "concussion wound hard deleted after owner qdel ([refcount(w_conc) - base_refs]).")

	var/mob/living/carbon/human/consistent/hd_wind = new(run_loc_floor_top_right)
	var/obj/item/bodypart/hd_w_chest = hd_wind.get_bodypart(BODY_ZONE_CHEST)
	var/datum/wound/winded/w_wind = hd_w_chest.add_wound(/datum/wound/winded, silent = TRUE)
	qdel(hd_wind)
	TEST_ASSERT(refcount(w_wind) <= base_refs, "winded wound hard deleted after owner qdel ([refcount(w_wind) - base_refs]).")

	var/mob/living/carbon/human/consistent/hd_lung = new(run_loc_floor_top_right)
	var/obj/item/bodypart/hd_l_chest = hd_lung.get_bodypart(BODY_ZONE_CHEST)
	var/datum/wound/punctured_lung/w_lung = hd_l_chest.add_wound(/datum/wound/punctured_lung, silent = TRUE)
	qdel(hd_lung)
	TEST_ASSERT(refcount(w_lung) <= base_refs, "punctured_lung wound hard deleted after owner qdel ([refcount(w_lung) - base_refs]).")

	sleep(3 SECONDS)
	TEST_ASSERT((hd_plain ? refcount(hd_plain) : 0) <= base_refs, "Plain human leaked refs after qdel.")
	TEST_ASSERT((hd_adr_mob ? refcount(hd_adr_mob) : 0) <= base_refs, "Human with combat_adrenaline leaked refs after qdel.")
	TEST_ASSERT((hd_tendon ? refcount(hd_tendon) : 0) <= base_refs, "Human with tendon leaked refs after qdel.")
	TEST_ASSERT((hd_conc ? refcount(hd_conc) : 0) <= base_refs, "Human with concussion leaked refs after qdel.")
	TEST_ASSERT((hd_wind ? refcount(hd_wind) : 0) <= base_refs, "Human with winded leaked refs after qdel.")

	// punctured_lung triggers vomit(blood = TRUE) -> Immobilize(59) whose flick_visual
	// schedules QDEL_IN_CLIENT_TIME(..., 5.8s) and enters SSgarbage (up to 3s) before releasing container
	sleep(7 SECONDS)
	var/lung_gc = hd_lung ? refcount(hd_lung) : 0
	TEST_ASSERT(lung_gc <= base_refs, "Human with punctured_lung leaked refs after flick_visual expiry (refs=[lung_gc], base=[base_refs]).")

	CONFIG_SET(flag/realistic_combat, saved_realistic_combat)
	has_saved = FALSE
	return TRUE
