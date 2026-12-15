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
uniform float palette;
uniform float light;
uniform float inclination;
uniform float precession;
uniform float corona;
uniform float incense;
uniform float polish;
uniform float dust;
uniform highp sampler2D sceneTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

float rnd(float j) {
    return hashCell(vec2(j,87.0));
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

float fbm(vec2 p) {
    vec2 q = p;
    float a = 0.52;
    float h = 0.0;
    for (int i = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2(3.75);
        a *= 0.5;
    }
    return h;
}

float sq(float x) {
    return x*x;
}

vec2 unit(float a) {
    return vec2(cos(a),sin(a));
}

float box(vec2 p, vec2 h) {
    vec2 q = abs(p)-h;
    return min(max(q.x,q.y),0.0)+length(max(q,vec2(0.0)));
}

float ink(float d, float aa) {
    return 1.0-smoothstep(-aa,aa,d);
}

float glow(float r, float s) {
    return 1.0/(1.0+sq(r/s));
}

float scaleView() {
    return max(1.0/resolution.y,1.12/resolution.x);
}

vec2 view(vec2 pixel) {
    return (pixel-0.5*resolution)*scaleView();
}

vec3 film(vec3 c) {
    vec3 x = max(c,vec3(0.0));
    vec3 mapped = x*(x*2.51+vec3(0.03))/(x*(2.43*x+vec3(0.59))+vec3(0.14));
    return sqrt(clamp(mapped,vec3(0.0),vec3(1.0)));
}

vec3 sampleScene(vec2 pixel) {
    ivec2 size = textureSize(sceneTex,0);
    vec2 q = pixel*vec2(size)/resolution-vec2(0.5);
    vec2 f = fract(q);
    ivec2 i = clamp(ivec2(floor(q)),ivec2(0),size-ivec2(1));
    ivec2 j = clamp(ivec2(floor(q))+ivec2(1),ivec2(0),size-ivec2(1));
    return mix(mix(texelFetch(sceneTex,i,0).rgb,texelFetch(sceneTex,ivec2(j.x,i.y),0).rgb,f.x),
               mix(texelFetch(sceneTex,ivec2(i.x,j.y),0).rgb,texelFetch(sceneTex,j,0).rgb,f.x),f.y);
}

// The rose window is on the far wall. Turn the camera up slightly
// so the verticals converge as the eye moves down the aisle.
vec3 eyePoint() {
    return vec3(0.35*(travel-0.5),-0.087+0.134*(altitude-0.5),1.0-0.96/(0.82+0.31*approach));
}

vec2 pitch() {
    return unit(0.096+0.014*(altitude-0.5));
}

vec2 nave(vec2 pixel) {
    vec2 s = view(pixel);
    vec2 cs = pitch();
    vec3 eye = eyePoint();
    vec2 ray = vec2(s.x,cs.x*s.y+0.96*cs.y)/max(0.08,0.96*cs.x-cs.y*s.y);
    return eye.xy+ray*(1.0-eye.z);
}
// Project a reflected world point back into the lit nave buffer.
vec2 project(vec3 pt, vec3 eye) {
    vec3 v = pt-eye;
    vec2 cs = pitch();
    vec2 s = vec2(v.x,cs.x*v.y-cs.y*v.z)/max(0.001,dot(v.yz,cs.yx));
    return 0.5*resolution+0.96*s/scaleView();
}

// A hit carries world depth, section radius, face orientation and coverage.
// Fold heights below the pavement across it. The reflected ray can then
// meet the very same stone as the direct ray, including the plinth.
vec4 drum(vec4 hit, vec3 chord, vec2 rise, vec2 band, float radius, float aa) {
    if (chord.y>radius+aa) { return hit; }
    float halfSpan = sqrt(max(0.0,sq(radius)-sq(chord.y)))*chord.z;
    float front = chord.x-halfSpan;
    if (front>=hit.x) { return hit; }
    float y = rise.x+rise.y*front;
    float h = abs(y);
    float dy = sign(y)*rise.y;
    float cap = 0.0;
    if (h<band.x || h>band.y) {
        // The ray can still strike the annular ledge from above or below.
        if (abs(dy)<0.000001) { return hit; }
        float shift = (clamp(h,band.x,band.y)-h)/dy;
        if (shift<0.0 || shift>2.0*halfSpan || front+shift>=hit.x) { return hit; }
        front += shift;
        cap = -sign(dy);
    }
    return vec4(front,radius,cap,ink(chord.y-radius,aa));
}

// A transverse arch is a pointed annulus extruded along the aisle.
// If the front is open, intersect its circular soffit or outer curve.
vec4 vault(vec4 hit, vec3 eye, vec3 ray, float bayZ, float aa) {
    float nearZ = bayZ-0.039;
    if (nearZ>=hit.x) { return hit; }
    vec2 wall = eye.xy+ray.xy*(nearZ-eye.z);
    // The two inside curves meet at a cusp. Solve each half when the
    // ray crosses the centre line within the thickness of the arch.
    vec2 v = vec2(abs(wall.x)+0.11,wall.y-0.226);
    if (v.y+max(0.0,0.078*ray.y)< -aa) { return hit; }
    float d = length(v)-0.494;
    if (abs(d)<0.042 && v.y>=0.0) {
        return vec4(nearZ,-0.494,0.0,1.0);
    }
    float outer = sign(d);
    float radius = 0.494+0.042*outer;
    float k = dot(ray.xy,ray.xy);
    if (k<1e-7) { return hit; }
    float endX = wall.x+ray.x*0.078;
    float side = 2.0*step(0.0,wall.x)-1.0;
    for (int i = 0; i<2; i++) {
        vec2 center = vec2(side*wall.x+0.11,v.y);
        float b = center.x*side*ray.x+center.y*ray.y;
        float delta = b*b-k*(dot(center,center)-radius*radius);
        if (delta>0.0) {
            float dz = (-b-outer*sqrt(delta))/k;
            if (dz>=0.0 && dz<=0.078 && nearZ+dz<hit.x && v.y+ray.y*dz>=0.0 && side*(wall.x+ray.x*dz)>=0.0) {
                return vec4(nearZ+dz,-radius,outer,ink(dz-0.078,aa));
            }
        }
        if (side*endX>=0.0) { break; }
        side = -side;
    }
    return hit;
}

vec4 bayHit(vec3 eye, vec3 ray, float bayZ, float aa) {
    vec4 hit = vec4(2.0,0.0,0.0,0.0);
    vec2 atBay = eye.xy+ray.xy*(bayZ-eye.z);
    float x = abs(atBay.x)-0.384;
    float inv = inversesqrt(1.0+ray.x*ray.x);
    float across = abs(x)*inv;
    if (across<0.067+aa) {
        float mid = bayZ-x*sign(atBay.x)*ray.x*inv*inv;
        vec3 chord = vec3(mid,across,inv);
        vec2 rise = vec2(eye.y+0.209-eye.z*ray.y,ray.y);
        hit = drum(hit,chord,rise,vec2(0.0,0.017),0.067,aa);
        hit = drum(hit,chord,rise,vec2(0.017,0.031),0.057,aa);
        hit = drum(hit,chord,rise,vec2(0.031,0.044),0.049,aa);
        hit = drum(hit,chord,rise,vec2(0.044,0.376),0.042,aa);
        hit = drum(hit,chord,rise,vec2(0.376,0.389),0.048,aa);
        hit = drum(hit,chord,rise,vec2(0.389,0.423),0.058,aa);
        hit = drum(hit,chord,rise,vec2(0.423,0.438),0.066,aa);
    }
    if (abs(atBay.y+0.209)>0.394 && x<0.13) {
        float halfSpace = sign(atBay.y+0.209);
        vec3 origin = vec3(eye.x,halfSpace*(eye.y+0.209)-0.209,eye.z);
        hit = vault(hit,origin,vec3(ray.x,halfSpace*ray.y,1.0),bayZ,aa);
    }
    return hit;
}

float chainAngle(float t, float side) {
    return 0.074*sin(2.0*t+0.45*side)+0.016*sin(4.0*t-0.32*side);
}

vec2 suspensionPoint(float t, float side) {
    float swing = chainAngle(t,side);
    return 0.58*(vec2(0.484*side,0.781)+0.806*vec2(sin(swing),-cos(swing)));
}

// Cut the flutes, stone courses and gilt bands in local surface
// coordinates. Their silhouettes and highlights move at different rates.
vec3 masonry(vec4 hit, vec3 at, vec3 ray, float bayZ, float t, float aa) {
    float side = sign(at.x);
    float h = abs(at.y+0.209);
    vec2 radial = vec2(abs(at.x)-0.384,at.z-bayZ);
    float phi = atan(radial.x,-radial.y+1e-7);
    vec3 normal = vec3(0.0);
    float flute = 0.0;
    float joint = 0.0;
    float trim = 0.0;
    float occ = 1.0;
    vec2 uv = vec2(0.042*phi,h);
    if (hit.y>0.0) {
        float top = hit.z;
        float f = phi*24.0;
        float facing = abs(cos(phi)-side*ray.x*sin(phi))*inversesqrt(1.0+sq(ray.x));
        float resolved = smoothstep(1.5*aa,6.0*aa,0.011*facing);
        flute = (0.5+0.5*cos(f))*resolved;
        float bend = 0.34*sin(f)*resolved;
        joint = abs(fract(0.5+(h-0.044)*24.0964)-0.5)/24.0964;
        if (h<0.044 || h>0.376) {
            float band = min(abs(h-0.017),abs(h-0.031));
            band = min(band,min(abs(h-0.388),abs(h-0.423)));
            float lip = min(abs(h-0.436),abs(h-0.378));
            float fillet = min(abs(band-0.0023),lip);
            float arc = abs(fract(phi*5.092958)-0.5);
            float leaf = length(vec2(arc*0.014,h-0.406))-0.0062;
            float bead = length(vec2(0.009*arc,h-0.398))-0.0025;
            trim = glow(fillet,0.00124)+0.65*glow(leaf,0.00108)+0.63*glow(bead,0.001);
            flute *= 0.32;
            joint = band;
            bend = 0.18*sin(32.0*phi)*glow(h-0.406,0.016);
            float tip = length(vec2(0.019*arc,0.43*(h-0.406)))-0.006;
            trim += 0.43*glow(tip,0.00074)+0.23*glow(bead-0.007,0.00071);
            occ *= 1.0-0.42*glow(leaf+0.0018,0.0011);
        }
        if (top==0.0) {
            normal = vec3(side*sin(phi+bend),0.0,-cos(phi+bend));
        } else {
            normal = vec3(0.0,top,0.0);
            uv = radial;
            joint = abs(hit.y-length(radial));
            flute = 0.0;
            trim = 0.53*glow(joint-0.0019,0.0011);
        }
        occ *= (0.43+0.57*smoothstep(0.0,0.048,h))*(1.0-0.52*glow(h-0.372,0.014));
    } else {
        vec2 v = vec2(abs(at.x)+0.11,h-0.435);
        float theta = atan(v.y,v.x);
        float offset = length(v)-0.494;
        if (hit.z==0.0) {
            float roll = offset*474.0;
            float slope = 0.38*sin(roll);
            normal = normalize(vec3(side*cos(theta)*slope,sin(theta)*slope,-1.0));
            flute = 0.5+0.5*cos(roll);
        } else {
            normal = vec3(side*cos(theta),sin(theta),0.0)*hit.z;
            offset = at.z-bayZ;
            flute = 0.5+0.5*cos(469.0*offset);
            occ = 0.61;
        }
        joint = abs(fract(theta*13.0+0.5)-0.5)*0.038;
        trim = 0.64*glow(abs(offset)-0.033,0.0013)+0.15*glow(offset,0.001);
        uv = vec2(0.49*theta,offset);
    }
    vec3 eyeDir = normalize(vec3(-ray.x,-ray.y*sign(at.y+0.209),-1.0));
    vec3 towardRose = normalize(vec3(-at.x,0.312-h,1.0-at.z));
    float edge = sq(1.0-clamp(dot(eyeDir,normal),0.0,1.0));
    float moon = max(0.0,dot(towardRose,normal));
    float flame = max(0.0,dot(normal,normalize(vec3(-0.154*side,0.094-h,-0.097))));
    float gilding = pow(max(0.0,dot(normal,normalize(eyeDir+towardRose))),18.0);
    float vein = noise2(uv*vec2(135.0,68.0)+vec2(73.0*bayZ));
    float marble = 0.68+0.21*vein+0.19*noise2(uv*449.0+vec2(vein));
    float wash = 0.5+0.5*cos(23.0*h-7.0*bayZ+side*2.0*t+sin(36.0*uv.x));
    vec3 sky = mix(vec3(0.109,0.037,0.054),vec3(0.033,0.102,0.223),0.38+0.62*wash);
    vec3 flameColor = vec3(0.176,0.067,0.018)*glow(h-0.083,0.119);
    vec3 c = vec3(0.008,0.012,0.024)*(1.18-0.51*flute);
    c += sky*(0.13+0.87*light)*(0.86*moon+0.16*edge+0.21*gilding);
    c += flameColor*sq(flame)*(0.35+0.36*wash);
    c *= marble*(1.0-0.28*flute)*(0.52+0.48*smoothstep(0.0,0.0015,joint));
    // A hanging lamp throws a warm, moving reflection across the fluting.
    vec2 bob = suspensionPoint(t,side);
    vec3 delta = vec3(bob.x-at.x,bob.y+0.209-h,0.573-at.z);
    vec3 lamp = normalize(delta);
    float lit = max(0.0,dot(normal,lamp));
    float spec = max(0.0,dot(reflect(-lamp,normal),eyeDir));
    float heat = (0.7+0.24*sin(6.0*t-1.3*side)+0.09*sin(17.0*t+side))/(1.0+66.0*dot(delta,delta));
    c += vec3(0.249,0.083,0.021)*heat*lit*(0.43*marble+1.13*pow(spec,14.0));
    c += vec3(0.42,0.199,0.043)*trim*(0.31+0.33*flame+0.78*moon+1.82*gilding);
    c += vec3(0.31,0.413,0.591)*gilding*(0.1+0.19*light);
    return c*occ+vec3(0.009,0.014,0.029)*incense*bayZ;
}

vec2 spin(vec2 p, float a) {
    vec2 cs = unit(a);
    return vec2(dot(vec2(cs.x,-cs.y),p),dot(cs.yx,p));
}

vec3 brass(float s) {
    float f = clamp(s,0.0,1.0);
    return vec3(0.013,0.007,0.004)+vec3(0.41,0.198,0.061)*sq(f)+vec3(1.75,1.1,0.49)*sq(sq(sq(f)));
}
// Suspended censers in the side aisles. Sweep the smoke away from
// the brass as the bowls slow and reverse at the top of each swing.
vec3 thurible(vec3 base, vec2 p, float t, float a, float side) {
    float phase = 2.0*t+0.45*side;
    float swing = chainAngle(t,side);
    vec2 center = suspensionPoint(t,side)/0.58;
    vec2 q = p-center;
    if (abs(q.x)>0.192 || q.y< -0.116) { return base; }
    vec3 c = base;
    float heat = 0.61+0.34*sin(6.0*t-1.3*side)+0.11*sin(17.0*t+side);
    if (q.y>0.021 && q.y<0.511) {
        float height = q.y-0.025;
        vec2 v = vec2(q.x+0.11*sin(swing)-0.11*sin(0.084*sin(phase-4.0*height)),q.y);
        float plume = v.x+height*(0.19*cos(phase-3.0*height)+0.088*sin(22.0*height-4.0*t));
        float z = plume/(0.024+0.29*height);
        float fog = noise2(vec2(2.14*z+side,15.0*height)+0.62*unit(t*3.0));
        float trail = glow(z+0.74*(fog-0.5),0.286)*fog;
        trail *= smoothstep(0.0,0.021,height)*(1.0-smoothstep(0.11,0.436,height));
        c += vec3(0.159,0.208,0.362)*trail*incense*ink(abs(q.x)-0.126,0.05);
    }
    vec2 v = spin(q,-swing);
    float x = abs(v.x);
    float h = v.y;
    float chain = abs(x-0.002*sin(564.0*h+2.0*t));
    float sling = abs(x-0.031+0.31*h);
    float thread = min(max(chain-0.00158,abs(h-0.451)-0.359),max(sling-0.0012,abs(h-0.051)-0.049));
    float finial = length(v-vec2(0.0,0.099))-0.0064;
    float shine = 0.57+0.28*cos(508.0*h+2.0*t+side);
    c = mix(c,brass(shine),ink(min(thread,finial),a));
    float bowl = length(v*vec2(0.91,0.84))-0.028;
    float lip = max(x-0.039,abs(h)-0.004);
    float spire = max(x+0.54*h-0.024,-h);
    float point = length(v+vec2(0.0,0.034))-0.007;
    float shell = min(min(min(bowl,lip),spire),point);
    float flutes = sq(sin(351.0*v.x+1.91*sin(126.0*h)));
    float lit = 0.236+0.324*flutes+0.27*glow(v.x+0.008,0.004)+0.35*glow(shell+0.002,0.002);
    vec3 alloy = brass(lit);
    float lattice = abs(sin(312.0*v.x)-cos(297.0*h));
    float wick = ink(lattice-0.33,0.168)*ink(abs(h-0.012)-0.009,a);
    alloy += vec3(3.67,1.27,0.177)*wick*heat;
    c = mix(c,alloy,ink(shell,a));
    float halo = glow(length(q-vec2(0.0,0.014)),0.031)*ink(length(q)-0.074,0.036);
    return c+vec3(0.59,0.19,0.017)*halo*heat;
}

vec4 draw(vec2 pixel) {
    vec2 p = nave(pixel);
    float t = 6.2831853*fract(time);
    float a = scaleView();
    vec3 c = texelFetch(sceneTex,ivec2(pixel),0).rgb;
    vec3 eye = eyePoint();
    vec3 ray = vec3((p-eye.xy)/(1.0-eye.z),1.0);
    float wallZ = 1.0;
    if (abs(p.x)>0.547) { wallZ = eye.z+(sign(p.x)*0.547-eye.x)/ray.x; }
    float z = eye.z+(eye.y+0.209)/max(0.0001,-ray.y);
    vec2 floorPoint = vec2(eye.x+ray.x*(z-eye.z),z);
    float bayZ = 0.0;
    float filterWidth = 0.0;
    vec4 hit = vec4(2.0,0.0,0.0,0.0);
    // Piers never overlap along the nave axis. Stop at the first bay
    // that occludes the stained glass or its reflection.
    for (int i = 0; i<5; i++) {
        float row = 0.211+0.181*float(i);
        if (row-0.067>wallZ) { break; }
        float aa = max(0.00004,a*(row-eye.z));
        vec4 test = bayHit(eye,ray,row,aa);
        if (test.x>eye.z && test.x<wallZ && test.w>0.0) {
            hit = test;
            bayZ = row;
            filterWidth = aa;
            break;
        }
    }
    float solidZ = min(hit.x,wallZ);
    vec3 at = eye+ray*(solidZ-eye.z);
    vec3 stone = vec3(0.0);
    if (hit.w>0.0) { stone = masonry(hit,at,ray,bayZ,t,filterWidth); }
    if (z<solidZ) {
        float y = -at.y-0.209;
        vec2 slab = floorPoint*vec2(7.0,11.0);
        vec2 uv = fract(slab)-vec2(0.5);
        float joint = 0.5-max(abs(uv.x),abs(uv.y));
        float n = fbm(slab*vec2(2.0,3.2));
        float marble = sq(sq(sin(n*13.0+slab.y)));
        float check = hashCell(floor(slab));
        float blur = (0.73+0.55*marble)*(1.19-polish)*(0.39+0.87*smoothstep(0.0,0.25,y));
        vec3 virtualPoint = vec3(at.x,-0.209+y,at.z);
        vec2 q = project(virtualPoint,eye);
        vec2 smear = vec2(3.7*(n-0.5),23.0*(marble-0.29))*blur;
        vec3 mirror = 0.56*sampleScene(q+smear);
        mirror += 0.22*sampleScene(q+smear+vec2(0.0,14.0*blur));
        mirror += 0.22*sampleScene(q+smear-vec2(0.0,14.0*blur));
        mirror = mix(mirror,stone,hit.w);
        c = vec3(0.019,0.024,0.036)*(0.23+check)*(0.38+0.71*n+0.19*marble)+mirror*(0.139+0.33*polish);
        // Project broken pools of ruby and cobalt through the marble
        // joints in perspective. The glass and sun move at separate rates.
        vec2 sun = vec2(0.243*sin(t+0.87),0.14*cos(t));
        vec2 floorUV = vec2(floorPoint.x*0.91,(z-0.52)*0.591)-sun;
        floorUV.x -= 0.31*floorUV.y;
        float rho = length(floorUV);
        float az = atan(floorUV.y,floorUV.x+1e-7);
        float rose = sin(8.0*az-2.0*t+0.39*sin(4.0*t));
        float pane = smoothstep(0.19,0.6,abs(rose))*glow(rho-0.193-0.048*sq(rose),0.058);
        float bevel = glow(rho-0.342,0.012)*sq(cos(24.0*az-3.0*t));
        vec3 glass = mix(vec3(0.279,0.027,0.011),vec3(0.011,0.093,0.364),smoothstep(-0.47,0.47,rose));
        c += glass*(0.19+0.76*light)*smoothstep(0.0,0.059,y)*(0.17+0.92*n)*(pane+bevel);
        c *= 0.22+0.78*smoothstep(0.003,0.024,joint);
        c += vec3(0.036,0.031,0.026)*glow(joint-0.021,0.004);
        // The cylindrical foot meets the marble at its own distance.
        float row = clamp(floor((z-0.211)/0.181+0.5),0.0,4.0);
        vec2 foot = vec2(abs(floorPoint.x)-0.384,z-0.211-0.181*row);
        float contact = max(0.0,length(foot)-0.067);
        vec2 spill = normalize(vec2(0.384,-1.0+0.181*row));
        vec2 shadow = foot-spill*clamp(dot(foot,spill),0.0,0.207);
        float umbra = ink(length(shadow)-0.058,0.045)*glow(length(foot),0.143);
        c *= 1.0-0.77*glow(contact,0.023)-0.21*umbra;
    } else {
        c = mix(c,stone,hit.w);
    }
    // Project each votive stand from its position on the marble. Fold its
    // light across that same contact point and respect foreground stone.
    for (int j = 0; j<9; j++) {
        float k = float(j);
        float r = rnd(k);
        // The censers hang from the middle arch, between rows of candles.
        if (j==5 && solidZ>0.573) {
            vec2 suspension = eye.xy+ray.xy*(0.573-eye.z);
            vec2 bowlPos = vec2(suspension.x,abs(suspension.y+0.209)-0.209);
            vec3 brasswork = thurible(c,bowlPos/0.58,t,a*(0.573-eye.z)/0.58,sign(suspension.x));
            float amount = mix(0.071+0.23*polish,1.0,step(-0.209,suspension.y));
            c = mix(c,brasswork,amount);
        }
        float standZ = 0.963-0.091*k;
        if (standZ>=solidZ || standZ<eye.z) { continue; }
        float depth = standZ-eye.z;
        vec2 pos = eye.xy+ray.xy*depth;
        vec2 q = vec2(abs(pos.x)-0.259-0.023*r,pos.y+0.209);
        if (abs(q.x)>0.085) { continue; }
        float aa = a*depth;
        vec3 under = c;
        float reflected = step(q.y,0.0);
        q.y = abs(q.y);
        float h = 0.052+0.048*r;
        float phase = 13.0*t+17.4*r+2.3*sign(pos.x);
        float stir = sin(phase)+0.49*sin(19.0*t-6.7*r);
        float flame = h+0.006+0.0027*stir;
        float bowl = h-0.017;
        float width = 0.00158+0.0109*glow(q.y,0.0038)+0.0078*glow(q.y-bowl,0.0036)+0.0038*glow(q.y-0.018,0.004);
        float stand = max(abs(q.x)-width,max(q.y-bowl,-q.y));
        float wick = box(q-vec2(0.0,h-0.009),vec2(0.0025,0.009));
        float polishLine = glow(q.x-0.42*width,width*0.23);
        vec3 candlestick = vec3(0.012,0.009,0.006)+vec3(0.337,0.141,0.051)*polishLine*(0.43+0.36*sin(q.y*673.0));
        c = mix(c,candlestick,ink(stand,aa));
        c = mix(c,vec3(0.41,0.214,0.094)*(0.42+0.38*glow(q.x,0.002)),ink(wick,aa));
        float height = q.y-flame;
        float flick = 0.0023*stir+0.002*sin(t*4.0+1.6*k)+0.001*sin(356.0*height-16.0*t);
        float bend = smoothstep(-0.006,0.019,height)*flick;
        float widthF = 0.41+0.55*smoothstep(0.0,0.022,height);
        float d = length(vec2(q.x-bend,height*widthF));
        float core = ink(d-0.0026,0.00184);
        c += vec3(1.53,0.361,0.046)*core;
        c += vec3(0.082,0.197,0.46)*glow(length(vec2(q.x,height+0.005)),0.00146);
        float flicker = 0.74+0.17*stir+0.079*sin(18.0*t+123.0*r);
        c += vec3(2.96,1.33,0.31)*flicker*(glow(d,0.00198)+0.0031*glow(d,0.013))*ink(d-0.06,0.027);
        c += vec3(0.113,0.044,0.008)*glow(length(vec2(q.x+0.58*flick,0.103*(q.y+h))),0.003)*flicker;
        c = mix(c,under,reflected*(0.94-0.19*polish));
    }
    for (int i = 0; i<6; i++) {
        float l = float(i);
        vec2 u = (p+vec2(0.11*l*travel,0.0))*(6.0+2.0*l)+vec2(0.0,-5.0*fract(time))+0.61*unit(t*2.0+l);
        u.x += 0.33*sin(6.7*p.y+3.0*t+l);
        vec2 id = floor(u);
        float r = hashCell(vec2(id.x+15.0*l,5.0*fract(id.y/5.0)+0.1));
        float d = length(fract(u)-vec2(0.5+0.29*sin(r*17.0),0.5+0.28*cos(71.0*r)));
        float sparkle = sq(0.5+0.49*cos(5.0*t+39.0*r));
        float bokeh = 0.005+0.018*sq(l*0.2);
        vec3 fleck = mix(vec3(0.18,0.64,0.91),vec3(1.56,1.02,0.53),smoothstep(0.09,0.79,r));
        c += fleck*sq(r)*dust*glow(d,bokeh)*ink(d-0.14,0.05)*(0.38+1.38*sparkle);
    }
    return vec4(film(c*1.12),1.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
