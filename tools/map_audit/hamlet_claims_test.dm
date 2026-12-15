// Disposable Hamlet world only. Two requests observe the same last free seat.
// Optional two-clients mode requires independent local lobby connections.
// Call AssignRole directly to exercise its final check, without bypassing
// job restrictions in production or spawning any test characters into play.
SUBSYSTEM_DEF(hamlet_claims_test)
	name = "Hamlet slot contention"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/menu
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
	var/datum/job/tailor = SSjob.GetJobType(/datum/job/roguetown/tailor)
	var/failures = 0
	// Read one real lobby ballot at each ready state. A Medium volunteer
	// covers their service for the second star only. Low never suppresses it.
	var/datum/job/doctor = SSjob.GetJobType(/datum/job/roguetown/physician)
	var/datum/job/chemist = SSjob.GetJobType(/datum/job/roguetown/apothecary)
	var/list/trial = list()
	trial[servant.title] = JP_HIGH
	trial[doctor.title] = JP_MEDIUM
	trial[farm.title] = JP_LOW
	prefs.job_preferences = trial
	var/initial_ready = player.ready
	for(var/state in list(initial_ready, PLAYER_READY_TO_PLAY))
		player.ready = state
		var/list/high = list()
		var/list/medium = list()
		var/list/suggest = hamlet_service_suggestions(FALSE, high, medium)
		var/list/unstaffed = hamlet_unclaimed_jobs(medium)
		var/ready = state == PLAYER_READY_TO_PLAY
		var/ok = !!high[servant.title] == ready && !!medium[doctor.title] == ready && !medium[farm.title]
		ok = ok && suggest[chemist.type] && !!unstaffed[chemist.type] != ready && unstaffed[farm.type]
		if(ready)
			ok = ok && high[servant.title] == 1
		prefs.SetChoices(player)
		log_world("SIGNAL ready=[ready] medicine=[unstaffed[chemist.type] ? 2 : 1] farm=[unstaffed[farm.type] ? 2 : 1] ok=[ok]")
		if(!ok)
			failures++
	player.ready = initial_ready
	for(var/scenario in list("medium", "low", "first", "different", "closed", "restricted", "town", "spread"))
		var/level = scenario == "low" ? JP_LOW : JP_MEDIUM
		var/list/ballot = list()
		ballot[servant.title] = scenario == "first" ? JP_HIGH : level
		ballot[farm.title] = scenario == "different" ? JP_LOW : level
		var/expected = (scenario == "medium" || scenario == "low") ? farm.title : servant.title
		if(scenario == "town")
			ballot -= servant.title
			ballot[tailor.title] = level
			expected = farm.title
		if(scenario == "spread")
			ballot -= farm.title
			ballot[tailor.title] = level
			servant.set_admin_position_limit(2)
			servant.current_positions = 1
			expected = tailor.title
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
		if(scenario == "spread")
			ok = ok && servant.current_positions == 1
			servant.current_positions = 0
			servant.reset_admin_position_limit()
		if(!ok || farm.current_positions || servant.current_positions || tailor.current_positions)
			failures++
	prefs.job_preferences = saved
	prefs.lastclass = last
	return failures

// A second independent ballot for machines where two local Dream Seekers
// resolve to one login. This voter never participates in actual job assignment.
/mob/dead/new_player/hamlet_voter
	var/list/ballot = list()

/mob/dead/new_player/hamlet_voter/hamlet_lobby_ballot()
	return ballot

/datum/browser/noclose/set_content(ncontent)
	if(window_id == "mob_occupation")
		SShamlet_claims_test.menu = ncontent
	return ..()

/datum/controller/subsystem/hamlet_claims_test/proc/check_offer(mob/dead/new_player/viewer)
	var/datum/preferences/prefs = viewer.client.prefs
	var/list/previous = prefs.job_preferences
	var/last = prefs.lastclass
	var/datum/job/servant = SSjob.GetJobType(/datum/job/roguetown/servant)
	var/datum/job/farm = SSjob.GetJobType(/datum/job/roguetown/farmer)
	var/mob/dead/new_player/hamlet_voter/voter = new
	voter.ballot[servant.title] = JP_HIGH
	// Every other service has a backup. Only the farm has two stars.
	for(var/list/group as anything in hamlet_service_groups())
		var/datum/job/role = SSjob.GetJobType(group[1])
		if(role != farm)
			voter.ballot[role.title] = JP_MEDIUM
	prefs.lastclass = null
	prefs.job_preferences = list()
	prefs.job_preferences[servant.title] = JP_HIGH
	var/link = "task=setJobLevel;level=2;text=[url_encode(farm.title)]'>Set "
	var/failures = 0
	for(var/scenario in list("alone", "preview", "ready", "locked", "unavailable", "low", "accepted", "withdrawn"))
		voter.ready = (scenario == "alone" || scenario == "withdrawn") ? PLAYER_NOT_READY : PLAYER_READY_TO_PLAY
		viewer.ready = scenario == "preview" ? PLAYER_NOT_READY : PLAYER_READY_TO_PLAY
		if(scenario == "low")
			prefs.job_preferences[farm.title] = JP_LOW
		if(scenario == "unavailable")
			farm.set_admin_position_limit(0)
		var/locked = SSticker.job_change_locked
		if(scenario == "locked")
			SSticker.job_change_locked = TRUE
		menu = null
		if(scenario == "accepted")
			prefs.UpdateJobPreference(viewer, farm.title, 2)
		else
			prefs.SetChoices(viewer)
		SSticker.job_change_locked = locked
		if(scenario == "unavailable")
			farm.reset_admin_position_limit()
		var/warn = !!findtext(menu,"more applicants than slots")
		var/offer = !!findtext(menu,link)
		var/expected_offer = (scenario in list("preview", "ready", "low"))
		var/ok = length(menu) && warn == (voter.ready == PLAYER_READY_TO_PLAY) && offer == expected_offer
		if(offer)
			ok = ok && !!findtext(menu, scenario == "low" ? "currently Low" : "currently Never")
		if(scenario == "locked")
			ok = ok && !findtext(menu," to Medium</a>")
		var/wanted = scenario == "low" ? JP_LOW : ((scenario == "accepted" || scenario == "withdrawn") ? JP_MEDIUM : null)
		ok = ok && prefs.job_preferences[servant.title] == JP_HIGH && prefs.job_preferences[farm.title] == wanted
		log_world("PROMPT [scenario] warning=[warn] farm_link=[offer] expected=[expected_offer] first=[prefs.job_preferences[servant.title]] backup=[prefs.job_preferences[farm.title]] ok=[ok]")
		if(!ok)
			failures++
	viewer.ready = PLAYER_NOT_READY
	prefs.job_preferences = previous
	prefs.lastclass = last
	qdel(voter)
	menu = null
	return failures

// Two separate, local lobby clients. A preview counts a player about to
// ready up once, and must not count the same person twice after Ready.
/datum/controller/subsystem/hamlet_claims_test/proc/check_lobby(mob/dead/new_player/a, mob/dead/new_player/b)
	var/datum/job/servant = SSjob.GetJobType(/datum/job/roguetown/servant)
	var/datum/job/farm = SSjob.GetJobType(/datum/job/roguetown/farmer)
	var/list/previous_a = a.client.prefs.job_preferences
	var/list/previous_b = b.client.prefs.job_preferences
	var/list/ballot = list()
	ballot[servant.title] = JP_HIGH
	ballot[farm.title] = JP_MEDIUM
	for(var/mob/dead/new_player/P in list(a,b))
		P.client.prefs.job_preferences = ballot.Copy()
		P.client.prefs.lastclass = null
	var/failures = 0
	for(var/ready in 0 to 2)
		a.ready = ready >= 1 ? PLAYER_READY_TO_PLAY : PLAYER_NOT_READY
		b.ready = ready >= 2 ? PLAYER_READY_TO_PLAY : PLAYER_NOT_READY
		var/list/high = list()
		var/list/medium = list()
		hamlet_service_suggestions(FALSE, high, medium)
		var/count = high[servant.title] ? high[servant.title] : 0
		var/warn_a = hamlet_contested_pick(servant, count, a.ready == PLAYER_READY_TO_PLAY)
		var/warn_b = hamlet_contested_pick(servant, count, b.ready == PLAYER_READY_TO_PLAY)
		var/ok = count == ready && !!medium[farm.title] == (ready > 0) && warn_a == (ready == 2) && warn_b == (ready > 0)
		log_world("DUAL ready=[ready] high=[count] warnings=[warn_a],[warn_b] ok=[ok]")
		if(!ok)
			failures++
		a.client.prefs.SetChoices(a)
		b.client.prefs.SetChoices(b)
		sleep(10)
	var/assigned = SSjob.DivideOccupations(list()) && !length(SSjob.unassigned)
	assigned = assigned && servant.current_positions == 1 && farm.current_positions == 1 && a.mind.assigned_role != b.mind.assigned_role
	log_world("DUAL split [a.mind.assigned_role] / [b.mind.assigned_role] ok=[assigned]")
	if(!assigned)
		failures++
	SSjob.release_failed_spawn(a)
	SSjob.release_failed_spawn(b)
	a.client.prefs.job_preferences = previous_a
	b.client.prefs.job_preferences = previous_b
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
	if(dual)
		failures += check_lobby(player, other)
	else
		failures += check_offer(player)
	var/pairs = 0
	for(var/population in list(40,45,50))
		while(length(lobby) < population)
			var/mob/dead/new_player/ready = new
			ready.ready = PLAYER_READY_TO_PLAY
			lobby += ready
			var/mob/living/carbon/human/consistent/playing = new
			GLOB.player_list |= playing
			living += playing
		for(var/datum/job/J as anything in SSjob.occupations)
			if(!length(J.slot_population_thresholds))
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
	if(pairs != 114)
		failures++
	log_world("CLAIM complete pairs=[pairs] failures=[failures]")
