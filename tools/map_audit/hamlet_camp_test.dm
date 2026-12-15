// Include only in a fresh, empty Hamlet test world. This moves scenery.
SUBSYSTEM_DEF(hamlet_camp_test)
	name = "Hamlet camp passage"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_camp_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_camp)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_camp_test/proc/run_camp()
	var/z = SSmapping.station_start
	var/checked = 0
	var/errors = 0
	for(var/obj/structure/ladder/L in world)
		if(L.z < z || L.z > z+10)
			continue
		checked++
		if((!L.up && !L.down) || (L.up && L.up.down != L) || (L.down && L.down.up != L))
			errors++
			log_world("CAMP bad link [L.x],[L.y],[L.z]")
	log_world("CAMP links=[checked] errors=[errors]")
	if(fexists("tmp/production/steam-check"))
		for(var/list/point as anything in list(list(42,20), list(64,36), list(19,37)))
			var/turf/foot = locate(point[1],point[2],z+5)
			var/turf/head = GET_TURF_ABOVE(foot)
			var/obj/structure/ladder/bottom = locate() in foot
			var/obj/structure/ladder/top = locate() in head
			if(!bottom || !top || bottom.up != top || top.down != bottom)
				CRASH("Invalid SteamCastle pair at [foot.x],[foot.y]")
			var/mob/living/carbon/human/consistent/climber = new(foot)
			climber.physiology.do_after_speed = 0.1
			bottom.use(climber)
			if(climber.loc != head)
				CRASH("SteamCastle ascent failed")
			top.use(climber)
			if(climber.loc != foot)
				CRASH("SteamCastle descent failed")
			qdel(climber)
			log_world("CAMP SteamCastle [foot.x],[foot.y] round trip")
	var/turf/upper = locate(15,174,z+1)
	var/turf/lower = locate(15,174,z)
	var/obj/structure/ladder/earth/A = locate() in upper
	var/obj/structure/ladder/earth/B = locate() in lower
	var/obj/item/roguebin/water/gross/bin = locate() in upper
	if(!A || !B || A.down != B || B.up != A || !bin || bin.anchored)
		CRASH("Missing camp passage or immovable cover")
	var/turf/start = get_step(upper,SOUTH)
	var/mob/living/carbon/human/consistent/H = new(start)
	H.mind_initialize()
	H.cmode = FALSE
	H.start_pulling(bin)
	if(H.pulling != bin)
		CRASH("Could not pull the washbin")
	H.Move(get_step(start,EAST),EAST)
	sleep(4)
	H.stop_pulling()
	log_world("CAMP bin=[bin.x],[bin.y] actor=[H.x],[H.y]")
	if(bin.loc != start || H.loc != get_step(start,EAST))
		CRASH("Moving the washbin did not uncover the ladder")
	H.Move(get_step(H,NORTH),NORTH)
	sleep(4)
	if(H.loc != get_step(upper,EAST) || !H.Adjacent(A))
		CRASH("Could not approach from the hearth")
	A.attack_hand(H)
	if(H.loc != lower)
		CRASH("Could not descend into the shelter")
	log_world("CAMP descended")
	B.attack_hand(H)
	if(H.loc != upper)
		CRASH("Could not ascend into the tent")
	H.Move(get_step(upper,EAST),EAST)
	sleep(4)
	if(H.loc != get_step(upper,EAST))
		CRASH("Could not leave the ladder")
	qdel(H)
	log_world("CAMP complete errors=[errors]")
