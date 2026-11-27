/datum/wound/tendon
	name = "severed tendon"
	check_name = span_danger("<B>TENDON</B>")
	severity = WOUND_SEVERITY_SEVERE
	crit_message = list(
		"A tendon snaps in %VICTIM's %BODYPART!",
		"%VICTIM's %BODYPART tendon is severed!",
		"Sinew parts inside %VICTIM's %BODYPART!",
	)
	sound_effect = 'sound/combat/crit.ogg'
	whp = 60
	sewn_whp = 25
	bleed_rate = 1.5
	sewn_bleed_rate = 0.05
	clotting_rate = 0.05
	clotting_threshold = 0.25
	sewn_clotting_threshold = 0
	woundpain = 35
	sewn_woundpain = 12
	mob_overlay = "cut"
	sewn_overlay = "cut"
	can_sew = TRUE
	can_cauterize = TRUE
	disabling = FALSE
	critical = TRUE
	sleep_healing = 0.5
	qdel_on_droplimb = TRUE
	werewolf_infection_probability = 25
	var/applied_zone

/datum/wound/tendon/can_apply_to_bodypart(obj/item/bodypart/affected)
	. = ..()
	if(!.)
		return FALSE
	if(!affected.is_organic_limb() || affected.skeletonized || isooze(affected.owner))
		return FALSE
	if(!(affected.body_zone in list(BODY_ZONE_L_ARM, BODY_ZONE_R_ARM, BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)))
		return FALSE
	return TRUE

/datum/wound/tendon/can_stack_with(datum/wound/other)
	if(istype(other, /datum/wound/tendon))
		return FALSE
	return TRUE

/datum/wound/tendon/proc/clear_tendon_effects(mob/living/target, obj/item/bodypart/part)
	if(!target)
		return
	var/zone = part?.body_zone || applied_zone
	if(!zone || zone == BODY_ZONE_L_LEG)
		target.remove_movespeed_modifier(MOVESPEED_ID_TENDON_LEFT_LEG)
	if(!zone || zone == BODY_ZONE_R_LEG)
		target.remove_movespeed_modifier(MOVESPEED_ID_TENDON_RIGHT_LEG)
	if(!zone || zone == BODY_ZONE_L_ARM)
		REMOVE_TRAIT(target, TRAIT_TENDON_ARM_L, "[type]")
	if(!zone || zone == BODY_ZONE_R_ARM)
		REMOVE_TRAIT(target, TRAIT_TENDON_ARM_R, "[type]")

/datum/wound/tendon/on_bodypart_gain(obj/item/bodypart/affected)
	. = ..()
	if(affected)
		applied_zone = affected.body_zone
	var/mob/living/target = affected?.owner
	if(!target)
		return
	switch(affected.body_zone)
		if(BODY_ZONE_L_LEG)
			target.add_movespeed_modifier(MOVESPEED_ID_TENDON_LEFT_LEG, multiplicative_slowdown = DISLOCATED_ADD_SLOWDOWN)
			if(target.m_intent == MOVE_INTENT_RUN)
				target.toggle_rogmove_intent(MOVE_INTENT_WALK, TRUE)
			target.Slowdown(15)
			to_chat(target, span_userdanger("My [affected.name] buckles as the tendon snaps!"))
		if(BODY_ZONE_R_LEG)
			target.add_movespeed_modifier(MOVESPEED_ID_TENDON_RIGHT_LEG, multiplicative_slowdown = DISLOCATED_ADD_SLOWDOWN)
			if(target.m_intent == MOVE_INTENT_RUN)
				target.toggle_rogmove_intent(MOVE_INTENT_WALK, TRUE)
			target.Slowdown(15)
			to_chat(target, span_userdanger("My [affected.name] buckles as the tendon snaps!"))
		if(BODY_ZONE_L_ARM)
			ADD_TRAIT(target, TRAIT_TENDON_ARM_L, "[type]")
			if(affected.held_index)
				var/obj/item/held = target.get_item_for_held_index(affected.held_index)
				if(held)
					target.dropItemToGround(held)
			to_chat(target, span_userdanger("My [affected.name] loses its grip as the tendon snaps!"))
		if(BODY_ZONE_R_ARM)
			ADD_TRAIT(target, TRAIT_TENDON_ARM_R, "[type]")
			if(affected.held_index)
				var/obj/item/held = target.get_item_for_held_index(affected.held_index)
				if(held)
					target.dropItemToGround(held)
			to_chat(target, span_userdanger("My [affected.name] loses its grip as the tendon snaps!"))

/datum/wound/tendon/on_bodypart_loss(obj/item/bodypart/affected)
	. = ..()
	if(affected?.owner)
		clear_tendon_effects(affected.owner, affected)

/datum/wound/tendon/on_mob_gain(mob/living/affected)
	. = ..()
	if(!affected)
		return
	affected.emote("paincrit", forced = TRUE)
	shake_camera(affected, 2, 2)

/datum/wound/tendon/on_mob_loss(mob/living/affected)
	. = ..()
	clear_tendon_effects(affected, bodypart_owner)

/datum/wound/tendon/sew_wound()
	. = ..()
	if(.)
		clear_tendon_effects(owner, bodypart_owner)
		if(owner && !owner.stat)
			to_chat(owner, span_notice("My [bodypart_owner ? bodypart_owner.name : "limb"] tendon feels stabilized after suturing."))
