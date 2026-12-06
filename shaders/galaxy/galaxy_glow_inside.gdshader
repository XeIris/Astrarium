// Milky Way glow inside the disc away from the Sun: solar 3D dust grid only, no ISM.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front;

#define NO_ISM
#define ANALYTIC_DISC
#include "res://shaders/galaxy/galaxy_glow.gdshaderinc"
