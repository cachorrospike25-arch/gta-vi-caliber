shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

#define INSTANCED
#define SIGNAL
#include "surface.gdshaderinc"
