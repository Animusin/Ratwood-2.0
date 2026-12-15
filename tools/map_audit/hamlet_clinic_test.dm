// Destructive, local, empty Hamlet DME only. Two consecutive shifts use the
// same map stock. Neither staff member can borrow the other's outfit or keys.
SUBSYSTEM_DEF(hamlet_clinic_test)
	name = "Hamlet clinic"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

	var/mob/living/carbon/human/consistent/actor
	var/mob/living/carbon/human/consistent/patient
	var/obj/item/keys
	var/obj/machinery/light/rogue/cauldron/pot
	var/obj/item/reagent_containers/glass/bottle/alchemical/vial
	var/obj/item/reagent_containers/glass/bucket/pail
	var/stage
	var/steps
	var/east

/datum/controller/subsystem/hamlet_clinic_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_test)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_clinic_test/proc/tile(x,y)
	return locate(x,y,SSmapping.station_start)

/datum/controller/subsystem/hamlet_clinic_test/proc/walk_to_room(route, mob/living/walker)
	if(!walker)
		walker = actor
	var/static/list/headings = list("E"=EAST,"W"=WEST,"N"=NORTH,"S"=SOUTH)
	for(var/i in 1 to length(route))
		var/d = headings[copytext(route,i,i+1)]
		var/turf/next = get_step(walker,d)
		var/turf/dest = next
		var/obj/structure/stairs/stair = locate() in walker.loc
		if(stair)
			dest = stair.get_transit_destination(d)
		walker.Move(next,d)
		sleep(stair ? 3 : 1)
		if(walker.loc != dest)
			log_world("CLINIC blocked [walker.x],[walker.y] to [next.x],[next.y]")
			return FALSE
		steps++
	return TRUE

// Cross only from a locked state. Test the reverse side when locking up.
/datum/controller/subsystem/hamlet_clinic_test/proc/cross_door(x,y,route)
	var/obj/structure/mineral_door/door = locate() in tile(x,y)
	if(!door?.locked || !actor.Adjacent(door) || !(keys in actor.GetAllContents()))
		return FALSE
	door.trykeylock(keys,actor)
	if(door.locked)
		return FALSE
	actor.myPath = list(get_turf(door))
	door.attack_hand(actor)
	sleep(5)
	if(!walk_to_room(route) || !actor.Adjacent(door))
		return FALSE
	if(door.door_opened)
		door.Close(TRUE)
		sleep(5)
	if(!door.locked)
		door.trykeylock(keys,actor)
	log_world("CLINIC door=[x],[y] key=[keys.type] locked=[door.locked] open=[door.door_opened]")
	return door.locked && !door.door_opened

/datum/controller/subsystem/hamlet_clinic_test/proc/take(x,y,kind)
	var/turf/site = tile(x,y)
	var/obj/structure/closet/crate/C = locate() in site
	if(actor.get_active_held_item() || !actor.Adjacent(site))
		return
	if(C)
		if(C.locked || C.opened || !C.open(actor))
			return
	var/obj/item/I = locate(kind) in site
	if(I)
		I.attack_hand(actor)
	if(C && !C.close(actor))
		return
	if(I && I == actor.get_active_held_item())
		return I

/datum/controller/subsystem/hamlet_clinic_test/proc/leave_office()
	return walk_to_room("E") && cross_door(68,115,"EE") && walk_to_room("EEEENNNNW") && actor.loc == tile(72,119)

/datum/controller/subsystem/hamlet_clinic_test/proc/fetch_water()
	stage = "office"
	if(!east)
		if(!walk_to_room("N"))
			return FALSE
		pail = take(66,117,/obj/item/reagent_containers/glass/bucket)
		if(!pail || !walk_to_room("S"))
			return FALSE
	if(!leave_office() || !walk_to_room("EENEE") || !cross_door(76,121,"NN"))
		return FALSE
	stage = "water cupboard"
	if(!walk_to_room("NE"))
		return FALSE
	if(east)
		pail = take(77,124,/obj/item/reagent_containers/glass/bucket)
	if(!pail || !walk_to_room("EE"))
		return FALSE
	var/obj/structure/fermentation_keg/water/keg = locate() in tile(80,123)
	if(!keg || !actor.Adjacent(keg) || pail.reagents.total_volume)
		return FALSE
	stage = "fill"
	var/before = keg.reagents.get_reagent_amount(/datum/reagent/water)
	actor.used_intent = new /datum/intent/fill(actor,pail)
	pail.attack_obj(keg,actor)
	var/water = pail.reagents.get_reagent_amount(/datum/reagent/water)
	log_world("CLINIC barrel=[before] bucket=[water] remaining=[keg.reagents.total_volume]")
	if(water < 90 || before - keg.reagents.total_volume != water || !walk_to_room("WWWS") || !cross_door(76,121,"SS"))
		return FALSE
	stage = "kettle"
	if(east)
		if(!cross_door(77,120,"EE"))
			return FALSE
		pot = locate() in tile(78,119)
	else
		if(!walk_to_room("WWSWSSSSWWWW") || !cross_door(68,115,"WW") || !walk_to_room("W"))
			return FALSE
		pot = locate() in tile(66,114)
	if(!pot?.on || !actor.Adjacent(pot) || pot.reagents.total_volume)
		return FALSE
	actor.used_intent = new /datum/intent/pour(actor,pail)
	pail.attack_obj(pot,actor)
	if(!pot.reagents.has_reagent(/datum/reagent/water,pot.waterneed))
		return FALSE
	actor.dropItemToGround(pail)
	return !actor.get_active_held_item()

/datum/controller/subsystem/hamlet_clinic_test/proc/brew()
	stage = "ingredients"
	for(var/kind in list(/obj/item/alch/symphitum,/obj/item/alch/urtica))
		if(!walk_to_room(east ? "E" : "N"))
			return FALSE
		var/obj/item/sample = east ? take(79,121,kind) : take(66,117,kind)
		if(!sample || !walk_to_room(east ? "W" : "S") || !actor.Adjacent(pot))
			return FALSE
		pot.attackby(sample,actor)
		if(!(sample in pot.ingredients))
			return FALSE
	stage = "brew"
	// Advance the real machine process in the isolated test world.
	for(var/i in 1 to 25)
		if(!length(pot.ingredients))
			break
		pot.process()
	var/yielded = pot.reagents.get_reagent_amount(/datum/reagent/medicine/healthpot)
	log_world("CLINIC pot=[pot.x],[pot.y] yield=[yielded] alchemy=[actor.get_skill_level(/datum/skill/craft/alchemy)]")
	if(length(pot.ingredients) || yielded != 100 || pot.lastuser != actor)
		return FALSE
	stage = "bottle"
	if(east)
		vial = take(78,121,/obj/item/reagent_containers/glass/bottle/alchemical)
	else
		if(!walk_to_room("N"))
			return FALSE
		vial = take(66,117,/obj/item/reagent_containers/glass/bottle/alchemical)
		if(!walk_to_room("S"))
			return FALSE
	if(!vial || vial.reagents.total_volume || !actor.Adjacent(pot))
		return FALSE
	if(vial.closed)
		vial.attack_self(actor)
	actor.used_intent = new /datum/intent/fill(actor,vial)
	vial.attack_obj(pot,actor)
	if(!vial.reagents.has_reagent(/datum/reagent/medicine/healthpot,30) || pot.reagents.total_volume != 70)
		return FALSE
	vial.attack_self(actor)
	return vial.closed

/datum/controller/subsystem/hamlet_clinic_test/proc/ward()
	stage = "ward"
	if(east)
		if(!cross_door(77,120,"WW") || !walk_to_room("WWSWW"))
			return FALSE
	else if(!leave_office())
		return FALSE
	if(actor.loc != tile(72,119) || !walk_to_room("NWWWWW") || actor.loc != tile(67,120))
		return FALSE
	stage = "dressing"
	actor.swap_hand()
	var/obj/item/natural/cloth/wrap = take(67, east ? 121 : 119, /obj/item/natural/cloth)
	if(!wrap || wrap.medicine_amount || actor.get_inactive_held_item() != vial)
		return FALSE
	actor.swap_hand()
	vial.attack_self(actor)
	wrap.attackby(vial,actor)
	if(!wrap.medicine_amount || vial.reagents.total_volume != 20)
		return FALSE
	vial.attack_self(actor)
	actor.swap_hand()
	stage = "treat"
	if(!actor.Adjacent(patient) || !(locate(/obj/structure/bed/rogue) in patient.loc))
		return FALSE
	actor.zone_selected = BODY_ZONE_L_ARM
	var/obj/item/bodypart/limb = patient.get_bodypart(BODY_ZONE_L_ARM)
	wrap.attack(patient,actor)
	if(limb.bandage != wrap || wrap.loc != limb)
		return FALSE
	// Apply the same deterministic damage fixture as the blood unit test.
	limb.bleeding = 12
	limb.brute_dam = 20
	var/rate = limb.get_bleed_rate(FALSE)
	var/before = wrap.medicine_amount
	patient.handle_blood()
	log_world("CLINIC medicine=[actor.get_skill_level(/datum/skill/misc/medicine)] bed=[patient.x],[patient.y] rate=12->[rate] damage=20->[limb.brute_dam] dose=[before]->[wrap.medicine_amount] vial=[vial.reagents.total_volume]")
	return rate == 6 && limb.brute_dam < 20 && wrap.medicine_amount < before && vial.closed


// Exercise the same TGUI actions as the stocker and customer, one on
// each side of the solid counter. Only the customer's money is synthetic.
/datum/controller/subsystem/hamlet_clinic_test/proc/cash(mob/living/customer)
	var/value = 0
	for(var/obj/item/roguecoin/coin in customer.held_items)
		value += coin.get_real_price()
	for(var/obj/item/roguecoin/coin in customer.loc)
		value += coin.get_real_price()
	return value

/datum/controller/subsystem/hamlet_clinic_test/proc/dispense()
	stage = "counter"
	if(!walk_to_room("EEEEESESSSSWWWW") || !cross_door(68,115,"WW") || !walk_to_room("S"))
		return FALSE
	if(!walk_to_room(east ? "SEEEESESSSSWWWWS" : "NEEEESESSSSWWWWS",patient))
		return FALSE
	var/obj/structure/roguemachine/potionseller/shop = locate() in tile(68,114)
	if(!shop?.locked || shop.inserted || shop.budget || shop.profits || !patient.Adjacent(shop) || !actor.Adjacent(shop))
		return FALSE
	stage = "restock"
	var/datum/reagents/tank = shop.tanks[1]
	if(tank.total_volume || vial.loc != actor || actor.loc != tile(67,114) || patient.loc != tile(69,114))
		return FALSE
	shop.attackby(keys,actor)
	if(shop.locked)
		return FALSE
	if(actor.get_active_held_item() != vial)
		actor.swap_hand()
	shop.attackby(vial,actor)
	var/datum/tgui/owner = new(actor,shop,shop.tgui_id)
	usr = actor
	shop.ui_act("pour_in",list("tank"=1),owner,owner.state)
	shop.ui_act("set_price",list("tank"=1,"price"=0.5),owner,owner.state)
	shop.ui_act("eject",list(),owner,owner.state)
	if(tank.total_volume != 20 || shop.inserted || vial.loc != actor || vial.reagents.total_volume)
		return FALSE
	shop.attackby(keys,actor)
	if(!shop.locked)
		return FALSE
	stage = "purchase"
	var/datum/tgui/customer = new(patient,shop,shop.tgui_id)
	usr = patient
	var/datum/potion_shelf/shelf = shop.shelf_from_param(2)
	var/available = length(shelf.stock)
	var/obj/item/roguecoin/gold/coins = new(patient.loc,2)
	coins.attack_hand(patient)
	if(coins.loc != patient || coins.get_real_price() != 20)
		return FALSE
	shop.attackby(coins,patient)
	shop.ui_act("buy_bottle",list("shelf"=2),customer,customer.state)
	var/obj/item/reagent_containers/bought = shop.inserted
	var/list/draws = new/list(length(shop.tanks))
	draws[1] = 20
	shop.ui_act("pour",list("draws"=draws),customer,customer.state)
	shop.ui_act("eject",list(),customer,customer.state)
	shop.ui_act("change",list(),customer,customer.state)
	qdel(customer)
	if(!bought || bought.loc != patient || !bought.reagents.has_reagent(/datum/reagent/medicine/healthpot,20))
		return FALSE
	if(!QDELETED(coins) || shop.inserted || tank.total_volume || length(shelf.stock) != available-1)
		return FALSE
	stage = "settlement"
	var/change = cash(patient)
	var/income = cash(actor)
	if(shop.profits != 15 || shop.budget || change != 5)
		return FALSE
	usr = actor
	shop.attackby(keys,actor)
	shop.ui_act("withdraw_profits",list(),owner,owner.state)
	shop.attackby(keys,actor)
	qdel(owner)
	var/received = cash(actor) - income
	log_world("CLINIC paid=20 change=[change] received=[received] sold=[bought.reagents.total_volume] locked=[shop.locked]")
	if(received != 15 || shop.profits || !shop.locked)
		return FALSE
	stage = "discharge"
	if(!walk_to_room(east ? "NEEEEEEESWWSW" : "EEESE",patient))
		return FALSE
	return patient.loc == locate(73,113,SSmapping.station_start+1) && bought.loc == patient

/datum/controller/subsystem/hamlet_clinic_test/proc/shift()
	steps = 0
	stage = "admit"
	patient = new(locate(73,113,SSmapping.station_start+1))
	patient.set_species(/datum/species/human/northern)
	patient.mind_initialize()
	patient.cmode = FALSE
	if(!walk_to_room(east ? "ENEENWWW" : "WNWWNEEE",patient) || patient.loc != tile(73,115))
		return FALSE
	if(!walk_to_room(east ? "NNNNWNWWWWN" : "NNNNWNWWWWS",patient))
		return FALSE
	stage = "outfit"
	var/turf/start = tile(66,east ? 116 : 115)
	var/start_type = east ? /obj/effect/landmark/start/apothecary : /obj/effect/landmark/start/physician
	if(!(locate(start_type) in start))
		return FALSE
	actor = new(start)
	actor.real_name = east ? "Apothecary Test" : "Physician Test"
	actor.job = east ? "Apothecary" : "Head Physician"
	actor.mind_initialize()
	actor.mind.assigned_role = actor.job
	actor.cmode = FALSE
	var/datum/advclass/job = east ? new /datum/advclass/apothecary : new /datum/advclass/physician
	for(var/skill in list(/datum/skill/misc/medicine,/datum/skill/craft/alchemy))
		actor.adjust_skillrank(skill,job.subclass_skills[skill]-actor.get_skill_level(skill),TRUE)
	actor.equipOutfit(job.outfit)
	qdel(job)
	for(var/obj/item/I in actor.held_items.Copy())
		if(I)
			actor.dropItemToGround(I)
	actor.used_hand = 1
	var/key_type = east ? /obj/item/roguekey/physician : /obj/item/storage/keyring/physician
	keys = locate(key_type) in actor.GetAllContents()
	if(!keys || (east && !walk_to_room("S")))
		return FALSE
	return fetch_water() && brew() && ward() && dispense()

/datum/controller/subsystem/hamlet_clinic_test/proc/run_test()
	var/failures = 0
	for(var/side in list(FALSE, TRUE))
		east = side
		var/success = shift()
		log_world("CLINIC east=[east] success=[!!success] stage=[stage] steps=[steps] staff=[actor?.x],[actor?.y] patient=[patient?.x],[patient?.y]")
		if(!success)
			failures++
		QDEL_NULL(actor)
		QDEL_NULL(patient)
	log_world("CLINIC complete failures=[failures]")
