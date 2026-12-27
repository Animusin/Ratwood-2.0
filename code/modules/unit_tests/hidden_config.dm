#define SECRET_FIXTURE "secret-value-for-test"

/// Passwords and keys must not be readable or redirectable through the admin debugging tools.
/datum/unit_test/hidden_config/Run()
	var/checked = 0
	for(var/entry_name in config.entries)
		var/datum/config_entry/entry = config.entries[entry_name]
		TEST_ASSERT(!entry.can_vv_get("vars"), "The raw variable list of [entry_name] must be hidden.")
		if(!(entry.protection & CONFIG_ENTRY_HIDDEN))
			continue
		checked++
		var/old_value = entry.config_entry_value
		var/old_default = entry.default
		entry.config_entry_value = SECRET_FIXTURE
		entry.default = SECRET_FIXTURE
		var/shown = "[entry.vv_get_var("config_entry_value")][entry.vv_get_var("default")][entry.vv_get_var("vars")]"
		var/edited = entry.vv_edit_var("config_entry_value", "redirected")
		var/value_after = entry.config_entry_value
		entry.config_entry_value = old_value
		entry.default = old_default
		TEST_ASSERT(!findtext(shown, SECRET_FIXTURE), "[entry_name] must not be printed.")
		TEST_ASSERT_EQUAL(edited, FALSE, "[entry_name] must refuse edits.")
		TEST_ASSERT_EQUAL(value_after, SECRET_FIXTURE, "[entry_name] must keep its value.")
		TEST_ASSERT(!entry.CanProcCall("ValidateAndSet"), "[entry_name] must refuse proc calls.")
	TEST_ASSERT(checked > 10, "The hidden entries must have been checked, got [checked].")

	var/datum/config_entry/flag/hub/open_entry = config.entries_by_type[/datum/config_entry/flag/hub]
	TEST_ASSERT(open_entry.can_vv_get("config_entry_value"), "Ordinary settings must stay readable.")

	TEST_ASSERT(!SSahelp_relay.CanProcCall("get_webhook"), "The adminhelp webhook must not be returned to admins.")
	TEST_ASSERT(!SSemote_relay.CanProcCall("get_webhook"), "The emote webhook must not be returned to admins.")
	TEST_ASSERT(SSahelp_relay.CanProcCall("fire"), "Other relay procs must stay callable.")
	TEST_ASSERT(!SSahelp_relay.can_vv_get("blocked_webhook"), "The refused webhook must be hidden.")

	var/datum/http_request/request = new(RUSTG_HTTP_METHOD_POST, SECRET_FIXTURE, "", list("Authorization" = SECRET_FIXTURE))
	allocated += request
	TEST_ASSERT(!findtext("[request.vv_get_var("url")][request.vv_get_var("headers")]", SECRET_FIXTURE), "A request must hide its address and keys.")

/datum/unit_test/log_browser_folder/Run()
	TEST_ASSERT(is_browsable_log_path("data/logs/"), "The log folder must stay open.")
	TEST_ASSERT(is_browsable_log_path("data/logs/2026/12/round-1/"), "A round's folder must stay open.")
	for(var/path in list(null, "", "config/", "data/", "data/logs/../../config/", "./data/logs/", "C:/"))
		TEST_ASSERT(!is_browsable_log_path(path), "Must be refused: [path]")

/datum/unit_test/ban_confirmation/Run()
	var/text = ban_confirmation_text(null, "SomePlayer", TRUE, "10.0.0.1", FALSE, null, FALSE, list("Server"), null, null, "Griefing")
	TEST_ASSERT_EQUAL(text, "Create this ban?\nTarget: key SomePlayer, IP 10.0.0.1\nFrom: Server\nDuration: permanent\nReason: Griefing", "A new ban must be described in full.")
	text = ban_confirmation_text("7", "SomePlayer", TRUE, null, TRUE, null, TRUE, list(), "3", "DAY", "Griefing")
	TEST_ASSERT_EQUAL(text, "Save changes to ban #7?\nTarget: key SomePlayer, last IP, last CID\nDuration: 3 DAY\nReason: Griefing", "An edited ban must be described in full.")

#undef SECRET_FIXTURE
