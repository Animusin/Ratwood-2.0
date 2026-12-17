// Steel armor. Standard cuirass, half-plate and full plate cost 4, 6 and 10
// knight payments at round start. Allow for a 10% variation on imports
// while keeping the local recipe price competitive.

/datum/supply_pack/rogue/armor_steel
	group = "Armor (Steel)"
	crate_name = "merchant guild's crate"
	crate_type = /obj/structure/closet/crate/chest/merchant

// Steel Armor Section. Massive selection here so I am not going to include everything
/datum/supply_pack/rogue/armor_steel/haubergeon_steel
	name = "Haubergeon"
	cost = 80 // 1 Ingot
	contains = list(/obj/item/clothing/suit/roguetown/armor/chainmail)

/datum/supply_pack/rogue/armor_steel/hauberk_steel
	name = "Hauberk"
	cost = 145 // 2 Ingots
	contains = list(/obj/item/clothing/suit/roguetown/armor/chainmail/hauberk)

/datum/supply_pack/rogue/armor_steel/halfplate
	name = "Half-Plate Armor"
	cost = 240
	contains = list(/obj/item/clothing/suit/roguetown/armor/plate)

/datum/supply_pack/rogue/armor_steel/halfplate_fluted
	name = "Half-Plate Armor, Fluted"
	cost = 300
	contains = list(/obj/item/clothing/suit/roguetown/armor/plate/fluted)

/datum/supply_pack/rogue/armor_steel/fullplate
	name = "Full Plate"
	cost = 400
	contains = list(/obj/item/clothing/suit/roguetown/armor/plate/full)

/datum/supply_pack/rogue/armor_steel/fullplate_fluted
	name = "Full Plate, Fluted"
	cost = 480
	contains = list(/obj/item/clothing/suit/roguetown/armor/plate/full/fluted)

/datum/supply_pack/rogue/armor_steel/coatplates
	name = "Coat of Plates"
	cost = 150 // 2 Steel
	contains = list(/obj/item/clothing/suit/roguetown/armor/brigandine/coatplates)

/datum/supply_pack/rogue/armor_steel/cuirass_steel
	name = "Cuirass"
	cost = 160
	contains = list(/obj/item/clothing/suit/roguetown/armor/plate/half)

/datum/supply_pack/rogue/armor_steel/scalemail
	name = "Scalemail"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/suit/roguetown/armor/plate/scale)

/datum/supply_pack/rogue/armor_steel/brigandine
	name = "Brigandine"
	cost = 160
	contains = list(/obj/item/clothing/suit/roguetown/armor/brigandine)

/datum/supply_pack/rogue/armor_steel/brigandine_light
	name = "Brigandine, Light"
	cost = 95 //1 Steel, 1 Leather
	contains = list(/obj/item/clothing/suit/roguetown/armor/brigandine/light)

/datum/supply_pack/rogue/armor_steel/chaincoif_steel
	name = "Chain Coif"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/neck/roguetown/chaincoif)

/datum/supply_pack/rogue/armor_steel/chaincoif_steel_full
	name = "Full Chain Coif"
	cost = 135 // 2 Steel
	contains = list(/obj/item/clothing/neck/roguetown/chaincoif/full)

/datum/supply_pack/rogue/armor_steel/chainmantle
	name = "Chain Mantle"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/neck/roguetown/chaincoif/chainmantle)

/datum/supply_pack/rogue/armor_steel/chaingloves_steel
	name = "Gauntlets, Chain"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/gloves/roguetown/chain)

/datum/supply_pack/rogue/armor_steel/plategloves
	name = "Gauntlets, Plate"
	cost = 90 // 1 Steel
	contains = list(/obj/item/clothing/gloves/roguetown/plate)

/datum/supply_pack/rogue/armor_steel/chausses_brigandine
	name = "Chausses, Brigandine"
	cost = 95 //1 Steel, 2 Leather
	contains = list(/obj/item/clothing/under/roguetown/splintlegs)

/datum/supply_pack/rogue/armor_steel/chainleg_steel
	name = "Chausses, Chain"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/under/roguetown/chainlegs)

/datum/supply_pack/rogue/armor_steel/chainhose_steel
	name = "Hosen, Chain"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/under/roguetown/chainlegs/hose)

/datum/supply_pack/rogue/armor_steel/platelegs
	name = "Chausses, Plate"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/under/roguetown/platelegs)
	
/datum/supply_pack/rogue/armor_steel/chainkilt
	name = "Chain Kilt"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/under/roguetown/chainlegs/kilt)

/datum/supply_pack/rogue/armor_steel/rearbraces
	name = "Bracers, Brigandine"
	cost = 165 // 1 Steel, 1 Leather
	contains = list(/obj/item/clothing/wrists/roguetown/splintarms)

/datum/supply_pack/rogue/armor_steel/jackchains
	name = "Bracers, Jack Chain"
	cost = 80 // 1 steel
	contains = list(/obj/item/clothing/wrists/roguetown/bracers/jackchain)

/datum/supply_pack/rogue/armor_steel/bracers_plate
	name = "Bracers, Plate"
	cost = 90 // 1 Steel
	contains = list(/obj/item/clothing/wrists/roguetown/bracers)

/datum/supply_pack/rogue/armor_steel/bracers_chain
	name = "Bracers, Chainmaille"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/wrists/roguetown/bracers/chain)

/datum/supply_pack/rogue/armor_steel/helmet_nasal
	name = "Helmet, Nasal"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet)

/datum/supply_pack/rogue/armor_steel/helmet_skullcap
	name = "Helmet, Skullcap"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/skullcap/steel)

/datum/supply_pack/rogue/armor_steel/helmet_winged
	name = "Helmet, Winged"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/winged)

/datum/supply_pack/rogue/armor_steel/helmet_kettle
	name = "Helmet, Kettle"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/kettle)

/datum/supply_pack/rogue/armor_steel/helmet_sallet
	name = "Helmet, Sallet"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/sallet)

/datum/supply_pack/rogue/armor_steel/helmet_sallet_visor
	name = "Helmet, Sallet with Visor"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/sallet/visored)

/datum/supply_pack/rogue/armor_steel/helmet_bucket
	name = "Helmet, Bucket"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/bucket)

/datum/supply_pack/rogue/armor_steel/helmet_barbute
	name = "Helmet, Barbute"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/barbute)

/datum/supply_pack/rogue/armor_steel/helmet_barbute_visor
	name = "Helmet, Barbute with Visor"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/barbute/visor)

/datum/supply_pack/rogue/armor_steel/helmet_barbute_great
	name = "Helmet, Barbute, Great"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/barbute/great)

/datum/supply_pack/rogue/armor_steel/helmet_pigface
	name = "Helmet, Pigface"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/bascinet/pigface)

/datum/supply_pack/rogue/armor_steel/helmet_hounskull
	name = "Helmet, Hounskull"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/bascinet/pigface/hounskull)

/datum/supply_pack/rogue/armor_steel/helmet_volfplate
	name = "Helmet, Volfplate"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/volfplate)

/datum/supply_pack/rogue/armor_steel/helmet_bascinet
	name = "Helmet, Bascinet"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/bascinet)

/datum/supply_pack/rogue/armor_steel/helmet_etruscan_bascinet
	name = "Helmet, Etruscan Bascinet"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/bascinet/etruscan)

/datum/supply_pack/rogue/armor_steel/helmet_knight
	name = "Helmet, Knight's"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/knight)

/datum/supply_pack/rogue/armor_steel/helmet_armet
	name = "Helmet, Armet"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/knight/armet)

/datum/supply_pack/rogue/armor_steel/helmet_knight_armetgreatplume
	name = "Helmet, Armet, Greatplumed"
	cost = 150
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/knight/greatplume)

/datum/supply_pack/rogue/armor_steel/helmet_savoyard
	name = "Helmet, Savoyard"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/guard)

/datum/supply_pack/rogue/armor_steel/helmet_barred
	name = "Helmet, Barred"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/sheriff)

/datum/supply_pack/rogue/armor_steel/helmet_beak
	name = "Helmet, Beak"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/beakhelm)

/datum/supply_pack/rogue/armor_steel/elvenbarbute
	name = "Helmet, Elven, Barbute"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/elvenbarbute)

/datum/supply_pack/rogue/armor_steel/elvenbarbutewinged
	name = "Helmet, Elven, Barbute, Winged"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/head/roguetown/helmet/elvenbarbute/winged)

/datum/supply_pack/rogue/armor_steel/helmet_aventailbascinet
	name = "Helmet, Bascinet, Aventailed"
	cost = 145
	contains = list(/obj/item/clothing/head/roguetown/helmet/bascinet/aventail)

/datum/supply_pack/rogue/armor_steel/helmet_heavyaventailbascinet
	name = "Helmet, Visored Bascinet, Aventailed"
	cost = 190
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/aventail)

/datum/supply_pack/rogue/armor_steel/helmet_frogmouth
	name = "Helmet, Froggemund"
	cost = 190
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/frogmouth)

/datum/supply_pack/rogue/armor_steel/helmet_frogmouth
	name = "Helmet, Plumed Froggemund"
	cost = 200//you will pay extra for drip
	contains = list(/obj/item/clothing/head/roguetown/helmet/heavy/frogmouth/greatplume)

/datum/supply_pack/rogue/armor_steel/bevor
	name = "Bevor"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/neck/roguetown/bevor)

/datum/supply_pack/rogue/armor_steel/gorget_steel
	name = "Gorget"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/neck/roguetown/gorget/steel)

/datum/supply_pack/rogue/armor_steel/aventail_steel
	name = "Aventail"
	cost = 145 // 2 Steel
	contains = list(/obj/item/clothing/neck/roguetown/gorget/aventail)

/datum/supply_pack/rogue/armor_steel/boots_steel
	name = "Plated Boots"
	cost = 90 // 1 Steel
	contains = list(/obj/item/clothing/shoes/roguetown/boots/armor)

/datum/supply_pack/rogue/armor_steel/mailleboots_steel
	name = "Maille Boots"
	cost = 80
	contains = list(/obj/item/clothing/shoes/roguetown/boots/maille)

/datum/supply_pack/rogue/armor_steel/mask_steel
	name = "Mask"
	cost = 80 // 1 Steel
	contains = list(/obj/item/clothing/mask/rogue/facemask/steel)

/datum/supply_pack/rogue/armor_steel/steel/belt
	name = "Belt"
	cost = 80 // 1 Steel
	contains = list(/obj/item/storage/belt/rogue/leather/steel)

/datum/supply_pack/rogue/armor_steel/steel/belt/tasset
	name = "Belt, Tasseted"
	cost = 80 // 1 Steel
	contains = list(/obj/item/storage/belt/rogue/leather/steel/tasset)
