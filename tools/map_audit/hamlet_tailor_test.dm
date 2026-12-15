// Destructive. Include only in a local disposable Hamlet DME.
// A customer brings coins. All materials, equipment and keys come from the
// live shop, job outfit and role definitions.
SUBSYSTEM_DEF(hamlet_tailor_test)
	name = "Hamlet tailoring commission"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

	var/mob/living/carbon/human/consistent/actor
	var/mob/living/carbon/human/consistent/buyer
	var/obj/item/storage/keyring/tailor/keys
	var/obj/structure/roguemachine/escrow/tailor/board
	var/datum/crafting_recipe/roguetown/sewing/tunic/recipe
	var/datum/escrow_order/order
	var/obj/item/clothing/suit/roguetown/shirt/tunic/white/product
	var/price
	var/steps = 0
	var/stage = "start"

/datum/controller/subsystem/hamlet_tailor_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_test)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_tailor_test/proc/tile(x,y,z = 2)
	return locate(x,y,SSmapping.station_start+z-1)

/datum/controller/subsystem/hamlet_tailor_test/proc/follow_route(route)
	var/static/list/headings = list("E"=EAST,"W"=WEST,"N"=NORTH,"S"=SOUTH)
	for(var/i in 1 to length(route))
		var/d = headings[copytext(route,i,i+1)]
		var/turf/next = get_step(actor,d)
		var/turf/dest = next
		var/obj/structure/stairs/stair = locate() in actor.loc
		if(stair)
			dest = stair.get_transit_destination(d) || next
		actor.Move(next,d)
		sleep(stair ? 3 : 1)
		if(get_turf(actor) != dest)
			log_world("TAILOR blocked [actor.x],[actor.y],[actor.z] toward [next.x],[next.y],[next.z]")
			return FALSE
		steps++
	return TRUE

// Both directions require a key. Never leave the workshop open behind us.
/datum/controller/subsystem/hamlet_tailor_test/proc/threshold(outward)
	var/obj/structure/mineral_door/door = locate() in tile(50,104)
	if(!door?.locked || !actor.Adjacent(door))
		return FALSE
	door.trykeylock(keys,actor)
	if(door.locked)
		return FALSE
	actor.myPath = list(get_turf(door))
	door.attack_hand(actor)
	sleep(5)
	if(!follow_route(outward ? "NN" : "SS") || !actor.Adjacent(door))
		return FALSE
	if(door.door_opened)
		door.Close(TRUE)
		sleep(5)
	if(!door.locked)
		door.trykeylock(keys,actor)
	return door.locked && !door.door_opened

// The shop window is one level below the start. Use the same equip and
// removal handlers as the fitting menu while carrying the stock by hand.
/datum/controller/subsystem/hamlet_tailor_test/proc/refit(obj/structure/mannequin/male/stand, slot, kind, zone)
	if(!stand || !actor.Adjacent(stand) || stand.unchangeable || stand.tipped_over)
		return FALSE
	var/obj/item/I = stand.clothing[slot]
	if(!I || I.type != kind || I.loc != stand)
		return FALSE
	stand.MannequinUnequip(I,slot)
	if(!pick_up(I))
		return FALSE
	stand.FinalEquipCheck(actor,I,zone)
	if(stand.clothing[slot] != I || I.loc != stand)
		return FALSE
	log_world("TAILOR refit [stand.x],[stand.y] [slot] [I.type]")
	return TRUE

/datum/controller/subsystem/hamlet_tailor_test/proc/showroom()
	stage = "shop stairs"
	if(!follow_route("NEEESWWWW") || actor.loc != tile(49,102,1))
		return FALSE
	var/obj/structure/mirror/glass = locate() in tile(50,102,1)
	var/obj/structure/mannequin/male/spare = locate() in tile(48,102,1)
	if(!glass || !actor.Adjacent(glass) || !spare || !actor.Adjacent(spare))
		return FALSE
	stage = "robe"
	var/obj/structure/mannequin/male/dress = locate() in tile(48,101,1)
	if(!follow_route("S") || !refit(dress,"armor",/obj/item/clothing/suit/roguetown/shirt/robe,BODY_ZONE_CHEST))
		return FALSE
	stage = "window"
	var/obj/structure/mannequin/male/suit = locate() in tile(48,100,1)
	if(!follow_route("S") || !refit(suit,"armor",/obj/item/clothing/suit/roguetown/shirt/tunic,BODY_ZONE_CHEST))
		return FALSE
	if(!refit(suit,"pants",/obj/item/clothing/under/roguetown/tights,BODY_ZONE_L_LEG))
		return FALSE
	stage = "showroom return"
	return follow_route("NEEEENNWWWS") && actor.loc == tile(50,102)

/datum/controller/subsystem/hamlet_tailor_test/proc/post()
	stage = "catalog"
	board = locate() in tile(52,104)
	if(!board?.locked || length(board.orders) || board.budget)
		return FALSE
	recipe = locate() in board.catalog
	if(!recipe || !buyer.Adjacent(board) || board.is_guild_member(buyer))
		return FALSE
	stage = "deposit"
	board.manifest_change(buyer,recipe,1)
	price = board.manifest_total(buyer)
	if(price <= 0 || price != board.recipe_price(recipe))
		return FALSE
	board.submit_manifest(buyer)
	if(length(board.orders))
		return FALSE
	var/remaining = price
	while(remaining > 0)
		var/count = min(remaining,20)
		var/obj/item/roguecoin/copper/cash = new(buyer.loc,count)
		if(!buyer.put_in_hands(cash) || cash.get_real_price() != count)
			return FALSE
		board.attackby(cash,buyer)
		if(!QDELETED(cash))
			return FALSE
		remaining -= count
	board.submit_manifest(buyer)
	if(length(board.orders) != 1 || board.budget != price)
		return FALSE
	order = board.orders[1]
	board.claim_order(order,buyer)
	if(order.status != "open" || order.deposited != price)
		return FALSE
	log_world("TAILOR posted [recipe.name] deposit=[price] unqualified claim refused")
	stage = "claim"
	if(!buyer.Move(tile(53,105),EAST) || !follow_route("N") || !threshold(TRUE) || !follow_route("NEES"))
		return FALSE
	if(!actor.Adjacent(board) || !board.is_guild_member(actor))
		return FALSE
	board.claim_order(order,actor)
	board.complete_order(order,actor)
	if(order.status != "claimed" || order.smith_name != actor.real_name || order.deposited != price)
		return FALSE
	return follow_route("NWWS") && threshold(FALSE)

/datum/controller/subsystem/hamlet_tailor_test/proc/pick_up(obj/item/I)
	if(!I || actor.get_active_held_item() || !actor.Adjacent(I))
		return FALSE
	I.attack_hand(actor)
	return I == actor.get_active_held_item()

/datum/controller/subsystem/hamlet_tailor_test/proc/sew()
	stage = "upstairs"
	if(!follow_route("SSWWNNNEESSSEEENN") || actor.loc != tile(53,103,3))
		return FALSE
	var/turf/table = tile(54,102,3)
	var/obj/item/natural/bundle/fibers/fiber = locate() in table
	var/obj/item/needle/needle = locate() in table
	var/obj/machinery/loom/loom = locate() in tile(51,103,3)
	stage = "weave"
	if(!loom || loom.storedfiber || !needle || !pick_up(fiber) || !follow_route("W") || !actor.Adjacent(loom))
		return FALSE
	var/amount = fiber.amount
	loom.attackby(fiber,actor)
	if(!QDELETED(fiber) || loom.storedfiber != amount)
		return FALSE
	loom.attack_hand(actor)
	var/list/cloth = list()
	for(var/obj/item/natural/cloth/piece in loom.loc)
		cloth += piece
	log_world("TAILOR fibers=[amount] cloth=[length(cloth)] remaining=[loom.storedfiber]")
	if(loom.storedfiber || length(cloth) != amount || amount != recipe.reqs[/obj/item/natural/cloth])
		return FALSE
	stage = "carry"
	if(!pick_up(cloth[1]))
		return FALSE
	actor.swap_hand()
	if(!pick_up(cloth[2]) || !follow_route("ES") || !actor.Adjacent(needle))
		return FALSE
	stage = "tunic"
	var/datum/component/personal_crafting/C = actor.GetComponent(/datum/component/personal_crafting)
	actor.setDir(EAST)
	if(!C || !C.construct_item(actor,recipe))
		return FALSE
	product = locate() in table
	if(!product?.was_crafted || !QDELETED(cloth[1]) || !QDELETED(cloth[2]) || needle.loc != table)
		return FALSE
	log_world("TAILOR sewn [product.type] on table [table.x],[table.y] skill=[actor.get_skill_level(/datum/skill/craft/sewing)]")
	stage = "display"
	if(!pick_up(product) || !follow_route("SWW"))
		return FALSE
	var/obj/structure/mannequin/male/stand = locate() in tile(51,100,3)
	if(!stand || !actor.Adjacent(stand) || stand.clothing["shirt"])
		return FALSE
	stand.FinalEquipCheck(actor,product,BODY_ZONE_PRECISE_STOMACH)
	if(stand.clothing["shirt"] != product || product.loc != stand)
		return FALSE
	log_world("TAILOR displayed [product.type] on [stand.x],[stand.y]")
	stand.MannequinUnequip(product,"shirt")
	return pick_up(product)

/datum/controller/subsystem/hamlet_tailor_test/proc/dye_order()
	stage = "dye"
	var/obj/machinery/gear_painter/vat = locate() in tile(48,100,3)
	if(!vat || vat.inserted || !vat.is_operational() || !follow_route("WWS") || !actor.Adjacent(vat))
		return FALSE
	var/obj/item/book/rogue/swatchbook/samples = locate() in actor.GetAllContents()
	if(!samples || actor.get_active_held_item() != product)
		return FALSE
	// Stand in for the client-only colour picker, then use the station handlers.
	usr = actor
	vat.attackby(product,actor)
	if(vat.inserted != product || product.loc != vat)
		return FALSE
	samples.open = TRUE
	samples.swatchbookcolor = "#7894BB"
	vat.attackby(samples,actor)
	if(vat.activecolor != samples.swatchbookcolor)
		return FALSE
	vat.Topic(null,list("paint_primary"=1))
	if(vat.inserted == product)
		vat.Topic(null,list("eject"=1))
	if(vat.inserted || product.loc != vat.loc || !product.atom_colours || product.atom_colours[FIXED_COLOUR_PRIORITY] != samples.swatchbookcolor)
		return FALSE
	if(!pick_up(product) || !follow_route("NEE"))
		return FALSE
	log_world("TAILOR dyed [product.type] at [vat.x],[vat.y] color=[samples.swatchbookcolor]")
	return TRUE

/datum/controller/subsystem/hamlet_tailor_test/proc/deliver()
	stage = "return"
	if(!follow_route("WNNNWWSSSEENN") || !threshold(TRUE) || !follow_route("NEES") || !actor.Adjacent(board))
		return FALSE
	stage = "deliver"
	if(actor.get_active_held_item() != product)
		return FALSE
	board.attackby(product,actor)
	if(product.loc != board || !order.is_fulfilled())
		return FALSE
	board.complete_order(order,buyer)
	if(order.deposited != price || order.status != "claimed")
		return FALSE
	board.complete_order(order,actor)
	var/paid = 0
	for(var/obj/item/roguecoin/cash in actor.held_items)
		paid += cash.get_real_price()
	for(var/obj/item/roguecoin/cash in actor.loc)
		paid += cash.get_real_price()
	log_world("TAILOR paid=[paid] expected=[price] retained=[board.budget]")
	if(paid != price || order.status != "complete" || order.deposited || board.budget)
		return FALSE
	board.collect_order(order,actor)
	if(product.loc != board || !follow_route("NWWS") || !threshold(FALSE) || !follow_route("S"))
		return FALSE
	stage = "collect"
	if(!buyer.Move(tile(52,105),WEST) || !buyer.Adjacent(board))
		return FALSE
	board.collect_order(order,buyer)
	if(length(board.orders) || product.loc != board.loc || !buyer.Adjacent(product))
		return FALSE
	product.attack_hand(buyer)
	if(product.loc != buyer || actor.loc != tile(50,102))
		return FALSE
	stage = "wear"
	log_world("TAILOR buyer=[buyer.dna.species.type] fits=[buyer.dna.species.type in product.allowed_race] gender=[buyer.gender] shirt=[buyer.wear_shirt]")
	if(!buyer.equip_to_slot_if_possible(product,SLOT_SHIRT))
		return FALSE
	return buyer.get_item_by_slot(SLOT_SHIRT) == product && product.atom_colours[FIXED_COLOUR_PRIORITY] == "#7894BB"

/datum/controller/subsystem/hamlet_tailor_test/proc/run_test()
	var/turf/start = tile(50,102)
	if(!(locate(/obj/effect/landmark/start/tailor) in start))
		CRASH("Missing Tailor start")
	actor = new(start)
	actor.job = "Tailor"
	actor.real_name = "Tailor Test"
	actor.mind_initialize()
	actor.mind.assigned_role = actor.job
	actor.cmode = FALSE
	var/datum/job/J = SSjob.GetJob(actor.job)
	for(var/trait in J.job_traits)
		ADD_TRAIT(actor,trait,JOB_TRAIT)
	var/datum/advclass/tailor/job = new
	var/skill = /datum/skill/craft/sewing
	actor.adjust_skillrank(skill,job.subclass_skills[skill]-actor.get_skill_level(skill),TRUE)
	actor.equipOutfit(job.outfit)
	qdel(job)
	for(var/obj/item/storage/keyring/tailor/ring in actor.GetAllContents())
		keys = ring
		break
	buyer = new(tile(52,105))
	// The bare test human is not a playable race. Use a character
	// accepted by normal clothing checks before taking the order.
	log_world("TAILOR base species=[buyer.dna.species.type]")
	buyer.set_species(/datum/species/human/northern)
	buyer.real_name = "Customer Test"
	buyer.mind_initialize()
	buyer.cmode = FALSE
	var/success = keys && HAS_TRAIT(actor,TRAIT_EFFICIENT_WEAVER) && showroom() && post() && sew() && dye_order() && deliver()
	log_world("TAILOR complete success=[!!success] stage=[stage] steps=[steps] actor=[actor.x],[actor.y],[actor.z]")
	qdel(actor)
	qdel(buyer)
