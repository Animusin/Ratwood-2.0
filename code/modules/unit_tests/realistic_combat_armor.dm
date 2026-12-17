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
	TEST_ASSERT_EQUAL(ARMOR_IS_SOFT(0), FALSE, "ARMOR_IS_SOFT(0) must be FALSE.")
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
	var/obj/item/clothing/suit/roguetown/armor/plate/elven_plate/light/rig_elven_light = allocate(/obj/item/clothing/suit/roguetown/armor/plate/elven_plate/light)
	var/obj/item/clothing/head/roguetown/helmet/heavy/elven_helm/rig_elven_helm = allocate(/obj/item/clothing/head/roguetown/helmet/heavy/elven_helm)
	var/obj/item/clothing/head/roguetown/helmet/heavy/elven_helm/druidic/rig_elven_druidic = allocate(/obj/item/clothing/head/roguetown/helmet/heavy/elven_helm/druidic)
	var/obj/item/clothing/head/roguetown/puritan/armored/rig_puritan = allocate(/obj/item/clothing/head/roguetown/puritan/armored)
	var/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/upgraded/rig_warden = allocate(/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/upgraded)
	var/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/melee/rig_warden_melee = allocate(/obj/item/clothing/suit/roguetown/armor/leather/studded/warden/melee)
	var/obj/item/clothing/suit/roguetown/armor/kurche/rig_kurche = allocate(/obj/item/clothing/suit/roguetown/armor/kurche)
	var/obj/item/clothing/suit/roguetown/armor/brigandine/heartfelt/rig_heartfelt = allocate(/obj/item/clothing/suit/roguetown/armor/brigandine/heartfelt)
	var/obj/item/clothing/suit/roguetown/armor/brigandine/light/rig_brig_light = allocate(/obj/item/clothing/suit/roguetown/armor/brigandine/light)
	var/obj/item/clothing/suit/roguetown/armor/brigandine/captain/rig_brig_cap = allocate(/obj/item/clothing/suit/roguetown/armor/brigandine/captain)
	var/obj/item/clothing/suit/roguetown/armor/brigandine/hammerhold/rig_brig_gronn = allocate(/obj/item/clothing/suit/roguetown/armor/brigandine/hammerhold)
	var/obj/item/clothing/suit/roguetown/armor/brigandine/agha/rig_brig_agha = allocate(/obj/item/clothing/suit/roguetown/armor/brigandine/agha)
	var/obj/item/clothing/under/roguetown/splintlegs/rig_splintlegs = allocate(/obj/item/clothing/under/roguetown/splintlegs)
	var/obj/item/clothing/wrists/roguetown/splintarms/rig_splintarms = allocate(/obj/item/clothing/wrists/roguetown/splintarms)
	var/obj/item/clothing/gloves/roguetown/otavan/psygloves/rig_psygloves = allocate(/obj/item/clothing/gloves/roguetown/otavan/psygloves)
	var/obj/item/clothing/neck/roguetown/gorget/cursed_collar/rig_collar = allocate(/obj/item/clothing/neck/roguetown/gorget/cursed_collar)
	var/obj/item/clothing/suit/roguetown/shirt/rig_shirt = allocate(/obj/item/clothing/suit/roguetown/shirt)

	TEST_ASSERT_EQUAL(rig_plate.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Plate must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_brig.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Brigandine must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_brig.blocksound, PLATEHIT, "Brigandine must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_heartfelt.blocksound, PLATEHIT, "Heartfelt brigandine must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_brig_light.blocksound, PLATEHIT, "Light brigandine must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_brig_cap.blocksound, PLATEHIT, "Captain brigandine must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_splintlegs.blocksound, PLATEHIT, "Splintlegs must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_splintarms.blocksound, PLATEHIT, "Splintarms must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_kurche.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Kurche must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_kurche.blocksound, PLATEHIT, "Kurche must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_brig_gronn.get_armor_rigidity(), ARMOR_RIGIDITY_MAILLE, "Byrine hauberk (gronn) must be ARMOR_RIGIDITY_MAILLE.")
	TEST_ASSERT_EQUAL(rig_brig_gronn.blocksound, CHAINHIT, "Byrine hauberk (gronn) must use CHAINHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_brig_agha.get_armor_rigidity(), ARMOR_RIGIDITY_REINFORCED_LEATHER, "Agha scale must be ARMOR_RIGIDITY_REINFORCED_LEATHER.")
	TEST_ASSERT_EQUAL(rig_brig_agha.blocksound, SOFTHIT, "Agha scale must use SOFTHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_mail.get_armor_rigidity(), ARMOR_RIGIDITY_MAILLE, "Chainmail must be ARMOR_RIGIDITY_MAILLE.")
	TEST_ASSERT_EQUAL(rig_gamb.get_armor_rigidity(), ARMOR_RIGIDITY_GAMBESON, "Gambeson must be ARMOR_RIGIDITY_GAMBESON.")
	TEST_ASSERT_EQUAL(rig_leath.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Leather armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_psygloves.get_armor_rigidity(), ARMOR_RIGIDITY_THICK_LEATHER, "Psydonic leather gloves must be ARMOR_RIGIDITY_THICK_LEATHER.")
	TEST_ASSERT_EQUAL(rig_inq.get_armor_rigidity(), ARMOR_RIGIDITY_REINFORCED_LEATHER, "Unarmored inqcoat must be ARMOR_RIGIDITY_REINFORCED_LEATHER.")
	TEST_ASSERT_EQUAL(rig_inq.blocksound, SOFTHIT, "Unarmored inqcoat must use SOFTHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_inqa.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Armored inqcoat must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_inqa.blocksound, PLATEHIT, "Armored inqcoat must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_elven.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Wood elven_plate must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_elven_light.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Wood elven_plate/light must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_elven_helm.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Wood elven_helm must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_elven_druidic.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Wood elven_helm/druidic must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT(islist(rig_elven.blocksound) && ('sound/combat/hits/onwood/woodimpact (1).ogg' in rig_elven.blocksound), "Wood elven_plate must use woodimpact blocksound.")
	TEST_ASSERT(islist(rig_elven_helm.blocksound) && ('sound/combat/hits/onwood/woodimpact (1).ogg' in rig_elven_helm.blocksound), "Wood elven_helm must use woodimpact blocksound.")
	TEST_ASSERT_EQUAL(rig_puritan.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Puritan armored hat must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_warden.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Warden upgraded brigandine must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_warden.blocksound, PLATEHIT, "Warden upgraded brigandine must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_warden_melee.blocksound, PLATEHIT, "Warden melee cuirass must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_collar.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Cursed collar must be ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(rig_collar.blocksound, CHAINHIT, "Cursed collar must use CHAINHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_shirt.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Plain shirt must be ARMOR_RIGIDITY_NONE.")

	var/obj/item/clothing/head/roguetown/helmet/bandana/rig_bandana = allocate(/obj/item/clothing/head/roguetown/helmet/bandana)
	var/obj/item/clothing/head/roguetown/helmet/tricorn/rig_tricorn = allocate(/obj/item/clothing/head/roguetown/helmet/tricorn)
	var/obj/item/clothing/head/roguetown/helmet/tricorn/skull/rig_tricorn_skull = allocate(/obj/item/clothing/head/roguetown/helmet/tricorn/skull)
	var/obj/item/clothing/head/roguetown/helmet/tricorn/lucky/rig_tricorn_lucky = allocate(/obj/item/clothing/head/roguetown/helmet/tricorn/lucky)
	var/obj/item/clothing/head/inqarticles/blackbag/rig_blackbag = allocate(/obj/item/clothing/head/inqarticles/blackbag)
	var/obj/item/clothing/suit/roguetown/armor/skin_armor/werewolf_skin/rig_wwolf = allocate(/obj/item/clothing/suit/roguetown/armor/skin_armor/werewolf_skin)
	var/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/rig_gnoll = allocate(/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor)
	var/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/impure/rig_gnoll_imp = allocate(/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/impure)
	var/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/knight/rig_gnoll_kni = allocate(/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/knight)
	var/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/shaman/rig_gnoll_sha = allocate(/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/shaman)
	var/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/templar/rig_gnoll_tem = allocate(/obj/item/clothing/suit/roguetown/armor/regenerating/skin/gnoll_armor/templar)
	var/obj/item/clothing/suit/roguetown/armor/skin_armor/harpy_skin/rig_harpy = allocate(/obj/item/clothing/suit/roguetown/armor/skin_armor/harpy_skin)
	var/obj/item/clothing/wrists/roguetown/splintarms/iron/rig_splint_iron = allocate(/obj/item/clothing/wrists/roguetown/splintarms/iron)
	var/obj/item/clothing/suit/roguetown/armor/chainmail/hauberk/ornate/rig_hauberk_ornate = allocate(/obj/item/clothing/suit/roguetown/armor/chainmail/hauberk/ornate)
	var/obj/item/clothing/under/roguetown/chainlegs/captain/rig_chainlegs_cap = allocate(/obj/item/clothing/under/roguetown/chainlegs/captain)
	var/obj/item/clothing/head/roguetown/helmet/coppercap/rig_coppercap = allocate(/obj/item/clothing/head/roguetown/helmet/coppercap)
	var/obj/item/clothing/mask/rogue/skullmask/rig_skullmask = allocate(/obj/item/clothing/mask/rogue/skullmask)

	TEST_ASSERT_EQUAL(rig_bandana.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Bandana must be ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT(rig_tricorn.get_armor_rigidity() <= ARMOR_RIGIDITY_CLOTH_LEATHER, "Tricorn must be <= ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_tricorn.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Tricorn must be ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(rig_tricorn_skull.get_armor_rigidity(), ARMOR_RIGIDITY_NONE, "Tricorn/skull must be ARMOR_RIGIDITY_NONE.")
	TEST_ASSERT_EQUAL(rig_tricorn_lucky.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Tricorn/lucky must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT(rig_blackbag.get_armor_rigidity() < ARMOR_RIGIDITY_MAILLE, "Blackbag must be < ARMOR_RIGIDITY_MAILLE.")
	TEST_ASSERT_EQUAL(rig_wwolf.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Werewolf skin must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_gnoll.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Gnoll armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_gnoll_imp.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Gnoll impure armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_gnoll_kni.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Gnoll knight armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_gnoll_sha.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Gnoll shaman armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_gnoll_tem.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Gnoll templar armor must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_harpy.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Harpy skin must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_splint_iron.get_armor_rigidity(), ARMOR_RIGIDITY_REINFORCED_LEATHER, "Splintarms/iron must be ARMOR_RIGIDITY_REINFORCED_LEATHER.")
	TEST_ASSERT_EQUAL(rig_splint_iron.blocksound, SOFTHIT, "Splintarms/iron must use SOFTHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_hauberk_ornate.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Hauberk/ornate must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_hauberk_ornate.blocksound, PLATEHIT, "Hauberk/ornate must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_chainlegs_cap.get_armor_rigidity(), ARMOR_RIGIDITY_PLATE, "Chainlegs/captain must be ARMOR_RIGIDITY_PLATE.")
	TEST_ASSERT_EQUAL(rig_chainlegs_cap.blocksound, PLATEHIT, "Chainlegs/captain must use PLATEHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_coppercap.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Coppercap must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_coppercap.blocksound, SOFTHIT, "Coppercap must use SOFTHIT blocksound.")
	TEST_ASSERT_EQUAL(rig_skullmask.get_armor_rigidity(), ARMOR_RIGIDITY_CLOTH_LEATHER, "Skullmask must be ARMOR_RIGIDITY_CLOTH_LEATHER.")
	TEST_ASSERT_EQUAL(rig_skullmask.blocksound, SOFTHIT, "Skullmask must use SOFTHIT blocksound.")

	// 1b. Neck metallic-inner promotion & armorhood peel preservation
	var/mob/living/carbon/human/consistent/layer_tester = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	layer_tester.set_species(/datum/species/human/northern)
	var/obj/item/clothing/head/roguetown/helmet/leather/armorhood/test_hood = allocate(/obj/item/clothing/head/roguetown/helmet/leather/armorhood)
	var/obj/item/clothing/neck/roguetown/bevor/test_bevor = allocate(/obj/item/clothing/neck/roguetown/bevor)
	layer_tester.equip_to_slot_or_del(test_hood, SLOT_HEAD)
	layer_tester.equip_to_slot_or_del(test_bevor, SLOT_NECK)
	var/list/neck_layers = layer_tester.get_layered_armor(BODY_ZONE_PRECISE_NECK, "slash")
	TEST_ASSERT_EQUAL(neck_layers["outer"], test_bevor, "Metallic bevor must promote to outer layer over soft armorhood on NECK.")
	TEST_ASSERT_EQUAL(neck_layers["under"], test_hood, "Soft armorhood must demote to underlayer beneath bevor on NECK.")

	layer_tester.equip_to_slot_or_del(rig_leath, SLOT_ARMOR)
	layer_tester.equip_to_slot_or_del(rig_gamb, SLOT_SHIRT)
	var/list/chest_layers = layer_tester.get_layered_armor(BODY_ZONE_CHEST, "blunt")
	TEST_ASSERT_EQUAL(chest_layers["outer"], rig_leath, "Leather outer must NOT swap with gambeson underlayer.")
	TEST_ASSERT_EQUAL(chest_layers["under"], rig_gamb, "Gambeson must remain underlayer beneath leather outer.")

	test_hood.peel_count = test_hood.peel_threshold
	test_hood.peel_coverage(BODY_ZONE_PRECISE_R_EYE, 1, layer_tester)
	TEST_ASSERT(!(test_hood.body_parts_covered_dynamic & RIGHT_EYE), "Peel must remove RIGHT_EYE from armorhood dynamic coverage.")
	TEST_ASSERT(test_hood.peeled_parts & RIGHT_EYE, "Peel must record RIGHT_EYE in peeled_parts.")
	test_hood.attack_right(layer_tester) // open
	test_hood.attack_right(layer_tester) // close
	TEST_ASSERT(!(test_hood.body_parts_covered_dynamic & RIGHT_EYE), "AdjustClothes open->close must preserve peeled RIGHT_EYE coverage.")
	test_hood.repair_coverage()
	TEST_ASSERT(test_hood.body_parts_covered_dynamic & RIGHT_EYE, "repair_coverage() must restore peeled RIGHT_EYE coverage.")
	TEST_ASSERT_EQUAL(test_hood.peeled_parts, NONE, "repair_coverage() must clear peeled_parts.")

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
	defender.stamina = 0
	defender.dna.species.spec_attacked_by(ls, attacker, chest_bp, vanilla_cut, defender, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(defender.last_hit_context), "last_hit_context must remain null when REALISTIC_COMBAT is FALSE (slash).")
	TEST_ASSERT(isnull(defender.active_hit_context), "active_hit_context must remain null when REALISTIC_COMBAT is FALSE (slash).")
	TEST_ASSERT_EQUAL(defender.stamina, 0, "Vanilla slash must not add realistic armor stamina drain.")

	var/datum/intent/vanilla_stab = select_intent_type(attacker, /datum/intent/sword/thrust)
	TEST_ASSERT(vanilla_stab, "Longsword must have thrust intent.")
	defender.dna.species.spec_attacked_by(ls, attacker, chest_bp, vanilla_stab, defender, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(defender.last_hit_context), "last_hit_context must remain null when REALISTIC_COMBAT is FALSE (stab).")
	TEST_ASSERT(isnull(defender.active_hit_context), "active_hit_context must remain null when REALISTIC_COMBAT is FALSE (stab).")

	var/datum/intent/vanilla_blunt = select_intent_type(attacker, /datum/intent/sword/strike)
	TEST_ASSERT(vanilla_blunt, "Longsword must have strike intent.")
	defender.dna.species.spec_attacked_by(ls, attacker, chest_bp, vanilla_blunt, defender, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(defender.last_hit_context), "last_hit_context must remain null when REALISTIC_COMBAT is FALSE (blunt).")
	TEST_ASSERT_EQUAL(defender.stamina, 0, "Vanilla blunt must not add realistic stamina drain.")

	var/obj/projectile/bullet/reusable/bolt/heavyblunt/van_hblunt = allocate(/obj/projectile/bullet/reusable/bolt/heavyblunt)
	TEST_ASSERT_EQUAL(van_hblunt.flag, "piercing", "heavyblunt bolt must retain vanilla flag == piercing.")
	TEST_ASSERT_EQUAL(van_hblunt.armor_penetration, PEN_HEAVY, "heavyblunt bolt must retain vanilla armor_penetration == PEN_HEAVY.")
	defender.bullet_act(van_hblunt, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(defender.last_hit_context), "Vanilla bullet_act must not create last_hit_context.")
	qdel(van_hblunt)
	van_hblunt = null

	var/obj/item/rogueweapon/sword/long/fencerguy/van_fencer = allocate(/obj/item/rogueweapon/sword/long/fencerguy)
	TEST_ASSERT(van_fencer, "Fencer sword must allocate cleanly.")
	var/mob/living/carbon/human/consistent/mail_crit_tester = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, WEST))
	mail_crit_tester.set_species(/datum/species/human/northern)
	mail_crit_tester.equip_to_slot_or_del(rig_mail, SLOT_ARMOR)
	TEST_ASSERT(mail_crit_tester.checkcritarmor(BODY_ZONE_CHEST, BCLASS_HALFSWORD), "Vanilla checkcritarmor must treat BCLASS_HALFSWORD as blocked by BCLASS_STAB in chainmail prevent_crits.")
	attacker.dna.species.kicked(attacker, defender)
	TEST_ASSERT(isnull(defender.last_hit_context), "Vanilla kicked must not create last_hit_context.")

	// 3. Enable REALISTIC_COMBAT = TRUE
	TEST_ASSERT(CONFIG_SET(flag/realistic_combat, TRUE), "Must enable realistic_combat for realism tests.")

	// Same zone, input, and penetration. Check actual resolved damage, including
	// the secondary damage channel on blocked slashes, with and without padding.
	for(var/padded in list(FALSE, TRUE))
		var/previous_blunt
		var/previous_slash
		for(var/suit_type in list(/obj/item/clothing/suit/roguetown/armor/leather/heavy/direbear, /obj/item/clothing/suit/roguetown/armor/plate/full, /obj/item/clothing/suit/roguetown/armor/plate/full/fluted))
			var/mob/living/carbon/human/consistent/target = allocate(/mob/living/carbon/human/consistent)
			target.set_species(/datum/species/human/northern)
			target.equip_to_slot_or_del(new suit_type(target), SLOT_ARMOR, TRUE)
			TEST_ASSERT(istype(target.wear_armor, suit_type), "Missing test armor [suit_type].")
			if(padded)
				target.equip_to_slot_or_del(new /obj/item/clothing/suit/roguetown/armor/gambeson(target), SLOT_SHIRT, TRUE)
			var/blunt = 40 - target.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "blunt", 40, 0, BCLASS_BLUNT)
			target.clear_active_hit_context()
			target.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "slash", 40, 0, BCLASS_CUT)
			var/slash = target.active_hit_context.converted_blunt_damage
			target.clear_active_hit_context()
			if(!isnull(previous_blunt))
				TEST_ASSERT(blunt > 0 && blunt < previous_blunt, "Higher grade [suit_type] must reduce transmitted impact with padding=[padded].")
				TEST_ASSERT(slash > 0 && slash < previous_slash, "Higher grade [suit_type] must reduce converted damage with padding=[padded].")
				var/gap_block = target.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 40, 0, BCLASS_STAB, force_gap = TRUE)
				TEST_ASSERT(target.active_hit_context.is_gap_hit, "Forced gap must bypass the outer suit.")
				TEST_ASSERT(padded ? (gap_block > 0 && gap_block < 40) : gap_block == 0, "A gap at 40 should partially test padding and bypass unlined plate.")
				target.clear_active_hit_context()
			previous_blunt = blunt
			previous_slash = slash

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

	attacker.adjust_skillrank_up_to(/datum/skill/combat/swords, SKILL_LEVEL_JOURNEYMAN, TRUE)
	ls.rmb_self(attacker)
	TEST_ASSERT(ls.altgripped, "rmb_self must engage altgripped on longsword.")
	attacker.update_a_intents() // Verifies mob_helpers.dm checks altgripped before wielded
	var/datum/intent/mordhau_intent = select_intent_type(attacker, /datum/intent/sword/strike/bash/mordhau)
	TEST_ASSERT(mordhau_intent, "Mordhau intent must be present in longsword first altgrip.")
	TEST_ASSERT_EQUAL(mordhau_intent.blade_class, BCLASS_BLUNT, "Mordhau intent must use BCLASS_BLUNT.")
	TEST_ASSERT_EQUAL(mordhau_intent.item_d_type, "blunt", "Mordhau intent must use blunt d_type.")
	ls.rmb_self(attacker)
	TEST_ASSERT(ls.altgripped, "Second rmb_self must cycle longsword to half-sword altgrip.")
	attacker.update_a_intents()
	var/datum/intent/halfsword_intent = select_intent_type(attacker, /datum/intent/sword/thrust/long/halfsword)
	TEST_ASSERT(halfsword_intent, "Half-sword intent must be present in longsword half-sword altgrip.")
	TEST_ASSERT_EQUAL(halfsword_intent.blade_class, BCLASS_HALFSWORD, "Half-sword intent must use BCLASS_HALFSWORD.")
	TEST_ASSERT_EQUAL(halfsword_intent.item_d_type, "stab", "Half-sword intent must use stab d_type.")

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

	// No-alt-grip outliers must not crash or gain half-sword/mordhau
	var/obj/item/rogueweapon/greatsword/elvish/elf_gs = allocate(/obj/item/rogueweapon/greatsword/elvish)
	TEST_ASSERT(!(null in elf_gs.get_effective_alt_intents()), "greatsword/elvish must never emit null in get_effective_alt_intents().")
	TEST_ASSERT_EQUAL(elf_gs.can_halfsword, FALSE, "greatsword/elvish must have can_halfsword == FALSE.")
	TEST_ASSERT_EQUAL(elf_gs.can_mordhau, FALSE, "greatsword/elvish must have can_mordhau == FALSE.")
	TEST_ASSERT(!length(elf_gs.get_effective_alt_intents()), "greatsword/elvish must have empty effective alt intents.")
	attacker.put_in_hands(elf_gs)
	elf_gs.rmb_self(attacker)
	attacker.update_a_intents()
	TEST_ASSERT_EQUAL(elf_gs.altgripped, FALSE, "greatsword/elvish must not enter altgripped.")
	attacker.dropItemToGround(elf_gs, TRUE)

	var/obj/item/rogueweapon/sword/long/elf/stalker/drow_sabre = allocate(/obj/item/rogueweapon/sword/long/elf/stalker)
	TEST_ASSERT_EQUAL(drow_sabre.can_halfsword, FALSE, "drow greatsabre must have can_halfsword == FALSE.")
	TEST_ASSERT_EQUAL(drow_sabre.can_mordhau, FALSE, "drow greatsabre must have can_mordhau == FALSE.")
	TEST_ASSERT(!length(drow_sabre.get_effective_alt_intents()), "drow greatsabre must have empty effective alt intents.")
	attacker.put_in_hands(drow_sabre)
	drow_sabre.rmb_self(attacker)
	attacker.update_a_intents()
	TEST_ASSERT_EQUAL(drow_sabre.altgripped, FALSE, "drow greatsabre must not enter altgripped.")
	attacker.dropItemToGround(drow_sabre, TRUE)

	var/obj/item/rogueweapon/sword/silver/decorated/khadga = allocate(/obj/item/rogueweapon/sword/silver/decorated)
	TEST_ASSERT_EQUAL(khadga.can_halfsword, FALSE, "decorated silver khadga must have can_halfsword == FALSE.")
	TEST_ASSERT_EQUAL(khadga.can_mordhau, FALSE, "decorated silver khadga must have can_mordhau == FALSE.")

	var/obj/item/rogueweapon/sword/silver/silver_sw = allocate(/obj/item/rogueweapon/sword/silver)
	TEST_ASSERT_EQUAL(silver_sw.can_halfsword, TRUE, "Standard silver arming sword must keep can_halfsword == TRUE.")
	TEST_ASSERT_EQUAL(silver_sw.can_mordhau, TRUE, "Standard silver arming sword must keep can_mordhau == TRUE.")

	attacker.put_in_hands(ls)

	// 3c. BCLASS_HALFSWORD checkcritarmor (non-gap blocked vs gap bypassed) & simple_woundcritroll
	TEST_ASSERT(mail_crit_tester.checkcritarmor(BODY_ZONE_CHEST, BCLASS_HALFSWORD), "Non-gap BCLASS_HALFSWORD must be blocked by chainmail prevent_crits.")
	TEST_ASSERT(defender.checkcritarmor(BODY_ZONE_CHEST, BCLASS_HALFSWORD), "Non-gap BCLASS_HALFSWORD must be blocked by plate prevent_crits.")
	defender.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 20, BCLASS_HALFSWORD, 0, 1, ls, attacker, halfsword_intent, FALSE, TRUE)
	TEST_ASSERT(!defender.checkcritarmor(BODY_ZONE_CHEST, BCLASS_HALFSWORD), "Gap BCLASS_HALFSWORD through plate onto gambeson must allow crit check.")
	defender.clear_active_hit_context()

	var/mob/living/simple_animal/hostile/retaliate/rogue/wolf/half_wolf = allocate(/mob/living/simple_animal/hostile/retaliate/rogue/wolf, get_step(run_loc_floor_bottom_left, NORTH))
	if(half_wolf)
		half_wolf.AIStatus = AI_OFF
		half_wolf.simple_woundcritroll(BCLASS_HALFSWORD, 15, attacker, BODY_ZONE_CHEST)
		TEST_ASSERT(half_wolf.has_wound(/datum/wound/puncture), "BCLASS_HALFSWORD simple_woundcritroll must inflict puncture wound on simple animals.")
		for(var/datum/wound/simple_w as anything in half_wolf.get_wounds())
			half_wolf.simple_remove_wound(simple_w)
		qdel(half_wolf)
		half_wolf = null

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
	var/bare_plate_blood_before = bare_plate_target.blood_volume
	bare_plate_target.dna.species.spec_attacked_by(ls, attacker, bp_chest, cut_intent, bare_plate_target, BODY_ZONE_CHEST)
	TEST_ASSERT(!bp_chest.has_wound(/datum/wound/dynamic/slash), "Slash vs unpadded plate must produce 0 slash wounds.")
	TEST_ASSERT_EQUAL(bare_plate_target.blood_volume, bare_plate_blood_before, "Slash vs unpadded plate must cause 0 bleeding.")
	TEST_ASSERT(bare_plate_target.last_hit_context.converted_blunt_damage > gamb_slash_blunt, "Gambeson underlayer must damp slash->blunt conversion.")
	TEST_ASSERT(bare_plate_target.last_hit_context.stamina_drain > gamb_slash_stam, "Gambeson underlayer must damp slash stamina drain.")

	// 4b. Cloth headwear (bandana/tricorn) & monster skin_armor (werewolf_skin) must NEVER trigger is_plate_hit on live slash
	var/mob/living/carbon/human/consistent/nonplate_target = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, NORTH))
	nonplate_target.set_species(/datum/species/human/northern)
	nonplate_target.cmode = FALSE
	var/obj/item/bodypart/np_head = nonplate_target.get_bodypart(BODY_ZONE_HEAD)
	var/obj/item/bodypart/np_chest = nonplate_target.get_bodypart(BODY_ZONE_CHEST)
	var/obj/item/clothing/head/roguetown/helmet/bandana/live_bandana = allocate(/obj/item/clothing/head/roguetown/helmet/bandana)
	nonplate_target.equip_to_slot_or_del(live_bandana, SLOT_HEAD)
	nonplate_target.dna.species.spec_attacked_by(ls, attacker, np_head, cut_intent, nonplate_target, BODY_ZONE_HEAD)
	TEST_ASSERT_EQUAL(nonplate_target.last_hit_context.is_plate_hit, FALSE, "Live steel slash vs bandana must NOT trigger is_plate_hit.")

	nonplate_target.dropItemToGround(live_bandana, TRUE)
	var/obj/item/clothing/head/roguetown/helmet/tricorn/live_tricorn = allocate(/obj/item/clothing/head/roguetown/helmet/tricorn)
	nonplate_target.equip_to_slot_or_del(live_tricorn, SLOT_HEAD)
	nonplate_target.dna.species.spec_attacked_by(ls, attacker, np_head, cut_intent, nonplate_target, BODY_ZONE_HEAD)
	TEST_ASSERT_EQUAL(nonplate_target.last_hit_context.is_plate_hit, FALSE, "Live steel slash vs tricorn must NOT trigger is_plate_hit.")

	var/obj/item/clothing/suit/roguetown/armor/skin_armor/werewolf_skin/live_wwolf = new /obj/item/clothing/suit/roguetown/armor/skin_armor/werewolf_skin(nonplate_target)
	nonplate_target.skin_armor = live_wwolf
	nonplate_target.dna.species.spec_attacked_by(ls, attacker, np_chest, cut_intent, nonplate_target, BODY_ZONE_CHEST)
	TEST_ASSERT_EQUAL(nonplate_target.last_hit_context.is_plate_hit, FALSE, "Live steel slash vs werewolf_skin must NOT trigger is_plate_hit.")
	nonplate_target.skin_armor = null
	qdel(live_wwolf)
	live_wwolf = null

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

	// 5b. Unforced live gap hit via spec_attacked_by (NO force_gap) + deterministic underlayer check
	var/mob/living/carbon/human/consistent/gap_target = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, EAST))
	gap_target.set_species(/datum/species/human/northern)
	gap_target.cmode = FALSE
	var/obj/item/clothing/suit/roguetown/armor/plate/gap_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	var/obj/item/clothing/suit/roguetown/armor/gambeson/gap_gamb = allocate(/obj/item/clothing/suit/roguetown/armor/gambeson)
	gap_target.equip_to_slot_or_del(gap_plate, SLOT_ARMOR)
	gap_target.equip_to_slot_or_del(gap_gamb, SLOT_SHIRT)
	var/obj/item/rogueweapon/huntingknife/idagger/steel/rondel/live_rondel = allocate(/obj/item/rogueweapon/huntingknife/idagger/steel/rondel)
	attacker.dropItemToGround(ls, TRUE)
	attacker.put_in_hands(live_rondel)
	var/datum/intent/rondel_thrust = select_intent_type(attacker, /datum/intent/dagger/thrust/quick)
	TEST_ASSERT(rondel_thrust, "Rondel must have quick thrust intent.")
	var/datum/rmb_intent/aimed/aim_rmb = new()
	allocated += aim_rmb
	attacker.rmb_intent = aim_rmb
	attacker.zone_selected = BODY_ZONE_CHEST
	attacker.forceMove(run_loc_floor_bottom_left)
	gap_target.forceMove(get_step(run_loc_floor_bottom_left, EAST))
	gap_target.setDir(EAST) // attacker is WEST of gap_target -> backstab
	gap_target.mobility_flags &= ~MOBILITY_STAND
	attacker.pulling = gap_target
	attacker.grab_state = GRAB_AGGRESSIVE
	var/obj/item/bodypart/gap_chest = gap_target.get_bodypart(BODY_ZONE_CHEST)
	var/unforced_gap_hit = FALSE
	var/live_plate_untouched = FALSE
	var/live_gamb_damaged = FALSE
	for(var/attempt in 1 to 20)
		gap_target.stamina = gap_target.max_stamina
		gap_plate.obj_integrity = gap_plate.max_integrity
		gap_gamb.obj_integrity = gap_gamb.max_integrity
		gap_target.dna.species.spec_attacked_by(live_rondel, attacker, gap_chest, rondel_thrust, gap_target, BODY_ZONE_CHEST)
		if(gap_target.last_hit_context?.is_gap_hit)
			unforced_gap_hit = TRUE
			live_plate_untouched = (gap_plate.obj_integrity == gap_plate.max_integrity)
			live_gamb_damaged = (gap_gamb.obj_integrity < gap_gamb.max_integrity)
			break
	attacker.pulling = null
	attacker.grab_state = 0
	attacker.rmb_intent = null
	attacker.dropItemToGround(live_rondel, TRUE)
	attacker.put_in_hands(ls)
	TEST_ASSERT(unforced_gap_hit, "Unforced live spec_attacked_by with high situational gap stack must proc is_gap_hit without force_gap.")
	TEST_ASSERT(live_plate_untouched, "Unforced live gap hit must bypass outer plate with 0 outer integrity loss.")
	TEST_ASSERT(live_gamb_damaged, "Unforced live gap hit must damage gambeson underlayer.")
	TEST_ASSERT(isnull(gap_target.active_hit_context), "Unforced live gap hit must clear active_hit_context.")

	plate_int_before = def_plate.obj_integrity
	gamb_int_before = def_gamb.obj_integrity
	defender.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 20, BCLASS_STAB, 0, 1, ls, attacker, cut_intent, FALSE, TRUE)
	defender.clear_active_hit_context()
	TEST_ASSERT_EQUAL(defender.last_hit_context.is_gap_hit, TRUE, "Gap hit must record is_gap_hit TRUE.")
	TEST_ASSERT_EQUAL(def_plate.obj_integrity, plate_int_before, "Gap hit must bypass outer plate with 0 outer integrity loss.")
	TEST_ASSERT(def_gamb.obj_integrity < gamb_int_before, "Gap hit must resolve against underlayer (gambeson).")

	// 5c. Heavy crossbow bolt penetration & piercing gaps vs blunt projectiles
	var/obj/projectile/bullet/reusable/heavy_bolt/hbolt = allocate(/obj/projectile/bullet/reusable/heavy_bolt)
	TEST_ASSERT(defender.calculate_gap_chance(BODY_ZONE_PRECISE_NECK, "piercing", ARMOR_RIGIDITY_PLATE, attacker, hbolt, null) > 0, "Piercing bolt must have > 0 gap_chance.")
	var/obj/projectile/bullet/reusable/bolt/blunt/bbolt = allocate(/obj/projectile/bullet/reusable/bolt/blunt)
	var/obj/projectile/bullet/reusable/bolt/heavyblunt/hbbolt = allocate(/obj/projectile/bullet/reusable/bolt/heavyblunt)
	var/obj/projectile/bullet/reusable/arrow/blunt/barrow = allocate(/obj/projectile/bullet/reusable/arrow/blunt)
	TEST_ASSERT_EQUAL(defender.calculate_gap_chance(BODY_ZONE_PRECISE_NECK, "piercing", ARMOR_RIGIDITY_PLATE, attacker, bbolt, null), 0, "Blunt bolt must have 0 gap_chance.")
	TEST_ASSERT_EQUAL(defender.calculate_gap_chance(BODY_ZONE_PRECISE_NECK, "piercing", ARMOR_RIGIDITY_PLATE, attacker, hbbolt, null), 0, "Heavy blunt bolt must have 0 gap_chance.")
	TEST_ASSERT_EQUAL(defender.calculate_gap_chance(BODY_ZONE_PRECISE_NECK, "piercing", ARMOR_RIGIDITY_PLATE, attacker, barrow, null), 0, "Blunt arrow must have 0 gap_chance.")

	bare_plate_target.bullet_act(hbbolt, BODY_ZONE_CHEST)
	TEST_ASSERT(isnull(bare_plate_target.active_hit_context), "Blunt bolt bullet_act must clear active_hit_context.")
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.damage_type, "blunt", "Blunt bolt must resolve as blunt damage_type under realistic combat.")
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.gap_chance, 0, "Blunt bolt must record 0 gap_chance.")
	TEST_ASSERT_EQUAL(bare_plate_target.last_hit_context.is_gap_hit, FALSE, "Blunt bolt must not trigger gap hit.")
	TEST_ASSERT(bare_plate_target.last_hit_context.converted_blunt_damage > 0, "Heavy blunt bolt must transmit blunt damage through plate.")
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
	qdel(hbolt)
	qdel(bbolt)
	qdel(hbbolt)
	qdel(barrow)
	hbolt = null
	bbolt = null
	hbbolt = null
	barrow = null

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
	attacker.last_sprint_move = world.time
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

	attacker.forceMove(run_loc_floor_bottom_left)
	defender.forceMove(get_step(run_loc_floor_bottom_left, EAST))
	defender.setDir(WEST) // Facing attacker (who is WEST) so rested_gap has no backstab bonus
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

	// 8. PvE simple_animal attack (including non-datum a_intent) & standing kicked() vs plate
	var/mob/living/simple_animal/hostile/retaliate/goat/test_goat = allocate(/mob/living/simple_animal/hostile/retaliate/goat, get_step(defender, NORTH))
	if(test_goat)
		test_goat.AIStatus = AI_OFF
		defender.attack_animal(test_goat)
		TEST_ASSERT(isnull(defender.active_hit_context), "attack_animal must clear active_hit_context.")
		test_goat.forceMove(get_step(bare_target, NORTH))
		test_goat.swinging = FALSE
		test_goat.a_intent = INTENT_HARM
		test_goat.melee_damage_lower = 5
		test_goat.melee_damage_upper = 5
		test_goat.d_type = "blunt"
		var/bare_brute_before = bare_target.getBruteLoss()
		bare_target.cmode = FALSE
		bare_target.attack_animal(test_goat)
		TEST_ASSERT(bare_target.getBruteLoss() > bare_brute_before, "Damaging animal with string INTENT_HARM must damage unarmored target without crashing.")
		TEST_ASSERT(isnull(bare_target.active_hit_context), "attack_animal with string a_intent must clear active_hit_context.")
		qdel(test_goat)
		test_goat = null

	defender.mobility_flags |= MOBILITY_STAND
	defender.stamina = 0
	attacker.forceMove(get_step(defender, WEST))
	attacker.zone_selected = BODY_ZONE_CHEST
	attacker.dna.species.kicked(attacker, defender)
	TEST_ASSERT_EQUAL(defender.last_hit_context.damage_type, "blunt", "Standing kick must resolve via realistic blunt path.")
	TEST_ASSERT(defender.last_hit_context.converted_blunt_damage > 0, "Standing kick vs plate+gambeson must transmit blunt damage.")
	TEST_ASSERT(defender.stamina > 0, "Standing kick vs plate+gambeson must drain defender stamina.")
	TEST_ASSERT(isnull(defender.active_hit_context), "Standing kick must clear active_hit_context.")

	// 9. Zero-damage bleed query safety, bare-flesh gap bleed-clamp, & secondary context cleanups
	defender.stamina = 0
	var/plate_before_zero = def_plate.obj_integrity
	var/ctx_before_zero = defender.last_hit_context
	var/zero_prot = defender.run_armor_check(BODY_ZONE_CHEST, "slash", damage = 0, armor_penetration = 0)
	TEST_ASSERT(zero_prot > 0, "Zero-damage armor query must still return protection rating.")
	TEST_ASSERT_EQUAL(defender.stamina, 0, "Zero-damage armor query must not drain stamina.")
	TEST_ASSERT_EQUAL(def_plate.obj_integrity, plate_before_zero, "Zero-damage armor query must not damage armor integrity.")
	TEST_ASSERT_EQUAL(defender.last_hit_context, ctx_before_zero, "Zero-damage armor query must not mutate last_hit_context.")
	TEST_ASSERT(isnull(defender.active_hit_context), "Zero-damage armor query must leave active_hit_context null.")

	// getarmor(null, ...) must never invoke 6x realistic hit resolution
	defender.stamina = 0
	plate_before_zero = def_plate.obj_integrity
	var/avg_prot = defender.getarmor(null, "blunt", 20)
	TEST_ASSERT(avg_prot >= 0, "getarmor(null) must return average protection.")
	TEST_ASSERT_EQUAL(defender.stamina, 0, "getarmor(null, dam=20) must not drain stamina.")
	TEST_ASSERT_EQUAL(def_plate.obj_integrity, plate_before_zero, "getarmor(null, dam=20) must not wear armor.")
	TEST_ASSERT(isnull(defender.active_hit_context), "getarmor(null, dam=20) must leave active_hit_context null.")

	// damage=0 bleed-clamp query during bare-flesh gap hit & gambeson-under-plate gap hit
	bare_plate_target.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 20, BCLASS_STAB, 0, 1, ls, attacker, stab_int, FALSE, TRUE)
	var/gap_bare_query = bare_plate_target.run_armor_check(BODY_ZONE_CHEST, "stab", damage = 0, armor_penetration = 0)
	bare_plate_target.clear_active_hit_context()
	TEST_ASSERT_EQUAL(gap_bare_query, bare_plate_target.physiology ? bare_plate_target.physiology.armor.getRating("stab") : 0, "damage=0 query during bare-flesh gap hit must NOT return bypassed plate rating.")

	defender.resolve_realistic_armor_hit(BODY_ZONE_CHEST, "stab", 30, 20, BCLASS_STAB, 0, 1, ls, attacker, stab_int, FALSE, TRUE)
	var/gap_gamb_query = defender.run_armor_check(BODY_ZONE_CHEST, "stab", damage = 0, armor_penetration = 0)
	defender.clear_active_hit_context()
	TEST_ASSERT_EQUAL(gap_gamb_query, def_gamb.armor.getRating("stab") + (defender.physiology ? defender.physiology.armor.getRating("stab") : 0), "damage=0 query during padded gap hit must return underlayer rating, not outer plate.")

	// hitby(), dismember(), and ZImpactDamage() cleanup
	var/obj/item/rogueweapon/huntingknife/thrown_knife = allocate(/obj/item/rogueweapon/huntingknife, get_step(defender, WEST))
	thrown_knife.throwforce = 20
	thrown_knife.thrown_bclass = BCLASS_STAB
	defender.hitby(thrown_knife, damage_flag = "stab")
	TEST_ASSERT(isnull(defender.active_hit_context), "hitby() must clear active_hit_context.")
	TEST_ASSERT(defender.last_hit_context, "hitby() must record last_hit_context.")

	var/obj/item/bodypart/rarm_bp = defender.get_bodypart(BODY_ZONE_R_ARM)
	if(rarm_bp)
		rarm_bp.dismember(BRUTE, BCLASS_CUT, attacker, BODY_ZONE_R_ARM, damage = 20)
		TEST_ASSERT(isnull(defender.active_hit_context), "dismember(damage=20) must clear active_hit_context.")

	defender.ZImpactDamage(get_turf(defender), 1)
	TEST_ASSERT(isnull(defender.active_hit_context), "ZImpactDamage() must clear active_hit_context.")
	TEST_ASSERT_EQUAL(length(defender.next_attack_msg), 0, "ZImpactDamage() must clear next_attack_msg.")

	// 10. Exhaustive /obj/item/clothing rigidity & blocksound invariant sweep
	var/swept_count = 0
	for(var/T in subtypesof(/obj/item/clothing))
		if(is_abstract(T))
			continue
		var/obj/item/clothing/C = new T(run_loc_floor_bottom_left)
		if(QDELETED(C))
			continue
		swept_count++
		var/rig = C.get_armor_rigidity()
		var/max_phys = C.armor ? max(
			normalize_realistic_armor_rating(C.armor.getRating("slash"), "slash"),
			normalize_realistic_armor_rating(C.armor.getRating("stab"), "stab"),
			normalize_realistic_armor_rating(C.armor.getRating("blunt"), "blunt"),
		) : 0
		if(rig >= ARMOR_RIGIDITY_PLATE)
			if(C.blocksound == SOFTHIT || C.blocksound == CHAINHIT)
				TEST_FAIL("[T] has PLATE rigidity ([rig]) with soft/chain blocksound ([C.blocksound]).")
			if(max_phys <= 20)
				TEST_FAIL("[T] has PLATE rigidity ([rig]) with weak/clothing armor (max=[max_phys]).")
		else
			if(!C.is_magical_ward && C.blocksound == PLATEHIT)
				TEST_FAIL("[T] has non-PLATE rigidity ([rig]) with PLATEHIT blocksound.")
		qdel(C, force = TRUE)
		C = null
		if((swept_count % 50) == 0)
			CHECK_TICK
	TEST_ASSERT(swept_count > 100, "Exhaustive clothing sweep must inspect > 100 subtypes (saw [swept_count]).")

	return TRUE
