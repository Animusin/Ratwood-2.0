// Include only in a disposable, unoccupied Hamlet DME.
// Test short interactions on the loaded map, not combat or pathfinding.
SUBSYSTEM_DEF(hamlet_forest_test)
	name = "Hamlet forest paths"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/list/pursuit
	var/list/awake
	var/expedition = FALSE

/datum/controller/subsystem/hamlet_forest_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	if(fexists("tmp/production/photos.json"))
		return SS_INIT_SUCCESS
	Master.sleep_offline_after_initializations = FALSE
	if(fexists("tmp/production/wash-road"))
		addtimer(CALLBACK(src, PROC_REF(wash_road)), 4 SECONDS)
		return SS_INIT_SUCCESS
	var/marsh = fexists("tmp/production/marsh-road")
	if(marsh && !fexists("tmp/production/forest-rewards"))
		addtimer(CALLBACK(src, PROC_REF(marsh_road)), 7 SECONDS)
		return SS_INIT_SUCCESS
	var/church = fexists("tmp/production/church-run")
	if(church && !fexists("tmp/production/forest-rewards"))
		addtimer(CALLBACK(src, PROC_REF(church_run)), 7 SECONDS)
		return SS_INIT_SUCCESS
	expedition = fexists("tmp/production/forest-rewards")
	if(expedition || fexists("tmp/production/river-bank"))
		pursuit = list()
		awake = list()
		SSmobs.runlevels |= RUNLEVEL_LOBBY
		SShumannpc.runlevels |= RUNLEVEL_LOBBY
		SSai_controllers.runlevels |= RUNLEVEL_LOBBY
		SSai_movement.runlevels |= RUNLEVEL_LOBBY
		SSai_behaviors.runlevels |= RUNLEVEL_LOBBY
		SSmovement.runlevels |= RUNLEVEL_LOBBY
		SSiconupdates.runlevels |= RUNLEVEL_LOBBY
		if(marsh)
			addtimer(CALLBACK(src, PROC_REF(marsh_road)), 7 SECONDS)
		else if(church)
			addtimer(CALLBACK(src, PROC_REF(church_run)), 7 SECONDS)
		else if(expedition)
			addtimer(CALLBACK(src, PROC_REF(try_rewards)), 7 SECONDS)
		else
			addtimer(CALLBACK(src, PROC_REF(bank)), 7 SECONDS)
		return SS_INIT_SUCCESS
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_forest_test/proc/walk_path(mob/living/carbon/human/H, list/steps, reverse = FALSE)
	for(var/n in 1 to length(steps))
		var/direction = reverse ? turn(steps[length(steps)+1-n],180) : steps[n]
		var/turf/dest = get_step(H,direction)
		var/obj/structure/stairs/S = locate() in H.loc
		if(S)
			dest = S.get_transit_destination(direction)
		if(!dest || istype(dest,/turf/open/transparent/openspace))
			log_world("GROVE missing floor from [H.x],[H.y],[H.z] dir=[direction]")
			return FALSE
		H.Move(get_step(H,direction),direction)
		// Allow a second per step below ground when the local AI is active.
		var/samples = pursuit && H.z == SSmapping.station_start+7 ? 5 : 1
		for(var/i in 1 to samples)
			sleep(2)
			if(!pursuit)
				continue
			if(expedition)
				observe(H)
				continue
			for(var/mob/living/carbon/human/species/goblin/npc/G in range(10,H))
				if(G.mode != NPC_AI_SLEEP && G.mode != NPC_AI_OFF && (G in SShumannpc.processing))
					awake |= G
				if(G.target == H || (H in G.enemies))
					pursuit |= G
		if(get_turf(H) != dest)
			log_world("GROVE blocked at [H.x],[H.y],[H.z] toward [dest.x],[dest.y],[dest.z]")
			return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_forest_test/proc/open_and_take(mob/living/carbon/human/H, x, y, kind)
	var/turf/T = locate(x,y,H.z)
	var/obj/structure/closet/crate/C = locate() in T
	if(!C || C.locked || C.opened || !H.Adjacent(C))
		return
	var/obj/item/I = locate(kind) in C
	if(!I || !C.open(H) || !H.Adjacent(I))
		return
	I.attack_hand(H)
	C.close(H)
	if(H.get_active_held_item() == I && !C.opened)
		return I

/datum/controller/subsystem/hamlet_forest_test/proc/house(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/steps = list(WEST,WEST,WEST,NORTH,EAST,EAST,EAST,EAST)
	var/obj/structure/bed/B = locate() in locate(62,117,H.z+1)
	if(!walk_path(H,steps) || !B || !H.Adjacent(B))
		return FALSE
	var/obj/item/cloth = open_and_take(H,63,117,/obj/item/natural/cloth)
	return cloth && walk_path(H,steps,TRUE) && get_turf(H) == start && cloth.loc == H

/datum/controller/subsystem/hamlet_forest_test/proc/wizard(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/steps = list(SOUTH,SOUTH,SOUTH,SOUTH,EAST,EAST,EAST)
	if(!walk_path(H,steps))
		return FALSE
	var/obj/item/sample = open_and_take(H,69,9,/obj/item)
	return sample && walk_path(H,steps,TRUE) && get_turf(H) == start && sample.loc == H

// Test both banks after the trees and river have initialized.
/datum/controller/subsystem/hamlet_forest_test/proc/ford(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/steps = list(NORTH,NORTH,NORTH,EAST,NORTH,NORTH,EAST,EAST,EAST,EAST,EAST,NORTH,NORTH,NORTH,EAST,EAST)
	if(!walk_path(H,steps) || !at_scroll(H,38,55))
		return FALSE
	return walk_path(H,steps,TRUE) && get_turf(H) == start

// Walk in from the road, read all three desks, then test both sides of the seal.
/datum/controller/subsystem/hamlet_forest_test/proc/observatory(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/entry = list(EAST,EAST,EAST,EAST,EAST,EAST,EAST,EAST,NORTH,NORTH,EAST,EAST,EAST,EAST,EAST)
	var/list/bank = list(EAST,EAST,EAST,EAST,SOUTH,EAST,EAST)
	var/list/hearth = list(EAST,NORTH)
	var/list/roof = list(EAST,SOUTH,SOUTH,SOUTH,EAST,EAST,NORTH,NORTH,NORTH,WEST,NORTH)
	var/list/globe = list(SOUTH,WEST,WEST)
	var/list/library = list(NORTH,NORTH,NORTH,EAST,NORTH,EAST)
	var/list/seal = list(SOUTH,SOUTH,SOUTH,EAST,EAST,EAST,EAST)
	var/list/case_path = list(EAST,EAST,EAST,EAST)
	if(!walk_path(H,entry) || !walk_path(H,bank) || !walk_path(H,bank,TRUE))
		return FALSE
	if(!walk_path(H,hearth) || !at_scroll(H,69,16) || !walk_path(H,hearth,TRUE))
		return FALSE
	if(!walk_path(H,roof) || H.z != start.z+1)
		return FALSE
	var/obj/structure/telescope/scope = locate() in locate(69,16,H.z)
	if(!scope || !H.Adjacent(scope) || !walk_path(H,globe) || !at_scroll(H,66,14))
		return FALSE
	if(!walk_path(H,globe,TRUE) || !walk_path(H,roof,TRUE) || !walk_path(H,library) || H.z != start.z-1)
		return FALSE
	if(!at_scroll(H,70,19) || !at_scroll(H,70,18) || !walk_path(H,seal))
		return FALSE
	var/obj/structure/secret_wall_controller/wall = locate() in locate(74,15,H.z)
	var/obj/structure/lever/release = locate() in locate(75,16,H.z)
	if(!wall || !release || !(release in wall.redstone_attached) || wall.is_open)
		return FALSE
	H.say("The river remembers")
	sleep(16)
	if(wall.is_open)
		return FALSE
	H.say("The river remembers the sky")
	sleep(16)
	if(!wall.is_open || !walk_path(H,case_path))
		return FALSE
	var/obj/item/moon = open_and_take(H,78,15,/obj/item/clothing/neck/roguetown/psicross/noc/bronze)
	if(!moon || !walk_path(H,list(WEST,WEST)) || !H.Adjacent(release))
		return FALSE
	for(var/n in 1 to 2)
		release.attack_hand(H)
		sleep(16)
		if(wall.is_open != (n == 2))
			return FALSE
	if(!walk_path(H,list(WEST,WEST)))
		return FALSE
	H.say("The river remembers the sky")
	sleep(16)
	return !wall.is_open && walk_path(H,seal,TRUE) && walk_path(H,library,TRUE) && walk_path(H,entry,TRUE) && get_turf(H) == start && moon.loc == H

/datum/controller/subsystem/hamlet_forest_test/proc/at_scroll(mob/living/carbon/human/H, x, y)
	var/obj/item/paper/scroll/page = locate() in locate(x,y,H.z)
	return page && length(page.info) && H.Adjacent(page)

// The silk store and the cave exit use opposite ends of one counterweight.
/datum/controller/subsystem/hamlet_forest_test/proc/dyehouse(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/steps = list(EAST,EAST,EAST,EAST,EAST,NORTH,NORTH,NORTH)
	var/list/stairs = list(WEST,WEST,WEST,WEST)
	var/list/stock = list(EAST,NORTH,NORTH,EAST,EAST,EAST,EAST,EAST)
	if(!walk_path(H,steps) || !at_scroll(H,107,93) || !walk_path(H,stairs) || H.z != start.z-1)
		return FALSE
	var/list/notice = list(NORTH,NORTH)
	if(!walk_path(H,notice) || !at_scroll(H,102,95) || !walk_path(H,notice,TRUE))
		return FALSE
	var/obj/structure/bars/passage/silk = locate() in locate(105,94,H.z)
	var/obj/structure/bars/passage/south = locate() in locate(102,90,H.z)
	var/obj/structure/lever/shuttle = locate() in locate(101,92,H.z)
	var/obj/structure/lever/store = locate() in locate(107,95,H.z)
	var/obj/structure/lever/outer = locate() in locate(101,89,H.z)
	if(!silk?.density || !south || south.density || !shuttle || !store || !outer || !H.Adjacent(shuttle))
		return FALSE
	for(var/obj/structure/lever/L in list(shuttle,store,outer))
		if(!(silk in L.redstone_attached) || !(south in L.redstone_attached))
			return FALSE
	shuttle.attack_hand(H)
	sleep(16)
	if(silk.density || !south.density || !walk_path(H,stock))
		return FALSE
	var/obj/item/thread = open_and_take(H,109,94,/obj/item/natural/silk)
	if(!thread || !at_scroll(H,108,95) || !H.Adjacent(store))
		return FALSE
	var/turf/cave = locate(102,89,H.z)
	var/mob/living/carbon/human/consistent/partner = new(cave)
	partner.mind_initialize()
	partner.cmode = FALSE
	if(expedition)
		partner.enable_client_mobs_in_contents()
	var/success = partner.Adjacent(outer)
	if(success)
		outer.attack_hand(partner)
		sleep(16)
		success = silk.density && !south.density && walk_path(partner,list(NORTH,NORTH,NORTH))
	if(success)
		store.attack_hand(H)
		sleep(16)
		success = !silk.density && south.density && walk_path(H,stock.Copy(2),TRUE) && H.Adjacent(partner)
	if(success)
		shuttle.attack_hand(partner)
		sleep(16)
		success = silk.density && !south.density && walk_path(partner,list(SOUTH,SOUTH,SOUTH)) && get_turf(partner) == cave
	if(expedition)
		success = success && partner.stat == CONSCIOUS
		log_world("GROVE store partner returned=[partner.loc == cave] hp=[partner.health]")
		partner.clear_important_client_contents()
	qdel(partner)
	return success && walk_path(H,list(WEST)) && walk_path(H,stairs,TRUE) && walk_path(H,steps,TRUE) && get_turf(H) == start && thread.loc == H

/datum/controller/subsystem/hamlet_forest_test/proc/quarters(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/hall = list(SOUTH,SOUTH,SOUTH,SOUTH,SOUTH)
	var/list/beds = list(WEST,WEST,WEST,WEST,NORTH,WEST)
	if(!walk_path(H,hall))
		return FALSE
	var/obj/item/linen = open_and_take(H,120,78,/obj/item/natural/cloth)
	return linen && walk_path(H,beds) && H.x == 116 && H.y == 78 && walk_path(H,beds,TRUE) && walk_path(H,hall,TRUE) && get_turf(H) == start

/datum/controller/subsystem/hamlet_forest_test/proc/outpost(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/obj/item/roguekey/key = locate() in locate(106,81,H.z)
	var/obj/structure/mineral_door/bars/door = locate() in locate(108,80,H.z)
	if(!key || !H.Adjacent(key) || !door?.locked)
		return FALSE
	key.attack_hand(H)
	if(H.get_active_held_item() != key || !walk_path(H,list(EAST)) || !H.Adjacent(door))
		return FALSE
	door.trykeylock(key,H)
	if(door.locked)
		return FALSE
	H.myPath = list(get_turf(door))
	door.attack_hand(H)
	sleep(5)
	var/list/steps = list(SOUTH,SOUTH,SOUTH,SOUTH,SOUTH)
	if(!door.door_opened || !walk_path(H,steps))
		return FALSE
	H.swap_hand()
	var/obj/item/sample = open_and_take(H,107,76,/obj/item)
	if(!sample || !walk_path(H,steps,TRUE))
		return FALSE
	H.swap_hand()
	door.Close(TRUE)
	sleep(5)
	door.trykeylock(key,H)
	return door.locked && !door.door_opened && walk_path(H,list(WEST)) && get_turf(H) == start && sample.loc == H

/datum/controller/subsystem/hamlet_forest_test/proc/shortcut(mob/living/carbon/human/H, x, y, direction, first_x, first_y, last_x, last_y, bequest = FALSE)
	var/turf/start = get_turf(H)
	var/obj/structure/secret_wall_controller/wall = locate() in locate(x,y,H.z)
	var/obj/structure/lever/first = locate() in locate(first_x,first_y,H.z)
	var/obj/structure/lever/last = locate() in locate(last_x,last_y,H.z)
	if(!wall || !first || !last || !(first in wall.redstone_attached) || !(last in wall.redstone_attached) || wall.is_open)
		return FALSE
	for(var/n in 1 to 4)
		var/obj/structure/lever/control = (n == 1 || n == 4) ? first : last
		if(!H.Adjacent(control))
			return FALSE
		control.attack_hand(H)
		sleep(16)
		if(wall.is_open != (n%2) || isopenturf(get_turf(wall)) != wall.is_open)
			log_world("GROVE [wall.redstone_id] toggle [n] failed")
			return FALSE
		if(bequest && n == 2)
			var/list/alcove = bank_steps("SWWN")
			if(!walk_path(H,alcove) || !at_scroll(H,111,59))
				return FALSE
			var/obj/item/silver = open_and_take(H,109,59,/obj/item/roguecoin/silver)
			if(!silver || !walk_path(H,alcove,TRUE) || silver.loc != H)
				return FALSE
		if(n%2 && !walk_path(H,list(direction,direction),n == 3))
			return FALSE
	return get_turf(H) == start

// The ruined tollhouse only opens from the weigh room. A visitor from
// the road must be able to turn back even while the gate is down.
/datum/controller/subsystem/hamlet_forest_test/proc/tollhouse(mob/living/carbon/human/H, leave_by_road = FALSE)
	var/turf/start = get_turf(H)
	var/list/approach = list(WEST,WEST,WEST,SOUTH,SOUTH,WEST,WEST,
		SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST,WEST,WEST,WEST,NORTH,NORTH,EAST)
	if(!walk_path(H,approach))
		return FALSE
	var/obj/structure/bars/passage/gate = locate() in locate(15,76,H.z)
	var/obj/structure/lever/winch = locate() in locate(13,76,H.z)
	if(!gate?.density || !winch || !(gate in winch.redstone_attached))
		return FALSE
	var/turf/road = locate(16,75,H.z+1)
	if(!leave_by_road && !check_grille(road,gate,winch))
		return FALSE
	var/list/till = list(WEST,WEST,WEST)
	var/obj/item/payment
	if(walk_path(H,till))
		payment = open_and_take(H,10,76,/obj/item/roguecoin/gilbranze)
	if(!payment || !walk_path(H,till,TRUE) || !H.Adjacent(winch))
		return FALSE
	winch.attack_hand(H)
	sleep(16)
	var/list/exit_steps = list(EAST,EAST,EAST,EAST,EAST,SOUTH,WEST,WEST,WEST)
	if(gate.density || !walk_path(H,exit_steps) || get_turf(H) != road || payment.loc != H)
		return FALSE
	if(leave_by_road)
		return TRUE
	if(!walk_path(H,exit_steps,TRUE))
		return FALSE
	winch.attack_hand(H)
	sleep(16)
	return gate.density && walk_path(H,approach,TRUE) && get_turf(H) == start && payment.loc == H

/datum/controller/subsystem/hamlet_forest_test/proc/check_grille(turf/road, obj/structure/bars/passage/gate, obj/structure/lever/winch)
	var/mob/living/carbon/human/consistent/visitor = new(road)
	visitor.mind_initialize()
	visitor.cmode = FALSE
	var/list/descent = list(EAST,EAST,EAST,NORTH,WEST,WEST,WEST)
	var/safe = walk_path(visitor,descent) && visitor.Adjacent(gate) && !visitor.Adjacent(winch)
	safe = safe && walk_path(visitor,descent,TRUE) && get_turf(visitor) == road
	qdel(visitor)
	return safe

// From the ford to the old tollhouse. The public path and bait must work
// every time. Continuing through the occupied den is a separate observation.
/datum/controller/subsystem/hamlet_forest_test/proc/bank()
	var/turf/start = locate(28,44,SSmapping.station_start+8)
	var/mob/living/carbon/human/consistent/H = new(start)
	H.mind_initialize()
	H.used_hand = 1
	H.cmode = FALSE
	H.enable_client_mobs_in_contents()
	var/list/south = bank_steps("WWWWNNNNNWWNNWNNNNNWWNNNNNNN")
	var/list/north = bank_steps("NNNNEENNNNWWNWWWNNN")
	var/list/dock = bank_steps("EEE")
	var/list/ledge = bank_steps("ENE")
	var/list/bridge = bank_steps("WNNNNEEEEEEEEEN")
	var/list/home = south + north
	var/safe = walk_path(H,south) && walk_path(H,dock) && at_scroll(H,21,64)
	var/obj/item/bait
	if(safe)
		bait = open_and_take(H,22,64,/obj/item/natural/worms)
		safe = bait?.isbait && walk_path(H,list(EAST)) && is_valid_fishing_spot(get_step(H,EAST))
	if(safe)
		safe = walk_path(H,ledge.Copy(2)) && is_valid_fishing_spot(get_step(H,EAST))
	if(safe)
		safe = walk_path(H,ledge,TRUE) && walk_path(H,dock,TRUE) && walk_path(H,north)
	var/turf/gate = locate(16,75,start.z)
	safe = safe && H.loc == gate && walk_path(H,home,TRUE) && H.loc == start && H.stat == CONSCIOUS && bait.loc == H
	log_world("GROVE river bank=[!!safe] bait=[!!bait] hp=[H.health] at=[H.x],[H.y] steps=[length(home)]")
	if(safe)
		H.swap_hand()
		var/entry = walk_path(H,home) && walk_path(H,bridge) && H.x == 24 && H.y == 80
		var/through = entry && tollhouse(H,TRUE)
		var/returned = through && walk_path(H,home,TRUE) && H.loc == start && H.stat == CONSCIOUS
		var/obj/item/roguecoin/gilbranze/token = locate() in H
		log_world("GROVE river entry=[!!entry] awake=[length(awake)] contacts=[length(pursuit)] coin=[!!token] through=[!!through] returned=[!!returned] hp=[H.health] at=[H.x],[H.y],[H.z]")
		safe = entry && length(awake)
	H.clear_important_client_contents()
	qdel(H)
	log_world("GROVE complete bank errors=[!safe]")

/datum/controller/subsystem/hamlet_forest_test/proc/bequest(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/entry = bank_steps("WWWWS")
	var/list/tombs = bank_steps("WWNWWNNNEENENEEEEEEEE")
	var/list/chain = bank_steps("EESSSSS")
	if(!walk_path(H,entry) || H.z != start.z-1 || !at_scroll(H,104,57))
		return FALSE
	if(!walk_path(H,tombs) || !at_scroll(H,113,65) || !walk_path(H,chain))
		return FALSE
	if(!shortcut(H,113,59,WEST,114,60,112,58,TRUE))
		return FALSE
	return walk_path(H,chain,TRUE) && walk_path(H,tombs,TRUE) && walk_path(H,entry,TRUE) && H.loc == start

// Separate field observations from the deterministic idle-world checks.
// A journey can end early if a local inhabitant occupies or chases the visitor.
/datum/controller/subsystem/hamlet_forest_test/proc/observe(mob/living/carbon/human/H)
	for(var/mob/living/M in range(10,H))
		if(M == H || M.stat == DEAD)
			continue
		if(ishuman(M))
			var/mob/living/carbon/human/N = M
			if(N.mode != NPC_AI_SLEEP && N.mode != NPC_AI_OFF && (N in SShumannpc.processing))
				awake |= N
			if(N.target == H || (H in N.enemies))
				pursuit |= N
		else if(M.ai_controller)
			if(M.ai_controller.ai_status == AI_STATUS_ON)
				awake |= M
			if(M.ai_controller.blackboard[BB_BASIC_MOB_CURRENT_TARGET] == H)
				pursuit |= M

/datum/controller/subsystem/hamlet_forest_test/proc/try_rewards()
	var/z = SSmapping.station_start+8
	for(var/list/site as anything in list(\
		list("church",12,106,/obj/item/clothing/neck/roguetown/psicross/abyssor,16,107),\
		list("dyehouse",101,89,/obj/item/natural/silk,109,94),\
		list("observatory",54,12,/obj/item/clothing/neck/roguetown/psicross/noc/bronze,78,15),\
		list("cloister",109,59,/obj/item/roguecoin/silver,109,59)))
		awake.Cut()
		pursuit.Cut()
		var/turf/start = locate(site[2],site[3],z)
		var/obj/structure/closet/crate/C = locate() in locate(site[5],site[6],z-1)
		var/kind = site[4]
		var/obj/item/reward = locate(kind) in C
		if(!reward || reward.loc != C)
			CRASH("Missing [site[1]] reward")
		var/mob/living/carbon/human/consistent/H = new(start)
		H.mind_initialize()
		H.used_hand = 1
		H.cmode = FALSE
		H.enable_client_mobs_in_contents()
		var/finished
		switch(site[1])
			if("church")
				finished = knell(H)
			if("dyehouse")
				finished = dyehouse(H)
			if("observatory")
				finished = observatory(H)
			if("cloister")
				finished = bequest(H)
		var/returned = H.loc == start && H.stat == CONSCIOUS
		var/carried = reward.loc == H
		var/success = finished && returned && carried && !C.opened
		log_world("GROVE trip [site[1]] awake=[length(awake)] contacts=[length(pursuit)] carried=[carried] returned=[returned] hp=[H.health] at=[H.x],[H.y],[H.z] success=[!!success]")
		H.clear_important_client_contents()
		qdel(H)
	log_world("GROVE complete rewards")

/datum/controller/subsystem/hamlet_forest_test/proc/bank_steps(path)
	var/list/dirs = list("W"=WEST,"E"=EAST,"N"=NORTH,"S"=SOUTH)
	var/list/steps = list()
	for(var/i in 1 to length(path))
		steps += dirs[copytext(path,i,i+1)]
	return steps

// Ring a wrong peal and then the funeral peal. Leave with the offering.
/datum/controller/subsystem/hamlet_forest_test/proc/knell(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/list/landing = list(SOUTH,SOUTH,EAST,EAST,NORTH,EAST,EAST,EAST,EAST,EAST,EAST,SOUTH,SOUTH,EAST,EAST)
	if(!walk_path(H,landing) || H.x != 22 || H.y != 103 || !walk_path(H,landing,TRUE) || get_turf(H) != start)
		return FALSE
	var/list/entry = list(NORTH,WEST,WEST,WEST,NORTH)
	if(!at_scroll(H,13,107) || !walk_path(H,entry) || H.z != start.z-1)
		return FALSE
	if(!walk_path(H,list(WEST)) || !at_scroll(H,7,109) || !walk_path(H,list(EAST)))
		return FALSE
	var/obj/structure/bell_common/hamlet/ferry/ferry = locate() in locate(8,109,H.z)
	var/obj/structure/bell_common/hamlet/mason/mason = locate() in locate(9,109,H.z)
	var/obj/structure/bell_common/hamlet/keeper/keeper = locate() in locate(10,109,H.z)
	var/obj/structure/secret_wall_controller/panel = locate() in locate(13,107,H.z)
	var/obj/structure/lever/release = locate() in locate(14,108,H.z)
	if(!ferry || !keeper || !mason || !panel || panel.is_open || !release)
		return FALSE
	ferry.attack_hand(H)
	ferry.attack_hand(H)
	if(ferry.matched != 1)
		return FALSE
	mason.attack_hand(H)
	sleep(16)
	if(ferry.matched || panel.is_open)
		return FALSE
	// A stale partial solution must not count towards the next visit.
	ferry.attack_hand(H)
	ferry.last_note = world.time - 31 SECONDS
	keeper.attack_hand(H)
	if(ferry.matched)
		return FALSE
	sleep(16)
	for(var/obj/structure/bell_common/hamlet/bell in list(ferry,keeper,mason,ferry))
		bell.attack_hand(H)
		sleep(6)
	sleep(16)
	var/list/crossing = list(EAST,EAST,EAST,SOUTH,EAST,EAST,EAST)
	if(!panel.is_open || !walk_path(H,crossing))
		return FALSE
	var/obj/item/shell = open_and_take(H,16,107,/obj/item/clothing/neck/roguetown/psicross/abyssor)
	if(!shell || !H.Adjacent(release))
		return FALSE
	for(var/n in 1 to 2)
		release.attack_hand(H)
		sleep(16)
		if(panel.is_open != (n == 2))
			return FALSE
	return walk_path(H,crossing,TRUE) && walk_path(H,entry,TRUE) && get_turf(H) == start && shell.loc == H

// The visitors start at the footpaths used by bequest() and dyehouse().
// Let one stop to read at the stream while the other passes on the old road.
/datum/controller/subsystem/hamlet_forest_test/proc/wash_road()
	var/z = SSmapping.station_start+8
	var/turf/chapel = locate(109,59,z)
	var/turf/vats = locate(101,89,z)
	var/mob/living/carbon/human/consistent/A = new(chapel)
	var/mob/living/carbon/human/consistent/B = new(vats)
	for(var/mob/living/carbon/human/H in list(A,B))
		H.mind_initialize()
		H.cmode = FALSE
	var/crossed = pass_wash(A,B) && A.loc == vats && B.loc == chapel
	var/returned = crossed && pass_wash(B,A) && A.loc == chapel && B.loc == vats
	log_world("GROVE wash crossed=[crossed] returned=[returned] first=[A.x],[A.y] second=[B.x],[B.y]")
	qdel(A)
	qdel(B)
	log_world("GROVE complete wash errors=[!returned]")

/datum/controller/subsystem/hamlet_forest_test/proc/pass_wash(mob/living/carbon/human/reader, mob/living/carbon/human/traveller)
	var/list/south = bank_steps("SWWWNWWWWWNNWWNNNNNNNNNN")
	var/list/north = bank_steps("NNNNENNNNNWNNN")
	if(!walk_path(reader,south) || !walk_path(traveller,north,TRUE))
		return FALSE
	if(!walk_path(reader,bank_steps("EEEEN")) || !at_scroll(reader,103,73))
		return FALSE
	var/obj/item/paper/scroll/tally = locate() in locate(103,73,reader.z)
	if(!tally?.open || !findtext(tally.info,"Mira"))
		return FALSE
	var/turf/open/water/cleanshallow/pool = locate(104,72,reader.z)
	if(!istype(pool) || !reader.Adjacent(pool))
		return FALSE
	if(!walk_path(traveller,bank_steps("WWSSSS")))
		return FALSE
	var/obj/structure/fluff/customsign/wrote/marker = locate() in locate(98,73,reader.z)
	if(!marker?.wrotesign || !traveller.Adjacent(marker))
		return FALSE
	if(!walk_path(traveller,list(SOUTH,SOUTH)) || !walk_path(traveller,south,TRUE))
		return FALSE
	return walk_path(reader,bank_steps("WNNNNWN")) && walk_path(reader,north)

// Keep the same traveller and the original reward from the ford to the vault and back.
/datum/controller/subsystem/hamlet_forest_test/proc/marsh_road()
	var/turf/start = locate(29,46,SSmapping.station_start+8)
	var/obj/structure/closet/crate/C = locate() in locate(78,15,start.z-1)
	var/obj/item/clothing/neck/roguetown/psicross/noc/bronze/moon = locate() in C
	if(!C || !moon || moon.loc != C)
		CRASH("Expected the bronze moon in the observatory")
	var/list/bank = bank_steps("SSSSWSSSSSSSSSSSS")
	var/list/crossing = bank_steps("ESEESEEESSEEEEEEEESSSSSSESSSSSEEEEEESEEESSEE")
	if(fexists("tmp/production/marsh-party"))
		var/passed = caravan("stars",3,moon,bank+crossing) && !C.opened
		log_world("GROVE complete marsh party=3 ai=[expedition] awake=[length(awake)] contacts=[length(pursuit)] success=[!!passed]")
		return
	var/mob/living/carbon/human/consistent/H = new(start)
	H.mind_initialize()
	H.used_hand = 1
	H.cmode = FALSE
	if(expedition)
		H.enable_client_mobs_in_contents()
	var/obj/structure/fluff/customsign/wrote/marker = locate() in locate(27,30,start.z)
	var/shrine = walk_path(H,bank) && marker?.wrotesign && H.Adjacent(marker)
	var/arrived = shrine && walk_path(H,crossing) && H.loc == locate(54,12,start.z)
	var/recovered = arrived && observatory(H) && moon.loc == H && !C.opened
	var/returned = recovered && walk_path(H,crossing,TRUE) && walk_path(H,bank,TRUE) && H.loc == start
	var/success = returned && H.stat == CONSCIOUS && moon.loc == H
	log_world("GROVE marsh ai=[expedition] shrine=[!!shrine] arrived=[!!arrived] recovered=[!!recovered] returned=[!!returned] awake=[length(awake)] contacts=[length(pursuit)] hp=[H.health] at=[H.x],[H.y],[H.z] success=[!!success]")
	if(expedition)
		H.clear_important_client_contents()
	qdel(H)
	log_world("GROVE complete marsh ai=[expedition]")

// The surface entrance, grilles, steward and nave must work in one life.
// Keep the field observation separate from the reproducible idle walk.
/datum/controller/subsystem/hamlet_forest_test/proc/church_run()
	var/turf/start = locate(12,106,SSmapping.station_start+8)
	var/obj/structure/closet/crate/chest/C = locate() in locate(33,94,start.z-1)
	var/obj/item/paper/scroll/letter = locate() in C
	if(!C?.locked || !letter || !findtext(letter.info,"To the bellringer in town"))
		CRASH("Expected the ferryman's letter inside the locked chest")
	if(fexists("tmp/production/church-party"))
		var/passed = caravan("church",5,letter) && C.locked && !C.opened
		log_world("GROVE complete church party=5 ai=[expedition] awake=[length(awake)] contacts=[length(pursuit)] success=[!!passed]")
		return
	var/mob/living/carbon/human/consistent/H = new(start)
	H.mind_initialize()
	H.used_hand = 1
	H.cmode = FALSE
	if(expedition)
		H.enable_client_mobs_in_contents()
	var/finished = cross_church(H,letter)
	var/returned = H.loc == start && H.stat == CONSCIOUS
	var/carried = letter.loc == H
	var/success = finished && returned && carried && C.locked && !C.opened
	log_world("GROVE church ai=[expedition] awake=[length(awake)] contacts=[length(pursuit)] carried=[carried] returned=[returned] hp=[H.health] at=[H.x],[H.y],[H.z] success=[!!success]")
	if(expedition)
		H.clear_important_client_contents()
	qdel(H)
	log_world("GROVE complete church ai=[expedition]")

/datum/controller/subsystem/hamlet_forest_test/proc/cross_church(mob/living/carbon/human/H, obj/item/paper/scroll/letter)
	var/list/west = bank_steps("NWWWWWSSSSSSSSSSSEEEEEEEE")
	if(!walk_path(H,west) || !crypt(H,EAST))
		return FALSE
	return church_cells(H,letter) && crypt(H,WEST) && walk_path(H,west,TRUE)

/datum/controller/subsystem/hamlet_forest_test/proc/church_cells(mob/living/carbon/human/H, obj/item/paper/scroll/letter)
	log_world("GROVE church crossed west grilles")
	var/list/cells = bank_steps(H.x == 23 ? "EEENNNNNNNNWNNNN" : "EEEEENNNNNNNNWNNNN")
	if(!walk_path(H,cells))
		return FALSE
	var/obj/structure/mineral_door/door = locate() in locate(25,109,H.z)
	if(!door || door.locked || !H.Adjacent(door))
		return FALSE
	H.myPath = list(door.loc)
	door.attack_hand(H)
	sleep(5)
	if(!door.door_opened || !walk_path(H,list(NORTH,NORTH)))
		return FALSE
	log_world("GROVE church reached steward")
	if(!steward(H,letter))
		return FALSE
	log_world("GROVE church recovered letter")
	if(!door.door_opened || !walk_path(H,list(SOUTH,SOUTH)))
		return FALSE
	door.Close(TRUE)
	sleep(5)
	return !door.door_opened && walk_path(H,cells,TRUE)

/datum/controller/subsystem/hamlet_forest_test/proc/crypt(mob/living/carbon/human/H, one_way = 0, list/party = null)
	var/turf/start = get_turf(H)
	for(var/dir in (one_way ? list(one_way) : list(EAST,WEST)))
		for(var/x in (dir == EAST ? list(16,20) : list(20,16)))
			var/obj/structure/bars/passage/A = locate() in locate(x,96,H.z)
			var/obj/structure/bars/passage/B = locate() in locate(x,97,H.z)
			var/mob/living/carbon/human/first = party && dir == WEST ? party[5] : H
			var/mob/living/carbon/human/last = party && dir == EAST ? party[5] : H
			var/obj/structure/lever/front = locate() in locate(first.x,95,H.z)
			if(!A?.density || !B?.density || !front || !first.Adjacent(front))
				return FALSE
			front.attack_hand(first)
			sleep(16)
			if(A.density || B.density)
				return FALSE
			if(party)
				// Split the file into two rows. All five must fit between closed gates.
				var/list/west_paths = list("EEEE","NEEEEE","EEEEE","NEEEEEE","EEEEEE")
				for(var/n in 1 to 5)
					var/i = dir == EAST ? n : 6-n
					var/list/path = bank_steps(x == 16 ? west_paths[i] : "EEEE")
					if(!walk_path(party[i],path,dir == WEST))
						return FALSE
			else if(!walk_path(H,list(dir,dir)))
				return FALSE
			var/obj/structure/lever/back = locate() in locate(last.x,95,H.z)
			if(!back || !last.Adjacent(back))
				return FALSE
			back.attack_hand(last)
			sleep(16)
			if(!A.density || !B.density)
				return FALSE
			if(party)
				log_world("GROVE church gate=[x] dir=[dir] closed behind five")
			else if(x == (dir == EAST ? 16 : 20))
				if(!walk_path(H,list(dir,dir)))
					return FALSE
	if(one_way)
		return H.loc == locate(one_way == EAST ? (party ? 23 : 21) : 15,96,start.z)
	return get_turf(H) == start

/datum/controller/subsystem/hamlet_forest_test/proc/steward(mob/living/carbon/human/H, obj/item/paper/scroll/letter = null)
	var/turf/start = get_turf(H)
	var/obj/item/roguekey/key = open_and_take(H,25,111,/obj/item/roguekey)
	var/obj/structure/mineral_door/door = locate() in locate(25,109,H.z)
	if(!key || !door || !H.Adjacent(door))
		return FALSE
	if(!door.door_opened)
		H.myPath = list(get_turf(door))
		door.attack_hand(H)
		sleep(5)
	var/list/route = list(SOUTH,SOUTH,SOUTH,SOUTH,EAST)
	for(var/n in 1 to 9)
		route += SOUTH
	route += list(EAST,EAST,EAST,EAST,SOUTH,SOUTH,EAST,EAST,EAST)
	if(!door.door_opened || !walk_path(H,route))
		return FALSE
	var/obj/structure/closet/crate/chest/C = locate() in locate(33,94,H.z)
	if(!C?.locked || !H.Adjacent(C) || !length(C.contents))
		return FALSE
	C.trykeylock(key,H)
	if(C.locked)
		return FALSE
	if(letter)
		H.swap_hand()
		var/obj/item/taken = open_and_take(H,33,94,/obj/item/paper/scroll)
		H.swap_hand()
		if(taken != letter)
			return FALSE
	else if(!C.open(H) || !C.close(H))
		return FALSE
	C.trykeylock(key,H)
	return C.locked && walk_path(H,route,TRUE) && get_turf(H) == start && key.loc == H

// First entries encode the steps separating the visitors at the start of this leg.
/datum/controller/subsystem/hamlet_forest_test/proc/march(list/party, list/route, reverse = FALSE)
	var/party_size = length(party)
	for(var/step_index in party_size to length(route))
		for(var/i in 1 to party_size)
			var/index = reverse ? party_size+1-i : i
			var/mob/living/carbon/human/H = party[index]
			var/n = reverse ? length(route)-step_index+party_size+1-index : step_index+1-index
			var/direction = reverse ? turn(route[n],180) : route[n]
			var/turf/target = get_step(H,direction)
			var/obj/structure/stairs/stairs = locate() in H.loc
			if(stairs)
				target = stairs.get_transit_destination(direction)
			H.Move(get_step(H,direction),direction)
			if(!target || get_turf(H) != target || istype(target,/turf/open/transparent/openspace))
				log_world("GROVE party blocked [index] at [H.x],[H.y],[H.z] dir=[direction]")
				return FALSE
		var/turf/leader_tile = get_turf(party[1])
		var/samples = expedition && leader_tile?.z == SSmapping.station_start+7 ? 5 : 1
		for(var/tick in 1 to samples)
			sleep(2)
			if(expedition)
				for(var/mob/living/carbon/human/member in party)
					observe(member)
	return TRUE

// Rejoin the same file at each landing. The last reader stays by the inside release.
/datum/controller/subsystem/hamlet_forest_test/proc/visit_pool(list/party)
	var/mob/living/carbon/human/lead = party[1]
	var/mob/living/carbon/human/reader = party[2]
	var/mob/living/carbon/human/keeper = party[3]
	var/list/east_exit = bank_steps("EEEES")
	var/list/dock = bank_steps("EEEEEEE")
	if(!walk_path(lead,east_exit) || !walk_path(lead,dock) || !at_scroll(lead,78,14) || !walk_path(lead,dock,TRUE))
		return FALSE
	var/obj/structure/bookcase/shelf = locate() in locate(71,11,lead.z)
	if(!shelf || !walk_path(lead,list(SOUTH)) || !lead.Adjacent(shelf) || !walk_path(lead,list(NORTH)) || !walk_path(lead,east_exit,TRUE))
		return FALSE
	var/list/hearth = list(EAST,NORTH)
	if(!walk_path(lead,hearth) || !at_scroll(lead,69,16) || !walk_path(lead,hearth,TRUE))
		return FALSE
	var/list/roof = bank_steps("EEESSSEENNNWN")
	if(!march(party,roof) || keeper.z != SSmapping.station_start+9)
		return FALSE
	var/obj/structure/telescope/scope = locate() in locate(69,16,lead.z)
	if(!scope || !lead.Adjacent(scope) || !walk_path(reader,list(WEST,WEST)) || !at_scroll(reader,66,14) || !walk_path(reader,list(EAST,EAST)))
		return FALSE
	log_world("GROVE stars dock and roof")
	var/list/library = bank_steps("EENNNENE")
	if(!march(party,roof,TRUE) || !march(party,library) || keeper.z != SSmapping.station_start+7)
		return FALSE
	var/list/seal = bank_steps("NESSSEEEE")
	if(!at_scroll(lead,70,19) || !at_scroll(lead,70,18) || !march(party,seal))
		return FALSE
	var/obj/structure/secret_wall_controller/wall = locate() in locate(74,15,lead.z)
	var/obj/structure/lever/release = locate() in locate(75,16,lead.z)
	if(!wall || !release || wall.is_open)
		return FALSE
	lead.say("The river remembers the sky")
	sleep(16)
	var/list/doorway = bank_steps("EEEEEE")
	if(!wall.is_open || !march(party,doorway) || !keeper.Adjacent(release))
		return FALSE
	release.attack_hand(keeper)
	sleep(16)
	if(wall.is_open || !open_and_take(lead,78,15,/obj/item/clothing/neck/roguetown/psicross/noc/bronze))
		return FALSE
	var/list/east = bank_steps("SSSESSSW")
	var/list/west = bank_steps("SSSWSSS")
	if(!walk_path(lead,east) || !walk_path(reader,west) || !at_scroll(lead,77,8))
		return FALSE
	log_world("GROVE stars both banks, door closed")
	if(!walk_path(reader,west,TRUE) || !walk_path(lead,east,TRUE) || !keeper.Adjacent(release))
		return FALSE
	release.attack_hand(keeper)
	sleep(16)
	if(!wall.is_open || !march(party,doorway,TRUE))
		return FALSE
	lead.say("The river remembers the sky")
	sleep(16)
	return !wall.is_open && march(party,seal,TRUE) && march(party,library,TRUE)

// Start on the forest road and reverse the order for the return trip.
/datum/controller/subsystem/hamlet_forest_test/proc/caravan(site, party_size, obj/item/reward = null, list/road = null)
	var/cave = SSmapping.station_start+7
	var/turf/spot
	var/turf/exit_tile
	var/approach
	var/list/route = list()
	switch(site)
		if("stars")
			approach = SOUTH
			spot = locate(29,46,cave+1)
			exit_tile = locate(67,14,cave+1)
			route = road + bank_steps("EEEEEEEENNEEEEE")
		if("bridge")
			approach = SOUTH
			spot = locate(24,80,cave+1)
			exit_tile = locate(32,68,cave)
			route = list(WEST,WEST,WEST,SOUTH,SOUTH)
			for(var/i in 1 to 9)
				route += EAST
			route += list(SOUTH,SOUTH,SOUTH,SOUTH,EAST,EAST,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH)
		if("cloister")
			approach = WEST
			spot = locate(109,59,cave+1)
			exit_tile = locate(98,48,cave)
			for(var/i in 1 to 9)
				route += WEST
			for(var/i in 1 to 6)
				route += SOUTH
			route += list(EAST,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST,SOUTH)
		if("church")
			approach = NORTH
			spot = locate(12,106,cave+1)
			exit_tile = locate(15,96,cave)
			route = bank_steps("NWWWWWSSSSSSSSSSSEEEEEEEE")
		if("dyehouse")
			approach = EAST
			spot = locate(106,89,cave+1)
			exit_tile = locate(97,85,cave)
			route = list(NORTH,NORTH,NORTH,WEST,WEST,WEST,WEST,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST,WEST,WEST)
		else
			return FALSE
	var/list/party = list()
	var/list/origins = list()
	for(var/i in 1 to party_size)
		if(i > 1)
			spot = get_step(spot,turn(approach,180))
			route.Insert(1,approach)
		var/mob/living/carbon/human/consistent/H = new(spot)
		H.mind_initialize()
		H.cmode = FALSE
		H.used_hand = 1
		if(expedition)
			H.enable_client_mobs_in_contents()
		party += H
		origins += spot
	var/success = TRUE
	for(var/reverse in 0 to 1)
		success = march(party,route,reverse)
		if(!success || (!reverse && get_turf(party[1]) != exit_tile))
			success = FALSE
			break
		if(!reverse && site == "stars" && !visit_pool(party))
			success = FALSE
			break
		if(!reverse && site == "church" && reward)
			// Four guard the far side while the courier retrieves the reward.
			var/mob/living/carbon/human/lead = party[1]
			if(!crypt(lead,EAST,party) || !church_cells(lead,reward) || !crypt(lead,WEST,party))
				success = FALSE
				break
			// Reverse via the second lane by the recessed chest, joining the stairs at the bend.
			route = bank_steps("NNNNNWWWWWSSSSSWSSSSSSEEEEEEEEE")
	for(var/i in 1 to party_size)
		var/mob/living/carbon/human/H = party[i]
		if(get_turf(H) != origins[i] || H.stat != CONSCIOUS || (i == 1 && reward && reward.loc != H))
			success = FALSE
		if(reward)
			log_world("GROVE [site] member=[i] at=[H.x],[H.y],[H.z] hp=[H.health] returned=[get_turf(H) == origins[i]] carried=[reward.loc == H]")
		if(expedition)
			H.clear_important_client_contents()
		qdel(H)
	return success

// The long passage through the scriptorium stays open even with the grille down.
/datum/controller/subsystem/hamlet_forest_test/proc/choir(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/obj/structure/bars/passage/gate = locate() in locate(114,57,H.z)
	var/obj/structure/lever/desk = locate() in locate(122,61,H.z)
	var/obj/structure/lever/porch = locate() in locate(118,54,H.z)
	if(!gate?.density || !desk || !porch || !(gate in desk.redstone_attached) || !(gate in porch.redstone_attached))
		return FALSE
	var/list/north = list(EAST,EAST,EAST,EAST,SOUTH,SOUTH,SOUTH)
	var/list/south = list(SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST)
	var/list/aisle = list(WEST,NORTH,WEST,WEST,WEST,NORTH,NORTH)
	if(!walk_path(H,north) || !H.Adjacent(desk) || !walk_path(H,south) || !H.Adjacent(porch))
		return FALSE
	porch.attack_hand(H)
	sleep(16)
	if(gate.density || !walk_path(H,aisle) || !walk_path(H,aisle,TRUE) || !walk_path(H,south,TRUE) || !H.Adjacent(desk))
		return FALSE
	desk.attack_hand(H)
	sleep(16)
	return gate.density && walk_path(H,north,TRUE) && get_turf(H) == start

/datum/controller/subsystem/hamlet_forest_test/proc/run_checks()
	var/errors = 0
	var/cave = SSmapping.station_start+7
	for(var/list/test as anything in list(list("house",62,115,cave+1),list("wizard",66,12,cave),list("ford",29,46,cave+1),list("observatory",54,12,cave+1),list("outpost",107,81,cave),list("knell",12,106,cave+1),list("crypt",15,96,cave),list("steward",25,110,cave),list("dyehouse",101,89,cave+1),list("quarters",121,82,cave),list("ossuary",7,95,cave),list("archive",122,85,cave),list("toll",24,74,cave),list("vespers",109,59,cave+1),list("choir",117,64,cave),list("tollhouse",24,80,cave+1)))
		var/mob/living/carbon/human/consistent/H = new(locate(test[2],test[3],test[4]))
		H.mind_initialize()
		H.cmode = FALSE
		H.used_hand = 1
		var/success
		switch(test[1])
			if("house")
				success = house(H)
			if("ford")
				success = ford(H)
			if("wizard")
				success = wizard(H)
			if("observatory")
				success = observatory(H)
			if("outpost")
				success = outpost(H)
			if("knell")
				success = knell(H)
			if("crypt")
				success = crypt(H)
			if("steward")
				success = steward(H)
			if("dyehouse")
				success = dyehouse(H)
			if("quarters")
				success = quarters(H)
			if("ossuary")
				success = shortcut(H,7,94,SOUTH,6,95,7,93)
			if("archive")
				success = shortcut(H,122,86,NORTH,122,84,121,87)
			if("toll")
				success = shortcut(H,25,74,EAST,23,74,26,73)
			if("tollhouse")
				success = tollhouse(H)
			if("choir")
				success = choir(H)
			if("vespers")
				success = bequest(H)
		log_world("GROVE [test[1]] success=[!!success] at [H.x],[H.y],[H.z]")
		if(!success)
			errors++
		qdel(H)
	for(var/list/trip as anything in list(list("bridge",3),list("cloister",3),list("bridge",5),list("dyehouse",5),list("church",5)))
		var/site = trip[1]
		var/passed = caravan(site,trip[2])
		log_world("GROVE caravan [site] party=[trip[2]] returned=[passed]")
		if(!passed)
			errors++
	log_world("GROVE complete errors=[errors]")
