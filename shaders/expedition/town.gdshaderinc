// The streets and the ground of the towns (sim/expedition/towns.gd), painted on the island's own ground. Points are in the
// metres of the country's grid. `index` says which quarter a place is nearest to, `blocks` what each of its blocks' ground is.
uniform sampler2D town_index : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D town_blocks : hint_default_black, filter_nearest, repeat_disable;
uniform float town_step = 32.;
// Of each quarter: its middle and which way its streets run; its blocks and how far apart they are; where its blocks begin
// in the picture and which one that is; and how its streets are made.
uniform vec4 town_at[24];
uniform vec4 town_size[24];
uniform vec4 town_from[24];
uniform vec4 town_kind[24];
global uniform vec4 crescent_town;

float town_dice(vec2 q){
	vec3 a = fract(q.xyx*vec3(.1031,.103,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

int town_block(ivec2 cell, vec4 from, vec4 kind){
	ivec2 k = cell-ivec2(from.zw);
	if(k.x<0 || k.y<0 || k.x>=int(kind.z) || k.y>=int(kind.w)) return 0;
	return int(texelFetch(town_blocks,ivec2(from.xy)+k,0).r*255.+.5);
}

float town_band(float x, float half_, float w){
	return clamp((half_-abs(x))/max(w,1e-4)+.5,0.,1.);
}

// What a point of the grid is in a town: which quarter's, how far outside of its nearest block, what ground that one has and
// which it is, where the point is from its middle and how far past each of its edges. False where there is no town.
bool town_find(vec2 g, out int q, out float gap, out int ground, out vec2 cell, out vec2 in_, out vec2 e){
	gap = 1e5;
	ground = 0;
	cell = vec2(0.);
	in_ = vec2(0.);
	e = vec2(0.);
	q = int(texelFetch(town_index,clamp(ivec2(g/town_step),ivec2(0),textureSize(town_index,0)-1),0).r*255.+.5)-1;
	if(q<0 || q>=24) return false;
	vec4 a = town_at[q], s = town_size[q], from = town_from[q], kind = town_kind[q];
	vec2 d = g-a.xy;
	vec2 on = vec2(dot(d,a.zw),dot(d,vec2(-a.w,a.z)*kind.y));
	vec2 near = round(on/s.zw), f = on-near*s.zw;
	cell = near;
	for(int k = 0; k<4; k++){
		vec2 to = near+vec2(float(k&1),float(k>>1))*sign(f);
		int here = town_block(ivec2(to),from,kind);
		if(here==0) continue;
		vec2 out_ = abs(on-to*s.zw)-.5*s.xy;
		float away = max(out_.x,out_.y)<0. ? max(out_.x,out_.y) : length(max(out_,0.));
		if(away<gap){ gap = away; ground = here; e = out_; cell = to; }
	}
	in_ = on-cell*s.zw;
	return gap<=0. || gap<=s.z-s.x && int(kind.x)!=3;
}

// The island's map wants only what is above; the rest paints the ground itself, with land.gdshaderinc's textures.
#ifdef COUNTRY
// A line `w` to either side of 0. One finer than a pixel fades instead of staying a pixel wide.
float town_line(float x, float w, float px){
	return clamp((w-abs(x))/px+.5,0.,1.)*min(1.,2.*w/px);
}

// Stones of `size` in courses, each moved on by `turn` of a stone from the last: how light this one is (-.5 to .5), how much
// of the pixel is joint, and which way its worn edges lean. From where they are too small to see it is their mean.
vec4 town_laid(vec2 p, vec2 size, vec2 pw, float joint, float turn){
	vec2 k = p/size;
	float row = floor(k.y);
	// Setts are laid by eye, flags by the line.
	k.x += fract(row*turn)+(size.y<.2 ? .5*(town_dice(vec2(row,7.))-.5) : 0.);
	vec2 id = floor(k), f = k-id-.5, w = pw/size, d = (.5-abs(f))*size;
	float seen = 1.-smoothstep(.22,.62,max(w.x,w.y));
	float gap_ = max(clamp((joint*.5-d.x)/pw.x+.5,0.,1.),clamp((joint*.5-d.y)/pw.y+.5,0.,1.));
	return vec4((town_dice(id)-.5)*seen,mix(joint*(1./size.x+1./size.y),gap_,seen),f*abs(f)*4.*seen);
}

// Flowers in clumps over a bed, and what they grow out of.
vec3 town_bloom(vec2 p, vec2 pw, float which, vec3 leaf){
	vec2 k = p/.115, id = floor(k);
	float die = town_dice(id+which), seen = 1.-smoothstep(.3,.9,max(pw.x,pw.y)/.115);
	float clump = .5+.5*sin(p.x*4.1+which*40.+1.7*sin(p.y*2.3))*sin(p.y*3.7+1.3*sin(p.x*2.9+which*9.));
	vec3 petal = which<.25 ? vec3(.62,.10,.10) : which<.5 ? vec3(.66,.45,.07) : which<.75 ? vec3(.46,.17,.50) : vec3(.70,.62,.58);
	if(die>.86) petal = vec3(.70,.66,.60);
	float r = length(k-id-.5-.55*(vec2(town_dice(id+3.),town_dice(id+7.))-.5));
	leaf *= .62+.45*clump+.45*(town_dice(id+11.)-.5)*seen;
	return mix(leaf,petal*(.8+.4*die),mix(.30*clump,step(.80-.62*clump,die)*smoothstep(.20+.24*die,.10+.20*die,r),seen));
}

// Where a field is marked out, where a school has its yard, where a square has its market, and the quarter of flats: the
// middles of those blocks and of that quarter, in the grid's metres. The picture of the blocks says only what ground they have, so a plan in towns.gd that
// moves one of them has to move it here.
const vec2 TOWN_PITCH[3] = vec2[3](vec2(5414.9,4786.3),vec2(5575.5,4556.9),vec2(18764.,18668.));
const vec2 TOWN_YARD[2] = vec2[2](vec2(4865.9,5256.5),vec2(19237.9,21430.2));
const vec2 TOWN_SQUARE[9] = vec2[9](vec2(4304.6,7113.),vec2(4276.9,7696.),vec2(4903.1,7058.),vec2(5187.1,4797.7),vec2(18245.7,21625.6),vec2(12386.4,21905.2),vec2(13890.,14850.),vec2(10187.5,26987.5),vec2(13420.,3220.));
const vec2 TOWN_FLATS = vec2(6237.5,7320.);

// The white lines of a field 90 m by 42, from its middle.
float town_marks(vec2 p, vec2 pw){
	p = abs(p);
	float w = .055, box = max(p.x-45.,p.y-21.), out_ = max(pw.x,pw.y);
	float l = max(town_line(p.x-45.,w,pw.x)*step(p.y,21.+w),town_line(p.y-21.,w,pw.y)*step(p.x,45.+w));
	if(box>w+out_) return 0.;
	l = max(l,town_line(p.x,w,pw.x)*step(p.y,21.));
	l = max(l,max(town_line(length(p)-7.,w,out_),clamp((.14-length(p))/out_+.5,0.,1.)));
	// The areas before the goal, the spot, and the arc beyond.
	vec2 q = vec2(45.-p.x,p.y);
	l = max(l,max(town_line(q.x-13.,w,pw.x)*step(q.y,14.+w),town_line(q.y-14.,w,pw.y)*step(q.x,13.+w)));
	l = max(l,max(town_line(q.x-4.5,w,pw.x)*step(q.y,7.+w),town_line(q.y-7.,w,pw.y)*step(q.x,4.5+w)));
	l = max(l,max(clamp((.13-length(q-vec2(9.,0.)))/out_+.5,0.,1.),town_line(length(q-vec2(9.,0.))-7.,w,out_)*step(13.,q.x)));
	return max(l,town_line(length(q-vec2(0.,21.))-1.,w,out_)*step(0.,q.x)*step(q.y,21.));
}

// Changes the ground's colour, its gloss and its bumps where a town lies on it. `mud` is slow noise, `fine` finer.
// Returns how much of what grows there is left, and the light of its lamps.
vec4 town(vec2 g, vec3 up, float mud, float fine, inout vec3 c, inout float gloss, inout vec3 bump){
	int q, ground;
	float gap;
	vec2 cell, in_, e;
	vec2 gx = dFdx(g), gy = dFdy(g);
	float px = max(length(abs(gx)+abs(gy)),.004);
	if(!town_find(g,q,gap,ground,cell,in_,e)) return vec4(0.,0.,0.,1.);
	// Slow stains, and the stones in tarmac and gravel, about their own mean.
	float grit = textureGrad(sward_weave,g*.83,gx*.83,gy*.83).b-.5;
	float grain = textureGrad(shingle,g*1.9,gx*1.9,gy*1.9).g-textureLod(shingle,g*1.9,7.).g;
	vec4 a = town_at[q], s = town_size[q];
	float street = s.z-s.x, own = town_dice(cell+a.xy*.01);
	int how = int(town_kind[q].x);
	// The two ways its streets run, and how much of each a pixel covers: at a low angle that differs many times over.
	vec2 ux = a.zw, uy = vec2(-a.w,a.z)*town_kind[q].y;
	vec2 pw = max(abs(vec2(dot(gx,ux),dot(gx,uy)))+abs(vec2(dot(gy,ux),dot(gy,uy))),vec2(.003));
	float pm = max(pw.x,pw.y), close = 1.-smoothstep(.02,.10,pm);
	vec2 tilt = vec2(0.);
	vec3 light = vec3(0.);
	bool village = abs(s.x-90.)<.5, old = street<19. && how==0, flats = ground==2 && length(a.xy-TOWN_FLATS)<9.;
	float grows = 0.;
	bump = vec3(0.);
	gloss = .9;
	grit *= .6*close;
	const vec3 SETT = vec3(.150,.147,.142), FLAG = vec3(.335,.315,.280), KERB = vec3(.40,.39,.365);
	if(gap<=0.){
		float deep = -gap;
		// Mown, so of one green, where a meadow goes from straw to nearly black.
		vec3 grass = ground==5 || ground==6 ? c*vec3(.95,1.04,.92) : mix(c*vec3(.95,1.04,.92),vec3(.112,.152,.054)*(.80+.40*mud),.68);
		if(ground==1){
			// Squares of flags and of setts in turn between bands of darker stone, inside a border.
			vec2 mid = a.xy+ux*cell.x*s.z+uy*cell.y*s.w;
			bool yard = min(length(mid-TOWN_YARD[0]),length(mid-TOWN_YARD[1]))<9.;
			vec2 bay = in_/7.2+.5, id = floor(bay), m = (bay-id-.5)*7.2, edge = 3.6-abs(m);
			bool odd = mod(id.x+id.y,2.)>.5;
			vec4 k = odd ? town_laid(m,vec2(.24,.12),pw,.016,.5) : town_laid(m.yx,vec2(.9,.6),pw.yx,.010,.5);
			if(!odd) k.zw = k.wz*.25;
			c = (odd ? vec3(.300,.278,.244) : FLAG*.96)*(1.+(odd ? .46 : .24)*k.x)*(1.-(odd ? .55 : .42)*k.y);
			tilt = k.zw*(odd ? .34 : .5)*close;
			// The bands, three setts wide, and a light stone where two of them cross.
			float band_ = max(clamp((.27-edge.x)/pw.x+.5,0.,1.),clamp((.27-edge.y)/pw.y+.5,0.,1.));
			vec4 b = edge.x<edge.y ? town_laid(m.yx,vec2(.27,.18),pw.yx,.016,.5) : town_laid(m,vec2(.27,.18),pw,.016,.5);
			c = mix(c,vec3(.205,.196,.182)*(1.+.4*b.x)*(1.-.5*b.y),band_);
			c = mix(c,KERB*.88,clamp((.27-max(edge.x,edge.y))/pm+.5,0.,1.));
			vec4 r = e.x>e.y ? town_laid(vec2(in_.y,e.x),vec2(.9,.45),pw.yx,.012,.5) : town_laid(vec2(in_.x,e.y),vec2(.9,.45),pw,.012,.5);
			c = mix(c,vec3(.20,.192,.178)*(1.+.25*r.x)*(1.-.4*r.y),clamp((.9-deep)/pm+.5,0.,1.));
			// Worn where most people walk, darker where the rain leaves what it carries.
			c *= .86+.30*mud+.10*grit;
			gloss = .76;
			if(yard){
				vec2 p = vec2(in_.x,in_.y-33.);
				vec2 d = abs(p-vec2(-4.,-16.2))-vec2(17.6,14.6), d2 = abs(p-vec2(23.,-7.4))-vec2(10.5,5.8);
				float in2 = max(clamp(-max(d.x,d.y)/pm+.5,0.,1.),clamp(-max(d2.x,d2.y)/pm+.5,0.,1.));
				vec3 tar = vec3(.088,.090,.094)*(.84+.32*mud+.35*grit+1.5*grain);
				// The court: a colour of its own, rubbed through where the running is done.
				vec2 o = p-vec2(-1.6,-20.), h = abs(o)-vec2(10.9,6.2);
				float worn = smoothstep(.30,.75,mud+.55*grit+.10);
				tar = mix(tar,mix(vec3(.050,.115,.120),tar,.45*worn),clamp(-max(h.x,h.y)/pm+.5,0.,1.));
				float w = .04, box = max(h.x,h.y);
				float l = town_line(box,w,pm);
				l = max(l,max(town_line(o.x,w,pw.x)*step(abs(o.y),6.2),town_line(length(o)-1.6,w,pm)));
				vec2 u = vec2(10.9-abs(o.x),abs(o.y));
				l = max(l,step(0.,u.x)*max(max(town_line(u.x-4.2,w,pw.x)*step(u.y,1.8),town_line(u.y-1.8,w,pw.y)*step(u.x,4.2)),town_line(length(u-vec2(4.2,0.))-1.8,w,pm)*step(4.2,u.x)));
				// Hopscotch: squares in a row, two and one by turns, and a round one to turn about in.
				vec2 v = p-vec2(-17.6,-26.4);
				float square_ = floor(v.y/.45), two = mod(square_,3.)==2. ? 1. : 0., wide_ = two>.5 ? .45 : .225;
				float hop = 0.;
				if(v.y>-.1 && v.y<4.15 && abs(v.x)<.55){
					hop = max(town_line(v.y-.45*round(v.y/.45),.028,pw.y)*step(abs(v.x),(v.y-.45*square_<.225 && square_>0. && mod(square_-1.,3.)==2.) ? .45 : wide_),town_line(abs(v.x)-wide_,.028,pw.x));
					if(two>.5) hop = max(hop,town_line(v.x,.028,pw.x));
				}
				hop = max(hop,town_line(length(v-vec2(0.,4.55))-.45,.028,pm));
				// Lanes to race in, along the wall.
				vec2 z = p-vec2(-1.6,-8.);
				float lane = 0.;
				if(abs(z.x)<9.7 && abs(z.y)<2.) lane = max(town_line(z.y-1.*round(z.y),.03,pw.y)*step(abs(z.y),1.6)*step(abs(z.x),9.6),town_line(abs(z.x)-9.6,.05,pw.x)*step(abs(z.y),1.03));
				float rub = mix(1.,smoothstep(.18,.50,.55*mud+.5*(grit+.5)+.12),.65);
				tar = mix(tar,vec3(.56,.55,.51),l*rub*.9);
				tar = mix(tar,vec3(.60,.43,.09),hop*rub);
				tar = mix(tar,vec3(.52,.53,.52),lane*rub*.85);
				c = mix(c,tar,in2);
				tilt *= 1.-in2;
				gloss = mix(gloss,.88,in2);
			}
		}
		else if(flats){
			// Round the flats: flags along the fronts with beds under the windows, and behind them a lawn that they share, with a
			// walk along it, ways through between the buildings, and round beds where those meet.
			float v = abs(in_.y), u = in_.x-38.*round(in_.x/38.), w = 19.-abs(u);
			float walk = max(town_line(v-12.4,.9,pw.y),town_line(w,.8,pw.x)*step(5.,length(vec2(w,in_.y))));
			vec3 leaf = grass*vec3(.60,.72,.55);
			c = grass*(1.03+.09*(step(.5,fract(in_.x/3.))*2.-1.)*(1.-smoothstep(.2,.7,pw.x/3.)));
			float bed = max(abs(v-15.4)-1.1,abs(abs(u)-8.6)-6.4), round_ = length(vec2(w,in_.y));
			bed = min(bed,round_-2.4);
			c = mix(c,town_bloom(in_,pw,town_dice(vec2(round(in_.x/19.),cell.y+(in_.y>0. ? 9. : 0.))),leaf),clamp(-bed/pm+.5,0.,1.));
			c = mix(c,vec3(.10,.07,.047),town_line(bed,.08,pm));
			walk = max(walk,town_line(round_-3.9,.8,pm));
			vec4 k = town_laid(in_,vec2(.9,.6),pw,.011,.5);
			vec3 flags = FLAG*(1.+.24*k.x)*(1.-.42*k.y)*(.86+.30*mud+.10*grit);
			float front = clamp((v-29.6)/pw.y+.5,0.,1.), sill = max(abs(deep-1.25)-.62,abs(abs(u)-9.1)-5.6);
			flags = mix(flags,town_bloom(in_,pw,town_dice(vec2(round(in_.x/38.),cell.x)),leaf),clamp(-sill/pm+.5,0.,1.)*front);
			flags = mix(flags,KERB*.9,town_line(sill,.05,pm)*front);
			c = mix(c,flags,max(walk,front));
			tilt = k.zw*.10*close*max(walk,front);
			gloss = mix(.9,.78,max(walk,front));
		}
		else if(ground==2){
			// Gardens: a lane down the middle, and to either side of it a plot to each house, no two next to each other alike.
			float wide_ = village ? 10. : 7., x = (in_.x+.5*s.x-4.)/wide_, plot = floor(x), u = (x-plot-.5)*wide_, v = abs(in_.y), back = .5*s.y-(village ? 16. : 14.);
			float die = town_dice(vec2(plot+31.*(cell.x+20.)+(in_.y>0. ? 500. : 0.),cell.y+float(q)*7.)), die2 = fract(die*7.31), side = u*(die2>.5 ? 1. : -1.);
			vec3 lawn = grass*(1.04+.10*(step(.5,fract(u/1.1))*2.-1.)*(1.-smoothstep(.3,.8,pw.x))*step(.35,die2)), leaf = grass*vec3(.60,.72,.55);
			vec3 soil = vec3(.098,.070,.047)*(.8+.35*mud+.6*grit);
			c = lawn;
			float half_ = .5*wide_;
			if(v<back+.5){
				// What is sown in rows, at the lane's end of one garden in three.
				if(die<.36){
					vec2 r = vec2(u,v-1.7);
					float in2 = clamp((half_-.8-abs(r.x))/pw.x+.5,0.,1.)*clamp(r.y/pw.y+.5,0.,1.)*clamp((6.2-r.y)/pw.y+.5,0.,1.);
					float row = r.y/.62, id = floor(row), seen = 1.-smoothstep(.25,.7,max(pw.y,.6*pw.x)/.62), sort_ = town_dice(vec2(id,plot));
					vec3 crop = mix(leaf*1.2,vec3(.17,.235,.095),fract(sort_*5.))*(.85+.4*fine);
					// Heads set out one by one, or a drill of leaves with a ragged edge; some rows have been picked.
					float at = r.x/.42+.5*mod(id,2.), head = floor(at);
					float big = .14+.09*town_dice(vec2(head,id+plot));
					vec2 m = vec2((at-head-.5)*.42,(row-id-.5)*.62)-.06*(vec2(town_dice(vec2(head,id)),town_dice(vec2(id,head)))-.5);
					float lone = smoothstep(big+.03,big-.03,length(m)), drill = smoothstep(.20,.10,abs(m.y)+.10*(fine-.5)+.05*sin(r.x*13.+id*5.)*sin(r.x*5.3+id));
					float tuft = sort_>.86 ? .12*fine : sort_>.42 ? drill : lone;
					crop *= sort_<=.42 ? 1.+.5*smoothstep(.10,.0,length(m)) : 1.;
					c = mix(c,mix(soil*(.85+.3*abs(row-id-.5)),crop,mix(.42,tuft,seen)),in2);
				}
				// A border of flowers down one side, its edge cut by eye.
				float cut = half_-1.15-.22*sin(in_.y*1.1+die*30.)-side;
				if(die>=.24) c = mix(c,town_bloom(vec2(u,in_.y),pw,die2,leaf),clamp(-cut/pw.x+.5,0.,1.)*step(1.6,v));
				// A round bed, or stones to step on, or gravel with a seat.
				if(die>.80){
					float r = length(vec2(u*1.1,v-.55*back))-1.25;
					c = mix(c,mix(town_bloom(vec2(u,in_.y),pw,fract(die2+.4),leaf),soil,.25),clamp(-r/pm+.5,0.,1.));
					c = mix(c,KERB*.85,town_line(r,.06,pm));
				}
				else if(die>.52){
					vec2 r = vec2(side+half_-1.5,v/.72);
					float id = floor(r.y);
					r = vec2(r.x+.16*(town_dice(vec2(id,plot))-.5),(r.y-id-.5)*.72);
					c = mix(c,FLAG*(.85+.25*town_dice(vec2(id,plot+3.))),clamp((.25-length(r*vec2(.85,1.)))/pm+.5,0.,1.)*(1.-smoothstep(.2,.5,pm))*step(1.4,v));
				}
				// Flags before the back door.
				vec4 k = town_laid(vec2(u,in_.y),vec2(.6,.45),pw,.012,.5);
				c = mix(c,mix(FLAG,vec3(.30,.205,.155),step(.6,die2))*(.92+.24*k.x)*(1.-.4*k.y),clamp((v-back+2.4+.6*die2)/pw.y+.5,0.,1.)*clamp((half_-.35-abs(u))/pw.x+.5,0.,1.));
				// What parts them, and its shade.
				float to = half_-abs(u);
				vec3 hedge = grass*.42*(.8+.5*fine);
				if(die2>.62) hedge = vec3(.17,.125,.085);
				c = mix(c,c*.55,clamp((.62-to)/pw.x+.5,0.,1.)*.6);
				c = mix(c,hedge,clamp(((die2>.62 ? .06 : .26)-to)/pw.x+.5,0.,1.));
				c = mix(c,grass*.42*(.8+.5*fine),town_line(v-1.45,.30,pw.y)*step(.4,to));
				c = mix(c,vec3(.285,.250,.200)*(.82+.3*mud+1.4*grain),town_line(in_.y,1.05,pw.y));
			}
			c = mix(c,grass*.42,town_line(deep-.32,.24,pm)*smoothstep(.05,.35,pm));
		}
		else if(ground==3){
			vec2 mid = a.xy+ux*cell.x*s.z+uy*cell.y*s.w;
			float to = min(min(length(mid-TOWN_PITCH[0]),length(mid-TOWN_PITCH[1])),length(mid-TOWN_PITCH[2]));
			if(to<9.){
				vec2 p = in_-vec2(0.,how==0 ? 3. : -3.);
				float w = fwidth(p.x)/7.5;
				c = grass*mix(.90+.2*step(.5,fract(p.x/15.)),1.,smoothstep(.2,.6,w*.5));
				// Bare where the goalkeeper stands and in the middle.
				float bare = smoothstep(1.,.25,length(vec2((45.6-abs(p.x))/2.6,p.y/3.6)))+.6*smoothstep(1.,.2,length(p)/3.);
				c = mix(c,vec3(.17,.125,.080),clamp(bare*(.35+.9*mud),0.,.75));
				float l = town_marks(p,pw);
				c = mix(c,vec3(.62,.62,.58),l*(.72+.28*smoothstep(.25,.6,mud+.5*grit)));
				grows = .10*(1.-l);
			}
			else{
				c = grass*(1.+.09*mix(step(.5,fract(in_.x/9.))*2.-1.,0.,smoothstep(.2,.6,pw.x/9.)));
				c = mix(c,vec3(.075,.058,.042),town_line(deep-.10,.10,pm));
				grows = .3;
			}
		}
		else if(ground==4){
			// A park: gravel paths that wander between steel edges, beds beside them, and a pond in a rim of stone.
			float r = length(in_*vec2(.7,1.)-vec2(-s.x*.22,s.y*.08))-9.5+2.*mud;
			float round_ = length(in_/s.xy);
			float ring = (round_-.33)*min(s.x,s.y), cross_ = in_.y-in_.x*.45+6.*sin(in_.x*.06);
			float path = min(abs(ring)-1.4,(abs(cross_)-1.5)*.9);
			c = grass;
			float turn_ = atan(in_.y,in_.x)*2.8648;
			float bed = max(abs(ring+3.3)-.95,(abs(fract(turn_)-.5)-.27)*12.);
			bed = max(bed,2.6-abs(cross_));
			if(bed<pm && r>4.){
				c = mix(c,town_bloom(in_,pw,town_dice(vec2(floor(turn_),cell.x)),grass*vec3(.60,.72,.55)),clamp(-bed/pm+.5,0.,1.));
				c = mix(c,vec3(.10,.07,.047),town_line(bed,.07,pm));
			}
			vec3 stones = vec3(.350,.300,.228)*(1.+1.5*grain);
			c = mix(c,stones*(.86+.3*mud),clamp(-path/pm+.5,0.,1.));
			c = mix(c,vec3(.12,.105,.085),town_line(path,.045,pm));
			// The pond.
			vec2 k = in_-vec2(-s.x*.3143,s.y*.08);
			float wave = sin(k.x*2.1+TIME*.9+3.*mud)*sin(k.y*2.7-TIME*.7);
			vec3 deep_ = mix(vec3(.050,.082,.070),vec3(.016,.038,.040),smoothstep(0.,-3.,r));
			c = mix(c,deep_,clamp(-r/pm+.5,0.,1.));
			float rim = town_line(r-.28,.28,pm);
			vec4 cope = town_laid(vec2(atan(k.y,k.x*.7)*9.5,r),vec2(.7,2.),vec2(pm),.014,0.);
			c = mix(c,KERB*(.9+.25*cope.x)*(1.-.45*cope.y),rim);
			c *= 1.-.45*town_line(r-.66,.12,pm);
			gloss = r<0. ? .07 : .9;
			tilt = r<0. ? vec2(wave,sin(k.y*3.1+TIME*1.1))*.03*close : vec2(0.);
			// Lilies, in rafts near the rim.
			if(r<-.3){
				vec2 z = in_/.62, id = floor(z), m = z-id-.5-.4*(vec2(town_dice(id+2.),town_dice(id+5.))-.5);
				float die = town_dice(id), raft = step(.52,sin(id.x*.31+2.*own)*sin(id.y*.37+1.)*.6+die*.62)*step(r,-.7)*smoothstep(-6.5,-3.,r);
				float pad = raft*clamp((.36-.10*die-length(m))/(pm/.62)+.5,0.,1.)*step(.16,abs(atan(m.y,m.x)-6.*die+3.));
				c = mix(c,vec3(.085,.170,.060)*(.8+.5*die),pad);
				if(die>.86) c = mix(c,vec3(.70,.44,.50),raft*clamp((.10-length(m-.12))/(pm/.62)+.5,0.,1.));
				gloss = mix(gloss,.55,pad);
				tilt *= 1.-pad;
			}
		}
		else if(ground==5){
			// Fields: what is grown differs from one to the next, all of it in rows.
			float crop = floor(own*5.);
			vec3 tone = crop<1. ? vec3(.34,.27,.105) : crop<2. ? vec3(.105,.165,.045) : crop<3. ? vec3(.145,.095,.062) : crop<4. ? vec3(.21,.225,.07) : vec3(.075,.125,.040);
			bool turned = own>.5;
			float row = turned ? in_.x : in_.y, w = (turned ? pw.x : pw.y)/1.5, seen = 1.-smoothstep(.25,.8,w), f = fract(row/1.5+.05*sin((turned ? in_.y : in_.x)*.09))-.5;
			c = tone*(.84+.3*mud+.1*fine)*mix(1.,.72+1.*abs(f),seen);
			// Where the wheels go, a pair to every nine rows, and the soil showing between young plants.
			c = mix(c,vec3(.115,.080,.054)*(.8+.4*mud),max(town_line(fract(row/13.5)*13.5-1.,.24,w*1.5),town_line(fract(row/13.5)*13.5-2.9,.24,w*1.5))*.75);
			c = mix(c,vec3(.105,.074,.050),smoothstep(.36,.48,abs(f))*seen*.5);
			tilt = (turned ? vec2(1.,0.) : vec2(0.,1.))*f*.55*seen;
			c = mix(c,grass*(.55+.5*fine),town_band(deep-1.,1.2,pm));
			tilt *= step(2.2,deep);
		}
		else if(ground==6){
			// Rows of panels with grass between, for as far as they are not modelled.
			float row = in_.x/7., w = fwidth(row), far = smoothstep(.02,.05,w);
			c = mix(grass,mix(grass*.8,vec3(.020,.028,.050),mix(town_band(fract(row)-.5,.27,w),.54,smoothstep(.4,1.,w))),far*step(4.,deep));
			gloss = mix(.9,.4,far);
		}
		else if(ground==7 || ground==8){
			vec3 dust = ground==7 ? vec3(.215,.212,.205) : vec3(.36,.165,.078);
			float pits = 0.;
			for(int k = 0; k<3; k++){
				vec2 z = in_/(k==0 ? 34. : k==1 ? 15. : 6.)+float(k)*3.7, id = floor(z), m = fract(z)-.5-.35*(vec2(town_dice(id),town_dice(id+9.))-.5);
				float r = length(m)/(.10+.24*town_dice(id+4.));
				pits += (smoothstep(.85,1.,r)*smoothstep(1.35,1.,r)-.55*smoothstep(1.,.2,r))*(ground==7 ? 1. : .4);
			}
			c = dust*(.82+.22*mud+.14*fine+.24*pits);
			c = mix(c,vec3(.25,.23,.20),town_band(deep-1.2,1.2,px));
			gloss = .97;
		}
		else{
			// Concrete, poured in squares.
			vec2 k = in_/6., w = pw/6., d = (.5-abs(fract(k)-.5))*6.;
			c = vec3(.26,.255,.24)*(.84+.24*mud+.2*grit)*(1.+.10*(town_dice(floor(k))-.5)*(1.-smoothstep(.2,.7,max(w.x,w.y))));
			c *= 1.-.45*max(town_line(d.x,.018,pw.x),town_line(d.y,.018,pw.y));
			gloss = .85;
		}
	}
	else{
		// A street: the pavement along the block, its kerb, the carriageway, and what is painted there. `along` runs with it, `end` is
		// how far off the block's corner is, and `left` how far whoever drives on this side has still to go to one.
		bool cross_ = e.x>0. && e.y>0., side = e.x>e.y;
		vec2 out_ = cross_ ? normalize(e*sign(in_)+1e-4) : side ? vec2(sign(in_.x),0.) : vec2(0.,sign(in_.y));
		float along = side ? in_.y : in_.x, half_ = .5*(side ? s.y : s.x), end = half_-abs(along), left = half_-dot(in_,vec2(-out_.y,out_.x));
		float pa = cross_ ? pm : side ? pw.y : pw.x, po = cross_ ? pm : side ? pw.x : pw.y;
		vec2 p = side ? in_.yx : in_.xy, pp = side ? pw.yx : pw;
		if(how==1){
			// A walk through the grounds: flags down the middle, brick to either side, and gravel under the trees.
			float mid = street*.5-gap;
			vec4 k = town_laid(p,vec2(.9,.6),pp,.010,.5), b = town_laid(p,vec2(.22,.11),pp,.012,.5);
			c = vec3(.340,.300,.235)*(1.+1.5*grain)*(.86+.28*mud);
			if(!cross_) c = mix(c,vec3(.255,.130,.088)*(1.+.5*b.x)*(1.-.35*b.y)*(.86+.28*mud),clamp((6.6-mid)/po+.5,0.,1.));
			float walk = cross_ ? 1. : clamp((1.8-mid)/po+.5,0.,1.);
			c = mix(c,FLAG*(1.+.24*k.x)*(1.-.4*k.y)*(.86+.28*mud),walk);
			if(!cross_) c = mix(c,KERB*.9,max(town_line(mid-6.6,.10,po),town_line(mid-1.8,.10,po)));
			tilt = (side ? b.wz : b.zw)*.25*close*(1.-walk);
			gloss = .88;
		}
		else if(how==2){
			float rut = max(town_band(abs(gap-street*.5)-.85,.32,px),0.);
			c = mix(c,vec3(.20,.155,.105)*(.82+.3*mud+.35*grit),(.35+.65*rut)*smoothstep(3.4,2.2,abs(gap-street*.5)));
			return vec4(0.,0.,0.,0.);
		}
		else{
			const float WALK = 3.4, BAY = 5.6;
			float mid = gap-street*.5;
			float dip = cross_ ? 0. : clamp((1.5-abs(end-3.2))/pa+.5,0.,1.);
			if(gap<WALK+po){
				// The pavement: flags in courses from the houses to the kerb, a few of them newer than the rest.
				vec4 k = town_laid(p,vec2(.9,.6),pp,.011,.5);
				c = FLAG*vec3(.93,.94,.96)*(1.+.26*k.x)*(1.-.45*k.y);
				tilt = (side ? k.wz : k.zw)*.10*close;
				c *= (.84+.30*mud+.16*grit)*mix(1.,.80,smoothstep(.5,.0,gap))*mix(1.,.90,smoothstep(2.4,3.2,gap));
				if(k.x>.44) c = mix(c,vec3(.30,.30,.295),.6);
				// Studs where one crosses, and the lids of what runs beneath.
				if(!cross_){
					vec2 stud = fract(vec2(along,gap)/.10)-.5;
					vec3 buff = vec3(.42,.315,.165)*(1.+.30*smoothstep(.34,.20,length(stud))*(1.-smoothstep(.02,.06,pm)));
					c = mix(c,buff,dip*town_line(gap-2.75,.42,po));
					vec2 lid = vec2(along-9.*round(along/9.)-2.*(own-.5),gap-1.05);
					float in2 = max(abs(lid.x)-.30,abs(lid.y)-.22);
					if(town_dice(vec2(round(along/9.),own*90.))>.55 && in2<.1){
						c = mix(c,vec3(.115,.108,.100)*(1.+.5*step(.5,fract((lid.x+lid.y)*11.))*close),clamp(-in2/pm+.5,0.,1.));
						c = mix(c,c*.4,town_line(in2,.012,pm));
					}
				}
				// The kerb, in lengths of granite with their edge worn round.
				float stone = clamp((gap-3.20)/po+.5,0.,1.), at = along/.92, cut = town_line((fract(at)-.5)*.92,.007,pa);
				c = mix(c,KERB*(1.+.16*(town_dice(vec2(floor(at+.5),own*50.))-.5))*(1.-.5*cut)*(.9+.2*grit),stone);
				tilt = mix(tilt,out_*.55*(1.-dip),clamp((gap-3.33)/po+.5,0.,1.)*close);
				gloss = .80;
			}
			float road = clamp((gap-WALK)/po+.5,0.,1.);
			if(road>0.){
				vec3 tar = vec3(.060,.061,.064)*(.86+.28*mud+.10*fine+.35*grit+1.9*grain);
				vec2 lean = vec2(0.);
				float dull = .87, near_ = gap-WALK, lie = half_-7.6-.5*BAY, bays = floor(lie/BAY)*BAY+.5*BAY;
				bool setts = village || (old && near_<2.1 && !cross_);
				if(!setts){
					// Dug up and made good: squares of newer tar, and in some streets a trench the whole way along.
					vec2 z = vec2(along/12.+own*7.,(gap-5.6)/3.2), id = floor(z), m = (z-id-.5)*vec2(12.,3.2);
					float die = town_dice(id+cell*3.1);
					if(die>.70 && !cross_){
						vec2 d = abs(m)-vec2(1.+3.*fract(die*37.),.55+.7*fract(die*91.));
						float in2 = max(d.x,d.y);
						tar = mix(tar,vec3(.043,.044,.047)*(.9+.2*mud+1.6*grain)*(die>.9 ? 1.9 : 1.),clamp(-in2/pm+.5,0.,1.));
						tar = mix(tar,vec3(.018),town_line(in2,.025,pm)*.8);
					}
					if(own>.55 && !cross_){
						tar = mix(tar,vec3(.046,.047,.050)*(.95+1.6*grain),town_line(gap-6.7,.36,po)*.8);
						tar = mix(tar,vec3(.018),town_line(abs(gap-6.7)-.36,.02,po)*.7);
					}
					// Paler where the wheels run.
					if(!cross_) tar *= 1.+.16*town_line(abs(mid+.5*(street*.5-5.6))-.8,.38,max(po,.25));
				}
				else{
					vec4 k = town_laid(p,vec2(.21,.13),pp,.018,.5);
					tar = vec3(.172,.166,.158)*(1.+.55*k.x)*(1.-.55*k.y)*(.84+.32*mud);
					lean = (side ? k.wz : k.zw)*.42*close;
					if(village && !cross_){
						// Flat stones for the wheels of carts, and smooth ones to cross on.
						vec4 f = town_laid(p,vec2(1.1,.45),pp,.012,.5);
						float smooth_ = max(town_line(abs(abs(mid)-2.6)-.75,.23,po),dip*step(near_,street));
						tar = mix(tar,vec3(.27,.26,.24)*(1.+.25*f.x)*(1.-.4*f.y)*(.86+.28*mud),smooth_);
						lean *= 1.-smooth_;
					}
					dull = .80;
				}
				float worn = mix(1.,smoothstep(.16,.44,.5*mud+.55*(grit+.5)+.06),.55);
				vec3 white = vec3(.50,.49,.45);
				if(!cross_){
					// Bays along the kerb: TownStreet's cars stand in them.
					float in2 = clamp((bays-abs(along))/pa+.5,0.,1.);
					float cuts = town_line((fract(along/BAY)-.5)*BAY,.05,pa)*step(near_,2.1)*step(.35,near_);
					if(setts) tar = mix(tar,KERB*.95,max(cuts*step(near_,2.1),old ? town_line(near_-2.04,.07,po) : 0.)*in2);
					else tar = mix(tar,white,max(cuts,town_line(near_-2.1,.05,po))*in2*worn*.85);
					if(!village){
						// The middle of the road: broken, then whole toward a corner, or a strip of setts where there is room for one.
						float broad = step(29.,street), stop = clamp((end-5.6)/pa+.5,0.,1.);
						float dash = mix(max(step(fract(along/6.),.5),step(end,17.)),.55,smoothstep(1.5,5.,pa));
						tar = mix(tar,white,(1.-broad)*town_line(mid,.06,po)*dash*stop*worn);
						if(broad>.5){
							float nose = length(vec2(mid,max(9.4-end,0.)))-1.3;
							vec4 k = town_laid(p,vec2(.21,.13),pp,.018,.5);
							tar = mix(tar,vec3(.185,.170,.152)*(1.+.5*k.x)*(1.-.5*k.y)*(.84+.32*mud),clamp(-nose/pm+.5,0.,1.));
							tar = mix(tar,KERB,town_line(nose+.10,.10,pm));
							tar *= 1.-.5*town_line(nose-.05,.05,pm);
							tar = mix(tar,white,town_line(gap-.5*(5.5+street*.5-1.3),.06,po)*mix(step(fract(along/6.),.34),.34,smoothstep(1.5,5.,pa))*stop*worn);
						}
						tar = mix(tar,white,town_line(left-5.55,.17,pa)*step(.25,near_)*step(mid,-.12-1.3*broad)*worn);
						// Where people cross, by each corner.
						float bars = mix(step(.5,fract(gap/1.1)),.5,smoothstep(.25,.7,po/1.1));
						tar = mix(tar,vec3(.52,.51,.48),bars*clamp((1.5-abs(end-3.2))/pa+.5,0.,1.)*step(.35,near_)*mix(worn,1.,.4));
					}
					// The channel under the kerb and its gullies.
					if(near_<.5){
						vec4 k = town_laid(p,vec2(.24,.14),pp,.014,.5);
						if(!setts) tar = mix(tar,vec3(.145,.142,.136)*(1.+.4*k.x)*(1.-.4*k.y),town_line(near_-.14,.14,po));
						vec2 z = vec2((fract(along/18.7+own)-.5)*18.7,near_-.24);
						float in3 = max(abs(z.x)-.24,abs(z.y)-.20);
						tar = mix(tar,mix(vec3(.040),vec3(.006),step(.45,fract(z.x/.085))*step(max(abs(z.x)-.20,abs(z.y)-.16),0.)*close),clamp(-in3/pm+.5,0.,1.));
					}
				}
				// Lids in the road.
				vec2 z = vec2((fract((cross_ ? e.x : along)/23.+own*3.)-.5)*23.,cross_ ? e.y-.5*street+1.4 : mid+2.3);
				float r = length(z);
				if(r<.5){
					float cast_ = step(.5,fract(z.x/.09))+step(.5,fract(z.y/.09));
					tar = mix(tar,vec3(.062,.058,.054)*(1.+.7*(cast_==1. ? 1. : 0.)*close),clamp((.31-r)/pm+.5,0.,1.));
					tar = mix(tar,vec3(.115,.110,.102),town_line(r-.345,.035,pm));
					tar = mix(tar,vec3(.016),town_line(r-.31,.008,pm));
				}
				// The shade of the kerb, which stands a hand high but where it is let down to cross.
				tar *= 1.-(1.-.8*dip)*(.62*town_line(near_-.03,.035,po)+.30*smoothstep(.45,.0,near_)*step(0.,near_));
				c = mix(c,tar,road);
				tilt = mix(tilt,lean,road);
				gloss = mix(gloss,dull,road);
			}
		}
	}
	if(crescent_town.x>.01 && how!=2){
		// Pools of light under the lamps, which stand along the block and shine down and nowhere else. They run on over the block's
		// own edge, and where the shops have an arcade its lanterns light the floor.
		const vec3 WARM = vec3(1.,.72,.42);
		vec2 lamp = vec2(fract(in_.x/s.x*4.+.5-sign(in_.y)*24./s.x)-.5,0.);
		float r = length(vec2(lamp.x*s.x*.25,abs(in_.y)-.5*s.y-2.6)), lit = 1.1*exp(-r*r*.018)+.10;
		if(gap<=0.){
			lit *= smoothstep(9.,2.5,-gap)*(ground==1 || flats ? 1. : .45);
			vec2 mid = a.xy+ux*cell.x*s.z+uy*cell.y*s.w;
			bool plaza = false;
			if(ground==1) for(int k = 0; k<9; k++) plaza = plaza || length(mid-TOWN_SQUARE[k])<9.;
			if(plaza){
				// The hall of the market, whose stalls have lamps of their own in two rows.
				vec2 hall = abs(in_-vec2(-.26*s.x,0.));
				lit += smoothstep(21.5,18.5,hall.x)*smoothstep(12.5,9.5,hall.y)*(.26+.34*exp(-.22*(hall.y-5.5)*(hall.y-5.5)));
			}
			else if(old) lit += .37*smoothstep(3.5,2.7,.5*s.y-abs(in_.y));
		}
		light = WARM*c*lit*crescent_town.x*1.6;
	}
	bump = vec3(ux.x*tilt.x+uy.x*tilt.y,0.,-(ux.y*tilt.x+uy.y*tilt.y));
	return vec4(light,grows);
}
#endif
