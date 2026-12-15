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

/datum/controller/subsystem/hamlet_party_test/proc/travel(mob/living/carbon/human/H, list/steps, reverse = FALSE)
	for(var/i in 1 to length(steps))
		var/direction = reverse ? turn(steps[length(steps) + 1 - i],180) : steps[i]
		if(!advance(H,direction))
			return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_party_test/proc/toggle(mob/living/carbon/human/H, obj/structure/secret_wall_controller/D, open)
	var/obj/structure/lever/L = locate() in get_step(H,NORTH)
	if(!L || !H.Adjacent(L) || !(L in D.redstone_attached) || D.is_open == open)
		return FALSE
	L.attack_hand(H)
	sleep(16)
	if(D.is_open != open || isopenturf(get_turf(D)) != open)
		return FALSE
	for(var/obj/structure/secret_wall_controller/other in GLOB.redstone_objs)
		if(other != D && other.is_open && (findtext(other.redstone_id,"_folio") || findtext(other.redstone_id,"_sacristy")))
			return FALSE
	return TRUE

// Both followers are still in the central aisle. Use the side aisles to get
// in and out, carry an actual item back through the portal, and close the cache.
/datum/controller/subsystem/hamlet_party_test/proc/retrieve(mob/living/carbon/human/H, forest)
	var/list/steps
	var/obj/structure/closet/crate/chest/C
	var/reward_type
	var/obj/structure/secret_wall_controller/D
	if(forest)
		C = locate() in locate(H.x+2,H.y-4,H.z)
		if(C?.name == "forager's creel")
			steps = list(EAST,EAST,SOUTH,SOUTH,SOUTH)
			reward_type = /obj/item/reagent_containers/food/snacks/rogue/truffles
		else
			C = locate() in locate(H.x-4,H.y-2,H.z)
			if(C?.name != "weaver's basket")
				return
			steps = list(WEST,WEST,WEST,WEST,SOUTH)
			reward_type = /obj/item/flint
	else
		C = locate() in locate(H.x-4,H.y-3,H.z)
		if(C?.name == "registrar's strongbox")
			steps = list(EAST,SOUTH,SOUTH,SOUTH,WEST,WEST)
			reward_type = /obj/item/clothing/mask/rogue/spectacles
		else
			C = locate() in locate(H.x-4,H.y+3,H.z)
			if(C?.name != "sexton's effects")
				return
			steps = list(NORTH,NORTH,WEST)
			reward_type = /obj/item/clothing/ring/quartz
	log_world("PARTY cache [C.name] at [C.x],[C.y]")
	if(!travel(H,steps))
		return
	if(!forest)
		D = locate() in get_step(H,WEST)
		if(!D || !toggle(H,D,TRUE) || !advance(H,WEST) || !advance(H,WEST))
			return
		if(!toggle(H,D,FALSE))
			return
	if(C.locked || !H.Adjacent(C))
		return
	var/obj/item/reward = locate(reward_type) in C
	if(!reward || !C.open(H) || !H.Adjacent(reward))
		return
	reward.attack_hand(H)
	if(reward.loc != H)
		return
	C.close(H)
	if(D)
		if(!toggle(H,D,TRUE) || !advance(H,EAST) || !advance(H,EAST) || !toggle(H,D,FALSE))
			return
	if(travel(H,steps,TRUE) && reward.loc == H)
		return reward

// The followers start one and two tiles behind the leader. Cross the
// west aisle on the way in, the east one on the return trip.
/datum/controller/subsystem/hamlet_party_test/proc/cross_fork(mob/living/carbon/human/H, forest, index, returning)
	var/list/steps = list()
	for(var/i in 1 to 7+index)
		steps += NORTH
	var/width = (forest && !returning) ? 1 : 3
	for(var/i in 1 to width)
		steps += (returning ? EAST : WEST)
	var/lengthwise = forest ? 7 : 6
	for(var/i in 1 to lengthwise)
		steps += NORTH
	for(var/i in 1 to width)
		steps += (returning ? WEST : EAST)
	for(var/i in 1 to 16-index-lengthwise)
		steps += NORTH
	return travel(H,steps,returning)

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
	var/mob/living/carbon/human/leader = party[1]
	var/obj/item/reward = retrieve(leader,forest)
	if(!reward || leader.x != column || leader.y != top)
		log_world("PARTY cache failed [gate.dungeon_id] at [leader.x],[leader.y]")
		return FALSE
	for(var/i in 1 to 3)
		var/mob/living/carbon/human/H = party[i]
		if(!cross_fork(H,forest,i,FALSE) || H.x != column || H.y != top+24-i)
			return FALSE
		log_world("PARTY [gate.dungeon_id] member=[i] second=[H.x],[H.y],[H.z]")
	leader.swap_hand()
	var/obj/item/second = retrieve(leader,forest)
	if(!second || second.type == reward.type || leader.x != column || leader.y != top+23)
		log_world("PARTY second cache failed [gate.dungeon_id] at [leader.x],[leader.y]")
		return FALSE
	for(var/i = 3, i >= 1, i--)
		var/mob/living/carbon/human/H = party[i]
		if(!cross_fork(H,forest,i,TRUE) || H.x != column || H.y != top-i+1)
			return FALSE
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
		if(i == 1)
			if(reward.loc != H || second.loc != H)
				return FALSE
			log_world("PARTY [gate.dungeon_id] brought back [reward.type] and [second.type]")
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
