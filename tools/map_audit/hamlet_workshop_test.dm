// Destructive QA checks for an isolated copy of the DME and map only.
// These use placed stock. Customers bring coins.
SUBSYSTEM_DEF(hamlet_workshop_test)
	name = "Hamlet workshops"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_workshop_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_workshop_test/proc/worker(x,y,z)
	var/mob/living/carbon/human/consistent/H = new(locate(x,y,SSmapping.station_start+z-1))
	H.mind_initialize()
	H.cmode = FALSE
	H.used_hand = 1
	return H

/datum/controller/subsystem/hamlet_workshop_test/proc/open_stock(mob/living/H, x, y)
	var/turf/site = locate(x,y,H.z)
	var/obj/structure/closet/crate/C = locate() in site
	if(C && !C.opened && !C.locked && H.Adjacent(C))
		C.open(H)
		if(C.opened)
			return site

/datum/controller/subsystem/hamlet_workshop_test/proc/take(mob/living/H, turf/site, kind)
	var/obj/item/I = locate(kind) in site
	if(I && H.Adjacent(I))
		I.attack_hand(H)
		if(H.get_active_held_item() == I)
			return I

/datum/controller/subsystem/hamlet_workshop_test/proc/mill(mob/living/H, x, y)
	var/turf/site = open_stock(H,x,y)
	if(!site)
		return FALSE
	var/obj/item/millstone/M = locate() in site
	var/obj/item/W = take(H,site,/obj/item/reagent_containers/food/snacks/grown/wheat)
	if(!W || !M || !H.Adjacent(M))
		return FALSE
	var/list/before = site.contents.Copy()
	M.attackby(W,H)
	for(var/obj/item/reagent_containers/powder/flour/F in site)
		if(!(F in before) && QDELETED(W))
			return TRUE
	return FALSE

/datum/controller/subsystem/hamlet_workshop_test/proc/herbs(mob/living/H)
	var/turf/site = open_stock(H,66,117)
	if(!site)
		return FALSE
	var/obj/item/reagent_containers/glass/mortar/M = locate() in site
	var/obj/item/plant = take(H,site,/obj/item/alch/symphitum)
	if(!plant || !M || !H.Adjacent(M))
		return FALSE
	M.attackby(plant,H)
	var/obj/item/P = take(H,site,/obj/item/pestle)
	if(!P || M.to_grind != plant)
		return FALSE
	M.attackby(P,H)
	return QDELETED(plant) && (locate(/obj/item/herbseed/symphitum) in site)

/datum/controller/subsystem/hamlet_workshop_test/proc/weave(mob/living/H)
	var/obj/item/natural/bundle/fibers/F = take(H,locate(54,102,H.z),/obj/item/natural/bundle/fibers)
	var/turf/site = locate(51,103,H.z)
	var/obj/machinery/loom/L = locate() in site
	if(!F || !L || L.storedfiber || (locate(/obj/item/natural/cloth) in site))
		return FALSE
	for(var/x in list(53,52))
		if(!H.Move(locate(x,103,H.z),WEST))
			return FALSE
	if(!H.Adjacent(L))
		return FALSE
	var/amount = F.amount
	L.attackby(F,H)
	if(!QDELETED(F) || L.storedfiber != amount)
		return FALSE
	L.attack_hand(H)
	var/count = 0
	for(var/obj/item/natural/cloth/C in site)
		count++
	return count > 0 && count == floor(amount/2) && L.storedfiber == amount%2

/datum/controller/subsystem/hamlet_workshop_test/proc/vial(mob/living/H)
	var/obj/structure/roguemachine/potionseller/S = locate() in locate(68,114,H.z)
	if(!S || !S.locked || !H.Adjacent(S) || S.budget || S.profits || S.inserted)
		return FALSE
	var/datum/potion_shelf/shelf = S.shelf_from_param(2)
	var/count = length(shelf.stock)
	var/datum/tgui/ui = new(H,S,S.tgui_id)
	usr = H
	S.ui_act("buy_bottle",list("shelf"=2),ui,ui.state)
	if(S.inserted || length(shelf.stock) != count)
		qdel(ui)
		return FALSE
	var/obj/item/roguecoin/silver/coin = new(get_turf(H))
	var/paid = coin.get_real_price()
	coin.attack_hand(H)
	S.attackby(coin,H)
	S.ui_act("buy_bottle",list("shelf"=2),ui,ui.state)
	var/obj/item/bought = S.inserted
	S.ui_act("eject",list(),ui,ui.state)
	qdel(ui)
	return QDELETED(coin) && bought?.loc == H && istype(bought,shelf.accepts) && !S.inserted && length(shelf.stock) == count-1 && S.profits == shelf.price && S.budget == paid-shelf.price

// Emulate the server side of an interactive TGUI session. Walk checks are
// separate. Move between test sites but check adjacency at each interaction.
/datum/controller/subsystem/hamlet_workshop_test/proc/buy(mob/living/H, obj/structure/roguemachine/vendor/S, obj/item/product, price)
	if(!S.locked || !H.Adjacent(S) || S.budget || !(product in S.held_items))
		return FALSE
	var/old_revenue = S.profits
	var/obj/item/roguecoin/gold/coins = new(get_turf(H),price/10)
	coins.attack_hand(H)
	if(H.get_active_held_item() != coins)
		return FALSE
	S.attackby(coins,H)
	var/datum/tgui/ui = new(H,S,S.tgui_id)
	usr = H
	S.ui_act("buy",list("key"=S.group_key(product),"amount"=1),ui,ui.state)
	qdel(ui)
	log_world("WORKSHOP sale [product.type] price=[price] paid=[S.profits-old_revenue] remaining=[S.budget] received=[product.loc==H]")
	return QDELETED(coins) && product.loc == H && !(product in S.held_items) && S.profits == old_revenue + price && !S.budget

/datum/controller/subsystem/hamlet_workshop_test/proc/rent(mob/living/carbon/human/H)
	var/obj/structure/roguemachine/vendor/S = locate() in locate(72,101,H.z)
	var/turf/counter = get_turf(H)
	var/list/rooms = list(
		/obj/item/roguekey/roomi = list(77,96,3),
		/obj/item/roguekey/roomii = list(78,100,3),
		/obj/item/roguekey/roomiii = list(74,100,3),
		/obj/item/roguekey/roomiv = list(71,100,3),
		/obj/item/roguekey/roomv = list(79,100,4),
		/obj/item/roguekey/roomvi = list(77,96,4),
		/obj/item/storage/keyring/innfancyi = list(72,100,4),
	)
	if(!S || length(S.held_items) != length(rooms))
		return FALSE
	for(var/kind in rooms)
		var/list/pos = rooms[kind]
		var/turf/spot = locate(pos[1],pos[2],SSmapping.station_start+pos[3]-1)
		var/obj/structure/mineral_door/D = locate() in spot
		var/obj/item/K = locate(kind) in S
		log_world("WORKSHOP booking [kind]")
		if(!D?.locked || !K || !buy(H,S,K,istype(K,/obj/item/storage/keyring) ? 100 : 20))
			return FALSE
		var/direction = pos[2] == 96 ? EAST : NORTH
		H.forceMove(get_step(spot,turn(direction,180)))
		if(!H.Adjacent(D))
			return FALSE
		D.trykeylock(K,H)
		log_world("WORKSHOP room=[D.name] locked=[D.locked]")
		if(D.locked)
			return FALSE
		var/turf/inside = get_step(spot,direction)
		H.myPath = list(spot,inside)
		D.attack_hand(H)
		sleep(3)
		if(!D.door_opened || !H.Move(spot,direction) || !H.Move(inside,direction))
			return FALSE
		D.Close(TRUE)
		sleep(3)
		D.trykeylock(K,H)
		if(!D.locked || get_turf(H) != inside)
			return FALSE
		log_world("WORKSHOP rented [D.name] with [K.type]")
		qdel(K)
		H.forceMove(counter)
	return !length(S.held_items) && S.profits == 220

// Walk a cardinal route in either direction. Only the merchant carries keys.
/datum/controller/subsystem/hamlet_workshop_test/proc/follow_route(mob/living/carbon/human/H, list/route, obj/item/keys, retrace = FALSE)
	var/index = retrace ? length(route) : 1
	while(index >= 1 && index <= length(route))
		var/list/point = route[index]
		index += retrace ? -1 : 1
		var/turf/dest = locate(point[1],point[2],H.z)
		if(!dest || (H.x != dest.x && H.y != dest.y))
			return FALSE
		while(get_turf(H) != dest)
			var/direction = get_dir(H,dest)
			var/turf/next = get_step(H,direction)
			var/obj/structure/mineral_door/D = locate() in next
			if(D && !D.door_opened)
				if(D.locked && keys && H.Adjacent(D))
					D.trykeylock(keys,H)
				if(D.locked)
					log_world("WORKSHOP locked [next.x],[next.y]")
					return FALSE
				H.myPath = list(next)
				D.attack_hand(H)
				sleep(5)
			H.Move(next,direction)
			if(get_turf(H) != next)
				log_world("WORKSHOP blocked [next.x],[next.y]")
				return FALSE
			sleep(1)
	return TRUE

/datum/controller/subsystem/hamlet_workshop_test/proc/open_shop(mob/living/H, obj/item/keys)
	var/obj/structure/mineral_door/gate = locate() in locate(58,99,H.z)
	var/obj/structure/mineral_door/entry = locate() in locate(59,93,H.z)
	var/obj/structure/mineral_door/lobby = locate() in locate(56,97,H.z)
	if(!gate?.locked || !entry?.locked || !lobby?.locked)
		return FALSE
	var/list/route = list(list(59,99),list(56,99),list(56,95),list(59,95),list(59,94))
	if(!follow_route(H,list(list(59,101),list(59,99)),keys) || !follow_route(H,route,keys))
		return FALSE
	if(!H.Adjacent(entry))
		return FALSE
	entry.trykeylock(keys,H)
	if(entry.locked || lobby.locked || !follow_route(H,route,keys,TRUE))
		return FALSE
	if(gate.door_opened)
		gate.Close(TRUE)
		sleep(5)
	if(!H.Adjacent(gate))
		return FALSE
	gate.trykeylock(keys,H)
	log_world("WORKSHOP open shop entry=[entry.locked] lobby=[lobby.locked] staff=[gate.locked]")
	return gate.locked && !gate.door_opened && follow_route(H,list(list(59,101),list(57,101)),keys)

/datum/controller/subsystem/hamlet_workshop_test/proc/merchant(mob/living/H)
	var/obj/item/keys = take(H,locate(59,102,H.z),/obj/item/storage/keyring/merchant)
	var/z = SSmapping.station_start+1
	var/obj/structure/roguemachine/vendor/S = locate() in locate(57,100,z)
	H.forceMove(locate(57,101,z))
	log_world("WORKSHOP merchant key=[!!keys] seller=[!!S] behind counter=[H.Adjacent(S)]")
	if(!keys || !S?.locked || !H.Adjacent(S))
		return FALSE
	S.attackby(keys,H)
	if(S.locked)
		log_world("WORKSHOP merchant lock mismatch")
		return FALSE
	H.swap_hand()
	H.forceMove(locate(60,101,z))
	var/obj/item/P = take(H,locate(60,102,z),/obj/item/storage/belt/rogue/pouch)
	H.forceMove(locate(57,101,z))
	if(!P)
		log_world("WORKSHOP failed to collect pouch")
		return FALSE
	S.attackby(P,H)
	if(!(P in S.held_items))
		return FALSE
	var/datum/tgui/ui = new(H,S,S.tgui_id)
	usr = H
	S.ui_act("set_price",list("key"=S.group_key(P),"price"=10),ui,ui.state)
	qdel(ui)
	H.swap_hand()
	S.attackby(keys,H)
	if(!open_shop(H,keys))
		return FALSE
	var/mob/living/customer = worker(50,65,2)
	var/list/road = list(\
		list(50,65),list(50,69),list(58,69),list(58,72),list(65,72),list(65,86),\
		list(64,86),list(64,88),list(60,88),list(60,91),list(59,91),list(59,95),\
		list(56,95),list(56,98),list(57,98),list(57,99))
	var/sold = follow_route(customer,road,null) && buy(customer,S,P,10)
	var/returned = sold && follow_route(customer,road,null,TRUE) && P.loc == customer
	log_world("WORKSHOP farm customer paid=[sold] returned=[returned] at [customer.x],[customer.y]")
	qdel(customer)
	return returned

/datum/controller/subsystem/hamlet_workshop_test/proc/loft(mob/living/H)
	var/obj/item/millstone/M = locate() in locate(52,66,H.z)
	var/obj/item/W = take(H,locate(54,65,H.z),/obj/item/reagent_containers/food/snacks/grown/wheat)
	if(!W || !M || !H.Move(locate(52,65,H.z),WEST) || !H.Adjacent(M))
		return FALSE
	M.attackby(W,H)
	return QDELETED(W) && (locate(/obj/item/reagent_containers/powder/flour) in get_turf(M))

// Diagonal pickup across the adjacent low rack uses ClickCross. A cardinal
// route to this corner would require stepping onto the rack itself.
/datum/controller/subsystem/hamlet_workshop_test/proc/law_book(mob/living/carbon/human/H)
	if(!follow_route(H,list(list(44,114)),null))
		return FALSE
	var/turf/site = locate(43,113,H.z)
	var/obj/item/book/rogue/law/book = locate() in site
	if(!book || !book.Adjacent(H))
		return FALSE
	return take(H,site,/obj/item/book/rogue/law) == book && H.x == 44 && H.y == 114

/datum/controller/subsystem/hamlet_workshop_test/proc/run_checks()
	var/errors = 0
	for(var/list/test as anything in list(\
		list("farm",55,64,2,55,63), list("inn",81,103,1,81,104),\
		list("keep",59,143,1,60,143), list("east",90,123,2,90,122),\
		list("herbs",66,116,1), list("weave",54,103,3), list("vial",69,114,1),\
		list("law",44,116,2), list("merchant",59,103,3), list("loft",53,65,3), list("rent",73,101,2)))
		var/mob/living/carbon/human/H = worker(test[2],test[3],test[4])
		var/success
		switch(test[1])
			if("law")
				success = law_book(H)
			if("rent")
				success = rent(H)
			if("merchant")
				success = merchant(H)
			if("loft")
				success = loft(H)
			if("herbs")
				success = herbs(H)
			if("weave")
				success = weave(H)
			if("vial")
				success = vial(H)
			else
				success = mill(H,test[5],test[6])
		log_world("WORKSHOP [test[1]] success=[!!success]")
		if(!success)
			errors++
		qdel(H)
	log_world("WORKSHOP complete errors=[errors]")
