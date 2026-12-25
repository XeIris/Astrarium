shader_type spatial;
#include "res://shaders/expedition/land.gdshaderinc"

void vertex(){
	p = VERTEX;
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up = NORMAL;
}
