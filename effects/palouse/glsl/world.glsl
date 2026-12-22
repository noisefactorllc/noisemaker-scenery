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
uniform highp sampler2D peakTex;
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
    vec2 yz = turn(vec2(plane.y,0.986),-0.084+0.039*(altitude-0.5)+0.014*sin(2.0*t));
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

// The wheel pair, crop buffers and the eroded clay all follow this meander.
float lane(vec2 p) {
    float z = p.y;
    return p.x+0.397*z+0.011+0.187*z*smoothstep(3.91,9.37,z)-0.21*z*smoothstep(9.1,14.57,z)+0.057*sin(z*1.357);
}
float rut(vec2 p) {
    return abs(abs(lane(p))-0.441);
}

float keyLight(vec2 p, float t) {
    float ray = 0.33*p.x-0.78*p.y+0.88*sin(0.531*p.y+0.227*p.x)+0.51*sin(t*2.0);
    float v = 0.39+0.29*sin(ray+t)+0.41*noise2(p*0.33+vec2(sin(t),cos(t)));
    float level = smoothstep(0.49,0.87,v);
    float ridge = exp(-sq(0.091*(p.x-13.1))-sq(0.37*(p.y-19.2)));
    return (0.331+0.731*max(level,ridge))*(0.273+0.974*sunbreak);
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
float fieldHit(vec3 eye, vec3 ray) {
    if (ray.y>0.0) { return 131.0; }
    vec2 origin = eye.xz/vec2(0.25,0.19)+vec2(255.5,10.5);
    vec2 velocity = ray.xz/vec2(0.25,0.19);
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    float span = 128.0;
    // The static loess rises less than the clearance here, including across the crest.
    float a = max(0.0,(eye.y-0.49)/max(0.000001,-ray.y));
    float checkTo = 0.0;
    for (int k = 0; k<644; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        vec2 g = origin+velocity*(a+0.000015);
        if (min(g.x,g.y)<0.0 || g.x>=511.0 || g.y>=383.0) { break; }
        if (a>=checkTo-0.000001) {
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,ivec2(tile),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-origin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = ivec2(cell);
        float h00 = texelFetch(hillsTex,i,0).x;
        float h10 = texelFetch(hillsTex,i+ivec2(1,0),0).x;
        float h01 = texelFetch(hillsTex,i+ivec2(0,1),0).x;
        float h11 = texelFetch(hillsTex,i+ivec2(1,1),0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            vec2 uv = origin+velocity*a-cell;
            vec2 sl = vec2(h10-h00,h01-h00);
            float curve = h00-h10-h01+h11;
            float c = h-h00-dot(uv,sl)-curve*uv.x*uv.y;
            if (c<=0.0) { return a; }
            float m = ray.y-dot(velocity,sl)-curve*dot(uv,velocity.yx);
            float q = -curve*velocity.x*velocity.y;
            float disc = m*m-4.0*q*c;
            if (disc>=0.0) {
                float denom = sqrt(disc)-m;
                if (denom>0.0000001) {
                    float root = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 131.0;
}
vec3 fieldLight(vec3 p, float t, float depth) {
    vec2 g = p.xz;
    vec3 land = fieldData(g);
    float sway = sin(1.27*g.y-2.71*g.x+4.0*t)+0.43*sin(4.16*g.y+1.41*g.x+2.0*t);
    vec2 q = vec2(g.x+0.27*g.y+0.23*sin(g.y+0.16*g.x),g.y);
    float stripe = sq(sin(17.0*q.x+6.0*land.x+4.0*sin(1.03*q.x-0.37*g.y)));
    float fur = noise2(q*vec2(57.0,16.0)+vec2(sway*0.74,0.0));
    float heads = noise2(q*97.0+vec2(3.47*sway));
    float shoal = noise2(g*0.773+vec2(cos(3.0*t),sin(t)));
    float tissue = fbm(vec2(q.x*6.61,q.y*1.13)+vec2(sway*0.041));
    float sun = keyLight(g,t);
    // The bilinear terrain already contains the compressed wheel tracks.
    vec2 slope = land.yz;

    vec3 n = normalize(vec3(-slope.x,1.0,-slope.y));
    float side = sat(dot(n,normalize(vec3(0.861,0.264,0.439)))+0.19*shoal);
    float hillSun = exp(-sq(0.229*(p.x-12.1))-sq(0.536*(p.z-18.89)));
    side += hillSun*0.46;
    float v = 0.21+0.66*sun+0.34*tissue;
    float windward = sat(0.42+0.34*sway+0.51*shoal);
    vec3 green = mix(vec3(0.042,0.096,0.024),vec3(0.113,0.214,0.021),0.53*smoothstep(0.26,0.71,windward));
    float tint = sq(sun)*sq(0.18+1.29*side);
    vec3 col = green*0.51*(0.51+side);
    col += (green*2.56+vec3(0.361,0.242,0.027)*v)*tint;
    float proximity = 1.0-smoothstep(7.0,34.0,depth);
    float contour = g.x+0.39*g.y+0.67*land.x+0.39*sin(0.27*g.y-0.33*g.x);
    float parcel = noise2(vec2(0.24*contour,g.y*0.12));
    float drill = sq(sin(8.614*contour+11.16*parcel));
    float ridgeLight = smoothstep(0.24,0.89,parcel+0.21*sway);
    float rows = (0.861+0.183*drill+0.114*ridgeLight)*(0.79+0.33*parcel);
    col *= mix(1.0,rows,smoothstep(9.0,20.0,depth));
    col += vec3(0.079,0.052,0.007)*sq(sun)*sq(ridgeLight)*drill;
    col *= (0.43+0.89*tissue+0.24*windward)*(0.86+proximity*(0.38*(stripe-0.5)+0.57*(fur-0.5)+0.29*(heads-0.41)));
    if (p.z < 17.9) {
        float dirt = fbm(g*12.31);
        float track = (1.0-smoothstep(0.102,0.207,rut(g)+0.051*(dirt-0.53)))*(1.0-smoothstep(12.1,17.9,p.z));
        vec3 clay = vec3(0.099,0.051,0.018)*(0.24+0.64*sun)*(0.21+sq(dirt)+0.49*sq(fur)+0.27*side);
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
    float edge = exp(-sq(3.87*(slope.x-0.069))-sq(1.19*(slope.y+0.21)));
    float ribbon = exp(-sq(2.1*(g.y-19.01+0.22*(g.x-12.0)))-sq((g.x-12.0)*0.089));
    col += vec3(0.36,0.29,0.033)*(1.51*ribbon+0.25*sq(edge)*sq(sun))*sunbreak;
    col *= contact;
    col += vec3(0.052,0.081,0.111)*strike()*(0.48+side);
    return mix(col,vec3(0.133,0.171,0.183)*(0.51+0.21*sun),0.82*smoothstep(17.0,77.0,depth));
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
    vec2 ep = turn(local.xz,1.193);
    vec2 rp = turn(rd.xz,1.193);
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
        vec3 color = vec3(0.454,0.079,0.032)*(0.27+0.59*grain)*(0.52+0.47*smoothstep(0.02,0.17,plank));
        if (gable && ((p.y < 0.75 && rib < 0.31) || (p.y > 0.91 && p.y < 1.16 && rib < 0.116))) {
            color *= 0.094;
            if (abs(p.y-0.71) < 0.03 || abs(rib-0.27) < 0.017 || abs(rib-abs(p.y-0.42)) < 0.014) {
                color += vec3(0.181,0.089,0.029);
            }
        }
        float line = min(1.72-1.47*rib,1.368-0.42*rib);
        if (p.y > line-0.052) {
            float seam = sq(sin(18.0*p.z));
            color = mix(vec3(0.134,0.061,0.033),vec3(0.59,0.27,0.11),(0.351+0.53*grain))*(0.67+0.36*seam);
            if (rib < 0.046 || gable) { color += vec3(0.29,0.21,0.11); }
        } else if (p.y > 0.729 && p.y < 0.792) { color *= 0.16; }
        if (gable) { color *= 0.27; }
        if (p.y>line-0.061 && (rib<0.089 || abs(p.z)>0.789)) { color += vec3(0.412,0.319,0.171)*sunbreak; }
        hit = vec4(color,block.x);
    }
    vec3 silo = center+vec3(1.29,0.0,-0.34);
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
        vec3 alloy = vec3(0.241,0.241,0.229)*(0.274+side)*(1.0-0.26*seam);
        alloy += vec3(1.51,1.177,0.591)*pow(side,7.0);
        if (p.y > 1.48) { alloy *= 0.31+0.49*sq(sin(41.0*n.x)); }
        hit = vec4(alloy,dist);
    }

    // The main bole leans slowly. The higher secondary sprays yield first to each gust.
    for (int i = 0; i < 5; i++) {
        float j = float(i);
        float id = hashCell(vec2(j,2.0));
        vec2 siteTree = vec2(13.36+0.666*j,19.23-0.14*j+0.26*id);
        float level = fieldData(siteTree).x-0.087;
        vec3 ro = eye-vec3(siteTree.x,level,siteTree.y);
        float size = 0.929+0.319*id+0.018*j;
        float lean = 0.111+0.306*wind+0.027*j+0.067*wind*sin(t*3.0+j);
        float distTree = -ro.z/rd.z;
        vec3 nearTree = ro+rd*distTree;
        if (nearTree.y< -0.207 || nearTree.y>2.83*size || abs(nearTree.x-0.5*lean*nearTree.y)>1.21) { continue; }
        vec3 oTrunk = vec3(ro.x-0.33*lean*ro.y,ro.y,ro.z);
        vec3 dTrunk = vec3(rd.x-0.33*lean*rd.y,rd.y,rd.z);
        vec2 trunk = ellipse(oTrunk,dTrunk,vec3(0.039,1.32*size,0.045));
        if (trunk.x < hit.a) {
            vec3 bark = oTrunk+trunk.x*dTrunk;
            hit = vec4(vec3(0.061,0.041,0.021)*(1.0+19.0*bark.x),trunk.x);
        }
        for (int m = 0; m<16; m++) {
            float k = float(m);
            float h = k/15.0;
            float a = k*2.43+7.3*id;
            float spread = (1.0-0.811*h*h)*(0.101+0.091*hashCell(vec2(k,j+1.0)));
            float bend = lean*(0.39+1.11*h);
            vec3 pivot = vec3(lean*(0.18+1.001*h*h)*size+spread*cos(a),(0.711+1.517*h)*size,spread*sin(a));
            vec3 localSpray = ro-pivot;
            vec3 oLeaf = vec3(localSpray.x-bend*localSpray.y,localSpray.y,localSpray.z);
            vec3 dLeaf = vec3(rd.x-bend*rd.y,rd.y,rd.z);
            float radius = (0.154+0.061*id)*(1.0-0.639*h*h);
            vec3 radii = vec3(radius,0.321*size,radius);
            vec2 span = ellipse(oLeaf,dLeaf,radii);
            if (span.x>=hit.a) { continue; }
            vec3 leaf = (oLeaf+dLeaf*span.x)/radii;
            vec2 cell = leaf.xy+vec2(0.42*leaf.z,k*5.17+j);
            float grain = noise2(cell*vec2(5.7,11.0));
            float cluster = noise2(cell*vec2(1.591,3.18));
            if (grain+cluster*0.81<0.466+0.166*leaf.y) { continue; }
            float edge = sat(leaf.x*0.612+leaf.y*0.553+0.35+0.47*(cluster-0.44));
            vec3 tree = vec3(0.023,0.041,0.005)*(0.39+0.99*grain+0.57*cluster);
            tree += vec3(0.841,0.674,0.117)*sq(edge)*sq(grain+0.09)*(0.51+sunbreak)*(0.51+0.58*h);
            hit = vec4(tree,span.x);
        }
    }
    if (hit.a < bg.a) {
        hit = vec4(hit.rgb+vec3(0.021,0.017,0.014)*(0.44+strike()),hit.a);
    }
    return hit;
}

float depthRow(float row) {
    return 1.06+row*0.144+0.083*hashCell(vec2(row,19.0))+0.00083*row*row;
}
float originX(vec2 id) {
    return (id.x-63.5+0.79*(hashCell(id)-0.5))*0.3125;
}
// Undo sag and gust shear in the plane of the tuft, then intersect its radial blades.
// The transverse pixel footprint controls coverage of the crease, hull and leaf margins.
vec4 barley(vec3 eye, vec3 rd, float t, vec4 bg) {
    if (rd.y > -0.015 || rd.z<0.1) { return bg; }
    vec3 sum = vec3(0.0);
    float through = 1.0;
    float depth = bg.a;
    float screen = 0.68/min(resolution.y,1.42*resolution.x);
    for (int j = 0; j < 61; j++) {
        float row = float(j);
        float z = depthRow(row);
        float dist = (z-eye.z)/rd.z;
        if (dist>bg.a+0.017 || through<0.024) { break; }
        vec2 p = eye.xy+rd.xy*dist;
        if (p.y>1.159) { continue; }
        float pix = dist*screen;
        float u = p.x*3.2+64.0;
        int base = int(floor(u));
        for (int k = -3; k<=2; k++) {
            int ix = base+k;
            if (ix<0 || ix>127) { continue; }
            vec4 root = texelFetch(cropTex,ivec2(ix,j),0);
            float y = p.y-root.x;
            if (root.y<0.021 || y< -0.009 || y>root.y*1.1) { continue; }
            vec2 id = vec2(float(ix),row);
            float x = p.x-originX(id);
            if (x < -0.52*root.y || x>1.04*root.y) { continue; }
            float seed = hashCell(id+vec2(0.0,163.0));
            float dx = x/root.y;
            float dy = y/root.y+0.471*dx*dx;
            float sx = dx-root.z*dy*dy;
            float h = length(vec2(sx,dy));
            if (h>1.088 || dy<0.0) { continue; }
            float angle = atan(sx,dy);
            float bent = angle+0.113*sin(4.71*h+14.21*seed)+0.034*sin(9.28*h+11.12*angle+seed*41.0);
            if (abs(bent)>0.939) { continue; }
            float bunch = 14.13+5.74*seed;
            float fan = bunch*(bent+0.911);
            float tag = floor(fan);
            float variety = hashCell(vec2(tag+113.0*id.x,917.0*id.y));
            float wax = fract(32.61*variety);
            float ear = smoothstep(0.77,0.83,wax)*(1.0-smoothstep(0.16,0.53,abs(bent)));
            float size = 0.716+0.277*variety-0.294*sq(angle)+0.081*ear;
            if (h>=size) { continue; }
            float along = h/size;
            float spacing = root.y*h/bunch;
            float n = fract(fan)-0.37-0.253*wax;
            float grain = sq(sin(along*116.0+1.69*step(0.0,n)));
            float head = ear*smoothstep(0.748,0.79,along);
            float width = (0.436+0.184*variety)*sqrt(sat(1.0-along*along));
            width = mix(width,(0.221+0.121*grain)*sat(17.0*(1.0-along)),head);
            float aa = clamp(pix*(1.0+1.31*abs(root.z*dy))/max(0.0001,spacing),0.027,0.81);
            float cover = 1.0-smoothstep(width-aa,width+aa,abs(n));
            cover *= smoothstep(0.0,0.039,1.0-along)*(1.0-smoothstep(6.0,12.61,z));
            if (cover<0.001) { continue; }
            float fold = clamp(n/max(width,0.01),-1.0,1.0);
            float vein = exp(-13.4*abs(fold));
            float side = sat(0.419+0.47*fold*(2.0*wax-1.0)+0.347*bent+0.32*root.z);
            float tip = smoothstep(0.36,0.937,along);
            float sun = root.w*(0.31+0.79*tip);
            vec3 green = mix(vec3(0.021,0.097,0.01),vec3(0.139,0.173,0.021),variety*0.81);
            vec3 albedo = green*(0.419+0.58*side+0.33*vein);
            float shadow = 0.19+0.77*sq(h)+0.24*along;
            vec3 blade = albedo*shadow*(0.67+sun*1.06);
            blade += vec3(0.376,0.283,0.061)*sun*(0.063+0.62*sq(side)*tip+0.271*sq(sq(fold))+head*(0.16+grain));
            blade *= (0.61+0.61*wax)*shadow;
            blade = mix(blade,bg.rgb,smoothstep(6.4,12.1,z));
            blade += vec3(0.022,0.032,0.043)*strike()*h;
            sum += through*cover*blade;
            through *= 1.0-cover;
            depth = min(depth,dist+0.17*(1.0-cover));
        }
    }
    return vec4(sum+bg.rgb*through,depth);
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
        if (i > 2 && rd.y>0.0) { break; }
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
        for (int j = 0; j < 9; j++) {
            float s = float(j+1)/9.0;
            vec3 endPos = mix(mix(root.xyz,joint,s),mix(joint,tip,s),s);
            vec3 stem = limb(eye,rd,base,endPos);
            float width = 0.0083-0.0049*(float(j)+stem.y)/9.0;
            float cover = 1.0-smoothstep(width,width+stem.z*px,stem.x);
            if (cover > 0.01 && stem.z > 0.11 && stem.z < hit.a) {
                vec3 color = vec3(0.193,0.191,0.023)*(1.16-0.76*sat(stem.x/width));
                hit = vec4(mix(hit.rgb,color,cover),stem.z);
            }
            base = endPos;
        }
        vec3 head = texelFetch(seedsTex,ivec2(3,i),0).xyz;
        vec3 axis = normalize(head-tip);
        vec3 span = limb(eye,rd,tip,head+axis*0.29);
        if (span.x > 0.208 || span.z > hit.a+0.24) { continue; }
        vec3 left = normalize(cross(axis,vec3(0.0,0.0,1.0)));
        vec3 back = cross(axis,left);
        for (int j = 0; j < 19; j++) {
            float m = float(j);
            float u = m/19.0;
            float theta = m*2.823+0.91*k;
            vec3 outward = left*cos(theta)+back*sin(theta);
            vec3 point = mix(tip,head,u)+outward*0.014*(1.0-u*0.37);
            vec3 kernel = limb(eye,rd,point-axis*0.016,point+axis*0.019+outward*0.006);
            if (kernel.x < 0.039) {
                vec3 local = eye-point;
                vec3 q = vec3(dot(local,left),dot(local,back),dot(local,axis));
                vec3 d = vec3(dot(rd,left),dot(rd,back),dot(rd,axis));
                vec3 size = vec3(0.0151,0.0164,0.034)*(1.0-u*0.381);
                float dist = ellipse(q,d,size).x;
                if (dist < hit.a && dist > 0.0) {
                    vec3 normal = normalize((q+dist*d)/(size*size));
                    vec3 n = left*normal.x+back*normal.y+axis*normal.z;
                    float lit = 0.41+1.41*sat(dot(n,light))+0.21*sq(dot(n,rd));
                    vec3 hull = mix(vec3(0.171,0.18,0.027),vec3(0.92,0.69,0.179),u*0.56+c*0.36);
                    float ridge = exp(-sq(8.0*(normal.x+0.36*normal.z)));
                    float seam = 0.36+0.64*smoothstep(-0.93,-0.041,normal.z);
                    hull *= (0.79+0.18*sq(cos(normal.y*14.0))+0.37*ridge)*seam;
                    hull += vec3(0.19,0.127,0.047)*sq(normal.x);
                    hit = vec4(hull*lit*(0.77+0.62*sunbreak),dist);
                }
            }
            vec3 needle = point+outward*(0.039+0.065*u)+axis*(0.187+0.116*b)+vec3(0.066,0.006,0.0);
            vec3 knot = mix(point,needle,0.47)+outward*0.016+vec3(-0.024,0.023,0.0);
            vec3 startHair = point;
            for (int l = 0; l<4; l++) {
                float arc = 0.25*float(l+1);
                vec3 endHair = mix(mix(point,knot,arc),mix(knot,needle,arc),arc);
                vec3 hair = limb(eye,rd,startHair,endHair);
                startHair = endHair;
                if (hair.z < hit.a && hair.z > 0.12) {
                    float w = (1.0-smoothstep(0.0,0.00086+hair.z*px,hair.x))*(1.0-0.24*(float(l)+hair.y));
                    vec3 glint = vec3(0.921,0.776,0.299)*(0.54+0.42*b);
                    hit = vec4(mix(hit.rgb,glint,0.78*w),hit.a);
                }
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
