/// Verifies M5 plate armor crafting gating, complexity, autosmither exclusions, and economy/pricing overhaul.
/datum/unit_test/realistic_craft_gating

/datum/unit_test/realistic_craft_gating/Run()
	var/mob/living/carbon/human/smith = allocate(/mob/living/carbon/human/consistent)
	smith.mind_initialize()

	var/datum/skill/armorsmithing = GetSkillRef(/datum/skill/craft/armorsmithing)
	TEST_ASSERT(armorsmithing, "Armorsmithing skill datum must exist.")

	// Verify skill cap trait gate: Expert (4) requires TRAIT_SMITHING_EXPERT.
	TEST_ASSERT(smith.ensure_skills().get_effective_skill_cap(armorsmithing) < SKILL_LEVEL_EXPERT, "Untraited armorsmithing cap must remain below Expert.")
	ADD_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(smith.ensure_skills().get_effective_skill_cap(armorsmithing) >= SKILL_LEVEL_EXPERT, "TRAIT_SMITHING_EXPERT must raise armorsmithing cap to at least Expert.")
	REMOVE_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)

	// Locate target recipes in GLOB.anvil_recipes.
	var/datum/anvil_recipe/cuirass_recipe = locate(/datum/anvil_recipe/armor/steel/cuirass) in GLOB.anvil_recipes
	var/datum/anvil_recipe/fullplate_recipe = locate(/datum/anvil_recipe/armor/steel/fullplate) in GLOB.anvil_recipes
	var/datum/anvil_recipe/fluted_fullplate_recipe = locate(/datum/anvil_recipe/armor/steel/fullplate/fluted) in GLOB.anvil_recipes
	var/datum/anvil_recipe/fluted_recipe = locate(/datum/anvil_recipe/armor/steel/cuirass/fluted) in GLOB.anvil_recipes
	var/datum/anvil_recipe/haubergeon_recipe = locate(/datum/anvil_recipe/armor/steel/haubergeon) in GLOB.anvil_recipes
	var/datum/anvil_recipe/dwarven_recipe = locate(/datum/anvil_recipe/armor/dwarven/plate) in GLOB.anvil_recipes
	var/datum/anvil_recipe/visor_snouted_recipe = locate(/datum/anvil_recipe/armor/iron/sallet/visor_snouted) in GLOB.anvil_recipes
	var/datum/anvil_recipe/kabuto_recipe = locate(/datum/anvil_recipe/kazengunite/kabuto) in GLOB.anvil_recipes
	var/datum/anvil_recipe/jingasa_recipe = locate(/datum/anvil_recipe/kazengunite/jingasa) in GLOB.anvil_recipes
	var/datum/anvil_recipe/plateglove_recipe = locate(/datum/anvil_recipe/armor/steel/plateglove) in GLOB.anvil_recipes

	TEST_ASSERT(cuirass_recipe, "Steel cuirass recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(fullplate_recipe, "Steel fullplate recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(fluted_fullplate_recipe, "Fluted steel fullplate recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(fluted_recipe, "Fluted steel cuirass recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(haubergeon_recipe, "Steel haubergeon recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(dwarven_recipe, "Dwarven plate recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(visor_snouted_recipe, "Iron snouted visored sallet recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(kabuto_recipe, "Kazengunite kabuto recipe must exist in GLOB.anvil_recipes (not shadowed by jingasa).")
	TEST_ASSERT(jingasa_recipe, "Kazengunite jingasa recipe must exist separately in GLOB.anvil_recipes.")
	TEST_ASSERT(plateglove_recipe, "Steel plate gauntlets recipe must exist in GLOB.anvil_recipes.")

	// Verify plate recipe complexity & gating configuration.
	TEST_ASSERT_EQUAL(cuirass_recipe.hard_skill_gate, TRUE, "Steel cuirass must have hard_skill_gate = TRUE.")
	TEST_ASSERT_EQUAL(cuirass_recipe.craftdiff, SKILL_LEVEL_EXPERT, "Steel cuirass must require Expert armorsmithing.")
	TEST_ASSERT(cuirass_recipe.max_progress >= 150, "Steel cuirass max_progress must be >= 150.")
	TEST_ASSERT(length(cuirass_recipe.additional_items) >= 2, "Steel cuirass must require extra materials in additional_items.")

	TEST_ASSERT_EQUAL(fullplate_recipe.hard_skill_gate, TRUE, "Steel fullplate must have hard_skill_gate = TRUE.")
	TEST_ASSERT_EQUAL(fullplate_recipe.craftdiff, SKILL_LEVEL_EXPERT, "Steel fullplate must require Expert armorsmithing.")
	TEST_ASSERT(fullplate_recipe.max_progress >= 180, "Steel fullplate max_progress must be >= 180.")
	TEST_ASSERT(length(fullplate_recipe.additional_items) >= 3, "Steel fullplate must require extra materials in additional_items.")

	TEST_ASSERT_EQUAL(fluted_fullplate_recipe.hard_skill_gate, TRUE, "Fluted steel fullplate must have hard_skill_gate = TRUE.")
	TEST_ASSERT_EQUAL(fluted_fullplate_recipe.craftdiff, SKILL_LEVEL_MASTER, "Fluted steel fullplate must require Master armorsmithing.")
	TEST_ASSERT(fluted_fullplate_recipe.max_progress >= 180, "Fluted steel fullplate max_progress must be >= 180.")

	TEST_ASSERT_EQUAL(fluted_recipe.hard_skill_gate, TRUE, "Fluted steel cuirass must have hard_skill_gate = TRUE.")
	TEST_ASSERT_EQUAL(fluted_recipe.craftdiff, SKILL_LEVEL_MASTER, "Fluted steel cuirass must require Master armorsmithing.")

	TEST_ASSERT_EQUAL(haubergeon_recipe.hard_skill_gate, FALSE, "Steel haubergeon chainmail must remain ungated.")

	// Verify iron/sallet/visor_snouted & kazengunite/kabuto gating & complexity.
	TEST_ASSERT_EQUAL(visor_snouted_recipe.hard_skill_gate, TRUE, "Iron snouted visored sallet must have hard_skill_gate = TRUE.")
	TEST_ASSERT_EQUAL(visor_snouted_recipe.craftdiff, SKILL_LEVEL_EXPERT, "Iron snouted visored sallet must require Expert armorsmithing.")
	TEST_ASSERT_EQUAL(visor_snouted_recipe.max_progress, 155, "Iron snouted visored sallet max_progress must be 155.")
	TEST_ASSERT(/obj/item/ingot/iron in visor_snouted_recipe.additional_items, "Iron snouted visored sallet must require extra iron ingot.")
	TEST_ASSERT(/obj/item/natural/hide/cured in visor_snouted_recipe.additional_items, "Iron snouted visored sallet must require cured leather.")

	TEST_ASSERT_EQUAL(kabuto_recipe.created_item, /obj/item/clothing/head/roguetown/helmet/heavy/kabuto, "Kabuto recipe must create kabuto helmet.")
	TEST_ASSERT_EQUAL(kabuto_recipe.hard_skill_gate, TRUE, "Kabuto recipe must have hard_skill_gate = TRUE.")
	TEST_ASSERT_EQUAL(kabuto_recipe.craftdiff, SKILL_LEVEL_MASTER, "Kabuto recipe must require Master armorsmithing.")
	TEST_ASSERT_EQUAL(kabuto_recipe.req_trait, TRAIT_KAZENGUNITE_SMITH, "Kabuto recipe must require TRAIT_KAZENGUNITE_SMITH.")
	TEST_ASSERT_EQUAL(jingasa_recipe.created_item, /obj/item/clothing/head/roguetown/helmet/kettle/jingasa, "Jingasa recipe must create jingasa helmet.")

	// Spawn anvil and steel ingot workpiece.
	var/obj/machinery/anvil/anvil = allocate(/obj/machinery/anvil)
	var/obj/item/ingot/steel/ingot = allocate(/obj/item/ingot/steel)
	ingot.forceMove(anvil)
	anvil.current_workpiece = ingot
	anvil.hott = TRUE
	var/datum/tgui/ui = new(smith, anvil, "Anvil")
	allocated += ui

	// Case 1: Journeyman without TRAIT_SMITHING_EXPERT -> blocked from starting plate, UI marks locked.
	smith.adjust_skillrank_up_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_JOURNEYMAN, TRUE)
	var/list/static_data = anvil.ui_static_data(smith)
	var/list/recipes_list = static_data["recipes"]
	TEST_ASSERT(length(recipes_list) > 0, "Anvil ui_static_data must return recipes.")

	var/cuirass_ref = REF(cuirass_recipe)
	var/haubergeon_ref = REF(haubergeon_recipe)
	var/found_cuirass = FALSE
	var/found_haubergeon = FALSE
	for(var/list/entry as anything in recipes_list)
		if(entry["ref"] == cuirass_ref)
			found_cuirass = TRUE
			TEST_ASSERT_EQUAL(entry["locked"], TRUE, "Anvil UI must mark steel cuirass locked for Journeyman.")
			TEST_ASSERT_EQUAL(entry["hard_skill_gate"], TRUE, "Anvil UI must expose hard_skill_gate for steel cuirass.")
			TEST_ASSERT(entry["req_skill_name"], "Anvil UI must provide req_skill_name for gated recipes.")
		else if(entry["ref"] == haubergeon_ref)
			found_haubergeon = TRUE
			TEST_ASSERT_EQUAL(entry["locked"], FALSE, "Anvil UI must keep steel haubergeon unlocked for Journeyman.")
	TEST_ASSERT(found_cuirass, "Steel cuirass recipe must appear in anvil ui_static_data for steel ingot.")
	TEST_ASSERT(found_haubergeon, "Steel haubergeon recipe must appear in anvil ui_static_data for steel ingot.")

	anvil.ui_act("choose_recipe", list("ref" = cuirass_ref), ui)
	TEST_ASSERT(!ingot.GetComponent(/datum/component/forging), "Journeyman must NOT be able to start a gated steel cuirass recipe.")

	// Case 2: TRAIT_SMITHING_EXPERT + Apprentice (2) -> still blocked by skill rank check.
	ADD_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
	smith.adjust_skillrank_down_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_APPRENTICE, TRUE)
	TEST_ASSERT_EQUAL(smith.get_skill_level(/datum/skill/craft/armorsmithing), SKILL_LEVEL_APPRENTICE, "Smith rank must drop to Apprentice.")
	anvil.ui_act("choose_recipe", list("ref" = cuirass_ref), ui)
	TEST_ASSERT(!ingot.GetComponent(/datum/component/forging), "Apprentice with TRAIT_SMITHING_EXPERT must still be blocked from gated plate.")

	// Case 3: Expert (4) + TRAIT_SMITHING_EXPERT -> can start standard Expert plate, still blocked from Master fluted fullplate.
	smith.adjust_skillrank_up_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_EXPERT, TRUE)
	var/list/expert_static = anvil.ui_static_data(smith)
	for(var/list/entry as anything in expert_static["recipes"])
		if(entry["ref"] == cuirass_ref)
			TEST_ASSERT_EQUAL(entry["locked"], FALSE, "Steel cuirass must unlock for Expert smith.")
		else if(entry["ref"] == REF(fluted_fullplate_recipe))
			TEST_ASSERT_EQUAL(entry["locked"], TRUE, "Fluted steel fullplate must remain locked for Expert smith (requires Master).")

	anvil.ui_act("choose_recipe", list("ref" = REF(fluted_fullplate_recipe)), ui)
	TEST_ASSERT(!ingot.GetComponent(/datum/component/forging), "Expert smith must NOT be able to start Master-gated fluted steel fullplate.")

	anvil.ui_act("choose_recipe", list("ref" = cuirass_ref), ui)
	var/datum/component/forging/forging_comp = ingot.GetComponent(/datum/component/forging)
	TEST_ASSERT(forging_comp, "Expert smith MUST be able to start Expert-gated steel cuirass.")
	TEST_ASSERT_EQUAL(forging_comp.current_recipe.type, /datum/anvil_recipe/armor/steel/cuirass, "Forging component must track steel cuirass recipe.")

	// Subtypes of the half-plate include the cheaper cuirass and non-steel armor.
	var/obj/item/ingot/steel/full_bar = allocate(/obj/item/ingot/steel)
	var/datum/component/forging/full_comp = full_bar.AddComponent(/datum/component/forging, fullplate_recipe.type)
	full_comp.needed_item = /obj/item/clothing/suit/roguetown/armor/plate
	var/obj/item/cheap_cuirass = allocate(/obj/item/clothing/suit/roguetown/armor/plate/half)
	var/obj/item/iron_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate/iron)
	var/obj/item/steel_plate = allocate(/obj/item/clothing/suit/roguetown/armor/plate)
	TEST_ASSERT(!full_comp.accepts_material(cheap_cuirass), "Cuirass must not skip the half-plate stage.")
	TEST_ASSERT(!full_comp.accepts_material(iron_plate), "Iron armor must not pay for a steel upgrade.")
	SEND_SIGNAL(full_bar, COMSIG_ITEM_ADDED_TO_FORGING, cheap_cuirass, smith)
	TEST_ASSERT(!QDELETED(cheap_cuirass) && full_comp.needed_item, "Rejected materials must remain intact and leave the requirement pending.")
	TEST_ASSERT(full_comp.accepts_material(steel_plate), "Steel half-plate must be accepted.")
	SEND_SIGNAL(full_bar, COMSIG_ITEM_ADDED_TO_FORGING, steel_plate, smith)
	TEST_ASSERT(!full_comp.needed_item && QDELETED(steel_plate), "The matching intermediate must be consumed.")

	// Case 4: Non-expert cannot hammer an already-started hard_skill_gate plate workpiece via attackby/forging_loop/component.
	var/obj/item/rogueweapon/hammer/hammer = allocate(/obj/item/rogueweapon/hammer)
	var/health_before = forging_comp.bar_health
	smith.adjust_skillrank_down_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_JOURNEYMAN, TRUE)
	REMOVE_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
	anvil.attackby(hammer, smith)
	anvil.forging_loop(smith, hammer, forging_comp)
	SEND_SIGNAL(ingot, COMSIG_ITEM_HAMMERED_ON_ANVIL, anvil, smith, hammer, FALSE)
	TEST_ASSERT_EQUAL(forging_comp.advance_recipe(smith, FALSE), FALSE, "Journeyman must be blocked from hammering an already-started plate workpiece.")
	TEST_ASSERT_EQUAL(forging_comp.progress, 0, "Blocked hammer strike must not advance forging progress.")
	TEST_ASSERT_EQUAL(forging_comp.bar_health, health_before, "Blocked hammer strike must not damage bar_health.")

	// Expert smith CAN hammer and advance it.
	ADD_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
	smith.adjust_skillrank_up_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_EXPERT, TRUE)
	SEND_SIGNAL(ingot, COMSIG_ITEM_HAMMERED_ON_ANVIL, anvil, smith, hammer, FALSE)
	TEST_ASSERT(forging_comp.progress > 0, "Expert smith hammering Expert-gated plate workpiece must advance progress.")

	// Case 5: Missing req_trait blocks hammering even at Master skill.
	smith.adjust_skillrank_up_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_MASTER, TRUE)
	var/obj/item/ingot/steel/ingot_dwarven = allocate(/obj/item/ingot/steel)
	var/datum/component/forging/dwarven_comp = ingot_dwarven.AddComponent(/datum/component/forging, /datum/anvil_recipe/armor/dwarven/plate)
	TEST_ASSERT(dwarven_comp, "Dwarven plate forging component must attach for test.")
	dwarven_comp.forging_stage = FORGING_STAGE_ACTIVE
	SEND_SIGNAL(ingot_dwarven, COMSIG_ITEM_HAMMERED_ON_ANVIL, anvil, smith, hammer, FALSE)
	TEST_ASSERT_EQUAL(dwarven_comp.advance_recipe(smith, FALSE), FALSE, "Non-dwarf without TRAIT_DWARF_REPAIR must be blocked from hammering dwarven plate.")
	TEST_ASSERT_EQUAL(dwarven_comp.progress, 0, "Blocked dwarven hammer strike must not advance progress.")

	// Case 6: Non-plate chainmail remains startable by Journeyman without TRAIT_SMITHING_EXPERT.
	REMOVE_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
	smith.adjust_skillrank_down_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_JOURNEYMAN, TRUE)
	var/obj/machinery/anvil/anvil2 = allocate(/obj/machinery/anvil)
	var/obj/item/ingot/steel/ingot_mail = allocate(/obj/item/ingot/steel)
	ingot_mail.forceMove(anvil2)
	anvil2.current_workpiece = ingot_mail
	anvil2.hott = TRUE
	var/datum/tgui/ui2 = new(smith, anvil2, "Anvil")
	allocated += ui2
	anvil2.ui_act("choose_recipe", list("ref" = haubergeon_ref), ui2)
	TEST_ASSERT(ingot_mail.GetComponent(/datum/component/forging), "Journeyman smith MUST still be able to start ungated chainmail haubergeon.")

	// Case 7: Autosmither excludes hard_skill_gate and req_trait recipes and rejects add_recipe.
	var/obj/structure/autosmither/auto = allocate(/obj/structure/autosmither)
	TEST_ASSERT(!auto.find_regular_recipe(/datum/anvil_recipe/armor/steel/cuirass), "Autosmither must exclude hard_skill_gate steel cuirass from regular_recipes.")
	TEST_ASSERT(!auto.find_regular_recipe(/datum/anvil_recipe/armor/steel/fullplate), "Autosmither must exclude hard_skill_gate steel fullplate from regular_recipes.")
	TEST_ASSERT(!auto.find_regular_recipe(/datum/anvil_recipe/armor/dwarven/plate), "Autosmither must exclude req_trait dwarven plate from regular_recipes.")
	TEST_ASSERT(auto.find_regular_recipe(/datum/anvil_recipe/armor/steel/haubergeon), "Autosmither should still allow ungated regular recipes like steel haubergeon.")

	var/datum/tgui/auto_ui = new(smith, auto, "Autosmither")
	allocated += auto_ui
	auto.ui_act("add_recipe", list("ref" = cuirass_ref, "amount" = 1), auto_ui)
	TEST_ASSERT_EQUAL(length(auto.anvil_recipes_to_craft), 0, "Autosmither ui_act(add_recipe) must reject hard_skill_gate plate recipes.")

	// Case 8: iron/sallet/visor_snouted is gated on iron anvil workpiece for non-Expert.
	var/obj/machinery/anvil/iron_anvil = allocate(/obj/machinery/anvil)
	var/obj/item/ingot/iron/iron_ingot = allocate(/obj/item/ingot/iron)
	iron_ingot.forceMove(iron_anvil)
	iron_anvil.current_workpiece = iron_ingot
	iron_anvil.hott = TRUE
	var/datum/tgui/iron_ui = new(smith, iron_anvil, "Anvil")
	allocated += iron_ui
	var/visor_snouted_ref = REF(visor_snouted_recipe)
	var/found_snouted = FALSE
	for(var/list/entry as anything in iron_anvil.ui_static_data(smith)["recipes"])
		if(entry["ref"] == visor_snouted_ref)
			found_snouted = TRUE
			TEST_ASSERT_EQUAL(entry["locked"], TRUE, "Anvil UI must mark iron/sallet/visor_snouted locked for Journeyman.")
	TEST_ASSERT(found_snouted, "iron/sallet/visor_snouted must appear in anvil ui_static_data for iron ingot.")
	iron_anvil.ui_act("choose_recipe", list("ref" = visor_snouted_ref), iron_ui)
	TEST_ASSERT(!iron_ingot.GetComponent(/datum/component/forging), "Journeyman must NOT be able to start iron/sallet/visor_snouted.")

	// Case 9: req_blade (/obj/item/blade/steel_plate) gating & mold/plate 1-ingot cost preservation.
	var/obj/machinery/anvil/plate_anvil = allocate(/obj/machinery/anvil)
	var/obj/item/blade/steel_plate/cast_plate = allocate(/obj/item/blade/steel_plate)
	cast_plate.forceMove(plate_anvil)
	plate_anvil.current_workpiece = cast_plate
	var/datum/tgui/plate_ui = new(smith, plate_anvil, "Anvil")
	allocated += plate_ui
	var/plateglove_ref = REF(plateglove_recipe)
	var/found_plateglove = FALSE
	for(var/list/entry as anything in plate_anvil.ui_static_data(smith)["recipes"])
		if(entry["ref"] == plateglove_ref)
			found_plateglove = TRUE
			TEST_ASSERT_EQUAL(entry["locked"], TRUE, "Anvil UI must mark steel/plateglove locked on cast steel_plate for Journeyman.")
	TEST_ASSERT(found_plateglove, "steel/plateglove must appear in anvil ui_static_data for cast steel_plate.")
	plate_anvil.ui_act("choose_recipe", list("ref" = plateglove_ref), plate_ui)
	TEST_ASSERT(!cast_plate.GetComponent(/datum/component/forging), "Journeyman must NOT be able to start steel/plateglove from cast steel_plate.")

	ADD_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
	smith.adjust_skillrank_up_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_EXPERT, TRUE)
	plate_anvil.ui_act("choose_recipe", list("ref" = plateglove_ref), plate_ui)
	var/datum/component/forging/plate_comp = cast_plate.GetComponent(/datum/component/forging)
	TEST_ASSERT(plate_comp, "Expert smith MUST be able to start steel/plateglove from cast steel_plate.")
	TEST_ASSERT_EQUAL(plate_comp.current_recipe.using_blade, TRUE, "Cast steel_plate recipe must set using_blade = TRUE.")
	TEST_ASSERT(/obj/item/ingot/steel in plate_comp.current_recipe.additional_items, "1-ingot mold/plate cast must NOT strip the additional steel ingot from steel/plateglove.")
	return TRUE

/datum/unit_test/realistic_economy_pricing

/datum/unit_test/realistic_economy_pricing/Run()
	// Use default payroll, independent of player edits to the live treasury.
	var/obj/structure/roguemachine/steward/old_steward = SStreasury.steward_machine
	var/obj/structure/roguemachine/steward/payroll = allocate(/obj/structure/roguemachine/steward)
	SStreasury.steward_machine = old_steward
	var/knight_pay = payroll.daily_payments["Knight"] || payroll.daily_payments["Cataphract"]
	var/guard_pay = payroll.daily_payments["Man at Arms"] || payroll.daily_payments["Janissary"]
	var/rookie_pay = payroll.daily_payments["Rookie"]
	TEST_ASSERT(knight_pay && guard_pay && rookie_pay, "Reference wages must exist on this map.")

	TEST_ASSERT_EQUAL(SELLPRICE_STEEL_INGOT, 24, "Steel recipe baseline must reflect the armor price ladder.")
	TEST_ASSERT_EQUAL(initial(/obj/item/ingot/steel::sellprice), 32, "Check steel resale against merchant prices.")
	TEST_ASSERT_EQUAL(initial(/obj/item/roguestatue/steel::sellprice), 2 * initial(/obj/item/ingot/steel::sellprice), "Steel statue must retain its crafting premium.")
	TEST_ASSERT_EQUAL(initial(/obj/item/ingot/steelholy::sellprice), 35, "Holy steel must retain a small premium.")
	TEST_ASSERT_EQUAL(initial(/obj/item/ingot/blacksteel::sellprice), 250, "Blacksteel is a luxury metal.")
	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/ingot/steel], SELLPRICE_STEEL_INGOT, "Pricing engine must use the current steel baseline.")
	TEST_ASSERT(GLOB.material_baseline_prices[/obj/item/ingot/steelholy] > SELLPRICE_STEEL_INGOT, "Holy steel baseline must scale with steel.")
	TEST_ASSERT(GLOB.material_baseline_prices[/obj/item/ingot/blacksteel] >= 180, "Blacksteel baseline must scale with steel.")
	TEST_ASSERT(GLOB.material_baseline_prices[/obj/item/roguegear] >= 10, "Roguegear baseline must scale with steel.")

	var/fullplate_derived = GLOB.derived_sellprices[/obj/item/clothing/suit/roguetown/armor/plate/full]
	var/fullplate_cost = initial(/datum/supply_pack/rogue/armor_steel/fullplate::cost)
	var/fluted_cost = initial(/datum/supply_pack/rogue/armor_steel/fullplate_fluted::cost)
	var/materials = 8 * SELLPRICE_STEEL_INGOT + 6 * SELLPRICE_CURED_LEATHER
	TEST_ASSERT_EQUAL(fullplate_derived, round(materials * 1.5), "Full plate must price all three stages exactly once.")
	TEST_ASSERT(fullplate_derived < fullplate_cost - round(fullplate_cost * 0.1), "Local smiths must be competitive even with the cheapest normal import.")
	var/obj/item/clothing/suit/roguetown/armor/plate/full/fp = allocate(/obj/item/clothing/suit/roguetown/armor/plate/full)
	TEST_ASSERT(fp.get_real_price() > materials, "Finished steel armor must retain a crafting premium.")

	TEST_ASSERT_EQUAL(fullplate_cost, 10 * knight_pay, "Full plate should cost ten standard knight payments.")
	TEST_ASSERT_EQUAL(fluted_cost, 12 * knight_pay, "Fluted plate should cost twelve standard knight payments.")
	TEST_ASSERT_EQUAL(initial(/datum/supply_pack/rogue/armor_steel/cuirass_steel::cost), 4 * knight_pay, "Cuirass price must track pay.")
	TEST_ASSERT_EQUAL(initial(/datum/supply_pack/rogue/armor_steel/halfplate::cost), 6 * knight_pay, "Half-plate price must track pay.")
	TEST_ASSERT_EQUAL(initial(/datum/crown_import/knight::base_cost), 900, "Knight kit must include the cost of the other pieces.")
	TEST_ASSERT_EQUAL(initial(/datum/crown_import/manatarms::base_cost), 540, "Check garrison equipment budget.")

	TEST_ASSERT_EQUAL(SELLPRICE_IRON_INGOT, 14, "Iron must remain below steel.")
	TEST_ASSERT_EQUAL(SELLPRICE_CLOTH, 3, "Common cloth should retain its main price.")
	TEST_ASSERT_EQUAL(SELLPRICE_WOOD, 3, "Wood should retain its main price.")
	TEST_ASSERT(GLOB.derived_sellprices[/obj/machinery/light/rogue/candle/floorcandle] > 0, "Multi-output materials must not erase the finished candle price.")
	TEST_ASSERT_EQUAL(SELLPRICE_GRAIN, 3, "Grain should retain its main price.")
	TEST_ASSERT_EQUAL(SELLPRICE_CURED_LEATHER, 3, "Cured leather should retain its main price.")
	TEST_ASSERT_EQUAL(SELLPRICE_HEALTH_POTION, 20, "Keep common healing affordable.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/food/hardtack::cost) <= 2 * rookie_pay, "Two rookie payments must buy a hardtack pack.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/medicine/bandages::cost) <= guard_pay, "One guard payment must cover bandages.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/potions/healthpot::cost) <= guard_pay, "One guard payment must cover a healing potion.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/light_armor/padded_gambeson::cost) <= knight_pay, "Padding should cost at most one knight payment.")
	TEST_ASSERT(SELLPRICE_COAL >= 6, "SELLPRICE_COAL must be >= 6.")
	TEST_ASSERT(initial(/obj/item/ingot/iron::sellprice) >= 20, "/obj/item/ingot/iron::sellprice must be >= 20.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_iron/chainmail_iron::cost) >= 35, "Iron chainmail merchant pack must cost >= 35.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_iron/hauberk_iron::cost) >= 55, "Iron hauberk merchant pack must cost >= 55.")

	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/armor_iron/chaincoif_iron], "The original iron coif must remain in the catalog.")
	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/armor_iron/chaincoif_iron_full], "The full iron coif must have its own entry.")
	TEST_ASSERT_EQUAL(initial(/obj/item/clothing/neck/roguetown/gorget/aventail/iron::smeltresult), /obj/item/ingot/iron, "Iron aventail must not recycle into steel.")

	// No crossbow -> steel ingot / steel statue arbitrage across merchant, cultural, or blackmarket packs.
	var/steel_ingot_sell = initial(/obj/item/ingot/steel::sellprice)
	var/steel_statue_sell = initial(/obj/item/roguestatue/steel::sellprice)
	TEST_ASSERT(initial(/datum/supply_pack/rogue/ranged_weapons/crossbow::cost) >= steel_ingot_sell, "Merchant crossbow pack must cost >= steel ingot sellprice.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/ranged_weapons/crossbow::cost) >= steel_statue_sell, "Merchant crossbow pack must cost >= steel statue sellprice.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/blackmarket_diplomacy/crossbow::cost) >= steel_statue_sell, "Blackmarket crossbow pack must cost >= steel statue sellprice.")
	var/etrusca_xbow_init = initial(/datum/supply_pack/rogue/etrusca/crossbow::cost)
	var/etrusca_xbow_worst = max(1, etrusca_xbow_init - round(etrusca_xbow_init * 0.1))
	var/etrusca_xbow_eff = round(round(etrusca_xbow_worst * (100 - TRADE_CULTURAL_SHIP_DISCOUNT_PERCENT) / 100) * KINSHIP_BUY_MULT)
	TEST_ASSERT(etrusca_xbow_eff >= steel_statue_sell, "Etruscan crossbow worst-case -10% discounted cost ([etrusca_xbow_eff]) must exceed steel statue sellprice ([steel_statue_sell]).")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_bronze/jackchains::cost) >= 135, "armor_bronze/jackchains (smelts to steel) must clear steel statue floor even at -10% roll.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_bronze/chainglovesbronze::cost) >= 40, "armor_bronze/chainglovesbronze must clear bronze ingot floor even at -10% roll.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/rawmats/copper::cost) >= 80, "rawmats/copper must clear 5x copper ingot floor even at -10% roll.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/rawmats/tin::cost) >= 115, "rawmats/tin must clear 5x tin ingot floor even at -10% roll.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/underdark/dagger::cost) >= 315, "underdark/dagger (smelts to silver) must clear silver statue floor even at -10% x 0.45x.")

	// Copperface blackmarket pricing & atc_sealed anti-arbitrage enforcement.
	TEST_ASSERT(initial(/datum/supply_pack/rogue/blackmarket_tools/prlegl::cost) >= initial(/obj/item/bodypart/l_leg/prosthetic::sellprice), "Blackmarket prosthetic left leg must cost >= sellprice.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/blackmarket_tools/prlegr::cost) >= initial(/obj/item/bodypart/r_leg/prosthetic::sellprice), "Blackmarket prosthetic right leg must cost >= sellprice.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/blackmarket_tools/chain::cost) >= initial(/obj/item/roguestatue/iron::sellprice), "Blackmarket chain must cost >= iron statue sellprice.")

	var/mob/living/carbon/human/buyer = allocate(/mob/living/carbon/human/consistent)
	var/obj/structure/roguemachine/blackmarket/copperface = allocate(/obj/structure/roguemachine/blackmarket)
	copperface.budget = 500
	TEST_ASSERT(!copperface.buy_pack(buyer, /datum/supply_pack/rogue/armor_steel/cuirass_steel), "Copperface must only sell its listed groups.")
	TEST_ASSERT_EQUAL(copperface.budget, 500, "Rejecting an unlisted pack must not charge the buyer.")
	var/bought_ok = copperface.buy_pack(buyer, /datum/supply_pack/rogue/blackmarket_tools/prlegl)
	TEST_ASSERT_EQUAL(bought_ok, TRUE, "Copperface buy_pack must succeed with sufficient budget.")
	var/obj/item/bodypart/l_leg/prosthetic/spawned_leg = locate(/obj/item/bodypart/l_leg/prosthetic) in get_turf(buyer)
	TEST_ASSERT(spawned_leg, "Copperface buy_pack must spawn purchased prosthetic leg.")
	allocated += spawned_leg
	TEST_ASSERT_EQUAL(spawned_leg.atc_sealed, TRUE, "Copperface-purchased items must be marked atc_sealed = TRUE.")

	// Brassface (bathvend) pricing & atc_sealed anti-arbitrage enforcement.
	var/iron_ingot_sell = initial(/obj/item/ingot/iron::sellprice)
	var/iron_statue_sell = initial(/obj/item/roguestatue/iron::sellprice)
	TEST_ASSERT_EQUAL(initial(/datum/supply_pack/rogue/bath_clothes/corslet/chain::cost), 80, "Check Brassface chain price relative to the regular armor range.")
	TEST_ASSERT_EQUAL(initial(/datum/supply_pack/rogue/bath_clothes/corslet/platehalf::cost), 160, "Check Brassface platehalf price relative to the regular armor range.")
	TEST_ASSERT_EQUAL(initial(/datum/supply_pack/rogue/bath_clothes/corslet/plate::cost), 320, "Check Brassface plate price relative to the regular armor range.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/bath_rogue/chains::cost) >= 3 * iron_statue_sell, "Brassface chains (3x) must cost >= 3x iron statue sellprice.")

	var/obj/structure/roguemachine/bathvend/brassface = allocate(/obj/structure/roguemachine/bathvend)
	brassface.budget = 500
	var/bath_bought_ok = brassface.buy_pack(buyer, /datum/supply_pack/rogue/bath_clothes/corslet/chain)
	TEST_ASSERT_EQUAL(bath_bought_ok, TRUE, "Brassface buy_pack must succeed with sufficient budget.")
	var/obj/item/clothing/suit/roguetown/armor/chainmail/bikini/spawned_corslet = locate(/obj/item/clothing/suit/roguetown/armor/chainmail/bikini) in get_turf(buyer)
	TEST_ASSERT(spawned_corslet, "Brassface buy_pack must spawn purchased chain corslet.")
	allocated += spawned_corslet
	TEST_ASSERT_EQUAL(spawned_corslet.atc_sealed, TRUE, "Brassface-purchased items must be marked atc_sealed = TRUE.")

	// Distinct armor_steel/steel/belt & belt/tasset packs + cultural pool replacements.
	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/armor_steel/steel/belt], "armor_steel/steel/belt must exist in SSmerchant.supply_packs.")
	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/armor_steel/steel/belt/tasset], "armor_steel/steel/belt/tasset must exist separately in SSmerchant.supply_packs.")
	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/naledi/katar], "naledi/katar cultural pack must exist.")
	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/etrusca/saildagger], "etrusca/saildagger cultural pack must exist.")
	TEST_ASSERT(SSmerchant.supply_packs[/datum/supply_pack/rogue/gronn/beardedaxe], "gronn/beardedaxe cultural pack must exist.")

	// Missed cultural & bandit steel pack scaling checks.
	TEST_ASSERT(initial(/datum/supply_pack/rogue/hammerhold/slayer_axe::cost) >= 1500, "Hammerhold slayer_axe must scale to steel tier (>= 1500).")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/hammerhold/slayer_greataxe::cost) >= 1875, "Hammerhold slayer_greataxe must scale to steel tier (>= 1875).")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/aavnr/freifechter_kit::cost) >= 850, "Aavnr freifechter_kit must scale to steel tier (>= 850).")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/aavnr/druzhina_kit::cost) >= 650, "Aavnr druzhina_kit must scale to steel tier (>= 650).")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/etrusca/vaquero_kit::cost) >= 550, "Etrusca vaquero_kit must scale to steel tier (>= 550).")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/Knave/gorget::cost) >= 45, "Knave/gorget must scale to >= 45.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/Knave/coif/steel::cost) >= 60, "Knave/coif/steel must scale to >= 60.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/Knight/Fullplate::cost) >= 280, "Knight/Fullplate must scale to >= 280.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/Knight/FlutedFullplate::cost) >= 450, "Knight/FlutedFullplate must scale to >= 450.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/Knight/Zweihandersword::cost) >= 100, "Knight/Zweihandersword must scale to >= 100.")

	// Catalog-wide invariant across ALL Mammon packs (Goldface, Silverface, Copperface, Brassface, Cultural):
	// - Public, blackmarket, & Brassface packs must not undercut steel/iron/silver/gold/blacksteel statue or bronze/copper/tin ingot sellprice, even at worst-case -10% (_pack.dm New()).
	// - Cultural Stock packs AND all packs in SSmerchant_trade.realms cultural_stock_pool (with 50% ship discount + 10% kinship = 0.45x)
	//   must not undercut steel/iron/silver/gold/blacksteel statue or bronze/copper/tin ingot sellprice on EITHER rolled SP.cost OR worst-case -10% (_pack.dm New()).
	var/silver_ingot_sell = initial(/obj/item/ingot/silver::sellprice)
	var/silver_statue_sell = initial(/obj/item/roguestatue/silver::sellprice)
	var/gold_ingot_sell = initial(/obj/item/ingot/gold::sellprice)
	var/gold_statue_sell = initial(/obj/item/roguestatue/gold::sellprice)
	var/blacksteel_ingot_sell = initial(/obj/item/ingot/blacksteel::sellprice)
	var/blacksteel_statue_sell = initial(/obj/item/roguestatue/blacksteel::sellprice)
	var/bronze_ingot_sell = initial(/obj/item/ingot/bronze::sellprice)
	var/copper_ingot_sell = initial(/obj/item/ingot/copper::sellprice)
	var/tin_ingot_sell = initial(/obj/item/ingot/tin::sellprice)
	var/list/non_mammon_groups = list(
		"Knave", "Knight", "Brigand", "Sellsword", "Sawbones", "Mage", "Iconoclast", "Pioneer",
		"Supplies", "Medicaments", "Clothing",
	)
	var/list/cultural_pool_packs = list()
	if(SSmerchant_trade)
		for(var/rid in SSmerchant_trade.realms)
			var/datum/foreign_realm/R = SSmerchant_trade.realms[rid]
			if(R?.cultural_stock_pool)
				cultural_pool_packs |= R.cultural_stock_pool
	for(var/pack_path in SSmerchant.supply_packs)
		var/datum/supply_pack/SP = SSmerchant.supply_packs[pack_path]
		if(!SP || (SP.group in non_mammon_groups))
			continue
		if(istype(SP, /datum/supply_pack/rogue/armor_steel) && length(SP.contains) == 1)
			var/local_price = GLOB.derived_sellprices[SP.contains[1]]
			var/lowest_import = initial(SP.cost) - round(initial(SP.cost) * 0.1)
			if(local_price)
				TEST_ASSERT(lowest_import > local_price, "Steel armor [SP.type] undercuts the local recipe at the bottom of the import range.")
		var/steel_items = 0
		var/iron_items = 0
		var/silver_items = 0
		var/gold_items = 0
		var/blacksteel_items = 0
		var/bronze_items = 0
		var/copper_items = 0
		var/tin_items = 0
		for(var/item_path in SP.contains)
			var/obj/item/I_proto = item_path
			var/smelt_type = initial(I_proto.smeltresult)
			if(smelt_type == /obj/item/ingot/steel || smelt_type == /obj/item/ingot/steelholy)
				steel_items++
			else if(smelt_type == /obj/item/ingot/iron)
				iron_items++
			else if(smelt_type == /obj/item/ingot/silver)
				silver_items++
			else if(smelt_type == /obj/item/ingot/gold)
				gold_items++
			else if(smelt_type == /obj/item/ingot/blacksteel)
				blacksteel_items++
			else if(smelt_type == /obj/item/ingot/bronze)
				bronze_items++
			else if(smelt_type == /obj/item/ingot/copper)
				copper_items++
			else if(smelt_type == /obj/item/ingot/tin)
				tin_items++
		if(steel_items > 0 || iron_items > 0 || silver_items > 0 || gold_items > 0 || blacksteel_items > 0 || bronze_items > 0 || copper_items > 0 || tin_items > 0)
			var/min_statue_floor = (steel_items * steel_statue_sell) + (iron_items * iron_statue_sell) + (silver_items * silver_statue_sell) + (gold_items * gold_statue_sell) + (blacksteel_items * blacksteel_statue_sell) + (bronze_items * bronze_ingot_sell) + (copper_items * copper_ingot_sell) + (tin_items * tin_ingot_sell)
			var/min_ingot_floor = (steel_items * steel_ingot_sell) + (iron_items * iron_ingot_sell) + (silver_items * silver_ingot_sell) + (gold_items * gold_ingot_sell) + (blacksteel_items * blacksteel_ingot_sell) + (bronze_items * bronze_ingot_sell) + (copper_items * copper_ingot_sell) + (tin_items * tin_ingot_sell)
			var/worst_cost = max(1, initial(SP.cost) - round(initial(SP.cost) * 0.1))
			if(SP.group == "Cultural Stock" || (SP.type in cultural_pool_packs))
				var/cultural_eff_rolled = max(1, round(round(SP.cost * (100 - TRADE_CULTURAL_SHIP_DISCOUNT_PERCENT) / 100) * KINSHIP_BUY_MULT))
				var/cultural_eff_worst = max(1, round(round(worst_cost * (100 - TRADE_CULTURAL_SHIP_DISCOUNT_PERCENT) / 100) * KINSHIP_BUY_MULT))
				TEST_ASSERT(cultural_eff_rolled >= min_statue_floor, "Cultural pack [SP.type] (rolled=[SP.cost], eff_rolled=[cultural_eff_rolled]) must not undercut smelted statue/ingot floor ([min_statue_floor]: S=[steel_items] I=[iron_items] Ag=[silver_items] Au=[gold_items] BS=[blacksteel_items] Br=[bronze_items] Cu=[copper_items] Sn=[tin_items]).")
				TEST_ASSERT(cultural_eff_worst >= min_statue_floor, "Cultural pack [SP.type] (initial=[initial(SP.cost)], worst_-10%=[worst_cost], eff_worst=[cultural_eff_worst]) must not undercut smelted statue/ingot floor ([min_statue_floor]: S=[steel_items] I=[iron_items] Ag=[silver_items] Au=[gold_items] BS=[blacksteel_items] Br=[bronze_items] Cu=[copper_items] Sn=[tin_items]).")
			else
				TEST_ASSERT(initial(SP.cost) >= min_statue_floor, "Supply pack [SP.type] (initial cost=[initial(SP.cost)]) must not undercut smelted statue/ingot floor ([min_statue_floor]: S=[steel_items] I=[iron_items] Ag=[silver_items] Au=[gold_items] BS=[blacksteel_items] Br=[bronze_items] Cu=[copper_items] Sn=[tin_items]).")
				TEST_ASSERT(worst_cost >= min_statue_floor, "Supply pack [SP.type] (initial=[initial(SP.cost)], worst_-10%=[worst_cost]) must not undercut smelted statue/ingot floor ([min_statue_floor]: S=[steel_items] I=[iron_items] Ag=[silver_items] Au=[gold_items] BS=[blacksteel_items] Br=[bronze_items] Cu=[copper_items] Sn=[tin_items]).")
				TEST_ASSERT(SP.cost >= min_ingot_floor, "Supply pack [SP.type] (rolled cost=[SP.cost]) must not undercut smelted ingot floor ([min_ingot_floor]: S=[steel_items] I=[iron_items] Ag=[silver_items] Au=[gold_items] BS=[blacksteel_items] Br=[bronze_items] Cu=[copper_items] Sn=[tin_items]).")
				TEST_ASSERT(SP.cost >= min_statue_floor, "Supply pack [SP.type] (rolled cost=[SP.cost]) must not undercut smelted statue/ingot floor ([min_statue_floor]: S=[steel_items] I=[iron_items] Ag=[silver_items] Au=[gold_items] BS=[blacksteel_items] Br=[bronze_items] Cu=[copper_items] Sn=[tin_items]).")
	return TRUE
