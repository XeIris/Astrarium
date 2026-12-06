// Map-based disc galaxy glow (M51, M33, LMC): uArmMap disc/dust/young + ISM, no analytic disc or solar dust.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front;

#define NO_LOCAL_GRID
#define MAP_DISC
#include "res://shaders/galaxy/galaxy_glow.gdshaderinc"
