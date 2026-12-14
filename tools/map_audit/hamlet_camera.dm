// Optional include for an isolated test DME only. This moves the local
// lobby viewer and writes screenshots in the Dream Seeker screenshot folder.
SUBSYSTEM_DEF(hamlet_camera)
	name = "Hamlet camera"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_camera/Initialize()
	if(SSmapping.current_map.map_name == "Rogue Hamlet" && fexists("tmp/production/photos.json"))
		Master.sleep_offline_after_initializations = FALSE
		addtimer(CALLBACK(src, PROC_REF(capture_rooms)), 10 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_camera/proc/capture_rooms()
	set waitfor = FALSE
	var/client/observer
	for(var/retry in 1 to 180)
		for(var/client/candidate as anything in GLOB.clients)
			if(candidate.is_localhost() && istype(candidate.mob, /mob/dead/new_player))
				observer = candidate
				break
		if(observer)
			break
		sleep(1 SECONDS)
	if(!observer)
		log_world("PHOTO no local viewer")
		return
	sleep(10 SECONDS)
	if(!istype(observer?.mob, /mob/dead/new_player))
		return
	var/list/frames = json_decode(file2text("tmp/production/photos.json"))
	observer.mob.hud_used?.show_hud(HUD_STYLE_NOHUD)
	observer.mob.sight = SEE_TURFS | SEE_MOBS | SEE_OBJS
	observer.mob.see_in_dark = 8
	// A separate inspection pass can reveal props in pitch-black caverns.
	// Do not use this pass to assess normal game lighting.
	if(fexists("tmp/production/inspect-lighting"))
		observer.mob.lighting_alpha = LIGHTING_PLANE_ALPHA_MOSTLY_INVISIBLE
		observer.mob.sync_lighting_plane_alpha()
		log_world("CAMERA reduced darkness")
	observer.change_view("21x17")
	observer.perspective = EYE_PERSPECTIVE
	for(var/list/xyz as anything in frames)
		if(!istype(observer?.mob, /mob/dead/new_player))
			return
		var/turf/target = locate(xyz[1], xyz[2], SSmapping.station_start + xyz[3] - 1)
		if(!target)
			CRASH("Invalid Hamlet camera target [json_encode(xyz)]")
		observer.mob.forceMove(target)
		observer.eye = target
		sleep(32)
		if(!istype(observer?.mob, /mob/dead/new_player))
			return
		log_world("PHOTO [jointext(xyz, ",")]")
		winset(observer, null, "command=\".screenshot auto\"")
		sleep(8)
	log_world("PHOTO done")
