extends TestCase
## The loader reads the contract's example export as written, and refuses
## what the client cannot play.

const EXAMPLE := "res://contract/examples/fixture.json"


func _example() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE))


func _load() -> CEGameData:
	var result := CEExportLoader.load_file(EXAMPLE)
	assert_eq(result.errors, PackedStringArray(), "loading the example")
	return result.data


func test_the_synced_contract_is_the_format_this_client_reads() -> void:
	var example := _example()
	assert_eq(int(example["formatVersion"]), ChallengeEngine.FORMAT_VERSION, "formatVersion")
	assert_eq(int(example["rulesVersion"]), ChallengeEngine.RULES_VERSION, "rulesVersion")


func test_it_reads_every_kind_of_entity() -> void:
	var data := _load()
	assert_eq(data.game.slug, "fixture")
	assert_eq(data.game.base_stat_effect, 2)
	assert_eq(data.stats.size(), 5)
	assert_eq(data.tags.size(), 6)
	assert_eq(data.action_types.size(), 1)
	assert_eq(data.special_powers.size(), 3)
	assert_eq(data.characters.size(), 4)
	assert_eq(data.parties.size(), 2)
	assert_eq(data.challenges.size(), 2)
	assert_eq(data.interactables.size(), 7)
	assert_eq(data.places.size(), 1)
	assert_eq(data.world_events.size(), 14)


func test_world_events_and_their_effects() -> void:
	var data := _load()
	var name_leader := data.world_event(200)
	assert_eq(name_leader.slug, "name_leader")
	assert_true(name_leader.always_available)
	assert_eq(name_leader.effects.size(), 2)
	var ask := name_leader.effects[0]
	assert_eq(ask.type, CEWorldEffect.SET_TEXT)
	assert_eq(ask.mode, CEWorldEffect.MODE_INPUT)
	assert_eq(ask.max_length, 12)
	assert_eq(data.world_event(208).listen_mode, CEWorldEvent.LISTEN_ONCE)
	assert_eq(data.interactable(90).world_events, [204, 205, 206] as Array[int], "the hermit's, in the order offered")
	assert_eq(data.challenge(65).victory_loot.world_events, [207] as Array[int], "the bargain's spoils")
	var dismissal := data.world_event(211).effects[2]
	assert_eq(dismissal.target_reach, "here")
	assert_eq(dismissal.effective_reach(), CEWorldEffect.REACH_HERE)
	assert_eq(dismissal.interactable_active, false)
	assert_eq(data.world_event(201).effects[1].effective_reach(), CEWorldEffect.REACH_THIS, "no interactable named: the current one only")
	assert_eq(CEWorldEvents.clean("  Ana   {the} [b]Bold "), "Ana the bBold")


func test_interactables_and_places() -> void:
	var data := _load()
	var hermit := data.interactable(90)
	assert_eq(hermit.slug, "hermit")
	assert_eq(hermit.display_name, "The {i.patience.mood} hermit", "raw, variables and all")
	assert_eq(hermit.challenges, [60, 65] as Array[int])
	assert_eq(hermit.current_location, 10)
	assert_false(data.interactable(92).active, "the ghost starts out of the world")
	var woods := data.place_of(10)
	assert_eq(woods.id, 95)
	assert_eq(woods.populations.size(), 1)
	assert_eq(woods.populations[0].interactable, 93)
	assert_eq(woods.populations[0].count, 2)
	assert_eq(woods.populations[0].mode, CEPlace.RESETS)
	assert_eq(CEPlace.number_in("95:2"), 2)
	assert_null(CEPlace.number_in("95:x"))
	assert_null(CEPlace.number_in(""))


func test_a_place_naming_an_interactable_the_export_lacks_is_refused() -> void:
	var example := _example()
	example["places"][0]["populations"][0]["interactable"] = 999
	var result := CEExportLoader.load_dict(example)
	assert_false(result.ok())
	assert_true(result.errors[0].contains("interactable 999"), result.errors[0])


func test_numbers_are_integers_not_floats() -> void:
	var data := _load()
	assert_eq(data.stat(1).initial_value, 0)
	assert_eq(typeof(data.challenge(60).base_difficulty), TYPE_INT)
	assert_eq(data.party(50).members, [40, 41] as Array[int])


func test_lists_keep_the_export_order() -> void:
	var ids: Array[int] = []
	for action in _load().challenge(60).actions:
		ids.append(action.id)
	assert_eq(ids, [62, 63, 61] as Array[int], "actions in display order")


func test_empty_values_keep_their_meaning() -> void:
	var data := _load()
	var sprint := data.action(63)
	assert_eq(sprint.cooldown, 0, "no cooldown")
	assert_eq(sprint.max_uses, 0, "no use limit")
	assert_eq(data.action(61).cooldown, 2)
	assert_null(data.challenge(60).defeat_loot, "no defeat loot")
	assert_not_null(data.challenge(60).victory_loot)
	assert_null(data.stat(3).minimum, "a world stat with no floor")
	assert_eq(data.stat(1).minimum, 0)
	assert_eq(data.tag(12).slug, "", "a challenge tag without a slug")
	assert_eq(data.tag(12).scope_challenge, 60)
	assert_eq(data.party(50).max_members, 2)
	assert_null(data.obstacle(70).prerequisite, "no activation condition")
	assert_eq(data.obstacle(70).random_chance_activation_condition, 30)


func test_texts_are_raw() -> void:
	var data := _load()
	assert_eq(data.action(61).message.text, "{c.ana} climbs, {s.hp.mood}.")
	var situation := data.challenge(60).situation
	assert_eq(situation.meta[0].value, "{c.ana.slug}")
	assert_eq(situation.variants[0].mode, CEMessageVariant.MODE_REPLACE)
	assert_eq(situation.variants[0].conditions[0].required_tags, [12] as Array[int])


func test_an_any_of_list_keeps_its_empty_entries() -> void:
	var rest := _load().action(62)
	assert_eq(rest.prerequisites.size(), 2)
	assert_eq(rest.prerequisites[0].required_tags, [] as Array[int])


func test_another_format_version_is_refused() -> void:
	var example := _example()
	example["formatVersion"] = 99
	var result := CEExportLoader.load_dict(example)
	assert_false(result.ok())
	assert_null(result.data)
	assert_true(result.errors[0].begins_with("This client reads formatVersion %d" % ChallengeEngine.FORMAT_VERSION), result.errors[0])


func test_actions_and_obstacles_carry_their_slugs() -> void:
	var pass_challenge: CEChallenge = CEExportLoader.load_dict(_example()).data.challenges[0]
	var actions: Array[String] = []
	for action in pass_challenge.actions:
		actions.append(action.slug)
	var obstacles: Array[String] = []
	for obstacle in pass_challenge.obstacles:
		obstacles.append(obstacle.slug)
	assert_eq(actions, ["rest", "sprint", "climb"] as Array[String], "in display order")
	assert_eq(obstacles, ["rockfall", "gale"] as Array[String])


func test_a_reference_to_nothing_is_refused() -> void:
	var example := _example()
	(example["parties"][0]["members"] as Array).append(999)
	var result := CEExportLoader.load_dict(example)
	assert_eq(result.errors, PackedStringArray(["Party 50 names character 999, which the export does not hold."]))


func test_an_action_naming_another_challenges_action_is_refused() -> void:
	var example := _example()
	(example["challenges"][0]["actions"][0]["unlockActions"] as Array).append(999)
	var result := CEExportLoader.load_dict(example)
	assert_eq(result.errors, PackedStringArray(["Action 62 names action 999, which is not in its challenge."]))


func test_text_that_is_not_json_is_refused() -> void:
	var result := CEExportLoader.load_text("{ not json")
	assert_false(result.ok())
	assert_true(result.errors[0].begins_with("Not JSON"), result.errors[0])
