/datum/wound/punctured_lung
	name = "punctured lung"
	check_name = span_danger("<B>PUNCTURED LUNG</B>")
	severity = WOUND_SEVERITY_CRITICAL
	crit_message = list(
		"Air hisses from a puncture in %VICTIM's chest!",
		"%VICTIM gasps as %P_THEIR lung collapses!",
		"%VICTIM coughs blood as steel pierces %P_THEIR chest!",
	)
	sound_effect = 'sound/combat/crit2.ogg'
	whp = 80
	sewn_whp = 30
	bleed_rate = 5
	sewn_bleed_rate = 0.2
	clotting_rate = 0.02
	clotting_threshold = 1.5
	sewn_clotting_threshold = 0
	woundpain = 45
	sewn_woundpain = 15
	mob_overlay = "cut"
	sewn_overlay = "cut"
	can_sew = TRUE
	can_cauterize = TRUE
	critical = TRUE
	sleep_healing = 0.5
	werewolf_infection_probability = 50

/datum/wound/punctured_lung/can_apply_to_bodypart(obj/item/bodypart/affected)
	. = ..()
	if(!.)
		return FALSE
	if(affected.body_zone != BODY_ZONE_CHEST)
		return FALSE
	if(!affected.is_organic_limb() || affected.skeletonized || isooze(affected.owner))
		return FALSE
	if(HAS_TRAIT(affected.owner, TRAIT_NOBREATH))
		return FALSE
	if(isnull(affected.owner.getorganslot(ORGAN_SLOT_LUNGS)))
		return FALSE
	return TRUE

/datum/wound/punctured_lung/can_stack_with(datum/wound/other)
	if(istype(other, /datum/wound/punctured_lung))
		return FALSE
	return TRUE

/datum/wound/punctured_lung/on_mob_gain(mob/living/affected)
	. = ..()
	if(!affected)
		return
	ADD_TRAIT(affected, TRAIT_PUNCTURED_LUNG, "[type]")
	affected.emote("breathgasp", forced = TRUE)
	affected.adjustOxyLoss(15)
	if(iscarbon(affected))
		var/mob/living/carbon/carbon_affected = affected
		carbon_affected.vomit(blood = TRUE)
	to_chat(affected, span_userdanger("A sharp agony stabs through my chest—I can barely draw breath!"))

/datum/wound/punctured_lung/on_mob_loss(mob/living/affected)
	. = ..()
	if(affected)
		REMOVE_TRAIT(affected, TRAIT_PUNCTURED_LUNG, "[type]")

/datum/wound/punctured_lung/sew_wound()
	. = ..()
	if(.)
		sew_progress = max(sew_progress, sew_threshold)
		if(owner)
			REMOVE_TRAIT(owner, TRAIT_PUNCTURED_LUNG, "[type]")
			if(!owner.stat)
				to_chat(owner, span_notice("The hissing in my chest subsides as the lung puncture is sealed."))

/datum/wound/punctured_lung/on_life()
	. = ..()
	if(QDELETED(src) || !owner || owner.stat == DEAD)
		return
	if(!is_sewn() && !HAS_TRAIT(owner, TRAIT_NOBREATH))
		owner.adjustOxyLoss(2.5)
		if(!owner.stat && prob(8))
			owner.emote("breathgasp")

/datum/wound/concussion
	name = "concussion"
	check_name = span_warning("<B>CONCUSSION</B>")
	severity = WOUND_SEVERITY_MODERATE
	crit_message = list(
		"%VICTIM reels from a ringing blow to the head!",
		"%VICTIM's eyes glaze over from the impact!",
		"%VICTIM staggers, badly concussed!",
	)
	sound_effect = 'sound/combat/hits/blunt/daze_hit.ogg'
	whp = 50
	bleed_rate = 0
	clotting_rate = 0
	clotting_threshold = 0
	bypass_bloody_wound_check = TRUE
	woundpain = 25
	mob_overlay = ""
	sewn_overlay = ""
	can_sew = FALSE
	can_cauterize = FALSE
	disabling = FALSE
	critical = TRUE
	mortal = FALSE
	sleep_healing = 1.5
	passive_healing = 0.4
	werewolf_infection_probability = 0

/datum/wound/concussion/can_apply_to_bodypart(obj/item/bodypart/affected)
	. = ..()
	if(!.)
		return FALSE
	if(affected.body_zone != BODY_ZONE_HEAD)
		return FALSE
	if(!affected.is_organic_limb() || affected.skeletonized || isooze(affected.owner))
		return FALSE
	if(isnull(affected.owner.getorganslot(ORGAN_SLOT_BRAIN)))
		return FALSE
	return TRUE

/datum/wound/concussion/can_stack_with(datum/wound/other)
	if(istype(other, /datum/wound/concussion))
		return FALSE
	return TRUE

/datum/wound/concussion/on_mob_gain(mob/living/affected)
	. = ..()
	if(!affected)
		return
	ADD_TRAIT(affected, TRAIT_CONCUSSED, "[type]")
	affected.Dizzy(20)
	affected.confused = max(affected.confused, 12)
	affected.blur_eyes(8)
	affected.stamina_add(15)
	shake_camera(affected, 3, 2)
	to_chat(affected, span_userdanger("My head rings violently and the room swims!"))

/datum/wound/concussion/on_mob_loss(mob/living/affected)
	. = ..()
	if(affected)
		REMOVE_TRAIT(affected, TRAIT_CONCUSSED, "[type]")

/datum/wound/concussion/on_life()
	. = ..()
	if(QDELETED(src) || !owner || owner.stat != CONSCIOUS)
		return
	if(prob(8))
		owner.Dizzy(8)
		owner.blur_eyes(3)

/datum/wound/winded
	name = "knocked breath"
	check_name = span_info("WINDED")
	severity = WOUND_SEVERITY_LIGHT
	crit_message = list(
		"The wind is knocked straight out of %VICTIM!",
		"%VICTIM doubles over, gasping for air!",
		"A heavy blow knocks the breath from %VICTIM's lungs!",
	)
	sound_effect = "genblunt"
	whp = 20
	bleed_rate = 0
	clotting_rate = 0
	clotting_threshold = 0
	bypass_bloody_wound_check = TRUE
	woundpain = 10
	mob_overlay = ""
	sewn_overlay = ""
	can_sew = FALSE
	can_cauterize = FALSE
	disabling = FALSE
	critical = FALSE
	sleep_healing = 2
	passive_healing = 2
	werewolf_infection_probability = 0
	var/expire_timer_id = null
	var/duration = WINDED_WOUND_DURATION

/datum/wound/winded/Destroy(force)
	if(expire_timer_id)
		deltimer(expire_timer_id)
		expire_timer_id = null
	return ..()

/datum/wound/winded/can_apply_to_bodypart(obj/item/bodypart/affected)
	. = ..()
	if(!.)
		return FALSE
	if(affected.body_zone != BODY_ZONE_CHEST)
		return FALSE
	if(!affected.is_organic_limb() || affected.skeletonized || isooze(affected.owner))
		return FALSE
	if(HAS_TRAIT(affected.owner, TRAIT_NOBREATH))
		return FALSE
	return TRUE

/datum/wound/winded/can_stack_with(datum/wound/other)
	if(istype(other, /datum/wound/winded))
		return FALSE
	return TRUE

/datum/wound/winded/on_mob_gain(mob/living/affected)
	. = ..()
	if(!affected)
		return
	ADD_TRAIT(affected, TRAIT_WINDED, "[type]")
	affected.stamina_add(25)
	affected.adjustOxyLoss(8)
	affected.emote("breathgasp", forced = TRUE)
	if(affected.m_intent == MOVE_INTENT_RUN)
		affected.toggle_rogmove_intent(MOVE_INTENT_WALK, TRUE)
	affected.add_movespeed_modifier(MOVESPEED_ID_WINDED, multiplicative_slowdown = 0.75)
	to_chat(affected, span_warning("The air is driven from my lungs—I'm winded!"))
	if(!expire_timer_id)
		expire_timer_id = addtimer(CALLBACK(src, PROC_REF(expire_winded)), duration, TIMER_STOPPABLE)

/datum/wound/winded/on_mob_loss(mob/living/affected)
	if(expire_timer_id)
		deltimer(expire_timer_id)
		expire_timer_id = null
	if(affected)
		REMOVE_TRAIT(affected, TRAIT_WINDED, "[type]")
		affected.remove_movespeed_modifier(MOVESPEED_ID_WINDED)
	return ..()

/datum/wound/winded/proc/expire_winded()
	expire_timer_id = null
	if(QDELETED(src))
		return
	if(owner && !owner.stat)
		to_chat(owner, span_notice("I finally catch my breath."))
	if(bodypart_owner)
		bodypart_owner.remove_wound(src)
	else if(owner)
		owner.simple_remove_wound(src)
	else
		qdel(src)
