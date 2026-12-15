// Standalone disposable DD test. Enable the normal AI ticks in this lobby only.
SUBSYSTEM_DEF(hamlet_scout)
	name = "Hamlet scouts"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_scout/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	SSmobs.runlevels |= RUNLEVEL_LOBBY
	SShumannpc.runlevels |= RUNLEVEL_LOBBY
	SSai_controllers.runlevels |= RUNLEVEL_LOBBY
	SSai_movement.runlevels |= RUNLEVEL_LOBBY
	SSai_behaviors.runlevels |= RUNLEVEL_LOBBY
	SSmovement.runlevels |= RUNLEVEL_LOBBY
	SSiconupdates.runlevels |= RUNLEVEL_LOBBY
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 7 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_scout/proc/contacts(mob/living/carbon/human/H, site, pos, seconds)
	var/list/awake = list()
	var/list/noticed = list()
	var/end = world.time + seconds * 10
	while(world.time < end && !QDELETED(H))
		for(var/mob/living/M in range(10,H))
			if(M == H || M.stat == DEAD)
				continue
			if(istype(M,/mob/living/carbon/human))
				var/mob/living/carbon/human/N = M
				if(N.mode != NPC_AI_SLEEP && N.mode != NPC_AI_OFF && (N in SShumannpc.processing))
					awake |= N
				if(N.target == H || (H in N.enemies))
					noticed |= N
			else if(M.ai_controller)
				if(M.ai_controller.ai_status == AI_STATUS_ON)
					awake |= M
				if(M.ai_controller.blackboard[BB_BASIC_MOB_CURRENT_TARGET] == H)
					noticed |= M
		if(length(noticed))
			break
		sleep(2)
	log_world("SCOUT [site] step=[pos] at [H.x],[H.y],[H.z] awake=[length(awake)] engaged=[length(noticed)] hp=[H.health]")
	return length(noticed)

/datum/controller/subsystem/hamlet_scout/proc/trip(site, x, y, route, cave = FALSE)
	var/turf/start = locate(x,y,SSmapping.station_start + (cave ? 7 : 8))
	var/mob/living/carbon/human/consistent/H = new(start)
	H.mind_initialize()
	H.cmode = FALSE
	// Register the scout for proximity wakeups, as Login would for a real player.
	H.enable_client_mobs_in_contents()
	var/list/back = list()
	var/list/dirs = list("W"=WEST,"E"=EAST,"N"=NORTH,"S"=SOUTH)
	var/first = 0
	var/landing = 0
	var/blocked = FALSE
	for(var/n in 1 to length(route))
		var/d = dirs[copytext(route,n,n+1)]
		var/obj/structure/stairs/S = locate() in H.loc
		var/turf/dest = S ? S.get_transit_destination(d) : get_step(H,d)
		H.Move(get_step(H,d),d)
		sleep(2)
		if(!dest || H.loc != dest)
			for(var/atom/movable/A in dest)
				if(A.density)
					log_world("SCOUT [site] obstruction [A.type]")
			log_world("SCOUT [site] blocked from [H.x],[H.y],[H.z] step=[n]")
			blocked = TRUE
			break
		back.Insert(1,turn(d,180))
		if(!cave && H.z == start.z)
			continue
		if(!landing)
			landing = n
		if(contacts(H,site,n,n <= 5 ? 5 : 1))
			first = n
			break
	for(var/d in back)
		H.Move(get_step(H,d),d)
		sleep(3)
	var/ok = !blocked && landing && first > landing && H.loc == start && H.stat == CONSCIOUS
	log_world("SCOUT [site] landing=[landing] first=[first] blocked=[blocked] returned=[H.loc==start] hp=[H.health] out=[length(back)] pass=[!!ok]")
	H.clear_important_client_contents()
	qdel(H)
	return ok

/datum/controller/subsystem/hamlet_scout/proc/run_checks()
	var/errors = 0
	// Use a fresh simulation for each side so the first retreat cannot move
	// opponents towards the other entrance.
	var/mob/living/carbon/human/species/skeleton/npc/cultist/reader = locate() in locate(67,19,SSmapping.station_start+7)
	if(!reader || reader.get_skill_level(null) != SKILL_LEVEL_NONE)
		CRASH("Expected an unranked skill check in the library")
	var/cave = fexists("tmp/production/cave-approach")
	var/list/routes
	if(cave)
		routes = list(\
			list("library",56,16,"EEEEEEEENE"),\
			list("cloister",98,48,"NNEENNNNNEEEEEEEEEEE"),\
			list("drow",97,85,"EEEEEEESS"),\
			list("church",44,103,"WSWWWSSSSSSWWWW"),\
			list("bridge",32,65,"NNNNNNNNNNWWW"))
	else
		routes = list(\
			list("library",67,14,"NNNENE"),\
			list("cloister",109,59,"WWWWWWWWWSSSSSS"),\
			list("drow",106,89,"NNNWWWWSSSSSSSWWWWW"),\
			list("church",12,106,"NWWWWWSSSSSSSSSSS"),\
			list("bridge",24,80,"WWWSSEEEEEEEEE"))
	for(var/list/route as anything in routes)
		if(!trip(route[1],route[2],route[3],route[4],cave))
			errors++
	log_world("GROVE complete scout cave=[cave] errors=[errors]")
