// Optional offline world capture. Appended only to the independent test DME.
SUBSYSTEM_DEF(hamlet_survey)
	name = "Hamlet survey"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/proc/hm_view(image/a, depth = 0)
	var/list/layers
	if(depth < 3 && (length(a.overlays) || length(a.underlays)))
		layers = list()
		for(var/image/I as anything in a.underlays)
			if(I?.alpha && I.plane != LIGHTING_PLANE)
				layers += list(list(-1,hm_view(I, depth+1)))
		for(var/image/I as anything in a.overlays)
			if(I?.alpha && I.plane != LIGHTING_PLANE)
				layers += list(list(1,hm_view(I, depth+1)))
	var/matrix/mat = a.transform
	var/list/xform
	if(mat && (mat.a != 1 || mat.b || mat.c || mat.d || mat.e != 1 || mat.f))
		xform = list(mat.a,mat.b,mat.c,mat.d,mat.e,mat.f)
	return list("[a.icon]",a.icon_state,a.dir,a.pixel_x,a.pixel_y,a.plane,a.layer,a.alpha,a.color,layers,xform,a.blend_mode)

/proc/hm_atom(atom/A, include_sprite)
	var/list/info = list("type"="[A.type]","dir"=A.dir,"density"=A.density)
	if(A.opacity)
		info["opacity"] = 1
	if(isturf(A))
		var/turf/T = A
		var/area/place = T.loc
		if(place.noteleport)
			info["noteleport"] = 1
		if(T.teleport_restricted)
			info["restricted"] = 1
		if(T.platform_atom_count)
			info["platform"] = T.platform_atom_count
		if(istype(T,/turf/closed))
			var/turf/closed/C = T
			info["wallclimb"] = C.wallclimb
			info["climbdiff"] = C.climbdiff
		if(istype(T,/turf/open/water))
			var/turf/open/water/W = T
			info["water_level"] = W.water_level
		if(include_sprite && isopenturf(T))
			info["lux"] = round(T.get_lumcount(),0.01)
	if(isobj(A))
		var/obj/O = A
		if(O.obj_flags & BLOCK_Z_IN_DOWN)
			info["block_in_down"] = 1
		if(O.obj_flags & BLOCK_Z_OUT_UP)
			info["block_out_up"] = 1
		if(O.obj_flags & BLOCK_Z_IN_UP)
			info["block_in_up"] = 1
		if(istype(O,/obj/structure) || istype(O,/obj/item/roguekey) || istype(O,/obj/item/storage/keyring))
			for(var/prop in list("climbable","keylock","locked","lockid","lockhash","masterkey","door_opened","gid","opened","lock_strength","grant_resident_key","lockbroken","can_be_unlocked","welded"))
				if(!(prop in O.vars))
					continue
				var/value = O.vars[prop]
				if(!isnull(value) && (isnum(value) || istext(value)))
					info[prop] = value
			if(istype(O,/obj/structure/mineral_door) || istype(O,/obj/structure/closet) || istype(O,/obj/item/roguekey))
				info["name"] = O.name
	if(include_sprite && !A.invisibility && A.alpha && (A.icon || length(A.overlays) || length(A.underlays)))
		info["view"] = hm_view(A)
	if(A.light_outer_range && A.light_on)
		info["light"] = list(A.light_outer_range,A.light_power,A.light_color)
	return info

// Opt-in only. Appraising an item can initialize its randomized sellprice.
// A quote assumes an account and enough Treasury funds. It excludes
// overflow exports and is never used to pay a character.
/proc/hm_dungeon_balance(atom/movable/A, list/info)
	if(isliving(A))
		var/mob/living/M = A
		info["awake"] = M.stat == CONSCIOUS
		info["dead"] = M.stat == DEAD
		return
	if(!isitem(A))
		return
	var/obj/item/I = A
	info["fixed"] = !!I.anchored
	if(I.anchored)
		return
	info["appraisal"] = I.get_real_price() || 0
	if(istype(I, /obj/item/roguebin))
		return
	var/obj/item/natural/bundle/B = istype(I, /obj/item/natural/bundle) ? I : null
	for(var/datum/roguestock/R in SStreasury.stockpile_datums)
		if(B)
			if(B.stacktype != R.item_type)
				continue
		else if(!istype(I, R.item_type) || !R.check_item(I))
			continue
		if(!R.accept_toggle_enabled || R.stockpile_amount >= R.stockpile_limit)
			return
		R.refresh_auto_price()
		if(B)
			info["quote"] = R.payout_price * B.amount
		else
			var/list/settlement = R.get_quality_settlement(I)
			info["quote"] = settlement["seller_payout"]
		return

/proc/hm_dump_grid(id, width, height, zstart, levels, include_sprite, x_offset = 0, y_offset = 0, balance = FALSE)
	var/outfile = "tmp/production/capture/[id].jsonl"
	if(fexists(outfile))
		CRASH("Refusing to overwrite [outfile]")
	var/list/buffer = list()
	for(var/z in 1 to levels)
		for(var/y in 1 to height)
			for(var/x in 1 to width)
				var/turf/T = locate(x+x_offset,y+y_offset,zstart+z-1)
				if(!T)
					continue
				var/list/atoms = list(hm_atom(T,include_sprite))
				for(var/atom/movable/A in T)
					if(istype(A,/atom/movable/openspace_backdrop))
						continue
					// A multi-tile gate blocks every turf, but draws once at its origin.
					var/list/record = hm_atom(A,include_sprite && A.loc == T)
					if(balance && A.loc == T)
						hm_dungeon_balance(A,record)
					if(A.loc != T)
						record["origin"] = list(A.x-x_offset,A.y-y_offset,A.z-zstart+1)
					atoms += list(record)
					if(istype(A,/obj/structure/closet) || istype(A,/obj/item/storage/keyring) || istype(A,/obj/structure/bookcase) || istype(A,/obj/structure/mannequin))
						for(var/obj/item/I in A)
							var/list/entry = hm_atom(I,FALSE)
							if(balance)
								hm_dungeon_balance(I,entry)
							entry["container"] = "[A.type]"
							atoms += list(entry)
				var/area/AR = T.loc
				buffer += json_encode(list(x,y,z,"[AR.type]",atoms))
			if(length(buffer)>=400)
				text2file(jointext(buffer,"\n"),outfile)
				buffer.Cut()
				CHECK_TICK
		log_world("SURVEY [id] level [z] from [zstart+z-1]")
	if(length(buffer))
		text2file(jointext(buffer,"\n"),outfile)

/datum/controller/subsystem/hamlet_survey/Initialize()
	// Closed closets queue take_contents during map load. A synchronous
	// capture can show supplies on their lids before that callback runs.
	// Like /world/proc/HandleTestRun, keep an empty test world ticking.
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(capture_map)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_survey/proc/capture_map()
	for(var/datum/job/J as anything in SSjob.occupations)
		text2file(json_encode(list("[J.type]", J.title,J.total_positions,J.spawn_positions)),"tmp/production/capture/jobs.jsonl")
	var/town = SSmapping.station_start
	var/hamlet = SSmapping.current_map.map_name == "Rogue Hamlet"
	log_world("SURVEY [SSmapping.current_map.map_name] first z [town]")
	if(fexists("tmp/production/dungeon-balance"))
		hm_dump_grid("dungeon",200,200,town+5,2,FALSE, balance = TRUE)
		log_world("SURVEY complete dungeon balance [SSmapping.current_map.map_name]")
		return
	hm_dump_grid("city",hamlet ? 128 : 255,hamlet ? 192 : 430,town,5,TRUE)
	hm_dump_grid("dungeon",200,200,town+5,2,TRUE)
	if(hamlet)
		hm_check_blockades()
		hm_dump_grid("forest",128,128,town+7,3,TRUE)
		hm_dump_grid("dream",29,27,town+10,1,TRUE)
		// Optional bounds for packed maps. Offsets come from the loader log,
		// not from the order of other_z entries. Keep exported coordinates local.
		if(fexists("tmp/production/packed.json"))
			var/list/maps = json_decode(file2text("tmp/production/packed.json"))
			for(var/id in maps)
				if(!(id in list("banditmountain", "vl_manor", "lichlair", "wretchfort", "centcom")))
					CRASH("Unknown survey region [id]")
				var/list/box = maps[id]
				if(length(box) != 6 || !locate(box[1]+1,box[2]+1,box[3]) || !locate(box[1]+box[4],box[2]+box[5],box[3]+box[6]-1))
					CRASH("Invalid bounds for [id]")
				hm_dump_grid(id,box[4],box[5],box[3],box[6],TRUE,box[1],box[2])
	log_world("SURVEY complete")

// Exercise the same registry and selection path used by trade blockades.
// Do not claim a landmark or create a real contract in the inspection world.
/proc/hm_check_blockades()
	for(var/region in list(THREAT_REGION_AZURE_GROVE, THREAT_REGION_MOUNT_DECAP))
		if(!SSquestpool.has_landmark_for_region(QUEST_BLOCKADE_DEFENSE, region))
			CRASH("Missing blockade region [region]")
		var/dedicated = 0
		var/candidates = 0
		for(var/obj/effect/landmark/quest_spawner/site as anything in SSquestpool.landmarks_by_type[QUEST_BLOCKADE_DEFENSE])
			if(site.region != region)
				continue
			candidates++
			if(istype(site, /obj/effect/landmark/quest_spawner/defense))
				dedicated++
				var/turf/landing = site.get_safe_spawn_turf()
				if(!istype(landing, /turf/open/floor) || landing.density || get_area(landing) != get_area(site))
					CRASH("Blocked defense landmark in [region]")
		var/obj/effect/landmark/quest_spawner/chosen = find_quest_landmark(QUEST_BLOCKADE_DEFENSE, region)
		if(!dedicated || !chosen || chosen.region != region)
			CRASH("No available defense landmark in [region]")
		log_world("BLOCKADE [region] candidates=[candidates] dedicated=[dedicated] selected=[chosen.x],[chosen.y],[chosen.z]")
