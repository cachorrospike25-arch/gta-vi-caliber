extends RefCounted
## Waves: calm on average, same formula every time, none on dry land.


func test_no_water_in_town() -> bool:
	return WaterSurface.height_at(0.0, 700.0) == -INF and not WaterSurface.is_water(0.0, 700.0)


func test_sea_moves_around_its_level() -> bool:
	var total := 0.0
	var highest := 0.0
	for i in 400:
		var height := WaterSurface.height_at(i * 7.3, 3600.0, i * 0.37)
		total += height
		highest = maxf(highest, absf(height))
	return absf(total / 400.0) < 0.05 and highest > 0.05 and highest < 1.5


func test_normal_matches_height() -> bool:
	var step := 0.05
	var rise := WaterSurface.height_at(10.0 + step, 3600.0, 4.0)
	rise -= WaterSurface.height_at(10.0 - step, 3600.0, 4.0)
	var normal := WaterSurface.normal_at(10.0, 3600.0, 4.0)
	return absf(-normal.x / normal.y - rise / (2.0 * step)) < 0.01


func test_lake_has_its_own_level() -> bool:
	var center := MapLayout.LAKE_CENTER
	var height := WaterSurface.height_at(center.x, center.y)
	return (
		absf(height - MapLayout.LAKE_LEVEL) < 0.3
		and WaterSurface.depth_at(center.x, center.y) > 5.0
	)


func test_disc_is_closed() -> bool:
	var mesh := Ocean.disc(8, 12, 1.0, 100.0)
	var arrays := mesh.surface_get_arrays(0)
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		if index >= count:
			return false
	return count == 1 + 8 * 12
