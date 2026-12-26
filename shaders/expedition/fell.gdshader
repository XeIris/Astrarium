shader_type spatial;
// The top of the mountain: the island's own ground (land.gdshaderinc) with the wind's share taken off it, bents gone
// to straw and the rock coming through.
#define COUNTRY
varying vec4 cover;
varying float surf_;
#include "res://shaders/expedition/land.gdshaderinc"

void vertex(){
	p = VERTEX;
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up = NORMAL;
	float slow = textureLod(sward_weave,VERTEX.xz*.0061+.3,0.).b, mid = textureLod(sward_weave,VERTEX.zx*.023,0.).b;
	surf_ = 0.;
	cover = vec4(0.,.62+.8*(slow-.35),clamp(.20+2.2*(mid-.46)+1.3*(slow-.44)+2.6*(.97-NORMAL.y),0.,.88),0.);
}
