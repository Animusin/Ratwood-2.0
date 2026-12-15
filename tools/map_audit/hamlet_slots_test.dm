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
	var/checked = check_backups(expected)
	log_world("BACKUP enabled=[!!expected] success=[!!checked]")
	if(!checked)
		errors++
	var/list/suggestions = hamlet_service_suggestions()
	var/list/late_suggestions = hamlet_service_suggestions(TRUE)
	if(!expected && (length(suggestions) || length(late_suggestions)))
		errors++
	if(length(scaled))
		var/offers_ok = check_offers()
		log_world("OFFER selection ok=[!!offers_ok]")
		if(!offers_ok)
			errors++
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
		var/list/replay
		if(fexists("tmp/production/ballots.json"))
			replay = json_decode(file2text("tmp/production/ballots.json"))
		var/list/lobby = list()
		var/list/living = list()
		var/mob/dead/new_player/unready = new
		lobby += unready
		var/demand_checks = 0
		for(var/population in 0 to 100)
			if(population)
				var/mob/dead/new_player/ready = new
				ready.ready = PLAYER_READY_TO_PLAY
				lobby += ready
				var/mob/living/carbon/human/consistent/playing = new
				GLOB.player_list |= playing
				living += playing
			if(wanted_guards["[population]"])
				if(replay)
					if(!length(replay["[population]"]))
						CRASH("Missing replay at [population]")
					errors += replay_ballots(replay["[population]"], population)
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
				var/next_limit = wanted + ((population + 1) in J.slot_population_thresholds)
				if(hamlet_contested_pick(J, wanted, TRUE) || !hamlet_contested_pick(J, wanted + 1, TRUE))
					errors++
				if(hamlet_contested_pick(J, next_limit - 1, FALSE) || !hamlet_contested_pick(J, next_limit, FALSE))
					errors++
				demand_checks += 4
				if(J.get_position_limit() != wanted || SSjob.get_latejoin_position_limit(J) != wanted)
					log_world("SLOTS FAIL [population] [J.type] wanted [wanted] got [J.get_position_limit()] [SSjob.get_latejoin_position_limit(J)]")
					errors++
		log_world("DEMAND ready and preview checks=[demand_checks] errors=[errors]")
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
				if(hamlet_contested_pick(J, 5, TRUE) || hamlet_contested_pick(J, 5, FALSE) != (override == 5))
					errors++
			J.reset_admin_position_limit()
			if(SSjob.get_latejoin_position_limit(J) != 1 || J.total_positions != J.spawn_positions)
				errors++
		for(var/mob/M as anything in lobby + living)
			qdel(M)
	log_world("SLOTS complete [SSmapping.current_map.map_name] roles=[length(scaled)] expected=[expected] failures=[errors]")
	return SS_INIT_SUCCESS

// The menu has already applied the viewer's eligibility and High demand.
// Keep ties stable, split them by service first, and never turn a mandatory
// role into a backup or overwrite a player's existing Medium choice.
/datum/controller/subsystem/hamlet_slots_test/proc/check_offers()
	var/datum/job/farm = SSjob.GetJobType(/datum/job/roguetown/farmer)
	var/datum/job/doctor = SSjob.GetJobType(/datum/job/roguetown/physician)
	var/datum/job/chemist = SSjob.GetJobType(/datum/job/roguetown/apothecary)
	var/datum/job/merchant = SSjob.GetJobType(/datum/job/roguetown/merchant)
	var/list/eligible = list()
	for(var/datum/job/J in list(farm,doctor,chemist,merchant))
		eligible[J.type] = J.title
	var/list/gaps = hamlet_unclaimed_jobs(null)
	var/list/picks = list()
	var/list/wanted = list(doctor,farm,chemist,farm)
	for(var/i in 1 to 4)
		if(hamlet_backup_offer(eligible,gaps,picks,i-1) != wanted[i])
			return FALSE
	picks[farm.title] = JP_LOW
	if(hamlet_backup_offer(eligible,gaps,picks,0) != farm)
		return FALSE
	gaps -= farm.type
	if(hamlet_backup_offer(eligible,gaps,picks,1) != chemist)
		return FALSE
	eligible -= chemist.type
	if(hamlet_backup_offer(eligible,gaps,picks,1) != doctor)
		return FALSE
	for(var/level in list(JP_MEDIUM, JP_HIGH))
		picks[chemist.title] = level
		if(hamlet_backup_offer(eligible,gaps,picks,0) != farm)
			return FALSE
	picks[farm.title] = JP_MEDIUM
	return !hamlet_backup_offer(eligible,gaps,picks,0) && !hamlet_backup_offer(null,null,picks,0)

/datum/controller/subsystem/hamlet_slots_test/proc/check_backups(enabled)
	var/datum/job/servant = SSjob.GetJobType(/datum/job/roguetown/servant)
	var/datum/job/farm = SSjob.GetJobType(/datum/job/roguetown/farmer)
	var/datum/job/doctor = SSjob.GetJobType(/datum/job/roguetown/physician)
	var/datum/job/chemist = SSjob.GetJobType(/datum/job/roguetown/apothecary)
	var/datum/job/visitor = SSjob.GetJobType(/datum/job/roguetown/adventurer)
	var/list/jobs = list(servant, visitor, chemist, farm, doctor)
	var/list/picks = list()
	picks[servant.title] = JP_MEDIUM
	picks[chemist.title] = JP_MEDIUM
	picks[farm.title] = JP_MEDIUM
	var/list/given = hamlet_backup_order(jobs, picks, JP_MEDIUM)
	if(!enabled)
		return given == jobs
	if(given[1] != chemist || given[2] != visitor || given[3] != farm || given[4] != servant || given[5] != doctor || jobs[1] != servant)
		return FALSE
	doctor.current_positions = 1
	given = hamlet_backup_order(jobs, picks, JP_MEDIUM)
	doctor.current_positions = 0
	if(given[1] != farm || given[3] != servant || given[4] != chemist)
		return FALSE
	for(var/excluded in list(visitor, SSjob.GetJobType(/datum/job/roguetown/mercenary), SSjob.GetJobType(/datum/job/roguetown/merchant), SSjob.GetJobType(/datum/job/roguetown/bandit)))
		var/datum/job/other = excluded
		picks[other.title] = JP_MEDIUM
		if(hamlet_backup_order(jobs, picks, JP_MEDIUM) != jobs)
			return FALSE
		picks -= other.title
	var/datum/job/tailor = SSjob.GetJobType(/datum/job/roguetown/tailor)
	picks.Cut()
	picks[servant.title] = JP_LOW
	picks[tailor.title] = JP_LOW
	picks[farm.title] = JP_LOW
	var/list/mixed = list(servant, visitor, tailor, farm)
	servant.current_positions = 1
	given = hamlet_backup_order(mixed, picks, JP_LOW)
	servant.current_positions = 0
	if(given[1] != farm || given[2] != visitor || given[3] != tailor || given[4] != servant || mixed[1] != servant)
		return FALSE
	picks.Cut()
	for(var/level in list(JP_HIGH, JP_MEDIUM, JP_LOW))
		picks[servant.title] = level
		picks[farm.title] = level
		given = hamlet_backup_order(jobs, picks, level)
		if(given[1] != (level == JP_HIGH ? servant : farm))
			return FALSE
		if(picks[servant.title] != level || picks[farm.title] != level)
			return FALSE
	farm.set_admin_position_limit(0)
	given = hamlet_backup_order(jobs, picks, JP_LOW)
	farm.reset_admin_position_limit()
	return given[1] == servant && given[4] == farm

// Recompute offers from the original votes before replaying assignments.
// Respect the order in which the synthetic volunteers reopen their menus.
/datum/controller/subsystem/hamlet_slots_test/proc/replay_offers(list/trial)
	var/list/original = trial["original"]
	var/list/high = list()
	var/list/medium = list()
	for(var/list/row as anything in original)
		for(var/name in row[1])
			var/datum/job/J = SSjob.GetJobType(text2path("/datum/job/roguetown/[name]"))
			high[J.title]++
		for(var/name in row[2])
			var/datum/job/J = SSjob.GetJobType(text2path("/datum/job/roguetown/[name]"))
			medium[J.title] = TRUE
	var/list/eligible = hamlet_unclaimed_jobs(high)
	var/errors = 0
	for(var/list/check as anything in trial["offers"])
		var/list/row = original[check[1]]
		var/list/picks = list()
		for(var/tier in 1 to 3)
			for(var/name in row[tier])
				var/datum/job/J = SSjob.GetJobType(text2path("/datum/job/roguetown/[name]"))
				picks[J.title] = SSjob.level_order[tier]
		var/datum/job/offer = hamlet_backup_offer(eligible, hamlet_unclaimed_jobs(medium), picks, check[2])
		var/wanted = check[3] ? text2path("/datum/job/roguetown/[check[3]]") : null
		if(offer?.type != wanted)
			log_world("OFFER mismatch expected=[wanted] got=[offer?.type]")
			errors++
		if(offer)
			medium[offer.title] = TRUE
	return errors

// Replay eligible synthetic ballots with the server's own job datums, service
// groups, preference ordering and ready-player caps. The separate claims test
// covers the real eligibility loop and final assignment with a local client.
/datum/controller/subsystem/hamlet_slots_test/proc/replay_ballots(list/rounds, population)
	var/errors = 0
	var/seen = 0
	var/offers = 0
	for(var/list/trial as anything in rounds)
		if(length(trial["offers"]))
			errors += replay_offers(trial)
			offers += length(trial["offers"])
		var/list/ballots = trial["ballots"]
		var/list/expected = trial["expected"]
		if(length(ballots) != population || length(expected) != population)
			CRASH("Invalid Hamlet ballot count")
		var/list/assigned = new/list(population)
		var/list/taken = list()
		for(var/datum/job/role as anything in SSjob.occupations)
			if(!role.required || !role.spawn_positions)
				continue
			var/name = copytext("[role.type]", length("/datum/job/roguetown/")+1)
			for(var/tier in 1 to 3)
				for(var/i in 1 to population)
					if(!assigned[i] && (name in ballots[i][tier]))
						assigned[i] = role
						role.current_positions++
						taken += role
						break
				if(role.current_positions)
					break

		for(var/tier in 1 to 3)
			var/level = SSjob.level_order[tier]
			for(var/i in 1 to population)
				if(assigned[i])
					continue
				var/list/jobs = list()
				var/list/picks = list()
				for(var/name in ballots[i][tier])
					var/datum/job/role = SSjob.GetJobType(text2path("/datum/job/roguetown/[name]"))
					if(!role)
						CRASH("Unknown Hamlet replay job [name]")
					jobs += role
					picks[role.title] = level
				var/list/ordered = hamlet_backup_order(jobs, picks, level)
				for(var/datum/job/role as anything in ordered)
					var/cap = role.get_position_limit()
					if(cap != -1 && role.current_positions >= cap)
						continue
					assigned[i] = role
					role.current_positions++
					taken += role
					break
		for(var/i in 1 to population)
			var/datum/job/role = assigned[i]
			var/wanted = expected[i] ? text2path("/datum/job/roguetown/[expected[i]]") : null
			if(role?.type != wanted)
				if(errors < 5)
					log_world("BALLOT mismatch [trial["scenario"]] n=[population] player=[i] expected=[wanted] got=[role?.type]")
				errors++
			seen++
		for(var/datum/job/role as anything in taken)
			role.current_positions--
		CHECK_TICK
	if(offers)
		log_world("OFFER population=[population] checked=[offers] errors=[errors]")
	log_world("BALLOT population=[population] rounds=[length(rounds)] applicants=[seen] errors=[errors]")
	return errors
