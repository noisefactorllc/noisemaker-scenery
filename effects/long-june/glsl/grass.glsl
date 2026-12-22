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
uniform float wind;
uniform float bloom;
uniform float sunset;
uniform float motes;
uniform float focus;
uniform highp sampler2D worldTex;
uniform highp sampler2D standTex;
uniform highp sampler2D windrowTex;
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

float flank(float v) { return step(0.0,v)*2.0-1.0; }
float pathX(float z) {
    float k = 0.628318531*z;
    return 0.274*sin(k)+0.084*sin(2.0*k-0.79);
}
float soilAt(float x) { return 0.061*x+0.041*abs(x); }
vec3 camera() {
    float t = wave();
    float z = 10.0*fract(time)+0.327*(approach-0.5);
    return vec3(0.831*pathX(z)+0.203*(travel-0.5)+0.051*sin(t*2.0),0.978+0.267*(altitude-0.59)+0.037*sin(t*3.0),z);
}
vec3 viewRay(vec2 uv) {
    float t = wave();
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.23);
    film = turn(film,0.013*cos(2.0*t+0.5));
    vec2 yz = turn(vec2(film.y,0.954),0.081+0.019*sin(t+0.86));
    vec2 xz = turn(vec2(film.x,yz.y),0.103*(travel-0.5)-0.021*cos(t)+0.023*sin(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.497,0.119+0.061*sunset,1.0)); }
vec4 draw(vec2 uv) {
    vec3 ray = viewRay(uv);
    vec3 eye = camera();
    vec4 back = texelFetch(worldTex,ivec2(uv*vec2(textureSize(worldTex,0))),0);
    float t = wave();
    float inv = 1.0/ray.z;
    float solar = length(ray-sun());
    float glow = exp(-5.73*solar);
    float first = floor(eye.z*6.0);
    float trans = 1.0;
    float depth = back.a;
    vec3 color = vec3(0.0);
    float unit = 0.717/min(resolution.y,resolution.x*1.23);
    float ySlope = ray.y-soilAt(ray.x);
    // The ground is convex. Its two slopes give a lower bound on
    // clearance along the ray, even when it crosses the path.
    float gap = eye.y-soilAt(eye.x)-0.91;
    int start = 0;
    if (gap>0.0) {
        start = 56;
        if (ySlope<0.0) {
            float entry = min(10.0,gap*ray.z/max(0.00001,-ySlope));
            start = max(0,int(floor(6.0*entry))-1);
        }
    }
    if (start<56) {
        for (int j = start; j<56; j++) {
            float index = first+float(j);
            float row = index-60.0*floor(index/60.0);
            vec4 gusts = texelFetch(windrowTex,ivec2(j,0),0);
            float z = gusts.x;
            float d = (z-eye.z)*inv;
            if (d>=back.a || trans<0.019) { break; }
            if (d<0.109) { continue; }
            vec2 p = eye.xy+d*ray.xy;
            float y = p.y-soilAt(p.x);
            if (y>0.917 || y< -0.039) { continue; }
            float phase = t*2.0+row*0.314159265+0.691*p.x;
            float gust = wind*sin(phase)+gusts.z;
            float lane = gusts.y;
            float x = p.x-sq(y)*(0.391*gust+0.771*(lane-0.41))-0.189*y*gusts.w;
            float ax = x*32.0+512.0;
            int i = int(floor(ax));
            float blur = min(0.009,d*unit);
            if (i< -1 || i>1024) { continue; }
            for (int k = -1; k<=1; k++) {
                if (i+k<0 || i+k>=1024) { continue; }
                vec4 plant = texelFetch(standTex,ivec2(i+k,int(row)),0);
                if (plant.x<0.029 || y>plant.x+blur) { continue; }
                float a = plant.w;
                float fy = y/plant.x;
                float u = sat(fy);
                float offset = (ax-float(i+k)-0.5)/32.0+(a-0.5)*0.0121-y*plant.y*0.329;
                float w = 0.00047+(0.0017+0.0021*a)*(1.0-u);
                if (abs(offset)>0.032+blur) { continue; }
                float r = abs(offset)-w;
                float fan = abs(offset+(a-0.5)*0.0093*(1.0-u));
                float curl = (0.0211-0.01*u)*sin(fy*5.37+a*5.911);
                float leaf = abs(fan-abs(curl))-0.00497*(1.0-u);
                leaf = max(leaf,y-plant.x*(0.47+0.291*a));
                float ear = smoothstep(0.883,0.961,u)*step(0.867,a);
                float hull = fract(71.13*fy+71.13*offset+a*7.31);
                r -= ear*sqrt(sat(10.0*(1.0-u)))*(0.0017+0.0021*hull);
                r = min(r,leaf);
                if (r>blur) { continue; }
                float flame = sat((a-0.31)*1.61);
                float face = sat(0.53+0.41*gust+0.29*a-offset*53.1);
                vec3 green = mix(vec3(0.037,0.061,0.009),vec3(0.369,0.339,0.041),sq(face));
                vec3 straw = mix(vec3(0.293,0.107,0.009),vec3(1.491,0.683,0.141),face);
                vec3 blade = mix(green,straw,sq(flame)*smoothstep(0.357,0.821,u));
                blade *= (0.43+1.931*sq(u))*plant.z*(0.751+0.791*lane);
                blade += vec3(1.911,1.071,0.271)*(0.197+3.731*glow)*sq(ear*hull+0.271*face);
                float speckle = hashCell(floor(vec2(y*371.0,ax*13.71+3.73*y)));
                float awn = sq(sq(sat(r*93.11+0.911)));
                blade *= 0.491+0.861*speckle;
                blade += vec3(2.871,1.173,0.193)*sq(plant.z)*awn*sq(u)*sq(speckle);
                float cover = (1.0-smoothstep(-blur,blur,r))*smoothstep(0.113,0.531,d);
                cover *= (1.0-smoothstep(7.13,9.071,z-eye.z))*smoothstep(-0.033,0.019,y);
                color += trans*cover*blade;
                trans *= 1.0-cover;
                if (trans<0.53) { depth = min(d,depth); }
            }
        }
    }
    color += trans*back.rgb;
    vec3 delta = ray-sun();
    float angle = atan(delta.y,delta.x+0.000001);
    float beams = pow(abs(cos(5.0*angle)),21.0)*exp(-12.0*solar);
    float light = 0.063+0.771*smoothstep(0.591,6.37,depth);
    vec3 air = vec3(2.89,1.13,0.141)*(0.111*glow*light+1.311*beams*light);
    air += vec3(4.11,1.717,0.491)*exp(-27.0*solar);
    return vec4(color+air,depth);
}

void main() { fragColor = draw(v_texCoord); }
