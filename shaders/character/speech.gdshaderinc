// The lip opening is in the portrait drawing plane, with the actual
// tooth arch, tongue and dark lining recessed behind the skin.
uniform bool speaking;
uniform vec4 diction;
uniform float jaw;
uniform vec2 cheek_lift;
uniform vec2 brow_lift;

float mouth_width(){
	return 23.9+2.*smile+4.7*max(0.,diction.y)-14.3*max(0.,-diction.y)-2.4*diction.x;
}

vec3 mouth_edges(float horizontal){
	float x=abs(horizontal);
	float roundness=max(0.,-diction.y);
	float spread=max(0.,diction.y);
	float width=mouth_width();
	float u=min(x/width,1.);
	float lift=horizontal>0.?corners.x:corners.y;
	float line=68.+1.75*jaw+.45*roundness;
	float arc=(2.85+smile*3.85+spread)*(1.-roundness);
	line-=mix(arc,1.3*smile+.35*spread,diction.x)*pow(u,2.65);
	line-=4.6*lift*smoothstep(.04,.95,u);
	line+=(.39*sin(horizontal/width*3.14159+.3)+.27*sin(9.42478*u))*(1.-.85*roundness);
	float arch=pow(max(.00001,1.-u*u),mix(1.18-.37*diction.x,.52,roundness));
	float top=line-arch*(4.1*diction.x+1.95*diction.z);
	float bottom=line+arch*(12.2*diction.x+roundness*1.8*smoothstep(0.,.1,diction.x));
	return vec3(width,top,bottom);
}

void lip_return(inout vec3 pos, vec2 uv){
	float side=step(68.,pos.y);
	float x=(2.*uv.x-1.)*mouth_width();
	vec3 bounds=mouth_edges(x);
	float y=mix(bounds.y,bounds.z,side);
	// The inner lip wraps back to meet the tooth arch. Its front edge
	// sits just below the skin even when the corners pull outwards.
	float z=110.6-.012*x*x-.57*max(y-70.,0.);
	z+=2.8*max(0.,-diction.y);
	pos=vec3(x*(1.-.11*uv.y),y+(2.*side-1.)*uv.y*3.,mix(z,91.,uv.y));
}

void articulate(inout vec3 pos,float closed){
	float cheek=pos.x>0.?cheek_lift.x:cheek_lift.y;
	float x=abs(pos.x);
	if(part==17){
		float hinge=jaw*smoothstep(51.,94.,pos.y);
		pos.y+=11.4*hinge;
		pos.z-=3.8*hinge;
	}else if(part==18){
		pos.y-=2.9*max(0.,-diction.y);
	}else if(part==19){
		pos.y+=jaw*8.;
	}else if(part==8){
		float raise=pos.x>0.?brow_lift.x:brow_lift.y;
		float arch=raise*4.8*spot(vec2(x-38.,0.),vec2(32.,1.));
		pos.y-=arch;
		pos.z+=max(0.,arch*.42);
	}else if(part==1 || part==12 || part==16){
		float front=smoothstep(44.,88.,pos.z);
		float sclera=spot(vec2(x-54.,pos.y-9.),vec2(20.,8.));
		pos.y-=front*cheek*1.85*sclera*smoothstep(1.,6.,pos.y)*(1.-closed);
		if(part==1){
			float pad=front*spot(vec2(x-50.,pos.y-31.),vec2(26.,18.));
			pos.y-=pad*cheek*4.8;
			pos.z+=pad*cheek*2.4;
			float hinge=jaw*smoothstep(51.,94.,pos.y)*smoothstep(-32.,81.,pos.z);
			pos.y+=11.4*hinge;
			pos.z-=3.8*hinge;
			pos.z+=front*3.2*max(0.,-diction.y)*spot(vec2(x,pos.y-69.),vec2(16.,9.));
		}
	}
}

vec4 speaking_lips(vec3 skin,vec3 pos){
	vec3 aperture=mouth_edges(pos.x);
	float x=abs(pos.x),width=aperture.x;
	float top=aperture.y,bottom=aperture.z;
	float u=min(x/width,1.);
	float outside=max(top-pos.y,pos.y-bottom);
	float fade=1.-smoothstep(.76,1.03,x/width);
	float rim=spot(vec2(max(0.,outside),0.),vec2(3.7,1.))*fade;
	skin=mix(skin,vec3(.812,.339,.287),rim*.51);
	skin-=vec3(.07,.10,.085)*spot(vec2(pos.x,pos.y-bottom-6.7),vec2(9.,1.9));
	skin+=vec3(.075,.146,.135)*spot(vec2(pos.x+2.,pos.y-bottom-3.),vec2(4.2,.59));
	float stroke=(1.-smoothstep(.68,.995,u))*.49+.53*band(u-.887,.01,.15);
	stroke*=1.-.29*diction.x;
	float ink=1.-smoothstep(stroke*.51,stroke+.24,abs(outside));
	ink*=1.-smoothstep(.95,1.02,x/width);
	vec3 tint=mix(skin,mix(vec3(.29,.109,.129),vec3(.71,.31,.28),.62*band(u-.41,.05,.28)),ink);
	return vec4(tint,max(outside,x-width));
}
