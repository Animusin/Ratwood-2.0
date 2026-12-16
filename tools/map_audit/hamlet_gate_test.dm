// Offline map test. Never include in the game DME.
SUBSYSTEM_DEF(hamlet_gate_test)
	name = "Hamlet gate crossings"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/errors = 0

/datum/controller/subsystem/hamlet_gate_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet world")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_gate_test/proc/crossing(x, y, z, delta, expect_blink, expect_shadow, dx = 0)
	var/turf/start = locate(x,y,z)
	var/turf/end = locate(x+dx,y+delta,z)
	var/mob/living/carbon/human/consistent/visitor = new(start)
	var/obj/effect/proc_holder/spell/invoked/shadowstep/shadow = new
	var/can_shadow = shadow.check_path(start, end)
	var/can_blink = !arcyne_validate_blink_dest(end,visitor) && !arcyne_validate_blink_path(start,end)
	if(can_blink)
		can_blink = do_teleport(visitor, end, channel = TELEPORT_CHANNEL_MAGIC) && visitor.loc == end
	if(can_shadow)
		visitor.forceMove(start)
		can_shadow = do_teleport(visitor, end, no_effects = TRUE) && visitor.loc == end
	log_world("GATE [x],[y],[z-SSmapping.station_start+1] dx=[dx] dy=[delta] blink=[!!can_blink] shadow=[!!can_shadow]")
	if(!!can_blink != expect_blink || !!can_shadow != expect_shadow)
		errors++
	qdel(shadow)
	qdel(visitor)

/datum/controller/subsystem/hamlet_gate_test/proc/test_gate(y, winch_y)
	var/z = SSmapping.station_start + 1
	var/obj/structure/gate/gate = locate() in locate(65,y,z)
	var/obj/structure/winch/winch = locate() in locate(66,winch_y,z+1)
	var/mob/living/carbon/human/consistent/guard = new(locate(66,winch_y-1,z+1))
	if(!gate || !winch || gate.attached_to != winch || winch.attached_gate != gate || gate.density || !guard.Adjacent(winch))
		log_world("GATE invalid attachment or landing at [y]")
		errors++
		qdel(guard)
		return
	for(var/closed in list(TRUE,FALSE))
		winch.attack_hand(guard)
		sleep(20)
		if(gate.density != closed || gate.isSwitchingStates)
			log_world("GATE state error at [y] expected closed=[closed]")
			errors++
		for(var/x in 65 to 67)
			var/turf/start = locate(x,y-1,z)
			var/mob/living/carbon/human/consistent/visitor = new(start)
			var/turf/next = locate(x,y,z)
			visitor.Move(next,NORTH)
			if(closed ? visitor.loc != start : visitor.loc != next)
				log_world("GATE walk error at [x],[y] closed=[closed]")
				errors++
			qdel(visitor)
			crossing(x,y-1,z,2,!closed,FALSE)
			crossing(x,y+1,z,-2,!closed,FALSE)
	qdel(guard)

/datum/controller/subsystem/hamlet_gate_test/proc/test_bridge()
	var/z = SSmapping.station_start + 1
	var/obj/structure/lever/control = locate() in locate(70,133,z)
	var/obj/structure/kybraxor/face = locate() in locate(66,130,z)
	var/mob/living/carbon/human/consistent/keeper = new(locate(70,134,z))
	if(!control || !face || !(face in control.redstone_attached) || !keeper.Adjacent(control))
		log_world("GATE missing bridge control")
		errors++
		qdel(keeper)
		return
	for(var/retracted in list(TRUE,FALSE))
		control.attack_hand(keeper)
		sleep(5 SECONDS)
		var/matched = 0
		for(var/x in 65 to 67)
			for(var/y in 128 to 130)
				var/obj/structure/floordoor/gatehatch/panel = locate() in locate(x,y,z)
				if(!panel || !(panel in control.redstone_attached) || panel.changing_state || panel.togg != retracted)
					continue
				if(!!(panel.obj_flags & BLOCK_Z_OUT_DOWN) == retracted || !!(panel.obj_flags & BLOCK_Z_IN_UP) == retracted)
					continue
				matched++
		log_world("GATE bridge retracted=[retracted] panels=[matched] face=[face.openn]")
		if(matched != 9 || face.changing_state || face.openn != retracted)
			errors++
	qdel(keeper)
	// Use all three lanes through the gate, then both watchroom doorsills.
	for(var/x in 65 to 67)
		var/mob/living/carbon/human/consistent/visitor = new(locate(x,127,z))
		for(var/y in 128 to 137)
			visitor.Move(get_step(visitor,NORTH),NORTH)
			sleep(2)
			if(visitor.loc != locate(x,y,z))
				log_world("GATE bridge crossing stopped before [x],[y]")
				errors++
				break
		qdel(visitor)
	for(var/side in list(EAST,WEST))
		var/x = side == EAST ? 62 : 70
		var/mob/living/carbon/human/consistent/guard = new(locate(x,134,z+1))
		for(var/d in list(side,side,side,SOUTH,side,side,NORTH,side,side,side))
			var/turf/dest = get_step(guard,d)
			guard.Move(dest,d)
			sleep(2)
			if(guard.loc != dest)
				log_world("GATE watch platform stopped before [dest.x],[dest.y]")
				errors++
				break
		qdel(guard)

/datum/controller/subsystem/hamlet_gate_test/proc/run_checks()
	var/z = SSmapping.station_start
	test_gate(85,86)
	test_gate(134,134)
	test_bridge()
	for(var/x in 66 to 67)
		crossing(x,82,z,2,FALSE,FALSE)
		crossing(x,84,z,-2,FALSE,FALSE)
		var/dx = x == 66 ? 1 : -1
		crossing(x,82,z,2,FALSE,FALSE,dx)
		crossing(x,84,z,-2,FALSE,FALSE,dx)
		crossing(x,81,z,5,FALSE,FALSE)
	crossing(67,84,z,2,TRUE,TRUE)
	crossing(66,81,z+1,2,TRUE,TRUE)
	log_world("GATE complete errors=[errors]")
