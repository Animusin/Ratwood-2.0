// Disposable Hamlet world only. Two requests observe the same last free seat.
// Optional two-clients mode requires independent local lobby connections.
// Call AssignRole directly to exercise its final check, without bypassing
// job restrictions in production or spawning any test characters into play.
SUBSYSTEM_DEF(hamlet_claims_test)
	name = "Hamlet slot contention"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/arrived = 0
	var/finished = 0
	var/won = 0

/datum/controller/subsystem/hamlet_claims_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients) || CONFIG_GET(flag/hamlet_static_slots))
		CRASH("Expected an empty, dynamic Hamlet test server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_claims_test/proc/claim(mob/dead/new_player/player, datum/job/job, late)
	set waitfor = FALSE
	if(!SSjob.has_available_position(job, player, late))
		return
	arrived++
	while(arrived < 2)
		sleep(1)
	if(SSjob.AssignRole(player, job.title, late))
		won++
	finished++

/datum/controller/subsystem/hamlet_claims_test/proc/check_pair(mob/dead/new_player/player, datum/job/job, late, mob/dead/new_player/other)
	var/limit = late ? SSjob.get_latejoin_position_limit(job) : job.get_position_limit()
	if(limit < 1 || job.current_positions || player.mind.assigned_role)
		return FALSE
	job.current_positions = limit - 1
	arrived = 0
	finished = 0
	won = 0
	claim(player, job, late)
	claim(other ? other : player, job, late)
	for(var/attempt in 1 to 50)
		if(finished == 2)
			break
		sleep(1)
	if(finished != 2)
		CRASH("Incomplete pair for [job.type]")
	var/mob/dead/new_player/winner = player.mind.assigned_role ? player : other
	var/ok = arrived == 2 && won == 1 && job.current_positions == limit && winner?.mind.assigned_role == job.title && !SSjob.has_available_position(job, player, late)
	if(winner)
		SSjob.release_failed_spawn(winner)
	if(other)
		ok = ok && !other.mind.assigned_role && SSjob.has_available_position(job, other, late)
	ok = ok && job.current_positions == limit - 1 && !player.mind.assigned_role && SSjob.has_available_position(job, player, late)
	log_world("CLAIM [job.type] late=[late] cap=[limit] checked=[arrived] assigned=[won] restored=[job.current_positions] ok=[ok]")
	job.current_positions = 0
	return ok

// Run the actual roundstart controller before adding population fixtures.
// No other players connect. All preferences live only in this test world.
/datum/controller/subsystem/hamlet_claims_test/proc/check_distribution(mob/dead/new_player/player)
	var/datum/preferences/prefs = player.client.prefs
	var/list/saved = prefs.job_preferences
	var/last = prefs.lastclass
	var/datum/job/servant = SSjob.GetJobType(/datum/job/roguetown/servant)
	var/datum/job/farm = SSjob.GetJobType(/datum/job/roguetown/farmer)
	var/failures = 0
	for(var/scenario in list("first", "different", "closed", "restricted"))
		var/list/ballot = list()
		ballot[servant.title] = scenario == "first" ? JP_HIGH : JP_MEDIUM
		ballot[farm.title] = scenario == "different" ? JP_LOW : JP_MEDIUM
		var/expected = servant.title
		if(scenario == "closed")
			farm.set_admin_position_limit(0)
		var/list/restrictions = player.mind.restricted_roles
		if(scenario == "restricted")
			player.mind.restricted_roles = list(farm.title)
		prefs.job_preferences = ballot
		prefs.lastclass = null
		player.ready = PLAYER_READY_TO_PLAY
		var/ok = SSjob.DivideOccupations(list()) && player.mind.assigned_role == expected && !length(SSjob.unassigned)
		log_world("DISTRIBUTE [scenario] wanted=[expected] got=[player.mind.assigned_role] ok=[ok]")
		player.mind.restricted_roles = restrictions
		if(scenario == "closed")
			farm.reset_admin_position_limit()
		SSjob.release_failed_spawn(player)
		if(!ok || farm.current_positions || servant.current_positions)
			failures++
	prefs.job_preferences = saved
	prefs.lastclass = last
	return failures

/datum/controller/subsystem/hamlet_claims_test/proc/run_checks()
	var/dual = fexists("tmp/production/two-clients")
	var/expected = dual ? 2 : 1
	var/mob/dead/new_player/player
	var/mob/dead/new_player/other
	for(var/retry in 1 to 120)
		player = null
		other = null
		for(var/client/C as anything in GLOB.clients)
			if(C.is_localhost() && istype(C.mob, /mob/dead/new_player) && C.prefs && C.mob.mind)
				if(!player)
					player = C.mob
				else
					other = C.mob
		if(player && (!dual || other))
			break
		sleep(1 SECONDS)
	if(dual && (!other || !player || player.ckey == other.ckey || player.client.prefs == other.client.prefs || other.ready == PLAYER_READY_TO_PLAY || other.mind.assigned_role))
		log_world("CLAIM invalid second client connected=[length(GLOB.clients)]")
		return
	if(!player || length(GLOB.clients) != expected || length(GLOB.new_player_list) != expected || living_player_count() || player.ready == PLAYER_READY_TO_PLAY || player.mind.assigned_role)
		log_world("CLAIM invalid test lobby")
		return
	SSticker.timeLeft = -1
	var/list/lobby = list()
	var/list/living = list()
	var/failures = check_distribution(player)
	var/pairs = 0
	for(var/population in list(30,31,60,61))
		while(length(lobby) < population)
			var/mob/dead/new_player/ready = new
			ready.ready = PLAYER_READY_TO_PLAY
			lobby += ready
			var/mob/living/carbon/human/consistent/playing = new
			GLOB.player_list |= playing
			living += playing
		for(var/datum/job/J as anything in SSjob.occupations)
			if(!J.population_limits)
				continue
			if(J.get_slot_scaling_population() != population || J.get_slot_scaling_population(TRUE) != population)
				CRASH("Unexpected test population")
			for(var/late in list(FALSE, TRUE))
				pairs++
				if(!check_pair(player, J, late, other))
					failures++
		log_world("CLAIM population=[population] cumulative=[pairs] failures=[failures]")
	GLOB.player_list -= living
	for(var/mob/M as anything in lobby + living)
		qdel(M)
	if(pairs != 120)
		failures++
	log_world("CLAIM complete pairs=[pairs] failures=[failures]")
