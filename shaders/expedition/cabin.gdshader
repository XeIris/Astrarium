shader_type spatial;
// The campus haze samples the sky at every pixel, and there is none across a closed car.
render_mode fog_disabled, diffuse_lambert;
#include "cabin.gdshaderinc"
