// Isolated fresh world only. One queue of 50 buyers, no deposits or restocks
// between checkpoints. Each buyer pays the live quote with test coins.
SUBSYSTEM_DEF(hamlet_market_test)
	name = "Hamlet market demand"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

	var/obj/structure/roguemachine/stockpile/depot
	var/datum/roguestock/stockpile/grain/wheat
	var/datum/roguestock/stockpile/oat/oats
	var/datum/roguestock/stockpile/rice/rice
	var/local_grain = 0
	var/imports = 0
	var/substitutes = 0
	var/paid = 0
	var/empty_checks = 0
	var/stage

/datum/controller/subsystem/hamlet_market_test/Initialize()
	if(length(GLOB.clients) || living_player_count() || !(SSmapping.current_map.map_name in list("Rockhill","Rogue Hamlet")))
		CRASH("Expected an empty Hamlet or Rockhill test world")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_test)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_market_test/proc/buy(mob/living/carbon/human/consistent/buyer, i)
	stage = "approach"
	var/turf/counter = get_step(depot,WEST)
	buyer.Move(counter,NORTH)
	if(buyer.loc != counter || !buyer.Adjacent(depot) || depot.withdraw_tab.budget)
		return FALSE
	stage = "quote"
	var/datum/roguestock/R = wheat
	var/list/quote
	var/datum/economic_region/region
	var/prior_supply
	var/price
	if(!wheat.stockpile_amount)
		quote = depot.withdraw_tab.get_direct_import_quote(wheat)
		if(quote && SStreasury.discretionary_fund.balance >= quote["unit_cost"])
			region = quote["region"]
			prior_supply = region.produces_today[wheat.trade_good_id]
			price = quote["price"]
		else
			R = oats.stockpile_amount ? oats : rice
	if(!region)
		if(!R.stockpile_amount)
			return FALSE
		R.refresh_auto_price()
		price = R.withdraw_price
	var/before = R.stockpile_amount
	if(price <= 0)
		return FALSE
	stage = "payment"
	var/obj/item/roguecoin/copper/coins = new(buyer.loc,price)
	coins.attack_hand(buyer)
	if(coins.loc != buyer || coins.get_real_price() != price)
		return FALSE
	depot.attackby(coins,buyer)
	if(!QDELETED(coins) || depot.withdraw_tab.budget != price)
		return FALSE
	var/datum/tgui/ui = new(buyer,depot,"Stockpile")
	usr = buyer
	if(!wheat.stockpile_amount)
		// A stale local purchase after sellout must leave all coins available.
		stage = "empty"
		depot.ui_act("withdraw",list("ref"=REF(wheat)),ui,ui.state)
		if(wheat.stockpile_amount || depot.withdraw_tab.budget != price || buyer.get_active_held_item())
			return FALSE
		empty_checks++
	stage = "collect"
	depot.ui_act(region ? "direct_import" : "withdraw",list("ref"=REF(R)),ui,ui.state)
	qdel(ui)
	var/obj/item/product = buyer.get_active_held_item()
	if(!istype(product,R.item_type) || product.loc != buyer || depot.withdraw_tab.budget)
		return FALSE
	stage = "account"
	if(region)
		if(region.produces_today[wheat.trade_good_id] != prior_supply-1 || wheat.stockpile_amount)
			return FALSE
		imports++
	else
		if(!product.stockpile_withdrawn || R.stockpile_amount != before-1)
			return FALSE
		if(R == wheat)
			local_grain++
		else
			substitutes++
	paid += price
	log_world("MARKET buyer=[i] good=[R.name] import=[!!region] price=[price] before=[before] after=[R.stockpile_amount]")
	stage = "leave"
	var/turf/start = get_step(counter,SOUTH)
	buyer.Move(start,SOUTH)
	return buyer.loc == start && product.loc == buyer

/datum/controller/subsystem/hamlet_market_test/proc/run_test()
	var/rockhill = SSmapping.current_map.map_name == "Rockhill"
	depot = locate() in (rockhill ? locate(180,336,SSmapping.station_start+2) : locate(56,92,SSmapping.station_start+1))
	wheat = locate() in SStreasury.stockpile_datums
	oats = locate() in SStreasury.stockpile_datums
	rice = locate() in SStreasury.stockpile_datums
	if(!depot || !wheat || !oats || !rice)
		CRASH("Missing food stocks or depot")
	log_world("MARKET start map=[SSmapping.current_map.map_name] grain=[wheat.stockpile_amount] oats=[oats.stockpile_amount] rice=[rice.stockpile_amount]")
	var/turf/start = get_step(get_step(depot,WEST),SOUTH)
	for(var/i in 1 to 50)
		var/mob/living/carbon/human/consistent/buyer = new(start)
		buyer.mind_initialize()
		buyer.cmode = FALSE
		buyer.used_hand = 1
		buyer.job = "Towner"
		buyer.mind.assigned_role = buyer.job
		var/success = buy(buyer,i)
		qdel(buyer)
		if(!success)
			log_world("MARKET failed buyer=[i] stage=[stage] budget=[depot.withdraw_tab.budget]")
			return
		if(i in list(25,40,45,50))
			log_world("MARKET served=[i] local=[local_grain] imports=[imports] substitutes=[substitutes] total=[paid] empty=[empty_checks] grain=[wheat.stockpile_amount] oats=[oats.stockpile_amount] rice=[rice.stockpile_amount]")
		CHECK_TICK
	log_world("MARKET complete served=50 balance=[depot.withdraw_tab.budget]")
