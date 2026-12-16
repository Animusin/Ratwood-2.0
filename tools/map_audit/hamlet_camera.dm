// Optional include for an isolated test DME only. This moves the local
// lobby viewer and writes screenshots in the Dream Seeker screenshot folder.
SUBSYSTEM_DEF(hamlet_camera)
	name = "Hamlet camera"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_camera/Initialize()
	var/reference = SSmapping.current_map.map_name == "Rockhill" && fexists("tmp/production/rockhill-reference")
	if((SSmapping.current_map.map_name == "Rogue Hamlet" || reference) && fexists("tmp/production/photos.json"))
		Master.sleep_offline_after_initializations = FALSE
		// Outfits are equipped by timers in the lobby. Run the normal game
		// sprite queue here too, or the camera sees the initial bare bodies.
		SSiconupdates.runlevels |= RUNLEVEL_LOBBY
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
	var/panorama = ("dungeon-atlas" in frames) || ("wide" in frames)
	if("wide" in frames)
		if(frames[1] != "wide" || length(frames) < 2 || fexists("tmp/production/game-lighting"))
			CRASH("Use wide followed by coordinate triples in a full-visibility test world")
		frames.Cut(1,2)
		for(var/point in frames)
			if(!islist(point) || length(point) != 3)
				CRASH("Expected coordinate triples after wide")
	else if(panorama)
		if(length(frames) != 1 || SSmapping.current_map.map_name != "Rogue Hamlet" || fexists("tmp/production/game-lighting"))
			CRASH("Use dungeon-atlas alone in a full-visibility Hamlet test world")
		// 41 by 35 tiles per shot. Keep both floors in the same generation,
		// including the edge of the map and at least one tile of overlap.
		frames = list()
		for(var/y in list(183,154,120,86,52,18))
			for(var/x in list(21,61,101,141,180))
				frames += list(list(x,y,6),list(x,y,7))
	if("dungeon" in frames)
		if(SSmapping.current_map.map_name != "Rogue Hamlet")
			CRASH("Generated-room tour requires Rogue Hamlet")
		frames = dungeon_frames() + (frames - list("dungeon"))
	observer.mob.hud_used?.show_hud(HUD_STYLE_NOHUD)
	observer.mob.sight = SEE_TURFS | SEE_MOBS | SEE_OBJS
	observer.change_view(panorama ? "41x35" : "21x17")
	// Inspect actual source sprites even on completely unlit tiles. Only
	// the local lobby viewer in the disposable camera build sees this.
	var/game_light = fexists("tmp/production/game-lighting")
	observer.mob.see_in_dark = game_light ? 8 : 100
	if(!game_light)
		observer.mob.lighting_alpha = LIGHTING_PLANE_ALPHA_INVISIBLE
		observer.mob.sync_lighting_plane_alpha()
		// Dark mountain and woodland art stays dim even with alpha zero.
		// Keep true black for the PNG verifier. Leave mixed tours unchanged.
		var/gain = 1
		if(fexists("tmp/production/inspect-shadows"))
			gain = 2
		else if(SSmapping.current_map.map_name == "Rogue Hamlet" && !fexists("tmp/production/native-colors"))
			gain = 1.6
			for(var/list/shot as anything in frames)
				var/town = shot[3] >= 1 && shot[3] <= 5 && shot[2] <= 192
				var/forest = shot[3] >= 8 && shot[3] <= 10 && shot[2] <= 128
				if(shot[1] > 128 || (!town && !forest))
					gain = 1
					break
		if(gain > 1)
			observer.color = list(gain,0,0, 0,gain,0, 0,0,gain)
			log_world("INSPECTION shadows=1 gain=[gain]")
	log_world("CAMERA game_light=[game_light] alpha=[observer.mob.lighting_alpha] see_in_dark=[observer.mob.see_in_dark]")
	observer.perspective = EYE_PERSPECTIVE
	var/verify_png = fexists("tmp/production/photo-check/ready")
	var/request_id = 0
	var/frame_id = 0
	if(verify_png && fexists("tmp/production/photo-check/request-1"))
		CRASH("Use an empty photo-check directory per camera session")
	for(var/list/xyz as anything in frames)
		frame_id++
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
		var/accepted = FALSE
		for(var/attempt in 1 to 5)
			if(!istype(observer?.mob, /mob/dead/new_player))
				return
			if(!game_light)
				var/atom/movable/screen/plane_master/lighting/plane = observer.mob.hud_used?.plane_masters["[LIGHTING_PLANE]"]
				if(!plane || plane.alpha != LIGHTING_PLANE_ALPHA_INVISIBLE || observer.mob.see_in_dark != 100)
					CRASH("Inspection lighting lost at [target.x],[target.y],[target.z]")
			// A correct lighting plane does not guarantee a rendered client frame.
			if(verify_png)
				request_id++
				text2file(json_encode(list(frame_id, attempt, xyz, panorama ? 1312 : 672, panorama ? 1120 : 544)), "tmp/production/photo-check/request-[request_id]")
			winset(observer, null, "command=\".screenshot auto\"")
			sleep(8)
			if(!verify_png)
				accepted = TRUE
				break
			var/reply = "tmp/production/photo-check/reply-[request_id]"
			for(var/wait_tick in 1 to 100)
				if(fexists(reply))
					break
				sleep(2)
			var/result = file2text(reply)
			if(result == "ok")
				accepted = TRUE
				break
			if(result != "black")
				log_world("PHOTO failed missing or invalid PNG at [jointext(xyz, ",")]")
				return
			log_world("CAMERA rejected black frame=[frame_id] attempt=[attempt]")
			sleep(32)
		if(!accepted)
			log_world("PHOTO failed repeated black PNG at [jointext(xyz, ",")]")
			return
		log_world("PHOTO [jointext(xyz, ",")]")
	if(verify_png)
		text2file("[frame_id]", "tmp/production/photo-check/done")
	log_world("PHOTO done")

// Follow the actual generated rooms, including those outside the two
// reserved sockets. The camera uses station-relative z, not local DMM z.
/datum/controller/subsystem/hamlet_camera/proc/dungeon_frames()
	var/list/tour = list(list(99,131,6),list(160,64,6),list(99,120,6),list(160,53,6),list(99,143,6),list(160,76,6))
	for(var/obj/structure/closet/crate/chest/crate in world)
		if(crate.z != SSmapping.station_start+5)
			continue
		var/tag
		var/x = crate.x
		var/y = crate.y
		switch(crate.name)
			if("sexton's effects")
				tag = "ossuary"
				x += 4
				y -= 3
			if("weaver's basket")
				tag = "spinners"
				x += 4
				y += 2
			if("sluice keeper's box")
				tag = "cistern"
				x -= 2
				y -= 3
			if("registrar's strongbox")
				tag = "archive"
				x += 4
				y += 3
			if("forager's creel")
				tag = "spring"
				x -= 2
				y += 4
		if(tag)
			log_world("NEWROOM [tag] [x] [y]")
			if((x == 99 && (y == 120 || y == 143)) || (x == 160 && (y == 53 || y == 76)))
				continue
			tour += list(list(x,y,6))
	for(var/obj/item/reagent_containers/glass/bottle/rogue/whitewine/wine in world)
		if(wine.z != SSmapping.station_start+6 || !isturf(wine.loc))
			continue
		if(!(locate(/obj/structure/table/wood/fancy/red) in wine.loc) || !(locate(/obj/item/reagent_containers/glass/cup/silver) in wine.loc))
			continue
		log_world("NEWROOM supper [wine.x] [wine.y]")
		tour += list(list(wine.x,wine.y,7))
	for(var/obj/structure/chair/wood/rogue/throne/seat in world)
		if(seat.z != SSmapping.station_start+5 || !(locate(/obj/structure/stairs/stone) in locate(seat.x+5,seat.y-8,seat.z)))
			continue
		log_world("NEWROOM vigil [seat.x] [seat.y-5]")
		tour += list(list(seat.x,seat.y-5,6),list(seat.x,seat.y-5,7))
	tour += list(list(99,112,6),list(160,45,6),list(99,108,7),list(159,41,7))
	return tour
