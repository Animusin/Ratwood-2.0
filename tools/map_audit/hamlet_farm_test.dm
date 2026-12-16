// Disposable Hamlet world only. Start at the kitchen landmark, walk both
// ways, and use only map stock and the output of the preceding operation.
SUBSYSTEM_DEF(hamlet_farm_test)
	name = "Hamlet wheat harvest"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/mob/living/carbon/human/consistent/farmer
	var/steps = 0
	var/stage = "start"

/datum/controller/subsystem/hamlet_farm_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	if(fexists("tmp/production/photos.json"))
		return SS_INIT_SUCCESS
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_farm)), 4 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_farm_test/proc/farm_tile(x,y)
	return locate(x,y,SSmapping.station_start+1)

/datum/controller/subsystem/hamlet_farm_test/proc/walk_line(x,y)
	var/turf/dest = locate(x,y,farmer.z)
	if(!dest || (farmer.x != x && farmer.y != y))
		return FALSE
	while(get_turf(farmer) != dest)
		var/direction = get_dir(farmer,dest)
		var/turf/next = get_step(farmer,direction)
		var/obj/structure/mineral_door/door = locate() in next
		if(door && !door.door_opened)
			if(door.locked)
				return FALSE
			farmer.myPath = list(next)
			door.attack_hand(farmer)
			sleep(5)
		farmer.Move(next,direction)
		if(get_turf(farmer) != next)
			log_world("FARM blocked [next.x],[next.y]")
			return FALSE
		steps++
		sleep(1)
	return TRUE

/datum/controller/subsystem/hamlet_farm_test/proc/visit_mill()
	stage = "mill lane"
	if(!walk_line(50,72) || !walk_line(47,72) || !walk_line(47,78))
		return FALSE
	stage = "mill east aisle"
	var/turf/counter = farm_tile(47,80)
	var/obj/structure/table/T = locate() in counter
	var/obj/item/reagent_containers/food/snacks/grown/wheat/W = locate() in counter
	if(!walk_line(48,78) || !walk_line(48,80) || !T || !pick_up(W))
		return FALSE
	T.attackby(W,farmer,"icon-x=16;icon-y=16")
	if(W.loc != counter || !walk_line(48,78) || !walk_line(46,78) || !walk_line(46,79))
		return FALSE
	var/obj/structure/closet/crate/C = locate() in farm_tile(46,80)
	if(!C || C.locked || !farmer.Adjacent(C) || !C.open(farmer) || !C.close(farmer))
		return FALSE
	log_world("FARM east aisle grain=1 crate=1")
	var/obj/structure/ladder/base = locate() in farmer.loc
	var/obj/structure/ladder/loft = base?.up
	var/obj/structure/ladder/top = loft?.up
	if(!top || top.down != loft || loft.down != base)
		return FALSE
	stage = "mill loft"
	base.travel(TRUE,farmer,FALSE,loft)
	var/obj/item/paper/scroll/tally = locate() in locate(48,80,loft.z)
	if(farmer.loc != loft.loc || !tally || !walk_line(46,80) || !walk_line(47,80) || !farmer.Adjacent(tally))
		return FALSE
	if(!walk_line(46,80) || !walk_line(46,79))
		return FALSE
	// Choose the direction at the middle landing in place of the client prompt.
	loft.travel(TRUE,farmer,FALSE,top)
	if(farmer.loc != top.loc)
		return FALSE
	top.travel(FALSE,farmer,FALSE,loft)
	if(farmer.loc != loft.loc)
		return FALSE
	loft.travel(FALSE,farmer,FALSE,base)
	if(farmer.loc != base.loc || !walk_line(46,78) || !walk_line(47,78) || !walk_line(47,72) || !walk_line(50,72) || !walk_line(50,65))
		return FALSE
	log_world("FARM mill returned=1 steps=[steps]")
	return TRUE

/datum/controller/subsystem/hamlet_farm_test/proc/to_field()
	return walk_line(50,65) && walk_line(50,68) && walk_line(49,68) && walk_line(49,69) && walk_line(48,69)

/datum/controller/subsystem/hamlet_farm_test/proc/to_kitchen()
	return walk_line(49,69) && walk_line(49,68) && walk_line(50,68) && walk_line(50,65) && walk_line(54,65) && walk_line(54,64) && walk_line(56,64)

/datum/controller/subsystem/hamlet_farm_test/proc/pick_up(obj/item/I)
	if(!I || !farmer.Adjacent(I) || farmer.get_active_held_item())
		return FALSE
	I.attack_hand(farmer)
	return farmer.get_active_held_item() == I

/datum/controller/subsystem/hamlet_farm_test/proc/plant_wheat()
	stage = "seed basket"
	var/turf/start = farm_tile(53,66)
	var/obj/structure/closet/crate/C = locate() in start
	if(!walk_line(53,65) || !C || C.locked || !farmer.Adjacent(C))
		return
	C.open(farmer)
	var/obj/item/seeds/wheat/seed
	for(var/obj/item/seeds/wheat/W in start)
		if(W.type == /obj/item/seeds/wheat)
			seed = W
			break
	if(!pick_up(seed))
		return
	stage = "bucket"
	var/obj/item/reagent_containers/glass/bucket/B = locate() in farm_tile(49,64)
	farmer.swap_hand()
	if(!walk_line(49,65) || !pick_up(B) || B.reagents.total_volume)
		return
	farmer.swap_hand()
	stage = "field"
	var/turf/bed = farm_tile(48,70)
	if(!to_field() || !farmer.Adjacent(bed) || !istype(bed,/turf/open/floor/rogue/dirt) || bed.can_see_sky == SEE_SKY_NO)
		return
	stage = "mound"
	seed.attack_turf(bed,farmer)
	var/obj/structure/soil/S = get_soil_on_turf(bed)
	if(!S || S.plant)
		return
	stage = "planting"
	S.attackby(seed,farmer)
	if(!QDELETED(seed) || !istype(S.plant,/datum/plant_def/wheat))
		return
	stage = "compost"
	var/obj/structure/composter/F = locate() in farm_tile(47,70)
	if(!walk_line(47,69) || !F || !farmer.Adjacent(F))
		return
	F.attack_hand(farmer)
	var/obj/item/compost/compost = farmer.get_active_held_item()
	if(!istype(compost) || !walk_line(48,69) || !farmer.Adjacent(S))
		return
	S.attackby(compost,farmer)
	if(!QDELETED(compost) || S.nutrition <= 0)
		return
	stage = "water barrel"
	farmer.swap_hand()
	var/obj/structure/fermentation_keg/water/keg = locate() in farm_tile(54,68)
	if(!walk_line(54,69) || !keg || !farmer.Adjacent(keg) || farmer.get_active_held_item() != B)
		return
	var/amount = keg.reagents.get_reagent_amount(/datum/reagent/water)
	farmer.used_intent = new /datum/intent/fill(farmer,B)
	B.attack_obj(keg,farmer)
	var/filled = B.reagents.get_reagent_amount(/datum/reagent/water)
	if(filled < 60 || amount-keg.reagents.get_reagent_amount(/datum/reagent/water) != filled)
		return
	stage = "watering"
	if(!walk_line(48,69) || !farmer.Adjacent(S))
		return
	S.attackby(B,farmer)
	if(!S.water || !B.reagents.has_reagent(/datum/reagent/water,10))
		return
	log_world("FARM planted wheat water=[S.water] nutrition=[S.nutrition] bucket=[B.reagents.total_volume]")
	return S

/datum/controller/subsystem/hamlet_farm_test/proc/prepare_table(obj/structure/table/T)
	stage = "water to kitchen"
	if(!to_kitchen() || !T || !farmer.Adjacent(T))
		return
	var/obj/item/reagent_containers/glass/bucket/B = farmer.get_active_held_item()
	T.attackby(B,farmer,"icon-x=24;icon-y=24")
	if(B.loc != T.loc)
		return
	stage = "millstone"
	var/turf/stock = farm_tile(55,63)
	var/obj/structure/closet/crate/C = locate() in stock
	if(!walk_line(55,64) || !C || C.locked || !farmer.Adjacent(C))
		return
	C.open(farmer)
	var/obj/item/millstone/M = locate() in stock
	if(!pick_up(M) || !walk_line(56,64) || !farmer.Adjacent(T))
		return
	T.attackby(M,farmer,"icon-x=9;icon-y=18")
	if(M.loc == T.loc)
		return M

/datum/controller/subsystem/hamlet_farm_test/proc/harvest(obj/structure/soil/S)
	stage = "return to field"
	if(!walk_line(54,64) || !walk_line(54,65) || !to_field() || !farmer.Adjacent(S))
		return FALSE
	// Exercise all regular soil processes, advancing only this crop's clock.
	stage = "growth"
	var/cycles = 0
	while(!S.produce_ready && !S.plant_dead && cycles < 1200)
		S.process()
		cycles++
	log_world("FARM growth cycles=[cycles] ready=[S.produce_ready] health=[S.plant_health]")
	if(!S.produce_ready)
		return FALSE
	stage = "harvest"
	S.attack_hand(farmer)
	var/list/harvested = list()
	for(var/obj/item/natural/chaff/wheat/W in S.loc)
		harvested += W
	if(length(harvested) < 2)
		return FALSE
	log_world("FARM harvest stalks=[length(harvested)]")
	stage = "shucking"
	for(var/i in 1 to 2)
		var/obj/item/natural/chaff/wheat/W = harvested[i]
		if(!farmer.Adjacent(W))
			return FALSE
		W.attack_right(farmer)
		if(!QDELETED(W) || !istype(farmer.get_active_held_item(),/obj/item/reagent_containers/food/snacks/grown/wheat))
			return FALSE
		farmer.swap_hand()
	return TRUE

/datum/controller/subsystem/hamlet_farm_test/proc/bake(obj/item/millstone/M)
	stage = "grain to kitchen"
	if(!to_kitchen() || !farmer.Adjacent(M))
		return FALSE
	var/turf/work = get_turf(M)
	var/obj/item/reagent_containers/glass/bucket/B = locate() in work
	if(!B || (locate(/obj/item/reagent_containers/powder/flour) in work))
		return FALSE
	stage = "mill"
	for(var/i in 1 to 2)
		var/obj/item/grain = farmer.get_active_held_item()
		if(!grain || !M.attackby(grain,farmer) || !QDELETED(grain))
			return FALSE
		farmer.swap_hand()
	var/obj/item/reagent_containers/powder/flour/flour = locate() in work
	stage = "mix"
	if(!flour || !pick_up(B))
		return FALSE
	var/water = B.reagents.get_reagent_amount(/datum/reagent/water)
	flour.attackby(B,farmer)
	if(!flour.water_added || water-B.reagents.get_reagent_amount(/datum/reagent/water) != 10)
		return FALSE
	farmer.swap_hand()
	stage = "knead"
	flour.attack_hand(farmer)
	var/obj/item/reagent_containers/food/snacks/rogue/dough_base/base = locate() in work
	var/obj/item/reagent_containers/powder/flour/extra = locate() in work
	if(!base || !pick_up(extra))
		return FALSE
	base.attackby(extra,farmer)
	var/obj/item/reagent_containers/food/snacks/rogue/dough/D = locate() in work
	if(!QDELETED(extra) || !pick_up(D))
		return FALSE
	stage = "oven access"
	var/obj/machinery/light/rogue/oven/O = locate() in farm_tile(55,66)
	if(!walk_line(55,64) || !walk_line(55,65) || !O?.on || !farmer.Adjacent(O) || length(O.food))
		return FALSE
	stage = "baking"
	O.attackby(D,farmer,"icon-x=16;icon-y=24")
	if(!(D in O.food))
		return FALSE
	for(var/i in 1 to 180)
		if(O.donefoods)
			break
		O.process()
	if(!O.donefoods)
		return FALSE
	O.attack_hand(farmer,"icon-x=16;icon-y=24")
	var/obj/item/reagent_containers/food/snacks/rogue/bread/loaf = farmer.get_active_held_item()
	if(!istype(loaf))
		return FALSE
	stage = "serve"
	var/obj/structure/table/T = locate() in farm_tile(50,64)
	if(!walk_line(50,65) || !T || !farmer.Adjacent(T))
		return FALSE
	T.attackby(loaf,farmer,"icon-x=16;icon-y=16")
	return loaf.loc == T.loc

/datum/controller/subsystem/hamlet_farm_test/proc/run_farm()
	farmer = new(farm_tile(50,65))
	farmer.mind_initialize()
	farmer.cmode = FALSE
	farmer.used_hand = 1
	var/datum/advclass/soilson/job = new
	for(var/skill in list(/datum/skill/labor/farming,/datum/skill/craft/cooking))
		farmer.adjust_skillrank(skill,job.subclass_skills[skill]-farmer.get_skill_level(skill),TRUE)
	qdel(job)
	var/obj/structure/soil/S
	if(visit_mill())
		S = plant_wheat()
	var/obj/structure/table/T = locate() in farm_tile(56,63)
	var/obj/item/millstone/M
	if(S)
		M = prepare_table(T)
	var/passed = M && harvest(S) && bake(M)
	log_world("FARM complete success=[!!passed] stage=[stage] position=[farmer.x],[farmer.y] steps=[steps]")
	qdel(farmer)
