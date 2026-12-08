## One run of a challenge in a world (Playthrough): the execution pipeline
## (resolve_action) and the resolution pipeline (finish_challenge). Ported
## from the backend line by line; the backend is the reference, and the
## recorded playthroughs check the two agree.
##
## Where PHP loops over a Doctrine collection, it loops over a snapshot of
## it, so code that changes a list while walking it walks a duplicate here.
class_name CEPlaythrough
extends RefCounted

const DEFAULT_BASE_STAT_EFFECT := 1

var world: CEWorld
var data: CEGameData
var random: CERandomSource

var challenge: CEChallenge = null
var current_progress: int = 0
var completed: bool = false
var dead: bool = false
var started: bool = false
var finished: bool = false
var forced: bool = false
var turns_played: int = 0

## The run's pooled stats: relevant party stats, every world stat.
var party_stats: Array[CEStatValue] = []
## Not locked and not spent; active_actions is what of these can be taken now.
var available_actions: Array[CEAction] = []
## In the order they became active: the order they are offered in.
var active_actions: Array[CEAction] = []
## Action id → turns left, in the order they started cooling down.
var actions_cooldown: Dictionary = {}
## Action id → times taken, for limited actions.
var action_uses: Dictionary = {}
var current_resource_tags: Array[int] = []
var active_challenge_tags: Array[int] = []
var current_location: int = ChallengeEngine.NONE
var earned_story_tags: Array[int] = []
var active_obstacles: Array[CEObstacle] = []
var earned_loot: Array[CELoot] = []
## The interactable the run is entered through, or null: its context tags and
## stats join the run. Its state is the world's (interactable_state()).
var interactable: CEInteractable = null
## Which instance of it ("" = the interactable itself).
var interactable_instance_key: String = ""
## What the screen shows: Dictionaries (see CEMessages), or null.
var messages_to_show: Variant = null


func _init(run_world: CEWorld, source: CERandomSource) -> void:
	world = run_world
	data = run_world.data
	random = source
	# A continued world carries on with whoever led it last.
	if world.active_party != null:
		set_party(world.active_party)


func party() -> CEPartyState:
	return world.active_party


# --- Setup --------------------------------------------------------------------

func set_challenge(new_challenge: CEChallenge) -> void:
	challenge = new_challenge
	if challenge == null:
		active_actions.clear()
		available_actions.clear()
		active_obstacles.clear()
		actions_cooldown = {}
		action_uses = {}
		return

	_set_initial_active_actions()
	# A new layout: every obstacle that holds from the start announces itself.
	active_obstacles.clear()
	if party() != null:
		_set_initial_party_stats()
		_set_initial_obstacles()


func set_party(new_party: CEPartyState) -> void:
	world.active_party = new_party
	if new_party == null:
		return
	current_resource_tags = new_party.all_resource_tags(data)
	current_location = new_party.location
	if challenge != null:
		_set_initial_party_stats()
		_set_initial_obstacles()
		check_and_activate_actions()


func set_party_from_template(template: CEParty) -> void:
	set_party(world.party_by_template(template))


## [param key]: which instance of it ("" = the interactable itself).
func set_interactable(template: CEInteractable, key: String = "") -> void:
	interactable = template
	interactable_instance_key = "" if template == null else key


## How the interactable the run is entered through stands in its world, or null.
func interactable_state() -> CEInteractableState:
	return null if interactable == null else world.interactable_by_model(interactable, interactable_instance_key)


## Copies the world into a run that has not started yet.
func refresh_from_world() -> void:
	if started or finished or party() == null:
		return
	set_party(party())


func _base_stat_effect() -> int:
	return data.game.base_stat_effect if challenge != null else DEFAULT_BASE_STAT_EFFECT


func _set_initial_party_stats() -> void:
	party_stats = []
	var pooled := party().current_party_stats()
	for stat_id: int in challenge.relevant_stats:
		var stat := data.stat(stat_id)
		# Seeded below from where they live, whether relevant or not.
		if stat.type == CEStat.TYPE_WORLD or stat.type == CEStat.TYPE_INTERACTABLE:
			continue
		var value := CEStatValue.of(stat_id, 0)
		if _held_by_characters(stat):
			value.value = _base_stat_effect()
		if pooled.has(stat_id):
			value.apply(int(pooled[stat_id]))
		party_stats.append(value)

	# Every world stat joins every run, relevant or not.
	for world_stat: CEStatValue in world.world_stats:
		party_stats.append(CEStatValue.of(world_stat.stat, world_stat.value))

	# So does every stat of the interactable it is entered through: the run
	# may move it, and hands it back when it is finished.
	var state := interactable_state()
	if state != null:
		for own: CEStatValue in state.stats:
			party_stats.append(CEStatValue.of(own.stat, own.value))

	# A range tightened since the world last wrote the value.
	for value: CEStatValue in party_stats:
		_clamp_pooled_stat(value)


func _set_initial_active_actions() -> void:
	active_actions.clear()
	available_actions.clear()
	var cooldowns := {}
	for action: CEAction in challenge.actions:
		if action.start_cooling_down and action.cooldown != 0:
			cooldowns[action.id] = action.cooldown
			continue
		if action.active:
			_add_available_action(action)
	# Registered before the activation sweep, which reads it.
	actions_cooldown = cooldowns
	action_uses = {}
	check_and_activate_actions()


func check_and_activate_actions() -> void:
	for action: CEAction in available_actions.duplicate():
		# An action still waiting out its cooldown is off the table.
		if actions_cooldown.has(action.id):
			active_actions.erase(action)
			continue
		if CEPrerequisites.any_of(action.prerequisites, party_stats, all_current_tags()):
			_add_active_action(action)
		else:
			active_actions.erase(action)


## Rebuilds the opening obstacles: one already active only re-applies its
## tag changes, and only a newly active one speaks.
func _set_initial_obstacles() -> void:
	var was_active: Array[CEObstacle] = active_obstacles.duplicate()
	active_obstacles.clear()
	for obstacle: CEObstacle in challenge.obstacles:
		if not obstacle.active and not _should_activate(obstacle, 0, 0):
			continue
		if was_active.has(obstacle):
			active_obstacles.append(obstacle)
			_apply_obstacle_tag_changes(obstacle)
		else:
			_add_active_obstacle(obstacle)


# --- Stats ----------------------------------------------------------------------

func party_stat(stat_id: int) -> CEStatValue:
	return CEStatValue.find(party_stats, stat_id)


func apply_stat_effect(effect: CEStatEffect) -> void:
	var pooled := party_stat(effect.stat)
	if pooled == null:
		return
	# A cure, not a payload: it outranks override.
	if effect.restore_to_base:
		_restore_stat_to_base(pooled)
		return
	pooled.apply(effect.effect, effect.override)
	_clamp_pooled_stat(pooled)


## Keeps a pooled stat within its stat's range; a character stat capped at
## its base stops at the pool's base (the members' bases plus baseStatEffect).
func _clamp_pooled_stat(pooled: CEStatValue) -> void:
	var stat := data.stat(pooled.stat)
	var base: Variant = null
	if _held_by_characters(stat) and party() != null:
		base = party().stat_base_value(stat.id, data) + _base_stat_effect()
	pooled.value = CEPlaythrough.clamp_stat(stat, pooled.value, base)


func _reset_resettable_stats() -> void:
	for pooled: CEStatValue in party_stats:
		if data.stat(pooled.stat).resettable:
			_restore_stat_to_base(pooled)


func _restore_stat_to_base(pooled: CEStatValue) -> void:
	if party() == null or not _held_by_characters(data.stat(pooled.stat)):
		return
	pooled.value = party().stat_base_value(pooled.stat, data) + _base_stat_effect()
	_clamp_pooled_stat(pooled)


## Stats::clamp(): the minimum first, then the maximum (which wins if they cross).
static func clamp_stat(stat: CEStat, value: int, base: Variant) -> int:
	if stat.minimum != null:
		value = maxi(int(stat.minimum), value)
	var maximum: Variant = null
	match stat.maximum_mode:
		CEStat.MAX_BASE:
			maximum = base
		CEStat.MAX_FIXED:
			maximum = stat.maximum_value
	return value if maximum == null else mini(int(maximum), value)


static func _held_by_characters(stat: CEStat) -> bool:
	return stat.type != CEStat.TYPE_PARTY and stat.type != CEStat.TYPE_WORLD and stat.type != CEStat.TYPE_INTERACTABLE


func apply_progress(modifier: int) -> void:
	current_progress = maxi(0, current_progress + modifier)


# --- Powers -------------------------------------------------------------------

## The effects each member may use on [param action]: of its active powers,
## those for one of the action's types whose prerequisite holds. Members with
## nothing are left out. A list of [member, effects], in party order.
func offered_power_effects(action: CEAction) -> Array:
	var tags := all_current_tags()
	var offered := []
	if party() == null:
		return offered
	for member: CECharacterState in party().members:
		var effects: Array[CEPowerEffect] = []
		for power_id: int in member.active_powers():
			for effect: CEPowerEffect in data.special_power(power_id).effects:
				if effect.action_type != ChallengeEngine.NONE and action.action_types.has(effect.action_type) \
						and CEPrerequisites.gate(effect.prerequisite, party_stats, tags):
					effects.append(effect)
		if not effects.is_empty():
			offered.append([member, effects])
	return offered


func _apply_power_effect(effect: CEPowerEffect, user: CECharacterState) -> void:
	apply_progress(effect.progress_modifier)
	for stat_effect: CEStatEffect in effect.stat_effects:
		apply_stat_effect(stat_effect)
	# The effect's own narrative follows the action's; its variants read the
	# inventory alone, as the backend's do.
	if effect.message != null:
		_append_messages(fill_text_variables(CEMessages.process(effect.message, current_resource_tags.duplicate(), party_stats, data.game), user))


# --- Tags ---------------------------------------------------------------------

## The tag context: inventory, challenge tags, location, then story tags (the world's and this run's).
func all_current_tags() -> Array[int]:
	var tags: Array[int] = []
	tags.append_array(current_resource_tags)
	tags.append_array(active_challenge_tags)
	if current_location != ChallengeEngine.NONE:
		tags.append(current_location)
	for tag: int in world.story_tags + earned_story_tags:
		if not tags.has(tag):
			tags.append(tag)
	return tags


## Adds a tag to the pool its type names.
func add_tag(tag: int) -> void:
	match data.tag(tag).type:
		CETag.TYPE_RESOURCE:
			if not current_resource_tags.has(tag):
				current_resource_tags.append(tag)
		CETag.TYPE_CHALLENGE:
			if not active_challenge_tags.has(tag):
				active_challenge_tags.append(tag)
		CETag.TYPE_LOCATION:
			current_location = tag
		CETag.TYPE_STORY:
			if not earned_story_tags.has(tag):
				earned_story_tags.append(tag)


## Removes a tag from its pool. Locations are only replaced and story tags never go.
func remove_tag(tag: int) -> void:
	match data.tag(tag).type:
		CETag.TYPE_RESOURCE:
			current_resource_tags.erase(tag)
		CETag.TYPE_CHALLENGE:
			active_challenge_tags.erase(tag)


# --- Obstacles ----------------------------------------------------------------

## Obstacle::shouldActivate(). With a chance it rolls, unless it has other
## conditions and they do not hold; a 100% chance still rolls.
func _should_activate(obstacle: CEObstacle, progress: int, turns: int) -> bool:
	var has_progress := obstacle.progress_activation_condition != 0
	var has_turn := obstacle.turn_activation_condition != 0
	var has_prerequisite := CEPrerequisites.has_conditions(obstacle.prerequisite)
	var met := (has_progress and progress >= obstacle.progress_activation_condition) \
		or (has_turn and turns >= obstacle.turn_activation_condition) \
		or (has_prerequisite and CEPrerequisites.evaluate(obstacle.prerequisite, party_stats, all_current_tags()))
	if obstacle.random_chance_activation_condition == 0:
		return met
	if (has_progress or has_turn or has_prerequisite) and not met:
		return false
	return random.roll(1, 100) <= obstacle.random_chance_activation_condition


func _add_active_obstacle(obstacle: CEObstacle) -> void:
	if active_obstacles.has(obstacle):
		return
	active_obstacles.append(obstacle)
	# The message first, so its variants read the tags from before the obstacle's changes.
	_append_obstacle_message(obstacle.activation_message)
	_apply_obstacle_tag_changes(obstacle)


func _apply_obstacle_tag_changes(obstacle: CEObstacle) -> void:
	for tag: int in obstacle.granted_tags:
		add_tag(tag)
	for tag: int in obstacle.removed_tags:
		remove_tag(tag)


func _remove_active_obstacle(obstacle: CEObstacle) -> void:
	if active_obstacles.has(obstacle):
		active_obstacles.erase(obstacle)
		_append_obstacle_message(obstacle.deactivation_message)


func _append_obstacle_message(message: CEMessage) -> void:
	if message != null:
		_append_messages(fill_text_variables(CEMessages.process(message, all_current_tags(), party_stats, data.game)))


func _handle_obstacles(activated: Array[int], deactivated: Array[int]) -> void:
	for obstacle_id: int in activated:
		_add_active_obstacle(data.obstacle(obstacle_id))
	for obstacle: CEObstacle in active_obstacles.duplicate():
		for effect: CEStatEffect in obstacle.stat_effects:
			apply_stat_effect(effect)
		_apply_tag_modifiers(_applicable_tag_modifiers(obstacle.tag_effects))
		# Every turn it bites, not just the one it arrived on.
		_append_obstacle_message(obstacle.effect_message)
		var cancelled := CEPrerequisites.has_conditions(obstacle.cancellation_condition) \
			and CEPrerequisites.evaluate(obstacle.cancellation_condition, party_stats, all_current_tags())
		if cancelled or deactivated.has(obstacle.id):
			_remove_active_obstacle(obstacle)
	for obstacle: CEObstacle in challenge.obstacles:
		if not active_obstacles.has(obstacle) and _should_activate(obstacle, current_progress, turns_played):
			_add_active_obstacle(obstacle)


func _applicable_tag_modifiers(modifiers: Array[CETagEffect]) -> Array[CETagEffect]:
	var tags := all_current_tags()
	var applicable: Array[CETagEffect] = []
	for modifier: CETagEffect in modifiers:
		if tags.has(modifier.tag) == modifier.required:
			applicable.append(modifier)
	return applicable


func _apply_tag_modifiers(modifiers: Array[CETagEffect]) -> void:
	for modifier: CETagEffect in modifiers:
		apply_progress(modifier.progress_modifier)
		for effect: CEStatEffect in modifier.stat_effects:
			apply_stat_effect(effect)


# --- Actions ------------------------------------------------------------------

func _add_active_action(action: CEAction) -> void:
	if not active_actions.has(action):
		active_actions.append(action)


func _add_available_action(action: CEAction) -> void:
	if not available_actions.has(action):
		available_actions.append(action)


func _advance_cooldown() -> void:
	var still := {}
	for action_id: int in actions_cooldown:
		var left: int = int(actions_cooldown[action_id]) - 1
		if left == 0:
			_add_active_action(data.action(action_id))
			continue
		still[action_id] = left
	actions_cooldown = still


func _add_action_to_cooldown(action: CEAction) -> void:
	if action.cooldown != 0:
		actions_cooldown[action.id] = action.cooldown


## Counts a use of a limited action and retires it once spent.
func _register_action_use(action: CEAction) -> void:
	if action.max_uses == 0:
		return
	action_uses[action.id] = int(action_uses.get(action.id, 0)) + 1
	if int(action_uses[action.id]) < action.max_uses:
		return
	available_actions.erase(action)
	active_actions.erase(action)
	actions_cooldown.erase(action.id)


## The execution pipeline: one action, with the powers chosen for it, a list
## of [member, effect] applied in that order.
func resolve_action(action: CEAction, powers: Array = []) -> void:
	started = true
	# Counted first, so its own message already includes it.
	turns_played += 1

	# Always reassigned, so a silent action does not leave the last turn's text.
	messages_to_show = null if action.message == null \
		else fill_text_variables(CEMessages.process(action.message, all_current_tags(), party_stats, data.game))

	apply_progress(action.progress)
	if action.reset_stats:
		_reset_resettable_stats()
	for effect: CEStatEffect in action.stat_effects:
		apply_stat_effect(effect)

	for chosen: Array in powers:
		_apply_power_effect(chosen[1], chosen[0])

	_apply_tag_modifiers(_applicable_tag_modifiers(action.tag_effects))

	for tag: int in action.granted_tags:
		add_tag(tag)
	for tag: int in action.removed_tags:
		remove_tag(tag)

	_advance_cooldown()
	_add_action_to_cooldown(action)
	_register_action_use(action)

	for locked_id: int in action.lock_actions:
		var locked := data.action(locked_id)
		available_actions.erase(locked)
		active_actions.erase(locked)
	for unlocked_id: int in action.unlock_actions:
		_add_available_action(data.action(unlocked_id))

	_handle_obstacles(action.activated_obstacles, action.deactivated_obstacles)
	# After the obstacles, so the next menu reflects what they changed.
	check_and_activate_actions()
	check_for_defeat()


func check_for_defeat() -> void:
	if challenge == null:
		return
	var conditions := challenge.defeat_conditions
	if conditions == null:
		# What a challenge without any reads (new DefeatConditions()).
		conditions = CEDefeatConditions.new()
		conditions.any_stat_down = true
		conditions.no_more_actions = true
		conditions.turn_limit_outcome = CEDefeatConditions.OUTCOME_DEFEAT

	if current_progress >= challenge.base_difficulty:
		completed = true

	var out_of_turns: bool = conditions.turn_limit != null and turns_played >= int(conditions.turn_limit)
	if out_of_turns and conditions.turn_limit_outcome == CEDefeatConditions.OUTCOME_VICTORY:
		completed = true

	if not conditions.lose_on_win and completed:
		return

	var is_dead := false
	# World and interactable stats describe the world, not the party.
	var condition_stats: Array[CEStatValue] = []
	for value: CEStatValue in party_stats:
		var type := data.stat(value.stat).type
		if type != CEStat.TYPE_WORLD and type != CEStat.TYPE_INTERACTABLE:
			condition_stats.append(value)

	if conditions.any_stat_down:
		for value: CEStatValue in condition_stats:
			if value.value <= 0:
				is_dead = true
				break

	if not is_dead:
		for stat_id: int in conditions.critical_stats:
			var value := party_stat(stat_id)
			if value != null and value.value <= 0:
				is_dead = true
				break

	if not is_dead and conditions.all_stats_down and not condition_stats.is_empty():
		var all_down := true
		for value: CEStatValue in condition_stats:
			if value.value > 0:
				all_down = false
				break
		if all_down:
			is_dead = true

	if not is_dead and out_of_turns and conditions.turn_limit_outcome == CEDefeatConditions.OUTCOME_DEFEAT:
		is_dead = true

	if not is_dead and active_actions.is_empty():
		if conditions.no_more_actions:
			is_dead = true
		else:
			completed = true

	if is_dead:
		dead = true


# --- Resolution ---------------------------------------------------------------

## The loot bundles this run's outcome earned, in application order: from
## what it applied once finished, else victory then defeat, gates permitting.
func applicable_loot() -> Array[CELoot]:
	var bundles: Array[CELoot] = []
	if challenge == null:
		return bundles
	if finished:
		for loot: CELoot in [challenge.victory_loot, challenge.defeat_loot]:
			if loot != null and earned_loot.has(loot):
				bundles.append(loot)
		return bundles
	var candidates: Array[CELoot] = []
	if completed:
		candidates.append(challenge.victory_loot)
	if dead:
		candidates.append(challenge.defeat_loot)
	var tags := all_current_tags()
	for loot: CELoot in candidates:
		# The export writes an empty bundle as null.
		if loot != null and CEPrerequisites.gate(loot.prerequisite, party_stats, tags):
			bundles.append(loot)
	return bundles


## The resolution pipeline: folds the run into its world once.
func finish_challenge() -> void:
	if finished:
		return

	for loot: CELoot in applicable_loot():
		earned_loot.append(loot)
		for effect: CEStatEffect in loot.stat_effects:
			apply_stat_effect(effect)
		for tag: int in loot.granted_tags:
			add_tag(tag)
		for tag: int in loot.removed_tags:
			remove_tag(tag)

	var the_party := party()
	var initial_tags := the_party.all_resource_tags(data)
	for tag: int in current_resource_tags:
		if not initial_tags.has(tag):
			the_party.add_resource_tag(tag, data)
	for tag: int in initial_tags:
		if not current_resource_tags.has(tag):
			the_party.remove_resource_tag_from_full_party(tag)

	the_party.location = current_location

	# Story beats belong to the world, whoever earned them.
	for tag: int in earned_story_tags:
		world.add_story_tag(tag)

	# The toll: what the members had before the run, by stat.
	var initial_totals := {}
	for member: CECharacterState in the_party.members:
		for status: CEStatValue in member.current_status:
			initial_totals[status.stat] = int(initial_totals.get(status.stat, 0)) + status.value

	for pooled: CEStatValue in party_stats:
		var stat := data.stat(pooled.stat)
		if stat.type == CEStat.TYPE_WORLD:
			world.get_or_create_world_stat(stat.id).value = pooled.value
			continue
		if stat.type == CEStat.TYPE_INTERACTABLE:
			_return_interactable_stat(pooled)
			continue
		if stat.type == CEStat.TYPE_PARTY:
			var own := CEStatValue.find(the_party.party_stats, stat.id)
			if own != null:
				own.value = pooled.value
			continue

		var delta := pooled.value - (int(initial_totals.get(stat.id, 0)) + _base_stat_effect())
		if delta == 0:
			continue

		# The members who hold the stat, in party order, and what each can take.
		var holders := []
		var weights: Array[int] = []
		for member: CECharacterState in the_party.members:
			var status := CEStatValue.find(member.current_status, stat.id)
			if status == null:
				continue
			var base: Variant = member.base_stat_value(stat.id, data)
			holders.append([status, base])
			if delta < 0:
				weights.append(maxi(0, status.value))
			elif stat.maximum_mode == CEStat.MAX_BASE and base != null:
				weights.append(maxi(0, int(base) - status.value))
			else:
				weights.append(1)

		var shares := CEPlaythrough.split_by_largest_remainder(delta, weights)
		for i: int in shares.size():
			var status: CEStatValue = holders[i][0]
			status.apply(shares[i])
			status.value = CEPlaythrough.clamp_stat(stat, status.value, holders[i][1])

	finished = true


## Writes an interactable stat back to the interactable the run was entered
## through, as is. Only a value the run actually changed is written: an
## untouched interactable keeps reading its template (copy-on-write).
func _return_interactable_stat(pooled: CEStatValue) -> void:
	if interactable == null:
		return
	var current := interactable_state().stat(pooled.stat)
	if current != null and current.value == pooled.value:
		return
	world.get_or_create_interactable_state(interactable, interactable_instance_key).get_or_create_stat(pooled.stat).value = pooled.value


## Whole shares of [param total] proportional to [param weights], adding up
## to it exactly: whole parts first, the rest one by one to the largest
## remainders (ties to the earlier). Even when every weight is zero.
static func split_by_largest_remainder(total: int, weights: Array[int]) -> Array[int]:
	if weights.is_empty():
		return [] as Array[int]
	var sum := 0
	for weight: int in weights:
		sum += weight
	if sum <= 0:
		var even: Array[int] = []
		for i: int in weights.size():
			even.append(1)
		weights = even
		sum = weights.size()
	var magnitude := absi(total)
	var sign_of := -1 if total < 0 else 1
	var shares: Array[int] = []
	var remainders: Array[int] = []
	var given := 0
	for weight: int in weights:
		@warning_ignore("integer_division")
		shares.append(magnitude * weight / sum)
		remainders.append((magnitude * weight) % sum)
		given += shares[-1]
	var order: Array[int] = []
	for i: int in weights.size():
		order.append(i)
	# A total order (remainder down, index up), so sort_custom's instability cannot show.
	order.sort_custom(func(a: int, b: int) -> bool: return remainders[a] > remainders[b] or (remainders[a] == remainders[b] and a < b))
	for k: int in mini(magnitude - given, order.size()):
		shares[order[k]] += 1
	var signed: Array[int] = []
	for share: int in shares:
		signed.append(sign_of * share)
	return signed


# --- Messages -----------------------------------------------------------------

## The challenge's situation as it reads now, variables filled.
func situation_messages() -> Array[Dictionary]:
	if challenge == null or challenge.situation == null:
		return []
	return fill_text_variables(CEMessages.process(challenge.situation, all_current_tags(), party_stats, data.game))


func fill_text_variables(messages: Array[Dictionary], speaker: CECharacterState = null) -> Array[Dictionary]:
	return CETextVariables.new(self, speaker).fill_messages(messages)


func _append_messages(messages: Array[Dictionary]) -> void:
	var all: Array[Dictionary] = []
	if messages_to_show != null:
		all.append_array(messages_to_show)
	all.append_array(messages)
	messages_to_show = all


## How many turns are left before the turn limit, or null without one.
func turns_left() -> Variant:
	var limit: Variant = null if challenge == null or challenge.defeat_conditions == null else challenge.defeat_conditions.turn_limit
	return null if limit == null else maxi(0, int(limit) - turns_played)
