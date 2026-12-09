class_name CEWorldEffect
extends RefCounted
## One change of a world event. Every type's fields live here, read from the
## export's tagged union; a field a type does not have keeps its default.
## See CEWorldEvents for what each type does.

const SET_ACTIVE_PARTY := "set_active_party"
const ADD_PARTY_MEMBER := "add_party_member"
const REMOVE_PARTY_MEMBER := "remove_party_member"
const PARTY_ROSTER := "party_roster"
const ADD_SPECIAL_POWER := "add_special_power"
const REMOVE_SPECIAL_POWER := "remove_special_power"
const EQUIP_MANAGER := "equip_manager"
const TRIGGER_CHALLENGE := "trigger_challenge"
const TAG_CHANGE := "tag_change"
const STAT_EFFECT := "stat_effect"
const MESSAGE := "message"
const SET_TEXT := "set_text"
const RESET_POPULATION := "reset_population"

const OVER_CAPACITY_PROMPT_REMOVAL := 0
const OVER_CAPACITY_ALLOW_OVERFLOW := 1
const OVER_CAPACITY_REJECT := 2

## Where the roster's candidates come from.
const POOL_SOURCE_SPECIFIC := 0 ## pool_characters
const POOL_SOURCE_FROM_PARTY := 1 ## the members of pool_party
const POOL_SOURCE_ALL_WORLD := 2 ## every character in the world

## Whose packs the equipment screen draws powers from.
const POWER_POOL_CHAR_INVENTORY := 0 ## each character's own
const POWER_POOL_PARTY_INVENTORY := 1 ## every managed character's

const REACH_THIS := "this"
const REACH_HERE := "here"
const REACH_EVERYWHERE := "everywhere"

const MODE_INPUT := "input"
const MODE_FIXED := "fixed"

var id: int
var type: String
var display_priority: int
## Checked right before it runs, against the active party; unmet, it is skipped.
var prerequisite: CEPrerequisite
## Told once the event is over, if it applied (set_text in input mode asks it instead).
var message: CEMessage

# Parties and characters (template ids; NONE: the active party).
var target_party: int = ChallengeEngine.NONE
var target_character: int = ChallengeEngine.NONE
var characters: Array[int] = []
var candidate_parties: Array[int] = []
var force_selection := false
var over_capacity_behaviour := OVER_CAPACITY_PROMPT_REMOVAL
# The roster screen.
var parties: Array[int] = []
var pool_source := 0
var pool_party: int = ChallengeEngine.NONE
var pool_characters: Array[int] = []
var allow_rebalance := false
var min_members: Variant = null
var max_members: Variant = null
## [{character, party}]
var locked_placements: Array[Dictionary] = []
# Powers and the equipment screen.
var power: int = ChallengeEngine.NONE
var auto_equip := false
var character_pool: Array[int] = []
var slots: Array[int] = []
var power_pool_source := 0
var max_changes: Variant = null
# A challenge to enter.
var challenge: int = ChallengeEngine.NONE
var interactable: int = ChallengeEngine.NONE
var ignore_gating := false
var force_play := false
# Tags and stats, and the interactable they may change.
var granted_tags: Array[int] = []
var removed_tags: Array[int] = []
var stat_effects: Array[CEStatEffect] = []
## true/false brings an interactable target into the world or takes it out; null leaves it.
var interactable_active: Variant = null
var target_interactable: int = ChallengeEngine.NONE
var target_current_interactable := false
## null: the default for the target (see effective_reach()).
var target_reach: Variant = null
# Text.
var text_key := "name"
var mode := MODE_INPUT
var fixed_value: Variant = null
var max_length := 30
# A population to reset.
var target_place: int = ChallengeEngine.NONE
var target_current_place := false


static func from_dict(d: Dictionary) -> CEWorldEffect:
	var e := CEWorldEffect.new()
	e.id = int(d["id"])
	e.type = CEJson.to_str(d["type"])
	e.display_priority = int(d["displayPriority"])
	e.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	e.message = CEMessage.from_value(d["message"])
	e.target_party = CEJson.to_int(d.get("targetParty"))
	e.target_character = CEJson.to_int(d.get("targetCharacter"))
	e.characters = CEJson.ids(d.get("characters", []))
	e.candidate_parties = CEJson.ids(d.get("candidateParties", []))
	e.force_selection = d.get("forceSelection", false)
	e.over_capacity_behaviour = int(d.get("overCapacityBehaviour", 0))
	e.parties = CEJson.ids(d.get("parties", []))
	e.pool_source = int(d.get("poolSource", 0))
	e.pool_party = CEJson.to_int(d.get("poolParty"))
	e.pool_characters = CEJson.ids(d.get("poolCharacters", []))
	e.allow_rebalance = d.get("allowRebalance", false)
	e.min_members = CEJson.int_or_null(d.get("minMembers"))
	e.max_members = CEJson.int_or_null(d.get("maxMembers"))
	for lock: Dictionary in d.get("lockedPlacements", []):
		e.locked_placements.append({"character": CEJson.to_int(lock["character"]), "party": CEJson.to_int(lock["party"])})
	e.power = CEJson.to_int(d.get("power"))
	e.auto_equip = d.get("autoEquip", false)
	e.character_pool = CEJson.ids(d.get("characterPool", []))
	e.slots = CEJson.ids(d.get("slots", []))
	e.power_pool_source = int(d.get("powerPoolSource", 0))
	e.max_changes = CEJson.int_or_null(d.get("maxChanges"))
	e.challenge = CEJson.to_int(d.get("challenge"))
	e.interactable = CEJson.to_int(d.get("interactable"))
	e.ignore_gating = d.get("ignoreGating", false)
	e.force_play = d.get("forcePlay", false)
	e.granted_tags = CEJson.ids(d.get("grantedTags", []))
	e.removed_tags = CEJson.ids(d.get("removedTags", []))
	e.stat_effects = CEStatEffect.list(d.get("statEffects", []))
	e.interactable_active = d.get("interactableActive")
	e.target_interactable = CEJson.to_int(d.get("targetInteractable"))
	e.target_current_interactable = d.get("targetCurrentInteractable", false)
	e.target_reach = d.get("targetReach")
	e.text_key = CEJson.to_str(d.get("textKey", "name"))
	e.mode = CEJson.to_str(d.get("mode", MODE_INPUT))
	e.fixed_value = d.get("fixedValue")
	e.max_length = int(d.get("maxLength", 30))
	e.target_place = CEJson.to_int(d.get("targetPlace"))
	e.target_current_place = d.get("targetCurrentPlace", false)
	return e


## Whether it changes an interactable too.
func has_interactable_target() -> bool:
	return target_interactable != ChallengeEngine.NONE or target_current_interactable


## How many instances it reaches: a named interactable everywhere (or here,
## when asked), the current one only itself unless the reach says otherwise.
func effective_reach() -> String:
	if target_interactable != ChallengeEngine.NONE:
		return REACH_HERE if target_reach == REACH_HERE else REACH_EVERYWHERE
	return REACH_THIS if target_reach == null else str(target_reach)
