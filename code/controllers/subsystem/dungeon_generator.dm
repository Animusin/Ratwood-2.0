SUBSYSTEM_DEF(dungeon_generator)
	name = "Matthios Creation"
	wait = 1 SECONDS

	runlevels = RUNLEVEL_GAME | RUNLEVEL_INIT | RUNLEVEL_LOBBY

	var/list/parent_types = list()
	var/list/created_types = list()
	var/list/markers = list()
	var/list/placed_types = list()
	/// Compact caches already placed on each side of Hamlet's divider.
	var/list/hamlet_rooms = list("hamlet" = list(), "forest" = list())

	/// Fixed anchors are needed before dungeon_exit.Initialize registers them.
	var/list/hamlet_ladders = list()

	// How many entries must be created
	var/required_entries = 2

	var/created_since = 0
	var/unlinked_dungeon_length = 0

/datum/controller/subsystem/dungeon_generator/Initialize()
	unlinked_dungeon_length = length(GLOB.unlinked_dungeon_entries)
	if(istype(SSmapping.map_adjustment, /datum/map_adjustment/template/rockhill/roguehamlet))
		for(var/obj/structure/dungeon_exit/ladder in world)
			if(ladder.dungeon_id == "hamlet" || ladder.dungeon_id == "forest")
				hamlet_ladders[ladder.dungeon_id] = ladder
	// Reserve the marked connections before a wider neighbour can occupy their space.
	for(var/obj/effect/dungeon_directional_helper/helper as anything in markers.Copy())
		if(!helper.opening_group)
			continue
		find_soulmate(helper.dir, get_turf(helper), helper)
		markers -= helper
	while(length(markers))
		for(var/obj/effect/dungeon_directional_helper/helper as anything in markers)
			if(!get_turf(helper))
				continue
			find_soulmate(helper.dir, get_turf(helper), helper)
			markers -= helper
	return SS_INIT_SUCCESS

/datum/controller/subsystem/dungeon_generator/fire(resumed)
	var/current_run = 0
	if(length(markers))
		for(var/obj/effect/dungeon_directional_helper/helper as anything in markers)
			if(current_run >= 4)
				return
			if(!get_turf(helper))
				continue
			find_soulmate(helper.dir, get_turf(helper), helper)
			markers -= helper
			if(TICK_CHECK_LOW)
				return
			current_run++

/datum/controller/subsystem/dungeon_generator/proc/find_soulmate(direction, turf/creator, obj/effect/dungeon_directional_helper/looking_for_love)
	creator = get_step(creator, direction)
	if(!creator)
		return
	if(creator.type != /turf/closed/dungeon_void)
		return
	switch(direction)
		if(NORTH)
			direction = SOUTH
		if(SOUTH)
			direction = NORTH
		if(EAST)
			direction = WEST
		if(WEST)
			direction = EAST

	if(!length(parent_types))
		for(var/datum/map_template/dungeon/path as anything in subtypesof(/datum/map_template/dungeon))
			if(!is_abstract(path))
				continue
			if(!initial(path.type_weight))
				continue
			parent_types += path
			parent_types[path] = initial(path.type_weight)

	if(!length(created_types))
		for(var/path in subtypesof(/datum/map_template/dungeon))
			if(is_abstract(path))
				continue
			// Both Hamlet entries have dedicated return ladders. Another entry
			// template would leave a visible ladder with no surface destination.
			if(istype(SSmapping.map_adjustment, /datum/map_adjustment/template/rockhill/roguehamlet))
				if(ispath(path, /datum/map_template/dungeon/entry))
					continue
			else if(ispath(path, /datum/map_template/dungeon/room/hamlet))
				continue
			var/datum/map_template/dungeon/template = new path
			created_types += template
			created_types[template] = template.rarity

	if(looking_for_love.opening_group && try_pickedtype_first(looking_for_love.opening_group, direction, creator))
		if(looking_for_love.opening_group == /datum/map_template/dungeon/room/hamlet && istype(SSmapping.map_adjustment, /datum/map_adjustment/template/rockhill/roguehamlet))
			if(!extend_hamlet_approach(creator))
				stack_trace("Incomplete Hamlet dungeon approach at [creator.x],[creator.y]")
		return
	var/picked_type = pickweight(parent_types)
	var/picking = TRUE
	var/not_enough_entries = required_entries < placed_types[/datum/map_template/dungeon/entry]
	if(unlinked_dungeon_length > 0)
		if(created_since > 70) // Used to be 30, but increases average distance of dungeon exits to create buffer room
			if(not_enough_entries || prob(10 + created_since))
				picked_type = /datum/map_template/dungeon/entry

	if(!try_pickedtype_first(picked_type, direction, creator))
		var/list/true_list = room_candidates(creator)
		while(picking)
			if(!GET_TURF_ABOVE(creator))
				message_admins("[ADMIN_JMP(creator)] A dungeon piece was set to spawn on a top level z. This is not intended, their is a bad template.")
				return
			if(!length(true_list))
				return
			var/datum/map_template/dungeon/template = pickweight(true_list)
			true_list -= template
			if(is_abstract(template))
				continue
			if(is_type_in_list(template, list(subtypesof(picked_type) + subtypesof(/datum/map_template/dungeon/entry))))
				continue
			var/turf/true_spawn
			switch(direction)
				if(WEST)
					if(!template.west_offset)
						continue
					if(creator.y - template.west_offset < 0)
						continue
					var/turf/turf = locate(creator.x, creator.y - template.west_offset, creator.z)
					if(turf?.type != /turf/closed/dungeon_void)
						continue
					var/turf/turf2 = locate(creator.x + template.width, creator.y - template.east_offset, creator.z)
					if(turf2?.type != /turf/closed/dungeon_void)
						continue
					true_spawn = get_offset_target_turf(creator, 0, -(template.west_offset))
					if(true_spawn.x + template.width > world.maxx)
						continue
					if(true_spawn.y + template.height > world.maxy)
						continue
					var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width, true_spawn.y + template.height, true_spawn.z))
					var/fail = FALSE
					for(var/turf/list_turf in turfs)
						if(list_turf.type != /turf/closed/dungeon_void)
							fail = TRUE
							break
					if(fail)
						continue
					if(!template.load(true_spawn))
						continue

				if(NORTH)
					if(!template.north_offset)
						continue
					if(creator.x - template.north_offset < 0)
						continue
					if(creator.y - template.height < 0)
						continue
					var/turf/turf = locate(creator.x - template.north_offset - 1, creator.y + template.height, creator.z)
					if(turf?.type != /turf/closed/dungeon_void)
						continue
					var/turf/turf2 = locate(creator.x -(template.north_offset - 1) + template.width, creator.y + template.height, creator.z)
					if(turf2?.type != /turf/closed/dungeon_void)
						continue
					true_spawn = get_offset_target_turf(creator, -(template.north_offset), -(template.height-1))
					if(true_spawn.x + template.width > world.maxx)
						continue
					if(true_spawn.y + template.height > world.maxy)
						continue
					var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width, true_spawn.y + template.height-1, true_spawn.z))
					var/fail = FALSE
					for(var/turf/list_turf in turfs)
						if(list_turf.type != /turf/closed/dungeon_void)
							fail = TRUE
							break
					if(fail)
						continue
					if(!template.load(true_spawn))
						continue

				if(SOUTH)
					if(!template.south_offset)
						continue
					if(creator.y - template.south_offset < 0)
						continue
					var/turf/turf = locate(creator.x, creator.y + template.height, creator.z)
					if(turf?.type != /turf/closed/dungeon_void)
						continue
					var/turf/turf2 = locate(creator.x + template.width - template.south_offset, creator.y + template.height, creator.z)
					if(turf2?.type != /turf/closed/dungeon_void)
						continue
					true_spawn = get_offset_target_turf(creator, -template.south_offset, 0)
					if(true_spawn.x + template.width > world.maxx)
						continue
					if(true_spawn.y + template.height > world.maxy)
						continue
					var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width, true_spawn.y + template.height, true_spawn.z))
					var/fail = FALSE
					for(var/turf/list_turf in turfs)
						if(list_turf.type != /turf/closed/dungeon_void)
							fail = TRUE
							break
					if(fail)
						continue
					if(!template.load(true_spawn))
						continue

				if(EAST)
					if(!template.east_offset)
						continue
					if(creator.y - template.east_offset < 0)
						continue
					if(creator.x - template.width < 0)
						continue
					var/turf/turf = locate(creator.x - (template.width-1), creator.y - template.east_offset, creator.z)
					if(turf?.type != /turf/closed/dungeon_void)
						continue
					var/turf/turf2 = locate(creator.x, creator.y - template.east_offset, creator.z)
					if(turf2?.type != /turf/closed/dungeon_void)
						continue
					true_spawn = get_offset_target_turf(creator, -(template.width-1), -template.east_offset)
					if(true_spawn.x + template.width > world.maxx)
						continue
					if(true_spawn.y + template.height > world.maxy)
						continue
					var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width-1, true_spawn.y + template.height, true_spawn.z))
					var/fail = FALSE
					for(var/turf/list_turf in turfs)
						if(list_turf.type != /turf/closed/dungeon_void)
							fail = TRUE
							break
					if(fail)
						continue
					if(!template.load(true_spawn))
						continue

			picking = FALSE
			record_placement(template, creator)

/datum/controller/subsystem/dungeon_generator/proc/record_placement(datum/map_template/dungeon/template, turf/creator)
	placed_types |= template.type
	placed_types[template.type]++
	created_since++
	if(istype(template, /datum/map_template/dungeon/room/hamlet))
		var/list/branch = hamlet_rooms[creator.x > 130 ? "forest" : "hamlet"]
		branch |= template.type

// A fresh list for each search. Never mutate the shared template weights.
// Hamlet's two branches grow from named exits on either side of the divider
// at x=130. Keep crowded rooms and corridors beyond the first intersections.
/datum/controller/subsystem/dungeon_generator/proc/room_candidates(turf/creator, opening = FALSE)
	var/list/choices = created_types.Copy()
	if(!istype(SSmapping.map_adjustment, /datum/map_adjustment/template/rockhill/roguehamlet))
		return choices
	var/forest = creator.x > 130
	var/branch = forest ? "forest" : "hamlet"
	var/obj/structure/dungeon_exit/ladder = hamlet_ladders[branch]
	var/near_entrance = !ladder || max(abs(creator.x - ladder.x), abs(creator.y - ladder.y)) <= 24

	var/static/list/woodland = list(
		/datum/map_template/dungeon/room/hamlet/spinners,
		/datum/map_template/dungeon/room/hamlet/spring,
		/datum/map_template/dungeon/room/cavecamp,
		/datum/map_template/dungeon/room/campnotherthing,
		/datum/map_template/dungeon/room/dwelfhome,
		/datum/map_template/dungeon/room/goblincamp,
		/datum/map_template/dungeon/room/fightingpit,
	)
	var/static/list/town = list(
		/datum/map_template/dungeon/room/hamlet/ossuary,
		/datum/map_template/dungeon/room/hamlet/archive,
		/datum/map_template/dungeon/room/small_lab,
		/datum/map_template/dungeon/room/sewer,
		/datum/map_template/dungeon/room/sewers,
		/datum/map_template/dungeon/room/ForgottenInn,
		/datum/map_template/dungeon/room/skeletonroom,
		/datum/map_template/dungeon/room/SmithRest,
	)
	// Smaller templates with four or more mapped mobs. The footprint
	// check alone missed encounters such as the long hall and sewers.
	var/static/list/crowded = list(
		/datum/map_template/dungeon/hallway/Malphpiece3,
		/datum/map_template/dungeon/hallway/Malphpiece9,
		/datum/map_template/dungeon/hallway/MowPiece2,
		/datum/map_template/dungeon/hallway/longhall,
		/datum/map_template/dungeon/hallway/wild_dungeon_large,
		/datum/map_template/dungeon/room/sewer,
		/datum/map_template/dungeon/room/skeletonroom,
		/datum/map_template/dungeon/room/graveend,
		/datum/map_template/dungeon/room/fightpit,
		/datum/map_template/dungeon/room/sewers,
		/datum/map_template/dungeon/room/campnotherthing,
		/datum/map_template/dungeon/room/drugden,
		/datum/map_template/dungeon/room/dwelfhome,
		/datum/map_template/dungeon/room/Malphpiece4,
		/datum/map_template/dungeon/room/ForgottenInn,
		/datum/map_template/dungeon/room/fightingpit,
		/datum/map_template/dungeon/room/Allbutwesthall,
		/datum/map_template/dungeon/room/lava_medium,
		/datum/map_template/dungeon/room/lava_large,
	)
	var/list/theme = forest ? woodland : town
	var/list/visited = hamlet_rooms[branch]
	for(var/datum/map_template/dungeon/piece as anything in created_types)
		if(near_entrance && (piece.width * piece.height >= 900 || (piece.type in crowded)))
			choices -= piece
			continue
		if(!istype(piece, /datum/map_template/dungeon/room))
			continue
		// Each landing has two local variants. Beyond it the cistern is
		// shared, but no branch gets two copies of the same cache.
		if(istype(piece, /datum/map_template/dungeon/room/hamlet))
			var/shared = !opening && piece.type == /datum/map_template/dungeon/room/hamlet/cistern
			if((near_entrance && !opening) || (piece.type in visited) || (!shared && !(piece.type in theme)))
				choices -= piece
				continue
		var/weight = choices[piece]
		if(piece.type in theme)
			weight *= near_entrance ? 4 : 2
		var/copies = placed_types[piece.type]
		if(copies)
			weight = max(1, round(weight / (1 + 3 * copies)))
		choices[piece] = weight
	return choices

// The first cache's north port is ten rows beyond the reserved socket.
// Place a fork and the other local cache before any side passage can
// occupy the site. Leave the six side ports for normal random growth.
/datum/controller/subsystem/dungeon_generator/proc/extend_hamlet_approach(turf/first)
	var/room = first.x > 130 ? "causeway" : "carillon"
	// Scope devices on both levels of the fork like the surrounding rooms.
	var/datum/map_template/dungeon/fork = new("_maps/dungeon_generator/room/hamlet_[room].dmm", room, TRUE)
	var/turf/join = locate(first.x, first.y+9, first.z)
	var/turf/start = locate(first.x-6, first.y+10, first.z)
	var/turf/end = locate(first.x+6, first.y+32, first.z+1)
	var/obj/effect/dungeon_directional_helper/north/entry = locate() in join
	if(!entry || !end || fork.width != 13 || fork.height != 13)
		return FALSE
	for(var/turf/tile as anything in block(start, end))
		if(tile.type != /turf/closed/dungeon_void)
			return FALSE
	if(!fork.load(start))
		return FALSE
	markers -= entry
	var/turf/edge = locate(first.x, first.y+22, first.z)
	var/obj/effect/dungeon_directional_helper/north/exit_port = locate() in edge
	if(!exit_port || !try_pickedtype_first(/datum/map_template/dungeon/room/hamlet, SOUTH, get_step(edge,NORTH)))
		return FALSE
	markers -= exit_port
	return TRUE

/datum/controller/subsystem/dungeon_generator/proc/try_pickedtype_first(picked_type, direction, turf/creator)
	var/picking = TRUE

	var/list/true_list = room_candidates(creator, picked_type == /datum/map_template/dungeon/room/hamlet)
	while(picking)
		if(!length(true_list))
			return FALSE
		var/datum/map_template/dungeon/template = pickweight(true_list)
		true_list -= template
		if(is_abstract(template))
			continue
		if(!is_type_in_list(template, subtypesof(picked_type)))
			continue
		var/turf/true_spawn
		switch(direction)
			if(WEST)
				if(!template.west_offset)
					continue
				if(creator.y - template.west_offset < 0)
					continue
				var/turf/turf = locate(creator.x, creator.y - template.west_offset, creator.z)
				if(turf?.type != /turf/closed/dungeon_void)
					continue
				var/turf/turf2 = locate(creator.x + template.width, creator.y - template.east_offset, creator.z)
				if(turf2?.type != /turf/closed/dungeon_void)
					continue
				true_spawn = get_offset_target_turf(creator, 0, -(template.west_offset))
				if(true_spawn.x + template.width > world.maxx)
					continue
				if(true_spawn.y + template.height > world.maxy)
					continue
				var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width, true_spawn.y + template.height, true_spawn.z))
				var/fail = FALSE
				for(var/turf/list_turf in turfs)
					if(list_turf.type != /turf/closed/dungeon_void)
						fail = TRUE
						break
				if(fail)
					continue
				if(!template.load(true_spawn))
					continue

			if(NORTH)
				if(!template.north_offset)
					continue
				if(creator.x - template.north_offset < 0)
					continue
				if(creator.y - template.height < 0)
					continue
				var/turf/turf = locate(creator.x - template.north_offset - 1, creator.y + template.height, creator.z)
				if(turf?.type != /turf/closed/dungeon_void)
					continue
				var/turf/turf2 = locate(creator.x -(template.north_offset - 1) + template.width, creator.y + template.height, creator.z)
				if(turf2?.type != /turf/closed/dungeon_void)
					continue
				true_spawn = get_offset_target_turf(creator, -(template.north_offset), -(template.height-1))
				if(true_spawn.x + template.width > world.maxx)
					continue
				if(true_spawn.y + template.height > world.maxy)
					continue
				var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width, true_spawn.y + template.height-1, true_spawn.z))
				var/fail = FALSE
				for(var/turf/list_turf in turfs)
					if(list_turf.type != /turf/closed/dungeon_void)
						fail = TRUE
						break
				if(fail)
					continue
				if(!template.load(true_spawn))
					continue

			if(SOUTH)
				if(!template.south_offset)
					continue
				if(creator.y - template.south_offset < 0)
					continue
				var/turf/turf = locate(creator.x, creator.y + template.height, creator.z)
				if(turf?.type != /turf/closed/dungeon_void)
					continue
				var/turf/turf2 = locate(creator.x + template.width - template.south_offset, creator.y + template.height, creator.z)
				if(turf2?.type != /turf/closed/dungeon_void)
					continue
				true_spawn = get_offset_target_turf(creator, -template.south_offset, 0)
				if(true_spawn.x + template.width > world.maxx)
					continue
				if(true_spawn.y + template.height > world.maxy)
					continue
				var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width, true_spawn.y + template.height, true_spawn.z))
				var/fail = FALSE
				for(var/turf/list_turf in turfs)
					if(list_turf.type != /turf/closed/dungeon_void)
						fail = TRUE
						break
				if(fail)
					continue
				if(!template.load(true_spawn))
					continue

			if(EAST)
				if(!template.east_offset)
					continue
				if(creator.y - template.east_offset < 0)
					continue
				if(creator.x - template.width < 0)
					continue
				var/turf/turf = locate(creator.x - (template.width-1), creator.y - template.east_offset, creator.z)
				if(turf?.type != /turf/closed/dungeon_void)
					continue
				var/turf/turf2 = locate(creator.x, creator.y - template.east_offset, creator.z)
				if(turf2?.type != /turf/closed/dungeon_void)
					continue
				true_spawn = get_offset_target_turf(creator, -(template.width-1), -template.east_offset)
				if(true_spawn.x + template.width > world.maxx)
					continue
				if(true_spawn.y + template.height > world.maxy)
					continue
				var/list/turfs = block(true_spawn, locate(true_spawn.x + template.width-1, true_spawn.y + template.height, true_spawn.z))
				var/fail = FALSE
				for(var/turf/list_turf in turfs)
					if(list_turf.type != /turf/closed/dungeon_void)
						fail = TRUE
						break
				if(fail)
					continue
				if(!template.load(true_spawn))
					continue

		picking = FALSE
		record_placement(template, creator)
	if(picked_type == /datum/map_template/dungeon/entry)
		created_since = 0
		unlinked_dungeon_length--
	return TRUE
