extends MissionStep
## Only actions ("do"), optionally after a pause of `wait` seconds.


func _tick(_delta: float) -> void:
	if clock >= float(data.get("wait", 0.0)):
		done()
