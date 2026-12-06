// Milky Way glow at the Sun (full local shell weight): shells + catalogue subtraction, no grid or ISM.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front;

#define LOCAL_DUST
#define NO_LOCAL_GRID
#define NO_ISM
#define CAT_MAP
#define ANALYTIC_DISC
#include "res://shaders/galaxy/galaxy_glow.gdshaderinc"
