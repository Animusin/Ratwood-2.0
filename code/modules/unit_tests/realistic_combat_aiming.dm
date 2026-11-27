/// Verifies M3 realistic combat: zone difficulty, neck critical check, scatter/deflection,
/// aimed strike windup/telegraph/interrupts/vulnerability/stamina/scaling/restrictions,
/// M2 aimed-hit hook, closed vs open helmet visors, FOV/stamina regen, and civilian balance.
/datum/unit_test/realistic_combat_aiming
	var/saved_realistic_combat
	var/has_saved = FALSE
	var/mid_windup_active = FALSE
	var/mid_windup_vuln = FALSE
	var/reentrant_blocked = FALSE

/datum/unit_test/realistic_combat_aiming/proc/probe_windup_reentrancy(mob/living/carbon/human/attacker, mob/living/carbon/human/defender, obj/item/weapon)
	if(QDELETED(src) || QDELETED(attacker) || QDELETED(defender) || QDELETED(weapon))
		return
	if(attacker.aimed_windup_active)
		mid_windup_active = TRUE
		mid_windup_vuln = attacker.is_aimed_strike_vulnerable()
		var/hp_mid = defender.getBruteLoss()
		var/re_res = weapon.attack(defender, attacker)
		if(!re_res && defender.getBruteLoss() == hp_mid)
			reentrant_blocked = TRUE

/datum/unit_test/realistic_combat_aiming/proc/interrupt_with_bodypart_dmg(mob/living/carbon/human/target, brute_amt, blocked_pct)
	if(QDELETED(target))
		return
	var/obj/item/bodypart/chest = target.get_bodypart(BODY_ZONE_CHEST)
	if(chest)
		chest.receive_damage(brute_amt, 0, 0, blocked_pct)

/datum/unit_test/realistic_combat_aiming/proc/interrupt_with_fireloss(mob/living/carbon/human/target, amt)
	if(QDELETED(target))
		return
	target.adjustFireLoss(amt)

/datum/unit_test/realistic_combat_aiming/Destroy()
	if(has_saved && !isnull(saved_realistic_combat))
		CONFIG_SET(flag/realistic_combat, saved_realistic_combat)
	return ..()

/datum/unit_test/realistic_combat_aiming/proc/select_intent_type(mob/living/carbon/human/user, intent_type)
	user.update_a_intents()
	for(var/datum/intent/I as anything in user.possible_a_intents)
		if(istype(I, intent_type))
			user.a_intent = I
			user.used_intent = I
			I.afterchange()
			return I
	return null

/datum/unit_test/realistic_combat_aiming/proc/set_mob_skill(mob/living/carbon/human/H, skill_path, level)
	H.adjust_skillrank(skill_path, level - H.get_skill_level(skill_path), TRUE)

/datum/unit_test/realistic_combat_aiming/Run()
	saved_realistic_combat = CONFIG_GET(flag/realistic_combat)
	has_saved = TRUE

	var/turf/base_turf = run_loc_floor_bottom_left
	var/turf/east_turf = get_step(base_turf, EAST)
	var/turf/far_turf = get_step(east_turf, EAST)
	var/turf/west_turf = get_step(base_turf, NORTH)

	var/mob/living/carbon/human/consistent/attacker = allocate(/mob/living/carbon/human/consistent, base_turf)
	var/mob/living/carbon/human/consistent/defender = allocate(/mob/living/carbon/human/consistent, east_turf)
	attacker.set_species(/datum/species/human/northern)
	defender.set_species(/datum/species/human/northern)
	attacker.cmode = TRUE
	defender.cmode = FALSE
	attacker.setDir(EAST)
	defender.setDir(WEST)

	var/obj/item/rogueweapon/sword/long/ls = allocate(/obj/item/rogueweapon/sword/long)
	attacker.put_in_hands(ls)
	var/datum/intent/sword_cut = select_intent_type(attacker, /datum/intent/sword/cut)
	TEST_ASSERT(sword_cut, "Longsword must have cut intent.")
	TEST_ASSERT_EQUAL(sword_cut.releasedrain, 1, "Longsword cut intent baseline releasedrain must be 1.")

	var/datum/rmb_intent/aimed/aim_rmb = new()
	allocated += aim_rmb

	// =========================================================================
	// 1. VANILLA PARITY (REALISTIC_COMBAT = FALSE)
	// =========================================================================
	CONFIG_SET(flag/realistic_combat, FALSE)
	TEST_ASSERT_EQUAL(REALISTIC_COMBAT_ENABLED, FALSE, "REALISTIC_COMBAT must start FALSE for vanilla parity check.")
	TEST_ASSERT_EQUAL(check_face_subzone(BODY_ZONE_PRECISE_NECK), FALSE, "Default check_face_subzone(NECK) must remain FALSE.")
	TEST_ASSERT_EQUAL(is_critical_target_zone(BODY_ZONE_PRECISE_NECK), TRUE, "is_critical_target_zone(NECK) must be TRUE.")

	attacker.STAPER = 1
	var/vanilla_miss_chest = FALSE
	for(var/i in 1 to 40)
		var/vres = resolve_aimed_zone(BODY_ZONE_PRECISE_R_EYE, attacker, defender, -200)
		if(vres == BODY_ZONE_CHEST)
			vanilla_miss_chest = TRUE
			break
	TEST_ASSERT(vanilla_miss_chest, "Flag OFF: missed facial strike must fall back to BODY_ZONE_CHEST as in vanilla.")

	attacker.rmb_intent = aim_rmb
	TEST_ASSERT_EQUAL(attacker.get_melee_stamina_cost(sword_cut), sword_cut.releasedrain, "Flag OFF: aimed stance must not inflate releasedrain.")

	var/start_t = world.time
	var/stam_before_off = attacker.stamina
	ls.attack(defender, attacker)
	var/elapsed_off = world.time - start_t
	TEST_ASSERT(elapsed_off < AIMED_STRIKE_WINDUP_MIN, "Flag OFF: aimed strike must execute immediately without realism windup.")
	TEST_ASSERT_EQUAL(attacker.stamina - stam_before_off, 1, "Flag OFF: longsword cut must drain exact vanilla releasedrain (1).")
	TEST_ASSERT_EQUAL(attacker.is_aimed_strike_vulnerable(), FALSE, "Flag OFF: attacker must not gain aimed vulnerability window.")

	// Restricted weapon must NOT be rejected when flag is OFF
	var/obj/item/rogueweapon/mace/vanilla_mace = allocate(/obj/item/rogueweapon/mace)
	attacker.dropItemToGround(ls, TRUE)
	attacker.put_in_hands(vanilla_mace)
	var/datum/intent/mace_int = select_intent_type(attacker, /datum/intent/mace/strike)
	TEST_ASSERT(mace_int, "Mace must have strike intent.")
	var/def_hp_before_off = defender.getBruteLoss()
	vanilla_mace.attack(defender, attacker)
	TEST_ASSERT(defender.getBruteLoss() > def_hp_before_off, "Flag OFF: mace aimed attack must not be restricted.")
	attacker.dropItemToGround(vanilla_mace, TRUE)
	attacker.put_in_hands(ls)
	select_intent_type(attacker, /datum/intent/sword/cut)
	attacker.rmb_intent = null
	defender.fully_heal()

	// Helmet visor FOV & stamina regen parity when flag is OFF
	var/obj/item/clothing/head/roguetown/helmet/heavy/knight/knight_helm = allocate(/obj/item/clothing/head/roguetown/helmet/heavy/knight)
	defender.equip_to_slot_or_del(knight_helm, SLOT_HEAD)
	defender.update_fov_angles()
	TEST_ASSERT_EQUAL(defender.fovangle & (FOV_LEFT | FOV_RIGHT), 0, "Flag OFF: closed knight helm must not add HELMET_VISOR_CLOSED_FOV left/right.")
	defender.stamina = 50
	defender.last_fatigued = 0
	defender.update_stamina()
	var/vanilla_stam_after = defender.stamina
	defender.dropItemToGround(knight_helm, TRUE)
	defender.update_fov_angles()
	defender.stamina = 50
	defender.last_fatigued = 0
	defender.update_stamina()
	TEST_ASSERT_EQUAL(vanilla_stam_after, defender.stamina, "Flag OFF: closed visor must not alter stamina regen.")
	defender.stamina = 0

	// =========================================================================
	// 2. ENABLE REALISTIC COMBAT (REALISTIC_COMBAT = TRUE)
	// =========================================================================
	CONFIG_SET(flag/realistic_combat, TRUE)
	TEST_ASSERT_EQUAL(REALISTIC_COMBAT_ENABLED, TRUE, "REALISTIC_COMBAT must be TRUE for M3 checks.")

	// 2a. Zone Difficulty Tiers & Critical Neck
	TEST_ASSERT_EQUAL(check_face_subzone(BODY_ZONE_PRECISE_NECK), FALSE, "Default check_face_subzone(NECK) remains FALSE.")
	TEST_ASSERT_EQUAL(check_face_subzone(BODY_ZONE_PRECISE_NECK, TRUE, TRUE), TRUE, "check_face_subzone(NECK, include_neck=TRUE) must be TRUE.")
	TEST_ASSERT_EQUAL(is_critical_target_zone(BODY_ZONE_PRECISE_NECK), TRUE, "is_critical_target_zone(NECK) must be TRUE.")

	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_CHEST, defender), ZONE_DIFFICULTY_CHEST, "Chest difficulty must be 0.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_L_ARM, defender), ZONE_DIFFICULTY_LIMB, "Limb difficulty must be 10.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_STOMACH, defender), ZONE_DIFFICULTY_LIMB, "Stomach difficulty must be 10.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_HEAD, defender), ZONE_DIFFICULTY_HEAD, "Head difficulty must be 15.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_SKULL, defender), ZONE_DIFFICULTY_HEAD, "Skull difficulty must be 15.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_L_HAND, defender), ZONE_DIFFICULTY_EXTREMITY, "Hand difficulty must be 20.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_L_FOOT, defender), ZONE_DIFFICULTY_EXTREMITY, "Foot difficulty must be 20.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_GROIN, defender), ZONE_DIFFICULTY_EXTREMITY, "Groin difficulty must be 20.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_NECK, defender), ZONE_DIFFICULTY_NECK, "Neck difficulty must be 30.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_R_EYE, defender), ZONE_DIFFICULTY_FACE_CRITICAL, "Eye difficulty must be 35.")
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_MOUTH, defender), ZONE_DIFFICULTY_FACE_CRITICAL, "Mouth difficulty must be 35.")

	// Armored precise zone escalates to ZONE_DIFFICULTY_GAP (40)
	defender.equip_to_slot_or_del(knight_helm, SLOT_HEAD)
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_R_EYE, defender), ZONE_DIFFICULTY_GAP, "Armored eye subzone must escalate to ZONE_DIFFICULTY_GAP (40).")
	var/obj/item/clothing/neck/roguetown/bevor/neck_bevor = allocate(/obj/item/clothing/neck/roguetown/bevor)
	defender.equip_to_slot_or_del(neck_bevor, SLOT_NECK)
	TEST_ASSERT_EQUAL(get_zone_difficulty(BODY_ZONE_PRECISE_NECK, defender), ZONE_DIFFICULTY_GAP, "Armored neck subzone must escalate to ZONE_DIFFICULTY_GAP (40).")

	// Target evasion scaling (movement, sprinting, stamina, combat skill, prone/grabbed)
	defender.stamina = defender.max_stamina
	defender.last_move_time = 0
	defender.last_sprint_move = 0
	defender.sprinted_tiles = 0
	defender.cmode = FALSE
	var/evasion_exhausted_still = get_target_accuracy_evasion(defender)
	defender.stamina = 0
	var/evasion_fresh_still = get_target_accuracy_evasion(defender)
	TEST_ASSERT(evasion_fresh_still > evasion_exhausted_still, "Fresh stamina must yield higher evasion than exhausted stamina.")
	defender.last_move_time = world.time
	var/evasion_moving = get_target_accuracy_evasion(defender)
	TEST_ASSERT(evasion_moving > evasion_fresh_still, "Recent movement must increase target evasion.")
	defender.m_intent = MOVE_INTENT_RUN
	defender.sprinted_tiles = 2
	defender.last_sprint_move = world.time
	var/evasion_sprinting = get_target_accuracy_evasion(defender)
	TEST_ASSERT(evasion_sprinting > evasion_moving, "Active sprinting must further increase target evasion.")
	defender.cmode = TRUE
	set_mob_skill(defender, /datum/skill/combat/unarmed, SKILL_LEVEL_EXPERT)
	defender.last_move_time = 0
	defender.last_sprint_move = 0
	defender.sprinted_tiles = 0
	var/evasion_skilled = get_target_accuracy_evasion(defender)
	TEST_ASSERT(evasion_skilled > evasion_fresh_still, "Combat skill in cmode must increase target evasion.")
	defender.mobility_flags &= ~MOBILITY_STAND
	TEST_ASSERT_EQUAL(get_target_accuracy_evasion(defender), 0, "Prone target must have 0 accuracy evasion.")
	defender.mobility_flags |= MOBILITY_STAND
	defender.dropItemToGround(neck_bevor, TRUE)

	// =========================================================================
	// 3. ANATOMICAL NEIGHBOR SCATTER & DEFLECTION (REALISTIC_COMBAT = TRUE)
	// =========================================================================
	attacker.STAPER = 1
	attacker.rmb_intent = null
	var/list/face_zones = list(BODY_ZONE_PRECISE_R_EYE, BODY_ZONE_PRECISE_L_EYE, BODY_ZONE_PRECISE_MOUTH, BODY_ZONE_PRECISE_NOSE, BODY_ZONE_PRECISE_EARS, BODY_ZONE_PRECISE_SKULL)
	for(var/fz in face_zones)
		var/saw_scatter = FALSE
		for(var/attempt in 1 to 40)
			var/landed = resolve_aimed_zone(fz, attacker, defender, -200)
			if(landed != fz)
				saw_scatter = TRUE
				TEST_ASSERT_EQUAL(landed, BODY_ZONE_HEAD, "Missed facial strike ([fz]) must scatter to BODY_ZONE_HEAD, never chest (got [landed]).")
		TEST_ASSERT(saw_scatter, "Forced miss on [fz] must trigger scatter within 40 attempts.")

	var/saw_neck_scatter = FALSE
	for(var/attempt in 1 to 40)
		var/landed_neck = resolve_aimed_zone(BODY_ZONE_PRECISE_NECK, attacker, defender, -200)
		if(landed_neck != BODY_ZONE_PRECISE_NECK)
			saw_neck_scatter = TRUE
			TEST_ASSERT(landed_neck == BODY_ZONE_HEAD || landed_neck == BODY_ZONE_CHEST, "Missed neck strike must scatter only to HEAD or CHEST (got [landed_neck]).")
	TEST_ASSERT(saw_neck_scatter, "Forced miss on neck must scatter.")

	for(var/attempt in 1 to 20)
		var/s_lhand = get_scatter_zone(BODY_ZONE_PRECISE_L_HAND, defender, FALSE)
		TEST_ASSERT(s_lhand == BODY_ZONE_L_ARM || s_lhand == BODY_ZONE_CHEST, "L_HAND scatter must hit L_ARM or CHEST.")
		var/s_rhand = get_scatter_zone(BODY_ZONE_PRECISE_R_HAND, defender, FALSE)
		TEST_ASSERT(s_rhand == BODY_ZONE_R_ARM || s_rhand == BODY_ZONE_CHEST, "R_HAND scatter must hit R_ARM or CHEST.")
		TEST_ASSERT_EQUAL(get_scatter_zone(BODY_ZONE_PRECISE_L_FOOT, defender, FALSE), BODY_ZONE_L_LEG, "L_FOOT scatter must hit L_LEG.")
		TEST_ASSERT_EQUAL(get_scatter_zone(BODY_ZONE_PRECISE_R_FOOT, defender, FALSE), BODY_ZONE_R_LEG, "R_FOOT scatter must hit R_LEG.")

	// Live spec_attacked_by miss on R_EYE hits closed helmet on HEAD
	var/obj/item/bodypart/def_head = defender.get_bodypart(BODY_ZONE_HEAD)
	var/scattered_to_helm = FALSE
	attacker.zone_selected = BODY_ZONE_PRECISE_R_EYE
	attacker.STAPER = 1
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_NONE)
	for(var/attempt in 1 to 40)
		defender.last_hit_context = null
		defender.dna.species.spec_attacked_by(ls, attacker, def_head, sword_cut, defender, BODY_ZONE_PRECISE_R_EYE)
		if(defender.last_hit_context?.hit_zone == BODY_ZONE_HEAD)
			scattered_to_helm = TRUE
			TEST_ASSERT_EQUAL(defender.last_hit_context.is_plate_hit, TRUE, "Deflected eye strike onto knight helm must register plate hit.")
			TEST_ASSERT_EQUAL(defender.last_hit_context.outer_armor_ref?.resolve(), knight_helm, "Deflected eye strike must hit knight helm.")
			break
	TEST_ASSERT(scattered_to_helm, "Live forced miss on R_EYE must scatter onto helmet on BODY_ZONE_HEAD.")
	defender.clear_active_hit_context()
	defender.dropItemToGround(knight_helm, TRUE)
	defender.fully_heal()

	// =========================================================================
	// 4. AIMED STRIKE: WINDUP, TELEGRAPH, RE-ENTRANCY, STAMINA & M2 HOOK
	// =========================================================================
	attacker.STAPER = 14
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_EXPERT)
	attacker.rmb_intent = aim_rmb
	attacker.zone_selected = BODY_ZONE_CHEST
	attacker.next_move = 0
	attacker.stamina = 0
	defender.cmode = FALSE
	defender.stamina = 0
	defender.last_hit_context = null

	// Re-entrancy & windup timing check (runs concurrently via addtimer)
	reentrant_blocked = FALSE
	mid_windup_active = FALSE
	mid_windup_vuln = FALSE
	var/windup_start = world.time
	addtimer(CALLBACK(src, PROC_REF(probe_windup_reentrancy), attacker, defender, ls), 2)
	ls.attack(defender, attacker)
	var/windup_elapsed = world.time - windup_start
	TEST_ASSERT(windup_elapsed >= AIMED_STRIKE_WINDUP_MIN, "Aimed strike windup must take >= [AIMED_STRIKE_WINDUP_MIN] ds (took [windup_elapsed] ds).")
	TEST_ASSERT(mid_windup_active, "aimed_windup_active must be TRUE during windup.")
	TEST_ASSERT(mid_windup_vuln, "is_aimed_strike_vulnerable() must be TRUE during windup.")
	TEST_ASSERT(reentrant_blocked, "Concurrent re-entrant attack during aimed windup must be blocked.")
	TEST_ASSERT_EQUAL(attacker.aimed_windup_active, FALSE, "aimed_windup_active must clear after completion.")
	TEST_ASSERT_EQUAL(attacker.aimed_strike_executing, FALSE, "aimed_strike_executing must reset to FALSE after completion.")
	TEST_ASSERT_EQUAL(attacker.stamina, 2, "Longsword cut (releasedrain=1) aimed strike must drain 2 stamina (avoiding round(1*1.5)==1 bug).")
	TEST_ASSERT_EQUAL(defender.last_hit_context?.is_aimed_strike, TRUE, "Completed aimed strike must set is_aimed_strike = TRUE on hit context (M2 hook).")
	TEST_ASSERT_EQUAL(attacker.is_aimed_strike_vulnerable(), TRUE, "Attacker must remain vulnerable immediately post-attempt.")

	// Vulnerability window expires after AIMED_STRIKE_VULN_DURATION (1.2 SECONDS)
	sleep(AIMED_STRIKE_VULN_DURATION + 2)
	TEST_ASSERT_EQUAL(attacker.is_aimed_strike_vulnerable(), FALSE, "Vulnerability window must expire after AIMED_STRIKE_VULN_DURATION (1.2s).")

	// =========================================================================
	// 5. AIMED STRIKE INTERRUPTS (DAMAGE, 0-DMG NON-INTERRUPT, DISPLACEMENT)
	// =========================================================================
	// 5a. Real HP damage during windup aborts strike & deals 0 damage to defender
	defender.fully_heal()
	attacker.fully_heal()
	attacker.stamina = 0
	attacker.next_move = 0
	var/def_dmg_before = defender.getBruteLoss()
	var/stam_before_int = attacker.stamina
	addtimer(CALLBACK(src, PROC_REF(interrupt_with_bodypart_dmg), attacker, 8, 0), 2)
	var/int_dmg_res = ls.attack(defender, attacker)
	TEST_ASSERT_EQUAL(int_dmg_res, FALSE, "Taking real HP damage during windup must abort aimed attack.")
	TEST_ASSERT_EQUAL(attacker.aimed_windup_interrupted, "damaged", "Damage interrupt reason must be 'damaged'.")
	TEST_ASSERT_EQUAL(defender.getBruteLoss(), def_dmg_before, "Damaged-interrupted aimed strike must deal 0 damage to target.")
	TEST_ASSERT_EQUAL(attacker.stamina, stam_before_int, "Interrupted windup must not spend release stamina.")
	TEST_ASSERT_EQUAL(attacker.is_aimed_strike_vulnerable(), TRUE, "Interrupted aimed strike must leave vulnerability active.")

	// Also verify adjustFireLoss delta interrupts windup
	sleep(AIMED_STRIKE_VULN_DURATION + 2)
	attacker.fully_heal()
	attacker.stamina = 0
	attacker.next_move = 0
	addtimer(CALLBACK(src, PROC_REF(interrupt_with_fireloss), attacker, 5), 2)
	var/int_fire_res = ls.attack(defender, attacker)
	TEST_ASSERT_EQUAL(int_fire_res, FALSE, "adjustFireLoss > 0 during windup must abort aimed attack.")
	TEST_ASSERT_EQUAL(attacker.aimed_windup_interrupted, "damaged", "adjustFireLoss interrupt reason must be 'damaged'.")

	// 5b. 0-damage fully blocked hit must NOT interrupt windup
	sleep(AIMED_STRIKE_VULN_DURATION + 2)
	attacker.fully_heal()
	attacker.stamina = 0
	attacker.next_move = 0
	defender.fully_heal()
	addtimer(CALLBACK(src, PROC_REF(interrupt_with_bodypart_dmg), attacker, 10, 100), 2) // 100% blocked -> 0 HP loss
	ls.attack(defender, attacker)
	TEST_ASSERT_EQUAL(attacker.aimed_windup_interrupted, null, "0-damage blocked hit must NOT interrupt aimed windup.")
	TEST_ASSERT(defender.getBruteLoss() > 0, "Uninterrupted aimed strike after 0-damage hit must land.")

	// 5c. Attacker displacement aborts windup
	sleep(AIMED_STRIKE_VULN_DURATION + 2)
	defender.fully_heal()
	attacker.stamina = 0
	attacker.next_move = 0
	addtimer(CALLBACK(attacker, TYPE_PROC_REF(/atom/movable, forceMove), west_turf), 2)
	var/int_move_res = ls.attack(defender, attacker)
	TEST_ASSERT_EQUAL(int_move_res, FALSE, "Attacker tile displacement during windup must abort aimed attack.")
	TEST_ASSERT_EQUAL(attacker.aimed_windup_interrupted, "moved", "Attacker displacement reason must be 'moved'.")
	TEST_ASSERT_EQUAL(defender.getBruteLoss(), 0, "Movement-interrupted aimed strike must deal 0 damage.")
	attacker.forceMove(base_turf)
	attacker.setDir(EAST)

	// 5d. Target displacement / out-of-reach aborts windup
	sleep(AIMED_STRIKE_VULN_DURATION + 2)
	defender.fully_heal()
	attacker.stamina = 0
	attacker.next_move = 0
	addtimer(CALLBACK(defender, TYPE_PROC_REF(/atom/movable, forceMove), far_turf), 2)
	var/int_tmove_res = ls.attack(defender, attacker)
	TEST_ASSERT_EQUAL(int_tmove_res, FALSE, "Target displacement during windup must abort aimed attack.")
	TEST_ASSERT_EQUAL(attacker.aimed_windup_interrupted, "target_moved", "Target displacement reason must be 'target_moved'.")
	TEST_ASSERT_EQUAL(defender.getBruteLoss(), 0, "Target-displacement-interrupted aimed strike must deal 0 damage.")
	defender.forceMove(east_turf)
	defender.setDir(WEST)

	// =========================================================================
	// 6. VULNERABILITY PENALTIES ON PARRY & DODGE
	// =========================================================================
	sleep(AIMED_STRIKE_VULN_DURATION + 2)
	attacker.rmb_intent = null
	var/obj/item/rogueweapon/sword/long/def_ls = allocate(/obj/item/rogueweapon/sword/long)
	defender.put_in_hands(def_ls)
	defender.cmode = TRUE
	defender.setDir(WEST)
	set_mob_skill(defender, /datum/skill/combat/swords, SKILL_LEVEL_NOVICE)
	defender.STASTR = 10
	defender.STASPD = 10
	attacker.STASPD = 10
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_EXPERT)

	// Parry trial: normal vs vulnerable
	defender.d_intent = INTENT_PARRY
	defender.aimed_windup_active = FALSE
	defender.aimed_vuln_until = 0
	var/parry_normal = 0
	var/parry_vuln = 0
	for(var/i in 1 to 150)
		defender.stamina = 0
		defender.last_parry = 0
		if(defender.attempt_parry(sword_cut, attacker))
			parry_normal++
	defender.aimed_vuln_until = world.time + 5 SECONDS
	for(var/i in 1 to 150)
		defender.stamina = 0
		defender.last_parry = 0
		if(defender.attempt_parry(sword_cut, attacker))
			parry_vuln++
	TEST_ASSERT(parry_vuln < parry_normal, "Aimed vulnerability must reduce parry success rate (normal=[parry_normal]/150, vuln=[parry_vuln]/150).")

	// Dodge trial: normal vs vulnerable
	defender.d_intent = INTENT_DODGE
	defender.aimed_vuln_until = 0
	var/dodge_normal = 0
	var/dodge_vuln = 0
	for(var/i in 1 to 150)
		if(defender.throwing)
			defender.throwing.finalize(FALSE)
		defender.dodge_sanity = FALSE
		defender.forceMove(east_turf)
		defender.stamina = 0
		defender.last_dodge = 0
		if(defender.attempt_dodge(sword_cut, attacker))
			dodge_normal++
	defender.aimed_vuln_until = world.time + 5 SECONDS
	for(var/i in 1 to 150)
		if(defender.throwing)
			defender.throwing.finalize(FALSE)
		defender.dodge_sanity = FALSE
		defender.forceMove(east_turf)
		defender.stamina = 0
		defender.last_dodge = 0
		if(defender.attempt_dodge(sword_cut, attacker))
			dodge_vuln++
	if(defender.throwing)
		defender.throwing.finalize(FALSE)
	defender.dodge_sanity = FALSE
	defender.forceMove(east_turf)
	defender.aimed_vuln_until = 0
	TEST_ASSERT(dodge_vuln < dodge_normal, "Aimed vulnerability must reduce dodge success rate (normal=[dodge_normal]/150, vuln=[dodge_vuln]/150).")
	defender.dropItemToGround(def_ls, TRUE)

	// =========================================================================
	// 7. AIMED SCALING (SKILL + PER VS MOVEMENT / STAMINA / DEF SKILL)
	// =========================================================================
	attacker.STAPER = 15
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_MASTER)
	defender.cmode = TRUE
	defender.stamina = defender.max_stamina
	defender.last_move_time = 0
	defender.last_sprint_move = 0
	defender.sprinted_tiles = 0
	set_mob_skill(defender, /datum/skill/combat/unarmed, SKILL_LEVEL_NONE)
	var/scale_high_vs_exhausted = get_aimed_strike_scaling(attacker, defender, /datum/skill/combat/swords, ls)

	defender.stamina = 0
	var/scale_high_vs_fresh = get_aimed_strike_scaling(attacker, defender, /datum/skill/combat/swords, ls)
	TEST_ASSERT(scale_high_vs_exhausted > scale_high_vs_fresh, "Exhausted target must yield higher aimed scaling than fresh target.")

	defender.last_move_time = world.time
	var/scale_vs_moving = get_aimed_strike_scaling(attacker, defender, /datum/skill/combat/swords, ls)
	TEST_ASSERT(scale_high_vs_fresh > scale_vs_moving, "Moving target must reduce aimed scaling.")

	defender.m_intent = MOVE_INTENT_RUN
	defender.sprinted_tiles = 2
	defender.last_sprint_move = world.time
	var/scale_vs_sprinting = get_aimed_strike_scaling(attacker, defender, /datum/skill/combat/swords, ls)
	TEST_ASSERT(scale_vs_moving > scale_vs_sprinting, "Sprinting target must further reduce aimed scaling.")

	defender.last_move_time = 0
	defender.last_sprint_move = 0
	defender.sprinted_tiles = 0
	set_mob_skill(defender, /datum/skill/combat/unarmed, SKILL_LEVEL_MASTER)
	var/scale_vs_skilled_def = get_aimed_strike_scaling(attacker, defender, /datum/skill/combat/swords, ls)
	TEST_ASSERT(scale_high_vs_fresh > scale_vs_skilled_def, "Skilled defender must reduce aimed scaling.")

	attacker.STAPER = 8
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_NONE)
	var/scale_low_att = get_aimed_strike_scaling(attacker, defender, /datum/skill/combat/swords, ls)
	TEST_ASSERT(scale_vs_skilled_def > scale_low_att, "Lower attacker skill + PER must reduce aimed scaling.")

	// Verify calculate_gap_chance reflects aimed scaling
	defender.equip_to_slot_or_del(allocate(/obj/item/clothing/suit/roguetown/armor/plate), SLOT_ARMOR)
	attacker.rmb_intent = aim_rmb
	attacker.STAPER = 15
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_MASTER)
	defender.stamina = defender.max_stamina
	set_mob_skill(defender, /datum/skill/combat/unarmed, SKILL_LEVEL_NONE)
	var/gap_strong_aim = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, ls, sword_cut, TRUE)
	attacker.STAPER = 8
	set_mob_skill(attacker, /datum/skill/combat/swords, SKILL_LEVEL_NONE)
	defender.stamina = 0
	set_mob_skill(defender, /datum/skill/combat/unarmed, SKILL_LEVEL_MASTER)
	var/gap_weak_aim = defender.calculate_gap_chance(BODY_ZONE_CHEST, "stab", ARMOR_RIGIDITY_PLATE, attacker, ls, sword_cut, TRUE)
	TEST_ASSERT(gap_strong_aim > gap_weak_aim, "Aimed gap chance must scale up with attacker skill+PER and down with defender stamina/skill.")

	// =========================================================================
	// 8. WEAPON RESTRICTIONS, CLEAVE BLOCK & NPC FALLBACK
	// =========================================================================
	var/obj/item/rogueweapon/huntingknife/idagger/steel/rondel/t_rondel = allocate(/obj/item/rogueweapon/huntingknife/idagger/steel/rondel)
	var/obj/item/rogueweapon/spear/t_spear = allocate(/obj/item/rogueweapon/spear)
	var/obj/item/rogueweapon/estoc/t_estoc = allocate(/obj/item/rogueweapon/estoc)
	var/obj/item/rogueweapon/halberd/t_halberd = allocate(/obj/item/rogueweapon/halberd)
	var/obj/item/rogueweapon/eaglebeak/t_eaglebeak = allocate(/obj/item/rogueweapon/eaglebeak)
	var/obj/item/rogueweapon/katar/t_katar = allocate(/obj/item/rogueweapon/katar)
	TEST_ASSERT(ls.can_aimed_strike(), "Sword must allow aimed strike.")
	TEST_ASSERT(t_rondel.can_aimed_strike(), "Rondel/dagger (even with is_tool=TRUE) must allow aimed strike.")
	TEST_ASSERT(t_spear.can_aimed_strike(), "Spear must allow aimed strike.")
	TEST_ASSERT(t_estoc.can_aimed_strike(), "Estoc must allow aimed strike.")
	TEST_ASSERT(t_halberd.can_aimed_strike(), "Halberd must allow aimed strike.")
	TEST_ASSERT(t_eaglebeak.can_aimed_strike(), "Eaglebeak must allow aimed strike.")
	TEST_ASSERT(t_katar.can_aimed_strike(), "Katar must allow aimed strike.")

	// Disallowed intents on eligible weapons (cleave, blunt/mordhau, peel)
	var/obj/item/rogueweapon/greatsword/t_gs = allocate(/obj/item/rogueweapon/greatsword)
	var/datum/intent/gs_cleave = new /datum/intent/sword/cut/zwei/cleave()
	var/datum/intent/mordhau_int = new /datum/intent/sword/strike/mordhau()
	var/datum/intent/peel_int = new /datum/intent/sword/peel()
	allocated += list(gs_cleave, mordhau_int, peel_int)
	TEST_ASSERT_EQUAL(t_gs.can_aimed_strike(gs_cleave), FALSE, "Cleave intent must be rejected for aimed strike.")
	TEST_ASSERT_EQUAL(ls.can_aimed_strike(mordhau_int), FALSE, "Blunt/Mordhau intent must be rejected for aimed strike.")
	TEST_ASSERT_EQUAL(ls.can_aimed_strike(peel_int), FALSE, "Peel intent must be rejected for aimed strike.")

	// Disallowed weapon classes
	var/list/disallowed_types = list(
		/obj/item/rogueweapon/mace,
		/obj/item/rogueweapon/stoneaxe,
		/obj/item/rogueweapon/flail,
		/obj/item/rogueweapon/whip,
		/obj/item/rogueweapon/scythe,
		/obj/item/rogueweapon/sword/stone,
		/obj/item/rogueweapon/huntingknife/cleaver,
	)
	for(var/bad_type in disallowed_types)
		var/obj/item/bad_w = allocate(bad_type)
		TEST_ASSERT_EQUAL(bad_w.can_aimed_strike(), FALSE, "[bad_type] must NOT allow aimed strike.")

	// Live rejection on mace & unarmed INTENT_HARM
	defender.fully_heal()
	attacker.dropItemToGround(ls, TRUE)
	attacker.put_in_hands(vanilla_mace)
	select_intent_type(attacker, /datum/intent/mace/strike)
	attacker.rmb_intent = aim_rmb
	attacker.stamina = 0
	var/mace_rej = vanilla_mace.attack(defender, attacker)
	TEST_ASSERT_EQUAL(mace_rej, FALSE, "Mace aimed strike must be rejected when REALISTIC_COMBAT is TRUE.")
	TEST_ASSERT_EQUAL(defender.getBruteLoss(), 0, "Rejected mace aimed strike must deal 0 damage.")
	TEST_ASSERT_EQUAL(attacker.stamina, 0, "Rejected mace aimed strike must spend 0 stamina.")

	// Unarmed INTENT_HARM rejection
	attacker.dropItemToGround(vanilla_mace, TRUE)
	select_intent_type(attacker, /datum/intent/unarmed/punch)
	attacker.UnarmedAttack(defender, TRUE)
	TEST_ASSERT_EQUAL(defender.getBruteLoss(), 0, "Unarmed aimed strike must be rejected with 0 damage.")

	// NPC fallback: NPC with rmb_intent/aimed holding disallowed mace swaps off aimed instead of softlocking
	defender.cmode = FALSE
	defender.fully_heal()
	var/mob/living/carbon/human/consistent/npc_att = allocate(/mob/living/carbon/human/consistent, base_turf)
	npc_att.setDir(EAST)
	npc_att.possible_rmb_intents = list(/datum/rmb_intent/strong, /datum/rmb_intent/aimed)
	npc_att.rmb_intent = new /datum/rmb_intent/aimed()
	allocated += npc_att.rmb_intent
	npc_att.put_in_hands(vanilla_mace)
	vanilla_mace.attack_self(npc_att) // wields mace so make_grab_chance branch is bypassed deterministically
	npc_att.next_move = 0
	npc_att.do_best_melee_attack(defender)
	TEST_ASSERT(!istype(npc_att.rmb_intent, /datum/rmb_intent/aimed), "NPC holding ineligible weapon must swap off rmb_intent/aimed.")
	TEST_ASSERT(defender.getBruteLoss() > 0, "NPC after fallback must successfully land its attack.")
	npc_att.dropItemToGround(vanilla_mace, TRUE)
	defender.fully_heal()

	// =========================================================================
	// 9. HELMETS, VISORS, FOV, STAMINA REGEN & CIVILIAN BALANCE
	// =========================================================================
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent, far_turf)
	wearer.set_species(/datum/species/human/northern)

	// 9a. Duplicate ComponentInitialize fix on sallet/visored
	var/obj/item/clothing/head/roguetown/helmet/sallet/visored/sallet_v = allocate(/obj/item/clothing/head/roguetown/helmet/sallet/visored)
	TEST_ASSERT(length(sallet_v.GetComponents(/datum/component/armour_filtering/positive)) >= 1, "sallet/visored must retain armour_filtering/positive.")
	TEST_ASSERT(sallet_v.GetComponent(/datum/component/adjustable_clothing), "sallet/visored must retain adjustable_clothing.")

	// 9b. Closed visored helmets: protection, FOV, stamina regen
	var/list/visored_types = list(
		/obj/item/clothing/head/roguetown/helmet/heavy/knight,
		/obj/item/clothing/head/roguetown/helmet/heavy,
		/obj/item/clothing/head/roguetown/helmet/sallet/visored,
		/obj/item/clothing/head/roguetown/helmet/bascinet/pigface,
		/obj/item/clothing/head/roguetown/helmet/blacksteel/modern/armet,
	)
	for(var/vtype in visored_types)
		var/obj/item/clothing/head/roguetown/helmet/vhelm = allocate(vtype)
		wearer.equip_to_slot_or_del(vhelm, SLOT_HEAD)
		wearer.update_fov_angles()
		TEST_ASSERT_EQUAL(is_visor_closed(wearer), TRUE, "[vtype] must report is_visor_closed() == TRUE when closed.")
		TEST_ASSERT_EQUAL(wearer.fovangle & HELMET_VISOR_CLOSED_FOV, HELMET_VISOR_CLOSED_FOV, "[vtype] closed must apply HELMET_VISOR_CLOSED_FOV.")
		var/list/eye_layers = wearer.get_layered_armor(BODY_ZONE_PRECISE_R_EYE, "slash")
		TEST_ASSERT_EQUAL(eye_layers["outer"], vhelm, "[vtype] closed must cover EYES subzone.")
		wearer.dropItemToGround(vhelm, TRUE)

	// 9c. Open visor restores face exposure, FOV, stamina regen; on_drop closes visor
	wearer.equip_to_slot_or_del(knight_helm, SLOT_HEAD)
	wearer.update_fov_angles()
	wearer.stamina = 60
	wearer.last_fatigued = 0
	wearer.update_stamina()
	var/stam_closed = wearer.stamina // 60 -> less regen (0.75x)

	knight_helm.attack_right(wearer) // open visor
	TEST_ASSERT_EQUAL(is_visor_closed(wearer), FALSE, "Opening knight visor must set is_visor_closed() == FALSE.")
	TEST_ASSERT_EQUAL(wearer.fovangle & HELMET_VISOR_CLOSED_FOV, 0, "Opening knight visor must clear HELMET_VISOR_CLOSED_FOV.")
	var/list/open_eye = wearer.get_layered_armor(BODY_ZONE_PRECISE_R_EYE, "slash")
	var/list/open_head = wearer.get_layered_armor(BODY_ZONE_HEAD, "slash")
	TEST_ASSERT_EQUAL(open_eye["outer"], null, "Open visor must expose EYES subzone.")
	TEST_ASSERT_EQUAL(open_head["outer"], knight_helm, "Open visor must still cover BODY_ZONE_HEAD.")
	wearer.stamina = 60
	wearer.last_fatigued = 0
	wearer.update_stamina()
	var/stam_open = wearer.stamina // 60 -> full regen (more fatigue removed -> lower stamina number)
	TEST_ASSERT(stam_closed > stam_open, "Closed visor must regenerate less stamina than open visor (closed_rem=[stam_closed], open_rem=[stam_open]).")

	// on_drop fix: dropping an opened visored helmet must reset toggled_open = FALSE & update FOV
	var/datum/component/adjustable_clothing/knight_adj = knight_helm.GetComponent(/datum/component/adjustable_clothing)
	TEST_ASSERT_EQUAL(knight_adj.toggled_open, TRUE, "Knight helm visor must be open before drop test.")
	wearer.dropItemToGround(knight_helm, TRUE)
	TEST_ASSERT_EQUAL(knight_adj.toggled_open, FALSE, "Dropping open helmet must reset toggled_open = FALSE (on_drop fix).")

	// 9d. Civilian & open headgear immunity
	var/list/civilian_and_open = list(
		/obj/item/clothing/head/roguetown/strawhat,
		/obj/item/clothing/head/roguetown/puritan/armored,
		/obj/item/clothing/head/roguetown/roguehood,
		/obj/item/clothing/head/roguetown/veiled,
		/obj/item/clothing/head/roguetown/helmet/kettle,
		/obj/item/clothing/head/roguetown/helmet/skullcap,
		/obj/item/clothing/head/roguetown/helmet/bascinet,
		/obj/item/clothing/head/roguetown/helmet/heavy/kabuto,
	)
	wearer.stamina = 60
	wearer.last_fatigued = 0
	wearer.update_stamina()
	var/bare_stam_after = wearer.stamina
	for(var/htype in civilian_and_open)
		var/obj/item/clothing/head/ch = allocate(htype)
		wearer.equip_to_slot_or_del(ch, SLOT_HEAD)
		wearer.update_fov_angles()
		TEST_ASSERT_EQUAL(is_visor_closed(wearer), FALSE, "[htype] must NEVER trigger is_visor_closed().")
		var/expected_fov = initial(wearer.fovangle) | (ch.block2add ? ch.block2add : 0)
		TEST_ASSERT_EQUAL(wearer.fovangle, expected_fov, "[htype] must not suffer extra visor FOV penalty.")
		wearer.stamina = 60
		wearer.last_fatigued = 0
		wearer.update_stamina()
		TEST_ASSERT_EQUAL(wearer.stamina, bare_stam_after, "[htype] must not suffer visor stamina regen penalty.")
		wearer.dropItemToGround(ch, TRUE)

	var/obj/item/clothing/neck/roguetown/chaincoif/coif = allocate(/obj/item/clothing/neck/roguetown/chaincoif)
	wearer.equip_to_slot_or_del(coif, SLOT_NECK)
	TEST_ASSERT_EQUAL(is_visor_closed(wearer), FALSE, "chaincoif on neck must not trigger is_visor_closed().")
	wearer.dropItemToGround(coif, TRUE)

	var/obj/item/clothing/mask/rogue/shepherd/smask = allocate(/obj/item/clothing/mask/rogue/shepherd)
	wearer.equip_to_slot_or_del(smask, SLOT_WEAR_MASK)
	TEST_ASSERT_EQUAL(is_visor_closed(wearer), FALSE, "shepherd mask must not trigger is_visor_closed().")
	wearer.dropItemToGround(smask, TRUE)
