/obj/structure/bell_common
	name = "bell"
	desc = "A good way to get someone's attention... or piss them off."
	icon = 'icons/roguetown/misc/structure.dmi'
	icon_state = "bell_common"
	density = FALSE
	max_integrity = 0
	anchored = TRUE
	var/last_ring

/obj/structure/bell_common/attack_hand(mob/user)
	if(world.time < last_ring + 15)
		return
	user.visible_message(span_info("[user] starts ringing the bell."))
	playsound(src, 'sound/misc/bell_common.ogg', 100, extrarange = 8, ignore_walls = TRUE)
	flick("bell_commonpressed", src)
	last_ring = world.time

// The three tolls of the flooded chapel share a sequence on the ferry bell.
// The chamber can always be opened from inside with a normal lever.
/obj/structure/bell_common/hamlet
	redstone_id = "rhhamlet_knell"
	var/toll

/obj/structure/bell_common/hamlet/ferry
	name = "ferryman's bell"
	toll = "ferry"
	color = "#9cdaff"
	var/matched = 0
	var/last_note

/obj/structure/bell_common/hamlet/mason
	name = "mason's bell"
	toll = "mason"
	color = "#ffb092"

/obj/structure/bell_common/hamlet/keeper
	name = "keeper's bell"
	toll = "keeper"
	color = "#b0ffbc"

/obj/structure/bell_common/hamlet/attack_hand(mob/user)
	if(!isliving(user) || !user.Adjacent(src) || user.incapacitated())
		return
	var/previous = last_ring
	. = ..()
	if(previous == last_ring)
		return
	var/obj/structure/bell_common/hamlet/ferry/lead = locate() in redstone_attached
	if(istype(src, /obj/structure/bell_common/hamlet/ferry))
		lead = src
	lead?.record_toll(toll, user)

/obj/structure/bell_common/hamlet/ferry/proc/record_toll(note, mob/user)
	var/static/list/peal = list("ferry", "keeper", "mason", "ferry")
	var/obj/structure/secret_wall_controller/panel = locate() in redstone_attached
	if(!panel || panel.is_open || panel.is_switching)
		matched = 0
		return
	if(world.time > last_note + 30 SECONDS)
		matched = 0
	last_note = world.time
	if(note != peal[matched + 1])
		matched = (note == peal[1]) ? 1 : 0
		visible_message(span_notice("The echoes die away[matched ? ", then begin again" : ""]."))
		return
	matched++
	if(matched < length(peal))
		visible_message(span_notice("A chain draws taut behind the eastern wall."))
		return
	matched = 0
	panel.trigger(user)
