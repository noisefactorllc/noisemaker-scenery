#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunbeams;
uniform float mist;
uniform float foliage;
uniform float water;
uniform float warmth;
uniform highp sampler2D groveTex;
uniform highp sampler2D frondsTex;
uniform highp sampler2D bowerTex;
uniform highp sampler2D visibilityTex;
uniform highp sampler2D airTex;
uniform highp sampler2D bounceTex;
uniform highp sampler2D landTex;
uniform highp sampler2D peakTex;
in vec2 v_texCoord;
out vec4 fragColor;

const float TAU = 6.28318530718;
const float PERIOD_Z = 24.0;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float wrapMod(float x, float m) { return x - m * floor(x / m); }

float hash21(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2(i.x, y0)), hash21(vec2(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2(i.x, y1)), hash21(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

float fbm3Z(vec2 p, float repY) {
    float v = 0.0;
    float a = 0.52;
    vec2 q = p;
    float r = repY;
    for (int i = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

// Gently meandering coastal redwood ravine creek centerline.
float creekCenterX(float pzLin) {
    float a = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

vec4 channelAt(vec2 p) {
    vec2 grid = vec2(clamp(p.x*32.0+255.5,0.001,510.999),wrapMod(p.y*32.0-0.5,768.0));
    ivec2 i = ivec2(grid);
    ivec2 j = ivec2(i.x,(i.y+1)%768);
    vec2 f = fract(grid);
    vec4 a = mix(texelFetch(landTex,i,0),texelFetch(landTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(landTex,j,0),texelFetch(landTex,j+ivec2(1,0),0),f.x);
    return mix(a,b,f.y);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
float terrain(vec3 eye, vec3 ray, float limit, int layer) {
    vec2 gridOrigin = eye.xz*32.0+vec2(255.5,-0.5);
    vec2 velocity = ray.xz*32.0;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    if (gridOrigin.x<0.001 || gridOrigin.x>510.999) { return 180.0; }
    float span = min(limit,(mix(0.001,510.999,dir.x)-gridOrigin.x)*inv.x);
    float a = 0.0;
    if (layer==1 && eye.y>0.014) {
        if (ray.y>=0.0) { return 180.0; }
        a = (0.014-eye.y)/ray.y;
    }
    float coarseTo = 0.0;
    float checkTo = 0.0;
    for (int k = 0; k<1650; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        if (ray.y>0.0 && h>7.71) { break; }
        vec2 g = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            if (a>=coarseTo-0.000001) {
                vec2 block = floor(g*0.03125);
                vec2 edge = ((block+dir)*32.0-gridOrigin)*inv;
                coarseTo = min(span,min(edge.x,edge.y));
                float upper = texelFetch(peakTex,ivec2(int(block.x)*4,(int(block.y)+96)%24*4),0)[layer+2];
                if (min(h,eye.y+ray.y*coarseTo)>upper) {
                    a = max(a+0.00001,coarseTo);
                    continue;
                }
            }
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,ivec2(int(tile.x),(int(tile.y)+384)%96),0)[layer];
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-gridOrigin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = ivec2(int(cell.x),(int(cell.y)+3072)%768);
        ivec2 j = ivec2(i.x+1,(i.y+1)%768);
        float h00 = texelFetch(landTex,i,0)[layer];
        float h10 = texelFetch(landTex,ivec2(j.x,i.y),0)[layer];
        float h01 = texelFetch(landTex,ivec2(i.x,j.y),0)[layer];
        float h11 = texelFetch(landTex,j,0)[layer];
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            vec2 uv = gridOrigin+velocity*a-cell;
            vec2 sl = vec2(h10-h00,h01-h00);
            float twist = h00-h10-h01+h11;
            float c = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            float m = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            float q = -twist*velocity.x*velocity.y;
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
    return 180.0;
}

// Project the same crown openings onto the understory and onto the
// suspended droplets. Follow the light path rather than the view plane.
float dapple(vec3 p, vec3 sunDir) {
    vec2 a = p.xz-sunDir.xz*(p.y/sunDir.y);
    float clear = noise2Z(a*0.625,15.0);
    float gaps = noise2Z(a*2.0,48.0);
    float leaf = noise2Z(a*8.75,210.0);
    return smoothstep(0.48,0.78,clear*0.58+0.25*gaps+0.17*leaf);
}

// Fixed tree lines beyond the ravine. Reproject the same canopy from
// the water hit so its reflected crowns track the moving viewpoint.

vec3 applyForestAtmosphere(vec2 uv, vec3 eye, vec3 ray, vec3 col, float depth, float t, vec3 sunDir) {
    float dist = min(depth,34.0);
    float fog = 1.0-exp(-dist*(0.003+0.008*sat(mist)));
    vec3 fogColor = mix(vec3(0.067,0.084,0.093),vec3(0.248,0.214,0.181),pow(sat(dot(ray,sunDir)),6.0));
    vec3 color = mix(col,fogColor,fog);
    ivec2 sz = ivec2(textureSize(airTex,0));
    vec2 adr = uv*vec2(sz)-vec2(0.5);
    ivec2 px = ivec2(floor(adr));
    ivec2 top = sz-ivec2(1);
    vec2 f = fract(adr);
    vec4 a = texelFetch(airTex,clamp(px,ivec2(0),top),0);
    vec4 b = texelFetch(airTex,clamp(px+ivec2(1,0),ivec2(0),top),0);
    vec4 c = texelFetch(airTex,clamp(px+ivec2(0,1),ivec2(0),top),0);
    vec4 d = texelFetch(airTex,clamp(px+ivec2(1),ivec2(0),top),0);
    vec4 prefix = mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    vec4 ramp = clamp(vec4(dist/5.73)-vec4(0.0,1.0,2.0,3.0),vec4(0.0),vec4(1.0));
    float scatter = dot(prefix-vec4(0.0,prefix.xyz),ramp);
    return color+vec3(1.0,0.794,0.52)*scatter*sunbeams*(0.039+0.049*mist)*(0.55+0.65*warmth);
}

// Square timbers, through-bolted sway braces and low stone footings.

// A single stem position for bark and crown, including the deck clearing.

// Trace towering furrowed coastal redwood trunks flanking the ravine.

// Sample both layers on the same footprint for the wet contact line.
vec3 slopeAt(vec2 p, int layer) {
    vec2 e = vec2(0.017,0.0);
    float x = channelAt(p-e.xy)[layer]-channelAt(p+e.xy)[layer];
    float z = channelAt(p-e.yx)[layer]-channelAt(p+e.yx)[layer];
    return normalize(vec3(x,2.0*e.x,z));
}

vec3 shadeRavine(vec3 p, vec3 ray, vec3 sunDir) {
    vec4 bed = channelAt(p.xz);
    vec3 n = slopeAt(p.xz,0);
    float side = abs(p.x-creekCenterX(p.z));
    vec2 q = p.xz+vec2(0.36,0.82)*p.y;
    float patches = fbm3Z(q*2.0,48.0);
    float ridges = noise2Z(q*17.0,408.0);
    float flecks = noise2Z(q*95.0,2280.0);
    float wet = 1.0-smoothstep(0.0,0.11,p.y-bed.y);
    float rock = smoothstep(0.016,0.067,bed.w);
    float moss = smoothstep(0.38,0.73,patches*0.65+0.19*ridges+0.19*flecks);
    moss *= smoothstep(0.12,0.83,n.y)*(1.0-wet)*smoothstep(1.4,2.33,side);
    float duff = (1.0-rock)*smoothstep(1.64,2.7,side);
    vec3 stone = mix(vec3(0.044,0.053,0.063),vec3(0.247,0.213,0.17),sq(bed.z));
    stone *= (0.53+0.72*patches+0.47*flecks);
    vec3 base = mix(stone,vec3(0.106,0.065,0.032)*(0.28+1.32*flecks),duff);
    base = mix(base,vec3(0.112,0.149,0.047)*(0.56+0.76*foliage)*(0.28+1.18*flecks),moss);
    vec3 gn = normalize(n+0.37*vec3(ridges-0.5,0.0,flecks-0.5));
    float lit = dapple(p,sunDir);
    float ao = (0.37+0.63*sat(n.y))*(0.56+0.44*smoothstep(0.0,0.081,bed.w));
    vec3 diffuse = vec3(0.52,0.56,0.55)*ao+vec3(2.52,1.91,1.05)*sat(dot(gn,sunDir))*(0.075+lit)*(0.46+warmth);
    vec3 refl = reflect(ray,gn);
    float spec = pow(sat(dot(refl,sunDir)),27.0);
    float sky = sq(1.0-sat(dot(gn,-ray)))*sat(refl.y);
    return base*diffuse*(1.0-0.45*wet)+vec3(0.49,0.62,0.81)*sky*wet+vec3(0.98,0.77,0.51)*spec*(0.066+lit)*(wet+0.11);
}

vec3 shadeCreekWater(vec3 p, vec3 ray, vec3 reflected, vec3 sunDir) {
    vec3 wn = slopeAt(p.xz,1);
    vec3 bent = refract(ray,wn,0.751);
    float deep = terrain(p,bent,1.35,0);
    vec3 bed = p+bent*min(1.35,deep);
    vec3 floorColor = shadeRavine(bed,bent,sunDir);
    float caustic = abs(noise2Z(bed.xz*6.0+wn.xz*3.81,144.0)-0.48);
    floorColor *= vec3(0.92,0.776,0.51)*(1.0+0.85*exp(-caustic*22.0));
    floorColor = mix(vec3(0.022,0.032,0.019),floorColor,exp(-min(deep,1.35)*(4.75-3.33*sat(water))));
    vec3 bounce = reflect(ray,wn);
    bounce.y = max(0.02,bounce.y);
    bounce = normalize(bounce);
    float glint = pow(sat(dot(bounce,sunDir)),161.0)*(0.22+0.78*dapple(p,sunDir));
    float fres = 0.069+0.826*pow(1.0-sat(dot(wn,-ray)),4.28);
    return mix(floorColor,reflected,fres)+vec3(2.5,2.1,1.56)*glint;
}

// Solve the rib curvature in the local frond frame. Invert the oblique
// leaflet pitch so the mask and venation track the very same pinna.
vec4 pinnae(vec2 pos, float kind, float width) {
    float s = pos.x;
    float id = fract(kind);
    float y = pos.y;
    float side = 2.0*step(0.0,y)-1.0;
    float across = abs(y);
    float aa = clamp(width,0.00035,0.009);
    float midrib = 1.0-smoothstep(0.0011,0.0026+aa,across*(0.56+0.81*s));
    float count = 17.0+floor(id*11.0);
    float span = 0.113*pow(max(0.001,sin(3.14159*s)),0.57)*(1.09-0.56*s);
    float k = 0.48;
    if (kind > 1.0) { count = 13.0+floor(id*8.0); span *= 0.73; k = 0.71; }
    if (kind>2.0) {
        count = 44.0;
        span = (0.094+0.027*sin(25.0*s+id*11.0))*(1.0-s*s);
        k = 0.84;
    }
    if (across > span*1.25+aa && midrib <= 0.0) { return vec4(0.0); }
    float u = (s-k*across-0.93*sq(across))*count+0.21*side+0.053*sin(s*94.0+id*47.0);
    float seed = hash21(vec2(floor(u),floor(kind*317.0)+side));
    float reach = across/max(0.001,span*(0.68+0.41*seed));
    float rib = fract(u)-0.5;
    float halfWidth = (0.202+0.086*seed)*sqrt(sat(4.0*reach*(1.0-reach)));
    if (kind > 1.0 && kind < 2.0) { halfWidth *= 1.01; }
    float fall = 1.0-smoothstep(0.71,1.02,reach);
    float cut = max((abs(rib)-halfWidth)/count,(reach-1.0)*span);
    float blade = (1.0-smoothstep(-aa,aa,cut))*step(0.046,s)*fall;
    float vein = exp(-32.0*abs(rib))+0.44*sq(sin(46.0*reach+8.1*abs(rib)));
    if (kind>2.0) {
        float projected = smoothstep(0.137,0.691,width*count);
        blade = mix(blade,1.81*halfWidth*fall*smoothstep(0.0,0.051,s),projected);
        vein = mix(vein,0.317,projected);
        midrib = max(midrib,1.0-smoothstep(0.003,0.0043+aa,across*(0.55+0.73*s)));
    }
    float coverage = max(midrib,blade)*smoothstep(0.0,0.066,1.0-s);
    return vec4(coverage,rib*side,seed,vein+midrib);
}

vec4 overlayBankFerns(vec3 eye, vec3 ray, vec4 scene, float t, vec3 sunDir) {
    vec4 hit = scene;
    vec3 inv = (2.0*step(vec3(0.0),ray)-vec3(1.0))/max(abs(ray),vec3(0.0000001));
    vec2 coord = ray.xy/max(ray.z,0.001)/vec2(0.04,0.05)+vec2(64.0,32.0);
    vec4 mask = vec4(4194303.0);
    if (coord.x>=0.0 && coord.x<128.0 && coord.y>=0.0 && coord.y<64.0 && ray.z>0.001) {
        mask = texelFetch(visibilityTex,ivec2(coord),0);
    }
    for (int blockId = 0; blockId < 4; blockId++) {
        uint bits = uint(mask[blockId]);
        for (int member = 0; member < 22; member++) {
            if (bits==0u) { break; }
            int g = blockId*22+int(floatBitsToUint(float(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            uint leaves = 32767u;
            if (coord.x>=0.0 && coord.x<128.0 && coord.y>=0.0 && coord.y<64.0 && ray.z>0.001) {
                leaves = uint(texelFetch(visibilityTex,ivec2(coord)+ivec2(0,64*(1+g/4)),0)[g%4]);
            }
            if (leaves==0u) { continue; }
            vec4 lo = texelFetch(bowerTex,ivec2(0,g),0);
            vec4 hi = texelFetch(bowerTex,ivec2(1,g),0);
            vec3 a = (lo.xyz-eye)*inv;
            vec3 b = (hi.xyz-eye)*inv;
            vec3 nearD = min(a,b);
            vec3 farD = max(a,b);
            float start = max(0.0,max(nearD.x,max(nearD.y,nearD.z)));
            if (start >= hit.a || start > min(farD.x,min(farD.y,farD.z))) { continue; }
            for (int j = 0; j<15; j++) {
                if (leaves==0u) { break; }
                int i = int(lo.w)+int(floatBitsToUint(float(leaves & (~leaves+1u)))>>23u)-127;
                leaves = leaves & (leaves-1u);
                vec4 root = texelFetch(frondsTex,ivec2(0,i),0);
                vec4 bend = texelFetch(frondsTex,ivec2(3,i),0);
                vec3 normal = bend.xyz;
                vec4 spine = texelFetch(frondsTex,ivec2(1,i),0);
                vec4 across = texelFetch(frondsTex,ivec2(2,i),0);
                float scale = 2.0*spine.w;
                vec3 along = spine.xyz;
                // Exact intersection with a drooping parabolic ribbon.
                // Anchor both ends and tilt the normal with its tangent.
                vec3 offset = (eye-root.xyz)/scale;
                float arch = bend.w;
                // A ray outside the projected width and bend cannot hit
                // either root of the arch.
                vec3 lateral = cross(ray,along);
                float sideSpan = 0.14*abs(dot(lateral,across.xyz));
                float extent = arch*dot(lateral,normal);
                if (abs(dot(lateral,offset)-0.5*extent)>sideSpan+0.5*abs(extent)+0.0001) { continue; }
                float z = dot(ray,normal);
                float b0 = dot(ray,along);
                float x0 = dot(offset,along);
                float qa = 4.0*arch*b0*b0;
                float qb = z+8.0*arch*x0*b0;
                float qc = dot(offset,normal)-arch*(1.0-4.0*x0*x0);
                float disc = qb*qb-4.0*qa*qc;
                if (disc<0.0) { continue; }
                float rootQ = -0.5*(qb+(2.0*step(0.0,qb)-1.0)*sqrt(disc));
                for (int side = 0; side<2; side++) {
                    float depth = 0.0;
                    if (side==0) {
                        if (abs(rootQ)<0.0000001) { continue; }
                        depth = scale*qc/rootQ;
                    } else {
                        if (abs(qa)<0.0000001) { continue; }
                        depth = scale*rootQ/qa;
                    }
                    if (depth<=0.16 || depth>=hit.a) { continue; }
                    vec3 point = eye+ray*depth;
                    vec3 rel = point-root.xyz;
                    vec2 pos = vec2(dot(rel,spine.xyz),dot(rel,across.xyz))/scale+vec2(0.5,0.0);
                    if (pos.x < 0.0 || pos.x > 1.0 || abs(pos.y) > 0.14) { continue; }
                    vec4 leaf = pinnae(pos,root.w,0.64*depth/(min(resolution.y,resolution.x*1.24)*scale*max(0.37,abs(dot(normal,ray)))));
                    if (leaf.x < 0.028) { continue; }
                    vec3 n = normalize(normal+across.xyz*leaf.y*1.17+spine.xyz*(pos.x-0.5)*(8.0*arch));
                    float lit = dapple(point,sunDir);
                    float glint = abs(dot(n,sunDir));
                    float spec = pow(max(0.0,dot(reflect(ray,n),sunDir)),28.0);
                    float base = 0.15+0.61*leaf.z+0.18*leaf.w;
                    vec3 blade = mix(vec3(0.014,0.042,0.006),vec3(0.121,0.314,0.036),sq(base));
                    float opening = smoothstep(0.0,0.72,pos.x);
                    float mottling = noise2(pos*vec2(187.0,91.0)+vec2(root.w*31.0));
                    vec3 green = blade*(0.32+0.58*glint)*(0.43+0.57*opening);
                    green += vec3(0.542,0.435,0.088)*lit*glint*base*opening;
                    green += vec3(0.14,0.17,0.22)*spec*(0.36+1.12*lit);
                    green *= 0.54+0.64*mottling+0.23*leaf.w;
                    green *= vec3(0.85,0.731,0.86)*(0.52+0.74*sat(foliage));
                    if (root.w>2.0) {
                        green *= vec3(0.59,0.52,0.61);
                        green += vec3(0.042,0.073,0.007)*lit*glint;
                    }
                    leaf.x *= 1.0-smoothstep(12.5,18.5,depth);
                    hit = vec4(mix(hit.rgb,green,leaf.x),mix(hit.a,depth,smoothstep(0.0,0.77,leaf.x)));
                }
            }
        }
    }
    return hit;
}

vec3 camera() {
    float t = TAU*fract(time);
    float zScroll = fract(travel)*PERIOD_Z;
    float swayX = (sat(drift)-0.5)*1.45+0.14*sin(t);
    float altY = 1.27+(sat(altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3(creekCenterX(zScroll)+swayX,altY,zScroll);
}
vec4 draw(vec2 uv) {
    vec2 res = max(resolution, vec2(1.0));
    vec2 film = (uv - vec2(0.5)) * res / min(res.y, res.x * 1.24);
    float t = fract(time) * TAU;
    float zScroll = fract(travel) * PERIOD_Z;

    float swayX = (sat(drift) - 0.5) * 1.45 + 0.14 * sin(t);
    vec3 eye = camera();
    vec3 lookAt = vec3(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.77 + (sat(altitude) - 0.5) * 0.35, 16.0+zScroll);
    vec3 fwd = normalize(lookAt - eye);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 ray = normalize(fwd * 1.084 + right * film.x + up * film.y);

    vec3 sunDir = normalize(vec3(-0.34, 0.558, 0.79));

    ivec2 px = ivec2(uv*vec2(textureSize(groveTex,0)));
    vec4 hit = texelFetch(groveTex,px,0);
    if (hit.w<0.0 || hit.w>23.0) {
        ivec2 size = ivec2(textureSize(bounceTex,0));
        vec2 pos = uv*vec2(size)-vec2(0.5);
        vec2 f = fract(pos);
        ivec2 ij = ivec2(floor(pos));
        vec3 acc = vec3(0.0);
        float total = 0.0;
        for (int i = 0; i<4; i++) {
            ivec2 cell = ivec2(i%2,i/2);
            vec4 sampleRay = texelFetch(bounceTex,clamp(ij+cell,ivec2(0),size-ivec2(1)),0);
            if (sampleRay.w<0.0 || (sampleRay.w>0.0)!=(hit.w<0.0)) { continue; }
            vec2 d = abs(f-vec2(cell));
            float slope = (sampleRay.w+min(hit.w,0.0))/(0.035+0.016*abs(hit.w));
            float weight = (1.0-d.x)*(1.0-d.y)/(1.0+slope*slope);
            acc += sampleRay.rgb*weight;
            total += weight;
        }
        vec3 radiance = (acc+0.0001*vec3(0.062,0.081,0.071))/(total+0.0001);
        if (hit.w<0.0) {
            hit = vec4(shadeCreekWater(eye-ray*hit.w,ray,radiance,sunDir),-hit.w);
        } else {
            hit = vec4(mix(hit.rgb,radiance,smoothstep(23.0,33.4,hit.w)),min(hit.w,34.0));
        }
    }
    hit = overlayBankFerns(eye,ray,hit,t,sunDir);
    vec3 col = applyForestAtmosphere(uv,eye,ray,hit.rgb,hit.a,t,sunDir);
    return vec4(max(col,vec3(0.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }
