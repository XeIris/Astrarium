// How a surface in the assembly hall takes a light: as others do, but the sun by way of an opening.
void light(){
	float in_ = LIGHT_IS_DIRECTIONAL ? way_out(at_,normalize(mat3(INV_VIEW_MATRIX)*LIGHT)) : 1.;
	float nl = max(dot(NORMAL,LIGHT),0.);
	vec3 got = LIGHT_COLOR*ATTENUATION*in_*nl;
	DIFFUSE_LIGHT += got/PI;
	vec3 c = cross(NORMAL,normalize(LIGHT+VIEW));
	float a = max(ROUGHNESS*ROUGHNESS,.02);
	SPECULAR_LIGHT += got*mix(vec3(.04),ALBEDO,METALLIC)*min(exp(-dot(c,c)/(a*a))/(PI*a*a),40.)*.25;
}
