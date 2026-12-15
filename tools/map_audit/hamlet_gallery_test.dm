// Include only in a disposable local DME. In a normal dungeon, check each
// generated gallery in place. The fixture additionally joins one to a cistern.
SUBSYSTEM_DEF(hamlet_gallery_test)
	name = "Hamlet gallery test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_gallery_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_test)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_gallery_test/proc/walk_route(mob/living/carbon/human/H, route, backwards = FALSE)
	var/static/list/steps = list("N" = NORTH, "S" = SOUTH, "E" = EAST, "W" = WEST)
	for(var/i in 1 to length(route))
		var/n = backwards ? length(route) + 1 - i : i
		var/d = steps[copytext(route, n, n+1)]
		if(backwards)
			d = turn(d, 180)
		var/turf/next = get_step(H, d)
		var/obj/structure/stairs/S = locate() in H.loc
		var/turf/dest = S ? S.get_transit_destination(d) : next
		var/obj/structure/mineral_door/D = locate() in dest
		if(D && D.density)
			if(D.locked || !H.Adjacent(D))
				log_world("GALLERY locked [dest.x],[dest.y],[dest.z]")
				return FALSE
			H.myPath = list(dest)
			D.attack_hand(H)
			sleep(4)
		H.Move(next, d)
		sleep(2)
		if(get_turf(H) != dest)
			log_world("GALLERY blocked [H.x],[H.y],[H.z] toward [dest.x],[dest.y],[dest.z]")
			return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_gallery_test/proc/check_room(mob/living/carbon/human/H, fixture)
	var/turf/start = get_turf(H)
	// Cross the nave along the aisle. Walking between consecutive bench
	// rows can be blocked even though the seats have zero density.
	var/through = "NNNNNNNWWWWWNNNNEEEENNNE"
	if(!walk_route(H, through) || get_turf(H) != locate(start.x, start.y+14, start.z))
		return FALSE
	var/obj/item/reward
	if(fixture)
		var/approach = "NNNNNNNNEE"
		if(!walk_route(H, approach))
			return FALSE
		var/obj/structure/closet/crate/chest/C = locate() in get_step(H, NORTH)
		if(C?.name != "sluice keeper's box" || C.locked || !H.Adjacent(C))
			return FALSE
		if(!(locate(/obj/item/rogueore/copper) in C) || !(locate(/obj/item/rogueore/tin) in C))
			return FALSE
		reward = locate(/obj/item/rogueore/coal) in C
		if(!reward || !C.open(H) || !H.Adjacent(reward))
			return FALSE
		reward.attack_hand(H)
		if(reward.loc != H)
			return FALSE
		C.close(H)
		if(!walk_route(H, approach, TRUE))
			return FALSE
		log_world("GALLERY retrieved [reward.type]")
	if(!walk_route(H, through, TRUE) || get_turf(H) != start || (fixture && reward?.loc != H))
		return FALSE
	log_world("GALLERY returned [H.x],[H.y],[H.z]")
	if(!walk_route(H, "NNNNNNN"))
		return FALSE
	var/turf/center = locate(start.x, start.y+7, start.z)
	for(var/d in list(EAST, WEST, NORTH))
		var/route
		var/turf/target
		switch(d)
			if(EAST)
				route = "EEEEEEE"
				target = locate(start.x+7, start.y+7, start.z)
			if(WEST)
				route = "WWWWWWW"
				target = locate(start.x-7, start.y+7, start.z)
			if(NORTH)
				// Enter from the foot of the stairs. Retracing an approach
				// from the north would immediately take us upstairs again.
				route = "SSSSEEEEENNWNNNNNNNWWWW"
				target = locate(start.x, start.y+12, start.z+1)
		if(!walk_route(H, route) || get_turf(H) != target || !walk_route(H, route, TRUE) || get_turf(H) != center)
			return FALSE
		log_world("GALLERY round trip [target.x],[target.y],[target.z]")
	return TRUE

/datum/controller/subsystem/hamlet_gallery_test/proc/run_test()
	var/checked = 0
	var/errors = 0
	var/cache_checked = FALSE
	var/fixture = fexists("tmp/production/vigil-fixture")
	for(var/obj/structure/chair/wood/rogue/throne/seat in world)
		if(seat.z != SSmapping.station_start+5 || !(locate(/obj/structure/stairs/stone) in locate(seat.x+5,seat.y-8,seat.z)))
			continue
		var/turf/start = locate(seat.x, seat.y-12, seat.z)
		var/test_cache = fixture && start.x == 99 && start.y == 115
		var/mob/living/carbon/human/consistent/H = new(start)
		H.mind_initialize()
		H.cmode = FALSE
		if(!check_room(H, test_cache))
			log_world("GALLERY failed [start.x],[start.y] stopped at [H.x],[H.y],[H.z]")
			errors++
		else if(test_cache)
			cache_checked = TRUE
		qdel(H)
		checked++
	if(!checked || (fixture && !cache_checked))
		errors++
	log_world("GALLERY complete checked=[checked] errors=[errors]")
