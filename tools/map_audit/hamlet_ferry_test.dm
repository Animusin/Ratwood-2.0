// Optional include for an isolated, newly generated Hamlet dungeon.
SUBSYSTEM_DEF(hamlet_ferry_test)
	name = "Hamlet ferry test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/upper_z
	var/stage
	var/list/visitors = list()
	var/crossings = 0

/datum/controller/subsystem/hamlet_ferry_test/Initialize()
	if(!fexists("tmp/production/ferry-test"))
		return SS_INIT_SUCCESS
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	Master.sleep_offline_after_initializations = FALSE
	upper_z = SSmapping.station_start + 6
	addtimer(CALLBACK(src, PROC_REF(run_test)), 5 SECONDS)
	return SS_INIT_SUCCESS

// Template coordinates. The fork sits between the two forest caches.
/datum/controller/subsystem/hamlet_ferry_test/proc/site(x,y,lower = FALSE)
	return locate(153+x,57+y,upper_z-lower)

/datum/controller/subsystem/hamlet_ferry_test/proc/visitor(x)
	var/mob/living/carbon/human/consistent/H = new(site(x,7,TRUE))
	visitors += H
	H.mind_initialize()
	H.cmode = FALSE
	H.used_hand = 1
	return H

/datum/controller/subsystem/hamlet_ferry_test/proc/follow_path(mob/living/H, list/steps)
	for(var/dir in steps)
		var/turf/dest = get_step(H, dir)
		H.Move(dest, dir)
		sleep(2)
		if(H.loc != dest)
			log_world("FERRY blocked [H.x],[H.y],[H.z] toward [dest.x],[dest.y],[dest.z]")
			return FALSE
	return TRUE

/datum/controller/subsystem/hamlet_ferry_test/proc/climb(mob/living/H, x, up)
	var/obj/structure/ladder/L = locate() in site(x,7,up)
	var/obj/structure/ladder/other = locate() in site(x,7,!up)
	if(!L || !other || H.loc != L.loc || (up ? L.up != other || other.down != L : L.down != other || other.up != L))
		return FALSE
	L.attack_hand(H)
	if(H.loc != other.loc)
		return FALSE
	crossings++
	return TRUE

/datum/controller/subsystem/hamlet_ferry_test/proc/check_room()
	stage = "fixtures"
	var/obj/structure/secret_wall_controller/D = locate() in site(7,4)
	var/obj/structure/lever/L = locate() in site(6,3)
	var/obj/structure/closet/crate/chest/wicker/C = locate() in site(8,3)
	var/obj/structure/fluff/walldeco/W = locate() in site(3,4)
	var/obj/structure/fluff/walldeco/E = locate() in site(11,4)
	var/obj/structure/bell_common/B = locate() in site(7,7)
	if(!W || !E || !B || !D || !L || !C || C.locked || C.opened || D.is_open || !isclosedturf(D.loc))
		return FALSE
	stage = "circuit"
	// LateInitialize also links a redstone device to itself.
	log_world("FERRY wall=[D.redstone_id] lever=[L.redstone_id] attached=[length(L.redstone_attached)]")
	if(D.redstone_id != "hamlet_154_58_[upper_z-1]_ferryman" || L.redstone_id != D.redstone_id)
		return FALSE
	if(!(D in L.redstone_attached) || !(L in D.redstone_attached) || length((L.redstone_attached | D.redstone_attached) - list(L,D)))
		return FALSE
	var/mob/living/carbon/human/reader = visitor(3)
	stage = "west"
	if(!follow_path(reader,list(EAST)) || !climb(reader,4,TRUE) || !follow_path(reader,list(SOUTH,SOUTH,WEST)))
		return FALSE
	if(!reader.Adjacent(W) || !findtext(jointext(W.examine(reader)," "), "still waters"))
		return FALSE
	stage = "bell"
	if(!follow_path(reader,list(EAST,NORTH,EAST,EAST,EAST)) || !reader.Adjacent(B) || !findtext(jointext(B.examine(reader)," "),"west board"))
		return FALSE
	stage = "east"
	if(!follow_path(reader,list(EAST,EAST,EAST,EAST,SOUTH)) || !reader.Adjacent(E) || !findtext(jointext(E.examine(reader)," "),"carry us home"))
		return FALSE
	log_world("FERRY both boards and bell readable")
	var/phrase = "Still waters carry us home."
	stage = "range"
	reader.say(phrase)
	sleep(16)
	if(D.is_open || !follow_path(reader,list(NORTH,WEST,WEST,WEST,WEST,SOUTH)))
		return FALSE
	stage = "wrong"
	reader.say("Carry us home, still waters.")
	sleep(16)
	if(D.is_open || reader.loc != site(7,5))
		return FALSE
	stage = "call"
	reader.say(phrase)
	sleep(16)
	if(!D.is_open || !isopenturf(D.loc) || !follow_path(reader,list(SOUTH,SOUTH)))
		return FALSE
	log_world("FERRY rejected distant and reversed calls, accepted both lines nearby")
	stage = "exit"
	// The second player shuts the door while the reader is inside.
	var/mob/living/carbon/human/partner = visitor(12)
	if(!follow_path(partner,list(WEST)) || !climb(partner,11,TRUE) || !follow_path(partner,list(SOUTH,WEST,WEST,WEST,WEST,SOUTH)))
		return FALSE
	partner.say(phrase)
	sleep(16)
	if(D.is_open || !isclosedturf(D.loc) || !reader.Adjacent(L))
		return FALSE
	L.attack_hand(reader)
	sleep(16)
	if(!D.is_open || !follow_path(partner,list(SOUTH)))
		return FALSE
	stage = "occupied"
	L.attack_hand(reader)
	sleep(16)
	if(!D.is_open || partner.loc != D.loc || !D.close_timer || !follow_path(partner,list(NORTH,NORTH,EAST)))
		return FALSE
	sleep(65)
	if(D.is_open || !isclosedturf(D.loc))
		return FALSE
	log_world("FERRY inner release and occupied doorway retry passed")
	stage = "basket"
	if(!reader.Adjacent(C) || !C.open(reader))
		return FALSE
	var/obj/item/reagent_containers/food/snacks/rogue/crackerscooked/food = locate() in C.loc
	if(!food || !reader.Adjacent(food))
		return FALSE
	food.attack_hand(reader)
	if(food.loc != reader || !C.close(reader) || C.opened)
		return FALSE
	var/left = 0
	for(var/obj/item/reagent_containers/food/snacks/rogue/crackerscooked/I in C)
		left++
	if(left != 2 || !(locate(/obj/item/natural/fibers) in C))
		return FALSE
	stage = "home"
	L.attack_hand(reader)
	sleep(16)
	if(!D.is_open || !follow_path(reader,list(NORTH,NORTH)))
		return FALSE
	reader.say(phrase)
	sleep(16)
	if(D.is_open || !follow_path(partner,list(WEST,WEST,WEST,WEST,NORTH)) || !climb(partner,4,FALSE) || !follow_path(partner,list(WEST)))
		return FALSE
	if(!follow_path(reader,list(NORTH,EAST,EAST,EAST,EAST,NORTH)) || !climb(reader,11,FALSE) || !follow_path(reader,list(EAST)))
		return FALSE
	log_world("FERRY west and east crossed, rations remaining=[left]")
	return food.loc == reader && partner.loc == site(3,7,TRUE) && reader.loc == site(12,7,TRUE) && crossings == 4

/datum/controller/subsystem/hamlet_ferry_test/proc/run_test()
	var/success = check_room()
	log_world("FERRY complete success=[!!success] stage=[stage] ladders=[crossings]")
	for(var/mob/living/H in visitors)
		qdel(H)
