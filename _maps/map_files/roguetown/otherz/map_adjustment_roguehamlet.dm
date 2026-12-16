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
	if(!CONFIG_GET(flag/hamlet_static_slots))
		configure_town_slots()
	return .

// Exact jobs only. Leave overflow, arrivals, special roles and their subclasses alone.
// Each list holds the population needed for slots 2, 3 and 4 (when applicable).
/datum/map_adjustment/template/rockhill/roguehamlet/proc/configure_town_slots()
	var/list/steps = list(
		/datum/job/roguetown/farmer = list(12, 32, 55),
		/datum/job/roguetown/guildsman = list(14, 34, 58),
		/datum/job/roguetown/knavewench = list(20),
		/datum/job/roguetown/apothecary = list(24),
		/datum/job/roguetown/keeper = list(30),
		/datum/job/roguetown/gapprentice = list(32),
		/datum/job/roguetown/nightmaiden = list(36),
		// Keep a second city patrol before adding duplicate court guards.
		// With 40, 45 or 50 players these six jobs offer 9, 10 or 12 seats.
		/datum/job/roguetown/guardsman = list(16, 48, 60),
		/datum/job/roguetown/manorguard = list(30, 55, 64),
		/datum/job/roguetown/warden = list(40, 58, 68),
		/datum/job/roguetown/vanguard = list(46, 62, 72),
		/datum/job/roguetown/squire = list(44),
		/datum/job/roguetown/knight = list(52),
		/datum/job/roguetown/servant = list(18, 38, 62),
		/datum/job/roguetown/churchling = list(22),
		/datum/job/roguetown/orthodoxist = list(44),
		/datum/job/roguetown/druid = list(38),
		/datum/job/roguetown/councillor = list(42),
		/datum/job/roguetown/orphan = list(24, 44, 66),
	)
	for(var/job_type in steps)
		var/datum/job/job = SSjob.GetJobType(job_type)
		if(job && !job.antag_job && !job.bypass_latejoin_position_limit && job.title != CONFIG_GET(string/overflow_job))
			job.slot_population_thresholds = steps[job_type]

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

// In the forest, a cultist can request a rank without a skill datum.
// No skill grants no rank. Leave every real skill and other maps to the parent.
/mob/living/carbon/human/species/skeleton/npc/cultist/get_skill_level(skill)
	if(isnull(skill) && SSmapping.current_map?.map_name == "Rogue Hamlet")
		var/area/room = get_area(src)
		if(istype(room, /area/rogue/under/dungeon/wizarddungeon) || istype(room, /area/rogue/under/dungeon/sunkenchurch))
			return SKILL_LEVEL_NONE
	return ..()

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

// Keep the parent area's music, lighting, flags and identity at each threshold.
// Shadowstep tests the areas along its path. Blink checks doors and the landing.
// Use the existing teleport rule only at the keep and gatehouse chokepoints.
/area/rogue/indoors/hamlet_ward
	noteleport = TRUE

/area/rogue/indoors/shelter/town/roofs/hamlet_ward
	noteleport = TRUE

/area/rogue/indoors/town/cell/hamlet_ward
	noteleport = TRUE

/area/rogue/indoors/town/entrance/hamlet_ward
	noteleport = TRUE

/area/rogue/indoors/town/manor/roguehamlet/hamlet_ward
	noteleport = TRUE

/area/rogue/indoors/town/vault/hamlet_ward
	noteleport = TRUE

/area/rogue/outdoors/exposed/manorgarri/hamlet_ward
	noteleport = TRUE

/area/rogue/outdoors/hamlet_ward
	noteleport = TRUE

/area/rogue/outdoors/town/roguehamlet/hamlet_ward
	noteleport = TRUE

/area/rogue/outdoors/town/roofs/hamlet_ward
	noteleport = TRUE

/area/rogue/under/town/basement/hamlet_ward
	noteleport = TRUE

/area/rogue/under/town/sewer/hamlet_ward
	noteleport = TRUE
