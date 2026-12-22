#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float curve;
uniform float snowline;
uniform float sunburst;
uniform float gold;
uniform float windage;
uniform float needles;
uniform float focus;
uniform highp sampler2D cutTex;
uniform highp sampler2D peakTex;
uniform highp sampler2D ledgeTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.51;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }
vec2 turn(vec2 p, float a) {
    return p*cos(a)+vec2(-p.y,p.x)*sin(a);
}

float clockPhase() { return 6.28318530718*fract(time); }
float lineZ() { return 48.0*fract(travel); }
float curveX(float z) {
    return 0.0043*z*z*(0.58+0.89*curve);
}
vec3 camera() {
    float t = clockPhase();
    float sway = sin(6.0*t+0.61)*0.025+sin(t*4.0)*0.037;
    return vec3(-0.218+0.38*(approach-0.5)+sway,1.34+0.51*(altitude-0.5)+0.013*sin(t*8.0),0.0);
}
vec3 viewRay(vec2 uv) {
    float t = clockPhase();
    float up = 1.0-smoothstep(0.56,1.53,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.26);
    p = turn(p,0.011*sin(4.0*t)+0.004*cos(6.0*t));
    vec2 yz = turn(vec2(p.y,1.04-0.172*up),0.066+0.023*sin(2.0*t+0.36));
    vec2 xz = turn(vec2(p.x,yz.y),0.15-0.116*up+0.048*sin(t)-0.06*(approach-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float saw(float p, float size) { return p-floor(p/size)*size; }
float ridge(float p, float width) { return exp(-sq(p/width)); }

float periodic(vec2 p, float cells) {
    vec2 q = vec2(p.x,p.y*cells/48.0);
    vec2 f = fract(q);
    f = f*f*(vec2(3.0)-2.0*f);
    vec2 a = floor(q);
    float y = saw(a.y,cells);
    float z = saw(a.y+1.0,cells);
    return mix(mix(hashCell(vec2(a.x,y)),hashCell(vec2(a.x+1.0,y)),f.x),
               mix(hashCell(vec2(a.x,z)),hashCell(vec2(a.x+1.0,z)),f.x),f.y);
}

vec3 sunward() { return normalize(vec3(-0.957,0.379,0.901)); }

// Ridged limestone spines and bowls with a high snow line. Displace
// the snow boundary down the shadowed gullies and expose bare crests.
vec3 alpine(vec3 ray, float t) {
    float x = ray.x/ray.z-0.083*cos(t)+0.013*sin(t*2.0);
    float y = ray.y/ray.z;
    vec3 sun = sunward();
    float lobe = sat(dot(ray,sun));
    vec2 p = vec2(x,y);
    vec2 wind = 0.18*vec2(sin(t),cos(t));
    // Accumulate only the visible strata, from the lake toward the sky.
    vec3 result = vec3(0.0);
    float transmission = 1.0;
    float coast = -0.133-0.084*ridge(x+0.531,0.233)+0.019*(fbm(vec2(x*36.0,4.3))-0.46);
    if (y < coast) {
        vec2 water = ray.xz/max(0.06,-ray.y);
        float glimmer = fbm(water*vec2(15.23,48.13)+wind);
        float stripe = fbm(vec2(24.91*x,1.3+4.211*y)+wind*0.3);
        float bank = exp((y-coast)*9.3);
        vec3 jade = mix(vec3(0.035,0.559,0.713),vec3(0.026,0.167,0.182),bank);
        jade += vec3(0.18,0.424,0.577)*stripe*stripe*bank;
        jade *= 0.73+0.456*glimmer;
        jade += vec3(1.346,1.165,0.876)*sq(glimmer)*ridge(x+0.979,0.146);
        float cover = smoothstep(0.0,0.003,coast-y);
        result += cover*jade;
        transmission = 1.0-cover;
        if (transmission == 0.0) { return result; }
    }
    for (int i = 0; i < 4; i++) {
        if (y > 0.451) { break; }
        float f = float(3-i);
        float u = x-0.014*f*cos(t);
        float pos = u*5.44+f*16.38;
        float mass = 0.14-0.057*f+0.079*ridge((u+0.3-0.082*f),0.169);
        mass += 0.059*ridge(u-0.169,0.093)-0.099*ridge(u+0.563,0.211)*smoothstep(1.0,3.0,f);
        if (y > mass+0.219) { continue; }
        float jag = abs(fbm(vec2(pos,f))-0.493);
        float h = mass+0.221*jag-0.061+0.079*abs(noise2(vec2(pos*1.793,f+0.032))-0.57);
        h += 0.037*(fbm(vec2(pos*7.41,3.51))-0.5);
        h += 0.029*ridge(u+0.254,0.029);
        float d = h-y;
        if (d < -0.002) { continue; }
        vec2 cliff = vec2(pos,y*6.77);
        float bed = fbm(cliff*4.41);
        float ice = fbm(vec2(4.3*pos+27.41*d,y*15.81)+vec2(bed*1.46));
        float cut = fbm(vec2(pos-d*4.17,2.65*y)*8.12+vec2(ice*0.63));
        float fissure = noise2(vec2(pos-d*7.8,y*4.629)*21.62);
        float glint = sat((ice*0.991+cut*0.76-0.81)*3.81);
        float forest = fbm(vec2(61.31*u,42.73*y));
        float glacier = smoothstep(0.131,0.163,y+0.167*(ice-0.497)+0.13*(cut-0.5)+0.086*sat(2.518*d)-0.089*f+snowline*0.071);
        vec3 shade = mix(vec3(0.059,0.121,0.208),vec3(0.131,0.231,0.271),f*0.27);
        vec3 sunlit = vec3(0.847,0.651,0.434)*(0.27+cut*1.18);
        vec3 granite = mix(shade,sunlit,glint)*(0.69+0.574*fissure);
        vec3 snow = mix(vec3(0.217,0.357,0.627),vec3(1.78,1.68,1.49),smoothstep(0.449,0.581,cut+0.071*glint+0.191*(fissure-0.5)));
        float spall = fbm(vec2(213.0*u+124.0*y,61.0*y-91.0*d)+vec2(ice*7.3));
        float veil = smoothstep(0.11,0.23,y);
        vec3 rock = mix(granite,snow,glacier*smoothstep(0.19,0.56,spall+0.14*veil));
        rock *= 0.641+0.73*spall;
        float strata = fbm(vec2(101.7*u-49.8*y,287.9*y-122.3*d)+vec2(ice*3.21));
        float chasm = smoothstep(0.0,0.13,abs(strata+0.17*cut-0.583));
        rock *= (0.89+0.284*strata)*(1.0-0.51*(1.0-chasm)*smoothstep(0.021,0.117,d));
        float woods = sat((0.074-y)*12.0+(forest-0.6)*2.44);
        rock = mix(rock,mix(vec3(0.032,0.093,0.084),vec3(0.272,0.243,0.094),glint*forest),woods);
        rock += vec3(0.446,0.265,0.057)*sq(glint)*smoothstep(0.48,0.83,forest)*woods;
        float terrace = smoothstep(0.52,0.71,forest+0.31*cut-0.116)*ridge(y-coast-0.071,0.048);
        float river = abs(y-coast-0.062-0.031*sin(14.1*u)-0.029*forest);
        float farms = noise2(vec2(u*253.0,y*571.0)+vec2(3.17*bed));
        rock = mix(rock,vec3(0.413,0.47,0.17)*(0.29+farms),terrace*woods*0.79);
        rock += vec3(0.591,0.561,0.321)*ridge(river,0.0019)*woods*forest;
        rock += vec3(0.79,0.611,0.47)*smoothstep(0.761,0.961,farms)*terrace;
        float haze = (0.259-0.037*f)+0.144*exp(-sq((y+0.06)*5.3));
        rock = mix(rock,vec3(0.155,0.388,0.675),haze);
        float cover = smoothstep(-0.0015,0.0015,d);
        result += transmission*cover*rock;
        transmission *= 1.0-cover;
        if (transmission == 0.0) { return result; }
    }
    float vapor = fbm(p*vec2(2.53,12.5)+wind);
    float streak = fbm(p*vec2(6.8,34.1)+vec2(vapor*1.97)+wind);
    vec3 sky = mix(vec3(0.271,0.711,1.53),vec3(0.019,0.199,0.731),smoothstep(0.061,0.451,y));
    float cloud = smoothstep(0.46,0.841,0.57*vapor+0.49*streak);
    sky = mix(sky,vec3(1.03,1.08,1.15),0.79*cloud);
    sky += vec3(0.92,0.65,0.391)*pow(lobe,57.0);
    return result+transmission*sky;
}

vec4 slopeData(float x, float z) {
    vec2 g = vec2(clamp(x/0.047+271.5,0.0,638.99),16.0*(z+lineZ())-0.5);
    vec2 f = fract(g);
    int y = int(saw(floor(g.y),768.0));
    ivec2 a = ivec2(int(g.x),y);
    ivec2 b = ivec2(int(g.x),(y+1)%768);
    vec4 c = mix(texelFetch(cutTex,a,0),texelFetch(cutTex,a+ivec2(1,0),0),f.x);
    vec4 d = mix(texelFetch(cutTex,b,0),texelFetch(cutTex,b+ivec2(1,0),0),f.x);
    return mix(c,d,f.y);
}
// Inside a grid cell the ray cuts each bilinear patch in a quadratic.
// Use the nearer positive root, including a tangent within the interval.
float cutPatch(vec4 h, vec2 uv, vec2 vel, float height, float dy, float span) {
    if (height+min(dy,0.0)*span>max(max(h.x,h.y),max(h.z,h.w))) { return 100.0; }
    vec2 sl = h.yz-vec2(h.x);
    float twist = h.x-h.y-h.z+h.w;
    float c = height-h.x-dot(uv,sl)-twist*uv.x*uv.y;
    if (c<=0.0) { return 0.0; }
    float m = dy-dot(vel,sl)-twist*dot(uv,vel.yx);
    float q = -twist*vel.x*vel.y;
    float disc = m*m-4.0*q*c;
    if (disc>=0.0) {
        float denom = sqrt(disc)-m;
        if (denom>0.0000001) {
            float root = 2.0*c/denom;
            if (root<=span) { return root; }
        }
    }
    return 100.0;
}

vec4 corners(ivec2 cell, int index) {
    int j = (cell.y%768+768)%768;
    int k = (j+1)%768;
    int i = cell.x;
    return vec4(texelFetch(cutTex,ivec2(i,j),0)[index],texelFetch(cutTex,ivec2(i+1,j),0)[index],
                texelFetch(cutTex,ivec2(i,k),0)[index],texelFetch(cutTex,ivec2(i+1,k),0)[index]);
}

// Grid X follows the parabolic rail cut. Solve the exit on either
// side of its apex, then intersect a short chord in the finest cell.
float exitSpan(vec2 g, vec2 speed, float bend, float size) {
    vec2 block = floor(g/size);
    float z = (size*(block.y+1.0)-g.y)/speed.y;
    float dx = g.x-block.x*size;
    float disc = speed.x*speed.x-4.0*bend*(size-dx);
    float span = 0.0;
    if (speed.x > 0.0 && disc > 0.0) {
        span = 2.0*(size-dx)/(speed.x+sqrt(disc));
    } else {
        float v = sqrt(speed.x*speed.x+4.0*bend*dx);
        if (speed.x > 0.0) { span = 0.5*(speed.x+v)/bend; }
        else { span = 2.0*dx/max(0.000001,v-speed.x); }
    }
    return min(z,span);
}

float hillside(vec3 eye, vec3 ray) {
    if (ray.y>=1.17*max(0.0,ray.x)) { return 134.0; }
    float bend = curveX(ray.z)/0.047;
    vec2 speed = vec2(ray.x/0.047,16.0*ray.z);
    vec2 origin = vec2(eye.x/0.047+271.5,16.0*lineZ()-0.5);
    float a = 0.0;
    float coarse = 0.0;
    float fine = 0.0;
    for (int i = 0; i < 520; i++) {
        if (a > 74.0) { break; }
        float t = a+0.000021;
        vec2 g = origin+t*vec2(speed.x-bend*t,speed.y);
        vec2 v = vec2(speed.x-2.0*bend*t,speed.y);
        if (g.x < 1.0 || g.x >= 639.0) { break; }
        float y = eye.y+a*ray.y;
        if (g.x<292.0 && y>0.48 && ray.y>=0.0 && v.x<=0.0) { break; }
        if (t >= coarse) {
            coarse = t+exitSpan(g,v,bend,16.0);
            ivec2 tile = ivec2(int(g.x)/16,((int(floor(g.y))+768)%768)/16);
            float top = texelFetch(peakTex,tile,0).x;
            if (min(y,eye.y+ray.y*coarse)>top+0.0001) {
                a = coarse;
                continue;
            }
        }
        if (t >= fine) {
            fine = t+exitSpan(g,v,bend,4.0);
            ivec2 tile = ivec2(int(g.x)/4,((int(floor(g.y))+768)%768)/4);
            float top = texelFetch(ledgeTex,tile,0).x;
            if (min(y,eye.y+ray.y*fine)>top+0.0001) {
                a = fine;
                continue;
            }
        }
        vec2 cell = floor(g);
        float b = t+exitSpan(g,v,bend,1.0);
        vec4 h = corners(ivec2(cell),0);
        vec2 uv = origin+a*vec2(speed.x-bend*a,speed.y)-cell;
        vec2 chord = vec2(speed.x-bend*(a+b),speed.y);
        float root = cutPatch(h,uv,chord,y,ray.y,b-a);
        if (root < 99.0) { return a+root; }
        a = b;
    }
    return 134.0;
}
float sunlight(vec3 p) {
    float x = p.x-curveX(p.z);
    float z = p.z+lineZ()+0.547*x+0.166*p.y;
    float sun = periodic(vec2(0.51*x,z),13.0);
    float leaf = periodic(vec2(2.17*x,z),136.0);
    float bole = ridge(saw(z-0.43,8.0)-4.0,0.17);
    float mast = ridge(saw(p.z+lineZ()+0.732*(x+1.654)-4.1,12.0)-6.0,0.116);
    return 1.0-0.87*sat(smoothstep(0.591,0.841,sun+leaf*0.273)+bole+mast);
}

// The fallen needles lie at different angles on the ballast and sleepers.
vec3 litter(vec3 base, float x, float z, float d) {
    if (d>15.0 || abs(x)>1.81) { return base; }
    float cover = periodic(vec2(1.83*x,z),41.0);
    if (cover < 0.32) { return base; }
    vec2 grid = vec2(17.0*x,16.0*z);
    vec2 cell = vec2(floor(grid.x),saw(floor(grid.y),768.0));
    vec2 p = fract(grid)-vec2(0.5);
    float id = hashCell(cell);
    vec2 a = turn(p,16.41*id);
    vec2 b = turn(p+vec2(0.091,-0.042),29.1*id);
    float gap = min(max(abs(a.x)-0.023,abs(a.y)-0.31),max(abs(b.x)-0.033,abs(b.y)-0.36));
    float aa = clamp(9.1*d/min(resolution.y,1.26*resolution.x),0.018,0.331);
    float coverTip = 1.0-smoothstep(-aa,aa,gap);
    float seeds = smoothstep(0.39,0.78,cover+0.24*id);
    return mix(base,vec3(1.19,0.51,0.027)*(0.39+0.71*id),gold*seeds*coverTip*(1.0-smoothstep(5.0,15.0,d)));
}

vec3 gravel(vec3 p, vec3 rd, float dist) {
    float x = p.x-curveX(p.z);
    float z = p.z+lineZ();
    vec4 cell = slopeData(x,p.z);
    float h = 0.033+0.0013*dist;
    float dx = slopeData(x+h,p.z).x-slopeData(x-h,p.z).x;
    float dz = slopeData(x,p.z+h).x-slopeData(x,p.z-h).x;
    vec3 n = normalize(vec3(-dx,h*2.0,-dz));
    float grit = periodic(vec2(x*25.13+2.9*p.y,z),1311.0);
    float shard = periodic(vec2(x*63.3-23.79*p.y,z),2719.0);
    float line = periodic(vec2(12.1*x-32.0*p.y,z),531.0);
    float silt = 0.38*cell.y+0.58*cell.w+0.63*grit;
    float sun = sunlight(p);
    float key = sat(dot(n,sunward())+0.33*shard);
    float gloss = pow(sat(dot(reflect(rd,n),sunward())),9.0);
    vec3 mineral = mix(vec3(0.059,0.036,0.029),vec3(0.649,0.545,0.498),sat(silt-0.192));
    float dry = smoothstep(0.49,0.717,cell.z+grit*0.211);
    float edge = smoothstep(1.07,2.61,abs(x));
    mineral = mix(mineral,vec3(0.654,0.314,0.042)*(0.3+line),dry*edge*0.43);
    mineral *= 0.338+0.64*line+0.68*shard;
    float fall = smoothstep(0.721,0.919,grit+shard*0.2);
    mineral = mix(mineral,vec3(1.163,0.474,0.038),fall*gold*0.79);
    float steel = abs(abs(x-0.129)-0.738);
    float timber = abs(saw(z+0.32,0.60)-0.3);
    sun *= 1.0-0.86*max(ridge(steel,0.157),ridge(x-0.09,0.108));
    mineral *= 1.0-0.793*(1.0-smoothstep(0.087,0.209,timber))*(1.0-smoothstep(1.017,1.16,abs(x)));
    if (x > 1.12) {
        // Oblique bedding planes intersect the cut. Shadow the undercut
        // and break the upper faces with a fine silvery mica grain.
        // Blocks split along the rake and across a second joint set.
        // Project the smaller seams across the escarpment and its ledges.
        float rake = x*0.98+z*0.25+0.34*cell.y+0.096*cell.z;
        float rift = -x*0.41+z*0.625+0.31*cell.y+0.041*cell.w;
        float tilt = 1.71*p.y-0.93*x+0.375*z+0.23*cell.y+0.037*grit;
        float fissure = abs(fract(tilt+0.083*cell.w)-0.5);
        float crack = min(abs(fract(rake+0.024*grit+0.41)-0.5),abs(fract(rift+0.034*line)-0.5));
        float joint = smoothstep(0.004,0.062,crack)*smoothstep(0.0,0.069,fissure);
        float layer = periodic(vec2(9.3*p.y-4.21*x,z+0.11*p.y),297.0);
        float speck = periodic(vec2(67.37*p.y-30.71*x,z+0.17*p.y),2513.0);
        float grain = periodic(vec2(117.39*x+81.3*p.y,z+0.37*x),5324.0);
        float jointLight = ridge(crack-0.067,0.013)*(0.19+layer);
        float face = sat(0.17+0.61*cell.y+0.47*layer-0.21*cell.w);
        float shardLight = smoothstep(0.31,0.73,0.61*cell.z+0.48*fract(tilt));
        float mica = pow(sat(0.67*grain+0.55*line),12.0);
        vec3 rock = mix(vec3(0.091,0.099,0.117),vec3(0.73,0.68,0.61),sq(face));
        rock *= (0.251+0.47*speck+0.69*grain)*(0.16+0.94*joint)*(0.48+0.84*shardLight);
        rock += vec3(0.21,0.19,0.159)*jointLight+vec3(0.31,0.27,0.21)*mica*grit;
        float mat = smoothstep(0.49,0.91,cell.z+0.14*grit)*smoothstep(0.04,0.81,n.y);
        rock = mix(rock,vec3(0.61,0.264,0.039)*sq(layer+0.31*line),mat);
        mineral = mix(mineral,rock,smoothstep(1.17,1.99,x));
        float ledge = slopeData(x-0.271,p.z+0.249).x;
        float bank = slopeData(x-0.72,p.z+0.67).x;
        sun *= mix(1.0,0.13+0.87*smoothstep(-0.071,0.067,min(p.y+0.097-ledge,p.y+0.263-bank)),smoothstep(1.41,2.41,x));
    }
    if (abs(x) < 1.99 && dist < 16.1) {
        // Nearest two centres give a broken stone face with a recessed
        // joint. Wrap the lattice at the same spacing as the ballast.
        vec2 pts = vec2(x*22.93,z*23.0);
        vec2 anchor = floor(pts);
        vec2 rel = fract(pts);
        float a = 4.0;
        float b = 4.0;
        vec2 axis = vec2(0.0);
        float graniteMix = 0.0;
        for (int j = 0; j < 9; j++) {
            vec2 cellId = vec2(float(j%3),float(j/3))-vec2(1.0);
            vec2 tile = anchor+cellId;
            tile = vec2(tile.x,saw(tile.y,1104.0));
            float m = hashCell(tile);
            vec2 grain = vec2(m,hashCell(tile+vec2(2437.0,17.0)));
            vec2 dr = rel-cellId-vec2(0.166)-grain*0.668;
            float r2 = dot(dr,dr);
            if (r2 < a) {
                b = a;
                a = r2;
                axis = dr;
                graniteMix = m;
            } else {
                b = min(b,r2);
            }
        }
        float face = sat(0.51+0.384*shard+dot(axis,vec2(-0.97,0.59)));
        float gap = smoothstep(0.0,0.225,b-a);
        vec3 pebble = mix(vec3(0.081,0.076,0.061),vec3(0.629,0.543,0.491),sq(graniteMix));
        pebble *= (0.16+0.93*gap)*(0.173+1.12*face);
        pebble += vec3(1.29,0.583,0.061)*sq(face)*smoothstep(0.678,0.928,shard+0.24*graniteMix)*gold;
        mineral = mix(mineral,pebble,0.698*(1.0-smoothstep(4.71,16.1,dist))*(1.0-smoothstep(1.23,1.99,abs(x))));
    }
    mineral = litter(mineral,x,z,dist);
    vec3 diffuse = vec3(0.163,0.198,0.261)+vec3(2.31,1.743,1.294)*sun*key;
    vec3 color = mineral*diffuse+vec3(0.46,0.301,0.21)*gloss*grit*sun;
    return mix(color,vec3(0.29,0.42,0.587),smoothstep(8.0,78.0,dist)*0.72);
}

// Rail, rail head, rack, fastenings and ties each have their own depth.
// Fade tooth and sleeper contrast before the gaps go subpixel.
vec4 track(vec3 eye, vec3 ray, vec4 below) {
    if (ray.y >= -0.012) { return below; }
    vec4 hit = below;
    for (int k = 0; k < 5; k++) {
        float h = 0.197;
        if (k == 1) { h = 0.151; }
        if (k == 2) { h = 0.107; }
        if (k == 3) { h = 0.081; }
        if (k == 4) { h = 0.057; }
        float d = (h-eye.y)/ray.y;
        if (d >= hit.a || d > 72.0) { break; }
        vec3 p = eye+d*ray;
        float x = p.x-curveX(p.z);
        if (abs(x) > 1.16) { continue; }
        float z = p.z+lineZ();
        float side = abs(x)-0.738;
        float gauge = abs(side);
        float u = abs(saw(z+0.3,0.60)-0.3);
        float teeth = saw(z,0.125);
        vec3 albedo = vec3(0.0);
        float spec = 0.0;
        if (k == 0 && gauge < 0.041) {
            float bevel = 1.0-smoothstep(0.029,0.041,gauge);
            albedo = mix(vec3(0.103,0.048,0.024),vec3(0.201,0.193,0.171),bevel);
            spec = 0.041+0.61*ridge(side-0.029,0.004)+0.29*ridge(side+0.023,0.009);
        } else if (k == 1 && abs(x) < 0.054) {
            // Intersect the near vertical face of the next tooth when the
            // ray passes through a gap. Distance to that face is in rail space.
            float recess = smoothstep(0.042,0.057,teeth);
            float advance = recess*(0.125-teeth)/ray.z;
            float travelD = min(advance,-0.035/ray.y);
            d += travelD;
            p = eye+d*ray;
            float wearMask = 1.0-smoothstep(5.0,18.0,d);
            float lip = ridge(teeth-0.007,0.005);
            float front = 1.0-smoothstep(0.0,0.021,-ray.y*travelD);
            float top = mix(0.48,1.0-recess,wearMask);
            albedo = vec3(0.024,0.016,0.013)+vec3(0.211,0.153,0.115)*top;
            albedo *= 0.59+0.41*front;
            spec = (0.084*top+0.238*lip*wearMask+0.091*ridge(abs(x)-0.049,0.004))*front;
        } else if (k == 2 && gauge < 0.152 && u < 0.072) {
            float r = length(vec2(gauge-0.104,u));
            float nut = 1.0-smoothstep(0.019,0.024,r);
            albedo = vec3(0.042,0.025,0.014)*(0.81+nut+0.39*ridge(r-0.037,0.004));
            spec = 0.237*ridge(r-0.021,0.003)+0.172*nut+0.059*ridge(u-0.066,0.004);
        } else if (k == 3 && (gauge < 0.068 || abs(x) < 0.068)) {
            albedo = vec3(0.032,0.017,0.011);
            spec = 0.039*ridge(gauge-0.061,0.005);
        } else if (k == 4 && u < 0.108 && abs(x) < 1.084) {
            float fiber = periodic(vec2(x*5.2,z),2381.0);
            float split = periodic(vec2(x*1.9,z),5143.0);
            albedo = mix(vec3(0.106,0.051,0.029),vec3(0.443,0.328,0.251),fiber*split);
            albedo *= (0.231+0.77*smoothstep(0.0,0.031,0.109-u))*(0.218+smoothstep(0.031,0.145,gauge));
            albedo = litter(albedo,x,z,d);
            albedo = mix(albedo,below.rgb,0.72*smoothstep(13.0,45.0,d));
        } else { continue; }
        float sun = sunlight(p);
        float wear = periodic(vec2(x*39.0,z),79.0);
        float speck = periodic(vec2(59.12*x,z),2124.0);
        albedo *= 0.39+0.537*wear+0.586*speck;
        spec *= 0.637+0.56*speck;
        if (k == 0) {
            float grazing = ridge(d-6.33-1.87*sin(2.0*clockPhase()+(2.0*step(0.0,x)-1.0)),0.684);
            spec += grazing*(0.274+0.457*speck);
        }
        vec3 lit = albedo*(vec3(0.214,0.26,0.343)+vec3(1.881,1.32,0.688)*sun);
        lit += spec*vec3(1.047,0.985,0.929)*(0.43+sun)*(0.676+wear);
        hit = vec4(mix(lit,vec3(0.27,0.389,0.57),smoothstep(14.0,69.0,d)*0.86),d);
        break;
    }
    return hit;
}

float outline(vec2 q, vec2 b) {
    vec2 s = abs(q)-b;
    return length(max(s,vec2(0.0)))+min(0.0,max(s.x,s.y));
}

vec4 powerline(vec3 eye, vec3 ray, vec4 bg) {
    vec4 hit = bg;
    float oz = lineZ()-10.1;
    float stepZ = 12.0;
    float z0 = -saw(oz,stepZ);
    for (int k = 1; k < 8; k++) {
        float z = z0+float(k)*stepZ;
        float d = z/ray.z;
        if (d > hit.a+0.49 || d > 74.0) { break; }
        float x0 = curveX(z)-1.712;
        vec2 q = eye.xy+ray.xy*d-vec2(x0,0.0);
        float width = 0.053+0.041*sat(1.0-q.y/4.91);
        if (q.x < -0.381 || q.x > 1.961 || q.y < -0.78 || q.y > 5.01) { continue; }
        bool brass = false;
        bool lens = false;
        bool rock = false;
        float e = max(abs(q.x)-width,abs(q.y-2.557)-2.25);
        float horiz = outline(q-vec2(0.814,4.38),vec2(0.941,0.033));
        e = min(e,horiz);
        float dome = length(q-vec2(0.0,4.825))-0.082;
        e = min(e,dome);
        if (dome < 0.0) { brass = true; }
        float ring = min(abs(q.y-4.547),min(abs(q.y-0.641),abs(q.y-3.584)));
        float collar = max(abs(q.x)-width-0.044,ring-0.043);
        e = min(e,collar);
        if (collar < 0.0) { brass = true; }
        float plinth = outline(q-vec2(0.0,-0.145),vec2(0.226,0.527));
        e = min(e,plinth);
        if (plinth <= 0.0) { rock = true; }
        if (q.y > 3.50) {
            if (q.x > 0.0 && q.x < 0.883 && q.y < 4.38) {
                float hoop = abs(length(q-vec2(0.88,3.5))-0.837)-0.019;
                e = min(e,hoop);
                e = min(e,abs(length(q-vec2(0.216,4.148))-0.133)-0.012);
                e = min(e,abs(length(q-vec2(0.121,3.898))-0.058)-0.008);
            }
            float c = min(abs(q.x-0.216),abs(q.x-0.907));
            float glass = max(c-0.038-0.016*cos(74.0*q.y),abs(q.y-4.393)-0.114);
            if (glass < 0.0) { lens = true; }
            e = min(e,glass);
            e = min(e,outline(q-vec2(1.712,4.247),vec2(0.022,0.151)));
            if (q.x > 0.204 && q.x < 1.712) {
                e = min(e,abs(q.y-4.291+0.115*q.x)-0.012);
            }
        }
        if (e < 0.0 && d < hit.a) {
            float glint = ridge(q.x+0.031,0.017);
            float sheen = 0.014+0.049*ridge(q.y-4.407,0.01)+0.57*glint+0.063*ridge(q.x-0.045,0.021);
            vec3 iron = vec3(0.034,0.024,0.027)+vec3(0.671,0.482,0.367)*max(0.0,sheen);
            iron += vec3(0.247,0.214,0.183)*ridge(e,0.007);
            if (brass) { iron = iron*2.68+vec3(0.163,0.073,0.01); }
            if (rock) {
                float granite = fbm(q*14.11)+0.34*noise2(q*131.47);
                iron = vec3(0.318,0.263,0.218)*sq(granite)*(0.531+1.84*ridge(q.x+0.166,0.036));
                iron += vec3(0.698,0.428,0.171)*ridge(q.y-0.369,0.01);
            }
            if (lens) { iron = vec3(0.16,0.837,0.626)*(0.696+0.64*sin(q.y*87.0)); }
            float fog = smoothstep(6.0,86.0,d);
            hit = vec4(mix(iron,vec3(0.308,0.402,0.566),fog),d);
        }
    }
    if (ray.y > 0.028) {
        // Find the nearest point on each sagging wire in the plane
        // transverse to the view. A height solve alone misses nearly
        // tangent rays when the far wire crosses the horizon.
        vec2 slope = ray.xy/ray.z;
        float footprint = 1.0/max(100.0,min(resolution.y,resolution.x*1.26));
        for (int k = 0; k < 7; k++) {
            float a = z0+float(k)*stepZ;
            if (a > 68.0 || a > hit.a*ray.z) { break; }
            vec2 origin = vec2(curveX(a),4.09)-eye.xy-slope*a;
            vec2 delta = vec2(curveX(a+stepZ)-curveX(a),0.0)-slope*stepZ;
            if (origin.y < -0.42 || origin.y+delta.y > 0.35) { continue; }
            if (abs(origin.x) > abs(delta.x)+0.38) { continue; }
            for (int i = 0; i < 2; i++) {
                vec2 start = origin+vec2(0.0,0.29*float(i));
                float sag = 0.06+0.56*float(i);
                float u = sat(-dot(start,delta)/max(0.0001,dot(delta,delta)));
                for (int j = 0; j < 3; j++) {
                    vec2 tangent = delta+vec2(0.0,sag*(2.0*u-1.0));
                    vec2 offset = start+u*delta-vec2(0.0,sag*u*(1.0-u));
                    u = sat(u-dot(tangent,offset)/max(0.0001,dot(tangent,tangent)));
                }
                float d = (a+u*stepZ)/ray.z;
                if (d <= 0.1 || d > 68.0 || d > hit.a) { continue; }
                float gap = length(start+u*delta-vec2(0.0,sag*u*(1.0-u)));
                float px = 0.67*footprint*d;
                float mask = 1.0-smoothstep(0.011-px,0.011+px,gap);
                if (mask > 0.0) {
                    vec3 tint = mix(vec3(0.035,0.025,0.017),vec3(0.42,0.54,0.761),smoothstep(12.0,67.0,d));
                    hit = vec4(mix(hit.rgb,tint,mask),d);
                }
            }
        }
    }
    return hit;
}

vec4 verge(vec3 eye, vec3 ray, vec4 bg, float t) {
    if (ray.y>0.21 || (ray.x<0.0 && ray.y>0.0)) { return bg; }
    float side = 2.0*step(0.0,ray.x)-1.0;
    float bend = curveX(ray.z);
    float dist = bg.a;
    vec3 color = bg.rgb;
    for (int k = 0; k < 9; k++) {
        float f = float(8-k);
        float x = side*(1.191+0.079*f+0.017*f*f);
        float dx = x-eye.x;
        float disc = ray.x*ray.x-4.0*bend*dx;
        if (disc < 0.0) { continue; }
        float d = 2.0*abs(dx)/max(0.0001,abs(ray.x)+sqrt(disc));
        if (d > bg.a || d>16.0) { continue; }
        vec3 p = eye+d*ray;
        float z = p.z+lineZ();
        float grid = z*6.0+2.43*f;
        float rootZ = p.z+(0.5-fract(grid))/6.0;
        vec4 bank = slopeData(x,rootZ);
        float y = p.y-bank.x;
        if (y<0.0 || y>0.49) { continue; }
        float seed = periodic(vec2(x*3.77,rootZ+lineZ()),47.0);
        float mass = smoothstep(0.31,0.68,0.81*seed+0.36*bank.z);
        float reach = mass*(0.139+0.023*f)*smoothstep(0.11,0.41,bank.z);
        if (y>reach || reach<0.013) { continue; }
        float v = y/reach;
        float sway = windage*sin(3.0*t+0.91629786*z+0.53*f);
        float row = grid;
        float tuft = hashCell(vec2(saw(floor(row),288.0),f));
        float lateral = fract(row)-0.5;
        float phase = lateral*(19.0-12.11*v)+tuft*7.35+(2.9*sway+2.1*seed-1.0)*v*v;
        float h = 0.61+0.39*cos(floor(phase)*4.37+tuft*6.1);
        float lengthMask = 1.0-smoothstep(0.69,1.02,v*(1.0+0.51*abs(lateral))/max(0.19,h));
        float width = 0.34*(1.0-v*0.83);
        float aa = clamp(41.0*d/min(resolution.y,resolution.x*1.26),0.08,0.47);
        float tip = 1.0-smoothstep(width-aa,width+aa,abs(fract(phase)-0.5));
        float stem = mix(tip,width*2.0,smoothstep(0.26,0.47,aa));
        float opacity = stem*lengthMask*(1.0-smoothstep(0.31,0.5,abs(lateral)))*(1.0-smoothstep(9.0,16.0,d));
        opacity *= smoothstep(0.013,0.061,reach);
        if (opacity<0.019) { continue; }
        vec3 foliage = mix(vec3(0.123,0.139,0.041),vec3(1.39,0.593,0.049),sat(gold*tuft+0.71*v));
        foliage *= (0.23+1.18*v)*(0.31+0.81*sunlight(p))*(0.41+0.91*h);
        color = mix(color,foliage,opacity);
        if (opacity>0.41) { dist = d; }
    }
    return vec4(color,dist);
}

vec4 draw(vec2 uv) {
    float t = clockPhase();
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float d = hillside(eye,ray);
    vec4 hit = vec4(0.0);
    if (d < 120.0) {
        vec3 p = eye+ray*d;
        vec3 base = gravel(p,ray,d);
        if (d > 46.0) { base = mix(base,alpine(ray,t),smoothstep(46.0,69.0,d)); }
        hit = vec4(base,d);
    } else {
        hit = vec4(alpine(ray,t),d);
    }
    hit = track(eye,ray,hit);
    hit = verge(eye,ray,hit,t);
    hit = powerline(eye,ray,hit);
    float lobe = pow(sat(dot(ray,sunward())),59.0);
    if (lobe<0.00001) { return hit; }
    vec2 q = ray.xy/ray.z-sunward().xy/sunward().z;
    float gleam = 0.0;
    for (int i = 0; i < 6; i++) {
        vec2 v = turn(q,0.523598776*float(i)+0.07);
        gleam += ridge(v.x,0.003+0.031*abs(v.y))*ridge(v.y,0.123);
    }
    float core = ridge(length(q),0.023)+0.17*ridge(length(q),0.093);
    hit = vec4(hit.rgb+vec3(8.11,5.31,2.27)*sunburst*(core+0.14*gleam)*smoothstep(3.0,13.0,hit.a),hit.a);
    hit = vec4(hit.rgb+vec3(0.21,0.13,0.056)*lobe*sunburst,hit.a);
    return hit;
}

void main() { fragColor = draw(v_texCoord); }
