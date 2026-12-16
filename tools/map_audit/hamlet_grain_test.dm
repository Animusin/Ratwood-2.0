// Include only in a disposable, offline Hamlet or Rockhill test DME.
// The player starts with an empty bank account so only harvest income can pay for seed.
SUBSYSTEM_DEF(hamlet_grain_test)
	name = "Grain sale and resowing"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/mob/living/carbon/human/consistent/actor
	var/obj/item/keys
	var/rockhill
	var/steps = 0
	var/stage = "start"
	var/turf/plot
	var/obj/item/reagent_containers/glass/bucket/bucket
	var/obj/structure/roguemachine/goldface/public/store
	var/obj/structure/roguemachine/stockpile/depot
	var/obj/structure/roguemachine/atm/bank
	var/datum/supply_pack/pack
	var/starting_stock
	var/sales = 0

/datum/controller/subsystem/hamlet_grain_test/Initialize()
	if(!(SSmapping.current_map.map_name in list("Rogue Hamlet","Rockhill")) || length(GLOB.clients))
		CRASH("Expected an empty Hamlet or Rockhill test world")
	rockhill = SSmapping.current_map.map_name == "Rockhill"
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_test)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_grain_test/proc/tile(x,y,z = 2)
	return locate(x,y,SSmapping.station_start+z-1)

/datum/controller/subsystem/hamlet_grain_test/proc/follow_route(route, mob/living/carbon/human/walker = actor)
	var/static/list/headings = list("E"=EAST,"W"=WEST,"N"=NORTH,"S"=SOUTH)
	for(var/part in splittext(route," "))
		var/direction = headings[copytext(part,1,2)]
		var/count = text2num(copytext(part,2))
		if(!direction || !count)
			return FALSE
		for(var/i in 1 to count)
			var/turf/next = get_step(walker,direction)
			var/turf/expected = next
			var/obj/structure/stairs/stair = locate() in walker.loc
			if(stair)
				expected = stair.get_transit_destination(direction) || next
			var/obj/structure/mineral_door/door = locate() in next
			if(door && !door.door_opened)
				if(door.locked && walker == actor && walker.Adjacent(door))
					door.trykeylock(keys,walker)
				if(door.locked)
					log_world("GRAIN locked [next.x],[next.y],[next.z] [door.lockid]")
					return FALSE
				walker.myPath = list(next)
				door.attack_hand(walker)
				sleep(5)
			walker.Move(next,direction)
			sleep(stair ? 3 : 1)
			if(get_turf(walker) != expected)
				log_world("GRAIN blocked toward [next.x],[next.y],[next.z] going [direction]")
				return FALSE
			if(walker == actor)
				steps++
	return TRUE

/datum/controller/subsystem/hamlet_grain_test/proc/grab(obj/item/product)
	if(!product || !actor.Adjacent(product) || actor.get_active_held_item())
		return FALSE
	product.attack_hand(actor)
	return actor.get_active_held_item() == product

/datum/controller/subsystem/hamlet_grain_test/proc/plant(turf/field, obj/item/seeds/wheat/seed)
	if(!istype(seed) || seed.type != /obj/item/seeds/wheat || seed != actor.get_active_held_item())
		return
	if(!actor.Adjacent(field) || field.can_see_sky == SEE_SKY_NO || get_soil_on_turf(field))
		return
	seed.attack_turf(field,actor)
	var/obj/structure/soil/soil = get_soil_on_turf(field)
	if(!soil)
		return
	soil.attackby(seed,actor)
	if(QDELETED(seed) && istype(soil.plant,/datum/plant_def/wheat))
		return soil

/datum/controller/subsystem/hamlet_grain_test/proc/crop()
	stage = "seed"
	if(!follow_route(rockhill ? "W2 S3 E4 S1 E1" : "E3"))
		return FALSE
	var/turf/seed_tile = rockhill ? tile(152,240,1) : tile(53,66)
	var/obj/structure/closet/crate/C = locate() in seed_tile
	if(C && !C.opened && !C.locked && actor.Adjacent(C))
		C.open(actor)
	var/obj/item/seeds/wheat/seed
	for(var/obj/item/seeds/wheat/available in seed_tile)
		if(available.type == /obj/item/seeds/wheat)
			seed = available
			break
	if(!grab(seed))
		return FALSE
	stage = "bucket"
	actor.swap_hand()
	if(!follow_route(rockhill ? "S2 E1" : "W4"))
		return FALSE
	bucket = locate() in (rockhill ? tile(153,238,1) : tile(49,64))
	if(!grab(bucket))
		return FALSE
	stage = "fill"
	if(!follow_route(rockhill ? "W3 N3 W3 N3 E2 S1 E2" : "E1 N4 E4"))
		return FALSE
	var/obj/structure/fermentation_keg/water/keg = locate() in (rockhill ? tile(150,244) : tile(54,68))
	if(!keg || !actor.Adjacent(keg))
		return FALSE
	actor.used_intent = new /datum/intent/fill(actor,bucket)
	bucket.attack_obj(keg,actor)
	if(!bucket.reagents.has_reagent(/datum/reagent/water,60))
		return FALSE
	stage = "field"
	if(!follow_route(rockhill ? "W2 S4 E7 N2 W1" : "W6"))
		return FALSE
	actor.swap_hand()
	var/obj/structure/soil/soil = plant(plot,seed)
	if(!soil)
		return FALSE
	stage = "compost"
	var/obj/structure/composter/bin = locate() in (rockhill ? tile(153,242) : tile(47,70))
	if(!bin || !actor.Adjacent(bin))
		return FALSE
	bin.attack_hand(actor)
	var/obj/item/compost/fertilizer = actor.get_active_held_item()
	if(!istype(fertilizer))
		return FALSE
	soil.attackby(fertilizer,actor)
	if(!QDELETED(fertilizer) || soil.nutrition <= 0)
		return FALSE
	stage = "water"
	actor.swap_hand()
	soil.attackby(bucket,actor)
	actor.dropItemToGround(bucket)
	if(!soil.water || bucket.loc != actor.loc)
		return FALSE
	stage = "growth"
	return harvest(soil)

/datum/controller/subsystem/hamlet_grain_test/proc/harvest(obj/structure/soil/soil)
	for(var/i in 1 to 1200)
		if(soil.produce_ready || soil.plant_dead)
			break
		soil.process()
	if(!soil.produce_ready)
		return FALSE
	soil.attack_hand(actor)
	var/count = 0
	for(var/obj/item/natural/chaff/wheat/W in plot)
		count++
	log_world("GRAIN harvest=[count] steps=[steps] seed_price=[store.compute_pack_price(pack)]")
	return count >= 2

/datum/controller/subsystem/hamlet_grain_test/proc/delivery(quantity = 2)
	stage = "shuck"
	for(var/i in 1 to quantity)
		var/obj/item/natural/chaff/wheat/W = locate() in plot
		if(!W || !actor.Adjacent(W))
			return FALSE
		W.attack_right(actor)
		if(!QDELETED(W) || !istype(actor.get_active_held_item(),/obj/item/reagent_containers/food/snacks/grown/wheat))
			return FALSE
		if(quantity > 1)
			actor.swap_hand()
	stage = "market"
	var/before = steps
	if(!follow_route(rockhill ? "E3 N5 E7 N14 E1 N8 E2 N8 W1 N2 W1 N9 W1 N21 E1 N16 E11 N9 E2 N1 E2 N2" : "E10 N3 E7 N14 W1 N2 W4 N3 W4 N1") || !actor.Adjacent(depot))
		return FALSE
	stage = "deposit"
	var/datum/roguestock/stockpile/grain/R = locate() in SStreasury.stockpile_datums
	if(!R)
		return FALSE
	if(!sales)
		starting_stock = R.stockpile_amount
	for(var/i in 1 to quantity)
		var/obj/item/product = actor.get_active_held_item()
		if(!istype(product,/obj/item/reagent_containers/food/snacks/grown/wheat))
			return FALSE
		var/prior = SStreasury.get_balance(actor)
		R.refresh_auto_price()
		var/list/quote = R.get_quality_settlement(product)
		depot.attackby(product,actor)
		var/paid = SStreasury.get_balance(actor)-prior
		log_world("GRAIN sale [sales+1] expected=[quote["seller_payout"]] credited=[paid] stock=[R.stockpile_amount] balance=[SStreasury.get_balance(actor)]")
		if(!QDELETED(product) || paid <= 0 || paid != quote["seller_payout"] || R.stockpile_amount != starting_stock+sales+1)
			return FALSE
		sales++
		if(quantity > 1)
			actor.swap_hand()
	log_world("GRAIN delivery walk=[steps-before] sold=[sales]")
	return TRUE

/datum/controller/subsystem/hamlet_grain_test/proc/reinvest()
	stage = "bank"
	var/cost = store.compute_pack_price(pack)
	var/balance = SStreasury.get_balance(actor)
	if(!follow_route(rockhill ? "E3" : "E4 S1 E1") || !actor.Adjacent(bank) || bank.drilled || balance < cost)
		return FALSE
	bank.handle_withdraw_personal(actor,list("amount"=cost,"denomination"="BRONZE"))
	var/obj/item/roguecoin/copper/cash = actor.get_active_held_item()
	if(!istype(cash) || cash.get_real_price() != cost || SStreasury.get_balance(actor) != balance-cost)
		return FALSE
	stage = "silverface"
	if(!follow_route(rockhill ? "W7 S6 W8 S5 W1 S1" : "E4 N14 W2 N1 W3") || !actor.Adjacent(store))
		return FALSE
	if(store.budget || store.locked || (locate(/obj/item/seeds/wheat) in actor.loc))
		return FALSE
	store.attackby(cash,actor)
	if(!QDELETED(cash) || store.budget != cost)
		return FALSE
	var/datum/tgui/ui = new(actor,store,"Goldface")
	usr = actor
	store.ui_act("buy",list("ref"="[pack.type]"),ui,ui.state)
	qdel(ui)
	var/list/seeds = list()
	for(var/obj/item/seeds/wheat/W in actor.loc)
		if(W.type == /obj/item/seeds/wheat && W.atc_sealed)
			seeds += W
	log_world("GRAIN purchase cost=[cost] seeds=[length(seeds)] change=[store.budget] balance=[SStreasury.get_balance(actor)]")
	if(length(seeds) != 2 || store.budget || !grab(seeds[1]))
		return FALSE
	actor.swap_hand()
	if(!grab(seeds[2]))
		return FALSE
	stage = "return"
	if(!follow_route(rockhill ? "W3 S31 E1 S1 E1 S13 E1 S5 W2 S6 W1 S2 W1 S2 W1 S2 W1 S2 W1 S13 W1 S1 W4 S5 W1" : "E5 S29 W1 S5 W14 S3 W2"))
		return FALSE
	stage = "replant"
	if(actor.loc != bucket.loc || !plant(rockhill ? tile(155,242) : tile(49,70),seeds[2]))
		return FALSE
	var/obj/item/spare = seeds[1]
	return spare.loc == actor && SStreasury.get_balance(actor) == balance-cost

/datum/controller/subsystem/hamlet_grain_test/proc/transact(obj/structure/roguemachine/vendor/mobile/cart, mob/living/carbon/human/customer)
	var/obj/item/storage/keyring/merchant/foreign = new(customer)
	cart.attackby(foreign,customer)
	if(!cart.locked)
		return FALSE
	cart.attackby(keys,actor)
	if(cart.locked)
		return FALSE
	var/datum/tgui/owner = new(actor,cart,cart.tgui_id)
	usr = actor
	cart.ui_act("toggle_wheels",list(),owner,owner.state)
	if(cart.anchored)
		return FALSE
	cart.ui_act("toggle_wheels",list(),owner,owner.state)
	actor.swap_hand()
	var/obj/item/seeds/wheat/spare = actor.get_active_held_item()
	if(!istype(spare) || !cart.anchored)
		return FALSE
	cart.attackby(spare,actor)
	if(!(spare in cart.held_items))
		return FALSE
	var/group = cart.group_key(spare)
	cart.ui_act("set_price",list("key"=group,"price"=2),owner,owner.state)
	cart.attackby(keys,actor)
	if(!cart.locked || cart.held_items[spare]["PRICE"] != 2)
		return FALSE
	stage = "customer"
	usr = customer
	var/datum/tgui/buyer = new(customer,cart,cart.tgui_id)
	cart.ui_act("buy",list("key"=group,"amount"=1),buyer,buyer.state)
	if(spare.loc != cart || cart.profits)
		return FALSE
	var/obj/item/roguecoin/copper/cash = new(customer.loc,2)
	cash.attack_hand(customer)
	if(cash != customer.get_active_held_item())
		return FALSE
	cart.attackby(cash,customer)
	cart.ui_act("buy",list("key"=group,"amount"=1),buyer,buyer.state)
	qdel(buyer)
	if(!QDELETED(cash) || spare.loc != customer || cart.budget || cart.profits != 2)
		return FALSE
	stage = "profits"
	usr = actor
	cart.attackby(keys,actor)
	cart.ui_act("withdraw_profits",list(),owner,owner.state)
	qdel(owner)
	cart.attackby(keys,actor)
	var/obj/item/roguecoin/copper/proceeds = actor.get_active_held_item()
	log_world("GRAIN cart paid=2 received=[proceeds?.get_real_price()] locked=[cart.locked] anchored=[cart.anchored]")
	return proceeds?.get_real_price() == 2 && !cart.profits && cart.locked && cart.anchored

/datum/controller/subsystem/hamlet_grain_test/proc/farm_shop()
	stage = "cart"
	var/obj/structure/roguemachine/vendor/mobile/cart = locate() in tile(57,68)
	if(!cart || !cart.locked || !cart.anchored || !follow_route("E9") || !actor.Adjacent(cart))
		return FALSE
	// A shopper must be able to enter from the market without a farm key.
	stage = "market gate"
	var/turf/road = tile(65,72)
	var/mob/living/carbon/human/consistent/customer = new(road)
	customer.mind_initialize()
	customer.cmode = FALSE
	var/ok = follow_route("W7 S3",customer) && customer.Adjacent(cart) && transact(cart,customer)
	if(ok)
		stage = "return to market"
		var/obj/item/seeds/wheat/purchase = locate() in customer
		ok = purchase && follow_route("N3 E7",customer) && customer.loc == road && purchase.loc == customer
	log_world("GRAIN market customer returned=[!!ok] at [customer.x],[customer.y]")
	qdel(customer)
	return ok

/datum/controller/subsystem/hamlet_grain_test/proc/check()
	if(!depot || !store || !bank || !pack || !SStreasury.has_account(actor) || SStreasury.get_balance(actor))
		return FALSE
	if(!crop() || !delivery())
		return FALSE
	for(var/trip in 2 to 5)
		if(SStreasury.get_balance(actor) >= store.compute_pack_price(pack))
			break
		stage = "return to plot"
		var/needed = min(2,store.compute_pack_price(pack)-SStreasury.get_balance(actor))
		if(!follow_route(rockhill ? "W4 S6 W12 S37 E1 S1 E1 S13 E1 S5 W2 S6 W1 S2 W1 S2 W1 S2 W1 S2 W1 S13 W1 S1 W4 S5 W1" : "E4 S1 E5 S14 W1 S5 W14 S3 W2"))
			return FALSE
		var/remaining = 0
		for(var/obj/item/natural/chaff/wheat/W in plot)
			remaining++
		if(remaining < needed)
			// A Master Soilson leaves the wheat planted after the first harvest.
			stage = "additional harvest"
			var/obj/structure/soil/soil = get_soil_on_turf(plot)
			if(!soil?.plant || !actor.Adjacent(soil) || !grab(bucket))
				return FALSE
			soil.attackby(bucket,actor)
			actor.dropItemToGround(bucket)
			if(!harvest(soil))
				return FALSE
		if(!delivery(needed))
			return FALSE
	return reinvest() && (rockhill || farm_shop())

/datum/controller/subsystem/hamlet_grain_test/proc/prepare_inn()
	stage = "cook supplies"
	var/turf/pantry = tile(80,98)
	var/obj/structure/closet/crate/C = locate() in pantry
	if(!follow_route("S2 E3 N7 W4 S3") || !C || C.locked || !actor.Adjacent(C))
		return FALSE
	C.open(actor)
	var/obj/item/millstone/M = locate() in pantry
	if(!grab(M))
		return FALSE
	actor.swap_hand()
	var/obj/item/reagent_containers/glass/bucket/B
	for(var/obj/item/reagent_containers/glass/bucket/available in pantry)
		if(available.type == /obj/item/reagent_containers/glass/bucket)
			B = available
			break
	if(!grab(B))
		return FALSE
	C.close(actor)
	stage = "cook water"
	var/obj/item/roguebin/water/bin = locate() in tile(77,102)
	if(!follow_route("W1 N3 W1") || !bin || !actor.Adjacent(bin))
		return FALSE
	actor.used_intent = new /datum/intent/fill(actor,B)
	B.attack_obj(bin,actor)
	var/obj/structure/table/T = locate() in tile(77,100)
	if(!B.reagents.has_reagent(/datum/reagent/water,10) || !T || !actor.Adjacent(T))
		return FALSE
	stage = "cook table"
	T.attackby(B,actor,"icon-x=24;icon-y=8")
	actor.swap_hand()
	T.attackby(M,actor,"icon-x=8;icon-y=8")
	return M.loc == T.loc && B.loc == T.loc

// Follow the deposited stock through the inn. A different actor pays from the
// Cook's starting account and carries the purchases through the tavern doors.
/datum/controller/subsystem/hamlet_grain_test/proc/buy_grain()
	stage = "cook bank"
	var/datum/roguestock/stockpile/grain/R = locate() in SStreasury.stockpile_datums
	if(!R || !follow_route("E6 S6 W1 S5 W4 S1 W16 N1 W1 N1") || !actor.Adjacent(bank))
		return FALSE
	R.refresh_auto_price()
	var/price = R.withdraw_price * 2
	var/balance = SStreasury.get_balance(actor)
	bank.handle_withdraw_personal(actor,list("amount"=price,"denomination"="BRONZE"))
	var/obj/item/roguecoin/copper/cash = actor.get_active_held_item()
	if(!istype(cash) || cash.get_real_price() != price || SStreasury.get_balance(actor) != balance-price)
		return FALSE
	stage = "cook stockpile"
	if(!follow_route("W5 N1") || !actor.Adjacent(depot) || depot.withdraw_tab.budget)
		return FALSE
	depot.attackby(cash,actor)
	if(!QDELETED(cash) || depot.withdraw_tab.budget != price)
		return FALSE
	usr = actor
	var/datum/tgui/ui = new(actor,depot,"Stockpile")
	for(var/i in 1 to 2)
		depot.ui_act("withdraw",list("ref"=REF(R)),ui,ui.state)
		var/obj/item/grain = actor.get_active_held_item()
		if(!istype(grain,/obj/item/reagent_containers/food/snacks/grown/wheat) || !grain.stockpile_withdrawn)
			return FALSE
		actor.swap_hand()
	qdel(ui)
	log_world("GRAIN kitchen bought=2 paid=[price] stock=[R.stockpile_amount] balance=[SStreasury.get_balance(actor)]")
	if(depot.withdraw_tab.budget || R.stockpile_amount != starting_stock+sales-2)
		return FALSE
	stage = "kitchen"
	return follow_route("S1 E5 S1 E1 S1 E16 N1 E4 N5 E1 N6 W5 S1")

/datum/controller/subsystem/hamlet_grain_test/proc/bake()
	stage = "cook mill"
	var/turf/work = tile(77,100)
	var/obj/item/millstone/M = locate() in work
	var/obj/item/reagent_containers/glass/bucket/B = locate() in work
	if(!M || !B || !actor.Adjacent(M) || (locate(/obj/item/reagent_containers/powder/flour) in work))
		return FALSE
	for(var/i in 1 to 2)
		var/obj/item/grain = actor.get_active_held_item()
		if(!grain?.stockpile_withdrawn || !M.attackby(grain,actor) || !QDELETED(grain))
			return FALSE
		actor.swap_hand()
	stage = "cook dough"
	var/obj/item/reagent_containers/powder/flour/F = locate() in work
	if(!F || !grab(B))
		return FALSE
	F.attackby(B,actor)
	if(!F.water_added)
		return FALSE
	actor.swap_hand()
	F.attack_hand(actor)
	var/obj/item/reagent_containers/food/snacks/rogue/dough_base/base = locate() in work
	var/obj/item/reagent_containers/powder/flour/extra = locate() in work
	if(!base || !grab(extra))
		return FALSE
	base.attackby(extra,actor)
	var/obj/item/reagent_containers/food/snacks/rogue/dough/D = locate() in work
	if(!QDELETED(extra) || !grab(D))
		return FALSE
	stage = "cook oven"
	var/obj/machinery/light/rogue/oven/O = locate() in tile(78,102)
	if(!follow_route("N1") || !O?.on || !actor.Adjacent(O) || length(O.food))
		return FALSE
	O.attackby(D,actor,"icon-x=16;icon-y=24")
	if(!(D in O.food))
		return FALSE
	for(var/i in 1 to 180)
		if(O.donefoods)
			break
		O.process()
	if(!O.donefoods)
		return FALSE
	O.attack_hand(actor,"icon-x=16;icon-y=24")
	var/obj/item/reagent_containers/food/snacks/rogue/bread/loaf = actor.get_active_held_item()
	stage = "serve"
	var/obj/structure/table/T = locate() in tile(77,99)
	if(!istype(loaf) || !follow_route("S2") || !T || !actor.Adjacent(T))
		return FALSE
	T.attackby(loaf,actor,"icon-x=20;icon-y=24")
	return loaf.loc == T.loc

/datum/controller/subsystem/hamlet_grain_test/proc/inn()
	actor = new(tile(80,96))
	actor.mind_initialize()
	actor.cmode = FALSE
	actor.used_hand = 1
	actor.job = "Cook"
	actor.mind.assigned_role = actor.job
	keys = new /obj/item/roguekey/tavern(actor)
	var/datum/job/cook = SSjob.GetJobType(/datum/job/roguetown/cook)
	if(!cook)
		return FALSE
	SStreasury.create_bank_account(actor,cook.give_bank_account)
	var/datum/advclass/cook/job = new
	var/skill = /datum/skill/craft/cooking
	actor.adjust_skillrank(skill,job.subclass_skills[skill]-actor.get_skill_level(skill),TRUE)
	qdel(job)
	return prepare_inn() && buy_grain() && bake()

/datum/controller/subsystem/hamlet_grain_test/proc/run_test()
	actor = new(rockhill ? tile(148,244) : tile(50,65))
	actor.mind_initialize()
	actor.cmode = FALSE
	actor.used_hand = 1
	actor.job = "Soilson"
	actor.mind.assigned_role = actor.job
	keys = new /obj/item/storage/keyring/soilson(actor)
	SStreasury.create_bank_account(actor,0)
	var/datum/advclass/soilson/job = new
	var/skill = /datum/skill/labor/farming
	actor.adjust_skillrank(skill,job.subclass_skills[skill]-actor.get_skill_level(skill),TRUE)
	qdel(job)
	plot = rockhill ? tile(154,242) : tile(48,70)
	depot = locate() in (rockhill ? tile(180,336,3) : tile(56,92))
	bank = locate() in (rockhill ? tile(183,336,3) : tile(61,91))
	store = locate() in (rockhill ? tile(167,323,3) : tile(60,105))
	pack = SSmerchant.supply_packs[/datum/supply_pack/rogue/seeds/spelt]
	var/success = check()
	if(success && !rockhill)
		log_world("GRAIN farmer complete steps=[steps]")
		qdel(actor)
		success = inn()
	var/local_z = actor.z - SSmapping.station_start + 1
	log_world("GRAIN complete map=[SSmapping.current_map.map_name] success=[!!success] stage=[stage] position=[actor.x],[actor.y],[local_z] steps=[steps] sold=[sales]")
	qdel(actor)
