shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back, shadows_disabled;

#define FAR
#include "terrain.gdshaderinc"
