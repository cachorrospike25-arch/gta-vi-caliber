extends MissionStep
## Teaches a control: done when the input action is pressed. Data: action,
## or any (list of actions). seconds: also passes by itself after a while,
## so a player with another controller layout is never locked.


func _tick(_delta: float) -> void:
	var actions: Array = data.get("any", [data["action"]])
	for action: StringName in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			done()
	if clock > float(data.get("seconds", 45.0)):
		done()
