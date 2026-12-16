// Offline test only. Include at the end of a copy of roguetown.dme.
// Run on an isolated local server, before login. Never include in the live game.
SUBSYSTEM_DEF(hamlet_slots_test)
	name = "Hamlet slot test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_slots_test/Initialize()
	if(length(GLOB.clients) || length(GLOB.new_player_list) || living_player_count())
		CRASH("Expected an empty test server")
	var/hamlet = SSmapping.current_map.map_name == "Rogue Hamlet"
	var/enabled = hamlet && !CONFIG_GET(flag/hamlet_static_slots)
	var/errors = 0
	var/list/limits = list(
		/datum/job/roguetown/guardsman = list(2, 3, 4),
		/datum/job/roguetown/manorguard = list(2, 3, 4),
		/datum/job/roguetown/warden = list(2, 3, 4),
		/datum/job/roguetown/vanguard = list(2, 3, 4),
		/datum/job/roguetown/knight = list(1, 2, 2),
		/datum/job/roguetown/squire = list(1, 2, 2),
		/datum/job/roguetown/wapprentice = list(1, 2, 2),
		/datum/job/roguetown/councillor = list(1, 1, 2),
		/datum/job/roguetown/apothecary = list(1, 1, 2),
		/datum/job/roguetown/orthodoxist = list(1, 2, 2),
		/datum/job/roguetown/druid = list(1, 2, 2),
		/datum/job/roguetown/keeper = list(1, 2, 2),
		/datum/job/roguetown/monk = list(2, 4, 4),
		/datum/job/roguetown/templar = list(1, 2, 2),
		/datum/job/roguetown/adventurer/courtagent = list(1, 2, 2),
	)
	var/datum/job/lord = SSjob.GetJobType(/datum/job/roguetown/lord)
	if(hamlet)
		if(lord.title != "Grand Duke" || lord.display_title != "Baron" || lord.f_title != "Baroness" || lord.spawn_positions != 1)
			errors++
		for(var/disabled in list(/datum/job/roguetown/baron, /datum/job/roguetown/slaver, /datum/job/roguetown/adventurer/courtslave))
			var/datum/job/blocked = SSjob.GetJobType(disabled)
			if(blocked.spawn_positions || blocked.total_positions)
				errors++
		for(var/head_type in list(/datum/job/roguetown/wardenmaster, /datum/job/roguetown/watchcaptain, /datum/job/roguetown/captain, /datum/job/roguetown/marshal, /datum/job/roguetown/guildmaster, /datum/job/roguetown/physician, /datum/job/roguetown/priest, /datum/job/roguetown/barkeep, /datum/job/roguetown/steward))
			var/datum/job/head = SSjob.GetJobType(head_type)
			if(head?.get_position_limit() != 1 || SSjob.get_latejoin_position_limit(head) != 1)
				errors++
	else if(SSmapping.current_map.map_name == "Rockhill" && (lord.display_title != "Duke" || lord.f_title != "Duchess"))
		errors++
	for(var/datum/job/J as anything in SSjob.occupations)
		if(!!J.population_limits != (enabled && (J.type in limits)))
			errors++
		if(J.population_limits && (J.antag_job || J.bypass_latejoin_position_limit || J.supports_scientist_slot_bypass()))
			errors++
	var/datum/job/adventurer = SSjob.GetJobType(/datum/job/roguetown/adventurer)
	var/datum/job/mercenary = SSjob.GetJobType(/datum/job/roguetown/mercenary)
	var/list/lobby = list()
	var/list/living = list()
	var/mob/dead/new_player/unready = new
	for(var/population in 0 to 61)
		if(population)
			var/mob/dead/new_player/ready = new
			ready.ready = PLAYER_READY_TO_PLAY
			lobby += ready
			var/mob/living/carbon/human/consistent/playing = new
			GLOB.player_list |= playing
			living += playing
		if(!check_limit(adventurer, max(2, floor(population / 10))) || !check_limit(mercenary, max(1, floor(population / 20))))
			errors++
		if(hamlet)
			var/tier = (!enabled || population > 60) ? 3 : (population <= 30 ? 1 : 2)
			for(var/role in limits)
				var/datum/job/J = SSjob.GetJobType(role)
				var/list/caps = limits[role]
				if(!check_limit(J, caps[tier]))
					errors++
			// A full patrol or knight roster must never consume its counterpart's places.
			for(var/role in list(/datum/job/roguetown/warden, /datum/job/roguetown/guardsman, /datum/job/roguetown/knight))
				var/datum/job/full = SSjob.GetJobType(role)
				full.current_positions = full.get_position_limit()
				for(var/other in limits)
					var/list/caps = limits[other]
					if(!check_limit(SSjob.GetJobType(other), caps[tier]))
						errors++
				full.current_positions = 0
		if(population in list(0, 10, 30, 31, 40, 50, 60, 61))
			log_world("SLOTS pop=[population] adventurer=[adventurer.get_position_limit()] mercenary=[mercenary.get_position_limit()] failures=[errors]")
	GLOB.player_list -= living
	if(enabled)
		for(var/role in limits)
			var/datum/job/J = SSjob.GetJobType(role)
			var/list/caps = limits[role]
			if(SSjob.get_latejoin_position_limit(J) != caps[1] || J.get_position_limit() != caps[3])
				errors++
			J.current_positions = J.total_positions
			if(SSjob.get_latejoin_position_limit(J) != J.current_positions)
				errors++
			J.current_positions = 0
			for(var/override in list(0, -1, 5))
				J.set_admin_position_limit(override)
				if(!check_limit(J, override))
					errors++
			J.reset_admin_position_limit()
			if(SSjob.get_latejoin_position_limit(J) != caps[1] || J.total_positions != J.spawn_positions)
				errors++
	for(var/mob/M as anything in lobby + living)
		qdel(M)
	qdel(unready)
	log_world("SLOTS complete [SSmapping.current_map.map_name] enabled=[enabled] ruler=[lord.display_title]/[lord.f_title] failures=[errors]")
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_slots_test/proc/check_limit(datum/job/J, expected)
	if(J.get_position_limit() == expected && SSjob.get_latejoin_position_limit(J) == expected)
		return TRUE
	log_world("SLOTS FAIL [J.type] expected=[expected] ready=[J.get_position_limit()] late=[SSjob.get_latejoin_position_limit(J)]")
	return FALSE
