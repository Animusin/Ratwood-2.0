// Include only in a fresh, empty test world. Uses the loaded machines,
// normal door handlers and the contents of the Steward's locked chest.
SUBSYSTEM_DEF(hamlet_treasury_test)
	name = "Hamlet treasury test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/mob/living/carbon/human/consistent/actor
	var/obj/item/storage/keyring/steward/keys
	var/obj/item/roguekey/vault/vault_key
	var/steps = 0
	var/locks = 0
	var/stage = "start"

/datum/controller/subsystem/hamlet_treasury_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_treasury_test/proc/tile(x,y,z)
	return locate(x,y,SSmapping.station_start+z-1)

/datum/controller/subsystem/hamlet_treasury_test/proc/walk_route(route, turf/target)
	var/static/list/headings = list("E"=EAST,"W"=WEST,"N"=NORTH,"S"=SOUTH)
	var/obj/structure/mineral_door/behind
	var/obj/item/used
	for(var/part in splittext(route," "))
		var/direction = headings[copytext(part,1,2)]
		var/count = text2num(copytext(part,2))
		if(!direction || !count)
			return FALSE
		for(var/i in 1 to count)
			var/turf/next = get_step(actor,direction)
			var/turf/expected = next
			var/obj/structure/stairs/stair = locate() in actor.loc
			if(stair)
				expected = stair.get_transit_destination(direction) || next
			var/obj/structure/mineral_door/door = locate() in next
			if(door && !door.door_opened)
				if(door.locked)
					if(!actor.Adjacent(door))
						return FALSE
					used = door.lockid == "vault" ? vault_key : keys
					if(!used || used.loc != actor)
						return FALSE
					door.trykeylock(used,actor)
					if(door.locked)
						log_world("CASH locked [next.x],[next.y],[next.z] [door.lockid]")
						return FALSE
				actor.myPath = list(next)
				door.attack_hand(actor)
				sleep(5)
			actor.Move(next,direction)
			sleep(stair ? 3 : 1)
			if(get_turf(actor) != expected)
				log_world("CASH blocked toward [next.x],[next.y],[next.z] going [direction]")
				return FALSE
			steps++
			if(behind)
				if(!actor.Adjacent(behind))
					return FALSE
				if(behind.door_opened)
					behind.Close(TRUE)
					sleep(5)
				if(!behind.locked)
					behind.trykeylock(used,actor)
				if(!behind.locked || behind.door_opened)
					return FALSE
				locks++
				behind = null
				used = null
			if(door && used)
				behind = door
	return get_turf(actor) == target && !behind

/datum/controller/subsystem/hamlet_treasury_test/proc/visit_crown()
	var/obj/structure/roguemachine/steward/desk = SStreasury.steward_machine
	var/obj/structure/roguemachine/vaultbank/bank = SStreasury.find_jawbank_for_fund_id("crown")
	var/datum/fund/crown = SStreasury.discretionary_fund
	var/turf/start = tile(69,154,2)
	if(!(locate(/obj/effect/landmark/start/steward) in start) || !desk || !bank || bank.get_linked_fund() != crown)
		return FALSE
	actor = new(start)
	actor.job = "Steward"
	actor.mind_initialize()
	actor.mind.assigned_role = actor.job
	actor.cmode = FALSE
	actor.equipOutfit(/datum/outfit/job/roguetown/steward/basic)
	keys = locate() in actor
	stage = "office"
	if(!keys || !walk_route("E1 S6 W1 N1 W2 N1 W4 N1 W8 S8 W1 S4 W1 S1 W1 N1",tile(52,139,3)))
		return FALSE
	if(!actor.Adjacent(desk) || get_step(desk,desk.dir) != actor.loc)
		return FALSE
	stage = "office bank"
	if(!walk_route("S1 E2 N2 E1",tile(55,140,3)))
		return FALSE
	var/obj/structure/roguemachine/atm/atm = locate() in actor.loc
	if(!atm || !actor.Adjacent(atm) || atm.pixel_y != 32 || !get_step(atm,NORTH).density)
		return FALSE
	log_world("CASH office steps=[steps] locks=[locks] desk=[desk.x],[desk.y] atm=[atm.pixel_y]")
	if(!walk_route("W1 S2 W2 N1",tile(52,139,3)) || !actor.Adjacent(desk))
		return FALSE
	var/was_locked = desk.locked
	desk.attackby(keys,actor)
	if(desk.locked == was_locked)
		return FALSE
	if(desk.locked)
		desk.attackby(keys,actor)
	stage = "letter"
	if(!print_letter(desk))
		return FALSE
	stage = "chest"
	if(!walk_route("S1 E2 S2",tile(54,136,3)))
		return FALSE
	var/obj/structure/closet/crate/chest/C = locate() in tile(53,136,3)
	if(!C || !C.locked || !actor.Adjacent(C) || (locate(/obj/item/roguekey/vault) in keys))
		return FALSE
	vault_key = locate() in C
	C.trykeylock(keys,actor)
	if(!vault_key || C.locked || !C.open(actor) || !actor.Adjacent(vault_key))
		return FALSE
	vault_key.attack_hand(actor)
	C.close(actor)
	C.trykeylock(keys,actor)
	if(!C.locked || vault_key.loc != actor)
		return FALSE
	stage = "vault"
	if(!walk_route("N6 W1 N1 W3 S1 E3 N1 W3 S2 E16 N8",tile(66,149,1)))
		return FALSE
	if(!actor.Adjacent(bank) || get_step(bank,bank.dir) != actor.loc || !bank.can_withdraw(actor,10))
		return FALSE
	log_world("CASH vault steps=[steps] locks=[locks] bank=[bank.x],[bank.y]")
	var/before = crown.balance
	bank.disburse(actor,list("amount"=10))
	var/obj/item/roguecoin/gold/coin = locate() in actor
	if(!coin || coin.get_real_price() != 10 || crown.balance != before-10)
		return FALSE
	stage = "return key"
	if(!walk_route("S8 W16 N2 E3 S1 W3 N1 E4 S7",tile(54,136,3)) || !actor.Adjacent(C))
		return FALSE
	C.trykeylock(keys,actor)
	if(C.locked || !C.open(actor))
		return FALSE
	if(!actor.transferItemToLoc(vault_key,get_turf(C)))
		return FALSE
	C.close(actor)
	C.trykeylock(keys,actor)
	if(!C.locked || vault_key.loc != C)
		return FALSE
	stage = "deposit"
	if(!walk_route("N2 W2 N1",tile(52,139,3)) || !actor.Adjacent(desk) || coin.loc != actor)
		return FALSE
	desk.attackby(coin,actor)
	if(!QDELETED(coin) || crown.balance != before)
		return FALSE
	if(was_locked)
		desk.attackby(keys,actor)
	log_world("CASH deposited=10 key_returned=1 chest_locked=[C.locked] balanced=[before == crown.balance]")
	stage = "home"
	return desk.locked == was_locked && walk_route("S1 E2 N4 E2 N9 E13 S3 E1 N6 W1",start)

// The recipient stands beside the occupied chair. Exercise both the
// signature and the cooldown via the same action as the print link.
/datum/controller/subsystem/hamlet_treasury_test/proc/print_letter(obj/structure/roguemachine/steward/desk)
	var/turf/counter = tile(52,139,3)
	if(actor.loc != counter || desk.delivery_turf() != counter || (locate(/obj/item/citizenry_letter) in counter))
		return FALSE
	var/mob/living/carbon/human/consistent/visitor = new(tile(53,139,3))
	visitor.cmode = FALSE
	usr = actor
	desk.Topic(null,list("printresidency"=1))
	var/obj/item/citizenry_letter/letter = locate() in counter
	if(!letter || !letter.issuer_name || letter.issuer_name != actor.real_name || letter.issuer_year != CALENDAR_EPOCH_YEAR)
		return FALSE
	if(!visitor.Adjacent(letter) || HAS_TRAIT(visitor,TRAIT_RESIDENT))
		return FALSE
	letter.attack_hand(visitor)
	if(letter.loc != visitor)
		return FALSE
	letter.attack_self(visitor)
	desk.Topic(null,list("printresidency"=1))
	if(!QDELETED(letter) || !HAS_TRAIT(visitor,TRAIT_RESIDENT) || (locate(/obj/item/citizenry_letter) in counter))
		return FALSE
	log_world("CASH letter signed=1 collected=1 resident=1 duplicate=0")
	qdel(visitor)
	return TRUE

// A fixed offer avoids waiting for random ships. Two users share the
// counter. The second order for the same last unit must not charge again.
/datum/controller/subsystem/hamlet_treasury_test/proc/bulk_delivery()
	var/turf/counter = tile(60,103,3)
	var/obj/structure/roguemachine/goldface/shop = locate() in tile(60,102,3)
	var/obj/structure/roguemachine/vaultbank/bank = SStreasury.find_jawbank_for_fund_id("merchant")
	stage = "bulk counter"
	if(!shop || !bank || shop.delivery_turf() != counter || shop.locked || shop.budget || get_step(bank,bank.dir) != counter)
		return FALSE
	var/mob/living/carbon/human/consistent/merchant = new(counter)
	var/mob/living/carbon/human/consistent/aide = new(tile(58,103,3))
	merchant.job = "Merchant"
	aide.job = "Shophand"
	aide.cmode = FALSE
	aide.Move(tile(59,103,3),EAST)
	if(aide.loc != tile(59,103,3) || !aide.Adjacent(shop) || !merchant.Adjacent(bank) || !merchant.Adjacent(shop))
		return FALSE
	stage = "bulk offer"
	var/datum/trade_ship/ship = new
	ship.ship_id = "hamlet-test"
	ship.ship_name = "Grain barge"
	ship.dock_state = TRADE_SHIP_STATE_DOCKED
	var/list/offer = list("good"=TRADE_GOOD_GRAIN,"qty_target"=1,"qty_fulfilled"=0,"offered_price"=5)
	ship.bulk_supplies += list(offer)
	SSmerchant_trade.all_ships += ship
	var/list/order = list("ship_id"=ship.ship_id,"good"=TRADE_GOOD_GRAIN,"qty"="1")
	var/obj/item/roguecoin/gold/coin = new(counter,1)
	merchant.put_in_hands(coin)
	shop.attackby(coin,merchant)
	if(!QDELETED(coin) || shop.budget != 10)
		return FALSE
	var/datum/tgui/buyer = new(merchant,shop,"Goldface")
	var/datum/tgui/helper = new(aide,shop,"Goldface")
	usr = merchant
	shop.ui_act("bulk_buy",order,buyer,buyer.state)
	stage = "bulk pickup"
	var/obj/item/reagent_containers/food/snacks/grown/wheat/grain = locate() in counter
	var/paid = 10-shop.budget
	if(!grain || !grain.atc_sealed || !aide.Adjacent(grain) || paid != 5+round(SStreasury.get_tax_rate(TAX_CATEGORY_IMPORT_TARIFF)*5))
		return FALSE
	grain.attack_hand(aide)
	usr = aide
	shop.ui_act("bulk_buy",order,helper,helper.state)
	if(grain.loc != aide || offer["qty_fulfilled"] != 1 || shop.budget != 10-paid || (locate(/obj/item/reagent_containers/food/snacks/grown/wheat) in counter))
		return FALSE
	SSmerchant_trade.all_ships -= ship
	qdel(ship)
	qdel(buyer)
	qdel(helper)
	qdel(merchant)
	stage = "bulk obstruction"
	var/obj/structure/closet/crate/chest/obstacle = new(counter)
	if(!obstacle.density || shop.delivery_turf() != get_turf(shop))
		return FALSE
	qdel(obstacle)
	if(shop.delivery_turf() != counter)
		return FALSE
	aide.Move(tile(58,103,3),WEST)
	if(aide.loc != tile(58,103,3) || grain.loc != aide)
		return FALSE
	log_world("CASH bulk cost=[paid] collected=1 shared=1 duplicate=0 fallback=1 restored=1")
	qdel(aide)
	return TRUE

// Deposit a test coin. Check that refusing an unrelated job does not
// spend it, then draw the same amount as the service head.
/datum/controller/subsystem/hamlet_treasury_test/proc/visit_fund(id, title, turf/spot)
	var/obj/structure/roguemachine/vaultbank/bank = SStreasury.find_jawbank_for_fund_id(id)
	var/datum/fund/F = SStreasury.resolve_fund_by_id(id)
	if(!bank || !F || bank.get_linked_fund() != F || !SSjob.GetJob(title) || spot.density || spot != get_step(bank,bank.dir))
		return FALSE
	for(var/obj/blocker in spot)
		if(blocker.density)
			log_world("CASH [id] obstruction [blocker.type]")
			return FALSE
	var/mob/living/carbon/human/consistent/H = new(spot)
	H.job = "Archivist"
	H.mind_initialize()
	H.mind.assigned_role = H.job
	if(!H.Adjacent(bank) || bank.can_withdraw(H,10))
		return FALSE
	var/balance = F.balance
	var/obj/item/roguecoin/gold/coin = new(spot,1)
	H.put_in_hands(coin)
	if(coin.loc != H || coin.get_real_price() != 10)
		return FALSE
	bank.attackby(coin,H)
	if(!QDELETED(coin) || F.balance != balance+10)
		return FALSE
	bank.disburse(H,list("amount"=10))
	if(F.balance != balance+10 || H.get_active_held_item())
		return FALSE
	H.job = title
	H.mind.assigned_role = title
	if(!bank.can_withdraw(H,10))
		return FALSE
	bank.disburse(H,list("amount"=10))
	var/obj/item/roguecoin/gold/received = locate() in H
	if(F.balance != balance || !received || received.get_real_price() != 10)
		return FALSE
	log_world("CASH [id] [title] denied_other=1 deposit=10 withdrawn=10 restored=[balance] front=[spot == get_step(bank,bank.dir)]")
	qdel(H)
	return TRUE

// Start with an agreed guild charter. The normal desk handler still checks
// the role, partner, waiting period, signet, writ and key delivery.
/datum/controller/subsystem/hamlet_treasury_test/proc/visit_council()
	var/turf/start = tile(66,155,2)
	var/turf/desk = tile(76,158,2)
	var/obj/structure/roguemachine/ministry_bureau/bureau = SSroguemachine.ministry_bureau
	stage = "councillor start"
	if(!(locate(/obj/effect/landmark/start/councillor) in start) || !bureau || bureau.delivery_turf() != desk)
		return FALSE
	QDEL_NULL(actor)
	actor = new(start)
	actor.job = /datum/job/roguetown/councillor::title
	actor.mind_initialize()
	actor.mind.assigned_role = actor.job
	actor.cmode = FALSE
	actor.equipOutfit(/datum/outfit/job/roguetown/councillor/basic)
	keys = locate() in actor
	stage = "council threshold"
	if(!keys || !walk_route("S1 E4 S1 E3 N2 E3 N3",desk) || !actor.Adjacent(bureau))
		return FALSE
	stage = "charter"
	var/mob/living/carbon/human/consistent/sponsor = new(tile(72,156,2))
	sponsor.job = "Guildmaster"
	sponsor.real_name = "Master Weaver"
	sponsor.mind_initialize()
	sponsor.mind.assigned_role = sponsor.job
	var/datum/ministry/guild/office = new
	if(GLOB.ministry_charters[sponsor.job] != office.type || (locate(/obj/item/roguekey/crafterguild) in desk))
		return FALSE
	office.councillor = actor
	office.partner = sponsor
	actor.ministry_pending = office
	sponsor.ministry_partner = office
	bureau.attack_hand(actor)
	var/obj/item/roguekey/crafterguild/key = locate() in desk
	if(!office.active || actor.ministry_active != office || !key || !office.ring || office.ring.loc != actor)
		return FALSE
	if(!office.writ || office.ring.paired_writ != office.writ || office.writ.mailedto != sponsor.real_name)
		return FALSE
	actor.put_in_hands(key)
	stage = "council return"
	if(key.loc != actor || !walk_route("S3 W3 S2 W3 N1 W4 N1",start))
		return FALSE
	log_world("CASH ministry active=[office.active] writ=[office.writ.mailedto] key=[key.loc == actor] returned=1")
	return TRUE

/datum/controller/subsystem/hamlet_treasury_test/proc/audience()
	var/turf/seat = tile(66,160,2)
	var/obj/structure/lever/lever = locate() in tile(65,160,2)
	var/obj/structure/floordoor/panel = locate() in tile(66,156,2)
	if(!lever || !panel || panel.togg || !(panel in lever.redstone_attached) || !(locate(/obj/effect/landmark/start/lord) in seat))
		return FALSE
	var/mob/living/carbon/human/consistent/lord = new(seat)
	if(!lord.Adjacent(lever))
		return FALSE
	for(var/open in list(TRUE,FALSE))
		lever.attack_hand(lord)
		sleep(10)
		if(panel.togg != open || !!(panel.obj_flags & BLOCK_Z_OUT_DOWN) == open)
			return FALSE
	qdel(lord)
	var/obj/structure/winch/winch = locate() in tile(66,149,3)
	var/obj/structure/gate/gate = locate() in tile(65,146,2)
	var/mob/living/carbon/human/consistent/attendant = new(tile(66,150,3))
	if(!winch || !gate || gate.attached_to != winch || winch.attached_gate != gate || gate.density || !attendant.Adjacent(winch))
		return FALSE
	for(var/closed in list(TRUE,FALSE))
		winch.attack_hand(attendant)
		sleep(20)
		if(gate.density != closed || gate.isSwitchingStates)
			return FALSE
	qdel(attendant)
	log_world("CASH audience hatch=restored entrance=restored")
	return TRUE

/datum/controller/subsystem/hamlet_treasury_test/proc/run_checks()
	var/errors = 0
	if(!visit_crown())
		log_world("CASH failed [stage] at [actor?.x],[actor?.y],[actor?.z] steps=[steps] locks=[locks]")
		errors++
	else
		log_world("CASH returned steps=[steps] locks=[locks]")
	if(!visit_fund("merchant","Merchant",tile(60,103,3)))
		errors++
	if(!visit_fund("church","Bishop",tile(80,125,3)))
		errors++
	if(!visit_fund("bathhouse","Bathmaster",tile(78,98,1)))
		errors++
	if(!visit_fund("innkeeper","Innkeeper",tile(79,103,1)))
		errors++
	if(!visit_council())
		log_world("CASH failed [stage] at [actor?.x],[actor?.y],[actor?.z] steps=[steps] locks=[locks]")
		errors++
	if(!audience())
		log_world("CASH failed audience")
		errors++
	if(!bulk_delivery())
		log_world("CASH failed [stage]")
		errors++
	log_world("CASH complete errors=[errors]")
