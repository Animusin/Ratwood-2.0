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

	TEST_ASSERT(cuirass_recipe, "Steel cuirass recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(fullplate_recipe, "Steel fullplate recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(fluted_fullplate_recipe, "Fluted steel fullplate recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(fluted_recipe, "Fluted steel cuirass recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(haubergeon_recipe, "Steel haubergeon recipe must exist in GLOB.anvil_recipes.")
	TEST_ASSERT(dwarven_recipe, "Dwarven plate recipe must exist in GLOB.anvil_recipes.")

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

	// Case 4: Non-expert cannot hammer an already-started hard_skill_gate plate workpiece.
	var/obj/item/rogueweapon/hammer/hammer = allocate(/obj/item/rogueweapon/hammer)
	var/health_before = forging_comp.bar_health
	smith.adjust_skillrank_down_to(/datum/skill/craft/armorsmithing, SKILL_LEVEL_JOURNEYMAN, TRUE)
	REMOVE_TRAIT(smith, TRAIT_SMITHING_EXPERT, TRAIT_SOURCE_UNIT_TESTS)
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
	return TRUE

/datum/unit_test/realistic_economy_pricing

/datum/unit_test/realistic_economy_pricing/Run()
	// Steel defines, ingots, and material baselines (~3x steel overhaul).
	TEST_ASSERT_EQUAL(SELLPRICE_STEEL_INGOT, 45, "SELLPRICE_STEEL_INGOT must be raised to 45.")
	TEST_ASSERT_EQUAL(initial(/obj/item/ingot/steel::sellprice), 60, "/obj/item/ingot/steel::sellprice must be 60.")
	TEST_ASSERT_EQUAL(initial(/obj/item/ingot/steelholy::sellprice), 65, "/obj/item/ingot/steelholy::sellprice must be 65.")
	TEST_ASSERT_EQUAL(initial(/obj/item/ingot/blacksteel::sellprice), 250, "/obj/item/ingot/blacksteel::sellprice must be 250.")

	TEST_ASSERT_EQUAL(GLOB.material_baseline_prices[/obj/item/ingot/steel], 45, "Steel ingot baseline price must be 45.")
	TEST_ASSERT(GLOB.material_baseline_prices[/obj/item/ingot/steelholy] >= 48, "Holysteel ingot baseline price must scale with steel.")
	TEST_ASSERT(GLOB.material_baseline_prices[/obj/item/ingot/blacksteel] >= 180, "Blacksteel ingot baseline price must scale with steel.")
	TEST_ASSERT(GLOB.material_baseline_prices[/obj/item/roguegear] >= 10, "Roguegear baseline price must scale with steel.")

	// Derived plate sellprice & get_real_price().
	var/fullplate_derived = GLOB.derived_sellprices[/obj/item/clothing/suit/roguetown/armor/plate/full]
	TEST_ASSERT(fullplate_derived >= 200, "Derived sellprice for steel fullplate ([fullplate_derived]) must reflect 3x steel & extra complexity.")
	var/obj/item/clothing/suit/roguetown/armor/plate/full/fp = allocate(/obj/item/clothing/suit/roguetown/armor/plate/full)
	TEST_ASSERT(fp.get_real_price() >= 200, "Steel fullplate get_real_price() ([fp.get_real_price()]) must be >= 200.")

	// Steel merchant packs & crown imports.
	TEST_ASSERT_EQUAL(initial(/datum/supply_pack/rogue/armor_steel/fullplate::cost), 1050, "Merchant steel fullplate pack must cost 1050.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_steel/cuirass_steel::cost) >= 250, "Merchant steel cuirass pack must cost >= 250.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_steel/halfplate::cost) >= 350, "Merchant steel halfplate pack must cost >= 350.")
	TEST_ASSERT_EQUAL(initial(/datum/crown_import/knight::base_cost), 1500, "Crown import Knight crate must cost 1500.")
	TEST_ASSERT_EQUAL(initial(/datum/crown_import/manatarms::base_cost), 750, "Crown import Man-at-Arms crate must cost 750.")

	// General economy (~1.33x-1.5x across non-steel trade goods, ingots, and packs).
	TEST_ASSERT(SELLPRICE_IRON_INGOT >= 14, "SELLPRICE_IRON_INGOT must be >= 14.")
	TEST_ASSERT(SELLPRICE_CLOTH >= 4, "SELLPRICE_CLOTH must be >= 4.")
	TEST_ASSERT(SELLPRICE_HEALTH_POTION >= 25, "SELLPRICE_HEALTH_POTION must be >= 25.")
	TEST_ASSERT(SELLPRICE_COAL >= 6, "SELLPRICE_COAL must be >= 6.")
	TEST_ASSERT(initial(/obj/item/ingot/iron::sellprice) >= 20, "/obj/item/ingot/iron::sellprice must be >= 20.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_iron/chainmail_iron::cost) >= 35, "Iron chainmail merchant pack must cost >= 35.")
	TEST_ASSERT(initial(/datum/supply_pack/rogue/armor_iron/hauberk_iron::cost) >= 55, "Iron hauberk merchant pack must cost >= 55.")
	return TRUE
