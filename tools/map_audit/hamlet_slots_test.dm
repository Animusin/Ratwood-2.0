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
		if(!J.shared_slot_jobs)
			continue
		if(J.antag_job || J.bypass_latejoin_position_limit || J.supports_scientist_slot_bypass() || J.current_positions || J.spawn_positions < 2 || J.total_positions != J.spawn_positions)
			errors++
		if(!(J in J.shared_slot_jobs))
			errors++
		scaled += J
	if(length(scaled) != expected)
		errors++
	if(expected)
		var/list/heads = list(/datum/job/roguetown/wardenmaster, /datum/job/roguetown/watchcaptain, /datum/job/roguetown/captain, /datum/job/roguetown/marshal, /datum/job/roguetown/guildmaster, /datum/job/roguetown/physician, /datum/job/roguetown/priest, /datum/job/roguetown/barkeep, /datum/job/roguetown/steward)
		var/list/lobby = list()
		var/list/living = list()
		var/mob/dead/new_player/unready = new
		for(var/population in 0 to 60)
			if(population)
				var/mob/dead/new_player/ready = new
				ready.ready = PLAYER_READY_TO_PLAY
				lobby += ready
				var/mob/living/carbon/human/consistent/playing = new
				GLOB.player_list |= playing
				living += playing
			for(var/role in heads)
				var/datum/job/head = SSjob.GetJobType(role)
				if(head?.get_position_limit() != 1 || SSjob.get_latejoin_position_limit(head) != 1)
					errors++
			for(var/datum/job/J as anything in scaled)
				var/wanted = min(J.spawn_positions, 1 + floor(population / 20))
				if(J.get_position_limit() != wanted || SSjob.get_latejoin_position_limit(J) != wanted)
					errors++
				J.current_positions = wanted
				for(var/datum/job/peer as anything in scaled)
					if(peer == J)
						continue
					var/left = floor(population / 20) - ((peer in J.shared_slot_jobs) ? wanted - 1 : 0)
					var/limit = min(peer.spawn_positions, 1 + left)
					if(peer.get_position_limit() != limit || SSjob.get_latejoin_position_limit(peer) != limit)
						errors++
				J.current_positions = 0
			if(population in list(40,45,50))
				var/datum/job/guard = SSjob.GetJobType(/datum/job/roguetown/guardsman)
				var/datum/job/warden = SSjob.GetJobType(/datum/job/roguetown/warden)
				var/datum/job/vanguard = SSjob.GetJobType(/datum/job/roguetown/vanguard)
				var/datum/job/knight = SSjob.GetJobType(/datum/job/roguetown/knight)
				guard.current_positions = 2
				warden.current_positions = 2
				if(guard.get_position_limit() != 2 || warden.get_position_limit() != 2 || vanguard.get_position_limit() != 1 || knight.get_position_limit() != 2)
					errors++
				guard.current_positions--
				if(warden.get_position_limit() != 3 || SSjob.get_latejoin_position_limit(vanguard) != 2)
					errors++
				guard.current_positions = 0
				warden.current_positions = 0
				log_world("SLOTS pop=[population] shared failures=[errors]")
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
		qdel(unready)
	log_world("SLOTS complete [SSmapping.current_map.map_name] roles=[length(scaled)] expected=[expected] failures=[errors]")
	return SS_INIT_SUCCESS
