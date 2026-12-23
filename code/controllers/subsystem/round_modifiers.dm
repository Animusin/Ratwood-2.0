/datum/controller/subsystem/gamemode
	var/level = 2
	var/budget = 0
	var/list/active_modifiers = list()
	var/modifiers_rolled = FALSE
	var/modifiers_rolling = FALSE
	var/datum/round_modifier_policy/round_modifier_policy

/datum/controller/subsystem/gamemode/proc/get_round_modifier_policy()
	if(round_modifier_policy)
		return round_modifier_policy
	round_modifier_policy_name = CONFIG_GET(string/round_modifier_policy)
	if(round_modifier_policy_name == "upstream")
		round_modifier_policy = new /datum/round_modifier_policy/upstream
	else
		round_modifier_policy_name = "ratwood"
		round_modifier_policy = new /datum/round_modifier_policy/ratwood
	return round_modifier_policy

/datum/controller/subsystem/gamemode/proc/chaos_vote_result(winner)
	if(modifiers_rolled)
		return
	var/datum/round_modifier_policy/policy = get_round_modifier_policy()
	policy.handle_vote(src, winner)
	if(round_modifier_policy_name != "ratwood")
		to_chat(world, span_notice("<b>[chaos_mode_name]!</b>"))
	roll_round_modifiers()

/datum/controller/subsystem/gamemode/proc/roll_round_modifiers()
	if(modifiers_rolled || modifiers_rolling)
		return
	modifiers_rolling = TRUE
	if(istype(SSvote.current_vote, /datum/vote/chaos))
		SSvote.end_vote()
	var/datum/round_modifier_policy/policy = get_round_modifier_policy()
	policy.select_modifiers(src)
	apply_round_modifiers()
	modifiers_rolled = TRUE
	modifiers_rolling = FALSE

/// The old upstream picker is deliberately retained behind the policy hook.
/datum/controller/subsystem/gamemode/proc/roll_upstream_round_modifiers()
	switch(level)
		if(0)
			active_modifiers += new /datum/round_modifier/adventure
		if(1)
			budget = rand(2, 5)
		if(2)
			budget = rand(6, 8)
		if(3)
			budget = rand(6, 12)

	var/list/pool = list()
	for(var/modifier_type in subtypesof(/datum/round_modifier))
		if(ispath(modifier_type, /datum/round_modifier/ratwood))
			continue
		var/datum/round_modifier/modifier = new modifier_type
		if(level < modifier.min_chaos || level > modifier.max_chaos)
			qdel(modifier)
			continue
		pool[modifier] = modifier.weight

	while(budget > 0 && length(pool))
		var/datum/round_modifier/modifier = pickweight(pool)
		pool -= modifier
		if(modifier.cost > budget)
			qdel(modifier)
			continue
		var/blocked = FALSE
		for(var/datum/round_modifier/other in active_modifiers)
			if((other.type in modifier.incompatible) || (modifier.type in other.incompatible))
				blocked = TRUE
				break
		if(blocked)
			qdel(modifier)
			continue
		budget -= modifier.cost
		active_modifiers += modifier

	// Chaos rounds always have bandits: if none rolled, the smallest band this chaos level allows is added on top of the budget.
	// Adventure (level 0) is skipped, as its vote promises no villains.
	var/static/list/bandit_modifiers = list(/datum/round_modifier/low_bandits, /datum/round_modifier/medium_bandits, /datum/round_modifier/high_bandits)
	var/has_bandits = FALSE
	for(var/datum/round_modifier/M in active_modifiers)
		if(M.type in bandit_modifiers)
			has_bandits = TRUE
			break
	if(!has_bandits && level > 0)
		if(level >= 3)
			active_modifiers += new /datum/round_modifier/medium_bandits
		else
			active_modifiers += new /datum/round_modifier/low_bandits

/// Apply the already-selected modifiers. Policies own selection; this is the small shared integration point.
/datum/controller/subsystem/gamemode/proc/apply_round_modifiers()
	var/list/slots = list()
	var/datum/forecast/forecast = SSParticleWeather?.selected_forecast

	for(var/datum/round_modifier/modifier in active_modifiers)
		for(var/job_title in modifier.job_slots)
			slots[job_title] += modifier.job_slots[job_title]
		for(var/event_type in modifier.villain_events)
			var/datum/round_event_control/event = locate(event_type) in control
			if(event)
				rolled_villain_events |= event
		if(forecast && length(modifier.weather_weights))
			for(var/list/weather_list in list(forecast.day_weather, forecast.dawn_weather, forecast.dusk_weather, forecast.night_weather))
				for(var/weather_type in modifier.weather_weights)
					if(weather_type in weather_list)
						weather_list[weather_type] = round(weather_list[weather_type] * modifier.weather_weights[weather_type])

	for(var/job_title in slots)
		var/datum/job/job = SSjob.GetJob(job_title)
		if(!job)
			continue
		job.total_positions += slots[job_title]
		job.spawn_positions += slots[job_title]

	// Ratwood's greater-villain roll is secret. It remains visible to admins and in
	// the opt-in Villain panel, but must not be broadcast to every player.
	if(round_modifier_policy_name == "ratwood")
		return

	announce_round_modifiers()

/// Players hear only what each modifier lets them: vague text for queueable antags, nothing for hidden ones. Admins get the full list.
/datum/controller/subsystem/gamemode/proc/announce_round_modifiers()
	var/list/public_lines = list()
	var/list/admin_lines = list()
	var/list/log_names = list()
	for(var/datum/round_modifier/M in active_modifiers)
		admin_lines += "<b>[M.name]</b>[M.hidden ? " (hidden)" : ""] - [M.desc]"
		log_names += "[M.name][M.hidden ? " (hidden)" : ""]"
		if(M.hidden)
			continue
		public_lines |= M.public_text || "<b>[M.name]</b> - [M.desc]" // |= so two tiers of one antag would still read as one line

	if(length(public_lines))
		to_chat(world, span_boldnotice("Modifiers:"))
		for(var/line in public_lines)
			to_chat(world, span_notice(line))
	else
		to_chat(world, span_notice("<b>Nothing.</b>"))

	log_game("ROUND MODIFIERS: chaos level [level]: [length(log_names) ? log_names.Join(", ") : "none"]")
	if(length(admin_lines))
		message_admins("Round modifiers: [admin_lines.Join("; ")]")
