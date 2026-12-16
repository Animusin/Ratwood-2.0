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
	log_world("CASH complete errors=[errors]")
