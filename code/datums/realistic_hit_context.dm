/// Transient structured context for realistic combat hit resolution (M2-M4).
/// Uses WEAKREF() for armor item references to avoid harddels.
/datum/realistic_hit_context
	var/hit_zone
	var/damage_type
	var/raw_damage = 0
	var/outer_rigidity = ARMOR_RIGIDITY_NONE
	var/under_rigidity = ARMOR_RIGIDITY_NONE
	var/datum/weakref/outer_armor_ref
	var/datum/weakref/under_armor_ref
	var/armor_block = 0
	var/effective_d_type
	var/converted_blunt_damage = 0
	var/stamina_drain = 0
	var/gap_chance = 0
	var/is_gap_hit = FALSE
	var/is_bare_flesh = FALSE
	var/is_plate_hit = FALSE
	var/is_plate_penetration = FALSE
	var/is_counterattack = FALSE
	var/is_charge = FALSE
	var/is_backstab = FALSE
	var/is_aimed_strike = FALSE
	var/is_prone_target = FALSE
	var/is_ward_hit = FALSE
	var/conductivity_mult = 1.0
	var/hit_sound_override = null
	var/feedback_msg = null
	var/world_time = 0

/datum/realistic_hit_context/Destroy()
	outer_armor_ref = null
	under_armor_ref = null
	return ..()

/datum/realistic_hit_context/proc/reset(zone, d_type, raw_dam = 0)
	hit_zone = zone
	damage_type = d_type
	raw_damage = raw_dam
	outer_rigidity = ARMOR_RIGIDITY_NONE
	under_rigidity = ARMOR_RIGIDITY_NONE
	outer_armor_ref = null
	under_armor_ref = null
	armor_block = 0
	effective_d_type = d_type
	converted_blunt_damage = 0
	stamina_drain = 0
	gap_chance = 0
	is_gap_hit = FALSE
	is_bare_flesh = FALSE
	is_plate_hit = FALSE
	is_plate_penetration = FALSE
	is_counterattack = FALSE
	is_charge = FALSE
	is_backstab = FALSE
	is_aimed_strike = FALSE
	is_prone_target = FALSE
	is_ward_hit = FALSE
	conductivity_mult = 1.0
	hit_sound_override = null
	feedback_msg = null
	world_time = world.time

/datum/realistic_hit_context/proc/get_outer_armor()
	if(!outer_armor_ref)
		return null
	var/obj/item/clothing/C = outer_armor_ref.resolve()
	if(QDELETED(C))
		return null
	return C

/datum/realistic_hit_context/proc/get_under_armor()
	if(!under_armor_ref)
		return null
	var/obj/item/clothing/C = under_armor_ref.resolve()
	if(QDELETED(C))
		return null
	return C
