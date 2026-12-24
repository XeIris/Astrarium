// What a campus surface is made of: a tile of colour, relief and roughness (made by
// model_sources/campus/surfaces.py) laid in metres, with worn edges and slow variation over it.
// COLOR.r is how open a point is, g how unworn, b the piece's own number (sim/expedition/masonry.gd).
uniform vec3 tint : source_color = vec3(.7);
// Colour over the tile's mean, halved: a ratio, so it is read as it is written and not as sRGB.
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
// How much of the tile's colour shows, its relief, and how far its roughness swings.
uniform float depth = 1.6;
uniform float relief = 1.;
uniform float swing = 1.;
uniform float tile = 1.;
uniform float gloss = .6;
uniform float metal = 0.;
uniform float spec = .5;
// Edges: what shows where the finish has gone (a how much), and how smooth it is there.
uniform vec4 bare : source_color = vec4(.8,.8,.8,0.);
uniform float rubbed = .3;
// Slow change of tone over metres, from piece to piece, and the dirt that gathers low down in it.
uniform float drift = .05;
uniform float vary = .04;
uniform float grime = 0.;
varying vec3 turn;

// The interpolated normal is short where a bevel turns the corner.
float corner_(){
	return smoothstep(.985,.82,length(turn));
}

void lay(vec2 uv, vec3 n, vec3 t, vec3 b, vec4 c, out vec3 albedo, out float rough, out vec3 normal, out float slow){
	vec2 q = uv/tile;
	vec3 colour = texture(skin,q).rgb*2.;
	vec3 r = texture(weave,q).rgb;
	// The same tile, large, breaks up its own repeat.
	slow = texture(weave,q.yx*.173+.31).b+texture(weave,q*.061+.17).b-1.;
	albedo = tint*max(mix(vec3(1.),colour,depth),0.)*(1.+drift*2.*slow)*(1.+vary*(2.*c.b-1.));
	rough = gloss+swing*(r.b-.5)+.25*drift*slow;
	albedo *= 1.-grime*smoothstep(-.10,.22,slow);
	rough += .5*grime*smoothstep(-.10,.22,slow);
	vec2 k = (r.xy*2.-1.)*relief;
	normal = normalize(n+t*k.x+b*k.y);
}
