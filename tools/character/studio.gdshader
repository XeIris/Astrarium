shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int kind;
uniform float blink;
uniform float sway;
uniform float length_offset;
uniform vec3 hair : source_color = vec3(0.12,0.13,0.21);
uniform vec3 iris : source_color = vec3(1.,0.56,0.12);
varying vec3 rest;

void vertex(){
	rest = vec3(UV2,VERTEX.z * 1000.0);
	if(kind==2){
		float end = 1.-smoothstep(1430.,1570.,rest.y);
		VERTEX.y += end*length_offset;
		VERTEX.x += end*sway;
	}
	if (kind==3 || kind==6){
		VERTEX.y += (1.556 + 0.000004*pow(abs(abs(rest.x)-42.),2.) - rest.y*0.001)*blink*(kind==6 ? .89 : 1.);
	}
}

float spot(vec2 p,float r){
	return 1.-smoothstep(r-0.035,r+0.035,length(p));
}

void fragment(){
	vec3 n = normalize(NORMAL);
	if(dot(n,VIEW)<0.) n = -n;
	float light = dot(n,normalize(vec3(-0.48,0.55,0.73)));
	float edge = pow(clamp(1.-dot(n,VIEW),0.,1.),3.);
	vec3 gold = vec3(1.,0.54,0.24);
	float sun = pow(max(dot(n,normalize(vec3(0.76,0.29,-0.57))),0.),3.);
	vec3 ink = pow(COLOR.rgb,vec3(2.2));
	vec3 color = ink*(0.55+0.27*smoothstep(0.04,0.12,light)+0.22*light);
	if(kind==1){
		vec2 d = vec2((abs(rest.x)-54.)/30.,(rest.y-1540.)/14.);
		float cheek = exp(-dot(d,d))*step(45.,rest.z);
		color = ink * mix(vec3(0.82,0.55,0.54),vec3(1.04,0.99,0.94),smoothstep(-0.32,0.13,light));
		color = mix(color,vec3(1.,0.28,0.24),0.30*cheek);
		color *= mix(vec3(0.75,0.52,0.54),vec3(1.),smoothstep(1440.,1480.,rest.y));
		color *= 1.0-0.18*smoothstep(1567.,1615.,rest.y);
	} else if(kind==2){
		float h = (rest.y-1645.)/14. + 0.46*sin(rest.x*0.075) + 0.16*sin(rest.x*0.49);
		float shine = exp(-h*h)*smoothstep(0.14,0.65,light);
		float fiber = 0.94+0.045*sin(42.*UV.x)+0.015*sin(170.*UV.x);
		color = hair*(0.32+0.78*smoothstep(0.12,0.23,light)+0.32*light)*fiber*COLOR.r;
		color += vec3(0.07,0.095,0.16)*(shine+edge*0.33)*COLOR.r;
		color += gold*sun*0.48;
	} else if(kind==3){
		vec2 p = vec2((abs(rest.x)-40.)/13.8,(rest.y-1566.)/16.2);
		float r = length(p);
		float above = smoothstep(0.0,0.64,p.y);
		vec3 lens = mix(iris*1.45,iris*0.12,smoothstep(-0.86,0.42,p.y));
		lens += iris*0.19*pow(abs(sin(atan(p.y,p.x)*22.)),6.)*smoothstep(0.48,0.85,r);
		lens = mix(lens,vec3(0.046,0.012,0.017),smoothstep(0.76,0.98,r));
		lens = mix(lens,vec3(0.018,0.006,0.014),spot(p*vec2(1.22,0.9),0.44));
		lens += vec3(0.06,0.045,0.08)*above;
		lens += vec3(1.0,0.96,0.8)*spot(p-vec2(-0.38*sign(rest.x),0.35),0.169);
		lens += vec3(1.0,0.93,0.64)*spot(p-vec2(0.48*sign(rest.x),-0.43),0.09);
		color = mix(mix(vec3(1.0,0.92,0.83),vec3(0.58,0.47,0.50),smoothstep(0.65,0.83,UV.y)),lens,spot(p,1.0));
	} else if(kind==4 || kind==6){
		color = ink;
	} else if(kind==5){
		color += vec3(0.7)*pow(max(0.,light),10.);
	}
	if(kind==0){
		float warp = sin(2.17*rest.y)*sin(2.21*rest.x);
		float weave = .93+.04*warp;
		color *= mix(weave, .95, smoothstep(0.55,1.6,fwidth(rest.y)));
		color *= 1.-.16*smoothstep(1290.,1372.,rest.y)*(1.-smoothstep(61.,123.,abs(rest.x)));
	}
	if(kind==0 || kind==5){
		color += vec3(0.14,0.18,0.25)*edge;
		color += gold*sun*0.67;
	}
	ALBEDO = color;
}
