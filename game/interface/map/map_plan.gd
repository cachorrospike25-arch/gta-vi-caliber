class_name MapPlan
extends Resource
## Block and building footprints of the chart as ready-made 2D meshes, one per
## 1024 m cell so off-screen cells are culled. Vertices are world metres
## (x east, y south). Baked by tools/interface/build_map_plan.gd.

@export var chunks: Array[ArrayMesh] = []
