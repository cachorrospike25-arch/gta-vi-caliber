class_name MissionSteps
extends RefCounted
## Step type -> script. Adding a type: write missions/steps/step_x.gd, list
## it here with the data keys it needs, and the validator covers it.

const SCRIPTS: Dictionary = {
	&"talk": preload("res://missions/steps/step_talk.gd"),
	&"do": preload("res://missions/steps/step_do.gd"),
	&"go_to": preload("res://missions/steps/step_go_to.gd"),
	&"drive": preload("res://missions/steps/step_drive.gd"),
	&"deliver": preload("res://missions/steps/step_deliver.gd"),
	&"tail": preload("res://missions/steps/step_tail.gd"),
	&"chase": preload("res://missions/steps/step_chase.gd"),
	&"escape": preload("res://missions/steps/step_escape.gd"),
	&"collect": preload("res://missions/steps/step_collect.gd"),
	&"photo": preload("res://missions/steps/step_photo.gd"),
	&"clue": preload("res://missions/steps/step_clue.gd"),
	&"defend": preload("res://missions/steps/step_defend.gd"),
	&"defeat": preload("res://missions/steps/step_defeat.gd"),
	&"race": preload("res://missions/steps/step_race.gd"),
	&"dive": preload("res://missions/steps/step_dive.gd"),
	&"infiltrate": preload("res://missions/steps/step_infiltrate.gd"),
	&"use": preload("res://missions/steps/step_use.gd"),
	&"wait": preload("res://missions/steps/step_wait.gd"),
	&"escort": preload("res://missions/steps/step_escort.gd"),
	&"walk": preload("res://missions/steps/step_walk.gd"),
	&"press": preload("res://missions/steps/step_press.gd"),
	&"pickup": preload("res://missions/steps/step_pickup.gd"),
	&"dropoff": preload("res://missions/steps/step_dropoff.gd"),
	&"tow": preload("res://missions/steps/step_tow.gd"),
	&"custom": preload("res://missions/steps/step_custom.gd"),
}
## Data keys a step cannot work without.
const REQUIRED: Dictionary = {
	&"talk": ["scene"],
	&"do": ["do"],
	&"go_to": ["to", "text"],
	&"drive": ["to", "text"],
	&"deliver": ["to", "text", "vehicle"],
	&"tail": ["target", "route", "text"],
	&"chase": ["target", "route", "text"],
	&"escape": ["text"],
	&"collect": ["items", "text"],
	&"photo": ["subjects", "text"],
	&"clue": ["center", "clues", "text"],
	&"defend": ["center", "seconds", "text"],
	&"defeat": ["foes", "text"],
	&"race": ["gates", "text"],
	&"dive": ["points", "text"],
	&"infiltrate": ["to", "guards", "text"],
	&"use": ["at", "prompt", "text"],
	&"wait": ["until", "text"],
	&"escort": ["ward", "to", "text"],
	&"walk": ["leader", "route", "text"],
	&"press": ["action", "text"],
	&"pickup": ["who", "text"],
	&"dropoff": ["who", "to", "text"],
	&"tow": ["target", "to", "text"],
	&"custom": ["hook", "text"],
}


static func create(type: StringName) -> MissionStep:
	return (SCRIPTS[type] as GDScript).new()
