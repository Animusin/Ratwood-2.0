/// A modified client can send any type path to a menu. Only what the menu offers may be created.
/datum/unit_test/forged_menu_types/Run()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	user.mind_initialize()

	var/datum/component/personal_crafting/crafting = user.GetComponent(/datum/component/personal_crafting) || user.AddComponent(/datum/component/personal_crafting)
	for(var/forged in list(null, /datum/admins, /datum/controller/master, /obj/item/rogueweapon, /datum/crafting_recipe, /datum/crafting_recipe/roguetown/ceramics/clay))
		TEST_ASSERT_NULL(crafting.get_offered_recipe(user, forged), "Crafting must refuse [forged].")
	var/offered = 0
	for(var/datum/crafting_recipe/recipe as anything in GLOB.crafting_recipes)
		var/datum/crafting_recipe/found = crafting.get_offered_recipe(user, recipe.type)
		if(!found)
			continue
		offered++
		TEST_ASSERT_EQUAL(found.type, recipe.type, "The exact recipe must be found.")
	TEST_ASSERT(offered > 100, "Ordinary recipes must stay craftable, got [offered].")

	var/datum/aspect_picker/picker = new(user)
	allocated += picker
	var/choices = 0
	var/pointbuys = 0
	for(var/aspect_path in GLOB.magic_aspect_singletons)
		var/datum/magic_aspect/aspect = GLOB.magic_aspect_singletons[aspect_path]
		for(var/pointbuy in list(FALSE, TRUE))
			TEST_ASSERT(!picker.aspect_offers_spell("[aspect_path]", "/datum/admins", pointbuy), "[aspect_path] must refuse a type that is not a spell.")
		for(var/spell_path in aspect.choice_spells)
			choices++
			TEST_ASSERT(picker.aspect_offers_spell("[aspect_path]", "[spell_path]"), "[spell_path] must stay a choice of [aspect_path].")
		for(var/spell_path in aspect.pointbuy_spells)
			pointbuys++
			TEST_ASSERT(picker.aspect_offers_spell("[aspect_path]", "[spell_path]", TRUE), "[spell_path] must stay for sale in [aspect_path].")
	TEST_ASSERT(choices && pointbuys, "Both kinds of spell must have been checked, got [choices] and [pointbuys].")
	TEST_ASSERT(!picker.aspect_offers_spell("/datum/admins", "/datum/admins"), "An unknown aspect offers nothing.")

	var/obj/structure/roguemachine/titan/titan = allocate(/obj/structure/roguemachine/titan)
	titan.rite_selection_data = list(
		list("type_path" = "/datum/usurpation_rite/stolen_crown", "eligible" = TRUE),
		list("type_path" = "/datum/usurpation_rite/velvet_revel", "eligible" = FALSE),
	)
	TEST_ASSERT(titan.is_rite_offered(/datum/usurpation_rite/stolen_crown), "An eligible rite must be allowed.")
	TEST_ASSERT(!titan.is_rite_offered(/datum/usurpation_rite/velvet_revel), "An ineligible rite must be refused.")
	TEST_ASSERT(!titan.is_rite_offered(/datum/admins), "Anything that is not a rite must be refused.")

/// Links to admin objects can be sent by anyone who guesses the ref.
/datum/unit_test/forged_admin_links/proc/send_link(mob/sender, datum/target, list/href_list)
	var/old_usr = usr
	usr = sender
	target.Topic("", href_list)
	usr = old_usr

/datum/unit_test/forged_admin_links/Run()
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human/consistent)
	var/datum/round_event_control/event = new
	allocated += event
	event.triggering = TRUE
	send_link(player, event, list("cancel" = "1"))
	TEST_ASSERT(event.triggering, "A player must not cancel an event.")

	var/datum/scheduled_event/scheduled = new(event, world.time + 10 MINUTES)
	allocated += scheduled
	SSgamemode.scheduled_events += scheduled
	send_link(player, scheduled, list("action" = "cancel"))
	var/kept = !QDELETED(scheduled) && (scheduled in SSgamemode.scheduled_events)
	SSgamemode.scheduled_events -= scheduled
	TEST_ASSERT(kept, "A player must not cancel a scheduled event.")

/// Logs are read by more people than may hold the keys.
/datum/unit_test/log_redaction/Run()
	TEST_ASSERT_EQUAL(redact_admin_token("?_src_=holder;admin_token=123456;ban=x"), "?_src_=holder;admin_token=<hidden>;ban=x", "The admin token must be hidden.")
	TEST_ASSERT_EQUAL(redact_admin_token("?src=x;key=SomePlayer"), "?src=x;key=SomePlayer", "Player keys must stay readable.")
	TEST_ASSERT_EQUAL(redact_topic_key("?ahelp&key=secret&msg=hi"), "?ahelp&key=<hidden>&msg=hi", "The shared key must be hidden.")
	TEST_ASSERT_EQUAL(redact_topic_key("key=secret"), "key=<hidden>", "A leading key must be hidden.")
	TEST_ASSERT_EQUAL(redact_topic_key("?monkey=banana"), "?monkey=banana", "Other values must stay readable.")
