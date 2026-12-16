// Include only in a disposable, offline Hamlet test DME.
SUBSYSTEM_DEF(hamlet_mechanisms_test)
	name = "Hamlet locks and controls"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/errors = 0
	var/pending = 0
	var/list/keys = list()
	var/list/used_ids = list()

/datum/controller/subsystem/hamlet_mechanisms_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet world")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_mechanisms_test/proc/local_map(atom/A)
	var/level = A.z - SSmapping.station_start + 1
	return (level >= 1 && level <= 5) || (level >= 8 && level <= 10)

/datum/controller/subsystem/hamlet_mechanisms_test/proc/fail(atom/A, reason)
	errors++
	log_world("LATCH error [A?.x],[A?.y],[A?.z] [reason]")

/datum/controller/subsystem/hamlet_mechanisms_test/proc/check_lock(obj/structure/S, mob/living/user)
	var/obj/item/roguekey/key = keys[S.lockid]
	if(!key || !key.lockhash || key.lockhash != S.lockhash || key.lockhash != GLOB.lockids[S.lockid])
		fail(S, "no matching key for [S.lockid]")
		return
	used_ids[S.lockid] = TRUE
	var/obj/item/roguekey/wrong = keys[S.lockid == "warden" ? "church" : "warden"]
	var/before = S.locked
	var/obj/structure/mineral_door/door = S
	var/obj/structure/closet/box = S
	for(var/i in 1 to 3)
		var/obj/item/roguekey/test = i == 1 ? wrong : key
		if(istype(door))
			door.trykeylock(test,user)
		else
			box.trykeylock(test,user)
		if(S.locked != (i == 2 ? !before : before))
			fail(S, "lock [S.lockid] step [i]")
			return

/datum/controller/subsystem/hamlet_mechanisms_test/proc/state(obj/structure/S)
	if(istype(S,/obj/structure/floordoor) || istype(S,/obj/structure/bars/grille))
		return !!(S.obj_flags & BLOCK_Z_OUT_DOWN)
	if(istype(S,/obj/structure/secret_wall_controller))
		return isopenturf(get_turf(S))
	if(istype(S,/obj/structure/kybraxor))
		var/obj/structure/kybraxor/face = S
		return face.openn
	return S.density

/datum/controller/subsystem/hamlet_mechanisms_test/proc/test_lever(obj/structure/lever/L, count)
	var/list/targets = list()
	for(var/obj/structure/S in L.redstone_attached)
		if(!local_map(S) || S.redstone_id != L.redstone_id || !(L in S.redstone_attached))
			fail(L, "foreign or one-way link [L.redstone_id]")
		// The three chapel bells are inputs, like the inside release.
		if(!istype(S,/obj/structure/lever) && !istype(S,/obj/structure/bell_common/hamlet))
			targets[S] = state(S)
	if(length(targets) != count)
		fail(L, "[L.redstone_id] expected [count] targets, found [length(targets)]")
	var/mob/living/carbon/human/consistent/H = new(get_turf(L))
	for(var/i in 1 to 2)
		L.attack_hand(H)
		sleep(L.redstone_id == "gatelava" ? 50 : 16)
		for(var/obj/structure/S as anything in targets)
			if(state(S) != (i == 1 ? !targets[S] : targets[S]))
				fail(S, "[L.redstone_id] from [L.x],[L.y] step [i]")
	qdel(H)

/datum/controller/subsystem/hamlet_mechanisms_test/proc/test_winch(obj/structure/winch/W)
	var/obj/structure/gate/G = W.attached_gate
	if(!G || G.redstone_id || G.attached_to != W || G.gid != W.gid || !local_map(G))
		fail(W, "unpaired winch [W.gid]")
		return
	var/before = G.density
	var/mob/living/carbon/human/consistent/H = new(get_turf(W))
	for(var/i in 1 to 2)
		W.attack_hand(H)
		sleep(20)
		if(G.density != (i == 1 ? !before : before) || G.isSwitchingStates)
			fail(G, "gate [W.gid] step [i]")
	qdel(H)

/datum/controller/subsystem/hamlet_mechanisms_test/proc/test_hold()
	var/z = SSmapping.station_start
	var/obj/structure/ladder/ladder = locate() in locate(122,69,z)
	var/obj/structure/closet/chest = locate() in locate(123,69,z)
	var/mob/living/carbon/human/consistent/H = new(locate(122,71,z))
	for(var/y in list(70,69))
		H.Move(get_step(H,SOUTH),SOUTH)
		sleep(2)
		if(H.loc != locate(122,y,z))
			fail(H, "hold blocked before [y]")
	if(!ladder?.up || ladder.up.down != ladder || !chest || !H.Adjacent(chest))
		fail(H, "missing exit or inaccessible chest")
	else
		ladder.use(H)
		if(H.loc != locate(122,69,z+1))
			fail(H, "cannot climb back to deck")
	qdel(H)

/datum/controller/subsystem/hamlet_mechanisms_test/proc/test_bells()
	var/z = SSmapping.station_start+7
	var/obj/structure/lever/release = locate() in locate(14,108,z)
	var/obj/structure/secret_wall_controller/panel = locate() in locate(13,107,z)
	var/obj/structure/bell_common/hamlet/ferry/ferry = locate() in locate(8,109,z)
	var/obj/structure/bell_common/hamlet/mason/mason = locate() in locate(9,109,z)
	var/obj/structure/bell_common/hamlet/keeper/keeper = locate() in locate(10,109,z)
	if(!release || !panel || !ferry || !mason || !keeper || panel.is_open)
		fail(release, "missing chapel circuit")
		return
	var/mob/living/carbon/human/consistent/H = new(locate(9,108,z))
	for(var/obj/structure/bell_common/hamlet/bell in list(ferry,keeper,mason,ferry))
		if(!(bell in release.redstone_attached))
			fail(bell, "disconnected bell")
		bell.attack_hand(H)
		sleep(6)
	sleep(16)
	if(!panel.is_open)
		fail(panel, "bell sequence did not open chapel")
	else
		H.forceMove(get_turf(release))
		release.attack_hand(H)
		sleep(16)
		if(panel.is_open)
			fail(panel, "inside lever did not reset chapel")
	qdel(H)

/datum/controller/subsystem/hamlet_mechanisms_test/proc/test_rewards()
	var/z = SSmapping.station_start
	for(var/list/site as anything in list(list(88,41,z,/obj/item/roguecoin/silver),list(28,73,z+7,/obj/item/roguegem/yellow),list(106,63,z+7,/obj/item/roguegem/green)))
		var/turf/T = locate(site[1],site[2],site[3])
		var/obj/structure/closet/box = locate() in T
		if(!box || !(locate(site[4]) in box))
			fail(T, "missing stored reward [site[4]]")
	var/turf/rack = locate(16,128,z)
	if(!(locate(/obj/structure/rack/rogue) in rack) || !(locate(/obj/item/roguegem/yellow) in rack))
		fail(rack, "missing cave rack or reward")

// Switch independent circuits concurrently, but serialize levers sharing a target.
/datum/controller/subsystem/hamlet_mechanisms_test/proc/test_circuit(list/controls, count)
	set waitfor = FALSE
	for(var/obj/structure/lever/L in controls)
		test_lever(L,count)
	pending--

/datum/controller/subsystem/hamlet_mechanisms_test/proc/run_checks()
	var/list/expected = list("cave"=1,"bum"=1,"fightclub"=2,"warehouse_shutter"=5,"stewardshutter"=2,
		"merchant"=7,"throneroom_grille"=1,"gatelava"=10,"ship_grile"=1,"hamlet_pestra"=3,"balloon_shutter"=3,
		"rhhamlet_ossuary"=1,"rhhamlet_knell"=1,"rhhamlet_freight"=1,"cryptdungeon4"=2,"cryptdungeon3"=2,
		"rhhamlet_toll"=1,"rhhamlet_stars"=1,"rhhamlet_shuttle"=2,"rhhamlet_vespers"=1,"rhhamlet_choir"=1,"rhhamlet_archive"=1)
	for(var/obj/item/roguekey/K as anything in subtypesof(/obj/item/roguekey))
		var/id = initial(K.lockid)
		if(id && GLOB.lockids[id])
			keys[id] = new K(null)
	for(var/obj/item/roguekey/K in world)
		if(K.lockid && !keys[K.lockid] && local_map(get_turf(K)))
			keys[K.lockid] = K
	var/mob/living/carbon/human/consistent/H = new(locate(122,72,SSmapping.station_start+1))
	var/doors = 0
	var/boxes = 0
	for(var/obj/structure/mineral_door/D in world)
		if(local_map(D) && D.lockid)
			// Resident claims stamp the house ID and hash onto a blank at handover.
			if(D.grant_resident_key && D.resident_role && D.resident_key_type && !keys[D.lockid])
				var/obj/item/roguekey/resident = new D.resident_key_type(null)
				resident.lockid = D.lockid
				resident.lockhash = D.lockhash
				keys[D.lockid] = resident
			check_lock(D,H)
			doors++
	for(var/obj/structure/closet/C in world)
		if(local_map(C) && C.lockid)
			check_lock(C,H)
			boxes++
	qdel(H)
	log_world("LATCH doors=[doors] boxes=[boxes] keys=[length(used_ids)] errors=[errors]")
	test_hold()
	test_rewards()
	test_bells()
	var/winches = 0
	for(var/obj/structure/winch/W in world)
		if(local_map(W))
			test_winch(W)
			winches++
	var/list/seen = list()
	var/levers = 0
	for(var/obj/structure/lever/L in world)
		if(local_map(L))
			if(!expected[L.redstone_id])
				fail(L, "unknown circuit [L.redstone_id]")
				continue
			if(!seen[L.redstone_id])
				seen[L.redstone_id] = list()
			seen[L.redstone_id] += L
			levers++
	pending = length(seen)
	for(var/id in seen)
		test_circuit(seen[id],expected[id])
	var/deadline = world.time + 60 SECONDS
	while(pending && world.time < deadline)
		sleep(5)
	if(doors < 299 || boxes < 41 || length(used_ids) < 54)
		fail(null, "lost mapped locks")
	if(pending || winches != 4 || levers != 32 || length(expected - seen))
		fail(null, "missing controls")
	log_world("LATCH complete winches=[winches] levers=[levers] circuits=[length(seen)] errors=[errors]")
