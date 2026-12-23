#define RATWOOD_CHAOS_ZERO "Zero Chaos"
#define RATWOOD_CHAOS_LOW "Low Chaos"
#define RATWOOD_CHAOS_MEDIUM "Medium Chaos"
#define RATWOOD_CHAOS_HIGH "High Chaos"
#define RATWOOD_LOW_DIVISOR 15
#define RATWOOD_MEDIUM_DIVISOR 12
#define RATWOOD_HIGH_DIVISOR 7
#define RATWOOD_LOW_CAP_FLAT 1

/datum/round_modifier_policy
	var/id = "upstream"

/datum/round_modifier_policy/proc/handle_vote(datum/controller/subsystem/gamemode/mode, winner)
	return

/datum/round_modifier_policy/proc/select_modifiers(datum/controller/subsystem/gamemode/mode)
	return

/datum/round_modifier_policy/upstream/handle_vote(datum/controller/subsystem/gamemode/mode, winner)
	mode.chaos_mode_name = (winner in list(RATWOOD_CHAOS_ZERO, RATWOOD_CHAOS_MEDIUM, RATWOOD_CHAOS_HIGH)) ? winner : RATWOOD_CHAOS_LOW
	mode.antagonists_disabled = mode.chaos_mode_name == RATWOOD_CHAOS_ZERO
	mode.level = mode.antagonists_disabled ? 0 : (mode.chaos_mode_name == RATWOOD_CHAOS_HIGH ? 3 : (mode.chaos_mode_name == RATWOOD_CHAOS_MEDIUM ? 2 : 1))
	mode.chaos_divisor = ANTAG_CAP_DENOMINATOR
	mode.roundstart_antag_allocation_complete = TRUE

/datum/round_modifier_policy/upstream/select_modifiers(datum/controller/subsystem/gamemode/mode)
	mode.roll_upstream_round_modifiers()

/datum/round_modifier_policy/ratwood
	id = "ratwood"

/datum/round_modifier_policy/ratwood/handle_vote(datum/controller/subsystem/gamemode/mode, winner)
	mode.chaos_mode_name = (winner in list(RATWOOD_CHAOS_ZERO, RATWOOD_CHAOS_MEDIUM, RATWOOD_CHAOS_HIGH)) ? winner : RATWOOD_CHAOS_LOW
	mode.antagonists_disabled = mode.chaos_mode_name == RATWOOD_CHAOS_ZERO
	mode.level = mode.antagonists_disabled ? 0 : (mode.chaos_mode_name == RATWOOD_CHAOS_HIGH ? 3 : (mode.chaos_mode_name == RATWOOD_CHAOS_MEDIUM ? 2 : 1))
	mode.chaos_divisor = mode.antagonists_disabled ? 0 : (mode.chaos_mode_name == RATWOOD_CHAOS_HIGH ? RATWOOD_HIGH_DIVISOR : (mode.chaos_mode_name == RATWOOD_CHAOS_MEDIUM ? RATWOOD_MEDIUM_DIVISOR : RATWOOD_LOW_DIVISOR))
	// Snapshot all connected players. The live cap switches back to the same online-player
	// formula after roundstart allocation finishes.
	mode.roundstart_population_snapshot = length(GLOB.clients)
	mode.roundstart_cap_snapshot = calculate_ratwood_antag_cap(mode.roundstart_population_snapshot, mode.chaos_divisor, mode.chaos_mode_name)
	mode.roundstart_antag_allocation_complete = FALSE
	mode.roundstart_reserved_antag_weight = 0
	mode.planned_villain_counts = list()
	mode.planned_villain_weights = list()

/datum/round_modifier_policy/ratwood/select_modifiers(datum/controller/subsystem/gamemode/mode)
	if(mode.roundstart_antag_allocation_complete)
		handle_vote(mode, RATWOOD_CHAOS_LOW)
	mode.budget = mode.get_remaining_antag_capacity()
	var/list/pool = get_major_modifier_pool(mode.chaos_mode_name)
	var/list/available_modes = list()
	for(var/datum/round_modifier/ratwood/major/modifier as anything in pool)
		if(modifier.minimum_cost > mode.budget || modifier.minimum_players > mode.roundstart_population_snapshot)
			continue
		if(modifier.has_roundstart_candidates(mode))
			available_modes += modifier

	if(length(available_modes))
		var/datum/round_modifier/ratwood/major/selected_mode = pick(available_modes)
		if(selected_mode.prepare(mode, mode.budget))
			mode.budget -= selected_mode.cost
			mode.active_modifiers += selected_mode
			selected_mode.reserve(mode)
		else
			qdel(selected_mode)

	for(var/datum/round_modifier/ratwood/unused_modifier as anything in pool)
		if(!(unused_modifier in mode.active_modifiers) && !QDELETED(unused_modifier))
			qdel(unused_modifier)

	roll_weather(mode)

/datum/round_modifier_policy/ratwood/proc/get_major_modifier_pool(chaos_mode)
	if(chaos_mode == RATWOOD_CHAOS_ZERO)
		return list()
	var/list/pool = list(
		new /datum/round_modifier/ratwood/major/bandits,
		new /datum/round_modifier/ratwood/major/masquerade,
		new /datum/round_modifier/ratwood/major/rebellion,
		new /datum/round_modifier/ratwood/major/dreamwalker,
		new /datum/round_modifier/ratwood/major/assassins,
	)
	if(chaos_mode == RATWOOD_CHAOS_HIGH)
		pool += list(
			new /datum/round_modifier/ratwood/major/vampire_lord,
			new /datum/round_modifier/ratwood/major/werewolf,
			new /datum/round_modifier/ratwood/major/zizo_cult,
		)
	return pool

/datum/round_modifier_policy/ratwood/proc/roll_weather(datum/controller/subsystem/gamemode/mode)
	var/list/weather_pool = list("None" = 10, /datum/round_modifier/ratwood/weather/clear = 10, /datum/round_modifier/ratwood/weather/fog = 10)
	if(mode.chaos_mode_name == RATWOOD_CHAOS_HIGH)
		weather_pool[/datum/round_modifier/ratwood/weather/stormy] = 8
	var/weather_type = pickweight(weather_pool)
	if(ispath(weather_type))
		mode.active_modifiers += new weather_type

/proc/get_ratwood_antag_cap_flat(chaos_mode)
	return chaos_mode == RATWOOD_CHAOS_LOW ? RATWOOD_LOW_CAP_FLAT : ANTAG_CAP_FLAT

/// Use the same population formula at roundstart and when updating the live cap.
/proc/calculate_ratwood_antag_cap(online_players, divisor, chaos_mode)
	if(divisor <= 0)
		return 0
	return FLOOR(max(online_players, 0) / divisor, 1) + get_ratwood_antag_cap_flat(chaos_mode)

/proc/calculate_antag_cap_from_population(cap_population, divisor)
	return FLOOR(max(cap_population, 0) / divisor, 1) + ANTAG_CAP_FLAT

/datum/round_modifier/ratwood
	min_chaos = 99 // Never enter the upstream subtype picker.
	var/minimum_cost = 1
	var/minimum_players = 0
	var/planned_antag_count = 0
	var/planned_antag_weight = 0
	var/villain_event_type

/datum/round_modifier/ratwood/proc/prepare(datum/controller/subsystem/gamemode/mode, remaining_budget)
	return cost <= remaining_budget

/datum/round_modifier/ratwood/proc/reserve(datum/controller/subsystem/gamemode/mode)
	if(!villain_event_type || !planned_antag_count)
		return
	var/datum/round_event_control/event = locate(villain_event_type) in mode.control
	if(!event)
		return
	mode.planned_villain_counts[event] = planned_antag_count
	mode.planned_villain_weights[event] = planned_antag_weight
	mode.roundstart_reserved_antag_weight += planned_antag_weight

/datum/round_modifier/ratwood/major
	var/datum/round_event_control/antagonist/solo/prepared_event

/datum/round_modifier/ratwood/major/proc/has_roundstart_candidates(datum/controller/subsystem/gamemode/mode)
	return TRUE

/datum/round_modifier/ratwood/major/prepare(datum/controller/subsystem/gamemode/mode, remaining_budget)
	prepared_event = locate(villain_event_type) in mode.control
	if(!prepared_event)
		return FALSE
	return plan_for_budget(remaining_budget, mode.roundstart_population_snapshot)

/// Plan no more than the event's population-derived amount while respecting the cap.
/// Modes returning a null planning limit may keep adding participants while they fit.
/datum/round_modifier/ratwood/major/proc/plan_for_budget(remaining_budget, online_players)
	planned_antag_count = 0
	planned_antag_weight = 0
	var/planning_limit = get_planning_limit(online_players)
	while(isnull(planning_limit) || planned_antag_count < planning_limit)
		var/next_weight = max(prepared_event.get_antag_cap_weight(planned_antag_count + 1), 0)
		if(!next_weight)
			break
		if(planned_antag_weight + next_weight > remaining_budget)
			break
		planned_antag_weight += next_weight
		planned_antag_count++
	if(!planned_antag_count)
		return FALSE
	cost = planned_antag_weight
	villain_events = list(villain_event_type)
	desc = "[planned_antag_count] planned participant[planned_antag_count == 1 ? "" : "s"], reserving [planned_antag_weight] antagonist capacity."
	return TRUE

/datum/round_modifier/ratwood/major/proc/get_planning_limit(online_players)
	return prepared_event.get_desired_antag_amount(online_players)

/datum/round_modifier/ratwood/major/bandits
	name = "Bandits"
	minimum_cost = 2
	villain_event_type = /datum/round_event_control/antagonist/solo/ratwood_bandits

/datum/round_modifier/ratwood/major/bandits/prepare(datum/controller/subsystem/gamemode/mode, remaining_budget)
	if(remaining_budget < minimum_cost)
		return FALSE
	villain_events = list(villain_event_type)
	return TRUE

/datum/round_modifier/ratwood/major/masquerade
	name = "Masquerade"
	minimum_cost = 2
	villain_event_type = /datum/round_event_control/antagonist/solo/masquerade/ratwood

/datum/round_modifier/ratwood/major/masquerade/get_planning_limit(online_players)
	return null

/datum/round_modifier/ratwood/major/rebellion
	name = "Rebellion"
	minimum_cost = 2
	villain_event_type = /datum/round_event_control/antagonist/solo/rebel/ratwood

/datum/round_modifier/ratwood/major/dreamwalker
	name = "Dreamwalker"
	minimum_cost = 2
	minimum_players = 40
	villain_event_type = /datum/round_event_control/antagonist/solo/dreamwalker/ratwood

/datum/round_modifier/ratwood/major/assassins
	name = "Assassins"
	desc = "Two Assassin slots are open in Villains."
	cost = 2
	minimum_cost = 2
	job_slots = list("Assassin" = 2)

/datum/round_modifier/ratwood/major/assassins/prepare(datum/controller/subsystem/gamemode/mode, remaining_budget)
	// Job assignment counts these slots. An event reserve would count them twice.
	return cost <= remaining_budget

/datum/round_modifier/ratwood/major/vampire_lord
	name = "Vampire Lord"
	minimum_cost = 3
	villain_event_type = /datum/round_event_control/antagonist/solo/vampires/ratwood

/datum/round_modifier/ratwood/major/vampire_lord/get_planning_limit(online_players)
	return null

/datum/round_modifier/ratwood/major/werewolf
	name = "Werewolf"
	minimum_cost = 2
	minimum_players = 25
	villain_event_type = /datum/round_event_control/antagonist/solo/werewolf/ratwood

/datum/round_modifier/ratwood/major/zizo_cult
	name = "Zizo Cult"
	minimum_cost = 2
	minimum_players = 40
	villain_event_type = /datum/round_event_control/antagonist/solo/zizo_cult/ratwood

/datum/round_modifier/ratwood/major/zizo_cult/has_roundstart_candidates(datum/controller/subsystem/gamemode/mode)
	var/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/cult = locate(villain_event_type) in mode.control
	return cult && length(cult.get_candidates()) >= cult.base_antags

/datum/round_modifier/ratwood/major/zizo_cult/get_planning_limit(online_players)
	return min(..(), length(prepared_event.get_candidates()))

/datum/round_modifier/ratwood/major/lich
	name = "Lich"
	minimum_cost = 3
	villain_event_type = /datum/round_event_control/antagonist/solo/lich/ratwood

/datum/round_event_control/antagonist/solo/ratwood_bandits
	name = "Ratwood: Bandits"
	round_modifier_label = "Bandits"
	round_modifier_only = TRUE
	roundstart = TRUE
	earliest_start = 0 SECONDS
	max_occurrences = 0
	antag_flag = ROLE_BANDIT
	typepath = /datum/round_event/antagonist/ratwood_bandits

// These event controls inherit upstream candidate and spawn behavior.
/datum/round_event_control/antagonist/solo/masquerade/ratwood
	name = "Ratwood: Masquerade"
	round_modifier_label = "Masquerade"
	round_modifier_only = TRUE
	max_occurrences = 1
	antag_datum = /datum/antagonist/vampire/ratwood

/datum/round_event_control/antagonist/solo/rebel/ratwood
	name = "Ratwood: Rebellion"
	round_modifier_label = "Rebellion"
	round_modifier_only = TRUE
	antag_cap_weight = 2
	antag_datum = /datum/antagonist/prebel/head/ratwood

/datum/round_event_control/antagonist/solo/dreamwalker/ratwood
	name = "Ratwood: Dreamwalker"
	round_modifier_label = "Dreamwalker"
	round_modifier_only = TRUE
	roundstart = TRUE
	max_occurrences = 1
	antag_cap_weight = 2
	antag_datum = /datum/antagonist/dreamwalker/ratwood

/datum/round_event_control/antagonist/solo/vampires/ratwood
	name = "Ratwood: Vampire Lord"
	round_modifier_label = "Vampire Lord"
	round_modifier_only = TRUE
	antag_datum = /datum/antagonist/vampire/ratwood
	leader_antag_datum = /datum/antagonist/vampire/lord/ratwood

/datum/round_event_control/antagonist/solo/werewolf/ratwood
	name = "Ratwood: Werewolf"
	round_modifier_label = "Werewolf"
	round_modifier_only = TRUE
	weight = 10
	max_occurrences = 1
	antag_cap_weight = 2
	antag_datum = /datum/antagonist/werewolf/ratwood

/datum/round_event_control/antagonist/solo/lich/ratwood
	name = "Ratwood: Lich"
	round_modifier_label = "Lich"
	round_modifier_only = TRUE
	max_occurrences = 1
	antag_cap_weight = 3
	antag_datum = /datum/antagonist/lich/ratwood

// Actual cap weights mirror the costs reserved above.
/datum/antagonist/vampire/ratwood

/datum/antagonist/vampire/ratwood/get_antag_cap_weight()
	return 2

/datum/antagonist/vampire/lord/ratwood

/datum/antagonist/vampire/lord/ratwood/get_antag_cap_weight()
	return 3

/datum/antagonist/assassin/ratwood
	antag_flags = NONE

/datum/antagonist/assassin/ratwood/get_antag_cap_weight()
	return 1

/datum/antagonist/prebel/head/ratwood/get_antag_cap_weight()
	return 2

/datum/antagonist/dreamwalker/ratwood/get_antag_cap_weight()
	return 2

/datum/antagonist/werewolf/ratwood/get_antag_cap_weight()
	return 2

/datum/antagonist/lich/ratwood/get_antag_cap_weight()
	return 3

// Weather wrappers intentionally inherit upstream behavior instead of duplicating it.
/datum/round_modifier/ratwood/weather/clear
	parent_type = /datum/round_modifier/clear
	min_chaos = 99

/datum/round_modifier/ratwood/weather/fog
	parent_type = /datum/round_modifier/fog
	min_chaos = 99

/datum/round_modifier/ratwood/weather/stormy
	parent_type = /datum/round_modifier/stormy
	min_chaos = 99

#undef RATWOOD_CHAOS_ZERO
#undef RATWOOD_CHAOS_LOW
#undef RATWOOD_CHAOS_MEDIUM
#undef RATWOOD_CHAOS_HIGH
#undef RATWOOD_LOW_DIVISOR
#undef RATWOOD_MEDIUM_DIVISOR
#undef RATWOOD_HIGH_DIVISOR
#undef RATWOOD_LOW_CAP_FLAT
