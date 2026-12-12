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
uniform float bloom;
uniform float fracture;
uniform float fissure;
uniform float power;
uniform float current;
uniform float spores;
uniform float focus;
uniform float hue;
uniform float gloss;
uniform float halo;
uniform float trailIntensity;
uniform highp sampler2D reefTex;
uniform highp sampler2D orbitTex;
in vec2 v_texCoord;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u))*2.32830643654e-10;
}

vec2 spin(vec2 p, float a) {
    return vec2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f*f*(vec2(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2(1.0,0.0)),f.x),
               mix(hashCell(i+vec2(0.0,1.0)),hashCell(i+vec2(1.0)),f.x),f.y);
}

vec3 spectrum(float t) {
    float a = 6.2831853*(t+hue-0.5);
    float blue = 0.5+0.5*cos(a);
    float rose = pow(max(0.0,sin(a)),5.0);
    return mix(vec3(0.32,0.018,1.0),vec3(0.005,0.83,1.0),blue*blue)+rose*vec3(0.93,0.008,0.07);
}

vec3 camera(float phase) {
    return vec3(44.0*(travel-0.5),2.1+4.8*altitude,8.0*(approach-0.5));
}

vec3 sight(vec2 uv, float phase) {
    return normalize(vec3(uv.x+0.105*sin(phase),uv.y+0.062-0.11*altitude,1.08));
}
// The eddies control where sparks appear. Only their centres move with the
// current. Measure the light in an orthonormal plane so every head stays round.
vec4 streamField(vec2 p, float k, float period, float phase) {
    float offsetX = 9.3*k+2.0*sin(phase+1.8*k)+2.5*current;
    float offsetY = 4.2+1.9*sin(k*2.7+phase);
    vec2 eddy = vec2(period*(fract((p.x-offsetX)/period+0.5)-0.5),p.y-offsetY);
    float twist = 1.0-smoothstep(0.0,0.46*period,length(eddy));
    float turn = (2.8+2.1*current+1.1*sin(phase+2.0*k))*cos(3.14*k);
    vec2 q = p+spin(eddy,turn*twist*twist)-eddy;
    float u = 6.28318530718*(q.x-1.7*current)/period-phase+2.4*k;
    float path = q.y-4.1-1.8*sin(u)-0.76*sin(2.0*u+0.9*k+phase)-1.35*cos(2.9*k);
    float filament = path+0.16*sin(6.0*u+phase)+0.08*sin(11.0*u-phase);
    return vec4(exp(-1.9*path*path),exp(-49.0*filament*filament),
                0.19*k+0.23*sin(u)+0.13*cos(phase+k)+0.08*path,u);
}

float flowAngle(float k, float phase) {
    return 0.26*sin(phase+1.9*k)+0.11*sin(2.0*phase+k);
}

vec2 transport(float k, float phase) {
    return vec2(phase*10.18591635788,3.1*sin(2.0*phase+k)+1.6*cos(phase+2.7*k));
}


// A row can slide past its neighbours. Its constant offset breaks vertical
// alignment even at the turning points of the current.
float drift(float row, float k, float phase) {
    float r = hashCell(vec2(row,113.0+k));
    return 17.0*r+1.55*sin(2.0*phase+6.2831853*r);
}

vec2 orbitAt(vec2 id, float age) {
    float sampleTime = age*62.5;
    float row = id.y-128.0*floor(id.y/128.0);
    float band = floor(sampleTime);
    float bandRow = floor(band*0.5);
    ivec2 ij = ivec2(vec2(id.x+64.0*(band-2.0*bandRow),row+128.0*bandRow));
    vec4 pair = texelFetch(orbitTex,ij,0);
    return mix(pair.xy,pair.zw,fract(sampleTime));
}

vec2 sparkId(float column, float row, float k) {
    return vec2(column-64.0*floor(column/64.0),row+193.0*k);
}

// Evaluate past positions on the same world plane as the spark. The viewing
// ray selects a point once. No previous camera pose or screen image is used.
vec2 materialPoint(vec2 world, float k, float phase) {
    return spin(world,-flowAngle(k,phase))-transport(k,phase);
}

vec3 worldTrail(vec2 p, float k, float pitch, float phase, float blur, float aa) {
    if (trailIntensity <= 0.0) { return vec3(0.0); }
    vec2 pivot = vec2(0.0,4.1);
    vec2 world = (p-pivot)/pitch;
    vec2 start = materialPoint(world,k,phase);
    float strength = trailIntensity*0.01;
    // Fit a short quadratic arc in material coordinates. The camera is absent
    // from this fit. Limit its span by local speed to keep each step inside
    // the neighbourhood of a single lattice site.
    vec2 probe = materialPoint(world,k,phase-0.016);
    float speed = length(probe-start)/0.016;
    float duration = min(0.31*strength*strength,3.12*strength/(speed+4.0));
    vec2 middle = materialPoint(world,k,phase-0.5*duration);
    vec2 last = materialPoint(world,k,phase-duration);
    vec2 bend = 2.0*(last+start-2.0*middle);
    vec2 stepDelta = (last-start-bend)/8.0+bend/64.0;
    vec2 acceleration = bend/32.0;
    float dt = duration/8.0;
    // The luminous current modulates the entire local path. Sample it once
    // per layer, independently of the camera and the number of arc segments.
    vec4 field = streamField(p,k,pitch*64.0,phase);
    float density = spores*(0.045+0.65*field.x+0.39*field.y);
    vec3 light = vec3(0.0);
    for (int j = 0; j < 8; j++) {
        float now = phase-float(j)*dt;
        vec2 endPoint = start+stepDelta;
        vec2 mid = 0.5*(start+endPoint);
        for (int y = 0; y < 2; y++) {
            float row = floor(mid.y)+float(y);
            float slide0 = drift(row,k,now);
            float slide1 = drift(row,k,now-dt);
            for (int x = 0; x < 2; x++) {
                float column = floor(mid.x-0.5*(slide0+slide1))+float(x);
                vec2 id = sparkId(column,row,k);
                float seed = hashCell(id);
                if (seed >= density+0.055) { continue; }
                float b = hashCell(id+vec2(61.0,11.0));
                vec2 d0 = start-vec2(column+slide0,row)-orbitAt(id,float(j)*dt);
                vec2 d1 = endPoint-vec2(column+slide1,row)-orbitAt(id,float(j+1)*dt);
                vec2 segment = d1-d0;
                float f = clamp(-dot(d0,segment)/max(0.0000001,dot(segment,segment)),0.0,1.0);
                vec2 delta = d0+f*segment;
                float rr = dot(delta,delta);
                if (rr < 0.018+4.0*aa*aa) {
                    float life = (float(j)+f)/8.0;
                    float fade = max(0.0,1.0-life);
                    float visibility = smoothstep(-0.055,0.055,density-seed);
                    float c = hashCell(id+vec2(19.0,83.0));
                    float size = 0.012+0.014*c+0.023*pow(c,9.0);
                    float width2 = (0.24*size*size+0.29*blur*blur)*(0.24+0.76*fade)+aa*aa;
                    float line = exp(-1.4*rr/width2);
                    // A line spreads its light across one dimension as its footprint widens.
                    float energy = sqrt(0.24*size*size*(0.24+0.76*fade)/width2);
                    vec3 pigment = spectrum(field.z+0.24*(b-0.5));
                    light = max(light,pigment*(2.19*strength*visibility*energy*line*fade*fade));
                }
            }
        }
        start = endPoint;
        stepDelta += acceleration;
    }
    return light;
}

// Trace the luminous paths separately. The reef depth clips each layer
// in the current view. Store that depth for edge-aware reconstruction.
vec4 draw(vec2 uv) {
    float phase = 6.28318530718*fract(time);
    float aspect = resolution.x/resolution.y;
    float framing = max(1.0,1.28/aspect);
    float px = framing*abs(dFdy(uv.y));
    vec3 eye = camera(phase);
    vec3 ray = sight((uv-0.5)*vec2(aspect,1.0)*framing,phase);
    float dist = texelFetch(reefTex,ivec2(uv*vec2(textureSize(reefTex,0))),0).a;
    vec3 light = vec3(0.0);
    float focal = 0.72+23.0*focus*focus;
    if (trailIntensity <= 0.0 || spores <= 0.0) { return vec4(light,dist); }
    for (int i = 0; i < 5; i++) {
        float k = float(i);
        if (i > 0) { k = 2.0*k-1.0; }
        float z = 6.0-1.73*(k-3.0)+0.77*max(3.0-k,0.0)*max(3.0-k,0.0);
        float depth = z-eye.z;
        float t = depth/ray.z;
        if (depth < 0.22 || t >= dist) { continue; }
        vec2 p = eye.xy+t*ray.xy;
        float fade = smoothstep(0.22,0.95,depth)*smoothstep(0.0,0.44,dist-t);
        fade *= smoothstep(0.0,0.68,p.y)*(1.0-smoothstep(10.0,17.0,p.y));
        if (fade < 0.001) { continue; }
        float pitch = 0.29+0.08*sin(k*4.7);
        float blur = min(0.052,0.040*abs(1.0-depth/focal));
        float aa = 0.84*px*depth/(1.08*pitch);
        light += fade*worldTrail(p,k,pitch,phase,blur,aa);
    }
    return vec4(light,dist);
}

void main() { fragColor = draw(v_texCoord); }
