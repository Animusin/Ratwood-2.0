/mob/living/carbon/human/getarmor(def_zone, type, damage, armor_penetration = PEN_NONE, blade_dulling, intdamfactor, used_weapon, pen_info, no_debuff = FALSE, mob/living/attacker = null, datum/intent/used_intent = null, is_aimed_override = FALSE)
	var/armorval = 0
	var/organnum = 0

	if(def_zone)
		return checkarmor(def_zone, type, damage, armor_penetration, blade_dulling, intdamfactor, used_weapon, pen_info, no_debuff, attacker, used_intent, is_aimed_override)
		//If a specific bodypart is targetted, check how that bodypart is protected and return the value.

	//If you don't specify a bodypart, it checks ALL my bodyparts for protection, and averages out the values
	var/query_damage = REALISTIC_COMBAT_ENABLED ? 0 : damage
	for(var/X in bodyparts)
		var/obj/item/bodypart/BP = X
		armorval += checkarmor(BP, type, query_damage, armor_penetration)
		organnum++
	return (armorval/max(organnum, 1))


/mob/living/carbon/human/proc/checkarmor(def_zone, d_type, damage, armor_penetration = PEN_NONE, blade_dulling, intdamfactor = 1, obj/item/used_weapon, pen_info, no_debuff = FALSE, mob/living/attacker = null, datum/intent/used_intent = null, is_aimed_override = FALSE)
	if(!d_type)
		return 0
	if(isbodypart(def_zone))
		var/obj/item/bodypart/CBP = def_zone
		def_zone = CBP.body_zone
	if(REALISTIC_COMBAT_ENABLED)
		if(damage > 0)
			return resolve_realistic_armor_hit(def_zone, d_type, damage, armor_penetration, blade_dulling, 0, intdamfactor, used_weapon, attacker, used_intent, is_aimed_override)
		if(damage <= 0)
			var/datum/realistic_hit_context/valid_ctx = get_valid_active_hit_context(def_zone)
			var/obj/item/clothing/excluded_outer = null
			if(valid_ctx)
				if(valid_ctx.is_bare_flesh)
					return physiology ? physiology.armor.getRating(d_type) : 0
				if(valid_ctx.is_gap_hit || valid_ctx.is_plate_penetration)
					excluded_outer = valid_ctx.get_outer_armor()
			var/obj/item/clothing/query_used = get_best_worn_armor(def_zone, d_type, excluded_outer)
			var/query_prot = query_used ? query_used.armor.getRating(d_type) : 0
			if(physiology)
				query_prot += physiology.armor.getRating(d_type)
			return query_prot
	var/obj/item/clothing/used
	var/protection = 0
	var/dr_armor_present = FALSE
	var/intdamage = damage
	// Only melee weapon should be able to cash in on Exposed / Vulnerable
	var/consume_debuff = !no_debuff && !istype(used_weapon, /obj/projectile)
	if(!(d_type in ARMOR_DR_TYPES))
		// Penetration types: slash, stab, piercing
		used = get_best_worn_armor(def_zone, d_type)
		if(used)
			protection = used.armor.getRating(d_type)
			if(!blade_dulling)
				blade_dulling = BCLASS_BLUNT
			if(used.blocksound)
				playsound(loc, get_armor_sound(used.blocksound, blade_dulling), 100)

			// Tier-based penetration:
			// + 10% damage per "dot" of pen and per relevant stat point.
			if(d_type != "piercing")
				if(armor_penetration >= protection)
					consume_debuff = FALSE
					intdamage = damage * max(0.5, 1 - (pen_info * PEN_PASSTHROUGH_RATIO))
			else
				if(armor_penetration == protection)
					consume_debuff = FALSE
					intdamage = damage * PEN_PASSTHROUGH_PROJ_EQUAL
				if(armor_penetration > protection)
					consume_debuff = FALSE
					intdamage = damage * PEN_PASSTHROUGH_PROJ_MORE

			if(intdamfactor != 1)
				intdamage *= intdamfactor

			if(istype(used_weapon) && used_weapon.is_silver && ((used.smeltresult in list(/obj/item/ingot/aaslag, /obj/item/ingot/decrepit, /obj/item/ingot/gilbranze)) || used.GetComponent(/datum/component/cursed_item) || used.is_cult))
				var/datum/component/silverbless/bless = used_weapon.GetComponent(/datum/component/silverbless)
				if(bless?.is_blessed)
					intdamage = round(intdamage * bless.cursed_item_intdamage)
					if(used.is_cult)
						intdamage = round(intdamage * 1.2)

		if(consume_debuff)
			if(has_status_effect(/datum/status_effect/debuff/exposed))
				intdamage *= EXPOSED_INTEG_MOD
				playsound(src, 'sound/combat/exposed_pop.ogg', 100, TRUE)
				visible_message(span_biginfo("[src] suffers a savage hit to their armor while exposed, sending them reeling!"))
				remove_status_effect(/datum/status_effect/debuff/exposed)
				emote("pain", forced = TRUE)
			else if(has_status_effect(/datum/status_effect/debuff/vulnerable))
				intdamage *= VULN_INTEG_MOD
				playsound(src, 'sound/combat/vulnerable_pop.ogg', 100, TRUE)
				visible_message(span_biginfo("[src] is struck while vulnerable, leaving a dent in their armor!"))
				remove_status_effect(/datum/status_effect/debuff/vulnerable)
				emote("groan", forced = TRUE)


		if(used)
			used.take_damage(intdamage, damage_flag = d_type, sound_effect = FALSE, armor_penetration = 100)
	else
		// DR types: blunt, fire
		// Blunt hits every layer covering the zone (outer first); only the highest rating among them mitigates.
		var/list/layers = (d_type in ARMOR_DR_ABSORB_TYPES) ? get_ordered_coverage_layers(def_zone, d_type) : get_best_worn_armor_layered(def_zone, d_type)
		if(length(layers))
			var/obj/item/clothing/best_layer
			for(var/C in layers)
				if(!best_layer || layers[C] > protection)
					protection = layers[C]
					best_layer = C
			if(d_type in ARMOR_DR_RESIST_TYPES)
				dr_armor_present = TRUE
			if(protection > 0)
				if(d_type in ARMOR_DR_ABSORB_TYPES)
					// Blunt: damage * 1 / (1 + 0.3 * tier), i.e. up to 60% reduction at tier 5
					intdamage *= 1 / (1 + BLUNT_DR_COEFFICIENT * protection)
				else
					// DR tier formula: damage * 1 / (1 + 0.2 * tier)
					// Fire: armor takes the DR-reduced amount, none reaches HP.
					var/dr_mult = 1 / (1 + 0.2 * protection)
					if(d_type in ARMOR_DR_PIERCE_TYPES)
						intdamage *= (1 - dr_mult)
					else
						intdamage *= dr_mult
			if(intdamfactor != 1)
				intdamage *= intdamfactor

			var/full_dmg
			if(consume_debuff && has_status_effect(/datum/status_effect/debuff/exposed))
				full_dmg = TRUE
				playsound(src, 'sound/combat/exposed_pop.ogg', 100, TRUE)
				visible_message("<span class = 'combatsecondarybodypart'>[src] suffers a savage hit to their armor while exposed!</span>")
				remove_status_effect(/datum/status_effect/debuff/exposed)
				emote("pain", forced = TRUE)
			else if(consume_debuff && has_status_effect(/datum/status_effect/debuff/vulnerable))
				playsound(src, 'sound/combat/vulnerable_pop.ogg', 100, TRUE)
				visible_message(span_biginfo("[src] is struck into their armor while vulnerable!"))
				remove_status_effect(/datum/status_effect/debuff/vulnerable)
				emote("groan", forced = TRUE)

			if(d_type in ARMOR_DR_SINGLE_LAYER_TYPES)
				if(best_layer)
					best_layer.take_damage(intdamage, damage_flag = d_type, sound_effect = FALSE, armor_penetration = 100)
					if(best_layer.blocksound)
						playsound(loc, get_armor_sound(best_layer.blocksound, blade_dulling), 100)
			else
				var/layers_deep = 1
				var/played_sound = FALSE
				var/overflow = 0 // Damage an outer layer couldn't absorb, carried inward
				for(var/obj/item/clothing/C in layers)
					var/actualdmg = intdamage
					if(!full_dmg)
						actualdmg /= layers_deep
					actualdmg += overflow
					overflow = 0
					if(C.max_integrity && actualdmg > C.obj_integrity)
						overflow = actualdmg - C.obj_integrity
					C.take_damage(actualdmg, damage_flag = d_type, sound_effect = FALSE, armor_penetration = 100)
					if(C.blocksound && !played_sound)
						playsound(loc, get_armor_sound(C.blocksound, blade_dulling), 100)
						played_sound = TRUE
					layers_deep++
			layers.Cut()

	if(physiology)
		protection += physiology.armor.getRating(d_type)

	if(dr_armor_present && protection < 1)
		return protection + 1

	return protection

/mob/living/carbon/human/proc/checkcritarmor(def_zone, d_type)
	if(!d_type || d_type == BCLASS_PICK)
		return FALSE
	var/acheck_dflag
	switch(d_type)
		if(BCLASS_BLUNT, BCLASS_SMASH, BCLASS_TWIST, BCLASS_PUNCH)
			acheck_dflag = "blunt"
		if(BCLASS_CHOP, BCLASS_CUT, BCLASS_LASHING, BCLASS_PUNISH)
			acheck_dflag = "slash"
		if(BCLASS_STAB, BCLASS_BITE, BCLASS_HALFSWORD, BCLASS_PIERCE)
			acheck_dflag = "stab"
		else
			return FALSE
	if(isbodypart(def_zone))
		var/obj/item/bodypart/CBP = def_zone
		def_zone = CBP.body_zone
	var/obj/item/clothing/bypassed_outer = null
	var/datum/realistic_hit_context/valid_ctx = REALISTIC_COMBAT_ENABLED ? get_valid_active_hit_context(def_zone) : null
	if(valid_ctx)
		if(valid_ctx.is_bare_flesh)
			return FALSE
		if(valid_ctx.is_gap_hit || valid_ctx.is_plate_penetration)
			bypassed_outer = valid_ctx.get_outer_armor()
	var/list/body_parts = list(head, wear_mask, wear_wrists, wear_shirt, wear_neck, cloak, wear_armor, wear_pants, backr, backl, gloves, shoes, belt, s_store, glasses, ears, wear_ring) //Everything but pockets. Pockets are l_store and r_store. (if pockets were allowed, putting something armored, gloves or hats for example, would double up on the armor)
	var/is_piercing_crit = (d_type == BCLASS_STAB || d_type == BCLASS_HALFSWORD || d_type == BCLASS_PIERCE)
	for(var/bp in body_parts)
		if(!bp)
			continue
		if(istype(bp, /obj/item/clothing))
			var/obj/item/clothing/C = bp
			if(bypassed_outer && C == bypassed_outer)
				continue
			if(zone2covered(def_zone, C.body_parts_covered_dynamic))
				if(C.obj_integrity > 1 && !C.obj_broken && C.armor?.getRating(acheck_dflag) > 0)
					if(is_piercing_crit && ARMOR_IS_SOFT(C.get_armor_rigidity()))
						continue
					return TRUE
	return FALSE

/*
/mob/proc/checkwornweight()
	return 0

/mob/living/carbon/human/checkwornweight()
	var/weight = 0
	var/list/body_parts = list(head, wear_mask, wear_wrists, wear_shirt, wear_neck, wear_armor, wear_pants, back, gloves, shoes, belt, s_store, glasses, ears, wear_ring) //Everything but pockets. Pockets are l_store and r_store. (if pockets were allowed, putting something armored, gloves or hats for example, would double up on the armor)
	for(var/bp in body_parts)
		if(!bp)
			continue
		if(bp && istype(bp , /obj/item/clothing))
			var/obj/item/clothing/C = bp
			if(C.eweight)
				weight +=  C.eweight
	return max(weight, 0)
*/
/mob/living/carbon/human/on_hit(obj/projectile/P)
	if(dna && dna.species)
		dna.species.on_hit(P, src)


/mob/living/carbon/human/bullet_act(obj/projectile/P, def_zone = BODY_ZONE_CHEST)
	if(dna && dna.species)
		var/spec_return = dna.species.bullet_act(P, src, def_zone)
		if(spec_return)
			return spec_return

	//MARTIAL ART STUFF
	if(mind)
		if(mind.martial_art && mind.martial_art.can_use(src)) //Some martial arts users can deflect projectiles!
			var/martial_art_result = mind.martial_art.on_projectile_hit(src, P, def_zone)
			if(!(martial_art_result == BULLET_ACT_HIT))
				return martial_art_result

	if(!(P.original == src && P.firer == src)) //can't block or reflect when shooting yourself
		if(P.reflectable & REFLECT_NORMAL)
			if(check_reflect(def_zone)) // Checks if you've passed a reflection% check
				visible_message(span_danger("The [P.name] gets reflected by [src]!"), \
								span_danger("The [P.name] gets reflected by [src]!"))
				// Find a turf near or on the original location to bounce to
				if(!isturf(loc)) //Open canopy mech (ripley) check. if we're inside something and still got hit
					P.force_hit = TRUE //The thing we're in passed the bullet to us. Pass it back, and tell it to take the damage.
					loc.bullet_act(P)
					return BULLET_ACT_HIT
				if(P.starting)
					var/new_x = P.starting.x + pick(0, 0, 0, 0, 0, -1, 1, -2, 2)
					var/new_y = P.starting.y + pick(0, 0, 0, 0, 0, -1, 1, -2, 2)
					var/turf/curloc = get_turf(src)

					// redirect the projectile
					P.original = locate(new_x, new_y, P.z)
					P.starting = curloc
					P.firer = src
					P.yo = new_y - curloc.y
					P.xo = new_x - curloc.x
					var/new_angle_s = P.Angle + rand(120,240)
					while(new_angle_s > 180)	// Translate to regular projectile degrees
						new_angle_s -= 360
					P.setAngle(new_angle_s)

				return BULLET_ACT_FORCE_PIERCE // complete projectile permutation

		if(check_shields(P, P.damage, "the [P.name]", PROJECTILE_ATTACK, P.armor_penetration))
			P.on_hit(src, 100, def_zone)
			P.handle_drop()
			return BULLET_ACT_HIT

	retaliate(P.firer)
	return ..(P, def_zone)

/mob/living/carbon/human/proc/check_reflect(def_zone) //Reflection checks for anything in my l_hand, r_hand, or wear_armor based on the reflection chance of the object
	if(wear_armor?.IsReflect(def_zone) == 1)
		return 1
	for(var/obj/item/I as anything in held_items)
		if(I?.IsReflect(def_zone) == 1)
			return 1
	return 0

/mob/living/carbon/human/proc/check_shields(atom/AM, damage, attack_text = "the attack", attack_type = MELEE_ATTACK, armor_penetration = 0)
	var/block_chance_modifier = round(damage / -3)

	for(var/obj/item/I as anything in held_items)
		if(!I || istype(I, /obj/item/clothing))
			continue
		var/final_block_chance = I.block_chance - (CLAMP((armor_penetration-I.armor_penetration)/2,0,100)) + block_chance_modifier
		if(I.hit_reaction(src, AM, attack_text, final_block_chance, damage, attack_type))
			return TRUE
	if(head)
		var/final_block_chance = head.block_chance - (CLAMP((armor_penetration-head.armor_penetration)/2,0,100)) + block_chance_modifier
		if(head.hit_reaction(src, AM, attack_text, final_block_chance, damage, attack_type))
			return TRUE
	if(wear_armor)
		var/final_block_chance = wear_armor.block_chance - (CLAMP((armor_penetration-wear_armor.armor_penetration)/2,0,100)) + block_chance_modifier
		if(wear_armor.hit_reaction(src, AM, attack_text, final_block_chance, damage, attack_type))
			return TRUE
	if(wear_pants)
		var/final_block_chance = wear_pants.block_chance - (CLAMP((armor_penetration-wear_pants.armor_penetration)/2,0,100)) + block_chance_modifier
		if(wear_pants.hit_reaction(src, AM, attack_text, final_block_chance, damage, attack_type))
			return TRUE
	if(wear_neck)
		var/final_block_chance = wear_neck.block_chance - (CLAMP((armor_penetration-wear_neck.armor_penetration)/2,0,100)) + block_chance_modifier
		if(wear_neck.hit_reaction(src, AM, attack_text, final_block_chance, damage, attack_type))
			return TRUE
	return FALSE

/mob/living/carbon/human/proc/check_block()
	if(mind)
		if(mind.martial_art && prob(mind.martial_art.block_chance) && mind.martial_art.can_use(src) && in_throw_mode && !incapacitated(FALSE, TRUE))
			return TRUE
	return FALSE

/mob/living/carbon/human/hitby(atom/movable/AM, skipcatch = FALSE, hitpush = TRUE, blocked = FALSE, datum/thrownthing/throwingdatum, damage_flag = "blunt")
	if(dna && dna.species)
		var/spec_return = dna.species.spec_hitby(AM, src)
		if(spec_return)
			return spec_return
	var/obj/item/I
	var/throwpower = 30
	if(istype(AM, /obj/item))
		I = AM
		throwpower = throwingdatum ? throwingdatum.get_effective_throwforce() : I.throwforce
		if(I.get_thrownby() == src) //No throwing stuff at myself to trigger hit reactions
			return ..()
		else
			if(ismob(I.get_thrownby()))
				retaliate(I.get_thrownby())
	if(check_shields(AM, throwpower, "\the [AM.name]", THROWN_PROJECTILE_ATTACK))
		hitpush = FALSE
		skipcatch = TRUE
		blocked = TRUE
	//Thrown item deflection -- this RETURNS if successful!
	var/obj/item/W = get_active_held_item()
	if(!blocked && I && cmode)
		if(W && get_dir(src, AM) == turn(get_dir(AM, src), 180))	//We are directly facing the thrown item.
			var/diceroll = (get_skill_level(W.associated_skill)) * 10
			if(projectile_parry_timer > world.time)
				diceroll *= 2
			diceroll = min(diceroll, 90)
			if(prob(diceroll))
				var/turf/current_turf = get_turf(I)
				I.get_deflected(src)
				do_sparks(2, TRUE, current_turf)
				visible_message(span_warning("[src] deflects \the [I]!"))
				return TRUE

	if(I && !blocked)
		if(((throwingdatum ? throwingdatum.speed : I.throw_speed) >= EMBED_THROWSPEED_THRESHOLD) || I.embedding.embedded_ignore_throwspeed_threshold)
			if(can_embed(I) && prob(I.embedding.embed_chance) && !HAS_TRAIT(src, TRAIT_PIERCEIMMUNE))
				//throw_alert("embeddedobject", /atom/movable/screen/alert/embeddedobject)
				var/obj/item/bodypart/L = pick(bodyparts)
				L.add_embedded_object(I, silent = FALSE, crit_message = TRUE)
				if(L.is_organic_limb())
					emote("embed")
				L.receive_damage(I.w_class*I.embedding.embedded_impact_pain_multiplier)
//					visible_message("<span class='danger'>[I] embeds itself in [src]'s [L.name]!</span>","<span class='danger'>[I] embeds itself in my [L.name]!</span>")
				hitpush = FALSE
				skipcatch = TRUE //can't catch the now embedded item

	return ..()

/mob/living/carbon/human/grippedby(mob/living/user, instant = FALSE)
	if(wear_pants)
		wear_pants.add_fingerprint(user)
	if(!faction_check_mob(user)) // grabbing an ally shouldn't make them hostile
		retaliate(user)
	..()


/mob/living/carbon/human/attacked_by(obj/item/I, mob/living/user)
	if(!I || !user)
		return 0
	var/obj/item/bodypart/affecting
	var/useder = user.zone_selected
	if(!lying_attack_check(user,I))
		return 0
	if(user.tempatarget)
		useder = user.tempatarget
		user.tempatarget = null
	affecting = get_bodypart(check_zone(useder)) //precise attacks, on yourself or someone you are grabbing
//	else
//		affecting = get_bodypart_complex(user.used_intent.height2limb(user.aimheight)) //this proc picks a bodypart at random as long as it's in the height list
	if(!affecting) //missing limb
		to_chat(user, span_warning("Unfortunately, there's nothing there."))
		return 0

	SEND_SIGNAL(I, COMSIG_ITEM_ATTACK_ZONE, src, user, affecting)

	SSblackbox.record_feedback("nested tally", "item_used_for_combat", 1, list("[I.force]", "[I.type]"))
	SSblackbox.record_feedback("tally", "zone_targeted", 1, useder)

	if(I.force)
		retaliate(user)

	// the attacked_by code varies among species
	return dna.species.spec_attacked_by(I, user, affecting, used_intent, src, useder)

/mob/living/carbon/human/attack_hand(mob/user)
	// Check if this person is offering an item to the user
	if(ishuman(user) && offered_item_ref)
		var/mob/living/carbon/human/H = user
		var/obj/offered_item = offered_item_ref.resolve()
		if(offered_item && H.used_intent.type != INTENT_HARM)
			var/stealthy = (m_intent == MOVE_INTENT_SNEAK)
			if(H.try_accept_offered_item(src, offered_item, stealthy))
				return TRUE

	if(..())	//to allow surgery to return properly.
		return
	if(!faction_check_mob(user)) // same for touching them, actual punches still retaliate in species code
		retaliate(user)
	if(ishuman(user))
		var/mob/living/carbon/human/H = user
		dna.species.spec_attack_hand(H, src)


/mob/living/carbon/human/attack_animal(mob/living/simple_animal/M)
	. = ..()
	if(.)
		var/damage = rand(M.melee_damage_lower, M.melee_damage_upper)
		if(check_shields(M, damage, "the [M.name]", MELEE_ATTACK, M.armor_penetration))
			clear_active_hit_context()
			return FALSE
		var/zones = M.zone_selected
		if(!M.ckey)
			zones = pick(BODY_ZONE_HEAD, BODY_ZONE_CHEST, BODY_ZONE_PRECISE_NECK, BODY_ZONE_PRECISE_L_HAND, BODY_ZONE_PRECISE_R_HAND, BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)
		var/dam_zone = dismembering_strike(M, zones)
		if(!dam_zone) //Dismemberment successful
			clear_active_hit_context()
			return TRUE

		var/obj/item/bodypart/affecting = get_bodypart(ran_zone(dam_zone))
		if(!affecting)
			affecting = get_bodypart(BODY_ZONE_CHEST)
		var/resolved_zone = (affecting && affecting.body_zone == check_zone(dam_zone)) ? dam_zone : (affecting ? affecting.body_zone : dam_zone)
		var/ap = (REALISTIC_COMBAT_ENABLED && M.d_type == "blunt") ? BLUNT_DEFAULT_PENFACTOR : M.armor_penetration
		next_attack_msg.Cut()
		var/datum/intent/animal_intent = istype(M.a_intent) ? M.a_intent : null
		var/armor = run_armor_check(REALISTIC_COMBAT_ENABLED ? resolved_zone : affecting, M.d_type, armor_penetration = ap, damage = damage, blade_dulling = animal_intent?.blade_class, attacker = M, used_intent = animal_intent)
		var/datum/realistic_hit_context/hit_ctx = REALISTIC_COMBAT_ENABLED ? active_hit_context : null
		if(!REALISTIC_COMBAT_ENABLED)
			next_attack_msg.Cut()

		var/nodmg = FALSE
		if(!apply_damage(damage, M.melee_damage_type, affecting, armor))
			nodmg = TRUE
			if(!hit_ctx?.feedback_msg)
				next_attack_msg += VISMSG_ARMOR_BLOCKED
			if(hit_ctx?.damage_type == "slash" && hit_ctx.effective_d_type == "blunt" && hit_ctx.converted_blunt_damage > 0)
				if(apply_damage(hit_ctx.converted_blunt_damage, BRUTE, affecting, 0))
					affecting.bodypart_attacked_by(BCLASS_BLUNT, hit_ctx.converted_blunt_damage, M, resolved_zone, crit_message = TRUE)
		else
			SEND_SIGNAL(M, COMSIG_MOB_AFTERATTACK_SUCCESS, src)
			var/wound_bclass = animal_intent ? animal_intent.blade_class : ((M.d_type == "slash") ? BCLASS_CUT : ((M.d_type == "stab" || M.d_type == "piercing") ? BCLASS_STAB : BCLASS_BLUNT))
			var/wound_dam = REALISTIC_COMBAT_ENABLED ? max(damage - armor, 0) : (damage - armor)
			if(hit_ctx?.effective_d_type == "blunt" && hit_ctx.damage_type == "blunt")
				wound_bclass = BCLASS_BLUNT
			affecting.bodypart_attacked_by(wound_bclass, wound_dam, M, resolved_zone, crit_message = TRUE)
		var/verb_text = (animal_intent && length(animal_intent.attack_verb)) ? pick(animal_intent.attack_verb) : (M.attack_verb_simple || "attacks")
		visible_message(span_danger("\The [M] [verb_text] [src]![next_attack_msg.Join()]"), \
					span_danger("\The [M] [verb_text] me![next_attack_msg.Join()]"), null, COMBAT_MESSAGE_RANGE)
		next_attack_msg.Cut()
		clear_active_hit_context()
		if(nodmg)
			return FALSE
		else
			retaliate(M)

/mob/living/carbon/human/ex_act(severity, target, epicenter, devastation_range, heavy_impact_range, light_impact_range, flame_range)
	..()
	if (!severity)
		return
	var/ddist = devastation_range
	var/hdist = heavy_impact_range
	var/ldist = light_impact_range
	var/fdist = flame_range
	var/fodist = get_dist(src, epicenter)
	var/brute_loss = 0
	var/burn_loss = 0
	var/dmgmod = round(rand(0.5, 1.5), 0.1)
	var/bomb_armor = 0

	if(fdist)
		var/stacks = ((fdist - fodist) * 2)
		fire_act(stacks)

	switch(severity)
		if(EXPLODE_DEVASTATE)
			brute_loss = ((120 * ddist) - (120 * fodist) * dmgmod)
			burn_loss = ((60 * ddist) - (60 * fodist) * dmgmod)
			if(bomb_armor)
				brute_loss = ((100 * (2 - round(bomb_armor*0.01, 0.05)) * ddist) - ((100 * (2 - round(bomb_armor*0.01, 0.05))) * fodist) * dmgmod)
				burn_loss = brute_loss
			damage_clothes(max(brute_loss - bomb_armor, 0), BRUTE, "blunt")
//				if (!istype(ears, /obj/item/clothing/ears/earmuffs))
//					adjustEarDamage(30, 120)
			Unconscious((50 * ddist) - (15 * fodist))
			Knockdown(((30 * ddist) - (30 * fodist)) - (bomb_armor * 1.6))

		if(EXPLODE_HEAVY)
			brute_loss = ((40 * hdist) - (40 * fodist) * dmgmod)
			burn_loss = ((20 * hdist) - (20 * fodist) * dmgmod)
			if(bomb_armor)
				brute_loss = ((30 * (2 - round(bomb_armor*0.01, 0.05)) * hdist) - ((30 * (2 - round(bomb_armor*0.01, 0.05))) * fodist) * dmgmod)
				burn_loss = brute_loss
			damage_clothes(max(brute_loss - bomb_armor, 0), BRUTE, "blunt")
//				if (!istype(ears, /obj/item/clothing/ears/earmuffs))
//					adjustEarDamage(30, 120)
			Unconscious((10 * hdist) - (5 * fodist))
			Knockdown(((30 * hdist) - (30 * fodist)) - (bomb_armor * 1.6))

		if(EXPLODE_LIGHT)
			brute_loss = ((10 * ldist) - (10 * fodist) * dmgmod)
			if(bomb_armor)
				brute_loss = (10 * (2 - round(bomb_armor*0.01, 0.05)) * ldist) - ((10 * (2 - round(bomb_armor*0.01, 0.05))) * fodist)
				damage_clothes(max(brute_loss - bomb_armor, 0), BRUTE, "blunt")
//				if (!istype(ears, /obj/item/clothing/ears/earmuffs))
//					adjustEarDamage(15,60)

	take_overall_damage(brute_loss,burn_loss)

	//attempt to dismember bodyparts
	if(severity <= 2)
		var/max_limb_loss = rand(0, floor(3/severity))
		for(var/X in bodyparts)
			var/obj/item/bodypart/BP = X
			if(prob(25/severity) && !prob(15) && BP.body_zone != BODY_ZONE_HEAD && BP.body_zone != BODY_ZONE_CHEST)
				BP.brute_dam = BP.max_damage
				BP.dismember()
				max_limb_loss--
				if(!max_limb_loss)
					break

///Calculates the siemens coeff based on clothing and species, can also restart hearts.
/mob/living/carbon/human/electrocute_act(shock_damage, source, siemens_coeff = 1, flags = NONE)
	var/cond_mult = 1.0
	//Calculates the siemens coeff based on clothing. Completely ignores the arguments
	if(flags & SHOCK_TESLA) //I hate this entire block. This gets the siemens_coeff for tesla shocks
		if(gloves && gloves.siemens_coefficient <= 0)
			siemens_coeff -= 0.5
		if(wear_armor)
			if(wear_armor.siemens_coefficient == -1)
				siemens_coeff -= 1
			else if(wear_armor.siemens_coefficient <= 0)
				siemens_coeff -= 0.95
		siemens_coeff = max(siemens_coeff, 0)
	else if(!(flags & SHOCK_NOGLOVES)) //This gets the siemens_coeff for all non tesla shocks
		if(gloves)
			siemens_coeff *= gloves.siemens_coefficient
	if(REALISTIC_COMBAT_ENABLED)
		cond_mult = get_realistic_shock_conductivity(BODY_ZONE_CHEST)
		siemens_coeff *= cond_mult
	siemens_coeff *= physiology.siemens_coeff
	siemens_coeff *= dna.species.siemens_coeff
	. = ..()
	//Don't go further if the shock was blocked/too weak.
	if(!.)
		return
	if(REALISTIC_COMBAT_ENABLED && !(flags & SHOCK_ILLUSION) && shock_damage >= 2)
		if(!HAS_TRAIT(src, TRAIT_INFINITE_STAMINA))
			stamina_add(max(1, round(. * LIGHTNING_STAMINA_DRAIN_RATIO * (cond_mult >= 1.25 ? 1.25 : 1.0))))
		if(. >= 2)
			apply_realistic_trauma_shock(., "lightning")
	//Note we both check that the user is in cardiac arrest and can actually heartattack
	//If they can't, they're missing their heart and this would runtime
///	if(undergoing_cardiac_arrest() && can_heartattack() && !(flags & SHOCK_ILLUSION))
//		if(shock_damage * siemens_coeff >= 1 && prob(25))
//			var/obj/item/organ/heart/heart = getorganslot(ORGAN_SLOT_HEART)
//			if(heart.Restart() && stat == CONSCIOUS)
//				to_chat(src, span_notice("I feel my heart beating again!"))
	electrocution_animation(40)

/mob/living/carbon/human/proc/get_realistic_shock_conductivity(def_zone = BODY_ZONE_CHEST)
	var/list/layers = get_layered_armor(def_zone, "blunt")
	var/obj/item/clothing/outer = layers["outer"]
	var/obj/item/clothing/under = layers["under"]
	if(!outer)
		return 1.0
	var/outer_rig = outer.get_armor_rigidity()
	var/under_rig = under ? under.get_armor_rigidity() : ARMOR_RIGIDITY_NONE
	var/has_padding = under && !under.has_metal_reinforcement && (under_rig == ARMOR_RIGIDITY_GAMBESON || under_rig == ARMOR_RIGIDITY_CLOTH_LEATHER || ARMOR_IS_THICK_LEATHER(under_rig))
	if(ARMOR_IS_METALLIC(outer_rig))
		return has_padding ? METALLIC_CONDUCTIVITY_PADDED : METALLIC_CONDUCTIVITY_UNPADDED
	if(outer.has_metal_reinforcement)
		return has_padding ? REINFORCED_CONDUCTIVITY_PADDED : REINFORCED_CONDUCTIVITY_UNPADDED
	if(ARMOR_IS_SOFT(outer_rig) || ARMOR_IS_THICK_LEATHER(outer_rig))
		return SOFT_INSULATION_CONDUCTIVITY
	return 1.0

/mob/living/carbon/human/emp_act(severity)
	. = ..()
	if(. & EMP_PROTECT_CONTENTS)
		return
	var/informed = FALSE
	for(var/obj/item/bodypart/L in src.bodyparts)
		if(L.status == BODYPART_ROBOTIC)
			if(!informed)
				to_chat(src, span_danger("I feel a sharp pain as my robotic limbs overload."))
				informed = TRUE
			switch(severity)
				if(1)
					L.receive_damage(0,10)
					Paralyze(200)
				if(2)
					L.receive_damage(0,5)
					Paralyze(100)

/mob/living/carbon/human/acid_act(acidpwr, acid_volume, bodyzone_hit) //todo: update this to utilize check_obscured_slots() //and make sure it's check_obscured_slots(TRUE) to stop aciding through visors etc
	var/list/damaged = list()
	var/list/inventory_items_to_kill = list()
	var/acidity = acidpwr * min(acid_volume*0.005, 0.1)
	//HEAD//
	if(!bodyzone_hit || bodyzone_hit == BODY_ZONE_HEAD) //only if we didn't specify a zone or if that zone is the head.
		var/obj/item/clothing/head_clothes = null
		if(glasses)
			head_clothes = glasses
		if(wear_mask)
			head_clothes = wear_mask
		if(wear_neck)
			head_clothes = wear_neck
		if(head)
			head_clothes = head
		if(head_clothes)
			if(!(head_clothes.resistance_flags & UNACIDABLE))
				head_clothes.acid_act(acidpwr, acid_volume)
				update_inv_wear_mask()
				update_inv_neck()
				update_inv_head()
			else
				to_chat(src, span_notice("My [head_clothes.name] protects my head and face from the acid!"))
		else
			. = get_bodypart(BODY_ZONE_HEAD)
			if(.)
				damaged += .
			if(ears)
				inventory_items_to_kill += ears

	//CHEST//
	if(!bodyzone_hit || bodyzone_hit == BODY_ZONE_CHEST)
		var/obj/item/clothing/chest_clothes = null
		if(wear_pants)
			chest_clothes = wear_pants
		if(wear_armor)
			chest_clothes = wear_armor
		if(chest_clothes)
			if(!(chest_clothes.resistance_flags & UNACIDABLE))
				chest_clothes.acid_act(acidpwr, acid_volume)
				update_inv_pants()
				update_inv_wear_suit()
			else
				to_chat(src, span_notice("My [chest_clothes.name] protects my body from the acid!"))
		else
			. = get_bodypart(BODY_ZONE_CHEST)
			if(.)
				damaged += .
			if(wear_ring)
				inventory_items_to_kill += wear_ring
			if(r_store)
				inventory_items_to_kill += r_store
			if(l_store)
				inventory_items_to_kill += l_store
			if(s_store)
				inventory_items_to_kill += s_store


	//ARMS & HANDS//
	if(!bodyzone_hit || bodyzone_hit == BODY_ZONE_L_ARM || bodyzone_hit == BODY_ZONE_R_ARM)
		var/obj/item/clothing/arm_clothes = null
		if(gloves)
			arm_clothes = gloves
		if(wear_pants && ((wear_pants.body_parts_covered_dynamic & HANDS) || (wear_pants.body_parts_covered_dynamic & ARMS)))
			arm_clothes = wear_pants
		if(wear_armor && ((wear_armor.body_parts_covered_dynamic & HANDS) || (wear_armor.body_parts_covered_dynamic & ARMS)))
			arm_clothes = wear_armor

		if(arm_clothes)
			if(!(arm_clothes.resistance_flags & UNACIDABLE))
				arm_clothes.acid_act(acidpwr, acid_volume)
				update_inv_gloves()
				update_inv_pants()
				update_inv_wear_suit()
			else
				to_chat(src, span_notice("My [arm_clothes.name] protects my arms and hands from the acid!"))
		else
			. = get_bodypart(BODY_ZONE_R_ARM)
			if(.)
				damaged += .
			. = get_bodypart(BODY_ZONE_L_ARM)
			if(.)
				damaged += .


	//LEGS & FEET//
	if(!bodyzone_hit || bodyzone_hit == BODY_ZONE_L_LEG || bodyzone_hit == BODY_ZONE_R_LEG || bodyzone_hit == "feet")
		var/obj/item/clothing/leg_clothes = null
		if(shoes)
			leg_clothes = shoes
		if(wear_pants && ((wear_pants.body_parts_covered & FEET) || (bodyzone_hit != "feet" && (wear_pants.body_parts_covered & LEGS))))
			leg_clothes = wear_pants
		if(wear_armor && ((wear_armor.body_parts_covered & FEET) || (bodyzone_hit != "feet" && (wear_armor.body_parts_covered & LEGS))))
			leg_clothes = wear_armor
		if(leg_clothes)
			if(!(leg_clothes.resistance_flags & UNACIDABLE))
				leg_clothes.acid_act(acidpwr, acid_volume)
				update_inv_shoes()
				update_inv_pants()
				update_inv_wear_suit()
			else
				to_chat(src, span_notice("My [leg_clothes.name] protects my legs and feet from the acid!"))
		else
			. = get_bodypart(BODY_ZONE_R_LEG)
			if(.)
				damaged += .
			. = get_bodypart(BODY_ZONE_L_LEG)
			if(.)
				damaged += .


	//DAMAGE//
	for(var/obj/item/bodypart/affecting in damaged)
		affecting.receive_damage(acidity, 2*acidity)

		if(affecting.name == BODY_ZONE_HEAD)
			if(prob(min(acidpwr*acid_volume/10, 90))) //Applies disfigurement
				affecting.receive_damage(acidity, 2*acidity)
				emote("scream")
				facial_hairstyle = "Shaved"
				hairstyle = "Bald"
				ADD_TRAIT(src, TRAIT_DISFIGURED, TRAIT_GENERIC)

		update_damage_overlays()

	//MELTING INVENTORY ITEMS//
	//these items are all outside of armour visually, so melt regardless.
	if(!bodyzone_hit)
		if(back)
			inventory_items_to_kill += back
		if(belt)
			inventory_items_to_kill += belt

		inventory_items_to_kill += held_items

	for(var/obj/item/I as anything in inventory_items_to_kill)
		I?.acid_act(acidpwr, acid_volume)
	return 1

/mob/living/carbon/human/help_shake_act(mob/living/carbon/M)
	if(!istype(M))
		return

	if(src == M)
		if(has_status_effect(STATUS_EFFECT_CHOKINGSTRAND))
			to_chat(src, span_notice("I attempt to remove the durathread strand from around my neck."))
			if(do_after(src, 35, null, src))
				to_chat(src, span_notice("I succesfuly remove the durathread strand."))
				remove_status_effect(STATUS_EFFECT_CHOKINGSTRAND)
			return
		check_for_injuries(M)
		return

	if(wear_armor)
		wear_armor.add_fingerprint(M)
	else if(wear_pants)
		wear_pants.add_fingerprint(M)

	return ..()

/mob/living/carbon/human/proc/check_for_injuries(mob/user = src, advanced = FALSE, silent = FALSE)
	var/list/examination = list("<span class='info'>ø ------------ ø")
	var/m1
	var/deep_examination = advanced
	if(user == src)
		m1 = "I am"
		if(!deep_examination)
			deep_examination = HAS_TRAIT(src, TRAIT_SELF_AWARE)
		examination += span_notice("Let's see how I am doing.")
		if(!stat && !silent)
			user.visible_message(span_notice("[src] examines [p_them()]self."), \
				span_notice("I check myself for injuries."))
	else if(user)
		m1 = "[p_they(TRUE)] [p_are()]"
		if(!deep_examination)
			deep_examination = HAS_TRAIT(user, TRAIT_EMPATH)
		examination += span_notice("Let's see how [src] is doing.")
		if(!user.stat && !silent)
			user.visible_message(span_notice("[user] examines [src]."), \
				span_notice("I check [src] for injuries."))

	if(stat == DEAD || (user != src && looks_dead()))
		examination += span_dead("[m1] dead.")
	else
		examination += "[m1] still alive."
		if(stat >= UNCONSCIOUS)
			examination += "[m1] [IsSleeping() ? "asleep" : "unconscious"]."
	switch(bodytemperature)
		if(0 to BODYTEMP_COLD_LEVEL_ONE_MAX)
			if(!HAS_TRAIT(src, TRAIT_COLD_RESISTANCE))
				examination += span_biginfo("<font color='#023E8A'> [m1] shivering greatly</font>")
		if(BODYTEMP_COLD_LEVEL_ONE_MAX to BODYTEMP_NORMAL_MIN)
			if(!HAS_TRAIT(src, TRAIT_COLD_RESISTANCE))
				examination += span_biginfo("<font color='#99e6ff'> [m1] shivering</font>")
		if(BODYTEMP_NORMAL_MIN to BODYTEMP_NORMAL_MAX)
			examination += span_biginfo("<B>[m1] average temperature.</B>")
		if(BODYTEMP_NORMAL_MAX to BODYTEMP_HEAT_LEVEL_ONE_MAX)
			examination += span_biginfo("<font color='#ffff00'> [m1] sweating</font>")
		if(BODYTEMP_HEAT_LEVEL_ONE_MAX to 600)
			examination += span_biginfo("<font color='#DC143C?'> [m1] sweating greatly</font>")
	switch(blood_volume)
		if(-INFINITY to BLOOD_VOLUME_SURVIVE)
			examination += span_artery("<B>[m1] extremely anemic.</B>")
		if(BLOOD_VOLUME_SURVIVE to BLOOD_VOLUME_BAD)
			examination += span_artery("<B>[m1] very anemic.</B>")
		if(BLOOD_VOLUME_BAD to BLOOD_VOLUME_OKAY)
			examination += span_artery("[m1] anemic.")
		if(BLOOD_VOLUME_OKAY to BLOOD_VOLUME_SAFE)
			examination += span_artery("[m1] a little anemic.")

	if(HAS_TRAIT(src, TRAIT_PARALYSIS))
		if(HAS_TRAIT(src, TRAIT_NO_BITE))
			examination += span_danger("[m1] PARALYZED!")
		else
			examination += span_danger("[m1] TETRAPLEGIC!")
	else if(HAS_TRAIT(src, TRAIT_PARALYSIS_R_LEG) && HAS_TRAIT(src, TRAIT_PARALYSIS_L_LEG))
		examination += span_warning("[m1] PARAPLEGIC!")

	var/static/list/body_zones = list(
		BODY_ZONE_HEAD,
		BODY_ZONE_CHEST,
		BODY_ZONE_L_ARM,
		BODY_ZONE_R_ARM,
		BODY_ZONE_L_LEG,
		BODY_ZONE_R_LEG,
	)
	// this is done to avoid showing the taur part twice since there's two legs
	var/static/list/taur_zones = list(
		BODY_ZONE_HEAD,
		BODY_ZONE_CHEST,
		BODY_ZONE_L_ARM,
		BODY_ZONE_R_ARM,
		BODY_ZONE_TAUR
	)
	var/list/zones_to_check = body_zones
	if(get_taur_tail())
		zones_to_check = taur_zones
	for(var/body_zone in zones_to_check)
		var/obj/item/bodypart/bodypart = get_bodypart(body_zone)
		if(!bodypart)
			examination += span_info("☼ [capitalize(parse_zone(body_zone))]: <span class='deadsay'><b>MISSING</b></span>")
			continue
		examination += bodypart.check_for_injuries(user, deep_examination)

	examination += "ø ------------ ø</span>"
	if(has_status_effect(/datum/status_effect/zombie_infection) || infected)
		examination += span_boldwarning("[m1] slowly rotting away.")

	if(!silent)
		to_chat(user, examination.Join("\n"))
	return examination

/mob/living/carbon/human/proc/check_limb_for_injuries(mob/user = src, choice = BODY_ZONE_CHEST, advanced = FALSE, silent = FALSE)
	choice = check_zone(choice)
	var/list/examination = list("<span class='info'>ø ------------ ø")
	var/deep_examination = advanced
	if(user == src)
		if(!deep_examination)
			deep_examination = HAS_TRAIT(src, TRAIT_SELF_AWARE)
		examination += span_notice("Let's see how my [parse_zone(choice)] is doing.")
		if(!stat && !silent)
			visible_message(span_notice("[src] examines [p_their()] [parse_zone(choice)]."))
	else if(user)
		if(!deep_examination)
			deep_examination = HAS_TRAIT(user, TRAIT_EMPATH)
		examination += span_notice("Let's see how [src]'s [parse_zone(choice)] is doing.")
		if(!user.stat && !silent)
			visible_message(span_notice("[user] examines [src]'s [parse_zone(choice)]."))

	var/obj/item/bodypart/examined_part = get_bodypart(choice)
	if(examined_part)
		examination += examined_part.check_for_injuries(user, advanced)
	else
		examination += span_info("☼ [capitalize(parse_zone(choice))]: <span class='deadsay'><B>MISSING</B></span>")
	examination += "ø ------------ ø</span>"
	if(!silent)
		to_chat(user, examination.Join("\n"))
	return examination

/mob/living/carbon/human/proc/get_temperature_state()

	var/atom/movable/screen/temperature/T = hud_used.temperature
	if(!T)
		return TEMP_STATE_NORMAL

	switch(T.icon_state)
		if("tempverycold") return TEMP_STATE_VERY_COLD
		if("tempcold") return TEMP_STATE_COLD
		if("tempnormal") return TEMP_STATE_NORMAL
		if("temphot") return TEMP_STATE_HOT
		if("tempveryhot") return TEMP_STATE_VERY_HOT

	return TEMP_STATE_NORMAL

/mob/living/carbon/human/proc/check_temperature_state(mob/user = src, silent = FALSE)

	var/list/examination = list("<span class='info'>ø ------------ ø")

	var/m1
	if(user == src)
		m1 = "I am"
		examination += span_notice("Let's see how my body temperature feels.")
	else
		m1 = "[p_they(TRUE)] [p_are()]"
		examination += span_notice("Let's see how [src]'s temperature looks.")

	// Get temperature state
	var/temp_state = get_temperature_state()

	switch(temp_state)

		if(TEMP_STATE_VERY_COLD)
			examination += span_danger("<B>[m1] extremely cold!</B>")
			examination += span_biginfo("- Severe shivering")
			examination += span_biginfo("- Movement speed reduced")
			examination += span_biginfo("- Constitution reduced")
			examination += span_danger("- Risk of frostbite after prolonged exposure")

		if(TEMP_STATE_COLD)
			examination += span_danger("[m1] cold.")
			examination += span_biginfo("- Hunger increases faster")
			examination += span_biginfo("- Occasional shivering")

		if(TEMP_STATE_NORMAL)
			examination += span_biginfo("[m1] at a comfortable temperature.")

		if(TEMP_STATE_HOT)
			examination += span_danger("[m1] hot.")
			examination += span_biginfo("- Thirst increases faster")
			examination += span_biginfo("- Occasional sweating")

		if(TEMP_STATE_VERY_HOT)
			examination += span_danger("<B>[m1] extremely hot!</B>")
			examination += span_biginfo("- Actions take more stamina")
			examination += span_biginfo("- Stamina recovery takes twice as long")
			examination += span_danger("- Risk of heatstroke after prolonged exposure")

	var/turf/open/floor/F = loc
	if(isfloorturf(F) && F.heat)
		examination += span_biginfo("It is warm here. It refreshes and heals me.")

	examination += "ø ------------ ø</span>"

	if(!silent)
		to_chat(user, examination.Join("\n"))

	return examination

/mob/living/carbon/human/damage_clothes(damage_amount, damage_type = BRUTE, damage_flag = 0, def_zone)
	if(damage_type != BRUTE && damage_type != BURN)
		return
	damage_amount *= 0.5 //0.5 multiplier for balance reason, we don't want clothes to be too easily destroyed
	var/list/torn_items = list()

	//HEAD//
	if(!def_zone || def_zone == BODY_ZONE_HEAD)
		var/obj/item/clothing/head_clothes = null
		if(glasses)
			head_clothes = glasses
		if(wear_mask)
			head_clothes = wear_mask
		if(wear_neck)
			head_clothes = wear_neck
		if(head)
			head_clothes = head
		if(head_clothes)
			torn_items += head_clothes
		else if(ears)
			torn_items += ears

	//CHEST//
	if(!def_zone || def_zone == BODY_ZONE_CHEST)
		var/obj/item/clothing/chest_clothes = null
		if(wear_pants)
			chest_clothes = wear_pants
		if(wear_armor)
			chest_clothes = wear_armor
		if(chest_clothes)
			torn_items += chest_clothes

	//ARMS & HANDS//
	if(!def_zone || def_zone == BODY_ZONE_L_ARM || def_zone == BODY_ZONE_R_ARM)
		var/obj/item/clothing/arm_clothes = null
		if(gloves)
			arm_clothes = gloves
		if(wear_pants && ((wear_pants.body_parts_covered & HANDS) || (wear_pants.body_parts_covered & ARMS)))
			arm_clothes = wear_pants
		if(wear_armor && ((wear_armor.body_parts_covered & HANDS) || (wear_armor.body_parts_covered & ARMS)))
			arm_clothes = wear_armor
		if(arm_clothes)
			torn_items |= arm_clothes

	//LEGS & FEET//
	if(!def_zone || def_zone == BODY_ZONE_L_LEG || def_zone == BODY_ZONE_R_LEG)
		var/obj/item/clothing/leg_clothes = null
		if(shoes)
			leg_clothes = shoes
		if(wear_pants && ((wear_pants.body_parts_covered & FEET) || (wear_pants.body_parts_covered & LEGS)))
			leg_clothes = wear_pants
		if(wear_armor && ((wear_armor.body_parts_covered & FEET) || (wear_armor.body_parts_covered & LEGS)))
			leg_clothes = wear_armor
		if(leg_clothes)
			torn_items |= leg_clothes

	for(var/obj/item/I as anything in torn_items)
		I.take_damage(damage_amount, damage_type, damage_flag, 0)

/// Helper proc that returns the worn item ref that has the highest rating covering the def_zone (targeted zone) for the d_type (damage type)
/mob/living/carbon/human/proc/get_best_worn_armor(def_zone, d_type, obj/item/clothing/excluded_armor = null)
	var/protection = 0
	var/obj/item/clothing/used
	if(def_zone == BODY_ZONE_TAUR)
		def_zone = pick(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)
	else if(get_taur_tail())
		switch(def_zone)
			if(BODY_ZONE_PRECISE_L_FOOT)
				def_zone = BODY_ZONE_L_LEG
			if(BODY_ZONE_PRECISE_R_FOOT)
				def_zone = BODY_ZONE_R_LEG
	var/list/body_parts = list(skin_armor, head, wear_mask, wear_wrists, gloves, wear_neck, cloak, wear_armor, wear_shirt, shoes, wear_pants, backr, backl, belt, s_store, glasses, ears, wear_ring) //Everything but pockets. Pockets are l_store and r_store. (if pockets were allowed, putting something armored, gloves or hats for example, would double up on the armor)
	for(var/bp in body_parts)
		if(!bp)
			continue
		if(bp && istype(bp, /obj/item/clothing))
			var/obj/item/clothing/C = bp
			if(excluded_armor && C == excluded_armor)
				continue
			if(zone2covered(def_zone, C.body_parts_covered_dynamic))
				if(C.max_integrity)
					if(C.obj_integrity <= 0 || C.obj_broken)
						continue
				var/val = C.armor.getRating(d_type)
				if(val > 0)
					if(val > protection)
						protection = val
						used = C
	return used

/mob/living/carbon/human/clear_active_hit_context()
	active_hit_context = null

/mob/living/carbon/human/proc/get_valid_active_hit_context(def_zone = null)
	if(!active_hit_context)
		return null
	if(active_hit_context.world_time != world.time)
		clear_active_hit_context()
		return null
	if(def_zone && active_hit_context.hit_zone)
		var/norm_req = isbodypart(def_zone) ? def_zone:body_zone : check_zone(def_zone)
		var/norm_ctx = check_zone(active_hit_context.hit_zone)
		if(norm_req != BODY_ZONE_TAUR && norm_ctx != BODY_ZONE_TAUR && norm_req != norm_ctx)
			return null
	return active_hit_context

/proc/normalize_realistic_armor_rating(val, d_type)
	if(val <= 0)
		return 0
	if(d_type == "magic" || val > 5)
		return val
	if(d_type == "slash" || d_type == "stab" || d_type == "piercing")
		switch(val)
			if(1)
				return 20
			if(2)
				return 45
			if(3)
				return 75
			if(4)
				return 95
			if(5)
				return 100
	switch(val)
		if(1)
			return 20
		if(2)
			return 40
		if(3)
			return 60
		if(4)
			return 80
		if(5)
			return 95
	return val

/proc/normalize_realistic_ap(ap)
	if(ap <= 0 || ap > 4)
		return ap
	switch(ap)
		if(1)
			return 15
		if(2)
			return 30
		if(3)
			return 50
		if(4)
			return 70
	return ap

/mob/living/carbon/human/proc/get_layered_armor(def_zone, d_type)
	if(isbodypart(def_zone))
		var/obj/item/bodypart/CBP = def_zone
		def_zone = CBP.body_zone
	if(def_zone == BODY_ZONE_TAUR)
		def_zone = pick(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)

	var/list/outer_slots = list(head, wear_mask, wear_armor, wear_pants, wear_wrists, gloves, shoes, cloak, backr, backl, belt, s_store, glasses, ears, wear_ring)
	var/list/inner_slots = list(wear_neck, wear_shirt, skin_armor)

	var/obj/item/clothing/outer = null
	var/outer_best_rigidity = -1
	var/outer_best_rating = -1
	var/obj/item/clothing/demoted_from_ward = null
	var/demoted_ward_rigidity = -1
	var/demoted_ward_rating = -1
	var/is_magic_lookup = (d_type == "magic")
	for(var/bp in outer_slots)
		if(!istype(bp, /obj/item/clothing))
			continue
		var/obj/item/clothing/C = bp
		if(!zone2covered(def_zone, C.body_parts_covered_dynamic))
			continue
		if(C.max_integrity && C.obj_integrity <= 0)
			continue
		var/rig = C.get_armor_rigidity()
		var/val = C.armor ? normalize_realistic_armor_rating(C.armor.getRating(d_type), d_type) : 0
		if(is_magic_lookup)
			if(val <= 0)
				continue
			if(val > outer_best_rating || (val == outer_best_rating && rig > outer_best_rigidity))
				outer_best_rigidity = rig
				outer_best_rating = val
				outer = C
			continue
		if(rig <= ARMOR_RIGIDITY_NONE && val <= 0)
			continue
		if(C.is_magical_ward)
			if(val <= 0)
				continue
			if(!outer || (outer_best_rigidity < ARMOR_RIGIDITY_MAILLE && val > outer_best_rating))
				if(outer && !outer.is_magical_ward)
					demoted_from_ward = outer
					demoted_ward_rigidity = outer_best_rigidity
					demoted_ward_rating = outer_best_rating
				outer_best_rigidity = rig
				outer_best_rating = val
				outer = C
			continue
		if(rig > outer_best_rigidity || (rig == outer_best_rigidity && val > outer_best_rating))
			outer_best_rigidity = rig
			outer_best_rating = val
			outer = C

	var/obj/item/clothing/under = null
	var/under_best_rigidity = -1
	var/under_best_rating = -1
	var/obj/item/clothing/second_under = null
	var/second_best_rigidity = -1
	var/second_best_rating = -1
	for(var/bp in inner_slots)
		if(!istype(bp, /obj/item/clothing))
			continue
		var/obj/item/clothing/C = bp
		if(C == outer)
			continue
		if(!zone2covered(def_zone, C.body_parts_covered_dynamic))
			continue
		if(C.max_integrity && C.obj_integrity <= 0)
			continue
		var/rig = C.get_armor_rigidity()
		var/val = C.armor ? normalize_realistic_armor_rating(C.armor.getRating(d_type), d_type) : 0
		if(is_magic_lookup)
			if(val <= 0)
				continue
			if(val > under_best_rating || (val == under_best_rating && rig > under_best_rigidity))
				second_under = under
				second_best_rigidity = under_best_rigidity
				second_best_rating = under_best_rating
				under = C
				under_best_rigidity = rig
				under_best_rating = val
			else if(val > second_best_rating || (val == second_best_rating && rig > second_best_rigidity))
				second_under = C
				second_best_rigidity = rig
				second_best_rating = val
			continue
		if(rig <= ARMOR_RIGIDITY_NONE && val <= 0)
			continue
		if(rig > under_best_rigidity || (rig == under_best_rigidity && val > under_best_rating))
			second_under = under
			second_best_rigidity = under_best_rigidity
			second_best_rating = under_best_rating
			under = C
			under_best_rigidity = rig
			under_best_rating = val
		else if(rig > second_best_rigidity || (rig == second_best_rigidity && val > second_best_rating))
			second_under = C
			second_best_rigidity = rig
			second_best_rating = val

	if(!is_magic_lookup && demoted_from_ward && demoted_from_ward != outer)
		if(demoted_ward_rigidity > under_best_rigidity || (demoted_ward_rigidity == under_best_rigidity && demoted_ward_rating > under_best_rating))
			second_under = under
			second_best_rigidity = under_best_rigidity
			second_best_rating = under_best_rating
			under = demoted_from_ward
			under_best_rigidity = demoted_ward_rigidity
			under_best_rating = demoted_ward_rating
		else if(demoted_ward_rigidity > second_best_rigidity || (demoted_ward_rigidity == second_best_rigidity && demoted_ward_rating > second_best_rating))
			second_under = demoted_from_ward
			second_best_rigidity = demoted_ward_rigidity
			second_best_rating = demoted_ward_rating

	if(!outer && under)
		outer = under
		under = second_under
	else if(!is_magic_lookup && outer && under && ARMOR_IS_METALLIC(under_best_rigidity) && !ARMOR_IS_METALLIC(outer_best_rigidity))
		var/obj/item/clothing/demoted_outer = outer
		outer = under
		under = (second_under && (second_best_rigidity > outer_best_rigidity || (second_best_rigidity == outer_best_rigidity && second_best_rating > outer_best_rating))) ? second_under : demoted_outer

	return list("outer" = outer, "under" = under)

/proc/is_attack_from_behind(mob/living/attacker, mob/living/defender)
	if(!istype(attacker) || !istype(defender) || attacker == defender || get_dist(attacker, defender) == 0)
		return FALSE
	if(defender.dir & (defender.dir - 1))
		return (defender.dir == turn(get_dir(defender, attacker), 180))
	return !!defender.BehindAtom(attacker, defender.dir)

/proc/is_charge_attack(mob/living/attacker, datum/intent/used_intent)
	if(!istype(attacker))
		return FALSE
	if(istype(used_intent, /datum/intent/lance))
		return TRUE
	if(attacker.buckled && isliving(attacker.buckled))
		var/mob/living/mount = attacker.buckled
		if(mount.m_intent == MOVE_INTENT_RUN)
			return TRUE
	if(attacker.m_intent == MOVE_INTENT_RUN && attacker.sprinted_tiles >= 2 && attacker.dir == attacker.sprint_dir && (world.time - attacker.last_sprint_move) <= 1.2 SECONDS)
		return TRUE
	return FALSE

/proc/is_counterattack_active(mob/living/attacker, mob/living/defender)
	if(!istype(attacker) || !istype(defender))
		return FALSE
	if(world.time <= attacker.counterattack_window_until && attacker.counterattack_target_ref?.resolve() == defender)
		return TRUE
	if(defender.has_status_effect(/datum/status_effect/debuff/riposted) || defender.has_status_effect(/datum/status_effect/debuff/exposed))
		return TRUE
	return FALSE

/proc/is_aimed_strike_attack(mob/living/attacker, is_aimed_override = FALSE, obj/item/used_weapon = null, datum/intent/used_intent = null)
	if(is_aimed_override)
		return TRUE
	if(istype(attacker) && attacker.aimed_strike_executing)
		return TRUE
	if(istype(attacker) && istype(attacker.rmb_intent, /datum/rmb_intent/aimed))
		if(!istype(used_weapon) || istype(used_weapon, /obj/projectile))
			return FALSE
		if(!istype(used_intent) || used_intent.unarmed)
			return FALSE
		if(!used_weapon.can_aimed_strike(used_intent))
			return FALSE
		return TRUE
	return FALSE

/proc/is_plate_piercing_exception(d_type, armor_penetration, blade_dulling, obj/item/used_weapon, mob/living/attacker, datum/intent/used_intent)
	if(!(d_type in list("stab", "piercing")))
		return FALSE
	if(blade_dulling == BCLASS_BLUNT || armor_penetration <= BLUNT_DEFAULT_PENFACTOR)
		return FALSE
	if(istype(used_weapon, /obj/projectile/energy/airblade) && armor_penetration >= 50)
		return TRUE
	if(istype(used_weapon, /obj/projectile/bullet/reusable/heavy_bolt))
		return TRUE
	if(istype(used_weapon, /obj/projectile))
		var/obj/projectile/P = used_weapon
		if(P.woundclass != BCLASS_BLUNT && P.armor_penetration >= 75)
			return TRUE
	if(istype(used_intent, /datum/intent/lance) || istype(used_intent, /datum/intent/spear/thrust) || (istype(used_weapon, /obj/item/rogueweapon/spear) && d_type == "stab"))
		if(is_charge_attack(attacker, used_intent))
			return TRUE
	return FALSE

/mob/living/carbon/human/proc/calculate_gap_chance(def_zone, d_type, outer_rigidity, mob/living/attacker = null, obj/item/used_weapon = null, datum/intent/used_intent = null, is_aimed_override = FALSE, obj/item/clothing/outer_armor = null)
	if(d_type != "stab" && d_type != "piercing")
		return 0
	if(istype(used_weapon, /obj/projectile))
		var/obj/projectile/P = used_weapon
		if(P.woundclass == BCLASS_BLUNT)
			return 0
	if(outer_armor?.is_magical_ward)
		return 0
	if(outer_rigidity < ARMOR_RIGIDITY_REINFORCED_LEATHER)
		return 0
	if(isbodypart(def_zone))
		var/obj/item/bodypart/CBP = def_zone
		def_zone = CBP.body_zone

	var/rigidity_mult = 1.0
	if(outer_rigidity == ARMOR_RIGIDITY_REINFORCED_LEATHER)
		if(outer_armor?.seamless_hide)
			return 0
		rigidity_mult = outer_armor?.has_metal_reinforcement ? 0.30 : 0.25
	else if(outer_rigidity < ARMOR_RIGIDITY_PLATE)
		rigidity_mult = 0.5
	var/base_gap = 5
	switch(def_zone)
		if(BODY_ZONE_CHEST)
			base_gap = 4
		if(BODY_ZONE_PRECISE_STOMACH)
			base_gap = 5
		if(BODY_ZONE_HEAD, BODY_ZONE_PRECISE_SKULL, BODY_ZONE_PRECISE_EARS)
			base_gap = 6
		if(BODY_ZONE_L_ARM, BODY_ZONE_R_ARM, BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)
			base_gap = 8
		if(BODY_ZONE_PRECISE_GROIN, BODY_ZONE_PRECISE_L_HAND, BODY_ZONE_PRECISE_R_HAND, BODY_ZONE_PRECISE_L_FOOT, BODY_ZONE_PRECISE_R_FOOT)
			base_gap = 10
		if(BODY_ZONE_PRECISE_R_EYE, BODY_ZONE_PRECISE_L_EYE, BODY_ZONE_PRECISE_NOSE, BODY_ZONE_PRECISE_MOUTH)
			base_gap = 12
		if(BODY_ZONE_PRECISE_NECK)
			base_gap = 15

	var/total = base_gap * rigidity_mult
	if(istype(used_weapon))
		total += used_weapon.gap_bonus
	if(istype(used_intent))
		total += used_intent.gap_bonus
		if(used_intent.blade_class == BCLASS_HALFSWORD && !used_intent.gap_bonus)
			total += 15

	var/grab_bonus = 0
	if(pulledby)
		grab_bonus = max(grab_bonus, (pulledby.grab_state >= GRAB_AGGRESSIVE) ? 30 : 15)
	if(istype(attacker) && attacker.pulling == src)
		grab_bonus = max(grab_bonus, (attacker.grab_state >= GRAB_AGGRESSIVE) ? 30 : 15)
	total += grab_bonus

	if(!(mobility_flags & MOBILITY_STAND))
		total += 25
	if(incapacitated() || IsStun() || IsImmobilized() || IsOffBalanced() || stat >= UNCONSCIOUS)
		total += 25
	if(stamina >= max_stamina || energy <= 0)
		total += 20
	if(is_attack_from_behind(attacker, src))
		total += 20
	if(is_counterattack_active(attacker, src))
		total += 20
	if(is_aimed_strike_attack(attacker, is_aimed_override, used_weapon, used_intent))
		var/aimed_gap_bonus = 15 + get_aimed_strike_scaling(attacker, src, used_weapon?.associated_skill, used_weapon)
		total += CLAMP(aimed_gap_bonus, 5, 45)

	return CLAMP(round(total), 0, 90)

/mob/living/carbon/human/proc/apply_realistic_armor_wear(obj/item/clothing/armor_piece, intdamage, d_type, obj/item/used_weapon = null, consume_debuff = TRUE)
	if(!armor_piece || intdamage <= 0)
		return
	if(d_type == "blunt" && armor_piece.armor?.getRating("blunt") > 0)
		var/bluntrating = armor_piece.armor.getRating("blunt")
		intdamage -= intdamage * ((bluntrating / 2) / 100)
	if(istype(used_weapon) && used_weapon.is_silver && ((armor_piece.smeltresult in list(/obj/item/ingot/aaslag, /obj/item/ingot/decrepit, /obj/item/ingot/gilbranze)) || armor_piece.GetComponent(/datum/component/cursed_item)))
		var/datum/component/silverbless/bless = used_weapon.GetComponent(/datum/component/silverbless)
		if(bless?.is_blessed)
			intdamage = round(intdamage * bless.cursed_item_intdamage)
	if(consume_debuff)
		if(has_status_effect(/datum/status_effect/debuff/exposed))
			intdamage *= EXPOSED_INTEG_MOD
			playsound(src, 'sound/combat/exposed_pop.ogg', 100, TRUE)
			visible_message(span_biginfo("[src] suffers a savage hit to their armor while exposed, sending them reeling!"))
			remove_status_effect(/datum/status_effect/debuff/exposed)
			emote("pain", forced = TRUE)
		else if(has_status_effect(/datum/status_effect/debuff/vulnerable))
			intdamage *= VULN_INTEG_MOD
			playsound(src, 'sound/combat/vulnerable_pop.ogg', 100, TRUE)
			visible_message(span_biginfo("[src] is struck while vulnerable, leaving a dent in their armor!"))
			remove_status_effect(/datum/status_effect/debuff/vulnerable)
			emote("groan", forced = TRUE)
	armor_piece.take_damage(intdamage, damage_flag = d_type, sound_effect = FALSE, armor_penetration = 100)

/mob/living/carbon/human/proc/play_realistic_armor_sound(sound_key, blade_dulling, obj/item/clothing/outer_armor, obj/item/clothing/under_armor)
	switch(sound_key)
		if("plate_clang")
			playsound(loc, get_armor_sound(PLATEHIT, blade_dulling), 100)
			if(under_armor && under_armor.get_armor_rigidity() == ARMOR_RIGIDITY_GAMBESON)
				playsound(loc, get_armor_sound(SOFTUNDERHIT, BCLASS_BLUNT), 45)
		if("plate_stab")
			playsound(loc, get_armor_sound(PLATEHIT, BCLASS_STAB), 100)
		if("plate_blunt")
			playsound(loc, get_armor_sound(PLATEHIT, BCLASS_BLUNT), 100)
		if("plate_padded_blunt")
			playsound(loc, get_armor_sound(PLATEHIT, BCLASS_BLUNT), 85)
			playsound(loc, get_armor_sound(SOFTUNDERHIT, BCLASS_BLUNT), 75)
		if("padded_thud")
			playsound(loc, get_armor_sound(SOFTUNDERHIT, BCLASS_BLUNT), 100)
		if("gap_hit_armor")
			if(under_armor?.blocksound)
				playsound(loc, get_armor_sound(under_armor.blocksound, blade_dulling), 100)
			else
				playsound(loc, get_armor_sound(SOFTHIT, blade_dulling), 100)
		if("gap_hit_flesh")
			return
		else
			if(outer_armor?.is_magical_ward)
				playsound(loc, 'sound/magic/magic_nulled.ogg', 35, TRUE)
			else if(outer_armor?.blocksound)
				playsound(loc, get_armor_sound(outer_armor.blocksound, blade_dulling), 100)

/mob/living/carbon/human/proc/resolve_realistic_armor_hit(def_zone, d_type, damage, armor_penetration = 0, blade_dulling = null, peeldivisor = 0, intdamfactor = 1, obj/item/used_weapon = null, mob/living/attacker = null, datum/intent/used_intent = null, is_aimed_override = FALSE, force_gap = null)
	if(isbodypart(def_zone))
		var/obj/item/bodypart/CBP = def_zone
		def_zone = CBP.body_zone
	if(!blade_dulling)
		if(istype(used_weapon, /obj/projectile))
			var/obj/projectile/P = used_weapon
			blade_dulling = P.woundclass ? P.woundclass : ((d_type == "piercing") ? BCLASS_STAB : BCLASS_BLUNT)
		else
			blade_dulling = (d_type == "piercing") ? BCLASS_STAB : BCLASS_BLUNT
	if(d_type == "piercing" && blade_dulling == BCLASS_BLUNT)
		d_type = "blunt"
	armor_penetration = normalize_realistic_ap(armor_penetration)

	var/list/layers = get_layered_armor(def_zone, d_type)
	var/obj/item/clothing/outer = layers["outer"]
	var/obj/item/clothing/under = layers["under"]

	if(!last_hit_context)
		last_hit_context = new /datum/realistic_hit_context()
	var/datum/realistic_hit_context/ctx = last_hit_context
	ctx.reset(def_zone, d_type, damage)
	ctx.outer_armor_ref = outer ? WEAKREF(outer) : null
	ctx.under_armor_ref = under ? WEAKREF(under) : null
	ctx.outer_rigidity = outer ? outer.get_armor_rigidity() : ARMOR_RIGIDITY_NONE
	ctx.under_rigidity = under ? under.get_armor_rigidity() : ARMOR_RIGIDITY_NONE
	ctx.is_prone_target = !(mobility_flags & MOBILITY_STAND)
	ctx.is_backstab = is_attack_from_behind(attacker, src)
	ctx.is_charge = is_charge_attack(attacker, used_intent)
	ctx.is_counterattack = is_counterattack_active(attacker, src)
	ctx.is_aimed_strike = is_aimed_strike_attack(attacker, is_aimed_override, used_weapon, used_intent)
	ctx.is_plate_hit = ARMOR_IS_RIGID(ctx.outer_rigidity)
	ctx.is_ward_hit = (outer?.is_magical_ward || d_type == "magic") ? TRUE : FALSE
	active_hit_context = ctx

	var/physiology_armor = physiology ? physiology.armor.getRating(d_type) : 0

	// Case M: Magic damage resolution (slot-ranked by magic rating, thermal/Bronze, lightning conductivity)
	if(d_type == "magic")
		var/outer_magic = outer?.armor ? outer.armor.getRating("magic") : 0
		var/under_magic = under?.armor ? under.armor.getRating("magic") : 0
		var/magic_prot = min(90, outer_magic + round(under_magic * 0.5))

		if(istype(used_weapon, /obj/projectile/magic/aoe/fireball) || istype(used_weapon, /obj/projectile/magic/astratablast))
			ctx.effective_d_type = "burn"
			var/obj/item/clothing/fire_item = get_best_worn_armor(def_zone, "fire")
			var/fire_prot = fire_item?.armor ? normalize_realistic_armor_rating(fire_item.armor.getRating("fire"), "fire") : 0
			var/list/phys_layers = get_layered_armor(def_zone, "blunt")
			var/obj/item/clothing/phys_outer = phys_layers["outer"]
			var/obj/item/clothing/phys_under = phys_layers["under"]
			var/gambeson_bonus = 0
			if(phys_outer?.get_armor_rigidity() == ARMOR_RIGIDITY_GAMBESON || phys_under?.get_armor_rigidity() == ARMOR_RIGIDITY_GAMBESON)
				gambeson_bonus = 15
			else if(phys_outer && ARMOR_IS_METALLIC(phys_outer.get_armor_rigidity()) && (!phys_under || phys_under.get_armor_rigidity() == ARMOR_RIGIDITY_NONE))
				if(!HAS_TRAIT(src, TRAIT_INFINITE_STAMINA))
					ctx.stamina_drain = max(1, round(damage * 0.15))
					stamina_add(ctx.stamina_drain)
			magic_prot = max(magic_prot, min(85, fire_prot + gambeson_bonus))
		else if(istype(used_weapon, /obj/projectile/magic/lightning) || istype(used_weapon, /obj/projectile/magic/bloodlightning))
			ctx.effective_d_type = "lightning"
			ctx.conductivity_mult = get_realistic_shock_conductivity(def_zone)
			ctx.stamina_drain = max(2, round(damage * LIGHTNING_STAMINA_DRAIN_RATIO * ctx.conductivity_mult))
			if(!HAS_TRAIT(src, TRAIT_INFINITE_STAMINA))
				stamina_add(ctx.stamina_drain)
			if(ctx.conductivity_mult < 1.0)
				magic_prot = min(90, magic_prot + round(max(0, damage - magic_prot) * (1.0 - ctx.conductivity_mult)))
			else if(ctx.conductivity_mult > 1.0)
				ctx.feedback_msg = " <span class='warning'>Lightning arcs violently through the unpadded metal!</span>"
		else if(istype(used_weapon, /obj/projectile/magic/frostbolt))
			ctx.effective_d_type = "cold"

		if(outer && outer_magic > 0)
			apply_realistic_armor_wear(outer, max(1, round(damage * 0.35)) * intdamfactor, d_type, used_weapon, TRUE)
		if(under && under_magic > 0 && outer_magic < 100)
			apply_realistic_armor_wear(under, max(1, round(damage * 0.20)) * intdamfactor, d_type, used_weapon, FALSE)

		// Compare with the already resolved ward, heat or insulation block.
		// Mundane hides have no flat magic rating and never displace a ward.
		if(istype(wear_armor, /obj/item/clothing/suit/roguetown/armor/leather))
			var/obj/item/clothing/suit/roguetown/armor/leather/hide = wear_armor
			if(zone2covered(def_zone, hide.body_parts_covered_dynamic))
				var/hide_block = min(90, round(damage * hide.get_hide_magic_resist() / 100, 0.5))
				if(hide_block > magic_prot)
					magic_prot = hide_block
					ctx.feedback_msg = " <span class='notice'>The hide muffles the arcane impact!</span>"

		if(outer?.is_magical_ward || magic_prot > 0)
			playsound(loc, 'sound/magic/magic_nulled.ogg', 40, TRUE)
			if(!ctx.feedback_msg)
				ctx.feedback_msg = " <span class='notice'>The ward absorbs part of the arcane blow!</span>"
		if(ctx.feedback_msg)
			next_attack_msg += ctx.feedback_msg
		ctx.armor_block = magic_prot + physiology_armor
		return ctx.armor_block

	// Case A: Unarmored
	if(!outer && !under)
		ctx.is_bare_flesh = TRUE
		ctx.armor_block = physiology_armor
		return ctx.armor_block

	var/padding_damp = 1.0
	if(ctx.under_rigidity == ARMOR_RIGIDITY_GAMBESON)
		padding_damp = 0.45
	else if(ARMOR_IS_THICK_LEATHER(ctx.under_rigidity))
		padding_damp = 0.60
	else if(ctx.under_rigidity == ARMOR_RIGIDITY_MAILLE || ctx.under_rigidity == ARMOR_RIGIDITY_CLOTH_LEATHER)
		padding_damp = 0.75

	// Only the covering plate suit gets this benefit. Wards, other rigid
	// gear and non-rigid variants of /plate keep their own profiles.
	var/impact_mult = 1
	if(ARMOR_IS_RIGID(ctx.outer_rigidity) && istype(outer, /obj/item/clothing/suit/roguetown/armor/plate) && !outer.is_magical_ward)
		var/obj/item/clothing/suit/roguetown/armor/plate/suit = outer
		impact_mult = suit.plate_impact_mult
	var/fatigue_mult = (1 + impact_mult) * 0.5

	// Case B: Slash against solid plate/brigandine
	if(d_type == "slash" && ARMOR_IS_RIGID(ctx.outer_rigidity))
		if(istype(used_weapon, /obj/projectile/energy/airblade))
			var/under_slash = under?.armor ? under.armor.getRating("slash") : 0
			apply_realistic_armor_wear(outer, max(damage * 0.35, 1) * intdamfactor, d_type, used_weapon, TRUE)
			if(under)
				apply_realistic_armor_wear(under, max(damage * 0.20, 1) * intdamfactor, d_type, used_weapon, FALSE)
			ctx.armor_block = round(damage * 0.5) + round(under_slash * 0.25) + physiology_armor
			ctx.feedback_msg = " <span class='warning'>The arcyne blade shears partially through the steel!</span>"
			next_attack_msg += ctx.feedback_msg
			return ctx.armor_block
		ctx.armor_block = max(100, damage + 100) + physiology_armor
		ctx.effective_d_type = "blunt"
		var/raw_kinetic = damage * 0.25 * padding_damp
		ctx.converted_blunt_damage = (raw_kinetic >= 1.5) ? round(raw_kinetic * impact_mult, 0.5) : 0
		ctx.stamina_drain = max(1, round(damage * 0.30 * padding_damp * fatigue_mult, 1))
		stamina_add(ctx.stamina_drain)
		apply_realistic_armor_wear(outer, max(damage * 0.2, 1) * intdamfactor, d_type, used_weapon, TRUE)
		ctx.hit_sound_override = "plate_clang"
		ctx.feedback_msg = (ctx.under_rigidity == ARMOR_RIGIDITY_GAMBESON) \
			? " <span class='warning'>The blade clangs off the plate, sending a dull shock through the padding!</span>" \
			: " <span class='warning'>The blade clangs off the plate, sending a heavy jolt through the steel!</span>"
		play_realistic_armor_sound(ctx.hit_sound_override, blade_dulling, outer, under)
		next_attack_msg += ctx.feedback_msg
		return ctx.armor_block

	// Case B2: Slash glancing against Thick / Reinforced Leather
	if(d_type == "slash" && ARMOR_IS_THICK_LEATHER(ctx.outer_rigidity) && !istype(used_weapon, /obj/projectile/energy/airblade))
		var/outer_slash = outer?.armor ? normalize_realistic_armor_rating(outer.armor.getRating("slash"), "slash") : 0
		var/chop_penalty = (blade_dulling == BCLASS_CHOP) ? 10 : 0
		var/tier_bonus = (ctx.outer_rigidity == ARMOR_RIGIDITY_REINFORCED_LEATHER) ? 15 : 5
		var/glance_thresh = outer_slash + tier_bonus - chop_penalty
		if((damage + max(armor_penetration, 0)) <= glance_thresh)
			ctx.armor_block = max(100, damage + 100) + physiology_armor
			ctx.effective_d_type = "blunt"
			var/mult = (ctx.outer_rigidity == ARMOR_RIGIDITY_REINFORCED_LEATHER) ? 0.18 : 0.22
			var/raw_kinetic = damage * mult * padding_damp
			ctx.converted_blunt_damage = (raw_kinetic >= 1.5) ? round(raw_kinetic, 0.5) : 0
			ctx.stamina_drain = max(1, round(damage * mult * padding_damp, 1))
			if(!HAS_TRAIT(src, TRAIT_INFINITE_STAMINA))
				stamina_add(ctx.stamina_drain)
			apply_realistic_armor_wear(outer, max(damage * 0.25, 1) * intdamfactor, d_type, used_weapon, TRUE)
			ctx.hit_sound_override = "padded_thud"
			ctx.feedback_msg = " <span class='warning'>The blade skids across the tough leather without cutting through!</span>"
			play_realistic_armor_sound(ctx.hit_sound_override, blade_dulling, outer, under)
			next_attack_msg += ctx.feedback_msg
			return ctx.armor_block

	// Case C: Stab / piercing against rigid plate, maille, or reinforced leather (gap roll & plate penetration exceptions)
	if((d_type == "stab" || d_type == "piercing") && blade_dulling != BCLASS_BLUNT && (ARMOR_IS_METALLIC(ctx.outer_rigidity) || ctx.outer_rigidity == ARMOR_RIGIDITY_REINFORCED_LEATHER))
		ctx.gap_chance = calculate_gap_chance(def_zone, d_type, ctx.outer_rigidity, attacker, used_weapon, used_intent, ctx.is_aimed_strike, outer)
		var/gap_triggered = !isnull(force_gap) ? force_gap : (ctx.gap_chance > 0 && prob(ctx.gap_chance))
		if(gap_triggered)
			ctx.is_gap_hit = TRUE
			if(under)
				var/under_prot = under.armor ? normalize_realistic_armor_rating(under.armor.getRating(d_type), d_type) : 0
				// A gap still tests the padding, with less coverage than a direct hit.
				if(ctx.under_rigidity == ARMOR_RIGIDITY_GAMBESON)
					under_prot = round(under_prot * 0.75)
				var/under_eff = max(0, under_prot - armor_penetration)
				var/under_int = damage
				if((damage + armor_penetration) > under_prot)
					under_int = max(under_prot - armor_penetration, damage * 0.4)
					if(armor_penetration >= under_prot)
						under_int = damage / 2
				apply_realistic_armor_wear(under, under_int * intdamfactor, d_type, used_weapon, (damage + armor_penetration) <= under_prot)
				ctx.armor_block = under_eff + physiology_armor
				ctx.hit_sound_override = "gap_hit_armor"
			else
				ctx.is_bare_flesh = TRUE
				ctx.armor_block = physiology_armor
				ctx.hit_sound_override = "gap_hit_flesh"
			ctx.feedback_msg = " <span class='danger'>The thrust slips through an armor gap!</span>"
			play_realistic_armor_sound(ctx.hit_sound_override, blade_dulling, outer, under)
			next_attack_msg += ctx.feedback_msg
			return ctx.armor_block

		if(ARMOR_IS_RIGID(ctx.outer_rigidity))
			if(is_plate_piercing_exception(d_type, armor_penetration, blade_dulling, used_weapon, attacker, used_intent))
				ctx.is_plate_penetration = TRUE
				var/outer_prot = outer.armor ? normalize_realistic_armor_rating(outer.armor.getRating(d_type), d_type) : 0
				var/outer_eff = max(0, outer_prot - max(armor_penetration, 0) - (d_type == "stab" ? 25 : 0))
				var/under_eff = 0
				if(under)
					var/under_prot = under.armor ? normalize_realistic_armor_rating(under.armor.getRating(d_type), d_type) : 0
					under_eff = max(0, round(under_prot * 0.5) - max(round(armor_penetration * 0.25), 0))
					apply_realistic_armor_wear(under, max(damage * 0.25, 1) * intdamfactor, d_type, used_weapon, FALSE)
				apply_realistic_armor_wear(outer, max(damage * 0.5, 1) * intdamfactor, d_type, used_weapon, FALSE)
				ctx.armor_block = outer_eff + under_eff + physiology_armor
				ctx.hit_sound_override = "plate_stab"
				ctx.feedback_msg = " <span class='userdanger'>The blow punches straight through the plate!</span>"
				play_realistic_armor_sound(ctx.hit_sound_override, blade_dulling, outer, under)
				next_attack_msg += ctx.feedback_msg
				return ctx.armor_block
			else
				ctx.armor_block = max(100, damage + 100) + physiology_armor
				ctx.stamina_drain = max(1, round(damage * 0.15 * padding_damp, 1))
				stamina_add(ctx.stamina_drain)
				apply_realistic_armor_wear(outer, max(damage * 0.15, 1) * intdamfactor, d_type, used_weapon, TRUE)
				ctx.hit_sound_override = "plate_stab"
				ctx.feedback_msg = " <span class='warning'>The point skids harmlessly off the plate!</span>"
				play_realistic_armor_sound(ctx.hit_sound_override, blade_dulling, outer, under)
				next_attack_msg += ctx.feedback_msg
				return ctx.armor_block

	// Case D: Blunt against any armor (bypasses BLUNT_DEFAULT_PENFACTOR = -100 lock)
	if(d_type == "blunt")
		ctx.effective_d_type = "blunt"
		var/base_trans = 0.75 * padding_damp
		switch(ctx.outer_rigidity)
			if(ARMOR_RIGIDITY_PLATE)
				base_trans = 0.50 * padding_damp * impact_mult
			if(ARMOR_RIGIDITY_MAILLE)
				base_trans = 0.70 * padding_damp
			if(ARMOR_RIGIDITY_REINFORCED_LEATHER)
				base_trans = (outer?.has_metal_reinforcement ? 0.48 : 0.42) * padding_damp
			if(ARMOR_RIGIDITY_THICK_LEATHER)
				base_trans = 0.55 * padding_damp
			if(ARMOR_RIGIDITY_GAMBESON)
				base_trans = 0.45
			if(ARMOR_RIGIDITY_CLOTH_LEATHER)
				base_trans = 0.75 * padding_damp
		var/outer_blunt = outer?.armor ? normalize_realistic_armor_rating(outer.armor.getRating("blunt"), "blunt") : 0
		var/rating_mult = 1 - (CLAMP(outer_blunt, 0, 100) / 400)
		var/trans_ratio = CLAMP(base_trans * rating_mult, 0.10, 0.90)
		var/trans_dam = max(1, round(damage * trans_ratio, 0.5))
		ctx.converted_blunt_damage = trans_dam
		ctx.armor_block = max(0, round(damage - trans_dam, 0.5)) + physiology_armor
		ctx.stamina_drain = max(1, round(damage * 0.40 * fatigue_mult * (ctx.outer_rigidity == ARMOR_RIGIDITY_GAMBESON ? 0.50 : padding_damp), 1))
		stamina_add(ctx.stamina_drain)
		if(outer)
			apply_realistic_armor_wear(outer, damage * intdamfactor, d_type, used_weapon, TRUE)
		if(under)
			apply_realistic_armor_wear(under, max(damage * 0.15, 1) * intdamfactor, d_type, used_weapon, FALSE)
		if(ctx.outer_rigidity == ARMOR_RIGIDITY_GAMBESON || ctx.under_rigidity == ARMOR_RIGIDITY_GAMBESON)
			ctx.hit_sound_override = ARMOR_IS_RIGID(ctx.outer_rigidity) ? "plate_padded_blunt" : "padded_thud"
			ctx.feedback_msg = " <span class='warning'>The padding muffles the impact into a dull thud!</span>"
		else if(ARMOR_IS_RIGID(ctx.outer_rigidity))
			ctx.hit_sound_override = "plate_blunt"
			ctx.feedback_msg = " <span class='warning'>The blow rings through the unpadded steel!</span>"
		play_realistic_armor_sound(ctx.hit_sound_override, blade_dulling, outer, under)
		if(ctx.feedback_msg)
			next_attack_msg += ctx.feedback_msg
		return ctx.armor_block

	// Case E: Slash/stab/piercing against non-plate (maille, gambeson, cloth/leather)
	var/outer_prot = outer?.armor ? normalize_realistic_armor_rating(outer.armor.getRating(d_type), d_type) : 0
	var/outer_eff = outer_prot
	if(outer_prot > 0 && armor_penetration)
		outer_eff = max(0, outer_prot - armor_penetration)
	var/outer_int = damage
	if((damage + armor_penetration) > outer_prot)
		outer_int = max(outer_prot - armor_penetration, damage * 0.4)
		if(armor_penetration >= outer_prot)
			outer_int = damage / 2
	if(outer)
		apply_realistic_armor_wear(outer, outer_int * intdamfactor, d_type, used_weapon, (damage + armor_penetration) <= outer_prot)

	var/under_eff = 0
	var/remaining = max(0, damage - outer_eff)
	if(under && remaining > 0)
		var/under_prot = under.armor ? normalize_realistic_armor_rating(under.armor.getRating(d_type), d_type) : 0
		var/under_ap = (armor_penetration > 0) ? round(armor_penetration * 0.5) : armor_penetration
		under_eff = under_prot
		if(under_prot > 0 && under_ap)
			under_eff = max(0, under_prot - under_ap)
		var/under_int = remaining
		if((remaining + under_ap) > under_prot)
			under_int = max(under_prot - under_ap, remaining * 0.4)
			if(under_ap >= under_prot)
				under_int = remaining / 2
		apply_realistic_armor_wear(under, under_int * intdamfactor, d_type, used_weapon, (remaining + under_ap) <= under_prot)
	else if(ctx.outer_rigidity == ARMOR_RIGIDITY_MAILLE && d_type == "slash")
		ctx.stamina_drain = max(1, round(damage * 0.15 * padding_damp, 1))
		stamina_add(ctx.stamina_drain)

	ctx.armor_block = outer_eff + under_eff + physiology_armor
	play_realistic_armor_sound(null, blade_dulling, outer, under)
	return ctx.armor_block

/mob/living/carbon/human/proc/get_heavy_armor_load()
	if(!REALISTIC_COMBAT_ENABLED || HAS_TRAIT(src, TRAIT_INFINITE_STAMINA) || stat == DEAD)
		return 0
	var/load = 0
	var/list/slot_weights = list(
		list(wear_armor, 3),
		list(wear_pants, 2),
		list(wear_shirt, 2),
		list(head, 1),
		list(shoes, 1),
		list(gloves, 0.5),
		list(wear_wrists, 0.5),
		list(wear_neck, 0.5),
	)
	for(var/list/entry as anything in slot_weights)
		var/obj/item/clothing/C = entry[1]
		if(!istype(C))
			continue
		if(C.max_integrity && C.obj_integrity <= 0)
			continue
		if(C.armor_class >= ARMOR_CLASS_HEAVY || C.get_armor_rigidity() >= ARMOR_RIGIDITY_PLATE)
			load += entry[2]
		else if(C.get_armor_rigidity() == ARMOR_RIGIDITY_REINFORCED_LEATHER)
			load += entry[2] * 0.25
	return load

/// Helper proc that returns the worn item ref that has the highest rating covering the def_zone (targeted zone) for the d_type (damage type)
/// Returns every intact worn item covering def_zone, ordered outermost to innermost. Value is the item's rating for d_type (may be 0).
/// Cloak and back slots are deliberately excluded: they are neither damaged nor counted for mitigation.
/mob/living/carbon/human/proc/get_ordered_coverage_layers(def_zone, d_type)
	var/list/layers = list()
	if(def_zone == BODY_ZONE_TAUR)
		def_zone = pick(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)
	else if(get_taur_tail())
		switch(def_zone)
			if(BODY_ZONE_PRECISE_L_FOOT)
				def_zone = BODY_ZONE_L_LEG
			if(BODY_ZONE_PRECISE_R_FOOT)
				def_zone = BODY_ZONE_R_LEG
	var/list/ordered_slots = list(wear_armor, head, wear_mask, glasses, ears, wear_neck, gloves, shoes, wear_wrists, wear_shirt, wear_pants, belt, s_store, wear_ring, skin_armor)
	for(var/obj/item/clothing/C in ordered_slots)
		if(!zone2covered(def_zone, C.body_parts_covered_dynamic))
			continue
		if(C.max_integrity && (C.obj_integrity <= 0 || C.obj_broken))
			continue
		layers[C] = C.armor.getRating(d_type)
	return layers

/mob/living/carbon/human/proc/get_best_worn_armor_layered(def_zone, d_type)
	if(def_zone == BODY_ZONE_TAUR)
		def_zone = pick(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)
	else if(get_taur_tail())
		switch(def_zone)
			if(BODY_ZONE_PRECISE_L_FOOT)
				def_zone = BODY_ZONE_L_LEG
			if(BODY_ZONE_PRECISE_R_FOOT)
				def_zone = BODY_ZONE_R_LEG
	var/list/body_parts = list(skin_armor, head, wear_mask, wear_wrists, gloves, wear_neck, cloak, wear_armor, wear_shirt, shoes, wear_pants, backr, backl, belt, s_store, glasses, ears, wear_ring) //Everything but pockets. Pockets are l_store and r_store. (if pockets were allowed, putting something armored, gloves or hats for example, would double up on the armor)
	var/list/used_armor = list()
	for(var/bp in body_parts)
		if(!bp)
			continue
		if(bp && istype(bp, /obj/item/clothing))
			var/obj/item/clothing/C = bp
			if(zone2covered(def_zone, C.body_parts_covered_dynamic))
				if(C.max_integrity)
					if(C.obj_integrity <= 0 || C.obj_broken)
						continue
				var/val = C.armor.getRating(d_type)
				// Fire/acid: any worn real-armor piece counts even at a 0 rating (blunt keeps its own rating gate), so it soaks
				// HP damage and takes integrity damage instead of letting it bypass. Plain cloth (no blunt/slash/stab/piercing rating)
				// and cosmetics (no max_integrity) stay excluded so they bypass instead of burning off. The stored rating is preserved as the value.
				if(val > 0 || ((d_type in ARMOR_DR_RESIST_TYPES) && C.max_integrity && C.has_armor_value()))
					used_armor[C] = val
	return used_armor

/mob/living/carbon/human/on_fire_stack(seconds_per_tick, datum/status_effect/fire_handler/fire_stacks/fire_handler)
	//SEND_SIGNAL(src, COMSIG_HUMAN_BURNING)
	burn_clothing(seconds_per_tick, fire_handler.stacks)
	var/no_protection = FALSE
	fire_handler.harm_human(seconds_per_tick, no_protection)

/**
 * Used by fire code to damage worn items.
 *
 * Arguments:
 * - seconds_per_tick
 * - times_fired
 * - stacks: Current amount of firestacks
 *
 */

/mob/living/carbon/human/proc/burn_clothing(seconds_per_tick, stacks)
	//the fire tries to damage the exposed clothes and items
	var/list/burning_items = list()
	var/list/obscured = check_obscured_slots(TRUE)
	//HEAD//

	if(glasses && !(SLOT_GLASSES in obscured))
		burning_items += glasses
	if(wear_mask && !(SLOT_WEAR_MASK in obscured))
		burning_items += wear_mask
	if(wear_neck && !(SLOT_NECK in obscured))
		burning_items += wear_neck
	if(head && !(SLOT_HEAD in obscured))
		burning_items += head

	//CHEST//
	if(wear_pants && !(SLOT_PANTS in obscured))
		burning_items += wear_pants
	if(wear_shirt && !(SLOT_SHIRT in obscured))
		burning_items += wear_shirt
	if(wear_armor && !(SLOT_ARMOR in obscured))
		burning_items += wear_armor

	//ARMS & HANDS//
	var/obj/item/clothing/arm_clothes = null
	if(gloves && !(SLOT_GLOVES in obscured))
		arm_clothes = gloves
	else if(wear_armor && ((wear_armor.body_parts_covered & HANDS) || (wear_armor.body_parts_covered & ARMS)))
		arm_clothes = wear_armor
	else if(wear_pants && ((wear_pants.body_parts_covered & HANDS) || (wear_pants.body_parts_covered & ARMS)))
		arm_clothes = wear_pants
	if(arm_clothes)
		burning_items |= arm_clothes

	//LEGS & FEET//
	var/obj/item/clothing/leg_clothes = null
	if(shoes && !(SLOT_SHOES in obscured))
		leg_clothes = shoes
	else if(wear_armor && ((wear_armor.body_parts_covered & FEET) || (wear_armor.body_parts_covered & LEGS)))
		leg_clothes = wear_armor
	else if(wear_pants && ((wear_pants.body_parts_covered & FEET) || (wear_pants.body_parts_covered & LEGS)))
		leg_clothes = wear_pants
	if(leg_clothes)
		burning_items |= leg_clothes

	for(var/X in burning_items)
		var/obj/item/I = X
		I.fire_act(stacks * 25 * seconds_per_tick) //damage taken is reduced to 2% of this value by fire_act()
