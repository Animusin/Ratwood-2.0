// Include only in a disposable, offline Hamlet world. Do not mix with other actors.
SUBSYSTEM_DEF(hamlet_passage_test)
	name = "Hamlet passage checks"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/errors = 0
	var/base_z
	var/check_mountain = FALSE
	var/mob/living/carbon/human/consistent/actor

/datum/controller/subsystem/hamlet_passage_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	base_z = SSmapping.station_start
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_passage_test/proc/fail(reason)
	errors++
	log_world("PASSAGE failed [reason]")

/datum/controller/subsystem/hamlet_passage_test/proc/begin(turf/start)
	QDEL_NULL(actor)
	actor = new(start)
	actor.cmode = FALSE
	actor.physiology.do_after_speed = 0.1

/datum/controller/subsystem/hamlet_passage_test/proc/try_passage(turf/target, direction)
	// Even a clear pass can roll a blocking boulder on the next load.
	if(check_mountain && istype(target,/turf/open/floor/rogue/dirt/road) && istype(get_area(target),/area/rogue/outdoors/mountains))
		fail("mountain generation on footpath [target.x],[target.y],[target.z]")
		return FALSE
	actor.Move(get_step(actor, direction), direction)
	sleep(1)
	if(actor.loc != target)
		log_world("PASSAGE stopped [actor.x],[actor.y],[actor.z] toward [target.x],[target.y],[target.z]")
		return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_passage_test/proc/check_levels(label, low, high, left, right, expected_steps, expected_singles, expected_rungs)
	var/steps = 0
	var/singles = 0
	var/rungs = 0
	for(var/obj/structure/stairs/S in world)
		if(S.z < low || S.z > high || S.x < left || S.x > right)
			continue
		var/turf/upper = S.get_target_loc(S.dir)
		if(!upper)
			if(!S.get_target_loc(REVERSE_DIR(S.dir)))
				singles++
			continue
		var/obj/structure/stairs/back = locate() in upper
		if(upper.z > high || upper.x < left || upper.x > right || !back || back.get_target_loc(REVERSE_DIR(S.dir)) != S.loc)
			fail("stair pair [S.x],[S.y],[S.z]")
			continue
		begin(S.loc)
		if(!try_passage(upper,S.dir) || !try_passage(S.loc,REVERSE_DIR(S.dir)))
			fail("stair travel [S.x],[S.y],[S.z]")
			continue
		steps++
	for(var/obj/structure/ladder/L in world)
		if(L.z < low || L.z > high || L.x < left || L.x > right)
			continue
		if((!L.up && !L.down) || (L.up && L.up.down != L) || (L.down && L.down.up != L))
			fail("ladder link [L.x],[L.y],[L.z]")
			continue
		var/obj/structure/ladder/U = L.up
		if(!U)
			continue
		if(U.z > high || U.z != L.z+1 || U.x != L.x || U.y != L.y)
			fail("ladder destination [L.x],[L.y],[L.z]")
			continue
		begin(L.loc)
		// Avoid the client's up/down prompt at a middle landing.
		L.travel(TRUE,actor,FALSE,U)
		if(actor.loc != U.loc)
			fail("ladder ascent [L.x],[L.y],[L.z]")
			continue
		U.travel(FALSE,actor,FALSE,L)
		if(actor.loc != L.loc)
			fail("ladder descent [U.x],[U.y],[U.z]")
			continue
		rungs++
	QDEL_NULL(actor)
	log_world("PASSAGE [label] stairs=[steps] singles=[singles] ladders=[rungs]")
	if(label == "dungeon")
		// Different templates in every round. Every attempted crossing must still succeed.
		if(!steps || rungs < 2)
			fail("empty dungeon")
	else if(steps != expected_steps || singles != expected_singles || rungs != expected_rungs)
		fail("unexpected totals in [label]")

/datum/controller/subsystem/hamlet_passage_test/proc/follow_steps(list/dirs)
	for(var/dir in dirs)
		var/obj/structure/stairs/S = locate() in actor.loc
		if(!try_passage(S ? S.get_transit_destination(dir) : get_step(actor,dir),dir))
			return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_passage_test/proc/disembark(turf/start)
	begin(start)
	var/across = start.x == 120 ? EAST : WEST
	if(!follow_steps(list(across)))
		return FALSE
	while(actor.y < 65)
		if(!follow_steps(list(NORTH)))
			return FALSE
	if(!follow_steps(list(across)))
		return FALSE
	if(actor.y == 65 && !follow_steps(list(NORTH)))
		return FALSE
	if(actor.loc != locate(122,66,base_z))
		return FALSE
	if(!follow_steps(list(NORTH,NORTH,WEST,WEST,SOUTH,SOUTH,WEST,WEST,WEST,WEST,WEST)))
		return FALSE
	return actor.loc == locate(115,66,base_z+1)

/datum/controller/subsystem/hamlet_passage_test/proc/cabin(x)
	var/turf/outside = locate(x,60,base_z+1)
	var/obj/structure/mineral_door/door = locate() in locate(x,59,base_z+1)
	if(!door || door.lockid != "merc" || !door.locked || door.door_opened)
		return FALSE
	begin(outside)
	actor.myPath = list(door.loc)
	door.attack_hand(actor)
	sleep(5)
	if(door.door_opened || !door.locked)
		return FALSE
	var/obj/item/roguekey/mercenary/key = new(actor)
	door.trykeylock(key, actor)
	if(door.locked)
		return FALSE
	actor.myPath = list(door.loc)
	door.attack_hand(actor)
	sleep(5)
	if(!door.door_opened || !follow_steps(list(SOUTH,SOUTH,NORTH,NORTH)) || actor.loc != outside)
		return FALSE
	if(door.door_opened)
		door.Close(TRUE)
	sleep(5)
	door.trykeylock(key,actor)
	return door.locked && !door.door_opened

/datum/controller/subsystem/hamlet_passage_test/proc/hatch()
	var/turf/start = locate(117,65,base_z+1)
	begin(start)
	if(!follow_steps(list(EAST,EAST,EAST,NORTH,NORTH,NORTH,NORTH,EAST,EAST,NORTH,NORTH,NORTH)))
		return FALSE
	var/obj/structure/lever/L = locate() in locate(122,73,base_z+1)
	var/obj/structure/bars/grille/G = locate() in locate(122,71,base_z+1)
	var/obj/structure/bars/grille/fixed = locate() in locate(122,70,base_z+1)
	if(!L || !G || !fixed || !actor.Adjacent(L) || !(G in L.redstone_attached) || G.togg || fixed.togg)
		return FALSE
	for(var/open in list(TRUE,FALSE))
		L.attack_hand(actor)
		sleep(6)
		if(G.togg != open || fixed.togg || !!(G.obj_flags & BLOCK_Z_IN_UP) == open)
			return FALSE
	if(!follow_steps(list(SOUTH,SOUTH,SOUTH,WEST,WEST,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST)))
		return FALSE
	return actor.loc == start

// In a disposable world only. Open the leaf to isolate geometry from key checks.
// A shutter above a counter is a service window, not a pedestrian door.
/datum/controller/subsystem/hamlet_passage_test/proc/dry(turf/T)
	if(!T || T.density || !(istype(T,/turf/open/floor) || (istype(T,/turf/open/transparent/openspace) && T.platform_atom_count)))
		return FALSE
	for(var/obj/O in T)
		if(O.density)
			return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_passage_test/proc/footprint(turf/T)
	var/local_z = T.z - base_z
	return T.x <= 128 && ((local_z >= 0 && local_z <= 4) || (local_z >= 7 && local_z <= 9 && T.y <= 128))

/datum/controller/subsystem/hamlet_passage_test/proc/visit(turf/T, atom/target)
	if(!dry(T))
		return FALSE
	for(var/d in GLOB.cardinals)
		var/turf/from = get_step(T,d)
		if(!dry(from) || (locate(/obj/structure/stairs) in from))
			continue
		actor.forceMove(from)
		actor.Move(T,REVERSE_DIR(d))
		if(actor.loc != T || !actor.Adjacent(target))
			continue
		actor.Move(from,d)
		if(actor.loc == from)
			return TRUE
	return FALSE

/datum/controller/subsystem/hamlet_passage_test/proc/check_delivery(obj/structure/roguemachine/M)
	var/turf/destination = M.delivery_turf()
	if(destination == M.loc || !visit(destination,M))
		fail("delivery side [M.type] [M.x],[M.y]")
		return
	if(!istype(M,/obj/structure/roguemachine/escrow))
		return
	var/obj/structure/roguemachine/escrow/E = M
	actor.forceMove(destination)
	var/datum/escrow_order/order = new
	var/obj/item/paper/sample = new(E)
	order.status = "complete"
	order.delivered_items += sample
	E.orders += order
	order.commissioner_name = "Different customer"
	E.collect_order(order,actor)
	if(sample.loc != E || !(order in E.orders))
		fail("wrong customer accepted [M.type]")
	order.commissioner_name = E.escrow_key(actor)
	E.collect_order(order,actor)
	if(sample.loc != destination || (order in E.orders) || length(order.delivered_items))
		fail("order collection [M.type]")
	else
		sample.attack_hand(actor)
		if(!actor.is_holding(sample))
			fail("order pickup [M.type]")
		else
			log_world("PASSAGE pickup [M.type] held=1")
	E.orders -= order
	qdel(sample)
	qdel(order)
	log_world("PASSAGE order [M.type] output=[destination.x],[destination.y]")

/datum/controller/subsystem/hamlet_passage_test/proc/counters()
	var/mounts = 0
	var/kiosks = 0
	var/workstations = 0
	var/deliveries = 0
	begin(locate(66,110,base_z+1))
	for(var/obj/structure/roguemachine/M in world)
		if(!isturf(M.loc) || !footprint(M.loc) || istype(M,/obj/structure/roguemachine/camera) || istype(M,/obj/structure/roguemachine/balloon_pad) || istype(M,/obj/structure/roguemachine/chimeric_heart_beast))
			continue
		if(M.delivery_dir)
			check_delivery(M)
			deliveries++
		else if(M.delivery_turf() != M.loc)
			fail("unexpected delivery override [M.type]")
		var/found = FALSE
		if(abs(M.pixel_x)+abs(M.pixel_y) == 32)
			var/turf/support = locate(M.x + M.pixel_x/32, M.y + M.pixel_y/32, M.z)
			found = istype(support,/turf/closed) && visit(M.loc,M)
			mounts++
		else
			for(var/d in GLOB.cardinals)
				if(visit(get_step(M,d),M))
					found = TRUE
					break
			kiosks++
		if(!found)
			fail("terminal [M.type] [M.x],[M.y],[M.z-base_z+1]")
		CHECK_TICK
	// Production stations are separate from roguemachine terminals.
	for(var/obj/machinery/station in world)
		if(!isturf(station.loc) || !footprint(station.loc) || istype(station,/obj/machinery/light))
			continue
		var/reached = FALSE
		for(var/side in GLOB.cardinals)
			if(visit(get_step(station,side),station))
				reached = TRUE
				break
		if(!reached)
			fail("workstation [station.type] [station.x],[station.y],[station.z-base_z+1]")
		workstations++
		CHECK_TICK
	QDEL_NULL(actor)
	if(mounts != 87 || kiosks != 35 || workstations != 38 || deliveries != 5)
		fail("terminal count changed")
	log_world("PASSAGE mounted=[mounts] other=[kiosks] workstations=[workstations] deliveries=[deliveries]")

// The Heart Beast occupies six solid turfs above its operating row.
// Test this separately from single-tile terminals after the delayed rack link.
/datum/controller/subsystem/hamlet_passage_test/proc/sanctum()
	var/z = base_z+2
	var/turf/start = locate(85,115,z)
	begin(start)
	var/obj/structure/mineral_door/door = locate() in locate(86,115,z)
	var/obj/item/roguekey/keeper/outer = new(actor)
	var/obj/item/roguekey/keeper_inner/inner = new(actor)
	if(!door?.locked || !actor.Adjacent(door))
		return FALSE
	door.trykeylock(outer,actor)
	if(!door.locked)
		return FALSE
	door.trykeylock(inner,actor)
	if(!pass_door(EAST) || !follow_steps(list(EAST,SOUTH)))
		return FALSE
	var/obj/structure/stone_rack/output = locate() in locate(89,114,z)
	var/obj/structure/roguemachine/chimeric_heart_beast/beast = locate() in locate(88,118,z)
	if(!beast || !output || !actor.Adjacent(output) || output.heart_component?.heart_beast != beast || output.heart_component.linked_rack != output)
		return FALSE
	if(length(beast.dense_turfs) != 6)
		return FALSE
	for(var/turf/T in beast.dense_turfs)
		if(!T.density || (locate(/obj/structure/rack) in T) || (locate(/obj/item) in T))
			return FALSE
	var/obj/structure/lever/L = locate() in locate(88,116,z)
	if(!L || !follow_steps(list(NORTH,NORTH)) || !actor.Adjacent(L))
		return FALSE
	var/list/gates = list()
	for(var/x in 87 to 89)
		var/obj/structure/bars/passage/shutter/G = locate() in locate(x,117,z)
		if(!G?.density || !(G in L.redstone_attached))
			return FALSE
		gates += G
	L.attack_hand(actor)
	sleep(6)
	for(var/obj/structure/bars/passage/shutter/G in gates)
		if(G.density)
			return FALSE
	if(!follow_steps(list(NORTH)) || !actor.Adjacent(beast))
		return FALSE
	if(!follow_steps(list(WEST,NORTH,EAST,EAST,SOUTH,WEST,SOUTH)) || !actor.Adjacent(L))
		return FALSE
	L.attack_hand(actor)
	sleep(6)
	for(var/obj/structure/bars/passage/shutter/G in gates)
		if(!G.density)
			return FALSE
	if(!follow_steps(list(SOUTH,WEST)) || !pass_door(WEST))
		return FALSE
	door.trykeylock(inner,actor)
	return door.locked && actor.loc == start

// The two gates on the stairs turn a corner. Relock each door after
// crossing it, including on the way back. Use the role's own ring type.
/datum/controller/subsystem/hamlet_passage_test/proc/study_door(obj/item/storage/keyring/ring, enter, leave)
	var/obj/structure/mineral_door/door = locate() in get_step(actor,enter)
	if(!door?.locked || !actor.Adjacent(door))
		return FALSE
	door.trykeylock(ring,actor)
	if(!pass_door(enter,leave))
		return FALSE
	door.trykeylock(ring,actor)
	return door.locked

/datum/controller/subsystem/hamlet_passage_test/proc/press()
	var/turf/start = locate(74,154,base_z)
	if(!(locate(/obj/effect/landmark/start/archivist) in start))
		return FALSE
	begin(start)
	var/obj/item/storage/keyring/archivist/keys = new(actor)
	if(!follow_steps(list(SOUTH,SOUTH,SOUTH,EAST,EAST,NORTH,NORTH)) || !study_door(keys,NORTH,NORTH))
		return FALSE
	if(!follow_steps(list(NORTH,NORTH)))
		return FALSE
	var/obj/structure/closet/crate/chest/stock = locate() in locate(76,158,base_z)
	if(!stock || stock.locked || !actor.Adjacent(stock))
		return FALSE
	stock.open(actor)
	var/obj/item/paper/blank
	for(var/obj/item/paper/P in stock.loc)
		if(P.type == /obj/item/paper && !P.info)
			blank = P
			break
	if(!blank || !actor.Adjacent(blank))
		return FALSE
	blank.attack_hand(actor)
	if(!actor.is_holding(blank) || !stock.close(actor) || !follow_steps(list(SOUTH,WEST,WEST,WEST,WEST)))
		return FALSE
	var/obj/machinery/printingpress/printer = locate() in locate(72,157,base_z)
	if(!printer || !actor.Adjacent(printer))
		return FALSE
	printer.attackby(blank,actor)
	if(printer.loaded_medium != blank || !printer.start_printing(actor,/obj/item/book/rogue/law))
		return FALSE
	var/obj/item/book/rogue/law/book = printer.output_item
	printer.attack_hand(actor)
	if(!book || book.loc != printer || !printer.printing)
		return FALSE
	for(var/i in 1 to 30)
		if(!printer.printing)
			break
		sleep(1 SECONDS)
	printer.attack_hand(actor)
	if(printer.printing || printer.output_item || !QDELETED(blank) || !actor.is_holding(book))
		return FALSE
	if(!follow_steps(list(EAST,EAST,EAST,EAST,SOUTH)) || !study_door(keys,SOUTH,SOUTH))
		return FALSE
	return follow_steps(list(SOUTH,SOUTH,WEST,WEST,NORTH,NORTH,NORTH)) && actor.loc == start && actor.is_holding(book)

// Use test ingredients only in this offline world. Invoke the actual
// recipe in place of client recipe selection, with all four items in range.
/datum/controller/subsystem/hamlet_passage_test/proc/imbue()
	var/obj/effect/decal/cleanable/roguerune/arcyne/enchantment/circle = locate() in actor.loc
	if(!circle || circle.tier != 2 || circle.runesize != 1)
		return FALSE
	for(var/turf/T in range(1,circle))
		if(!dry(T))
			return FALSE
	var/obj/item/rogueore/cinnabar/ore = new(get_step(actor,WEST))
	var/obj/item/paper/scroll/paper = new(get_step(actor,SOUTH))
	var/obj/item/magic/elemental/mote/a = new(get_step(actor,NORTH))
	var/obj/item/magic/elemental/mote/b = new(get_step(actor,EAST))
	circle.invoke(list(actor),/datum/runeritual/enchanting/light)
	var/obj/item/enchantmentscroll/basic/light/result = locate() in actor.loc
	if(!result || !QDELETED(ore) || !QDELETED(paper) || !QDELETED(a) || !QDELETED(b))
		return FALSE
	result.attack_hand(actor)
	return actor.is_holding(result)

/datum/controller/subsystem/hamlet_passage_test/proc/tower_vault(obj/item/storage/keyring/mage/keys, obj/item/storage/keyring/mageapprentice/student)
	var/turf/start = actor.loc
	if(!follow_steps(list(SOUTH,WEST,WEST,WEST,NORTH,NORTH,NORTH)) || !study_door(keys,WEST,SOUTH))
		return FALSE
	if(!follow_steps(list(SOUTH,EAST)))
		return FALSE
	var/obj/structure/mineral_door/bars/gate = locate() in get_step(actor,NORTH)
	if(!gate?.locked || !actor.Adjacent(gate))
		return FALSE
	gate.trykeylock(student,actor)
	if(!gate.locked || !study_door(keys,NORTH,NORTH) || !follow_steps(list(EAST,EAST,EAST)))
		return FALSE
	var/obj/structure/rack/supply = locate() in locate(83,160,base_z)
	if(!supply || !actor.Adjacent(supply) || !follow_steps(list(WEST,WEST,WEST)))
		return FALSE
	if(!study_door(keys,SOUTH,SOUTH) || !follow_steps(list(WEST,NORTH)) || !study_door(keys,NORTH,EAST))
		return FALSE
	return follow_steps(list(SOUTH,SOUTH,SOUTH,EAST,EAST,EAST,NORTH)) && actor.loc == start

/datum/controller/subsystem/hamlet_passage_test/proc/study(obj/item/storage/keyring/mageapprentice/keys)
	var/turf/start = actor.loc
	if(!follow_steps(list(WEST,WEST,WEST,NORTH,NORTH,EAST,EAST,EAST,SOUTH)))
		return FALSE
	if(!follow_steps(list(WEST,WEST,SOUTH,SOUTH)) || !imbue() || !follow_steps(list(NORTH,NORTH,EAST,EAST)))
		return FALSE
	if(!study_door(keys,EAST,SOUTH) || !follow_steps(list(SOUTH,SOUTH,WEST,NORTH,NORTH,NORTH)))
		return FALSE
	var/z = base_z+3
	var/obj/structure/closet/crate/chest/food = locate() in locate(83,160,z)
	if(!food || !actor.Adjacent(food) || !follow_steps(list(WEST)))
		return FALSE
	var/obj/item/reagent_containers/glass/mortar/bowl = locate() in locate(81,159,z)
	var/obj/machinery/light/rogue/cauldron/pot = locate() in locate(81,161,z)
	if(!pot || !bowl || !actor.Adjacent(pot) || !actor.Adjacent(bowl))
		return FALSE
	if(!follow_steps(list(WEST,SOUTH,WEST)))
		return FALSE
	var/obj/structure/closet/crate/chest/wood = locate() in locate(78,159,z)
	if(!wood || !actor.Adjacent(wood) || !(locate(/obj/item/grown/log/tree/small) in wood))
		return FALSE
	if(!follow_steps(list(EAST,NORTH,NORTH)) || !study_door(keys,NORTH,NORTH) || !follow_steps(list(EAST)))
		return FALSE
	var/obj/structure/telescope/glass = locate() in locate(82,163,z)
	if(!glass || !actor.Adjacent(glass) || !follow_steps(list(WEST)) || !study_door(keys,SOUTH,SOUTH))
		return FALSE
	if(!follow_steps(list(SOUTH,SOUTH)))
		return FALSE
	var/obj/structure/ladder/bottom = locate() in actor.loc
	var/obj/structure/ladder/top = locate() in locate(80,159,z+1)
	if(!top || !bottom || top.down != bottom)
		return FALSE
	bottom.travel(TRUE,actor,FALSE,top)
	if(actor.loc != top.loc || !follow_steps(list(SOUTH)))
		return FALSE
	var/obj/item/scrying/orb = locate() in locate(81,158,z+1)
	var/obj/item/roguekey/mage/spare = locate() in locate(81,158,z+1)
	if(!orb || !spare || !actor.Adjacent(orb) || !actor.Adjacent(spare) || !follow_steps(list(NORTH)))
		return FALSE
	top.travel(FALSE,actor,FALSE,bottom)
	if(actor.loc != bottom.loc || !follow_steps(list(NORTH,EAST,EAST,SOUTH,SOUTH,SOUTH,EAST,NORTH,NORTH)))
		return FALSE
	if(!study_door(keys,NORTH,WEST))
		return FALSE
	return follow_steps(list(NORTH,WEST,WEST,WEST,SOUTH,SOUTH,EAST,EAST,EAST)) && actor.loc == start

// Leave the colleague on their own landmark while the other walks.
/datum/controller/subsystem/hamlet_passage_test/proc/tower()
	var/turf/start = locate(82,158,base_z+1)
	var/turf/desk = locate(82,159,base_z+1)
	if(!(locate(/obj/effect/landmark/start/magician) in start) || !(locate(/obj/effect/landmark/start/wapprentice) in desk))
		fail("missing tower starts")
		return
	begin(start)
	var/mob/living/carbon/human/consistent/teacher = actor
	var/mob/living/carbon/human/consistent/student = new(desk)
	student.cmode = FALSE
	student.physiology.do_after_speed = 0.1
	var/obj/item/storage/keyring/mage/keys = new(teacher)
	var/obj/item/storage/keyring/mageapprentice/ring = new(student)
	if(!tower_vault(keys,ring) || student.loc != desk)
		fail("tower cellar [actor.x],[actor.y],[actor.z]")
	actor = student
	if(!study(ring) || teacher.loc != start)
		fail("tower study [actor.x],[actor.y],[actor.z]")
	qdel(teacher)
	QDEL_NULL(actor)
	log_world("PASSAGE tower errors=[errors]")

// The southern flap opens directly onto a bed. Reach the other one
// from the same road, going around the fire on the east.
/datum/controller/subsystem/hamlet_passage_test/proc/east_camp()
	var/z = base_z+1
	begin(locate(105,91,z))
	if(!pass_door(WEST) || !follow_steps(list(SOUTH,SOUTH,WEST)) || actor.loc != locate(102,89,z))
		return FALSE
	var/obj/structure/closet/crate/roguecloset/locker = locate() in locate(101,89,z)
	if(!locker || !actor.Adjacent(locker) || !follow_steps(list(EAST,NORTH,NORTH)) || !pass_door(EAST))
		return FALSE
	begin(locate(93,99,z))
	for(var/north in list(FALSE,TRUE))
		var/turf/outside = north ? locate(95,104,z) : locate(93,99,z)
		var/turf/bed = north ? locate(93,105,z) : locate(91,99,z)
		var/obj/structure/roguetent/flap = locate() in get_step(outside,WEST)
		if(actor.loc != outside || !flap?.density || !actor.Adjacent(flap) || !(locate(/obj/structure/bed/rogue) in bed))
			return FALSE
		flap.attack_hand(actor)
		if(flap.density || !follow_steps(list(WEST,WEST)) || (north && !follow_steps(list(NORTH))) || actor.loc != bed)
			return FALSE
		if((north && !follow_steps(list(SOUTH))) || !follow_steps(list(EAST,EAST)) || actor.loc != outside)
			return FALSE
		flap.attack_hand(actor)
		if(!flap.density)
			return FALSE
		if(!north && !follow_steps(list(EAST,EAST,EAST,NORTH,NORTH,NORTH,NORTH,NORTH,WEST)))
			return FALSE
	return follow_steps(list(EAST,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST)) && actor.loc == locate(93,99,z)

/datum/controller/subsystem/hamlet_passage_test/proc/pass_door(direction, exit_direction = null)
	var/obj/structure/mineral_door/door = locate() in get_step(actor,direction)
	if(!door || door.locked || !actor.Adjacent(door))
		return FALSE
	if(!door.door_opened)
		actor.myPath = list(door.loc)
		door.attack_hand(actor)
		sleep(5)
	if(!door.door_opened || !follow_steps(list(direction,exit_direction ? exit_direction : direction)))
		return FALSE
	if(door.door_opened)
		door.Close(TRUE)
		sleep(5)
	return !door.door_opened && actor.Adjacent(door)

/datum/controller/subsystem/hamlet_passage_test/proc/village()
	var/z = base_z+1
	var/turf/north = locate(111,134,z)
	var/turf/ledge = locate(111,131,z)
	var/obj/item/roguekey/custom/key = locate() in ledge
	var/obj/structure/mineral_door/door = locate() in locate(100,94,z)
	var/obj/structure/rack/rogue/shelf/R = locate() in ledge
	if(!key || key.lockid != "spooky_village" || !R || !door?.locked)
		return FALSE
	if(R.pixel_y != -32 || key.pixel_y != R.pixel_y || !istype(get_step(ledge,SOUTH),/turf/closed/wall))
		return FALSE
	begin(north)
	if(!pass_door(SOUTH) || !actor.Adjacent(key))
		return FALSE
	key.attack_hand(actor)
	if(key.loc != actor || !pass_door(NORTH))
		return FALSE
	var/list/road = list(WEST,WEST,WEST)
	for(var/i in 1 to 24)
		road += SOUTH
	road += list(WEST,WEST)
	for(var/i in 1 to 12)
		road += SOUTH
	road += list(WEST,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST,WEST)
	if(!follow_steps(road) || actor.loc != locate(101,94,z) || !actor.Adjacent(door))
		return FALSE
	door.trykeylock(key,actor)
	if(!pass_door(WEST) || !follow_steps(list(WEST,WEST)))
		return FALSE
	for(var/x in list(97,99))
		var/obj/structure/bed/rogue/bed = locate() in locate(x,95,z)
		if(!bed || !actor.Adjacent(bed))
			return FALSE
		if(x == 97 && !follow_steps(list(EAST,EAST)))
			return FALSE
	var/obj/item/pestle/tool = locate() in locate(99,93,z)
	if(!tool || !actor.Adjacent(tool) || !pass_door(EAST))
		return FALSE
	door.trykeylock(key,actor)
	if(!door.locked || !actor.Adjacent(door))
		return FALSE
	for(var/i = length(road), i > 0, i--)
		if(!follow_steps(list(REVERSE_DIR(road[i]))))
			return FALSE
	return actor.loc == north && key.loc == actor

// The upper start must work with a regular company key. Test the
// cellar lever circuit and both grilles from inside the room.
/datum/controller/subsystem/hamlet_passage_test/proc/company()
	var/z = base_z+1
	var/turf/start = locate(90,105,z+1)
	var/obj/structure/mineral_door/door = locate() in locate(86,107,z)
	if(!(locate(/obj/effect/landmark/start/mercenary) in start) || !door?.locked)
		return FALSE
	begin(start)
	if(!follow_steps(list(WEST,SOUTH,WEST,WEST,WEST,SOUTH,SOUTH,SOUTH,EAST,EAST,NORTH,NORTH,NORTH,WEST,NORTH,NORTH,NORTH)))
		return FALSE
	if(!actor.Adjacent(door))
		return FALSE
	var/obj/item/roguekey/mercenary/key = new(actor)
	door.trykeylock(key,actor)
	if(!pass_door(WEST) || !pass_door(EAST))
		return FALSE
	door.trykeylock(key,actor)
	if(!door.locked || !follow_steps(list(SOUTH,SOUTH,SOUTH,EAST,EAST,SOUTH,SOUTH,SOUTH,SOUTH)))
		return FALSE
	var/obj/structure/ladder/top = locate() in actor.loc
	var/obj/structure/ladder/bottom = locate() in locate(89,100,z-1)
	if(!top || !bottom || top.down != bottom)
		return FALSE
	top.travel(FALSE,actor,FALSE,bottom)
	if(actor.loc != bottom.loc || !follow_steps(list(NORTH,NORTH,NORTH,NORTH)))
		return FALSE
	var/obj/structure/lever/wall/L = locate() in locate(88,104,z-1)
	var/obj/structure/bars/passage/A = locate() in locate(91,104,z-1)
	var/obj/structure/bars/passage/B = locate() in locate(91,100,z-1)
	if(!L || !A?.density || !B?.density || !actor.Adjacent(L) || !(A in L.redstone_attached) || !(B in L.redstone_attached))
		return FALSE
	L.attack_hand(actor)
	sleep(6)
	if(A.density || B.density || !follow_steps(list(EAST,EAST,EAST,SOUTH,SOUTH,SOUTH,SOUTH,WEST,WEST,WEST,NORTH,NORTH,NORTH,NORTH)))
		return FALSE
	if(!actor.Adjacent(L))
		return FALSE
	L.attack_hand(actor)
	sleep(6)
	if(!A.density || !B.density || !follow_steps(list(SOUTH,SOUTH,SOUTH,SOUTH)))
		return FALSE
	bottom.travel(TRUE,actor,FALSE,top)
	if(actor.loc != top.loc || !follow_steps(list(NORTH,WEST,WEST,WEST,NORTH,NORTH,NORTH,EAST,EAST,EAST,NORTH,EAST)))
		return FALSE
	return actor.loc == start

/datum/controller/subsystem/hamlet_passage_test/proc/well_lane()
	var/z = base_z+1
	var/turf/start = locate(46,62,z)
	var/obj/structure/well/well = locate() in locate(45,64,z)
	var/obj/item/reagent_containers/glass/bucket/pail = locate() in locate(45,65,z)
	if(!well || !pail || !(locate(/obj/structure/table) in pail.loc))
		return FALSE
	begin(start)
	if(!follow_steps(list(NORTH,NORTH,NORTH)) || !actor.Adjacent(pail))
		return FALSE
	pail.attack_hand(actor)
	return actor.is_holding(pail) && follow_steps(list(SOUTH)) && actor.Adjacent(well) && follow_steps(list(SOUTH,SOUTH)) && actor.loc == start

// Approach the chain from behind the toll table and take the west burrow.
// Leave the hidden wall closed for the rest of the checks.
/datum/controller/subsystem/hamlet_passage_test/proc/toll_aisle()
	var/z = base_z+7
	var/turf/start = locate(28,72,z)
	var/obj/structure/lever/chain = locate() in locate(26,73,z)
	var/obj/structure/secret_wall_controller/wall = locate() in locate(25,74,z)
	var/obj/structure/closet/crate/chest/wicker/basket = locate() in locate(28,73,z)
	if(!chain || !wall || wall.is_open || !basket || !(chain in wall.redstone_attached))
		return FALSE
	begin(start)
	if(!follow_steps(list(WEST,NORTH)) || !actor.Adjacent(chain) || !actor.Adjacent(basket))
		return FALSE
	chain.attack_hand(actor)
	sleep(16)
	if(!wall.is_open || !follow_steps(list(NORTH,WEST,WEST,WEST)) || actor.loc != locate(24,74,z))
		return FALSE
	if(!follow_steps(list(EAST,EAST)) || !actor.Adjacent(chain))
		return FALSE
	chain.attack_hand(actor)
	sleep(16)
	return !wall.is_open && follow_steps(list(EAST,SOUTH,SOUTH,EAST)) && actor.loc == start

// Walk through each flap and leave it in its mapped state.
/datum/controller/subsystem/hamlet_passage_test/proc/through_flap(direction)
	var/obj/structure/roguetent/flap = locate() in get_step(actor,direction)
	if(!flap || !actor.Adjacent(flap))
		return FALSE
	var/closed = flap.density
	if(closed)
		flap.attack_hand(actor)
	if(flap.density || !follow_steps(list(direction,direction)))
		return FALSE
	if(closed)
		flap.attack_hand(actor)
	return flap.density == closed

/datum/controller/subsystem/hamlet_passage_test/proc/sluice_gate(direction)
	var/obj/structure/mineral_door/bars/gate = locate() in get_step(actor,direction)
	if(!gate?.locked || !actor.Adjacent(gate))
		return FALSE
	var/obj/item/roguekey/garrison/wrong = new(actor)
	var/obj/item/roguekey/walls/key = new(actor)
	gate.trykeylock(wrong,actor)
	if(!gate.locked)
		return FALSE
	gate.trykeylock(key,actor)
	if(!pass_door(direction) || !pass_door(REVERSE_DIR(direction)))
		return FALSE
	gate.trykeylock(key,actor)
	return gate.locked

/datum/controller/subsystem/hamlet_passage_test/proc/sluices()
	var/z = base_z
	begin(locate(61,120,z))
	if(!follow_steps(list(WEST,WEST,WEST,WEST)) || !pass_door(WEST))
		return FALSE
	if(!follow_steps(list(WEST,WEST,WEST,WEST,WEST,WEST,WEST,WEST,NORTH,NORTH,NORTH)) || !sluice_gate(NORTH))
		return FALSE
	begin(locate(75,107,z))
	if(!follow_steps(list(EAST,EAST)) || !pass_door(EAST))
		return FALSE
	for(var/i in 1 to 14)
		if(!follow_steps(list(EAST)))
			return FALSE
	if(!sluice_gate(EAST))
		return FALSE
	begin(locate(58,105,z))
	if(!through_flap(SOUTH) || !follow_steps(list(SOUTH,EAST,EAST)) || !through_flap(EAST) || actor.loc != locate(62,102,z))
		return FALSE
	begin(locate(67,111,z))
	if(!follow_steps(list(SOUTH,SOUTH,SOUTH,WEST)) || !pass_door(WEST) || !follow_steps(list(WEST,NORTH)))
		return FALSE
	var/obj/item/paper/logbook = locate() in locate(62,109,z)
	if(!logbook || !actor.Adjacent(logbook) || !follow_steps(list(SOUTH,EAST)) || !pass_door(EAST))
		return FALSE
	begin(locate(75,111,z))
	if(!through_flap(EAST) || !follow_steps(list(SOUTH,EAST,EAST)) || actor.loc != locate(79,110,z))
		return FALSE
	if(!follow_steps(list(WEST,WEST,NORTH)) || !through_flap(WEST))
		return FALSE
	begin(locate(75,104,z))
	if(!through_flap(SOUTH) || !follow_steps(list(WEST,WEST,WEST,SOUTH,WEST,WEST,WEST)) || !through_flap(WEST))
		return FALSE
	return actor.loc == locate(67,101,z)

// Both dining tables used to run into furniture at the end of the row.
/datum/controller/subsystem/hamlet_passage_test/proc/dining_aisles()
	var/z = base_z+1
	var/obj/structure/mineral_door/door = locate() in locate(76,57,z)
	var/obj/structure/table/bench = locate() in locate(77,59,z)
	var/obj/structure/closet/crate/chest/cups = locate() in locate(77,56,z)
	begin(locate(75,57,z))
	if(!door?.locked || !bench || !cups || !actor.Adjacent(door))
		return FALSE
	var/obj/item/roguekey/garrison/key = new(actor)
	door.trykeylock(key,actor)
	if(!pass_door(EAST) || !follow_steps(list(NORTH)) || !actor.Adjacent(bench))
		return FALSE
	if(!follow_steps(list(EAST,SOUTH,SOUTH)) || !actor.Adjacent(cups))
		return FALSE
	if(!follow_steps(list(EAST,WEST,NORTH,WEST)) || !pass_door(WEST))
		return FALSE
	door.trykeylock(key,actor)
	if(!door.locked || actor.loc != locate(75,57,z))
		return FALSE
	z = base_z+7
	var/turf/start = locate(33,83,z)
	var/obj/structure/rack/rogue/rack = locate() in locate(29,86,z)
	begin(start)
	if(!rack || !follow_steps(list(NORTH,NORTH)) || actor.loc != locate(33,85,z))
		return FALSE
	return follow_steps(list(SOUTH,SOUTH)) && actor.loc == start

// The reader stays at the west window while a second person walks the
// north turn both ways. Test the exposed edge before leaving them there.
/datum/controller/subsystem/hamlet_passage_test/proc/choir()
	var/z = base_z+2
	var/turf/seat = locate(71,121,z)
	var/turf/start = locate(73,117,z)
	var/turf/landing = locate(76,125,z)
	var/obj/item/book/rogue/bibble/book = locate() in locate(71,120,z)
	var/obj/structure/chair/wood/rogue/chair = locate() in seat
	if(!book || !chair || chair.dir != SOUTH || !(locate(/obj/structure/table) in book.loc))
		return FALSE
	if(!(locate(/obj/structure/ladder) in start) || !(locate(/obj/structure/ladder) in landing))
		return FALSE
	begin(locate(70,121,z))
	if(!follow_steps(list(EAST)) || actor.loc != seat || !actor.Adjacent(book))
		return FALSE
	actor.Move(get_step(actor,EAST),EAST)
	if(actor.loc != seat)
		return FALSE
	book.attack_hand(actor)
	if(!actor.is_holding(book))
		return FALSE
	var/mob/living/carbon/human/consistent/reader = actor
	actor = null
	begin(start)
	var/list/route = list(WEST,WEST,WEST,NORTH,NORTH,NORTH,NORTH,NORTH,NORTH,NORTH,NORTH,EAST,NORTH,EAST,EAST,EAST,EAST,SOUTH,EAST)
	var/passed = follow_steps(route) && actor.loc == landing
	if(passed)
		for(var/i = length(route), i > 0, i--)
			if(!follow_steps(list(REVERSE_DIR(route[i]))))
				passed = FALSE
				break
	passed = passed && actor.loc == start && reader.loc == seat && reader.is_holding(book)
	qdel(reader)
	return passed

// Reach the candle niches behind the cloister altar without moving
// cups, crossing the statue or climbing on the offering table.
/datum/controller/subsystem/hamlet_passage_test/proc/cloister_aisle()
	var/z = base_z+7
	var/turf/west = locate(111,64,z)
	var/turf/east = locate(115,64,z)
	var/list/aisle = list(NORTH,NORTH,EAST,EAST,EAST,EAST,SOUTH,SOUTH)
	begin(west)
	if(!follow_steps(aisle) || actor.loc != east)
		return FALSE
	for(var/i = length(aisle), i > 0, i--)
		if(!follow_steps(list(REVERSE_DIR(aisle[i]))))
			return FALSE
	return actor.loc == west

// Walk in from the campfire side through the actual tent flap. Check the
// aisle beside each bed without stepping on either other bed.
/datum/controller/subsystem/hamlet_passage_test/proc/bunkhouse()
	var/z = base_z+4
	var/turf/outside = locate(19,10,z)
	var/obj/structure/roguetent/flap = locate() in locate(18,10,z)
	var/obj/structure/fermentation_keg/water/barrel = locate() in locate(19,9,z)
	if(!flap?.density || !barrel?.reagents?.has_reagent(/datum/reagent/water,900))
		return FALSE
	begin(locate(20,10,z))
	if(!try_passage(outside,WEST) || !actor.Adjacent(barrel) || !actor.Adjacent(flap))
		return FALSE
	flap.attack_hand(actor)
	if(flap.density || !follow_steps(list(WEST,WEST)))
		return FALSE
	for(var/y in list(9,11,12))
		var/obj/structure/bed/rogue/bed = locate() in locate(16,y,z)
		var/list/path = y == 9 ? list(SOUTH) : (y == 11 ? list(NORTH,NORTH) : list(NORTH))
		if(!bed || !follow_steps(path))
			return FALSE
		if(!actor.Adjacent(bed) || !follow_steps(list(WEST,EAST)))
			return FALSE
	if(!follow_steps(list(SOUTH,SOUTH,EAST,EAST)) || actor.loc != outside)
		return FALSE
	flap.attack_hand(actor)
	return flap.density && follow_steps(list(EAST))

// Railings form an entrance without a door. The square must remain
// walkable from the aisle between the seats, including the return trip.
/datum/controller/subsystem/hamlet_passage_test/proc/square()
	var/turf/aisle = locate(62,109,base_z+1)
	var/turf/platform = locate(63,114,base_z+1)
	begin(aisle)
	if(!follow_steps(list(NORTH,NORTH,NORTH,WEST,WEST,NORTH,NORTH,EAST,SOUTH,EAST,EAST,NORTH)) || actor.loc != platform)
		return FALSE
	return follow_steps(list(SOUTH,WEST,WEST,NORTH,WEST,SOUTH,SOUTH,EAST,EAST,SOUTH,SOUTH,SOUTH)) && actor.loc == aisle

/datum/controller/subsystem/hamlet_passage_test/proc/doorways()
	var/doors = 0
	var/shutters = 0
	begin(locate(66,110,base_z+1))
	for(var/obj/structure/mineral_door/D in world)
		if(!isturf(D.loc) || !footprint(D.loc))
			continue
		if(istype(D,/obj/structure/mineral_door/wood/deadbolt/shutter))
			shutters++
			continue
		// The shop entrance has both a lockable wooden door and a powered shutter.
		var/obj/structure/bars/passage/shutter/cover = locate() in D.loc
		if(cover?.density)
			cover.redstone_triggered()
		if(!D.door_opened)
			D.Open(TRUE)
		var/sides = 0
		for(var/d in GLOB.cardinals)
			var/turf/T = get_step(D,d)
			if(!dry(T))
				continue
			actor.forceMove(T)
			actor.Move(D.loc,REVERSE_DIR(d))
			if(actor.loc != D.loc)
				continue
			actor.Move(T,d)
			if(actor.loc == T)
				sides++
		if(sides < 2)
			fail("door [D.x],[D.y],[D.z-base_z+1] sides=[sides]")
		doors++
		CHECK_TICK
	QDEL_NULL(actor)
	if(doors != 354 || shutters != 9)
		fail("door count changed")
	log_world("PASSAGE doors=[doors] shutters=[shutters]")

// These shelves are walkable even when a missing pixel offset puts the sprite
// in the aisle. Check the visible wall face as well as movement and pickup.
/datum/controller/subsystem/hamlet_passage_test/proc/shelf_aisles()
	for(var/list/site as anything in list(\
		list(68,138,base_z,EAST,EAST,/obj/item/reagent_containers/glass/bottle/rogue/whitewine),\
		list(79,98,base_z,EAST,SOUTH,/obj/item/rogue/instrument/harp),\
		list(85,70,base_z+1,WEST,WEST,/obj/item/reagent_containers/glass/cup/wooden),\
		list(59,124,base_z+2,WEST,WEST,/obj/item/natural/cloth)))
		var/turf/aisle = locate(site[1],site[2],site[3])
		var/turf/start = get_step(aisle,REVERSE_DIR(site[4]))
		var/turf/wall = get_step(aisle,site[5])
		var/obj/structure/rack/rogue/shelf/R = locate() in aisle
		var/kind = site[6]
		var/obj/item/I = locate(kind) in aisle
		if(!R || !I || !istype(wall,/turf/closed/wall))
			return FALSE
		if(R.pixel_x != 32*(wall.x-aisle.x) || R.pixel_y != 32*(wall.y-aisle.y))
			return FALSE
		if(abs(I.pixel_x-R.pixel_x) > 15 || abs(I.pixel_y-R.pixel_y) > 15)
			return FALSE
		begin(start)
		if(!try_passage(aisle,site[4]) || !actor.Adjacent(I))
			return FALSE
		I.attack_hand(actor)
		if(I.loc != actor || !try_passage(start,REVERSE_DIR(site[4])))
			return FALSE
	return TRUE

// Church keys from the surface gate to the winding sheets and wash room.
// Stay off the graves, beds and tables, then carry a sheet back outside.
/datum/controller/subsystem/hamlet_passage_test/proc/crypt_round()
	var/turf/start = locate(78,67,base_z+1)
	var/obj/item/burial_shroud/sheet = locate() in locate(82,73,base_z)
	var/obj/structure/table/optable/slab = locate() in locate(90,73,base_z)
	var/obj/structure/bed/bunk = locate() in locate(86,69,base_z)
	if(!sheet || !slab || !bunk)
		return FALSE
	begin(start)
	var/obj/item/storage/keyring/churchie/ring = new(actor)
	var/list/descent = list(NORTH,NORTH,NORTH,NORTH,NORTH,NORTH,NORTH,NORTH,EAST,EAST,SOUTH,SOUTH,SOUTH)
	if(!pass_door(NORTH) || !follow_steps(descent) || !study_door(ring,SOUTH,SOUTH))
		return FALSE
	if(!follow_steps(list(SOUTH,SOUTH,SOUTH,SOUTH,EAST,EAST,EAST)) || !pass_door(EAST))
		return FALSE
	if(!follow_steps(list(EAST)) || !actor.Adjacent(bunk) || !follow_steps(list(WEST)) || !pass_door(WEST))
		return FALSE
	if(!follow_steps(list(NORTH)) || !pass_door(NORTH) || !follow_steps(list(NORTH,NORTH)) || !actor.Adjacent(sheet))
		return FALSE
	sheet.attack_hand(actor)
	if(!actor.is_holding(sheet) || !follow_steps(list(NORTH,NORTH,NORTH,EAST,EAST,EAST,SOUTH)) || !pass_door(SOUTH))
		return FALSE
	if(!follow_steps(list(SOUTH,EAST,EAST,EAST,EAST)) || !actor.Adjacent(slab))
		return FALSE
	if(!follow_steps(list(WEST,WEST,WEST,WEST,NORTH)) || !pass_door(NORTH))
		return FALSE
	if(!follow_steps(list(NORTH,WEST,WEST,WEST,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH)) || !pass_door(SOUTH))
		return FALSE
	if(!follow_steps(list(SOUTH,WEST,WEST,WEST,NORTH,NORTH,NORTH,NORTH)) || !study_door(ring,NORTH,NORTH))
		return FALSE
	for(var/i = length(descent), i > 0, i--)
		if(!follow_steps(list(REVERSE_DIR(descent[i]))))
			return FALSE
	return pass_door(SOUTH) && actor.loc == start && actor.is_holding(sheet)

/datum/controller/subsystem/hamlet_passage_test/proc/veteran_rooms()
	var/z = base_z+2
	var/turf/start = locate(79,60,z)
	var/obj/structure/bed/bunk = locate() in locate(77,61,z)
	var/obj/structure/rack/supplies = locate() in locate(75,61,z)
	var/obj/structure/closet/crate/roguecloset/wardrobe = locate() in locate(77,58,z)
	var/obj/item/paper/scroll/bill = locate() in locate(77,57,z)
	if(!bunk || !supplies || !wardrobe || !bill || !(locate(/obj/structure/table) in bill.loc))
		return FALSE
	begin(start)
	var/obj/item/storage/keyring/guardcastle/ring = new(actor)
	if(!study_door(ring,WEST,WEST) || !actor.Adjacent(bunk) || !follow_steps(list(WEST,WEST)) || !actor.Adjacent(supplies))
		return FALSE
	if(!follow_steps(list(EAST,EAST)) || !study_door(ring,EAST,EAST) || !follow_steps(list(EAST,EAST)))
		return FALSE
	if(!study_door(ring,SOUTH,SOUTH) || !follow_steps(list(WEST,WEST,WEST)) || !actor.Adjacent(wardrobe))
		return FALSE
	if(!follow_steps(list(SOUTH)) || !actor.Adjacent(bill))
		return FALSE
	bill.attack_hand(actor)
	if(!actor.is_holding(bill) || !follow_steps(list(NORTH,EAST,EAST,EAST)) || !study_door(ring,NORTH,NORTH))
		return FALSE
	return follow_steps(list(WEST,WEST)) && actor.loc == start && actor.is_holding(bill)

// Enter from the street. Every container must have a walkable square
// directly in front of it. A diagonal reach past the keg is insufficient.
/datum/controller/subsystem/hamlet_passage_test/proc/yard_store()
	var/turf/start = locate(79,53,base_z+1)
	begin(start)
	if(!follow_steps(list(NORTH,EAST,EAST,NORTH,NORTH,WEST,WEST,WEST)))
		return FALSE
	for(var/y in 56 to 59)
		var/obj/structure/closet/crate/chest/box = locate() in locate(77,y,base_z)
		if(!box || get_step(actor,WEST) != box.loc || !actor.Adjacent(box) || !follow_steps(list(NORTH)))
			return FALSE
	if(!follow_steps(list(WEST)))
		return FALSE
	for(var/x in 77 to 81)
		var/obj/structure/rack/rogue/shelf/shelf = locate() in locate(x,61,base_z)
		if(!shelf || get_step(actor,NORTH) != shelf.loc || !actor.Adjacent(shelf))
			return FALSE
		if(x < 81 && !follow_steps(list(EAST)))
			return FALSE
	var/obj/item/reagent_containers/glass/cup/wooden/cup = locate() in locate(81,61,base_z)
	var/obj/structure/fermentation_keg/cask = locate() in locate(81,58,base_z)
	if(!cup || !cask || !actor.Adjacent(cup))
		return FALSE
	cup.attack_hand(actor)
	if(!actor.is_holding(cup) || !follow_steps(list(SOUTH)) || !actor.Adjacent(cask))
		return FALSE
	if(!follow_steps(list(WEST,SOUTH,SOUTH,SOUTH,EAST,SOUTH,SOUTH,WEST,WEST,SOUTH)))
		return FALSE
	return actor.loc == start && actor.is_holding(cup)

// Enter each alcove by the stairs, then walk to the east door and back.
/datum/controller/subsystem/hamlet_passage_test/proc/gate_cellar()
	var/turf/start = locate(66,138,base_z)
	var/obj/item/paper/scroll/count = locate() in locate(64,139,base_z)
	var/obj/item/reagent_containers/glass/bottle/rogue/wine/wine = locate() in locate(68,139,base_z)
	if(!count || !wine)
		return FALSE
	begin(start)
	if(!follow_steps(list(WEST,WEST)) || !actor.Adjacent(count))
		return FALSE
	count.attack_hand(actor)
	if(!actor.is_holding(count) || !follow_steps(list(EAST,EAST,EAST,EAST)) || !actor.Adjacent(wine))
		return FALSE
	if(!follow_steps(list(WEST,SOUTH,SOUTH,SOUTH,EAST,WEST,WEST,NORTH,NORTH,NORTH)))
		return FALSE
	return actor.loc == start && actor.is_holding(count)

// The servant issues one of each pair. A guest key must not also
// grant access to the hall, the reserve keys or the other bedroom.
/datum/controller/subsystem/hamlet_passage_test/proc/guest_room(obj/item/roguekey/key, obj/item/roguekey/other, side, obj/item/storage/keyring/staff)
	var/obj/structure/mineral_door/door = locate() in get_step(actor,EAST)
	if(!door?.locked || !actor.Adjacent(door))
		return FALSE
	door.trykeylock(staff,actor)
	if(!door.locked)
		return FALSE
	door.trykeylock(other,actor)
	if(!door.locked)
		return FALSE
	door.trykeylock(key,actor)
	if(!pass_door(EAST))
		return FALSE
	var/obj/structure/closet/crate/chest/box = locate() in get_step(actor,side)
	if(!box?.locked || !actor.Adjacent(box))
		return FALSE
	box.trykeylock(staff,actor)
	if(!box.locked)
		return FALSE
	box.trykeylock(other,actor)
	if(!box.locked)
		return FALSE
	box.trykeylock(key,actor)
	if(box.locked || !box.open(actor) || !(locate(/obj/item/reagent_containers/glass/cup/steel) in box.loc) || !box.close(actor))
		return FALSE
	box.trykeylock(key,actor)
	if(!box.locked || !follow_steps(list(EAST,EAST)))
		return FALSE
	var/obj/structure/bed/bunk = locate() in get_step(actor,REVERSE_DIR(side))
	var/obj/structure/table/desk = locate() in get_step(actor,side)
	if(!bunk || !desk || !actor.Adjacent(bunk) || !actor.Adjacent(desk))
		return FALSE
	if(!follow_steps(list(WEST,WEST)) || !pass_door(WEST))
		return FALSE
	door.trykeylock(key,actor)
	return door.locked

/datum/controller/subsystem/hamlet_passage_test/proc/guest_wing()
	var/z = base_z+2
	var/turf/start = locate(74,145,z)
	var/obj/structure/mineral_door/hall = locate() in locate(75,145,z)
	var/obj/structure/closet/crate/chest/box = locate() in locate(77,142,z)
	begin(start)
	var/obj/item/storage/keyring/servant/ring = new(actor)
	if(!hall?.locked || !box?.locked || !study_door(ring,EAST,EAST) || !follow_steps(list(EAST,SOUTH,SOUTH)))
		return FALSE
	if(!actor.Adjacent(box) || length(box.contents) != 4)
		return FALSE
	box.trykeylock(ring,actor)
	if(box.locked || !box.open(actor))
		return FALSE
	var/obj/item/roguekey/manor/guestroom/i/first = locate() in box.loc
	var/obj/item/roguekey/manor/guestroom/ii/second = locate() in box.loc
	if(!first || !second)
		return FALSE
	first.attack_hand(actor)
	actor.swap_hand()
	second.attack_hand(actor)
	if(!actor.is_holding(first) || !actor.is_holding(second) || !box.close(actor))
		return FALSE
	box.trykeylock(ring,actor)
	if(!box.locked || !(locate(first.type) in box) || !(locate(second.type) in box))
		return FALSE
	box.trykeylock(first,actor)
	if(!box.locked)
		return FALSE
	box.trykeylock(second,actor)
	if(!box.locked || !guest_room(second,first,NORTH,ring) || !follow_steps(list(NORTH,NORTH,NORTH,NORTH)))
		return FALSE
	if(!guest_room(first,second,SOUTH,ring) || !follow_steps(list(SOUTH,SOUTH,WEST)))
		return FALSE
	hall.trykeylock(first,actor)
	if(!hall.locked)
		return FALSE
	hall.trykeylock(second,actor)
	if(!hall.locked || !follow_steps(list(EAST,SOUTH,SOUTH)))
		return FALSE
	box.trykeylock(ring,actor)
	if(!box.open(actor) || !actor.transferItemToLoc(first,box.loc) || !actor.transferItemToLoc(second,box.loc) || !box.close(actor))
		return FALSE
	box.trykeylock(ring,actor)
	if(!box.locked || length(box.contents) != 4 || first.loc != box || second.loc != box)
		return FALSE
	return follow_steps(list(NORTH,NORTH,WEST)) && study_door(ring,WEST,WEST) && actor.loc == start

/datum/controller/subsystem/hamlet_passage_test/proc/fools_balcony()
	var/z = base_z+2
	var/turf/start = locate(77,139,z)
	var/obj/item/paper/laws = locate() in locate(76,139,z)
	var/obj/structure/ladder/top = locate() in locate(80,140,z)
	var/obj/structure/ladder/bottom = locate() in locate(80,140,z-1)
	if(!(locate(/obj/effect/landmark/start/jester) in start) || !laws || laws.pixel_x != -32 || !top || top.down != bottom)
		return FALSE
	begin(start)
	var/obj/item/storage/keyring/servant/ring = new(actor)
	if(!follow_steps(list(WEST)) || !actor.Adjacent(laws))
		return FALSE
	laws.attack_hand(actor)
	if(!actor.is_holding(laws) || !follow_steps(list(EAST)) || !study_door(ring,EAST,EAST))
		return FALSE
	if(!follow_steps(list(EAST,NORTH)) || actor.loc != top.loc)
		return FALSE
	top.travel(FALSE,actor,FALSE,bottom)
	if(actor.loc != bottom.loc || !follow_steps(list(WEST)) || !study_door(ring,SOUTH,SOUTH))
		return FALSE
	if(!study_door(ring,NORTH,NORTH) || !follow_steps(list(EAST)) || actor.loc != bottom.loc)
		return FALSE
	bottom.travel(TRUE,actor,FALSE,top)
	if(actor.loc != top.loc || !follow_steps(list(SOUTH,WEST)) || !study_door(ring,WEST,WEST))
		return FALSE
	return actor.loc == start && actor.is_holding(laws)

/datum/controller/subsystem/hamlet_passage_test/proc/watch_terrace()
	var/z = base_z+3
	var/turf/start = locate(80,140,z)
	begin(start)
	var/obj/item/storage/keyring/guardcastle/ring = new(actor)
	if(!study_door(ring,NORTH,NORTH) || !follow_steps(list(NORTH,EAST,EAST)))
		return FALSE
	for(var/side in list(SOUTH,NORTH))
		var/obj/structure/bed/bunk = locate() in get_step(actor,side)
		if(!bunk || !actor.Adjacent(bunk) || !follow_steps(list(WEST,WEST)))
			return FALSE
		if(side == SOUTH && !follow_steps(list(NORTH,NORTH,NORTH,NORTH,EAST,EAST)))
			return FALSE
	if(!follow_steps(list(SOUTH,SOUTH)) || !study_door(ring,WEST,WEST))
		return FALSE
	if(!follow_steps(list(NORTH,WEST,WEST,SOUTH,SOUTH,EAST,EAST,NORTH)) || !study_door(ring,EAST,EAST))
		return FALSE
	return follow_steps(list(SOUTH,SOUTH,SOUTH)) && study_door(ring,SOUTH,SOUTH) && actor.loc == start

/datum/controller/subsystem/hamlet_passage_test/proc/shop_stock()
	var/turf/start = locate(61,99,base_z+1)
	begin(start)
	var/obj/item/storage/keyring/merchant/ring = new(actor)
	if(!study_door(ring,SOUTH,SOUTH) || !follow_steps(list(SOUTH,EAST,EAST)))
		return FALSE
	var/obj/structure/rack/rogue/shelf/rack = locate() in actor.loc
	var/obj/item/clothing/shoes/roguetown/shortboots/boots = locate() in actor.loc
	var/obj/item/clothing/suit/roguetown/shirt/dress/dress = locate() in get_step(actor,NORTH)
	if(!rack || rack.pixel_x != 32 || !boots || boots.pixel_x < 17 || !dress || !actor.Adjacent(dress))
		return FALSE
	dress.attack_hand(actor)
	actor.swap_hand()
	boots.attack_hand(actor)
	if(!actor.is_holding(boots) || !actor.is_holding(dress) || !follow_steps(list(WEST,WEST,NORTH)))
		return FALSE
	return study_door(ring,NORTH,NORTH) && actor.loc == start

/datum/controller/subsystem/hamlet_passage_test/proc/attic_stock()
	var/obj/structure/ladder/bottom = locate() in locate(51,136,base_z+2)
	var/obj/structure/ladder/top = locate() in locate(51,136,base_z+3)
	if(!bottom || !top || bottom.up != top)
		return FALSE
	begin(bottom.loc)
	bottom.travel(TRUE,actor,FALSE,top)
	if(actor.loc != top.loc || !follow_steps(list(NORTH,NORTH)))
		return FALSE
	var/obj/item/paper/tally = locate() in get_step(actor,NORTH)
	if(!tally || !actor.Adjacent(tally))
		return FALSE
	tally.attack_hand(actor)
	for(var/x in 52 to 55)
		if(!follow_steps(list(EAST)))
			return FALSE
		for(var/side in list(NORTH,SOUTH))
			if(x == 54 && side == SOUTH)
				continue
			var/turf/site = get_step(actor,side)
			var/obj/structure/closet/crate/chest/crate/box = locate() in site
			if(!box || !actor.Adjacent(box) || (locate(/obj/structure/rack/rogue/shelf) in site))
				return FALSE
			if(x == 55 && side == NORTH)
				var/obj/item/ingot/silver/bar = locate() in box
				if(!bar || !box.open(actor) || bar.loc != site || !box.close(actor) || bar.loc != box)
					return FALSE
	if(!follow_steps(list(EAST,WEST,WEST,WEST,WEST,WEST,SOUTH,SOUTH)) || actor.loc != top.loc)
		return FALSE
	top.travel(FALSE,actor,FALSE,bottom)
	return actor.loc == bottom.loc && actor.is_holding(tally)

// Only advance this actor's throw in the offline lobby. Use the actual
// walking jump, including stamina cost, collision and the landing.
/datum/controller/subsystem/hamlet_passage_test/proc/pass_jump(direction)
	// The lobby also leaves timed statuses dormant. Process only a
	// previous jump's expired cooldown, without shortening its duration.
	var/datum/status_effect/incapacitating/off_balanced/balance = actor.IsOffBalanced()
	if(balance && actor.AmountOffBalanced() < 0)
		balance.process(world.tick_lag)
	// The offline actor has no Life ticks. Use the normal recovery delay.
	actor.update_stamina()
	var/turf/dest = get_step(get_step(actor,direction),direction)
	actor.m_intent = MOVE_INTENT_WALK
	var/mob/old_usr = usr
	usr = actor
	spawn(1)
		for(var/i in 1 to 50)
			var/datum/thrownthing/flight = SSthrowing.processing[actor]
			if(QDELETED(flight))
				break
			flight.tick()
			sleep(world.tick_lag)
	var/jumped = actor.jump_action(dest)
	usr = old_usr
	sleep(5)
	if(!jumped || actor.loc != dest)
		log_world("PASSAGE jump to [dest.x],[dest.y] started=[jumped] balance=[actor.AmountOffBalanced()] stamina=[actor.stamina]")
		return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_passage_test/proc/retrace(list/steps)
	var/list/back = list()
	for(var/i = length(steps), i >= 1, i--)
		back += REVERSE_DIR(steps[i])
	return follow_steps(back)

/datum/controller/subsystem/hamlet_passage_test/proc/monastery()
	var/z = base_z+2
	var/turf/start = locate(91,177,z)
	var/obj/structure/ladder/bottom = locate() in locate(110,158,z)
	var/obj/structure/ladder/top = locate() in locate(110,158,z+1)
	if(!bottom || !top || bottom.up != top || top.down != bottom)
		return FALSE
	begin(start)
	var/list/pass_road = list(EAST,SOUTH,EAST,EAST,EAST,SOUTH,EAST,EAST,EAST,EAST,EAST, \
		SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,SOUTH,EAST,SOUTH,SOUTH,SOUTH,EAST,SOUTH,SOUTH,SOUTH)
	var/list/bend = list(EAST,SOUTH,EAST,SOUTH,EAST,SOUTH)
	if(!follow_steps(list(EAST,EAST,EAST)) || !pass_jump(EAST) || !follow_steps(pass_road))
		return FALSE
	if(!pass_jump(SOUTH) || !follow_steps(bend) || actor.loc != bottom.loc)
		return FALSE
	bottom.travel(TRUE,actor,FALSE,top)
	var/list/ridge = list(SOUTH,SOUTH,WEST,WEST,NORTH,NORTH,NORTH,NORTH, \
		EAST,NORTH,EAST,EAST,EAST,EAST,SOUTH,EAST,EAST,EAST,EAST,EAST,EAST, \
		NORTH,EAST,NORTH,EAST,NORTH,NORTH,NORTH,WEST,NORTH,WEST,WEST,NORTH,WEST,NORTH, \
		NORTH,WEST,NORTH,WEST,NORTH)
	if(actor.loc != top.loc || !follow_steps(ridge) || !follow_steps(list(WEST,NORTH,NORTH,NORTH)) || !pass_door(NORTH))
		return FALSE
	// Down the west flight. Approach from the foot of the table to avoid tipping the chairs.
	if(!follow_steps(list(NORTH,NORTH,NORTH,WEST,WEST)) || !pass_door(WEST))
		return FALSE
	if(!follow_steps(list(WEST,WEST,NORTH,EAST)) || !pass_door(EAST) || !follow_steps(list(EAST,EAST,SOUTH,SOUTH,EAST,NORTH,NORTH)))
		return FALSE
	var/obj/item/roguekey/custom/key = locate() in locate(115,180,z+1)
	if(!key || !actor.Adjacent(key))
		return FALSE
	key.attack_hand(actor)
	if(!actor.is_holding(key) || !follow_steps(list(SOUTH,SOUTH,EAST,EAST,EAST,NORTH,NORTH,NORTH,EAST,EAST,SOUTH)))
		return FALSE
	var/obj/structure/closet/crate/chest/box = locate() in locate(119,179,z+1)
	if(!box?.locked || !actor.Adjacent(box) || length(box.contents) != 3)
		return FALSE
	box.trykeylock(key,actor)
	if(box.locked || !box.open(actor))
		return FALSE
	var/obj/item/ingot/iron/bar = locate() in box.loc
	if(!bar)
		return FALSE
	actor.swap_hand()
	bar.attack_hand(actor)
	if(!actor.is_holding(bar) || !box.close(actor) || length(box.contents) != 2)
		return FALSE
	box.trykeylock(key,actor)
	if(!box.locked || !pass_door(EAST) || !follow_steps(list(EAST,NORTH,WEST,WEST)) || !pass_door(WEST))
		return FALSE
	// Visit the rune, leave by the second gate, and join the same trail.
	if(!follow_steps(list(WEST,WEST,WEST,WEST,NORTH)) || !(locate(/obj/structure/ritualcircle/malum) in actor.loc))
		return FALSE
	if(!follow_steps(list(SOUTH,EAST,EAST,EAST,SOUTH,SOUTH,WEST,SOUTH,SOUTH,SOUTH)) || !pass_door(SOUTH))
		return FALSE
	if(!follow_steps(list(SOUTH,SOUTH,SOUTH,WEST)) || !retrace(ridge))
		return FALSE
	if(actor.loc != top.loc)
		return FALSE
	top.travel(FALSE,actor,FALSE,bottom)
	if(actor.loc != bottom.loc || !retrace(bend) || !pass_jump(NORTH) || !retrace(pass_road))
		return FALSE
	if(!pass_jump(WEST) || !follow_steps(list(WEST,WEST,WEST)))
		return FALSE
	return actor.loc == start && actor.is_holding(key) && actor.is_holding(bar)

/datum/controller/subsystem/hamlet_passage_test/proc/run_checks()
	if(fexists("tmp/production/town-forest"))
		check_mountain = TRUE
		if(!monastery())
			fail("monastery [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE monastery jumps=4 doors=6 rune=1 iron=1 returned=1")
		check_mountain = FALSE
		if(!shop_stock())
			fail("shop stock [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE shop dress=1 boots=1 returned=1")
		if(!attic_stock())
			fail("attic stock [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE attic crates=7 silver=1 returned=1")
		if(!guest_wing())
			fail("guest wing [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE guest wing doors=2 chests=2 keys=4 returned=1")
		if(!fools_balcony())
			fail("fools balcony [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE jester laws=1 stable=1 returned=1")
		if(!watch_terrace())
			fail("watch terrace [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE watch terrace bunks=2 circuit=1 returned=1")
		if(!sluices())
			fail("sluices [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE sluices grates=2 shelters=4")
		if(!crypt_round())
			fail("crypt round [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE crypt churchie=1 sheet=1 returned=1")
		if(!veteran_rooms())
			fail("veteran rooms [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE veteran doors=2 bill=1 returned=1")
		if(!yard_store())
			fail("yard store [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE yard store crates=4 shelves=5 cup=1 returned=1")
		if(!dining_aisles())
			fail("dining aisles [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE dining garrison=1 den=1")
		if(!choir())
			fail("choir [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE choir reader=1 steps=38 rail=1")
		tower()
		if(!press())
			fail("archive press [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE archive printed=1 returned=1")
		if(!sanctum())
			fail("sanctum [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE sanctum shutters=3 rack=1 returned=1")
		if(!well_lane())
			fail("well lane [actor?.x],[actor?.y],[actor?.z]")
		if(!toll_aisle())
			fail("toll aisle [actor?.x],[actor?.y],[actor?.z]")
		log_world("PASSAGE well and toll errors=[errors]")
		if(!east_camp())
			fail("east camp [actor?.x],[actor?.y],[actor?.z]")
		if(!village())
			fail("village key and dispensary [actor?.x],[actor?.y],[actor?.z]")
		if(!company())
			fail("company quarters [actor?.x],[actor?.y],[actor?.z]")
		log_world("PASSAGE east errors=[errors]")
		if(!cloister_aisle())
			fail("cloister aisle [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE cloister aisle steps=16")
		if(!bunkhouse())
			fail("bunkhouse")
		else
			log_world("PASSAGE bunkhouse beds=3 water=900 returned=1")
		if(!square())
			fail("square platform")
		else
			log_world("PASSAGE square steps=24")
		if(!gate_cellar())
			fail("gate cellar [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE gate cellar tally=1 east=1 returned=1")
		if(!shelf_aisles())
			fail("shelf aisles [actor?.x],[actor?.y],[actor?.z]")
		else
			log_world("PASSAGE shelf aisles=4")
		counters()
		check_levels("town",base_z,base_z+4,1,128,94,52,52)
		check_levels("forest",base_z+7,base_z+9,1,128,16,0,0)
		doorways()
		log_world("PASSAGE complete errors=[errors]")
		return
	var/arrivals = 0
	for(var/turf/T in SSjob.latejoin_trackers)
		if(T.z != base_z || T.x < 119 || T.x > 125 || T.y < 60 || T.y > 67)
			continue
		if(!disembark(T))
			fail("disembark [T.x],[T.y]")
			continue
		arrivals++
	if(arrivals != 8)
		fail("arrivals [arrivals]")
	var/doors = 0
	for(var/x in list(121,123))
		if(!cabin(x))
			fail("cabin [x]")
			continue
		doors++
	var/grille = hatch()
	if(!grille)
		fail("foredeck hatch")
	QDEL_NULL(actor)
	log_world("PASSAGE arrivals=[arrivals] cabin=[doors] hatch=[grille]")
	// The loader packs the manor onto the forest levels and the lair beside the dream.
	check_levels("town",base_z,base_z+4,1,128,94,52,52)
	check_levels("forest",base_z+7,base_z+9,1,128,16,0,0)
	check_levels("manor",base_z+7,base_z+9,149,188,7,6,0)
	check_levels("dream",base_z+10,base_z+10,1,29,0,5,0)
	check_levels("lair",base_z+10,base_z+10,50,79,0,23,0)
	check_levels("camp",base_z+11,base_z+12,1,50,7,45,0)
	check_levels("fort",base_z+13,base_z+15,1,90,17,14,1)
	check_levels("centcom",1,1,1,128,0,2,0)
	check_levels("dungeon",base_z+5,base_z+6,1,200)
	log_world("PASSAGE complete errors=[errors]")
