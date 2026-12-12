// The Milky Way's glow (galaxy_glow.gdshader) in the Sun's fade zone: shells, 3D dust grid and catalogue map.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front;

#define LOCAL_DUST
#define NO_ISM
#define CAT_MAP
#define ANALYTIC_DISC
#include "res://shaders/galaxy/galaxy_glow.gdshaderinc"
