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
uniform float lavender;
uniform float sunlight;
uniform float breeze;
uniform float haze;
uniform float warmth;
uniform highp sampler2D windowTex;
uniform highp sampler2D stemsTex;
uniform highp sampler2D depthTex;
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

float wave() { return 6.28318530718*fract(time); }
float bell(float x) { return exp(-x*x); }
float cp(float q) { return 6.28318530718*fract(q/24.0); }
float tile(vec2 p, vec2 count) {
    vec2 l = floor(p);
    vec2 f = fract(p);
    f *= f*(vec2(3.0)-2.0*f);
    vec2 a = l-count*floor(l/count);
    vec2 b = a+vec2(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2(b.x,a.y)),f.x),
               mix(hashCell(vec2(a.x,b.y)),hashCell(b),f.x),f.y);
}

float ribbon(float z) {
    float a = cp(z);
    return 1.301*sin(a-0.719)+0.173*sin(2.0*a+0.811);
}

vec3 camera() {
    float t = wave();
    float z = fract(travel)*24.0;
    float x = ribbon(z)+0.473+2.791*(drift-0.5)+0.161*sin(2.0*t);
    float y = 1.577+0.976*(altitude-0.48)+0.119*cos(cp(z)*2.0)+0.073*sin(t);
    return vec3(x,y,z);
}

vec3 viewRay(vec2 uv) {
    float t = wave();
    float tall = 1.0-smoothstep(0.62,1.51,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.21*resolution.x);
    p = turn(p,0.0057*sin(t*2.0));
    vec2 yz = turn(vec2(p.y,1.046-0.179*tall),0.071+0.071*(altitude-0.48)+0.011*sin(t));
    vec2 xz = turn(vec2(p.x,yz.y),-0.126-0.151*tall+0.036*sin(t+0.691)+0.113*(drift-0.5));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 mas() {
    float a = cp(camera().z);
    return vec3(6.37,1.285,15.81-1.413*sin(a));
}
float anchor() { return floor(camera().z*32.0); }
// Sweep world-space stem planes. Use ray depth to reject occluded
// florets, and integrate subpixel leaves front to back.
vec4 pollen(vec3 eye, vec3 ray, float floorT) {
    if (ray.y>0.031 || ray.z<0.051 || floorT>=10.63) { return vec4(0.0); }
    float inv = 1.0/ray.z;
    vec2 slope = ray.xy*inv;
    float start = max(0.27*ray.z,floorT*ray.z-0.911);
    float base = anchor();
    float gust = breeze*sin(2.0*wave());
    float gustY = breeze*cos(wave());
    // The paired shoots of each tuft straddle a fixed world plane.
    // Phase the lattice with travel so new rows enter only at the horizon.
    float first = 2.0*ceil(16.0*(eye.z+start)-0.25)-base;
    vec3 sum = vec3(0.0);
    float through = 1.0;
    float aa = 0.731/min(resolution.y,resolution.x*1.21);
    // Pad for the blade tilt, stagger and filter radius. Project the
    // longitudinal offset onto the scan plane at grazing angles.
    vec2 reach = vec2(0.109,0.123)+0.027*abs(slope);
    for (int j = 0; j<16; j++) {
        float iz = first+2.0*float(j);
        float rz = (iz+base+0.5)/32.0-eye.z;
        float dist = rz*inv;
        if (dist>floorT+0.017 || through<0.027) { break; }
        if (iz<0.0 || iz>=384.0) { continue; }
        vec2 hit = eye.xy+rz*slope;
        hit.x += (fract((iz+base)*0.25)-0.25)*0.029;
        float x0 = hit.x*32.0+383.5;
        int left = max(0,int(ceil(x0-32.0*reach.x)));
        int right = min(767,int(floor(x0+32.0*reach.x)));
        if (left>right) { continue; }
        float blur = clamp(dist*aa,0.00091,0.0093);
        // Each bit selects a stalk within reach of the ray. The wider
        // fallback also covers unusual projection aspect ratios.
        for (int groupX = left; groupX<=right; groupX+=8) {
            vec4 low = texelFetch(windowTex,ivec2(groupX,int(iz*0.5)),0);
            vec4 high = texelFetch(windowTex,ivec2(min(groupX+4,767),int(iz*0.5)),0);
            vec4 lower = step(abs(vec4(hit.y)-low),vec4(reach.y));
            vec4 upper = step(abs(vec4(hit.y)-high),vec4(reach.y));
            uint bits = uint(dot(lower+16.0*upper,vec4(1.0,2.0,4.0,8.0)));
            for (int pick = 0; pick<8; pick++) {
                if (bits==0u) { break; }
                uint flag = bits & (~bits+1u);
                bits = bits & (bits-1u);
                int ix = groupX+int(floatBitsToUint(float(flag))>>23u)-127;
                if (ix>right) { break; }
                vec4 stem = texelFetch(stemsTex,ivec2(ix,int(iz*0.5)),0);
                float y = hit.y-stem.x;
                float x = hit.x-(float(ix)-383.5)/32.0;
                float skirt = 1.0-smoothstep(0.23,0.67,stem.w);
                for (int b = 0; b<2; b++) {
                    float blade = float(b);
                    float random = fract(stem.z*23.717+0.711*blade);
                    float h = fract(random*7.67);
                    float dz = (0.933*blade-0.4665+0.787*(h-0.5))/32.0;
                    vec2 p = vec2(x+(0.5-blade)*0.015+0.009*(random-0.5),y+0.021*(h-0.49))+slope*dz;
                    float lean = clamp(stem.y+0.631*(h-0.5),-0.933,0.933);
                    float invLen = inversesqrt(1.0+lean*lean);
                    float along = (p.y+lean*p.x)*invLen;
                    float side = (p.x-lean*p.y)*invLen;
                    float len = 0.097+0.071*random+(0.029*h-0.019)*skirt;
                    float u = 0.5+along/len;
                    if (abs(side)>0.022+blur || u< -0.053 || u>1.071) { continue; }
                    float vitality = sat(0.29*stem.w+0.51*random+0.33*stem.z+0.193*lavender+0.23*h);
                    float bloom = smoothstep(0.687,0.808,vitality);
                    bloom *= smoothstep(0.418,0.802,stem.w+0.157*h);
                    float flower = smoothstep(0.408,0.528,u)*bloom;
                    float whorl = (u-0.451)*(13.0+3.191*h);
                    float bead = fract(whorl)-0.5;
                    float turnLeaf = fract(floor(whorl)*0.618+random);
                    float floret = 0.52+0.433*sqrt(max(0.0,1.0-4.0*bead*bead));
                    float spike = (0.00391+0.00269*stem.z)*floret*(1.0-0.593*smoothstep(0.791,1.009,u));
                    float bladeT = sat((u-0.13)/0.87);
                    float bend = (2.0*turnLeaf-1.0)*0.0043*flower;
                    float lance = sin(3.14159*bladeT);
                    float leaf = 0.00169+0.00237*bell((u-0.23)*6.0);
                    leaf = mix(0.00114+0.00449*lance,leaf,bloom);
                    bend += (1.0-bloom)*0.0151*(h-0.5)*bladeT*bladeT;
                    leaf *= 1.0-0.32*skirt;
                    bend += skirt*0.0141*(0.5-random)*lance;
                    float radial = mix(leaf,spike,flower);
                    float local = side+bend;
                    radial *= 1.0-0.89*skirt*smoothstep(0.811,1.0,u);
                    // A shorter leaf branches from the same tuft. Resolve
                    // its taper and light independently of the flowering stem.
                    float branch = fract(random*17.83+stem.z*0.577);
                    float sideT = sat((u-0.027-0.201*branch)/(0.603+0.137*h+0.117*(1.0-branch)));
                    float sweep = 0.0091+0.0052*stem.z+0.0021*gust*(random-0.5)+0.0019*gustY*(branch-0.5);
                    float offshoot = side+(2.0*step(0.5,random)-1.0)*sweep*sideT*(1.0+(1.49*branch-0.23)*(1.0-sideT));
                    float bud = flower*smoothstep(0.549,0.767,sideT);
                    float width = (0.0067+0.0087*skirt)*sideT*(1.0-sideT);
                    width += bud*(0.0039+0.0017*bead)*(1.0-smoothstep(0.809,0.987,sideT));
                    width *= smoothstep(0.063,0.156,branch);
                    if (abs(offshoot)-width<abs(local)-radial && width>0.00001) {
                        local = offshoot;
                        radial = width;
                        flower = bud;
                    }
                    float gap = max(max(-u,u-1.0)*len,abs(local)-radial);
                    if (gap>blur) { continue; }
                    float cover = (1.0-smoothstep(-blur,blur,gap))*min(1.0,1.51*radial/blur);
                    float facet = sat(0.493-0.53*local/max(0.001,radial));
                    float key = sat(0.66-0.53*lean+0.179*h+0.19*stem.w);
                    float rim = sat(0.5+turnLeaf*0.37+0.191*bead+0.243*facet);
                    float light = (0.233+0.913*key)*(0.261+0.781*max(0.0,stem.w))*(0.427+0.723*sunlight);
                    vec3 sage = mix(vec3(0.013,0.027,0.016),vec3(0.231,0.299,0.101),sat(0.781*h+0.437*facet));
                    sage *= (0.899+0.67*facet+0.207*bell(local*1807.0))*(0.717+0.51*h);
                    vec3 lilac = mix(vec3(0.046,0.017,0.081),vec3(0.386,0.199,0.413),rim*rim);
                    lilac *= (0.413+0.797*lavender)*(0.43+0.583*floret);
                    lilac += vec3(1.257,0.737,0.467)*smoothstep(0.667,0.973,u)*key*facet*rim;
                    sage += vec3(0.287,0.187,0.057)*smoothstep(0.871,0.993,h)*key*smoothstep(0.5,0.981,u);
                    // The folded leaf catches grazing sunlight along its
                    // pale margin even in the shadow of the flower heads.
                    float edge = smoothstep(0.51,0.979,facet);
                    float fill = (0.21+0.57*edge+0.21*key)*(0.43+0.57*random);
                    sage += vec3(0.177,0.207,0.113)*skirt*fill*(0.21+0.79*h);
                    light += skirt*(0.139+0.247*fill);
                    vec3 rgb = mix(sage,lilac,flower)*light*(0.293+0.777*sat(u+0.09));
                    cover *= smoothstep(0.0,0.137,rz-start)*(1.0-smoothstep(floorT-0.003,floorT+0.017,dist));
                    cover *= sat(1.0+stem.w);
                    sum += rgb*cover*through;
                    through *= 1.0-cover;
                }
            }
        }
    }
    float sunward = sat(0.391-0.711*ray.x);
    vec3 light = sum;
    light += vec3(0.067,0.041,0.029)*sunward*(1.0-through)*sunlight;
    return vec4(light,1.0-through);
}

// Keep each column of the original camera. Near the eye every scan
// line is sampled. Above this point the same stalks occupy less area,
// so advance along their long axis and reconstruct between samples.
vec4 draw(vec2 pixel) {
    vec2 size = vec2(textureSize(depthTex,0));
    float hinge = floor(size.y*0.129)+0.5;
    float row = pixel.y+max(0.0,pixel.y-hinge);
    // Interlace adjacent columns past the transition. Every missing
    // sample then has a measured neighbour on all four sides.
    if (pixel.y>hinge) { row -= fract(floor(pixel.x)*0.5)*2.0; }
    if (row>=size.y) { return vec4(0.0); }
    float d = texelFetch(depthTex,ivec2(vec2(pixel.x,row)),0).x;
    return pollen(camera(),viewRay(vec2(pixel.x,row)/size),d);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
