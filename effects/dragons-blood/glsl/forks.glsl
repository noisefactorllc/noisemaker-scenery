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
uniform float spread;
uniform float wind;
uniform float veil;
uniform float resin;
uniform float sunset;
uniform float focus;
uniform float motes;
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
    return vec3(0.11+1.28*(travel-0.5),1.81+0.71*(altitude-0.5)+0.057*sin(3.0*t),-0.33+1.72*(approach-0.5)+0.27*sin(2.0*t));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.32);
    vec2 yz = turn(vec2(film.y,0.896),-0.047+0.03*(altitude-0.5));
    vec2 xz = turn(vec2(film.x,yz.y),0.117*(travel-0.5)+0.034);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float plateau(vec2 p) {
    float z = p.y;
    float edge = 4.06+0.69*sin(p.y*0.571)+0.91*sin(p.y*0.24+0.6);
    return 0.041-0.057*p.x+0.086*sin(p.x*0.76+z*0.81)+0.069*cos(z*0.49)-3.91*smoothstep(edge,edge+1.3,p.x);
}
float trailOff(vec2 p) {
    float s = p.y;
    return p.x-0.42-0.064*s-0.87*sin(0.73*s-1.5)-0.24*sin(1.28*s+0.67)+0.079*noise2(p*1.57);
}

float basin(vec2 p, float trail) {
    float nearBowl = length(vec2((trail-0.027)*2.91,(p.y-4.55)*1.61));
    float farBowl = length(vec2((trail+0.085)*2.4,(p.y-7.45)*1.47));
    return min(nearBowl,farBowl)+0.79*(noise2(p*5.6)-0.5)+0.441*(noise2(p*13.3)-0.5);
}

float karst(vec2 p) {
    float track = trailOff(p);
    float bank = smoothstep(0.33,1.17,abs(track));
    float small = noise2(p*11.0);
    float crumble = noise2(p*4.64);
    vec2 uv = turn(p,0.38)*vec2(1.28,1.93);
    uv += vec2(0.15,0.087)*noise2(1.3*p)+vec2(0.043*small,0.083*crumble);
    // Project intersecting sets of joints through the sloped bedding.
    vec2 cell = floor(uv);
    vec2 f = fract(uv);
    vec2 seam = min(f,vec2(1.0)-f);
    float fissure = min(seam.x,seam.y*0.82);
    float stratum = hashCell(cell);
    float folded = noise2(vec2(p.x*1.13+p.y*0.39,2.35*p.y));
    float cap = 0.46*stratum+0.54*folded-0.55*f.x*0.26+0.18*f.y;
    float lip = smoothstep(0.008,0.103+0.081*small,fissure+0.039*(crumble-0.5));
    float slab = 0.061+0.167*cap+0.14*smoothstep(0.33,0.41,cap)+0.11*smoothstep(0.62,0.71,cap);
    float floorZ = plateau(p)-7.11*smoothstep(0.0,7.4,max(-p.x-16.3,p.y-26.3));
    float debris = 0.016*small+0.047*crumble+0.035*smoothstep(0.41,0.68,folded);
    float fracture = 0.036*small+0.061*crumble+0.27*slab+0.67*slab*lip;
    float level = p.y*0.73+0.37*p.x+0.22*folded+0.15*noise2(turn(p,0.84)*0.52)+0.076*crumble;
    float band = fract(level);
    float bed = smoothstep(0.016,0.079,band)*(1.0-smoothstep(0.66,0.993,band));
    float flint = smoothstep(0.03,0.17,seam.x+0.035*small);
    float ledge = 0.032+0.13*bed+0.154*bed*flint+0.062*stratum;
    float ridges = mix(fracture,ledge+0.196*fracture,1.0-smoothstep(3.1,11.8,p.y));
    float height = floorZ+debris+(0.72+0.15*smoothstep(3.0,9.0,p.y))*ridges*bank*smoothstep(0.46,1.95,distance(p,vec2(-2.86,7.53)));
    float shore = basin(p,track);
    float water = mix(-0.136,-0.036,step(6.0,p.y));
    float stones = smoothstep(0.57,0.83,0.58*small+0.42*crumble);
    return mix(water+0.059*stones,height,smoothstep(0.98,1.43,shore));
}

vec3 spoke(float a) { return vec3(cos(a),0.0,sin(a)); }

// A fork has a shared parent endpoint. Alternating radial and angular
// splits distribute leaf rosettes across the dome rather than on its rim.
vec4 junction(float path, float theta, float id, float stages, float t, float rest) {
    float bias = hashCell(vec2(id,37.0))-0.5;
    if (path < 0.5) { return vec4(spoke(theta+0.31)*0.311 + vec3(-0.062,1.44+0.61*bias,0.051),0.289); }
    float depth = floor(log2(path)+0.001);
    float h = (depth+1.0)/(stages+1.0);
    float node = path;
    float alpha = theta;
    float outward = 0.0;
    for (int j = 0; j < 4; j++) {
        float k = depth-float(j);
        if (k < 0.5) { break; }
        float branch = 4.0*fract(node*0.5)-1.0;
        float a = hashCell(vec2(node,id+1.0));
        if (k == 1.0) { alpha += branch*(0.185+0.094*a); }
        if (k == 2.0) { outward += branch*(0.49+0.43*a)*min(1.0,0.62+0.28*(depth-2.0)); }
        if (k == 3.0) { alpha += branch*(0.071+0.064*a); }
        if (k == 4.0) { outward += branch*(0.28+0.25*a); }
        node = floor(node*0.5);
    }
    // Parent and child resolve to the same knuckle, including its rest pose.
    float roll = hashCell(vec2(id+2.0,path))-0.5;
    float twist = hashCell(vec2(path,id+22.0))-0.5;
    float r = 0.37+2.46*pow(h,0.817)+outward+0.42*roll+0.33*bias;
    r *= 0.88+0.25*mix(spread,0.56,rest)+0.067*sin(theta*3.0);
    float y = 1.24+3.29*h-0.157*h*h-0.071*r*r*h+0.137*roll+0.18*bias;
    float sway = 0.125*wind*h*h*sin(t*2.0+theta*0.91)+0.020*sin(3.0*t+theta*7.0)*h;
    vec3 pos = vec3(0.11+sway*(1.0-rest),y,0.0)+spoke(alpha+0.25*sin(3.1*h+theta)+0.184*twist)*r;
    return vec4(pos,(0.343*exp(-2.1*h)+0.011)*(1.0+0.31*twist));
}

// Tangents of the axis-aligned ellipsoid projected onto z = 1.
// Enclosing both caps also encloses the entire tapered trunk segment.
vec4 silhouette(vec3 p, float r, float squash) {
    float k = max(0.0001,p.z*p.z-r*r);
    vec2 mid = p.xy*p.z/k;
    vec2 halfArc = r*sqrt(p.xy*p.xy+vec2(1.0,squash*squash)*k)/k+vec2(0.00002);
    return vec4(mid-halfArc,mid+halfArc);
}

// Paired endpoints and their radii, followed by the projected bounds.
vec4 draw(vec2 pixel) {
    float t = fract(time)*6.28318531;
    float rest = step(3.0,pixel.x);
    float i = floor(pixel.y);
    float tree = 0.0;
    vec2 site = vec2(-2.86,7.53);
    float scale = 1.0;
    float arms = 16.0;
    float count = 60.0;
    float stages = 4.0;
    if (i >= 960.0 && i < 1194.0) {
        tree = 1.0;
        i -= 960.0;
        site = vec2(2.76,15.51);
        scale = 0.77;
        arms = 9.0; count = 26.0; stages = 3.0;
    } else if (i >= 1194.0 && i < 1402.0) {
        tree = 2.0;
        i -= 1194.0;
        site = vec2(-5.16,18.2);
        scale = 0.73;
        arms = 8.0; count = 26.0; stages = 3.0;
    } else if (i >= 1402.0) {
        i -= 1402.0;
        tree = 3.0+floor(i/84.0);
        i -= (tree-3.0)*84.0;
        float rnd = hashCell(vec2(tree,55.0));
        site = vec2(-12.7+2.74*(tree-3.0)+0.53*rnd,12.61+1.91*(tree-3.0)+1.9*rnd);
        scale = 0.31+0.28*rnd;
        arms = 6.0; count = 14.0; stages = 2.0;
    }
    if (tree > 8.0) { return vec4(0.0); }
    float k = floor(i/count);
    float j = i-count*k;
    float id = 31.0*tree+k;
    float a = hashCell(vec2(id,7.0));
    float b = hashCell(vec2(id,13.0));
    float theta = (k+0.41*a)*6.28318531/arms+1.23*tree;
    vec3 root = vec3(site.x,plateau(site)+0.21,site.y);
    if (tree == 0.0) { root.y -= 0.11; }
    vec3 base = spoke(theta+0.17*b)*(0.57+0.24*a)+vec3(0.0,0.35+0.41*b,0.0);
    vec4 start = vec4(base,0.341+0.043*b);
    vec4 end = junction(0.0,theta,id,stages,t,rest);
    if (j == 0.0) {
        end = vec4(spoke(theta)*(1.25+0.66*a)+vec3(0.0,0.211*b,0.0),0.21);
        start = vec4(base,0.33);
    } else if (j == 1.0) {
        start = vec4(spoke(theta)*(1.25+0.66*a)+vec3(0.0,0.211*b,0.0),0.21);
        end = vec4(spoke(theta+0.49*(b-0.46))*(2.25+0.88*b)+vec3(0.0,-0.46,0.0),0.081);
    } else if (j == 2.0 || j == 50.0) {
        if (tree == 0.0) {
            vec3 offset = vec3(-0.061,0.06*b,0.04)+spoke(theta+0.91)*(0.046+0.161*b);
            vec4 waist = vec4(mix(base,end.xyz,0.43)+offset,0.298+0.042*a);
            if (j == 2.0) { end = waist; } else { start = waist; }
        }
    } else if (j >= 58.0) {
        float hand = (j-58.5)*2.0;
        start = vec4(spoke(theta)*(1.25+0.66*a)+vec3(0.0,0.211*b,0.0),0.126);
        end = vec4(spoke(theta+hand*(0.18+0.15*b))*(1.89+0.41*a+0.19*hand),0.061);
    } else if (j >= 3.0) {
        float leaves = exp2(stages);
        float first = min(50.0,count)-leaves;
        float path = j-2.0;
        if (j >= first && j < 50.0) { path = j-first+leaves; }
        if (j >= 51.0) { path = j-50.0; }
        start = junction(floor(path*0.5),theta,id,stages,t,rest);
        end = junction(path,theta,id,stages,t,rest);
        if (tree == 0.0 && path <= 7.0) {
            float side = hashCell(vec2(path+15.0,id));
            float torque = hashCell(vec2(id,path+23.0));
            vec3 bend = spoke(theta+1.55)*(side-0.5)*0.41+vec3(0.0,0.29*(torque-0.5),0.0);
            vec4 knuckle = vec4(mix(start.xyz,end.xyz,0.47)+bend,mix(start.w,end.w,0.74)*(0.84+0.23*side));
            if (j < 50.0) { end = knuckle; } else { start = knuckle; }
        }
        if (j >= first && j < 50.0) {
            float r = 0.521+0.074*hashCell(vec2(path,id))+0.145*(4.0-stages);
            start = vec4(end.xyz+vec3(0.0,0.08,0.0),-r);
            end = vec4(start.xyz,r);
        }
    }
    // Different exposures to prevailing wind give the smaller trees a lean.
    if (tree > 0.5) {
        float lean = 0.28*cos(tree*7.16);
        float shape = 0.79+0.17*hashCell(vec2(79.0,tree));
        start.x += lean*start.y;
        end.x += lean*end.y;
        start.y *= shape;
        end.y *= shape;
    }
    start = vec4(root+scale*start.xyz,scale*start.w);
    end = vec4(root+scale*end.xyz,scale*end.w);
    if (j == 0.0) { end.y = mix(end.y,karst(end.xz),0.43); }
    if (j == 1.0 || j >= 58.0) {
        start.y = mix(start.y,karst(start.xz),0.43);
        end.y = karst(end.xz)-0.093;
    }
    // Bind grain and resin to the undeformed endpoints, including the joins.
    if (pixel.x > 4.0) { return end; }
    if (pixel.x > 3.0) { return start; }
    if (pixel.x < 1.0) { return start; }
    if (pixel.x < 2.0) { return end; }
    vec3 p = start.xyz-camera();
    vec3 q = end.xyz-camera();
    if (start.w < 0.0) { return silhouette(p,-start.w,1.0/2.04); }
    vec4 aCap = silhouette(p,start.w,1.0);
    vec4 bCap = silhouette(q,end.w,1.0);
    return vec4(min(aCap.xy,bCap.xy),max(aCap.zw,bCap.zw));
}

void main() { fragColor = draw(gl_FragCoord.xy); }
