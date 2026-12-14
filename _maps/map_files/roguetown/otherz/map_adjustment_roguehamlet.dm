/*
	Use Rockhill's roster as a base for the smaller settlement.
*/

/datum/map_adjustment/template/rockhill/roguehamlet
	map_file_name = "roguehamlet.dmm"
	realm_name = "Rogue Hamlet"
	dungeon_config = "_maps/map_files/otherz/hamlet_dungeon.json"
	threat_regions = list(
		THREAT_REGION_AZURE_GROVE,
		THREAT_REGION_MOUNT_DECAP,
	)
	// Rockhill is a foreign county here. Keep its ordinary trade identity.
	trade_region_swaps = null
	// Only the pass accepts both town postings. Mount reavers can take the caravan.
	towner_quest_regions = list(
		QUEST_TOWNER_SMITH_CARAVAN = list(THREAT_REGION_MOUNT_DECAP),
		QUEST_TOWNER_MINER_OREVEIN = list(THREAT_REGION_MOUNT_DECAP),
	)
	// The lowland roads converge in the grove. The highland routes cross the pass.
	blockade_route_map = list(
		TRADE_REGION_KINGSFIELD = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_ROSAWOOD = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_BLACKHOLT = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_HEARTFELT = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_ROCKHILL = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_SALTWICK = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_BLEAKCOAST = THREAT_REGION_AZURE_GROVE,
		TRADE_REGION_NORTHFORT = THREAT_REGION_MOUNT_DECAP,
		TRADE_REGION_HAGENWALD = THREAT_REGION_MOUNT_DECAP,
		TRADE_REGION_DAFTSMARCH = THREAT_REGION_MOUNT_DECAP,
	)

/datum/map_adjustment/template/rockhill/roguehamlet/job_change()
	// The barony and its estate are exclusive to Rockhill.
	blacklist |= list(
		/datum/job/roguetown/baron,
		/datum/job/roguetown/baron_retainer,
		/datum/job/roguetown/slaver,
		/datum/job/roguetown/rockhillslave,
	)
	. = ..()

	// Keep roundstart populations within the number of distinct physical starts.
	// Otherwise SSjob reuses an occupied landmark and stacks players on one tile.
	change_job_position(/datum/job/roguetown/monk, 1)
	change_job_position(/datum/job/roguetown/nightmaiden, 2)
	change_job_position(/datum/job/roguetown/councillor, 2)
	change_job_position(/datum/job/roguetown/druid, 2)
	change_job_position(/datum/job/roguetown/wapprentice, 1)
	change_job_position(/datum/job/roguetown/orthodoxist, 2)
	change_job_position(/datum/job/roguetown/prisonerr, 2)
	change_job_position(/datum/job/roguetown/servant, 4)
	change_job_position(/datum/job/roguetown/farmer, 4)
	change_job_position(/datum/job/roguetown/squire, 2)
	change_job_position(/datum/job/roguetown/knavewench, 2)
	change_job_position(/datum/job/roguetown/templar, 1)
	change_job_position(/datum/job/roguetown/villager, 5)
	change_job_position(/datum/job/roguetown/orphan, 4)
	return .

/datum/map_adjustment/template/rockhill/roguehamlet/quest_route_hint(turf/origin, turf/target)
	var/first = SSmapping.station_start
	var/last = first + length(SSmapping.current_map.traits) - 1
	var/from_town = origin.z >= first && origin.z <= last
	var/to_town = target.z >= first && target.z <= last
	if(from_town == to_town)
		return null

	// The forest can share levels with another map. Locate its 128x128 footprint
	// relative to the west road's landing at (128,43,2), even on packed stacks.
	var/turf/other = from_town ? target : origin
	for(var/obj/structure/fluff/traveltile/road as anything in GLOB.traveltiles)
		if(road.aportalid != "grove_west")
			continue
		if(abs(other.z - road.z) > 1 || other.x > road.x || other.x <= road.x - 128 || other.y < road.y - 42 || other.y > road.y + 85)
			return null
		if(from_town)
			return "beyond the western road. Take the path to the Grove crossroads"
		return "back in the Hamlet lands. Take the western road from the east edge of the Grove"
	return null

// Keep the sheltered clearing free from the surrounding forest's random ambushes.
/area/rogue/outdoors/woods/hamlet_camp
	name = "Woodland camp"
	ambush_times = null
	ambush_mobs = null

/area/rogue/outdoors/town/roguehamlet
	name = "Market streets"
	first_time_text = "ROGUE HAMLET"
	deathsight_message = "the market streets of Rogue Hamlet"

/area/rogue/indoors/town/manor/roguehamlet
	first_time_text = "HAMLET KEEP"

// SSjob picks an override at random for both roundstart and latejoin.
// The dream is shared by adventurers and refugees, so check the whole room.
/obj/effect/landmark/start/adventurerlate/hamlet/JoinPlayerHere(mob/M, buckle)
	if(locate(/mob/living) in loc)
		for(var/obj/effect/landmark/start/adventurerlate/hamlet/other in shuffle(GLOB.jobspawn_overrides["Adventurer"]))
			if(locate(/mob/living) in other.loc)
				continue
			M.forceMove(get_turf(other))
			M.dir = other.dir
			return
	return ..()
