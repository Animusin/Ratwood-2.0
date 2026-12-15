// Include only in a disposable, unoccupied test world.
/datum/outfit/job/roguetown/hamlet_callback_test
	var/calls = 0

/datum/outfit/job/roguetown/hamlet_callback_test/choose_loadout(mob/living/carbon/human/H)
	calls++

SUBSYSTEM_DEF(hamlet_outfit_test)
	name = "Delayed outfit storage test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_outfit_test/Initialize()
	if(length(GLOB.clients))
		CRASH("Expected an empty test server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_outfit_test/proc/run_checks()
	var/turf/start
	for(var/obj/effect/landmark/start/L as anything in GLOB.start_landmarks_list)
		if(isfloorturf(get_turf(L)))
			start = get_turf(L)
			break
	if(!start)
		CRASH("No start on an ordinary floor")
	var/mob/living/carbon/human/consistent/actor = new(start)
	var/datum/outfit/gear = new
	gear.backpack_contents = list(/obj/item/book/rogue/yeoldecookingmanual = 2)
	gear.equip(actor)
	var/list/books = list()
	for(var/obj/item/book/rogue/yeoldecookingmanual/manual in actor)
		books += manual
	if(length(books) != 2)
		CRASH("Expected two overflow items before the timer")
	var/obj/item/retained = books[1]
	var/obj/item/removed = books[2]
	qdel(removed)
	var/rejected = !gear.move_storage(removed, start) && !gear.move_storage(retained, null)
	var/pending = retained.loc == actor
	var/datum/outfit/job/roguetown/hamlet_callback_test/choice = new
	var/mob/living/carbon/human/consistent/removed_actor = new(start)
	addtimer(CALLBACK(choice, TYPE_PROC_REF(/datum/outfit/job/roguetown, choose_loadout_if_present), actor), 5 SECONDS)
	addtimer(CALLBACK(choice, TYPE_PROC_REF(/datum/outfit/job/roguetown, choose_loadout_if_present), removed_actor), 5 SECONDS)
	qdel(removed_actor)
	sleep(6 SECONDS)
	var/arrived = !QDELETED(retained) && retained.loc == start
	var/success = rejected && pending && arrived && QDELETED(removed) && choice.calls == 1
	log_world("CHOICE callbacks=[choice.calls]")
	qdel(choice)
	log_world("OVERFLOW complete rejected=[rejected] pending=[pending] arrived=[arrived] success=[success]")
	qdel(retained)
	qdel(actor)
	qdel(gear)
