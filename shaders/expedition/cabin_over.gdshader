shader_type spatial;
// The ceiling: walls that face down, where the sun never reaches and need not look for its shadow.
render_mode shadows_disabled, ambient_light_disabled, fog_disabled, diffuse_lambert;
#define FILLED
#include "cabin.gdshaderinc"
