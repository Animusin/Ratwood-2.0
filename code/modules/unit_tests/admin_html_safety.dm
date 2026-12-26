/datum/unit_test/admin_sdql_output_html/Run()
	var/datum/SDQL2_query/query = new(list("select"))
	allocated += query
	var/list/rendered = list()
	query.SDQL_print("<b>Stored text</b>", rendered)
	TEST_ASSERT_EQUAL(rendered.Join(), "&lt;b&gt;Stored text&lt;/b&gt;<br>", "A player string must be printed as text.")
	rendered.Cut()
	var/obj/item/paper/paper = allocate(/obj/item/paper)
	paper.name = "<b>Stored name</b>"
	query.SDQL_print(paper, rendered)
	TEST_ASSERT(findtext(rendered.Join(), "Vars=[REF(paper)]"), "Keep the server-generated VV link.")
	TEST_ASSERT(findtext(rendered.Join(), "&lt;b&gt;Stored name&lt;/b&gt;"), "A datum's label must be printed as text.")

/datum/unit_test/admin_sdql_replay_requires_session/Run()
	var/datum/SDQL2_query/query = new(list("select"))
	allocated += query
	var/old_state = query.state
	TEST_ASSERT_EQUAL(query.admin_run(null), FALSE, "A sessionless replay must be refused.")
	TEST_ASSERT_EQUAL(query.state, old_state, "Refusing a replay must not start a query.")

/datum/unit_test/admin_character_profile_links/Run()
	var/url = "https://example.invalid/page"
	var/rendered = parsemarkdown_basic("*[url]*", hyperlink = TRUE)
	TEST_ASSERT_EQUAL(rendered, "<i><a href=\"[url]\">[url]</a></i>", "A profile URL must not swallow the surrounding formatting.")

/datum/admin_help/rendered_media_fixture/New()
	return

/datum/unit_test/admin_ticket_media_origin/Run()
	var/datum/admin_help/rendered_media_fixture/ticket = new
	allocated += ticket
	var/mob/player = allocate(/mob/living/carbon/human/consistent)
	ticket.initiator_key_name = "Player"
	ticket._interactions = list(
		"00:00:00: <font color='red'>Player: EMBED_IMAGE:https://example.invalid/player.png</font>",
		"00:00:01: <font color='blue'>PM from Admin: EMBED_IMAGE:https://example.invalid/staff.png</font>",
	)
	var/list/messages = ticket.ui_data(player)["messages"]
	var/list/player_message = messages[1]
	var/list/admin_message = messages[2]
	TEST_ASSERT_NULL(player_message["embed_url"], "A player's message must stay text.")
	TEST_ASSERT_EQUAL(admin_message["embed_url"], "https://example.invalid/staff.png", "Keep staff media attachments.")
