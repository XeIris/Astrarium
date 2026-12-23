// Movement of the cloth on top of the skeleton, shared by the cloth and its outline.
// Swing of the loose cloth in metres: hem, collar, two legs, two sleeves.
uniform vec3 drape[6];

// hang is the zone and how loose the cloth is there, 0 to 1.
vec3 swing(vec2 hang){
	return drape[int(hang.x+.5)]*hang.y;
}

// How tightly each knee, then each elbow, has folded, 0 to 1.
uniform float tight[4];

// Skinning alone leaves a tunnel in the crease of a deep bend and runs the
// layers on either side of it into each other. Fill the first and let each
// side of the second give way by half. at is the bind position as stored in
// the vertex color.
vec3 press(vec2 hang, vec3 at, vec3 normal){
	int zone = int(hang.x+.5);
	if(zone<2) return vec3(0.);
	bool knee = zone<4;
	float inner = knee ? smoothstep(-.015,.035,.5-at.b) : smoothstep(-.010,.030,at.b-.5);
	float along = abs(2.*at.r-(knee ? .508 : 1.100));
	float fill = (knee ? .016 : .006)*(1.-smoothstep(.015,.065,along));
	float give = (knee ? .010 : .015)*smoothstep(.035,.085,along)*(1.-smoothstep(.12,.22,along));
	return normalize(normal)*(fill-give)*inner*tight[zone-2];
}
