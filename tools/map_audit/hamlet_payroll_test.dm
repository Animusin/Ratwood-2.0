// Include only in a disposable local DME. Advances the economy a day.
SUBSYSTEM_DEF(hamlet_payroll_test)
	name = "Hamlet payroll test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_payroll_test/Initialize()
	if(!(SSmapping.current_map.map_name in list("Rogue Hamlet","Rockhill")) || length(GLOB.clients))
		CRASH("Expected an empty Hamlet or Rockhill world")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_payroll_test/proc/run_checks()
	var/obj/structure/roguemachine/steward/desk = SStreasury.steward_machine
	var/obj/structure/roguemachine/vaultbank/bank = SStreasury.find_jawbank_for_fund_id("crown")
	var/datum/fund/crown = SStreasury.discretionary_fund
	if(!desk || !bank || bank.get_linked_fund() != crown || length(GLOB.clients) || length(SStreasury.bank_accounts))
		CRASH("Unexpected treasury or existing accounts")
	log_world("PAYROLL map=[SSmapping.current_map.map_name] desk=[desk.x],[desk.y],[desk.z] bank=[bank.x],[bank.y],[bank.z] initial=[crown.balance]")
	var/errors = 0
	log_world("PAYROLL rates=[json_encode(desk.daily_payments)]")
	var/list/weights = list("Watch Captain"=35,"Master Warden"=35,"Sergeant"=40,"City Guard"=30,"Vanguard"=10,"Warden"=20,"Apothecary"=15,"Head Physician"=40,"Archivist"=10,"Merchant"=0)
	var/list/accounts = list()
	var/list/initials = list()
	var/list/expected = list()
	var/total = 0
	for(var/title in weights)
		var/datum/job/J = SSjob.GetJob(title)
		if(!J || !J.total_positions)
			CRASH("Missing job [title]")
		var/mob/living/carbon/human/consistent/H = new(get_step(desk,SOUTH))
		H.real_name = "Test [title]"
		H.job = J.title
		H.mind_initialize()
		H.mind.assigned_role = J.title
		H.mind.key = "hamlet_payroll_[length(accounts)+1]"
		if(!SStreasury.create_bank_account(H,J.give_bank_account))
			CRASH("No account for [title]")
		accounts += H
		initials[H] = SStreasury.get_balance(H)
		var/amount = max(weights[title],SStreasury.get_wage_floor(title))
		expected[H] = amount
		total += amount
		var/base = SStreasury.ratwood_base_wages[title] || 0
		var/wage = desk.daily_payments[title] || 0
		log_world("PAYROLL [title] opening=[initials[H]] wage=[wage] base=[base] expected=[amount]")
		if(base != amount || wage != amount)
			errors++
	var/projection = SStreasury.get_expected_wage_outlay()
	var/coverage = SStreasury.ratwood_scaled_rural_tax(0)
	var/target = round(total * CONFIG_GET(number/ratwood_rural_wage_coverage), 1)
	log_world("PAYROLL projected=[projection] expected=[total] coverage=[coverage] target=[target]")
	if(projection != total || coverage != target)
		errors++
	var/datum/fund/held = SStreasury.get_account(accounts[1])
	held.wages_suspended = TRUE
	var/resumed = SStreasury.get_expected_wage_outlay()
	held.wages_suspended = FALSE
	if(resumed != total - expected[accounts[1]])
		errors++
	SStreasury.distribute_daily_payments()
	var/paid = 0
	for(var/mob/living/carbon/human/H as anything in accounts)
		var/gain = SStreasury.get_balance(H) - initials[H]
		log_world("PAYROLL credited [H.job] amount=[gain] expected=[expected[H]]")
		if(gain != expected[H])
			errors++
		paid += gain
	var/hamlet = SSmapping.current_map.map_name == "Rogue Hamlet"
	var/turf/destination = hamlet ? get_step(desk,EAST) : get_turf(desk)
	var/obj/item/paper/steward_report/paper = locate() in destination
	if(!paper || !length(paper.info) || (hamlet && (locate(/obj/item/paper/steward_report) in desk.loc)))
		errors++
	if(hamlet)
		var/obj/structure/table/table = locate() in destination
		if(!table || desk.report_table_dir != EAST)
			CRASH("Missing writing table")
		qdel(table)
		print_steward_report(list("day"=1))
		if(!(locate(/obj/item/paper/steward_report) in desk.loc))
			errors++
	log_world("PAYROLL reports position=[destination.x],[destination.y] fallback_test=[hamlet] errors=[errors]")
	log_world("PAYROLL complete accounts=[length(accounts)] credited=[paid] expected=[total] errors=[errors]")
