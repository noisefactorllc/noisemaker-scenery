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
uniform float twist;
uniform float lightning;
uniform float sunbreak;
uniform float wind;
uniform float focus;
uniform float motes;
uniform highp sampler2D hillsTex;
uniform highp sampler2D stormTex;
uniform highp sampler2D seedsTex;
uniform highp sampler2D cropTex;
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

vec3 camera() {
    float t = 6.28318531*fract(time);
    return vec3(0.41*(travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(altitude-0.5)+0.04*sin(3.0*t),0.86*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = 6.28318531*fract(time);
    vec2 plane = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.42);
    plane = turn(plane,0.019*sin(t)+0.007*cos(3.0*t));
    vec2 yz = turn(vec2(plane.y,0.986),-0.107+0.039*(altitude-0.5)+0.014*sin(2.0*t));
    vec2 xz = turn(vec2(plane.x,yz.y),0.081*(travel-0.5)-0.028*cos(t)+0.254*(1.0-smoothstep(0.637,1.32,resolution.x/resolution.y)));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
float pulse(float phase) {
    float p = abs(fract(phase+0.5)-0.5);
    return exp(-187.0*p)+0.57*exp(-371.0*abs(p-0.021));
}
float strike() {
    return lightning*(pulse(fract(time)-0.002)+0.81*pulse(fract(time)-0.639));
}

vec3 fieldData(vec2 p) {
    vec2 coord = p/vec2(0.25,0.19)+vec2(255.5,10.5);
    ivec2 k = clamp(ivec2(floor(coord)),ivec2(0),ivec2(510,382));
    vec2 w = fract(coord);
    vec3 a = texelFetch(hillsTex,k,0).xyz;
    vec3 b = texelFetch(hillsTex,k+ivec2(1,0),0).xyz;
    vec3 c = texelFetch(hillsTex,k+ivec2(0,1),0).xyz;
    vec3 d = texelFetch(hillsTex,k+ivec2(1),0).xyz;
    return mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}
float rut(vec2 p) {
    float x = p.x+0.293*p.y+0.057*sin(1.24*p.y)-0.051;
    return abs(abs(x)-0.356);
}
float furrow(vec2 p) {
    float rutDepth = 0.037+0.007*sin(p.y*6.21+1.6*sin(p.x*10.0));
    return -rutDepth*(1.0-smoothstep(0.023,0.214,rut(p)))*(1.0-smoothstep(8.1,15.1,p.y));
}
float fieldHit(vec3 eye, vec3 rd) {
    if (rd.y > 0.039) { return 131.0; }
    float t = max(1.09,(eye.y-0.91)/max(0.061,-rd.y));
    float past = t;
    float g = max(0.3,length(rd.xz));
    for (int i = 0; i < 154; i++) {
        vec3 p = eye+t*rd;
        if (p.z > 69.0 || abs(p.x) > 63.31) { break; }
        float h = fieldData(p.xz).x;
        if (p.z < 15.1) { h += furrow(p.xz); }
        if (p.y < h) {
            for (int j = 0; j < 5; j++) {
                float probe = 0.5*(past+t);
                vec3 r = eye+probe*rd;
                if (r.y > fieldData(r.xz).x+furrow(r.xz)) { past = probe; } else { t = probe; }
            }
            return 0.5*(past+t);
        }
        past = t;
        t += (0.057+0.0231*t*g)/g;
    }
    return 131.0;
}
float keyLight(vec2 p, float t) {
    float ray = 0.24*p.x-0.77*p.y+sin(0.713*p.y+0.27*p.x)+0.62*sin(t*2.0);
    float v = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2(sin(t),cos(t)));
    float level = smoothstep(0.53,0.81,v);
    float ridge = exp(-sq(0.16*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.31+0.81*max(level,ridge))*(0.181+0.96*sunbreak);
}
vec3 fieldLight(vec3 p, float t, float depth) {
    vec2 g = p.xz;
    vec3 land = fieldData(g);
    float sway = sin(1.27*g.y-2.71*g.x+4.0*t)+0.43*sin(4.16*g.y+1.41*g.x+2.0*t);
    vec2 q = vec2(g.x+0.27*g.y+0.23*sin(g.y+0.16*g.x),g.y);
    float stripe = sq(sin(39.0*q.x+8.0*land.x));
    float fur = noise2(q*vec2(57.0,16.0)+vec2(sway*0.74,0.0));
    float heads = noise2(q*97.0+vec2(3.47*sway));
    float shoal = noise2(g*0.773+vec2(cos(3.0*t),sin(t)));
    float tissue = fbm(vec2(q.x*6.61,q.y*1.13)+vec2(sway*0.041));
    float sun = keyLight(g,t);
    // Apply the same shallow, compressed wheel rut to shading and to the blade roots.
    vec2 slope = land.yz;
    if (p.z < 15.1) {
        vec2 du = vec2(0.019,0.0);
        slope += vec2(furrow(g+du)-furrow(g-du),furrow(g+du.yx)-furrow(g-du.yx))/0.038;
    }
    vec3 n = normalize(vec3(-slope.x,1.0,-slope.y));
    float side = sat(dot(n,normalize(vec3(0.861,0.33,0.29)))+0.19*shoal);
    float hillSun = exp(-sq(0.229*(p.x-12.1))-sq(0.536*(p.z-18.89)));
    side += hillSun*0.46;
    float v = 0.21+0.66*sun+0.34*tissue;
    float windward = sat(0.42+0.34*sway+0.51*shoal);
    vec3 green = mix(vec3(0.042,0.079,0.023),vec3(0.19,0.21,0.023),0.61*smoothstep(0.26,0.71,windward));
    float tint = sq(sun)*sq(0.18+1.29*side);
    vec3 col = green*0.51*(0.51+side);
    col += (green*2.21+vec3(0.39,0.293,0.048)*v)*tint;
    float proximity = 1.0-smoothstep(7.0,34.0,depth);
    col *= (0.43+0.89*tissue+0.24*windward)*(0.86+proximity*(0.38*(stripe-0.5)+0.57*(fur-0.5)+0.29*(heads-0.41)));
    if (p.z < 15.1) {
        float dirt = fbm(g*12.31);
        float track = (1.0-smoothstep(0.037,0.166,rut(g)+0.051*(dirt-0.53)))*(1.0-smoothstep(7.3,15.1,p.z));
        vec3 clay = vec3(0.115,0.059,0.019)*(0.24+0.64*sun)*(0.21+sq(dirt)+0.49*sq(fur)+0.27*side);
        float scuff = noise2(vec2((g.x+g.y*0.33)*104.0,g.y*21.6));
        clay *= 0.63+0.71*scuff+0.21*sq(sin(38.0*g.y+scuff));
        clay += vec3(0.162,0.124,0.037)*sq(scuff)*smoothstep(0.43,0.66,dirt);
        col = mix(col,clay,track);
    }
    vec2 shadow = vec2(p.x-11.23,p.z-19.41);
    float contact = 1.0-0.69*exp(-sq(shadow.x*0.803)-sq(shadow.y*0.97));
    // Low western light draws the roof, silo and the row of poplars over the ridge.
    if (g.y > 13.2 && g.y < 21.6 && g.x > 2.0 && g.x < 18.0) {
        vec2 tower = g-vec2(12.58,19.13);
        float wall = abs(shadow.y-0.44*shadow.x);
        float barn = (1.0-smoothstep(0.74,1.06,wall))*smoothstep(-4.9,-2.9,shadow.x)*(1.0-smoothstep(0.12,0.83,shadow.x));
        float bin = 1.0-smoothstep(0.23,0.39,abs(tower.y-0.44*tower.x));
        bin *= smoothstep(-5.61,-3.1,tower.x)*(1.0-smoothstep(-0.07,0.26,tower.x));
        contact *= 1.0-0.724*max(bin,barn);
        float line = 0.0;
        for (int k = 0; k < 5; k++) {
            float j = float(k);
            float seed = hashCell(vec2(j,2.0));
            vec2 q = g-vec2(13.36+0.666*j,19.23-0.14*j+0.26*seed);
            float y = abs(q.y-0.44*q.x+0.051*sin(21.0*q.x+t*3.0));
            float width = 0.057+0.154*smoothstep(0.0,1.16,-q.x);
            float height = 3.16+1.4*seed;
            float dark = (1.0-smoothstep(width*0.66,width+0.14,y))*smoothstep(-height,-0.61*height,q.x)*(1.0-smoothstep(-0.11,0.14,q.x));
            line = max(line,dark);
        }
        contact *= 1.0-0.641*line;
    }
    col *= contact;
    col += vec3(0.052,0.081,0.111)*strike()*(0.48+side);
    return mix(col,vec3(0.133,0.171,0.183)*(0.51+0.21*sun),0.84*smoothstep(10.0,79.0,depth));
}

// Jagged leaders with secondary forks sharing their parent's exact attachment point.
float leader(float u, float seed) {
    vec2 pos = vec2(u,seed);
    return 0.027*(noise2(pos*7.1)-0.5)+0.011*(noise2(pos*23.1)-0.5)+0.0041*(noise2(pos*61.0)-0.5)+0.0017*(noise2(pos*129.1)-0.5);
}
float branchPath(float u, float key) {
    return 0.544-0.069*u+leader(u,key);
}
vec3 discharge(vec2 s, vec3 bg) {
    float pulseLight = strike();
    if (pulseLight < 0.0002 || s.y < -0.01 || s.y > 0.261 || s.x < 0.193 || s.x > 0.89) { return bg; }
    float v = (0.227-s.y)/0.239;
    float key = 2.0+step(0.39,fract(time))*step(fract(time),0.861);
    float d = abs(s.x-branchPath(v,key));
    float core = 1.0-smoothstep(0.00032,0.00236,d);
    float heat = 2.19*core+0.41*exp(-173.0*d);
    for (int i = 0; i < 8; i++) {
        float j = float(i);
        float start = 0.061+0.094*j;
        if (v < start) { continue; }
        float base = branchPath(start,key);
        float z = v-start;
        float side = 1.0-4.0*fract(0.5*j);
        float path = base+side*z*(0.17+0.26*hashCell(vec2(key,j)));
        path += 0.83*(leader(z,j)-leader(0.0,j));
        float width = abs(s.x-path);
        heat += 0.77*(1.0-smoothstep(0.0,0.00219,width))*(1.0-smoothstep(0.03,0.57,z));
    }
    float fade = smoothstep(-0.085,0.16,v)*(1.0-smoothstep(0.78,1.0,v));
    return bg+vec3(0.641,0.733,1.02)*heat*fade*sqrt(pulseLight);
}

vec2 ridge(vec2 limits, float a, float b, float edge) {
    float h = edge-a;
    if (abs(b) < 0.00001) {
        if (h < 0.0) { return vec2(199.0,-1.0); }
        return limits;
    }
    if (b < 0.0) { return vec2(max(limits.x,h/b),limits.y); }
    return vec2(limits.x,min(limits.y,h/b));
}
vec2 ellipse(vec3 o, vec3 d, vec3 radii) {
    vec3 q = o/radii;
    vec3 ray = d/radii;
    float b = dot(ray,ray);
    float t = -dot(q,ray)/b;
    vec3 nearPos = q+t*ray;
    float det = (1.0-dot(nearPos,nearPos))/b;
    if (det < 0.0) { return vec2(199.0,-1.0); }
    float h = sqrt(det);
    return vec2(t-h,t+h);
}

vec4 homestead(vec3 eye, vec3 rd, float t, vec4 bg) {
    if (rd.x < 0.307*rd.z || rd.y < -0.192 || rd.y > 0.088 || bg.a < 17.0) { return bg; }
    vec4 hit = bg;
    vec2 site = vec2(11.34,19.4);
    float base = fieldData(site).x-0.32;
    vec3 center = vec3(site.x,base,site.y);
    vec3 local = eye-center;
    vec2 ep = turn(local.xz,-0.087);
    vec2 rp = turn(rd.xz,-0.087);
    vec3 o = vec3(ep.x,local.y,ep.y);
    vec3 ray = vec3(rp.x,rd.y,rp.y);
    // Extrude the gambrel profile between the gable walls, including both roof pitches.
    vec2 block = vec2(0.0,199.0);
    for (int i = 0; i < 2; i++) {
        float side = 2.0*float(i)-1.0;
        block = ridge(block,o.x*side,ray.x*side,0.634);
        block = ridge(block,o.z*side,ray.z*side,0.841);
        block = ridge(block,o.x*side*1.47+o.y,ray.x*side*1.47+ray.y,1.72);
        block = ridge(block,o.x*side*0.42+o.y,ray.x*side*0.42+ray.y,1.368);
    }
    if (block.x < block.y && block.x < hit.a) {
        vec3 p = o+ray*block.x;
        float rib = abs(p.x);
        float u = p.z;
        bool gable = abs(p.z) > 0.8407;
        if (gable) { u = p.x; }
        float grain = noise2(vec2(43.0*u,14.0*p.y));
        float plank = abs(fract(13.0*u)-0.52);
        vec3 color = vec3(0.32,0.051,0.026)*(0.11+grain)*(0.21+0.74*smoothstep(0.02,0.17,plank));
        if (gable && ((p.y < 0.75 && rib < 0.31) || (p.y > 0.91 && p.y < 1.16 && rib < 0.116))) {
            color *= 0.094;
            if (abs(p.y-0.71) < 0.03 || abs(rib-0.27) < 0.017 || abs(rib-abs(p.y-0.42)) < 0.014) {
                color += vec3(0.181,0.089,0.029);
            }
        }
        float line = min(1.72-1.47*rib,1.368-0.42*rib);
        if (p.y > line-0.052) {
            float seam = sq(sin(18.0*p.z));
            color = mix(vec3(0.061,0.032,0.021),vec3(0.49,0.41,0.34),grain)*(0.56+0.36*seam);
            if (rib < 0.046 || gable) { color += vec3(0.29,0.21,0.11); }
        } else if (p.y > 0.729 && p.y < 0.792) { color *= 0.16; }
        if (gable) { color *= 0.51; }
        hit = vec4(color,block.x);
    }
    vec3 silo = center+vec3(1.24,0.0,-0.28);
    vec3 q = eye-silo;
    vec2 drum = ellipse(q,rd,vec3(0.272,671.0,0.272));
    drum = ridge(drum,q.y,rd.y,1.481);
    vec3 dome = q-vec3(0.0,1.481,0.0);
    float cap = ellipse(dome,rd,vec3(0.272,0.249,0.272)).x;
    float dist = cap;
    if (drum.x < drum.y) { dist = min(dist,drum.x); }
    if (dist < hit.a) {
        vec3 p = q+dist*rd;
        vec3 n = normalize(vec3(p.x,max(0.0,p.y-1.481),p.z));
        float seam = smoothstep(0.72,0.93,sin(57.0*p.y));
        float side = sat(n.x*0.81+0.74*n.y+0.58);
        vec3 alloy = vec3(0.221,0.191,0.161)*(0.097+side)*(1.0-0.26*seam);
        alloy += vec3(1.21,0.794,0.336)*pow(side,7.0);
        if (p.y > 1.48) { alloy *= 0.31+0.35*sq(sin(41.0*n.x)); }
        hit = vec4(alloy,dist);
    }
    // Sheared crown volumes break up into clumps, with a gust travelling along the row.
    for (int i = 0; i < 5; i++) {
        float j = float(i);
        float id = hashCell(vec2(j,2.0));
        vec2 siteTree = vec2(13.36+0.666*j,19.23-0.14*j+0.26*id);
        float level = fieldData(siteTree).x-0.09;
        vec3 root = vec3(siteTree.x,level,siteTree.y);
        vec3 ro = eye-root;
        float sway = 0.1+0.29*wind+0.039*j+0.061*wind*sin(t*3.0+j);
        vec3 pos = vec3(ro.x-sway*ro.y,ro.y,ro.z);
        vec3 dir = vec3(rd.x-sway*rd.y,rd.y,rd.z);
        float size = 0.79+0.59*id;
        vec3 crown = pos-vec3(0.0,1.14*size,0.0);
        vec2 span = ellipse(crown,dir,vec3(0.289,0.94*size,0.27));
        vec2 trunk = ellipse(pos,dir,vec3(0.041,1.12*size,0.046));
        if (trunk.x < hit.a) { hit = vec4(vec3(0.031,0.021,0.007),trunk.x); }
        if (span.x >= hit.a) { continue; }
        for (int k = 0; k < 5; k++) {
            float h = mix(span.x,span.y,0.11*float(k));
            vec3 leaf = crown+dir*h;
            float density = fbm(leaf.xy*vec2(19.1,9.1)+vec2(leaf.z*19.1,j*8.11));
            float r = length(leaf/vec3(0.289,0.94*size,0.27));
            if (r < 0.37+0.97*density && h < hit.a) {
                vec3 n = normalize(leaf/vec3(0.289,0.86,0.27));
                float edge = sat(n.x*0.71+n.y*0.47+0.29);
                vec3 tree = vec3(0.027,0.037,0.007)*(0.38+1.41*density);
                tree += vec3(1.04,0.849,0.16)*edge*sq(density)*(0.36+sunbreak);
                hit = vec4(tree,h);
                break;
            }
        }
    }
    if (hit.a < bg.a) {
        hit = vec4(hit.rgb+vec3(0.021,0.017,0.014)*(0.44+strike()),hit.a);
    }
    return hit;
}

// Intersect successive planted rows. Undo the common gust before finding the nearest blade.
// Each blade has its own curvature, crease, height and transmission.
vec4 barley(vec3 eye, vec3 rd, float t, vec4 bg) {
    if (rd.y > -0.031) { return bg; }

    float coverage = 0.0;
    vec3 light = vec3(0.0);
    float depth = bg.a;
    for (int j = 0; j < 46; j++) {
        float i = float(j);
        float key = hashCell(vec2(i,31.0));
        float z = 0.941+0.098*i+0.078*key+0.00154*i*i;
        float dist = (z-eye.z)/max(0.19,rd.z);
        if (dist < 0.21) { continue; }
        if (dist > bg.a+0.011) { break; }
        vec3 p = eye+rd*dist;
        if (p.y > 1.22) { continue; }
        float y = p.y-fieldData(p.xz).x-furrow(p.xz);
        float gust = 0.7*sin(2.0*t-2.34*z+0.79*p.x)+0.24*sin(3.0*t-3.62*p.x+z*2.8);
        float bend = (0.14+0.56*wind+0.46*gust+0.33*(key-0.5))*sq(sat(y*1.13));
        float u = (p.x-bend)*13.71+71.0*key;
        float aa = min(0.204,dist*13.0/resolution.y);

        for (int v = -1; v <= 1; v++) {
            float cell = floor(u)+float(v);
            int column = int(cell)+468;
            if (column < 0 || column >= 1024) { continue; }
            vec4 plant = texelFetch(cropTex,ivec2(column,j),0);
            float seed = plant.x;
            float arc = plant.y;
            float sun = plant.w;
            float id = fract(21.0*arc+seed);
            float height = plant.z*(0.83+0.109*gust+0.104*key);
            if (height <= 0.013 || y > height || y < 0.0) { continue; }
            float phase = seed*17.1+0.71*sin(2.0*t+z);
            float h = y/height;
            float dx = u-cell-0.5;
            float swept = (arc-0.37)*1.024*h*h;
            dx -= swept+0.17*(seed-0.5)+0.26*sin(3.6*h+phase)*h;
            float w = 0.174*sqrt(sat(1.0-h*h))*(0.83+1.41*arc)+0.016;
            float heads = smoothstep(0.79,0.85,h)*smoothstep(0.53,0.65,seed)*smoothstep(0.45,0.61,id);
            float grain = sq(cos(h*119.0+sign(dx)*0.83));
            w = mix(w,(0.107+grain*0.109)*sqrt(sat(9.0*(1.0-h))),heads);
            if (abs(dx) > w+aa) { continue; }
            float cover = (1.0-smoothstep(w-aa,w+aa,abs(dx)))*smoothstep(0.0,0.014,1.0-h);
            float n = clamp(dx/max(0.0001,w),-1.0,1.0);
            float fold = 0.24+0.71*sat(n*(arc-0.51)*2.0+0.41);
            float trans = (0.26+0.81*smoothstep(0.52,0.96,h))*sun;
            float vein = exp(-16.0*abs(n));
            vec3 leaf = mix(vec3(0.014,0.054,0.009),vec3(0.201,0.196,0.021),seed);
            vec3 lit = leaf*(0.17+0.84*fold+0.53*vein)*(0.191+1.13*h*h+trans);
            lit += vec3(0.46,0.34,0.091)*trans*(0.53*sq(sq(n))+heads*(0.14+0.91*grain));
            lit *= 0.19+0.69*arc+0.51*id+0.076*gust;
            lit += vec3(0.031,0.041,0.056)*strike()*h;
            float alpha = cover*(1.0-coverage);
            light += lit*alpha;
            coverage += alpha;
            depth = min(depth,dist+0.22*(1.0-cover));
        }
        if (coverage > 0.986) { break; }
    }
    return vec4(light+bg.rgb*(1.0-coverage),depth);
}

vec3 limb(vec3 eye, vec3 rd, vec3 begin, vec3 tip) {
    vec3 axis = tip-begin;
    vec3 p = begin-eye;
    vec3 ortho = axis-rd*dot(rd,axis);
    float u = sat(-dot(ortho,p)/max(0.0000001,dot(ortho,ortho)));
    vec3 q = p+u*axis;
    float t = dot(q,rd);
    vec3 d = q-t*rd;
    return vec3(length(d),u,t);
}

vec4 awns(vec3 eye, vec3 rd, float t, vec4 background) {
    vec4 hit = background;
    vec3 light = normalize(vec3(0.91,0.41,0.63));
    float px = 0.81/resolution.y;
    for (int i = 0; i < 26; i++) {
        vec2 uv = rd.xy/rd.z;
        vec4 bounds = texelFetch(seedsTex,ivec2(4,i),0);
        if (uv.x < bounds.x || uv.x > bounds.z || uv.y < bounds.y || uv.y > bounds.w) { continue; }
        vec4 root = texelFetch(seedsTex,ivec2(0,i),0);
        if (root.w == 0.0 || root.z-eye.z > hit.a+0.33) { continue; }
        float k = float(i);
        vec4 mid = texelFetch(seedsTex,ivec2(1,i),0);
        vec4 pose = texelFetch(seedsTex,ivec2(2,i),0);
        vec3 tip = pose.xyz;
        vec3 joint = mid.xyz;
        vec3 base = root.xyz;
        float b = mid.w;
        float c = pose.w;
        for (int j = 0; j < 2; j++) {
            vec3 endPos = joint;
            if (j == 1) { endPos = tip; }
            vec3 stem = limb(eye,rd,base,endPos);
            float width = 0.0086-0.0041*stem.y;
            if (j == 1) { width = 0.0045-0.0011*stem.y; }
            float cover = 1.0-smoothstep(width,width+stem.z*px,stem.x);
            if (cover > 0.01 && stem.z > 0.11 && stem.z < hit.a) {
                vec3 color = vec3(0.193,0.191,0.023)*(1.16-0.76*sat(stem.x/width));
                hit = vec4(mix(hit.rgb,color,cover),stem.z);
            }
            base = joint;
        }
        vec3 head = texelFetch(seedsTex,ivec2(3,i),0).xyz;
        vec3 axis = normalize(head-tip);
        vec3 span = limb(eye,rd,tip,head+axis*0.29);
        if (span.x > 0.186 || span.z > hit.a+0.24) { continue; }
        vec3 left = normalize(cross(axis,vec3(0.0,0.0,1.0)));
        vec3 back = cross(axis,left);
        for (int j = 0; j < 19; j++) {
            float m = float(j);
            float u = m/19.0;
            float theta = m*2.823+0.91*k;
            vec3 outward = left*cos(theta)+back*sin(theta);
            vec3 point = mix(tip,head,u)+outward*0.014*(1.0-u*0.37);
            vec3 kernel = limb(eye,rd,point-axis*0.016,point+axis*0.019+outward*0.006);
            if (kernel.x < 0.021) {
                vec3 local = eye-point;
                vec3 q = vec3(dot(local,left),dot(local,back),dot(local,axis));
                vec3 d = vec3(dot(rd,left),dot(rd,back),dot(rd,axis));
                vec3 size = vec3(0.011,0.013,0.029)*(1.0-u*0.42);
                float dist = ellipse(q,d,size).x;
                if (dist < hit.a && dist > 0.0) {
                    vec3 normal = normalize((q+dist*d)/(size*size));
                    vec3 n = left*normal.x+back*normal.y+axis*normal.z;
                    float lit = 0.41+1.41*sat(dot(n,light))+0.21*sq(dot(n,rd));
                    vec3 hull = mix(vec3(0.171,0.18,0.027),vec3(0.92,0.69,0.179),u*0.56+c*0.36);
                    hit = vec4(hull*lit*(0.43+0.51*sunbreak),dist);
                }
            }
            vec3 needle = point+outward*(0.042+0.103*u)+axis*(0.133+0.139*b);
            vec3 hair = limb(eye,rd,point,needle);
            if (hair.z < hit.a && hair.z > 0.12) {
                float w = (1.0-smoothstep(0.0,0.00073+hair.z*px,hair.x))*(1.0-hair.y);
                vec3 glint = vec3(0.694,0.496,0.146)*(0.54+0.42*b);
                hit = vec4(mix(hit.rgb,glint,0.72*w),hit.a);
            }
        }
    }
    return hit;
}

vec3 stormAt(vec2 uv) {
    vec2 xy = clamp(uv*vec2(textureSize(stormTex,0))-vec2(0.5),vec2(0.0),vec2(textureSize(stormTex,0))-vec2(1.001));
    ivec2 k = clamp(ivec2(floor(xy)),ivec2(0),ivec2(textureSize(stormTex,0))-ivec2(2));
    vec2 f = fract(xy);
    vec3 a = texelFetch(stormTex,k,0).rgb;
    vec3 b = texelFetch(stormTex,k+ivec2(1,0),0).rgb;
    vec3 c = texelFetch(stormTex,k+ivec2(0,1),0).rgb;
    vec3 d = texelFetch(stormTex,k+ivec2(1),0).rgb;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float t = fract(time)*6.28318531;
    float dist = fieldHit(eye,rd);
    vec3 rgb = vec3(0.0);
    if (dist < 130.0) {
        rgb = fieldLight(eye+dist*rd,t,dist);
    } else {
        rgb = discharge(rd.xy/rd.z,stormAt(uv));
    }
    vec4 hit = vec4(rgb,dist);
    hit = homestead(eye,rd,t,hit);
    hit = barley(eye,rd,t,hit);
    hit = awns(eye,rd,t,hit);
    return hit;
}

void main() { fragColor = draw(v_texCoord); }
