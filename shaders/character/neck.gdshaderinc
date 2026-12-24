// In eye-relative drawing coordinates the cast starts below the chin
// and retreats towards the ears. Keep the neck tied to the face palette.
vec3 neck_color(vec3 p, vec3 toward, float diffuse, bool cel){
	float edge=137.-16.*toward.y-.42*p.x*toward.x-.006*p.x*p.x;
	float width=cel ? 3. : 12.;
	float light=smoothstep(edge-width,edge+width,p.y);
	float fill=smoothstep(-.55,.78,diffuse);
	vec3 shade=mix(vec3(.780,.503,.455),vec3(.880,.606,.530),fill);
	vec3 skin=mix(vec3(.872,.640,.585),vec3(1.,.840,.748),fill);
	return mix(shade,skin,light);
}
