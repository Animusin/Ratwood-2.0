/datum/unit_test/ratwood_zizo_cult
	var/list/old_controls
	var/list/old_counts
	var/list/old_weights
	var/old_reserved_weight
	var/old_allocation_complete

/datum/unit_test/ratwood_zizo_cult/New()
	. = ..()
	old_controls = SSgamemode.control
	old_counts = SSgamemode.planned_villain_counts
	old_weights = SSgamemode.planned_villain_weights
	old_reserved_weight = SSgamemode.roundstart_reserved_antag_weight
	old_allocation_complete = SSgamemode.roundstart_antag_allocation_complete
	SSgamemode.planned_villain_counts = list()
	SSgamemode.planned_villain_weights = list()
	SSgamemode.roundstart_reserved_antag_weight = 0

/datum/unit_test/ratwood_zizo_cult/Destroy()
	SSgamemode.control = old_controls
	SSgamemode.planned_villain_counts = old_counts
	SSgamemode.planned_villain_weights = old_weights
	SSgamemode.roundstart_reserved_antag_weight = old_reserved_weight
	SSgamemode.roundstart_antag_allocation_complete = old_allocation_complete
	return ..()

/datum/unit_test/ratwood_zizo_cult/Run()
	var/datum/round_modifier_policy/ratwood/policy = new
	allocated += policy
	var/list/high_pool = policy.get_major_modifier_pool("High Chaos")
	var/list/low_pool = policy.get_major_modifier_pool("Low Chaos")
	allocated += high_pool + low_pool
	var/datum/round_modifier/ratwood/major/zizo_cult/modifier = locate(/datum/round_modifier/ratwood/major/zizo_cult) in high_pool
	TEST_ASSERT(modifier, "Zizo Cult must be selectable in High Chaos.")
	TEST_ASSERT(!(locate(/datum/round_modifier/ratwood/major/zizo_cult) in low_pool), "Zizo Cult must stay out of Low Chaos.")
	TEST_ASSERT_EQUAL(modifier.minimum_players, 40, "Zizo Cult must require forty players online.")
	TEST_ASSERT_EQUAL(modifier.minimum_cost, 4, "Zizo Cult must need four points before entering the draw.")
	TEST_ASSERT(initial(/datum/round_event_control/antagonist/solo/zizo_cult::round_modifier_only), "The upstream event must stay out of the automatic storyteller pool.")
	TEST_ASSERT(initial(/datum/round_event_control/antagonist/solo/zizo_cult/ratwood::round_modifier_only), "The Ratwood event must stay out of the automatic storyteller pool.")

	var/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/unit_test/cult = new
	allocated += cult
	SSgamemode.control = list(cult)
	modifier.villain_event_type = cult.type
	for(var/participant in 1 to 3)
		var/mob/living/carbon/human/candidate = allocate(/mob/living/carbon/human/consistent)
		candidate.mind_initialize()
		cult.candidates += candidate
	TEST_ASSERT(!modifier.has_roundstart_candidates(SSgamemode), "Three volunteers must not put the cult in the draw.")
	var/mob/living/carbon/human/fourth_candidate = allocate(/mob/living/carbon/human/consistent)
	fourth_candidate.mind_initialize()
	cult.candidates += fourth_candidate
	TEST_ASSERT(modifier.has_roundstart_candidates(SSgamemode), "Four volunteers must make the mode eligible.")
	modifier.prepared_event = cult
	TEST_ASSERT(modifier.plan_for_budget(7, 40), "A budget of seven must fit the cult.")
	TEST_ASSERT_EQUAL(modifier.planned_antag_count, 4, "Select exactly four candidates.")
	TEST_ASSERT_EQUAL(modifier.cost, 4, "Reserve one point per candidate.")

	modifier.reserve(SSgamemode)
	cult.candidates -= fourth_candidate
	var/datum/round_event/antagonist/solo/zizo_cult/ratwood/unit_test/cancelled = new(FALSE, cult)
	allocated += cancelled
	cancelled.try_start()
	cancelled.kill()
	TEST_ASSERT_EQUAL(length(cancelled.selected), 0, "A missing fourth candidate must cancel the whole cult.")
	TEST_ASSERT_EQUAL(SSgamemode.roundstart_reserved_antag_weight, 0, "Cancellation must release the entire reservation.")
	TEST_ASSERT_NULL(SSgamemode.get_planned_villain_count(cult), "Cancellation must clear the plan.")
	TEST_ASSERT_NULL(SSgamemode.latejoin_antags[cult], "Cancellation must not leave replacement slots.")

	cult.candidates += fourth_candidate
	modifier.reserve(SSgamemode)
	var/datum/round_event/antagonist/solo/zizo_cult/ratwood/unit_test/started = new(FALSE, cult)
	allocated += started
	started.try_start()
	started.kill()
	TEST_ASSERT_EQUAL(length(started.selected), 4, "All four participants must receive the role.")
	TEST_ASSERT_EQUAL(SSgamemode.roundstart_reserved_antag_weight, 0, "Assigning the cult must consume its reservation.")
	TEST_ASSERT_NULL(SSgamemode.get_planned_villain_count(cult), "Assigning the cult must clear the plan.")

/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/unit_test
	var/list/candidates = list()

/datum/round_event_control/antagonist/solo/zizo_cult/ratwood/unit_test/get_candidates()
	return candidates.Copy()

/datum/round_event/antagonist/solo/zizo_cult/ratwood/unit_test
	var/list/selected = list()

/datum/round_event/antagonist/solo/zizo_cult/ratwood/unit_test/add_datum_to_mind(datum/mind/antag_mind)
	selected += antag_mind
