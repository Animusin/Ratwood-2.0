// Include only in a disposable, empty test world. Uses the real portals,
// both directions of the stairs, and normal movement on the lower floor.
SUBSYSTEM_DEF(hamlet_party_test)
	name = "Hamlet dungeon party"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_party_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_party)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_party_test/proc/advance(mob/living/carbon/human/H, direction)
	var/turf/dest = get_step(H,direction)
	var/obj/structure/stairs/S = locate() in H.loc
	if(S)
		dest = S.get_transit_destination(direction)
	H.Move(get_step(H,direction),direction)
	sleep(2)
	if(get_turf(H) != dest)
		log_world("PARTY blocked at [H.x],[H.y],[H.z] going [direction] toward [dest.x],[dest.y],[dest.z]")
		return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_party_test/proc/visit(obj/structure/dungeon_entry/gate, list/party)
	if(length(gate.dungeon_exits) != 1)
		return FALSE
	var/obj/structure/dungeon_exit/ladder = gate.dungeon_exits[1]
	if(ladder.entry != gate || ladder.dungeon_id != gate.dungeon_id)
		return FALSE
	var/forest = gate.dungeon_id == "forest"
	var/turf/start = get_step(gate,SOUTH)
	var/column = forest ? 160 : 99
	var/top = forest ? 53 : 120
	for(var/i in 1 to 3)
		var/mob/living/carbon/human/consistent/H = new(start)
		party += H
		H.mind_initialize()
		H.cmode = FALSE
		if(!H.Adjacent(gate))
			return FALSE
		gate.attack_hand(H)
		if(get_turf(H) != get_turf(ladder))
			log_world("PARTY failed to enter [gate.dungeon_id]")
			return FALSE
		if(forest && !advance(H,EAST))
			return FALSE
		for(var/y in ladder.y to top-i)
			if(!advance(H,NORTH))
				return FALSE
		if(H.x != column || H.y != top-i+1 || H.z != ladder.z-1)
			return FALSE
		log_world("PARTY [gate.dungeon_id] member=[i] reached=[H.x],[H.y],[H.z]")
	for(var/i = 3, i >= 1, i--)
		var/mob/living/carbon/human/H = party[i]
		for(var/y in ladder.y to top-i)
			if(!advance(H,SOUTH))
				return FALSE
		if(forest && !advance(H,WEST))
			return FALSE
		if(get_turf(H) != get_turf(ladder))
			return FALSE
		ladder.attack_hand(H)
		if(get_turf(H) != get_turf(gate) || !advance(H,SOUTH) || get_turf(H) != start)
			log_world("PARTY failed to return from [gate.dungeon_id]")
			return FALSE
		log_world("PARTY [gate.dungeon_id] member=[i] returned=[H.x],[H.y],[H.z]")
		qdel(H)
	return TRUE

/datum/controller/subsystem/hamlet_party_test/proc/run_party()
	var/errors = 0
	var/checked = 0
	for(var/obj/structure/dungeon_entry/gate as anything in GLOB.dungeon_entries)
		if(!(gate.dungeon_id in list("hamlet", "forest")))
			continue
		var/list/party = list()
		if(!visit(gate,party))
			errors++
		for(var/mob/living/carbon/human/H in party)
			if(!QDELETED(H))
				qdel(H)
		checked++
	if(checked != 2)
		errors++
	log_world("PARTY complete checked=[checked] errors=[errors]")
