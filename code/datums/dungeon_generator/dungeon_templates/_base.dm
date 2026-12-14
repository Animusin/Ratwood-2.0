/datum/map_template/dungeon
	///the pickweight of this dungeon type
	var/rarity = 100
	///our type_pick weight
	var/type_weight = 1

	///basically if these are set we assume it exists
	///I will close any pr that attempts to add the spawners outside the middle
	///this is to be assumed how many to the left
	var/north_offset
	///this is to be assumed how many to the left
	var/south_offset
	///this is to be assumed how many down
	var/east_offset
	///this is to be assumed how many down
	var/west_offset


// The same room can be picked repeatedly, including in the other Hamlet
// branch. Scope its circuits to the placed copy, including the upper floor.
/datum/map_template/dungeon/load(turf/T, centered = FALSE)
	. = ..()
	if(!. || !istype(SSmapping.map_adjustment, /datum/map_adjustment/template/rockhill/roguehamlet))
		return .
	var/list/bounds = .
	var/turf/first = locate(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ])
	var/turf/last = locate(bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ])
	var/list/devices = list()
	for(var/turf/tile as anything in block(first, last))
		// During world generation the helper can still be waiting for
		// Initialize. Its controller will inherit this ID when it spawns.
		for(var/obj/effect/mapping_helpers/secret_door_creator/helper in tile)
			if(helper.redstone_id)
				helper.redstone_id = "hamlet_[first.x]_[first.y]_[first.z]_[helper.redstone_id]"
		for(var/obj/structure/device in tile)
			if(device.redstone_id)
				devices += device
				device.redstone_id = "hamlet_[first.x]_[first.y]_[first.z]_[device.redstone_id]"
	// LateInitialize may have connected a matching ID outside the room already.
	for(var/obj/structure/device as anything in devices)
		for(var/obj/structure/other as anything in device.redstone_attached.Copy())
			if(!(other in devices))
				other.redstone_attached -= device
				device.redstone_attached -= other
