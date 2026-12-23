/datum/round_event_control/antagonist/solo/ratwood_bandits/get_antag_amount()
	return SSjob.get_latejoin_position_limit(SSjob.GetJob(ROLE_BANDIT))

/datum/round_event/antagonist/ratwood_bandits/setup()
	// Setup runs before the regular villain signup loop.
	processing = FALSE
	for(var/mob/dead/new_player/player as anything in GLOB.new_player_list)
		var/player_key = player.ckey
		if(SSgamemode.queued_villains[player_key] != ROLE_BANDIT)
			continue
		SSgamemode.queued_villains -= player_key
		if(!player.client || player.spawning)
			continue
		to_chat(player, span_boldwarning("You have been chosen for villainy as a [ROLE_BANDIT]!"))
		player.AttemptLateSpawn(ROLE_BANDIT)
	processing = TRUE
