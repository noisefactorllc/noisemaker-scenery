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
uniform highp sampler2D rootsTex;
uniform highp sampler2D tilesTex;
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

vec3 sunward() { return normalize(vec3(-1.079,0.389,0.877)); }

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
    float coast = -0.151-0.162*ridge(x+1.032,0.365)+0.019*(fbm(vec2(x*36.0,4.3))-0.46);
    if (y < coast) {
        vec2 water = ray.xz/max(0.06,-ray.y);
        float glimmer = fbm(water*vec2(15.23,48.13)+wind);
        float stripe = fbm(vec2(24.91*x,1.3+4.211*y)+wind*0.3);
        float bank = exp((y-coast)*9.3);
        vec3 jade = mix(vec3(0.025,0.485,0.581),vec3(0.026,0.167,0.182),bank);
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
        mass += 0.059*ridge(u-0.169,0.093)-0.134*ridge(u+0.563,0.235)*smoothstep(1.0,3.0,f);
        if (y > mass+0.219) { continue; }
        float jag = abs(fbm(vec2(pos,f))-0.493);
        float h = mass+0.224*jag-0.034+0.079*abs(noise2(vec2(pos*1.793,f+0.032))-0.57);
        h += 0.037*(fbm(vec2(pos*7.41,3.51))-0.5);
        h += 0.029*ridge(u+0.254,0.029);
        float d = h-y;
        if (d < -0.002) { continue; }
        vec2 cliff = vec2(pos,y*6.77);
        float bed = fbm(cliff*4.41);
        float ice = fbm(vec2(4.3*pos+27.41*d,y*15.81)+vec2(bed*1.46));
        float cut = fbm(vec2(pos-d*4.17,2.65*y)*8.12+vec2(ice*0.63));
        float fissure = noise2(vec2(pos-d*7.8,y*4.629)*21.62);
        float glint = sat((ice*0.993+cut*0.56-0.697)*2.6);
        float forest = fbm(vec2(61.31*u,42.73*y));
        float glacier = smoothstep(0.134,0.193,y+0.306*(ice-0.451)+0.104*(cut-0.5)+0.086*sat(2.518*d)-0.071*f+snowline*0.071);
        vec3 shade = mix(vec3(0.044,0.099,0.187),vec3(0.179,0.199,0.219),f*0.27);
        vec3 sunlit = vec3(0.882,0.631,0.34)*(0.27+cut*1.18);
        vec3 granite = mix(shade,sunlit,glint)*(0.69+0.574*fissure);
        vec3 snow = mix(vec3(0.237,0.393,0.719),vec3(1.78,1.68,1.49),smoothstep(0.452,0.758,cut+0.266*glint));
        vec3 rock = mix(granite,snow,glacier);
        float strata = fbm(vec2(101.7*u-49.8*y,287.9*y-122.3*d)+vec2(ice*3.21));
        float chasm = smoothstep(0.0,0.13,abs(strata+0.17*cut-0.583));
        rock *= (0.89+0.284*strata)*(1.0-0.51*(1.0-chasm)*smoothstep(0.021,0.117,d));
        float woods = sat((0.074-y)*12.0+(forest-0.6)*2.44);
        rock = mix(rock,mix(vec3(0.032,0.093,0.084),vec3(0.272,0.243,0.094),glint*forest),woods);
        rock += vec3(0.446,0.265,0.057)*sq(glint)*smoothstep(0.48,0.83,forest)*woods;
        float haze = (0.244-0.042*f)+0.144*exp(-sq((y+0.06)*5.3));
        rock = mix(rock,vec3(0.155,0.388,0.675),haze);
        float cover = smoothstep(-0.0015,0.0015,d);
        result += transmission*cover*rock;
        transmission *= 1.0-cover;
        if (transmission == 0.0) { return result; }
    }
    float vapor = fbm(p*vec2(3.22,16.0)+wind);
    float streak = fbm(p*vec2(7.4,41.6)+vec2(vapor*2.04)+wind);
    vec3 sky = mix(vec3(0.247,0.668,1.388),vec3(0.017,0.138,0.497),smoothstep(0.102,0.419,y));
    sky += vec3(0.745,0.792,0.706)*smoothstep(0.51,0.809,vapor*0.63+streak*0.493);
    sky += vec3(1.721,0.89,0.352)*pow(lobe,15.0);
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
float elevation(vec3 p) {
    return slopeData(p.x-curveX(p.z),p.z).x;
}

float hillside(vec3 eye, vec3 ray) {
    // The cliff rises at most 1.131 times lateral travel minus an
    // offset. Below the track the lake bank is always below the eye.
    if (ray.y >= 1.14*max(0.0,ray.x)) { return 134.0; }
    float d = 0.619;
    float last = d;
    for (int j = 0; j < 102; j++) {
        vec3 q = eye+ray*d;
        float x = q.x-curveX(q.z);
        // Once past the bend apex the cut can only fall away.
        if (x < 0.97 && q.y > 0.48 && ray.y >= 0.0 && ray.x <= 0.0086*(0.58+0.89*curve)*q.z*ray.z) { break; }
        if (x < -12.42 || q.z > 74.0) { break; }
        float h = slopeData(x,q.z).x;
        if (h >= q.y) {
            for (int k = 0; k < 5; k++) {
                float probe = (d+last)*0.5;
                vec3 p = eye+ray*probe;
                if (p.y > elevation(p)) { last = probe; } else { d = probe; }
            }
            return (d+last)*0.5;
        }
        last = d;
        d += max(0.047+0.034*d,0.341*(q.y-h));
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
    return 1.0-0.816*sat(smoothstep(0.626,0.891,sun+leaf*0.281)+bole+mast);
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
        vec3 oldStone = mineral;
        float tilt = 2.11*p.y+2.79*x;
        float fault = periodic(vec2(tilt,z),47.0);
        float seam = saw(tilt+0.87*fault+0.626*cell.y+0.068*grit,1.0);
        float face = periodic(vec2(117.3*x+127.1*p.y,z),3982.0);
        float grit2 = periodic(vec2(318.5*p.y-73.45*x,z),13712.0);
        float cleft = smoothstep(0.0,0.172,seam)*(1.0-smoothstep(0.84,1.0,seam));
        mineral *= (0.49+0.68*fault)*(0.441+0.607*cleft)*(0.36+0.89*face+0.31*grit2);
        mineral += vec3(0.406,0.354,0.319)*ridge(seam-0.841,0.081)*sq(shard+face*0.18);
        mineral += vec3(0.771,0.636,0.518)*pow(grit2,12.0)*face*face;
        mineral = mix(oldStone,mineral,smoothstep(1.12,1.74,x));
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
    vec3 diffuse = vec3(0.118,0.145,0.22)+vec3(2.131,1.516,1.068)*sun*key;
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
            albedo = mix(vec3(0.103,0.048,0.024),vec3(0.328,0.309,0.268),bevel);
            spec = 0.041+0.57*ridge(side-0.029,0.004)+0.29*ridge(side+0.023,0.009);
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
            albedo = mix(albedo,below.rgb,0.72*smoothstep(13.0,45.0,d));
        } else { continue; }
        float sun = sunlight(p);
        float wear = periodic(vec2(x*39.0,z),79.0);
        float speck = periodic(vec2(59.12*x,z),2124.0);
        albedo *= 0.39+0.537*wear+0.586*speck;
        spec *= 0.637+0.56*speck;
        if (k == 0) {
            float grazing = ridge(d-6.33-1.87*sin(2.0*clockPhase()+sign(x)),0.684);
            spec += grazing*(0.274+0.457*speck);
        }
        vec3 lit = albedo*(vec3(0.185,0.215,0.288)+vec3(1.458,0.923,0.421)*sun);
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

// Approximate a whorl of drooping larch boughs in cylindrical coordinates.
// The individual sprays are resolved at several depths in the tree.
vec4 bole(vec3 ro, vec3 rd, vec4 bg, vec4 axis, float seed, float t, bool sentinel) {
    vec4 hit = bg;
    float height = axis.w;
    float r = 0.192*height;
    vec3 rel = axis.xyz-ro;
    float mid = dot(rel.xz,rd.xz)/max(0.01,dot(rd.xz,rd.xz));
    vec3 local = (rd*mid-rel)/height;
    float span = length(local.xz);
    float q = mid/height;
    if (span > 0.201 || q < -0.21 || mid-r*1.72 > bg.a || local.y < -0.24 || local.y > 1.22) { return bg; }
    float barkR = 0.0018+0.023*sat(1.0-local.y);
    float d = mid-height*sqrt(max(0.0,sq(barkR)-sq(span))/max(0.02,dot(rd.xz,rd.xz)));
    if (span < barkR && d < bg.a && d > 0.0 && local.y < 0.921 && local.y > -0.017) {
        vec3 p = rd*d-rel;
        vec2 n = normalize(p.xz);
        float light = sat(dot(n,normalize(vec2(-0.846,0.54))));
        float detail = fbm(vec2(14.01*n.x+5.77*n.y,5.216*p.y));
        float groove = noise2(vec2(46.19*n.x+8.7*n.y,15.87*p.y)+vec2(detail*3.18));
        vec3 bark = vec3(0.289,0.181,0.093)*sq(0.471+detail)*(0.126+groove*1.061);
        bark *= vec3(0.336,0.389,0.453)+vec3(1.944,1.24,0.538)*light;
        float knot = noise2(vec2(162.3*n.x+115.77*n.y,69.11*p.y)+vec2(groove*4.36));
        bark *= 0.308+knot*1.023+0.391*detail;
        bark += vec3(0.153,0.138,0.098)*sq(knot)*smoothstep(0.5,0.74,groove);
        hit = vec4(bark,d);
    }

    // Forks grow out on radial axes. Successive ranks alternate sides
    // and bend under the weight of the finer pendulous shoots.
    if (sentinel) {
        for (int j = 0; j < 13; j++) {
            float k = float(j);
            float a = 2.4*k+seed*10.37+0.34*sin(k*5.12+seed*91.0);
            vec2 axisB = vec2(cos(a),sin(a));
            vec2 plane = vec2(-axisB.y,axisB.x);
            float c = dot(plane,rd.xz);
            if (abs(c) < 0.029) { continue; }
            float d0 = dot(plane,rel.xz)/c;
            if (d0 < 0.128 || d0 > hit.a) { continue; }
            vec3 p = (rd*d0-rel)/height;
            float s = dot(p.xz,axisB);
            if (s < 0.0 || s > 0.201 || p.y < 0.12 || p.y > 1.0) { continue; }
            float sway = 0.47*windage*sin(2.0*t+6.0*seed+9.1*p.y+2.13*k)*s;
            float tier = (p.y+(0.38+0.24*cos(seed*7.0+k*12.97))*s-1.86*s*s)*6.38+0.438*k+0.34*cos(k*2.7+seed*18.1)+0.093*k*p.y+sway;
            float rank = floor(tier);
            float h = hashCell(vec2(k,rank));
            float tip = 0.031+0.214*(1.076-p.y)*(0.52+0.48*h);
            float v = s/min(tip,0.2);
            if (v > 1.0) { continue; }
            float x = s*(85.0+48.6*h);
            float offset = fract(tier)-0.52+0.007*sin(2.64*x)+0.023*sin(0.69*x+6.28*h);
            float noiseA = noise2(vec2(x*2.0,offset*19.0)+vec2(h*83.0));
            float jets = fract(x+0.29*noiseA+0.172*sign(offset))-0.5;
            float stems = abs(offset)-(0.002+0.018*(1.0-v));

            float forks = abs(jets-1.83*abs(offset));
            float spray = (0.038+0.204*noiseA)*sin(3.064*v)+0.034;
            float fuzz = noise2(vec2(x*6.91,offset*52.7)+vec2(21.14*h));
            float hairs = abs(fract(26.0*offset+1.241*jets)-0.5);
            float coverage = 0.063+0.48*sq(fuzz)+0.116*noiseA-0.396*hairs;
            coverage += 0.125*(1.0-smoothstep(0.024,0.131,abs(offset)));
            float leaf = smoothstep(-0.029,0.047,coverage-forks)*(1.0-smoothstep(spray*0.46,spray,abs(offset)));
            float stick = (1.0-smoothstep(-0.007,0.009,stems))*(1.0-smoothstep(0.56,1.0,v));
            float opacity = max(stick,leaf)*smoothstep(0.029,0.362,abs(c));
            opacity *= (1.0-smoothstep(0.885,0.991,p.y))*smoothstep(0.12,0.28,p.y)*(1.0-smoothstep(0.86,1.0,v));
            if (opacity < 0.01) { continue; }
            float key = sat(0.72+0.234*axisB.y-0.24*axisB.x+0.58*offset);
            vec3 leafCol = vec3(2.49,1.16,0.02)*sq(key)*(0.37+fuzz)*(0.17+1.41*noiseA);
            leafCol += vec3(0.135,0.042,0.009);
            vec3 barkCol = vec3(0.157,0.072,0.029)*(noiseA+0.217)*(0.318+key);
            leafCol += vec3(1.0,0.317,0.031)*sq(fuzz)*sq(key);
            vec3 lit = mix(leafCol,barkCol,stick);
            hit = vec4(mix(hit.rgb,lit,opacity),d0);
        }
    }
    // Sample along a chord of the conifer. Use tree-local coordinates
    // for the shadowed bark, stalks, branching sprays and sunlit tips.
    float span2 = sq(span);
    float slope2 = max(0.01,dot(rd.xz,rd.xz));
    for (int i = 0; i < 10; i++) {
        float side = 1.0;
        if (i >= 5) { side = -1.0; }
        float shell = 0.023+0.038*abs(float(i)-4.5);
        shell *= 1.0-0.175*sq(sin(57.1*seed+float(i)*0.42));
        if (span2 > sq(shell)) { continue; }
        float along = side*sqrt(max(0.0,sq(shell)-span2)/slope2);
        float z = mid+along*height;
        if (z >= hit.a || z < 0.17) { continue; }
        vec3 u = local+rd*along;
        float l = length(u.xz);
        if (u.y < 0.111 || u.y > 1.0 || l > 0.222*(1.0-u.y)+0.067) { continue; }
        float a = atan(u.z,u.x);
        float bough = sin(4.0*a+seed*15.3);
        float sway = 0.024*windage*cos(2.0*t+seed*17.0+u.y*8.6)*l;
        vec2 needleUV = vec2(u.x+0.79*u.z,u.y+0.211*u.z+sway)*height;
        float mass = noise2(needleUV*5.39);
        float whorl = (u.y+sway+0.21*l-0.456*l*l)*15.31+0.31*bough;
        float ring = floor(whorl);
        float phase = a*1.273239545+ring*0.618+seed;
        float twist = fract(phase)-0.5;
        float serial = floor(phase);
        float tip = 0.611+0.481*hashCell(vec2(ring,serial-8.0*floor(serial/8.0)));
        float reach = 0.185*(1.039-u.y)*tip+0.019*mass+0.029;
        float v = l/reach;
        if (v > 1.07) { continue; }
        float lane = fract(whorl)-0.501-0.118*twist;
        float twig = sin(34.0*twist+1.21*ring);
        float branch = abs(lane);
        float bark = 1.0-smoothstep(0.013,0.046+0.16*z/71.0,branch);
        float spine = abs(lane-0.157*abs(twig));
        float spray = noise2(needleUV*23.77+vec2(seed*21.0));
        float fine = noise2(needleUV*95.72);
        float leaflets = 0.48*mass+0.26*spray+0.374*fine-0.288*abs(twist);
        float fill = leaflets-0.162*v-0.184-1.19*min(spine,branch);
        float opacity = smoothstep(-0.061,0.103,fill)*smoothstep(0.0,0.23,1.065-v);
        opacity *= smoothstep(0.122,0.26,u.y+0.122*mass-0.079);
        float stick = bark*sat(1.17-1.46*abs(twist))*(1.0-smoothstep(0.43,0.98,v));
        opacity = max(stick,opacity);
        opacity *= (0.53+0.47*smoothstep(0.013,0.104,l));
        opacity *= smoothstep(0.0,0.031,shell-span);
        opacity *= 1.0-smoothstep(0.883,1.0,u.y);
        opacity *= 1.0-smoothstep(0.28,0.501,abs(twist));
        if (sentinel) { opacity *= 0.247+0.64*smoothstep(6.0,14.0,z); }
        if (opacity < 0.029) { continue; }
        float direct = sat(0.321+0.538*dot(normalize(u.xz),vec2(-0.881,0.466))+0.232*mass+0.21*v);
        float glow = sat(0.08+0.61*direct+0.297*v+0.524*(spray-0.51)+0.51*(fine-0.5));
        float sun = smoothstep(0.934,1.032,seed+gold);
        vec3 spruce = vec3(0.063,0.075,0.026)*(0.127+2.75*sq(glow));
        vec3 autumn = mix(vec3(0.114,0.044,0.007),vec3(2.267,1.037,0.025),sq(glow)*glow);
        vec3 leaf = mix(spruce,autumn,sun);
        leaf += vec3(0.34,0.172,0.044)*pow(fine,6.0)*sun;
        leaf *= (0.26+1.31*v)*(0.14+1.17*mass);
        leaf = mix(leaf,vec3(0.045,0.022,0.012),stick);
        float mist = smoothstep(10.0,43.0,z);
        leaf = mix(leaf,vec3(0.228,0.343,0.511),mist*0.31);
        hit = vec4(mix(hit.rgb,leaf,opacity),z);
    }
    return hit;
}

vec4 forest(vec3 ro, vec3 rd, vec4 bg, float t) {
    vec4 hit = bg;
    ivec2 tile = clamp(ivec2(floor(32.0*rd.xy/rd.z))+ivec2(48,40),ivec2(0),ivec2(95,79));
    vec4 masks = texelFetch(tilesTex,tile,0);
    for (int group = 0; group < 4; group++) {
        uint bits = uint(masks[group]);
        for (int k = 0; k < 24; k++) {
            if (bits == 0u) { break; }
            uint first = bits & (~bits+1u);
            int slot = int(floatBitsToUint(float(first)) >> 23u)-127;
            bits = bits & (bits-1u);
            int j = group*24+slot;
            vec4 axis = texelFetch(rootsTex,ivec2(0,j),0);
            float z = axis.z;
            if (z < -1.87 || z > 44.0 || z > hit.a*rd.z+2.76) { continue; }
            vec3 p = ro+rd*(z/rd.z);
            if (abs(p.x-axis.x) > 0.39*axis.w || p.y > axis.y+axis.w*1.32 || p.y < axis.y-0.32*axis.w) { continue; }
            float seed = hashCell(vec2(float(j),29.0));
            vec4 tree = bole(ro,rd,hit,axis,seed,t,group == 2 && j%8 == 1);
            float mask = smoothstep(-1.87,-0.56,z)*(1.0-smoothstep(35.0,44.0,z));
            if (tree.a < hit.a) {
                hit = vec4(mix(hit.rgb,tree.rgb,mask),tree.a);
            }
        }
    }
    return hit;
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
    hit = powerline(eye,ray,hit);
    hit = forest(eye,ray,hit,t);
    float lobe = pow(sat(dot(ray,sunward())),27.0);
    hit = vec4(hit.rgb+vec3(0.974,0.566,0.235)*lobe*sunburst,hit.a);
    return hit;
}

void main() { fragColor = draw(v_texCoord); }
