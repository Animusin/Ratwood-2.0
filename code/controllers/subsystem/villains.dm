/datum/controller/subsystem/gamemode
	var/list/rolled_villain_events = list()
	var/list/queued_villains = list()
	var/list/latejoin_antags = list()

/datum/controller/subsystem/gamemode/proc/count_queued_villains(job_title)
	. = 0
	for(var/ckey in queued_villains)
		if(queued_villains[ckey] == job_title)
			.++

/datum/controller/subsystem/gamemode/proc/get_queued_villain_weight()
	. = 0
	for(var/ckey in queued_villains)
		var/job_title = queued_villains[ckey]
		var/datum/job/job = SSjob.GetJob(job_title)
		if(!job || job.antag_cap_weight <= 0)
			continue
		. += job.antag_cap_weight

/datum/controller/subsystem/gamemode/proc/get_planned_villain_count(datum/round_event_control/event)
	if(!event || !(event in planned_villain_counts))
		return null
	return planned_villain_counts[event]

/datum/controller/subsystem/gamemode/proc/get_planned_villain_weight(datum/round_event_control/event)
	if(!event || !(event in planned_villain_weights))
		return null
	return planned_villain_weights[event]

/// Clip a plan to the candidates that actually exist and immediately release the unused reserve.
/datum/controller/subsystem/gamemode/proc/reduce_planned_villain_event(datum/round_event_control/antagonist/solo/event, new_count)
	if(!event || !(event in planned_villain_counts))
		return
	new_count = max(min(new_count, planned_villain_counts[event]), 0)
	var/new_weight = 0
	for(var/index in 1 to new_count)
		new_weight += event.get_antag_cap_weight(index)
	var/released_weight = max(planned_villain_weights[event] - new_weight, 0)
	planned_villain_counts[event] = new_count
	planned_villain_weights[event] = new_weight
	roundstart_reserved_antag_weight = max(roundstart_reserved_antag_weight - released_weight, 0)

/// Convert one participant's reservation immediately before their job or antagonist datum is assigned.
/// This keeps the reservation from blocking cap-aware assignment while preserving the combined total.
/datum/controller/subsystem/gamemode/proc/consume_planned_villain_reservation(datum/round_event_control/antagonist/solo/event, participant_index)
	if(!event || !(event in planned_villain_weights))
		return
	var/participant_weight = max(event.get_antag_cap_weight(participant_index), 0)
	var/consumed_weight = min(participant_weight, planned_villain_weights[event])
	planned_villain_weights[event] = max(planned_villain_weights[event] - consumed_weight, 0)
	roundstart_reserved_antag_weight = max(roundstart_reserved_antag_weight - consumed_weight, 0)

/// Release any unconsumed part of a start-event reservation after setup finishes.
/datum/controller/subsystem/gamemode/proc/complete_planned_villain_event(datum/round_event_control/event)
	if(!event || !(event in planned_villain_counts))
		return
	roundstart_reserved_antag_weight = max(roundstart_reserved_antag_weight - planned_villain_weights[event], 0)
	planned_villain_counts -= event
	planned_villain_weights -= event
	maybe_complete_roundstart_antag_allocation()

/datum/controller/subsystem/gamemode/proc/maybe_complete_roundstart_antag_allocation()
	if(round_modifier_policy_name != "ratwood" || roundstart_antag_allocation_complete)
		return
	if(length(planned_villain_counts) || length(queued_villains))
		return
	roundstart_reserved_antag_weight = 0
	roundstart_antag_allocation_complete = TRUE
	message_admins("Ratwood roundstart antagonist allocation completed; dynamic antagonist cap is now active.")

/// Safety valve for a cancelled or deleted event datum. No modifiers are rerolled.
/datum/controller/subsystem/gamemode/proc/finish_stale_roundstart_antag_reservations()
	if(roundstart_antag_allocation_complete)
		return
	if(length(planned_villain_counts))
		message_admins("Ratwood released stale roundstart antagonist reservations: [roundstart_reserved_antag_weight].")
	planned_villain_counts = list()
	planned_villain_weights = list()
	roundstart_reserved_antag_weight = 0
	maybe_complete_roundstart_antag_allocation()

/datum/controller/subsystem/gamemode/proc/open_villain_signups()
	if(current_storyteller)
		current_storyteller.guarantees_roundstart_roleset = FALSE
		current_storyteller.roundstart_prob = 0
	for(var/datum/round_event_control/event as anything in rolled_villain_events)
		var/event_result = TriggerEvent(event, TRUE)
		if(event_result != EVENT_READY)
			complete_planned_villain_event(event)
	rolled_villain_events = list()
	for(var/datum/round_modifier/M in active_modifiers)
		for(var/event_type in M.trigger_events)
			var/datum/round_event_control/event = locate(event_type) in control
			if(event)
				TriggerEvent(event, TRUE)
	for(var/mob/dead/new_player/player as anything in GLOB.new_player_list)
		var/job_title = queued_villains[player.ckey]
		if(!job_title || !player.client || player.spawning)
			continue
		to_chat(player, span_boldwarning("You have been chosen for villainy as a [job_title]!"))
		player.AttemptLateSpawn(job_title)
	queued_villains = list()
	maybe_complete_roundstart_antag_allocation()
	if(!roundstart_antag_allocation_complete)
		addtimer(CALLBACK(src, PROC_REF(finish_stale_roundstart_antag_reservations)), 2 MINUTES)

/mob/dead/new_player/proc/VillainChoices()
	var/list/dat = list()

	// Greater villains are hidden from players like their round modifiers; queueable (lesser) villains show their slots
	var/is_admin = !!client?.holder
	if(!SSgamemode.modifiers_rolled)
		dat += "Wait."
	else
		dat += "<b>Mode:</b> [SSgamemode.chaos_mode_name]<br>"
		if(!SSgamemode.roundstart_antag_allocation_complete)
			dat += "<b>Roundstart cap:</b> [SSgamemode.roundstart_cap_snapshot]; <b>greater reserve:</b> [SSgamemode.roundstart_reserved_antag_weight]<br><br>"
		else
			dat += "<b>Dynamic cap:</b> [SSgamemode.get_antag_count()] / [SSgamemode.get_antag_cap()]"
			dat += "<br><br>"
		dat += "<b>Greater Villains:</b><br>"
		if(!is_admin && SSgamemode.round_modifier_policy_name != "ratwood")
			dat += "<i>Greater villains may roll at roundstart from your antag preferences.</i><br>"
		else
			if(!length(SSgamemode.rolled_villain_events) && !length(SSgamemode.latejoin_antags))
				dat += "None.<br>"
			for(var/datum/round_event_control/antagonist/solo/event as anything in SSgamemode.latejoin_antags)
				dat += "<b>[event.name]</b> ([SSgamemode.latejoin_antags[event]] slots)<br>"
			for(var/datum/round_event_control/antagonist/event in SSgamemode.rolled_villain_events)
				var/slots = 1
				if(istype(event, /datum/round_event_control/antagonist/solo))
					var/datum/round_event_control/antagonist/solo/solo_event = event
					var/planned_slots = SSgamemode.get_planned_villain_count(solo_event)
					slots = isnull(planned_slots) ? solo_event.get_antag_amount() : planned_slots
				var/reserved_weight = SSgamemode.get_planned_villain_weight(event)
				var/event_label = event.round_modifier_label || event.name
				dat += "<b>[event_label]</b> ([slots] slots[isnull(reserved_weight) ? "" : ", [reserved_weight] reserved"])<br>"
			if(length(SSgamemode.rolled_villain_events))
				dat += "<i>These roll at roundstart from your antag preferences.</i><br>"

		dat += "<br><b>Lesser Villains:</b><br>"
		var/found = FALSE
		var/round_is_pregame = SSticker.current_state <= GAME_STATE_PREGAME
		var/remaining_antag_capacity = round_is_pregame ? null : SSgamemode.get_remaining_antag_capacity()
		for(var/job_title in GLOB.villain_positions)
			var/datum/job/J = SSjob.GetJob(job_title)
			var/effective_limit = J ? SSjob.get_latejoin_position_limit(J, remaining_antag_capacity) : 0
			if(!J || !J.total_positions)
				continue
			found = TRUE
			if(round_is_pregame)
				var/pref_label = "NEVER"
				var/pref_color = "red"
				var/next_level = 3
				switch(client.prefs.job_preferences[J.title])
					if(JP_HIGH)
						pref_label = "High"
						pref_color = "slateblue"
						next_level = 4
					if(JP_MEDIUM)
						pref_label = "Medium"
						pref_color = "green"
						next_level = 1
					if(JP_LOW)
						pref_label = "Low"
						pref_color = "orange"
						next_level = 2
				var/slot_text = J.spawn_positions < 0 ? "dynamic slots" : "[J.spawn_positions] slots"
				dat += "<a href='?src=[REF(J)];explainjob=1'><font>[J.title]</font></a>([slot_text]) - <a href='byond://?src=[REF(src)];villain_pref=[J.title];level=[next_level]'><font color=[pref_color]>[pref_label]</font></a><br>"
			else
				var/slot_display = "([J.current_positions]/[effective_limit])"
				var/slot_link = J.current_positions < effective_limit ? "<a href='byond://?src=[REF(src)];SelectedJob=[J.title]'>[slot_display]</a>" : "<font color='gray'>[slot_display] FULL</font>"
				dat += "<a href='?src=[REF(J)];explainjob=1'><font>[J.title]</font></a>[slot_link]<a href='?src=[REF(J)];jobsubclassinfo=1'><b><font color = '#6b6743'>(!)</font></b></a><br>"

		if(!found)
			dat += "No villain roles this round."

	var/datum/browser/popup = new(src, "villainchoices", "Villains", 340, 400)
	popup.add_stylesheet("playeroptions", 'html/browser/playeroptions.css')
	popup.set_content(jointext(dat, ""))
	popup.open(FALSE)
// this menu allows players 2 boost their stats to wretch tier (+12 weight) & choose between DE / Heavy Armor
GLOBAL_LIST_EMPTY(antag_setups)

/datum/antag_setup
	var/mob/living/carbon/human/user
	var/list/stats = list()
	var/list/defaults = list()
	var/chosen_trait
	var/budget = 20
	var/guide_link
	var/list/chosen_skills = list()
	var/static/list/stat_keys = list(STATKEY_STR, STATKEY_PER, STATKEY_INT, STATKEY_CON, STATKEY_WIL, STATKEY_SPD)
	var/static/list/skill_options = list(
		"Knives" = /datum/skill/combat/knives,
		"Swords" = /datum/skill/combat/swords,
		"Polearms" = /datum/skill/combat/polearms,
		"Maces" = /datum/skill/combat/maces,
		"Axes" = /datum/skill/combat/axes,
		"Whips & Flails" = /datum/skill/combat/whipsflails,
		"Bows" = /datum/skill/combat/bows,
		"Crossbows" = /datum/skill/combat/crossbows,
		"Slings" = /datum/skill/combat/slings,
		"Staves" = /datum/skill/combat/staves,
		"Shields" = /datum/skill/combat/shields,
		"Unarmed" = /datum/skill/combat/unarmed,
		"Wrestling" = /datum/skill/combat/wrestling,
		"Arcane" = /datum/skill/magic/arcane,
		"Miracles" = /datum/skill/magic/holy,
		"Lockpicking" = /datum/skill/misc/lockpicking,
		"Sneaking" = /datum/skill/misc/sneaking,
		"Climbing" = /datum/skill/misc/climbing,
	)

/datum/antag_setup/New(mob/living/carbon/human/H, points = 20, link)
	user = H
	budget = points
	guide_link = link
	var/waited = 0
	while(!H.advjob)
		sleep(1 SECONDS)
		waited += 1 SECONDS
		if(QDELETED(H) || waited > 120 SECONDS)
			qdel(src)
			return
	for(var/key in stat_keys)
		stats[key] = H.get_stat_level(key)
		for(var/datum/status_effect/S in H.status_effects)
			stats[key] -= S.effectedstats[key]
		defaults[key] = stats[key]
	GLOB.antag_setups += src
	open_menu()

/datum/antag_setup/proc/statweight(key)
	if(key == STATKEY_STR || key == STATKEY_SPD)
		return 2
	return 1

/datum/antag_setup/proc/statspent()
	. = 0
	for(var/key in stat_keys)
		. += (stats[key] - 10) * statweight(key)

/datum/antag_setup/proc/open_menu()
	var/contents = "Points remaining: [budget - statspent()]</center><BR>"
	contents += "--------------<BR>"
	for(var/key in stat_keys)
		contents += "<b>[capitalize(key)]</b> ([statweight(key)]x): [stats[key]] "
		contents += "<a href='?src=[REF(src)];raise=[key]'>\[+\]</a> "
		contents += "<a href='?src=[REF(src)];lower=[key]'>\[-\]</a><BR>"
	contents += "--------------<BR>"
	contents += "<b>Choose a trait:</b><BR>"
	contents += "<a href='?src=[REF(src)];trait=dodge'>Dodge Expert</a><BR>"
	contents += "<a href='?src=[REF(src)];trait=blood'>Bleed Resistance</a><BR>"
	contents += "Chosen: [chosen_trait]<BR>"
	contents += "--------------<BR>"
	contents += "<a href='?src=[REF(src)];skills=1'><b>Raise two skills to expert:</b></a><BR>"
	contents += "Chosen: [english_list(chosen_skills, "None")]<BR>"
	contents += "--------------<BR>"
	if(guide_link)
		contents += "<center><a href='?src=[REF(src)];guide=1'>Open Guide</a></center><BR>"
	contents += "<center><a href='?src=[REF(src)];confirm=1'>\[CONFIRM\]</a></center>"
	var/datum/browser/popup = new(user, "antagsetup", "Take Up Arms", 340, 460)
	popup.set_content(contents)
	popup.open(FALSE)

/datum/antag_setup/Topic(href, href_list)
	if(usr != user)
		return
	if(href_list["raise"])
		var/key = href_list["raise"]
		if(stats[key] < 20 && (budget - statspent()) >= statweight(key))
			stats[key] += 1
		open_menu()
	if(href_list["lower"])
		var/key = href_list["lower"]
		if(stats[key] > defaults[key])
			stats[key] -= 1
		open_menu()
	if(href_list["trait"])
		if(href_list["trait"] == "dodge")
			chosen_trait = TRAIT_DODGEEXPERT
		if(href_list["trait"] == "blood")
			chosen_trait = TRAIT_BLOOD_RESISTANCE
		open_menu()
	if(href_list["skills"])
		var/list/names = list()
		for(var/name in skill_options)
			names += name
		var/list/picked = tgui_input_checkboxes(user, "Choose two skills.", "Skills", names, 2, 2, default_checked = chosen_skills, strict_modern = TRUE)
		if(length(picked) == 2)
			chosen_skills = picked
		open_menu()
	if(href_list["guide"])
		user << link(guide_link)
	if(href_list["confirm"])
		if(!chosen_trait)
			to_chat(user, span_warning("Choose a trait."))
			return
		if(length(chosen_skills) < 2)
			to_chat(user, span_warning("Choose two skills."))
			return
		var/list/applied = list()
		for(var/key in stat_keys)
			var/diff = stats[key] - defaults[key]
			if(diff)
				user.change_stat(key, diff)
				applied[key] = diff
		ADD_TRAIT(user, chosen_trait, TRAIT_GENERIC)
		var/list/skills_applied = list()
		for(var/name in chosen_skills)
			var/skill = skill_options[name]
			var/before = user.get_skill_level(skill)
			user.adjust_skillrank_up_to(skill, SKILL_LEVEL_EXPERT)
			skills_applied[skill] = user.get_skill_level(skill) - before
		user.mind?.antag_setup_skills = skills_applied
		user.mind?.antag_setup_stats = applied
		user.mind?.antag_setup_trait = chosen_trait
		GLOB.antag_setups -= src
		user << browse(null, "window=antagsetup")
		qdel(src)
