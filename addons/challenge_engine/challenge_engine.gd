class_name ChallengeEngine
extends RefCounted
## The port of the backend's challenge engine: what it implements, and the
## constants every part shares. See docs/ARCHITECTURE.md.

## The export format this port reads (the backend's GameExporter::FORMAT_VERSION).
const FORMAT_VERSION := 1

## The engine behaviour this port implements (GameExporter::RULES_VERSION).
const RULES_VERSION := 1

## A reference to nothing. Export ids start at 1.
const NONE := 0
