shader_type spatial;
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
// A plant from far off: one card that turns to the camera about its own upright, with its picture from
// the green_far tile. Instance custom data: which of the sixteen pictures, and how near (m) the model takes over.
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
uniform sampler2D weave : filter_linear_mipmap, repeat_disable;
global uniform vec4 crescent_rain;
varying vec3 east;
varying vec3 upward;
varying vec3 hither;
varying vec2 at;
varying vec2 cell;

void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 up = MODEL_MATRIX[1].xyz/tall;
	vec3 to = CAMERA_POSITION_WORLD-root;
	vec3 side = normalize(cross(up,to));
	VERTEX = root+side*(UV.x-.5)*length(MODEL_MATRIX[0].xyz)+up*(1.-UV.y)*tall;
	if(distance(CAMERA_POSITION_WORLD,root+up*tall*.46)<INSTANCE_CUSTOM.y-1.) VERTEX = root;
	east = (VIEW_MATRIX*vec4(side,0.)).xyz;
	upward = (VIEW_MATRIX*vec4(up,0.)).xyz;
	hither = (VIEW_MATRIX*vec4(cross(side,up),0.)).xyz;
	NORMAL = up;
	cell = vec2(mod(INSTANCE_CUSTOM.x,4.),floor(INSTANCE_CUSTOM.x*.25+.01));
	at = UV;
}

void fragment(){
	// Neither off its own picture nor so coarse that the next one shows in it.
	vec2 u = (cell+clamp(at,.02,.985))*.25;
	float lod = min(textureQueryLod(skin,at*.25).x-.5,4.);
	vec4 c = textureLod(skin,u,lod);
	ALPHA = clamp(c.a*(1.+.10*max(lod,0.)),0.,1.)*step(.02,at.y);
	ALPHA_SCISSOR_THRESHOLD = .5;
	ALPHA_ANTIALIASING_EDGE = .4;
	ALPHA_TEXTURE_COORDINATE = u*vec2(textureSize(skin,0));
	vec3 k = textureLod(weave,u,lod).rgb;
	vec2 n = k.rg*2.-1.;
	ALBEDO = COLOR.rgb*c.rgb*2.;
	ALBEDO = mix(ALBEDO*(1.-.22*crescent_rain.x),vec3(.70,.74,.80),crescent_rain.w*(.35+.4*k.b));
	NORMAL = normalize(east*n.x+upward*n.y+hither*sqrt(max(1.-dot(n,n),.04)));
	ROUGHNESS = .8;
	// With any at all, the low sun behind it whitens every edge.
	SPECULAR = 0.;
	BACKLIGHT = COLOR.rgb*vec3(1.2,1.05,.6)*k.b;
}
