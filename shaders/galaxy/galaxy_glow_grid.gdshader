// Milky Way glow seen from outside its layer, with the solar 3D dust grid.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front;

#define ANALYTIC_DISC
#include "res://shaders/galaxy/galaxy_glow.gdshaderinc"
