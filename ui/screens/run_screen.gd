class_name RunScreen
extends GameScreen
## A screen about the current run: a challenge stage, the results. Parts
## placed anywhere under it draw from the run, and redraw when it emits
## [signal refreshed]. The screen stays up for as long as the run does, so
## what a scene animates or keeps survives the steps.

## The run moved on: every part redraws.
signal refreshed


func run() -> CEPlaythrough:
	return flow.run()


func refresh() -> bool:
	refreshed.emit()
	return true


## Wires a part to the run screen it sits under: draws it now and after every
## refresh. Returns the screen, or null outside one (then the part stays as
## laid out in the editor).
static func attach(part: Node, update: Callable) -> RunScreen:
	var screen := GameScreen.of(part) as RunScreen
	if screen == null or screen.flow == null:
		return null
	screen.refreshed.connect(update)
	update.call()
	return screen
