class_name ArrivalPoint
extends Marker2D
## Where the leader appears on walking into the room: from the location
## named here (by its slug: "arriving from the hall, appear here"), or, with
## none named, whenever no other point fits (the room's default spawn, and
## the start of a new world).

## The location (tag) slug the party arrives from. Empty: the default point.
@export var from_location := ""
