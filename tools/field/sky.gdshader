shader_type sky;

float hash(vec2 p){
	vec3 a=fract(p.xyx*vec3(.1031,.103,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}

void sky(){
	vec3 d=EYEDIR;
	float h=max(0.,d.y);
	vec3 haze=vec3(1.15,.84,.61);
	vec3 sky=mix(haze,vec3(.205,.50,.85),smoothstep(-.08,.165,h));
	sky=mix(sky,vec3(.026,.12,.369),smoothstep(.09,.72,h));
	vec3 light=normalize(vec3(-.55,.42,.94));
	float glow=clamp(dot(d,light),0.,1.);
	sky+=vec3(1.,.8,.52)*(.54*pow(glow,12.)+3.*pow(glow,375.)+5.*smoothstep(.99981,.99986,glow));
	vec3 moon=normalize(vec3(.31,.31,.95));
	vec3 v=(d-moon)*13.;
	float r=length(v);
	vec3 normal=normalize(v-moon*sqrt(max(0.,1.-r*r)));
	float phase=smoothstep(-.12,.05,dot(normal,normalize(vec3(-.54,.98,.08))));
	sky=mix(sky,sky*.8+phase*vec3(.68,.73,.74)*(.77+.23*noise(v.xy*7.)),1.-smoothstep(.98,1.,r));
	vec2 p = d.xz*vec2(2.1,4.2)/(h+.028);
	float wisps=noise(p)*.57+noise(p*2.18)*.27+noise(p*5.21)*.11+noise(p*12.7)*.05;
	sky=mix(sky,vec3(1.02,.98,.972),smoothstep(.43,.79,wisps)*smoothstep(.005,.16,h)*.84);
	COLOR=sky;
}
