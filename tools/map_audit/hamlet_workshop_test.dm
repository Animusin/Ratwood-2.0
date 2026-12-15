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

/datum/controller/subsystem/hamlet_workshop_test/proc/mill(mob/living/H, x, y, work_x)
	var/turf/site = open_stock(H,x,y)
	if(!site)
		return FALSE
	var/obj/item/W = take(H,site,/obj/item/reagent_containers/food/snacks/grown/wheat)
	if(!W)
		return FALSE
	if(work_x)
		// In the abbey the mill sits on the counter west of the grain chest.
		var/turf/approach = locate(work_x,H.y,H.z)
		if(!H.Move(approach,get_dir(H,approach)) || H.loc != approach)
			return FALSE
		site = locate(work_x,y,H.z)
		if(!(locate(/obj/structure/table) in site))
			return FALSE
	var/obj/item/millstone/M = locate() in site
	if(!M || !H.Adjacent(M))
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

// Walk both ways on the same path. Each letter is a cardinal step.
// Only ordinary movement may change floors. Leave each keyed door locked.
/datum/controller/subsystem/hamlet_workshop_test/proc/inn_walk(mob/living/carbon/human/H, route, obj/item/key, reverse = FALSE)
	var/static/list/headings = list("E"=EAST,"W"=WEST,"S"=SOUTH,"N"=NORTH)
	var/obj/structure/mineral_door/behind
	for(var/i in 1 to length(route))
		var/index = reverse ? length(route)-i+1 : i
		var/direction = headings[copytext(route,index,index+1)]
		if(!direction)
			return FALSE
		if(reverse)
			direction = turn(direction,180)
		var/turf/next = get_step(H,direction)
		var/obj/structure/stairs/stair = locate() in H.loc
		var/turf/expected = stair?.get_transit_destination(direction) || next
		var/obj/structure/mineral_door/door = locate() in next
		if(door && !door.door_opened)
			if(door.locked)
				if(!H.Adjacent(door) || key?.loc != H)
					return FALSE
				door.trykeylock(key,H)
				if(door.locked)
					return FALSE
				behind = door
			H.myPath = list(next)
			door.attack_hand(H)
			sleep(5)
		if((locate(/obj/structure/closet) in expected) || (locate(/obj/structure/chair/wood/rogue) in expected))
			log_world("WORKSHOP blocked by furniture [expected.x],[expected.y],[expected.z]")
			return FALSE
		H.Move(next,direction)
		sleep(stair ? 3 : 1)
		if(get_turf(H) != expected)
			log_world("WORKSHOP blocked [next.x],[next.y],[next.z] dir=[direction] from [H.x],[H.y],[H.z]")
			return FALSE
		if(behind && behind != door)
			if(!H.Adjacent(behind))
				return FALSE
			if(behind.door_opened)
				behind.Close(TRUE)
				sleep(5)
			if(!behind.locked)
				behind.trykeylock(key,H)
			if(!behind.locked || behind.door_opened)
				return FALSE
			behind = null
	return !behind

/datum/controller/subsystem/hamlet_workshop_test/proc/rent(mob/living/carbon/human/H)
	var/obj/structure/roguemachine/vendor/innhamlet/S = locate() in locate(72,101,H.z)
	var/turf/counter = get_turf(H)
	var/landing = "SSSEESSSEEE"
	var/upper = "[landing]NNNEEEEN"
	// Door, bed and route from the customer's side of the counter.
	var/list/rooms = list(
		/obj/item/roguekey/roomi = list(77,96,3,80,93,"[landing]NEESESSE"),
		/obj/item/roguekey/roomii = list(78,100,3,78,102,"[landing]NNNNEENNN"),
		/obj/item/roguekey/roomiii = list(74,100,3,75,102,"[landing]NNNNWWNNEN"),
		/obj/item/roguekey/roomiv = list(71,100,3,71,102,"[landing]NNNNWWWWWNNN"),
		/obj/item/roguekey/roomv = list(79,100,4,80,101,"[upper]WNNE"),
		/obj/item/roguekey/roomvi = list(77,96,4,80,96,"[upper]WWWWSSSEESEEN"),
		/obj/item/storage/keyring/innfancyi = list(72,100,4,75,102,"[upper]WWWWWWWWNNEEEN"),
	)
	if(!S || length(S.held_items) != length(rooms))
		return FALSE
	for(var/kind in rooms)
		var/list/pos = rooms[kind]
		var/z = SSmapping.station_start+pos[3]-1
		var/obj/structure/mineral_door/D = locate() in locate(pos[1],pos[2],z)
		var/turf/site = locate(pos[4],pos[5],z)
		var/obj/structure/bed/rogue/inn/bed = locate() in site
		var/obj/item/bedsheet/rogue/sheet = locate() in site
		var/obj/item/K = locate(kind) in S
		log_world("WORKSHOP booking [kind]")
		if(!D?.locked || !bed || !sheet || !K || !buy(H,S,K,istype(K,/obj/item/storage/keyring) ? 100 : 20))
			return FALSE
		if(!inn_walk(H,pos[6],K) || H.loc != site || !D.locked || D.door_opened)
			return FALSE
		if(!bed.user_buckle_mob(H,H) || H.buckled != bed || !bed.user_unbuckle_mob(H,H) || H.buckled)
			return FALSE
		if(!inn_walk(H,pos[6],K,TRUE) || H.loc != counter || !D.locked || D.door_opened || K.loc != H)
			return FALSE
		log_world("WORKSHOP rented [D.name] with [K.type] bed=[bed.x],[bed.y] steps=[2*length(pos[6])] returned=1 locked=1")
		qdel(K)
	return !length(S.held_items) && S.profits == 220

// The last guest has returned to the public side of the machine. Walk
// the owner in from the bar, collect the income and bank it downstairs.
/datum/controller/subsystem/hamlet_workshop_test/proc/innkeeper(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	if(!(locate(/obj/effect/landmark/start/barkeeper) in start))
		return FALSE
	H.job = "Innkeeper"
	H.mind.assigned_role = H.job
	H.equipOutfit(/datum/outfit/job/roguetown/barkeep/basic)
	var/obj/item/storage/keyring/innkeep/keys = locate() in H
	var/obj/structure/roguemachine/vendor/innhamlet/shop = locate() in locate(72,101,H.z)
	var/route = "NNEENNWW"
	usr = H
	if(!keys || !shop?.locked || shop.profits != 220 || !inn_walk(H,route,keys) || !H.Adjacent(shop))
		return FALSE
	var/datum/tgui/ui = new(H,shop,shop.tgui_id)
	shop.attackby(keys,H)
	shop.ui_act("withdraw_profits",list(),ui,ui.state)
	qdel(ui)
	shop.attackby(keys,H)
	if(!shop.locked || shop.profits)
		return FALSE
	// A single stack holds at most 20 gold. Collect any overflow at the counter.
	for(var/obj/item/roguecoin/gold/G in get_turf(H))
		if(!H.put_in_hands(G))
			return FALSE
	var/obj/structure/roguemachine/vaultbank/bank = SStreasury.find_jawbank_for_fund_id("innkeeper")
	var/datum/fund/F = SStreasury.resolve_fund_by_id("innkeeper")
	var/cellar = "EEEEEENEENWW"
	if(!F || !bank || !inn_walk(H,cellar,keys) || H.loc != get_step(bank,bank.dir) || !H.Adjacent(bank))
		return FALSE
	var/before = F.balance
	for(var/obj/item/roguecoin/gold/coin in H)
		if(H.is_holding(coin))
			bank.attackby(coin,H)
	if(F.balance-before != 220 || !inn_walk(H,cellar,keys,TRUE) || !inn_walk(H,route,keys,TRUE))
		return FALSE
	log_world("WORKSHOP innkeeper banked=[F.balance-before] returned=[H.loc == start]")
	return H.loc == start

/datum/controller/subsystem/hamlet_workshop_test/proc/bathmaster(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	if(!(locate(/obj/effect/landmark/start/nightman) in start))
		return FALSE
	H.job = "Bathmaster"
	H.mind.assigned_role = H.job
	H.equipOutfit(/datum/outfit/job/roguetown/niteman/basic)
	var/obj/item/storage/keyring/nightman/keys = locate() in H
	var/obj/structure/roguemachine/vaultbank/bank = SStreasury.find_jawbank_for_fund_id("bathhouse")
	var/route = "WWSWSWWWWWNNN"
	usr = H
	if(!keys || !bank || !inn_walk(H,route,keys) || H.loc != get_step(bank,bank.dir) || !H.Adjacent(bank))
		return FALSE
	if(!bank.can_withdraw(H,10) || !inn_walk(H,"W",keys))
		return FALSE
	var/turf/stock = open_stock(H,77,99)
	if(!stock)
		return FALSE
	var/obj/structure/closet/crate/C = locate() in stock
	var/obj/item/soap/bath/soap = take(H,stock,/obj/item/soap/bath)
	if(!soap || !C || !C.close(H) || !inn_walk(H,"E",keys) || !inn_walk(H,route,keys,TRUE))
		return FALSE
	log_world("WORKSHOP bathmaster returned=[H.loc == start] soap=[soap.loc == H] closed=[!C.opened]")
	return H.loc == start && soap.loc == H && !C.opened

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

// Walk from the actual merchant start, using the keyring from the desk.
// Both the private office and the staff door should be secure behind us.
/datum/controller/subsystem/hamlet_workshop_test/proc/secure_door(mob/living/H, obj/item/keys, x, y)
	var/obj/structure/mineral_door/D = locate() in locate(x,y,H.z)
	if(!D || !H.Adjacent(D))
		return FALSE
	if(D.door_opened)
		D.Close(TRUE)
		sleep(5)
	if(!D.locked)
		D.trykeylock(keys,H)
	return D.locked && !D.door_opened

/datum/controller/subsystem/hamlet_workshop_test/proc/merchant_route(mob/living/carbon/human/H, obj/item/keys)
	var/z = H.z
	if(!keys || !follow_route(H,list(list(57,103),list(57,100)),keys) || !secure_door(H,keys,57,101))
		return FALSE
	if(!follow_route(H,list(list(59,100),list(59,98)),keys))
		return FALSE
	H.Move(get_step(H,SOUTH),SOUTH)
	sleep(3)
	if(get_turf(H) != locate(59,97,z-1))
		log_world("WORKSHOP merchant stairs stopped at [H.x],[H.y],[H.z]")
		return FALSE
	if(!follow_route(H,list(list(59,96),list(61,96),list(61,99)),keys) || !secure_door(H,keys,61,98))
		return FALSE
	return follow_route(H,list(list(61,100),list(59,100),list(59,101),list(57,101)),keys)

// The visitor table has its own drink service. Check the real cork and
// pour handlers and make sure no liquid disappears during the transfer.
/datum/controller/subsystem/hamlet_workshop_test/proc/serve_wine(mob/living/carbon/human/H)
	if(!follow_route(H,list(list(59,100)),null))
		return FALSE
	var/turf/site = locate(60,100,H.z)
	var/obj/item/reagent_containers/glass/bottle/rogue/wine/B = take(H,site,/obj/item/reagent_containers/glass/bottle/rogue/wine)
	var/obj/item/reagent_containers/glass/cup/silver/C = locate() in site
	if(!B?.closed || !C || !H.Adjacent(C) || C.reagents.total_volume)
		return FALSE
	var/before = B.reagents.total_volume
	B.attack_self(H)
	H.used_intent = new /datum/intent/pour(H,B)
	B.attack_obj(C,H)
	B.attack_self(H)
	var/served = C.reagents.total_volume
	log_world("WORKSHOP hospitality bottle=[B.reagents.total_volume] cup=[served] sealed=[B.closed]")
	return B.closed && served > 0 && C.reagents.has_reagent(/datum/reagent/consumable/ethanol/wine,served) && B.reagents.total_volume + served == before

/datum/controller/subsystem/hamlet_workshop_test/proc/physician_bench(mob/living/carbon/human/H)
	var/turf/site = open_stock(H,97,93)
	if(!site || !(locate(/obj/item/ash) in site))
		return FALSE
	var/obj/item/sample = take(H,site,/obj/item/rogueore/silver)
	if(!sample || !follow_route(H,list(list(99,94)),null))
		return FALSE
	H.swap_hand()
	var/turf/bench = locate(99,93,H.z)
	var/obj/item/pestle/P = take(H,bench,/obj/item/pestle)
	var/obj/item/reagent_containers/glass/mortar/M = locate() in bench
	return P && M && H.Adjacent(M) && sample.loc == H

/datum/controller/subsystem/hamlet_workshop_test/proc/merchant(mob/living/carbon/human/H)
	var/obj/item/keys = take(H,locate(59,102,H.z),/obj/item/storage/keyring/merchant)
	var/z = SSmapping.station_start+1
	var/obj/structure/roguemachine/vendor/S = locate() in locate(57,100,z)
	if(!merchant_route(H,keys))
		log_world("WORKSHOP merchant route stopped at [H.x],[H.y],[H.z]")
		return FALSE
	log_world("WORKSHOP merchant key=[!!keys] seller=[!!S] behind counter=[H.Adjacent(S)]")
	if(!keys || !S?.locked || !H.Adjacent(S))
		return FALSE
	S.attackby(keys,H)
	if(S.locked)
		log_world("WORKSHOP merchant lock mismatch")
		return FALSE
	H.swap_hand()
	if(!follow_route(H,list(list(60,101)),null))
		return FALSE
	var/obj/item/P = take(H,locate(60,102,z),/obj/item/storage/belt/rogue/pouch)
	if(!follow_route(H,list(list(57,101)),null))
		return FALSE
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
	return returned && stalls(H,keys)

// Keep the merchant's desk ring. Move between shop entrances, then walk
// in and out normally. Only the matching till key may unlock a machine.
/datum/controller/subsystem/hamlet_workshop_test/proc/stalls(mob/living/carbon/human/H, obj/item/ring)
	var/list/vendors = list()
	for(var/list/p in list(list(63,77),list(69,75),list(63,69),list(69,71)))
		var/obj/structure/roguemachine/vendor/V = locate() in locate(p[1],p[2],H.z)
		if(!V?.locked || V.key_fits(ring))
			return FALSE
		vendors += V
	var/index = 0
	for(var/list/p in list(\
		list(61,73,"NNNN",60,77,"E"), list(71,77,"SSSS",72,73,"NNW"),\
		list(61,71,"SSS",61,67,"NE"), list(71,67,"NNNN",72,71,"W")))
		index++
		var/obj/structure/roguemachine/vendor/V = vendors[index]
		H.forceMove(locate(p[1],p[2],H.z))
		var/obj/structure/closet/crate/C = locate() in locate(p[4],p[5],H.z)
		if(!C?.locked || !inn_walk(H,p[3],ring) || !H.Adjacent(C))
			return FALSE
		C.trykeylock(ring,H)
		if(C.locked || !C.open(H))
			return FALSE
		H.swap_hand()
		var/obj/item/roguekey/key = take(H,get_turf(C),/obj/item/roguekey)
		if(!key || key.lockid != "stall[index]" || !C.close(H))
			return FALSE
		for(var/obj/structure/roguemachine/vendor/other in vendors)
			if(!!other.key_fits(key) != (other == V))
				return FALSE
		H.swap_hand()
		C.trykeylock(ring,H)
		if(!C.locked || !inn_walk(H,p[6],ring) || !H.Adjacent(V))
			return FALSE
		H.swap_hand()
		V.attackby(key,H)
		if(V.locked)
			return FALSE
		V.attackby(key,H)
		H.swap_hand()
		var/mob/living/carbon/human/customer = worker(V.x == 63 ? 65 : 67,V.y,2)
		var/step_in = V.x == 63 ? "W" : "E"
		var/public_side = inn_walk(customer,step_in,null) && customer.Adjacent(V) && inn_walk(customer,step_in,null,TRUE)
		qdel(customer)
		if(!public_side || !V.locked || !inn_walk(H,p[6],ring,TRUE) || !inn_walk(H,p[3],ring,TRUE))
			return FALSE
		log_world("WORKSHOP stall=[index] key=[key.lockid] chest=[C.locked] till=[V.locked] returned=[H.x],[H.y]")
		H.dropItemToGround(key)
		qdel(key)
	return TRUE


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

// The text normally comes from the client editor. Use two known strings
// on real scrolls, then run the ordinary manuscript and binding handlers.
// A clientless character cannot title or publish the resulting book.
/datum/controller/subsystem/hamlet_workshop_test/proc/bind_book(mob/living/carbon/human/H)
	var/turf/start = get_turf(H)
	var/obj/structure/chair/wood/rogue/fancy/seat = locate() in start
	if(!seat || !follow_route(H,list(list(74,151)),null) || QDELETED(seat))
		return FALSE
	var/obj/item/natural/feather/quill = locate() in locate(73,151,H.z)
	if(!quill || !H.Adjacent(quill) || !follow_route(H,list(list(74,149)),null))
		return FALSE
	var/turf/stock = open_stock(H,75,149)
	if(!stock)
		return FALSE
	var/obj/item/paper/scroll/first = take(H,stock,/obj/item/paper/scroll)
	var/obj/item/paper/scroll/second = locate() in stock
	if(!first || !second || first == second || first.info || second.info || !H.Adjacent(second))
		return FALSE
	first.info = "First leaf"
	second.info = "Second leaf"
	second.attackby(first,H)
	var/obj/item/manuscript/pages = locate() in H
	if(!pages || !QDELETED(first) || !QDELETED(second) || pages.number_of_pages != 2)
		return FALSE
	if(!follow_route(H,list(list(74,154)),null) || get_turf(H) != start || QDELETED(seat))
		return FALSE
	if(H.get_active_held_item() == pages)
		H.swap_hand()
	var/obj/item/kit = take(H,locate(73,154,H.z),/obj/item/book_crafting_kit)
	if(!kit || !H.is_holding(pages))
		return FALSE
	pages.attackby(kit,H)
	sleep(2)
	var/obj/item/book/rogue/playerbook/book = locate() in H
	log_world("WORKSHOP archive returned=[get_turf(H) == start] seat=[!QDELETED(seat)] bound=[!!book]")
	return book && QDELETED(pages) && QDELETED(kit) && book.player_book_text == "<p>Second leaf</p><p>First leaf</p>"

/datum/controller/subsystem/hamlet_workshop_test/proc/run_checks()
	var/errors = 0
	for(var/list/test as anything in list(\
		list("farm",55,64,2,55,63), list("inn",81,103,1,81,104),\
		list("keep",59,143,1,60,143), list("east",90,123,2,90,122,89),\
		list("herbs",66,116,1), list("weave",54,103,3), list("vial",69,114,1),\
		list("hospitality",59,99,3), list("physician",97,94,2),\
		list("firewood",86,97,2,86,98,/obj/item/reagent_containers/glass/bucket),\
		list("paddock",75,49,2), list("kindling",71,53,2), list("archive",74,154,1),\
		list("cellar bags",88,116,1,87,116,/obj/item/storage/roguebag),\
		list("chapel bags",87,115,3,87,116,/obj/item/storage/roguebag),\
		list("law",44,116,2), list("merchant",59,103,3), list("loft",53,65,3), list("rent",71,101,2),\
		list("innkeeper",73,97,2), list("bathmaster",86,97,1)))
		var/mob/living/carbon/human/H = worker(test[2],test[3],test[4])
		var/success
		switch(test[1])
			if("hospitality")
				success = serve_wine(H)
			if("physician")
				success = physician_bench(H)
			if("archive")
				success = bind_book(H)
			if("paddock")
				success = take(H,locate(76,49,H.z),/obj/item/grown/log/tree/small)
			if("kindling")
				var/turf/wood = open_stock(H,70,53)
				success = wood && take(H,wood,/obj/item/grown/log/tree/stick)
			if("firewood", "cellar bags", "chapel bags")
				var/turf/site = open_stock(H,test[5],test[6])
				success = site && take(H,site,test[7])
			if("law")
				success = law_book(H)
			if("innkeeper")
				success = innkeeper(H)
			if("bathmaster")
				success = bathmaster(H)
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
				success = mill(H,test[5],test[6],length(test) >= 7 ? test[7] : null)
		log_world("WORKSHOP [test[1]] success=[!!success]")
		if(!success)
			errors++
		qdel(H)
	log_world("WORKSHOP complete errors=[errors]")
