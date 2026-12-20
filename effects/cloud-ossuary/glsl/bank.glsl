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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float breath;
uniform float curl;
uniform highp sampler2D strataTex;
uniform highp sampler2D topsTex;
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

float spine(float z) {
    return 1.831*sin(0.291*z)+0.093*z+8.691*smoothstep(13.0,29.0,z);
}
float scaleAt(float z) {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
float crest(float z) {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}
vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(spine(6.3*approach-0.27)+0.113+0.591*(travel-0.5),1.539+0.846*altitude+crest(6.3*approach-0.27),6.3*approach-0.27);

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.053*cos(phase));
    vec2 yz = turn(vec2(film.y,0.679),0.228+0.021*sin(phase));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.386*cos(0.291*(6.3*approach+2.97))+0.263));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 sun() { return normalize(vec3(1.213,0.396,1.0)); }

vec4 layer(vec2 uv) {
    return textureLod(strataTex,abs(fract(uv*0.5)*2.0-vec2(1.0)),0.0);
}

// Low cloud cells have broad convex tops. Shear the turbulent
// boundary with height and carry the wind around a closed orbit.

vec4 puff(vec2 p) {
    vec2 uv = abs(fract(p*0.5)*2.0-vec2(1.0));
    return textureLod(topsTex,(uv*510.999+vec2(0.5))/512.0,0.0);
}
// Coarser optical-depth probes omit the finest erosion lobe.
float bulk(vec3 p) {
    vec2 q = turn(p.xz,0.367)*0.0243+vec2(0.23,0.811)+vec2(0.001,-0.001)*p.y;
    vec4 a = puff(q);
    return -5.53+6.71*(a.x-0.48)+2.38*(a.y-0.641)+1.159*(a.z-0.611)+0.53*(a.a-0.633)-p.y;
}
float liquid(vec3 p) {
    vec2 q = turn(p.xz,0.367)*0.0243+vec2(0.23,0.811)+vec2(0.001,-0.001)*p.y;
    vec4 a = puff(q);
    vec4 b = layer(3.81*q+vec2(-0.016*p.y,0.017*p.y));
    float h = -5.49+6.71*(a.x-0.48)+2.38*(a.y-0.641)+1.159*(a.z-0.611)+0.772*(b.x-0.5)+0.53*(a.a-0.633);
    return h-p.y;
}
vec4 draw(vec2 uv) {
    float t = fract(time)*6.28318530718;
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec2 dir = ray.xy/max(0.093,ray.z);
    vec2 wind = vec2(cos(t),sin(t));
    float phase = sat(dot(ray,sun()));
    float forward = 0.031/pow(1.5929-1.54*phase,1.5);
    vec3 gold = vec3(1.107,0.579,0.267);
    float high = fbm(dir*vec2(4.69,24.3)+0.21*wind);
    high = 0.83*high+0.29*fbm(vec2(11.3,83.1)*dir+0.13*wind+vec2(0.36*high));
    float veilLight = 0.439+1.317*high*high;
    vec3 sky = mix(vec3(0.116,0.164,0.233),gold,exp(-4.69*max(0.0,ray.y)))*veilLight;
    sky += vec3(1.186,0.804,0.489)*(0.021+0.223*forward+0.174*pow(phase,9.0));
    float barrier = 165.0;
    for (int k = 0; k<4; k++) {
        float f = float(k);
        float z = 124.0-21.0*f;
        vec2 q = (eye.xy+dir*(z-eye.z))/z;
        float x = q.x*(3.87-f*0.331)+f*21.13;
        float peak = fbm(vec2(x,11.0*f));
        float ridge = (peak*peak*0.243-0.096)*(1.0-0.103*f);
        float y = ridge-q.y;
        if (y>0.0) {
            float spire = fbm(vec2(9.0*x+11.0*y,17.0*y+6.91*peak));
            vec3 outcrop = vec3(0.296,0.253,0.226)*(0.213+2.14*spire*spire);
            sky = mix(outcrop,gold,(0.176+0.137*(3.0-f))*(0.579+phase*0.391));
            barrier = (z-eye.z)/max(0.093,ray.z);
        }
    }
    vec3 light = vec3(0.0);
    float trans = 1.0;
    sky = mix(sky,vec3(0.631,0.347,0.211),1.0-smoothstep(-0.157,-0.049,ray.y));
    // Rock needles punch through the cloud deck. The cloud march ends
    // at each spire, leaving visible vapor between the ridge and the eye.
    if (ray.y<0.143 && ray.y> -0.37) {
        for (int i = 0; i<3; i++) {
            float k = float(i);
            float z = 64.0-18.3*k;
            float x = eye.x+dir.x*(z-eye.z);
            float y = eye.y+dir.y*(z-eye.z);
            float dx = x-(49.7-4.09*k);
            if (i==2) { dx -= 7.7; }
            float tooth = 0.619+0.381*cos(dx*2.49+2.91*k);
            float flutes = 1.0-abs(2.0*fbm(vec2(x*0.81,k+7.0))-1.0);
            float peak = -8.84+(9.37+5.89*tooth+2.73*flutes)*exp(-abs(dx)*(0.149+0.029*k));
            peak += 3.1*fbm(vec2(0.61*x,2.73*k));
            peak -= 2.63*k;
            if (y<peak && ray.z>0.097 && z>eye.z) {
                float fold = fbm(vec2((x+0.56*y)*1.4,y*0.313));
                float strata = fbm(vec2(2.61*x-1.17*y,1.39*y));
                float air = 0.13+0.061*(2.0-k)+0.21*phase;
                float rim = smoothstep(0.0,0.093,peak-y);
                vec3 stone = vec3(0.473,0.418,0.396)*(0.091+0.59*sq(fold)+1.17*sq(strata)*sq(fold));
                sky = mix(sky,mix(stone,gold,air),rim);
                barrier = (z-eye.z)/ray.z;
            }
        }
    }
    float layerDepth = 0.0;
    if (ray.y<0.057) {
        float nearD = max(0.43,(eye.y+1.013)/max(0.001,-ray.y));
        float farD = min(barrier,(eye.y+10.11)/max(0.01,-ray.y));
        vec3 drift = vec3(wind.x*1.61,0.13*sin(2.0*t),wind.y*1.21);
        float d = nearD;
        float last = nearD;
        float prev = -0.09;
        for (int i = 0; i<34; i++) {
            if (d>farD || trans<0.014) { break; }
            vec3 p = eye+d*ray+drift;
            float height = liquid(p);
            if (height<0.0) {
                last = d;
                prev = height;
                d += max(0.073,0.0047*d-0.351*height);
                continue;
            }
            if (prev<0.0) {
                d = mix(last,d,-prev/(height-prev));
                p = eye+d*ray+drift;
                height = max(0.061,liquid(p));
            }
            prev = height;
            float rho = sat(1.371*height+0.111);
            float stepLength = 0.087+0.0037*d+0.212*rho;
            float density = 2.411*sat(liquid(p+sun()*0.271))+2.029*sat(bulk(p+sun()*0.913))+1.169*sat(bulk(p+sun()*3.17));
            float vis = exp(-density);
            float absorb = 1.0-exp(-rho*stepLength*(3.531+2.371*veil));
            float rim = 1.0-exp(-2.31*rho);
            float powder = 2.0*vis*(1.0-vis*vis);
            vec3 skyFill = vec3(0.071,0.062,0.076)*(0.589+0.921*sat(p.y*0.211+1.91));
            vec3 scatter = gold*(0.019+0.343*powder+vis*(1.106+forward))*(0.931+0.371*rim);
            vec3 volume = mix(skyFill+scatter,gold,1.0-exp(-0.0036*d));
            d += stepLength;
            light += volume*(trans*absorb);
            layerDepth += d*trans*absorb;
            trans *= 1.0-absorb;
        }
    }
    return vec4(light+trans*sky,layerDepth+trans*barrier);
}

void main() { fragColor = draw(v_texCoord); }
