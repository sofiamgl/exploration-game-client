## Why the engine refused an operation (the backend's Refusal enum). The
## values are part of the contract: a recorded playthrough expects them.
class_name CERefusal
extends RefCounted

const NO_WORLD := "no-world"
const UNKNOWN_PARTY := "unknown-party"
const UNKNOWN_CHALLENGE := "unknown-challenge"
const UNKNOWN_INTERACTABLE := "unknown-interactable"
const INTERACTABLE_UNAVAILABLE := "interactable-unavailable"
const CHALLENGE_UNAVAILABLE := "challenge-unavailable"
const RUN_FINISHED := "run-finished"
const RUN_IN_PROGRESS := "run-in-progress"
const RUN_FORCED := "run-forced"
const NO_CHALLENGE := "no-challenge"
const RUN_OVER := "run-over"
const RUN_NOT_OVER := "run-not-over"
const RUN_NOT_FINISHED := "run-not-finished"
const ACTION_UNAVAILABLE := "action-unavailable"
const POWER_NOT_OFFERED := "power-not-offered"
