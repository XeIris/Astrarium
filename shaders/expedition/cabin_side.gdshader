shader_type spatial;
// The walls. Looking up the probe costs more than all else here, and a matte surface only takes its fill from it.
render_mode ambient_light_disabled, fog_disabled, diffuse_lambert;
#define FILLED
#include "cabin.gdshaderinc"
