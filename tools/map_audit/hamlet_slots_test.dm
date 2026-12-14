// Offline test only. Include at the end of a copy of roguetown.dme.
// Run on an isolated local server, before login. Never include in the live game.
SUBSYSTEM_DEF(hamlet_slots_test)
	name = "Hamlet slot test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_slots_test/Initialize()
	if(length(GLOB.clients) || length(GLOB.new_player_list) || living_player_count())
		CRASH("Expected an empty test server")
	var/list/scaled = list()
	var/expected = SSmapping.current_map.map_name == "Rogue Hamlet" && !CONFIG_GET(flag/hamlet_static_slots) ? 19 : 0
	var/errors = 0
	for(var/datum/job/J as anything in SSjob.occupations)
		if(!length(J.slot_population_thresholds))
			continue
		if(J.antag_job || J.bypass_latejoin_position_limit || J.supports_scientist_slot_bypass() || J.current_positions || !isnull(J.admin_position_limit))
			errors++
		var/last = 0
		for(var/limit in J.slot_population_thresholds)
			if(limit <= last || limit > 100)
				errors++
			last = limit
		if(length(J.slot_population_thresholds)+1 != J.total_positions || J.total_positions != J.spawn_positions)
			errors++
		scaled += J
		log_world("SLOTS [J.type] [J.spawn_positions] [J.total_positions] [json_encode(J.slot_population_thresholds)]")
	if(length(scaled) != expected)
		errors++
	var/list/suggestions = hamlet_service_suggestions()
	var/list/late_suggestions = hamlet_service_suggestions(TRUE)
	if(!expected && (length(suggestions) || length(late_suggestions)))
		errors++
	if(length(scaled))
		var/list/guard_roles = list(/datum/job/roguetown/guardsman, /datum/job/roguetown/manorguard, /datum/job/roguetown/warden, /datum/job/roguetown/vanguard, /datum/job/roguetown/squire, /datum/job/roguetown/knight)
		var/list/wanted_guards = list("40" = 9, "45" = 10, "50" = 12)
		var/datum/job/doctor = SSjob.GetJobType(/datum/job/roguetown/physician)
		var/datum/job/chemist = SSjob.GetJobType(/datum/job/roguetown/apothecary)
		if(!suggestions?[doctor.type] || !suggestions?[chemist.type] || suggestions?[/datum/job/roguetown/knight])
			errors++
		var/list/choices = list()
		choices[doctor.title] = TRUE
		suggestions = hamlet_unclaimed_jobs(choices)
		if(suggestions[doctor.type] || suggestions[chemist.type] || !suggestions[/datum/job/roguetown/farmer])
			errors++
		doctor.set_admin_position_limit(0)
		suggestions = hamlet_unclaimed_jobs(choices)
		if(suggestions[doctor.type] || !suggestions[chemist.type])
			errors++
		late_suggestions = hamlet_service_suggestions(TRUE)
		if(late_suggestions[doctor.type] || !late_suggestions[chemist.type])
			errors++
		doctor.reset_admin_position_limit()
		// Unoccupied roles can be suggested even if they had ready votes.
		late_suggestions = hamlet_service_suggestions(TRUE)
		if(!late_suggestions[doctor.type] || !late_suggestions[chemist.type] || late_suggestions[/datum/job/roguetown/knight])
			errors++
		doctor.current_positions = 1
		late_suggestions = hamlet_service_suggestions(TRUE)
		if(late_suggestions[doctor.type] || late_suggestions[chemist.type] || !late_suggestions[/datum/job/roguetown/farmer])
			errors++
		doctor.current_positions = 0
		var/list/lobby = list()
		var/list/living = list()
		var/mob/dead/new_player/unready = new
		lobby += unready
		for(var/population in 0 to 100)
			if(population)
				var/mob/dead/new_player/ready = new
				ready.ready = PLAYER_READY_TO_PLAY
				lobby += ready
				var/mob/living/carbon/human/consistent/playing = new
				GLOB.player_list |= playing
				living += playing
			if(wanted_guards["[population]"])
				var/ready_slots = 0
				var/late_slots = 0
				for(var/role in guard_roles)
					var/datum/job/guard = SSjob.GetJobType(role)
					ready_slots += guard.get_position_limit()
					late_slots += SSjob.get_latejoin_position_limit(guard)
				log_world("HAMLET GUARD pop=[population] ready=[ready_slots] late=[late_slots]")
				if(ready_slots != wanted_guards["[population]"] || late_slots != ready_slots)
					errors++
			for(var/datum/job/J as anything in scaled)
				var/wanted = 1
				for(var/threshold in J.slot_population_thresholds)
					if(population >= threshold)
						wanted++
				if(J.get_position_limit() != wanted || SSjob.get_latejoin_position_limit(J) != wanted)
					log_world("SLOTS FAIL [population] [J.type] wanted [wanted] got [J.get_position_limit()] [SSjob.get_latejoin_position_limit(J)]")
					errors++
		GLOB.player_list -= living
		for(var/datum/job/J as anything in scaled)
			if(SSjob.get_latejoin_position_limit(J) != 1 || J.get_position_limit() != J.spawn_positions)
				errors++
			J.current_positions = J.total_positions
			if(SSjob.get_latejoin_position_limit(J) != J.current_positions)
				errors++
			J.current_positions = 0
			for(var/override in list(0, -1, 5))
				J.set_admin_position_limit(override)
				if(J.get_position_limit() != override || SSjob.get_latejoin_position_limit(J) != override)
					errors++
			J.reset_admin_position_limit()
			if(SSjob.get_latejoin_position_limit(J) != 1 || J.total_positions != J.spawn_positions)
				errors++
		for(var/mob/M as anything in lobby + living)
			qdel(M)
	log_world("SLOTS complete [SSmapping.current_map.map_name] roles=[length(scaled)] expected=[expected] failures=[errors]")
	return SS_INIT_SUCCESS
