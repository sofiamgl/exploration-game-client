class_name ScenarioPlayer
extends RefCounted
## Plays a recorded playthrough's script (contract/recorded/<name>/) on this
## port and builds the lines the backend recorded in expected.jsonl: the same
## fields, read in the same order (the step, then the situation, which may
## draw). See contract/README.md.

const RECORDED_DIR := "res://contract/recorded"

## Why the scenario could not be played to the end, or "".
var error := ""
## After every step, save the world, read it back through JSON and play on
## from that copy, as a player quitting and continuing would (SaveManager).
var reload_after_each_step := false


## The names of every recorded playthrough.
static func scenarios() -> PackedStringArray:
	var names := DirAccess.get_directories_at(RECORDED_DIR)
	names.sort()
	return names


## The recorded lines, parsed (header first).
static func expected(scenario: String) -> Array:
	var lines := []
	var text := FileAccess.get_file_as_string(RECORDED_DIR.path_join(scenario).path_join("expected.jsonl"))
	for line in text.split("\n", false):
		lines.append(JSON.parse_string(line))
	return lines


## This port's lines for the scenario (header first); check [member error] after.
func play(scenario: String) -> Array:
	var dir := RECORDED_DIR.path_join(scenario)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("script.json")))
	if not (parsed is Dictionary):
		error = "%s: script.json is not JSON." % scenario
		return []
	var script: Dictionary = parsed
	var game_path := dir.path_join(str(script.get("game", "game.json"))).simplify_path()
	var loaded := CEExportLoader.load_file(game_path)
	if not loaded.ok():
		error = "%s: the game does not load: %s" % [scenario, ", ".join(loaded.errors)]
		return []

	var rolls := CEScriptedRandomSource.new()
	var recording := CERecordingRandomSource.new(rolls)
	var engine := CEEngine.new(loaded.data, recording)
	var text := CEStaticTextVariables.new(loaded.data)

	var lines := [{"rulesVersion": ChallengeEngine.RULES_VERSION}]
	var steps: Array = script["steps"]
	for number in steps.size():
		var step: Dictionary = steps[number]
		var given: Array[int] = []
		for roll: Variant in step.get("rolls", []):
			given.append(int(roll))
		rolls.give(given)

		var result := _apply(engine, step)
		if result == null:
			error = "%s, step %d: unknown op \"%s\"." % [scenario, number, step.get("op")]
			return lines

		var world := engine.current_world()
		var run := engine.current_run()
		var situation: Variant = null
		if run != null and run.challenge != null and not run.finished:
			situation = text.fill_messages(run.situation_messages())
		# Read after the situation: telling it may draw too.
		var place: Variant = engine.place()
		if place != null:
			place["messages"] = text.fill_messages(place["messages"])

		if rolls.mismatch != "":
			error = "%s, step %d: %s" % [scenario, number, rolls.mismatch]
			return lines
		if rolls.remaining() > 0:
			error = "%s, step %d: the step gives %d roll(s) more than the engine drew." % [scenario, number, rolls.remaining()]
			return lines

		var refusal: Variant = null
		if not result.is_done():
			refusal = result.refusal
		# Filled in the order the lines list them: filling text may draw.
		var told := text.fill_messages(engine.told())
		var waiting: Variant = _filled_waiting(result.waiting, text)
		var messages: Variant = null
		if run != null and run.messages_to_show != null:
			messages = text.fill_messages(run.messages_to_show)
		var state: Variant = null
		if world != null:
			state = CEWorldSave.write(world, run)
		lines.append({
			"step": number,
			"op": step["op"],
			"refusal": refusal,
			"worldEvents": result.world_events,
			"situation": situation,
			"place": place,
			"told": told,
			"waiting": waiting,
			"messages": messages,
			"offered": engine.offered(),
			"state": state,
			"draws": recording.take_draws(),
		})
		if reload_after_each_step and engine.current_world() != null:
			_reload(engine)
	return lines


## Carries on from the engine's world saved and loaded back, as from a file.
static func _reload(engine: CEEngine) -> void:
	var saved: Variant = SaveManager.whole(JSON.parse_string(JSON.stringify(engine.save())))
	var playing := engine.random
	# Asking an event's question again may draw: not the script's draws.
	engine.random = CERandomSource.new()
	engine.load_world(saved)
	engine.random = playing


func _apply(engine: CEEngine, step: Dictionary) -> CEStepResult:
	match step.get("op"):
		"newWorld":
			return engine.new_world()
		"selectParty":
			return engine.select_party(int(step["party"]))
		"selectChallenge":
			return engine.select_challenge(int(step["challenge"]))
		"enterInteractable":
			return engine.enter_interactable(int(step["interactable"]), str(step.get("instance", "")))
		"leaveInteractable":
			return engine.leave_interactable()
		"startEvent":
			return engine.start_event(int(step["event"]))
		"answer":
			return engine.answer(step.get("input", {}))
		"play":
			return engine.play(int(step["action"]), step.get("powers", []))
		"abandon":
			return engine.abandon()
		"finish":
			return engine.finish()
		"continue":
			return engine.continue_run()
	return null


## A text question's prompt with the client's variables filled too, like every message in a line.
static func _filled_waiting(waiting: Variant, text: CEStaticTextVariables) -> Variant:
	if waiting is Dictionary and (waiting as Dictionary).has("prompt"):
		var asked: Dictionary = (waiting as Dictionary).duplicate()
		var prompt: Array[Dictionary] = []
		prompt.assign(asked["prompt"])
		asked["prompt"] = text.fill_messages(prompt)
		return asked
	return waiting


## The first place where [param got] differs from [param want], as
## "path: expected …, got …", or "" when they match. Numbers compare by value
## (JSON parsing makes every number a float).
static func first_difference(want: Variant, got: Variant, path: String = "") -> String:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	if typeof(want) in numbers and typeof(got) in numbers:
		return "" if float(want) == float(got) else _differs(path, want, got)
	if want is Dictionary and got is Dictionary:
		var want_dict: Dictionary = want
		var got_dict: Dictionary = got
		var keys: Array = want_dict.keys()
		for key: Variant in got_dict.keys():
			if not keys.has(key):
				keys.append(key)
		keys.sort()
		for key: Variant in keys:
			if not want_dict.has(key) or not got_dict.has(key):
				return _differs("%s.%s" % [path, key], want_dict.get(key, "(missing)"), got_dict.get(key, "(missing)"))
			var inner := first_difference(want_dict[key], got_dict[key], "%s.%s" % [path, key])
			if inner != "":
				return inner
		return ""
	if want is Array and got is Array:
		var want_list: Array = want
		var got_list: Array = got
		for i in mini(want_list.size(), got_list.size()):
			var inner := first_difference(want_list[i], got_list[i], "%s[%d]" % [path, i])
			if inner != "":
				return inner
		return "" if want_list.size() == got_list.size() else _differs(path, want, got)
	if typeof(want) != typeof(got) or want != got:
		return _differs(path, want, got)
	return ""


static func _differs(path: String, want: Variant, got: Variant) -> String:
	return "%s: expected %s, got %s" % [path.trim_prefix("."), JSON.stringify(want), JSON.stringify(got)]
