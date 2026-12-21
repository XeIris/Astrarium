// M104's 20 pc dust layer needs finer sampling across the bulge.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front;

#define NO_LOCAL_GRID
#define DUST_RING
#include "res://shaders/galaxy/galaxy_glow.gdshaderinc"
