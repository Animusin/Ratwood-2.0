/datum/round_event_control/antagonist/solo/zizo_cult
	name = "Zizo Cult"
	tags = list(
		TAG_COMBAT,
		TAG_VILLIAN,
		TAG_MAGIC
	)
	roundstart = FALSE
	round_modifier_only = TRUE
	antag_flag = ROLE_ZIZOIDCULTIST
	shared_occurence_type = SHARED_HIGH_THREAT

	base_antags = 4
	maximum_antags = 4

	earliest_start = 0 SECONDS

	weight = 0

	restricted_roles = list(
		"Grand Duke",
		"Grand Duchess",
		"Consort",
		"Prince",
		"Princess",
		"Hand",
		"Captain",
		"Bishop",
		"Acolyte",
		"Martyr",
		"Templar",
		"Inquisitor",
		"Orthodoxist",
		"Absolver",
		"Court Magician",
		"Wretch",
		"Bandit",
		"Knight",
		"Knight Captain",
		"Man at Arms",
		"Sergeant",
		"City Guard",
		"Rookie",
		"Watch Captain",
		"Vanguard",
		"Warden",
		"Master Warden",
	)

	typepath = /datum/round_event/antagonist/solo/zizo_cult
	antag_datum = /datum/antagonist/zizocultist

/datum/round_event/antagonist/solo/zizo_cult/add_datum_to_mind(datum/mind/antag_mind)
	antag_mind.add_antag_datum(/datum/antagonist/zizocultist/roundstart)

/datum/round_event_control/antagonist/solo/zizo_cult/ratwood
	name = "Ratwood: Zizo Cult"
	round_modifier_label = "Zizo Cult"
	roundstart = TRUE
	can_run_post_roundstart = FALSE
	max_occurrences = 1
	base_antags = 2
	typepath = /datum/round_event/antagonist/solo/zizo_cult/ratwood

/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/canSpawnEvent(players_amt, gamemode, fake_check)
	if(!..())
		return FALSE
	return get_antag_amount() >= base_antags

/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/get_candidates()
	var/list/candidates = ..()
	. = list()
	for(var/mob/candidate as anything in candidates)
		if(candidate.mind.unconvertable || candidate == SSticker.rulermob || (isliving(candidate) && candidate.stat == DEAD))
			continue
		. += candidate

/datum/round_event/antagonist/solo/zizo_cult/ratwood/setup()
	// Select the whole group in start(), after jobs are assigned and connected players are known.
	setup = TRUE

/datum/round_event/antagonist/solo/zizo_cult/ratwood/start()
	var/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/cult = control
	var/list/candidates = cult.get_candidates()
	var/planned_count = cult.get_antag_amount()
	var/starting_count = min(planned_count, length(candidates))
	if(starting_count < cult.base_antags)
		SSgamemode.complete_planned_villain_event(cult)
		message_admins("Zizo Cult cancelled because it needs at least [cult.base_antags] roundstart cultists.")
		return
	if(starting_count < planned_count)
		SSgamemode.reduce_planned_villain_event(cult, starting_count)
	for(var/participant in 1 to starting_count)
		var/mob/candidate = pick_n_take(candidates)
		setup_minds += candidate.mind
	return ..()
