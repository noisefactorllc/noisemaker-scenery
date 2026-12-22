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
uniform float heave;
uniform float wash;
uniform highp sampler2D worldTex;
uniform highp sampler2D maskTex;
uniform highp sampler2D arcTex;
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

float phaseAngle() { return fract(time)*6.28318530718; }
float bell(float a) { return exp(-a*a); }

vec3 camera() {
    float t = phaseAngle();
    return vec3(1.61*(travel-0.05)+0.107*sin(t),2.271+0.681*(altitude-0.37)+0.051*sin(3.0*t),2.371*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = phaseAngle();
    float portrait = 1.0-smoothstep(0.619,1.481,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.19);
    film = turn(film,0.0091*sin(2.0*t));
    vec2 yz = turn(vec2(film.y,0.951-0.211*portrait),0.0491-0.031*(altitude-0.371)+0.011*sin(t));
    vec2 xz = turn(vec2(film.x,yz.y),0.143*(travel-0.05)+0.037*sin(t)-0.043*portrait);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
// Integrate spherical, backlit droplets only up to the visible
// surface. The screen footprint is circular even in portrait.
vec3 spindrift(vec3 eye,vec3 ray,float depth) {
    vec2 slope = ray.xy/max(ray.z,0.001);
    vec2 at = (slope+vec2(2.0,1.5))*48.0;
    vec4 words = vec4(1048575.0);
    if (at.x>=0.0 && at.x<192.0 && at.y>=0.0 && at.y<144.0) {
        words = texelFetch(maskTex,ivec2(at),0);
    }
    float lit = 0.0;
    float warm = 0.0;
    float fog = 0.0;
    float pixel = 0.691/min(resolution.y,resolution.x*1.19);
    for (int i = 0; i<4; i++) {
        uint word = uint(words[i]);
        for (int j = 0; j<20; j++) {
            if (word==0u) { break; }
            uint bit = word & (~word+1u);
            word = word & (word-1u);
            int strand = 20*i+int(floatBitsToUint(float(bit))>>23u)-127;
            for (int k = 0; k<32; k++) {
                vec4 drop = texelFetch(arcTex,ivec2(k,strand),0);
                if (drop.w<=0.00001) { continue; }
                vec3 delta = drop.xyz-eye;
                float d = dot(ray,delta);
                vec3 diff = delta-d*ray;
                float radius = drop.w;
                if (d>depth+radius) { continue; }
                float r2 = dot(diff,diff);
                float blur = 0.0021*abs(d-7.0*focus-1.811);
                float spread = pixel*d+blur;
                float width = radius+spread;
                if (r2>sq(width)) { continue; }
                float r = sqrt(r2);
                float cover = (1.0-smoothstep(radius-spread,width,r))*sat(1.37*radius/max(spread,0.0001));
                cover *= smoothstep(-radius,radius,depth-d);
                float light = sat(0.219+0.217*drop.x+0.191*drop.y);
                lit += cover*(0.461+light+0.611*bell((r/width-0.53)*5.91));
                fog += cover*0.81;
                warm += cover*0.81*light;
            }
        }
    }
    return vec3(lit,fog,warm);
}
// Thin films collect along shared boundaries as perforations spread.
float joint(vec2 p) {
    vec2 key = floor(p);
    float a = 7.0;
    float b = 7.0;
    for (int i = 0; i<9; i++) {
        vec2 id = key+vec2(float(i%3)-1.0,float(i/3)-1.0);
        vec2 q = p-id-vec2(0.13)-0.74*vec2(hashCell(id),hashCell(id+vec2(11.0,21.0)));
        float d = dot(q,q);
        b = min(b,max(a,d));
        a = min(a,d);
    }
    return sqrt(b)-sqrt(a);
}
// Invert the flight on inclined fans of ejecta. Adjacent launch
// velocities share a membrane until gravity stretches it apart.
vec3 lace(vec3 eye,vec3 ray,float depth) {
    vec3 result = vec3(0.0);
    for (int i = 0; i<3; i++) {
        float layer = float(i);
        float eventTime = 3.0*fract(time)+0.211-0.023*layer;
        float age = fract(eventTime)*2.091;
        float key = floor(eventTime)-3.0*floor(eventTime/3.0);
        float open = smoothstep(0.029,0.157,age)*(1.0-smoothstep(0.61,0.919,age));
        if (open<0.001) { continue; }
        vec3 axis = vec3(0.117*(1.0-layer),0.173*(layer-1.31),1.0);
        vec3 root = vec3(0.139+0.061*layer,0.471,5.21+0.37*layer);
        float rate = dot(ray,axis);
        if (rate<=0.071) { continue; }
        float d = (dot(root-eye,axis)-0.379*age)/rate;
        if (d>depth || d<=0.0) { continue; }
        vec3 p = eye+d*ray;
        vec2 lift = vec2(0.37*age,9.41*age*age);
        vec2 v = (p.xy-root.xy+lift)/max(0.011,age);
        float outline = length(v*vec2(0.277,0.129));
        if (p.y<0.0 || outline>=1.79 || v.y<0.071) { continue; }
        float u = v.x-0.117*v.y*sin(2.371*key+3.11*layer);
        float fingers = bell((u+0.711)*6.31)+0.729*bell((u-1.331)*7.1);
        outline -= 0.201*fingers*smoothstep(3.91,7.19,v.y);
        vec2 uv = v*vec2(3.311,2.91)+vec2(17.13*layer+13.0*key);
        float f = fbm(uv*0.619);
        float jitter = noise2(uv*3.31+vec2(f));
        float body = 1.0-smoothstep(0.419,1.073,outline+0.737*(f-0.539));
        float lip = smoothstep(0.0,0.391,p.y)*smoothstep(0.0,0.071,depth-d);
        vec2 bent = uv+vec2(1.71*f+0.327*jitter,0.891*noise2(uv+vec2(f))+0.137*jitter);
        bent += vec2(noise2(bent*3.731),noise2(bent*4.17+vec2(11.37)))*0.231;
        float web = joint(bent);
        float thickness = 0.039+0.093*body*body+0.141*sq(jitter);
        float aa = min(0.21,2.211*d/(resolution.y*age));
        float thread = 1.0-smoothstep(thickness-aa,thickness+aa,web);
        float torn = smoothstep(0.119,0.471,0.71*f+0.619*jitter-age*0.573);
        torn *= smoothstep(0.197,0.611,jitter+0.371*body);
        float finger = smoothstep(5.0,7.1,v.y);
        torn = mix(torn,0.811+0.189*jitter,finger*0.671);
        thread = mix(thread,1.0,smoothstep(0.31,0.91,body)*(1.0-smoothstep(0.21,1.13,p.y)));
        float alpha = open*pow(body,0.731)*lip*torn*thread*1.391;
        float backlight = sat(0.291+0.51*jitter+0.37*p.x);
        result += vec3(alpha*(0.79+1.19*backlight),alpha,alpha*backlight*(0.671+0.329*finger));
    }
    return result;
}
// Drift of atomised seawater around the breaking crest.
vec3 saltFog(vec3 eye,vec3 ray,float depth) {
    float t = phaseAngle();
    float cycle = fract(3.0*fract(time)+0.197);
    float burst = smoothstep(0.0,0.159,cycle)*(1.0-smoothstep(0.271,0.739,cycle));
    if (burst<0.0001) { return vec3(0.0); }
    float high = 0.37+1.03*smoothstep(0.011,0.263,cycle);
    float stepSize = 0.217/max(0.19,ray.z);
    vec3 p = eye+ray*((3.99-eye.z)/max(0.19,ray.z));
    if (abs(p.x)>4.91 || p.y>4.19 || p.y< -0.91) { return vec3(0.0); }
    float sum = 0.0;
    float direct = 0.0;
    for (int i = 0; i<17; i++) {
        vec3 q = p+ray*(float(i)*stepSize);
        float d = dot(q-eye,ray);
        if (d>depth+0.117) { break; }
        float h = max(-0.471,q.y-0.37-0.57*cycle);
        float x = q.x-0.331+0.19*h;
        float z = q.z-5.91+1.17*cycle;
        float lobe = sq(x/(0.571+0.211*h))+sq(z/(0.63+0.191*h))+sq(h/high);
        float base = sq(0.63*x)+sq(0.99*z)+sq(h*1.731);
        float reach = min(lobe,base);
        float body = bell(0.887*reach)*smoothstep(0.117,0.571,q.y)*(1.0-smoothstep(1.31,2.53,h));
        if (body<0.011) { continue; }
        vec2 uv = vec2(2.41*x+1.19*z,1.93*h-1.61*z)+vec2(0.71*cycle+0.49*cos(t),-3.73*cycle+0.49*sin(t));
        float w = noise2(uv);
        float grit = noise2(uv*5.19+vec2(2.91*w));
        float flecks = noise2(uv*vec2(19.17,12.31)+vec2(grit));
        float density = smoothstep(0.37,0.73,w*0.469+grit*0.301+flecks*0.23)*body;
        float m = density*smoothstep(-0.117,0.117,depth-d)*stepSize;
        sum += m;
        direct += m*(0.53+0.731*grit+0.091*x);
    }
    float a = 1.0-exp(-sum*(3.719*burst)*(0.53+veil));
    return vec3(a,direct/max(0.001,sum),burst);
}
vec3 expose(vec3 c) {
    vec3 light = max(c,vec3(0.0));
    float peak = max(light.r,max(light.g,light.b));
    float y = dot(light,vec3(0.24,0.68,0.08));
    float hot = smoothstep(1.2,6.0,y);
    vec3 x = mix(light,vec3(y),0.26*hot);
    vec3 film = x*(x+vec3(0.046))/(x*(x+vec3(0.25))+vec3(0.32));
    vec3 colorGain = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

// World-aligned sheets, each with its own wind phase and focus distance.
vec3 scatter(vec3 eye, vec3 ray, float depth, float t) {
    vec3 light = vec3(0.0);
    for (int k = 0; k < 7; k++) {
        float z = float(k)*2.45+1.5;
        float dist = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        float span = 0.56+0.04*z;
        vec2 flow = (p-(vec2(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2(z*17.0);
        vec2 cell = floor(flow);
        float id = hashCell(cell);
        vec2 shift = vec2(id,hashCell(cell+vec2(3.0,27.0)));
        vec2 delta = fract(flow)-vec2(0.5)-(shift-vec2(0.5))*0.65;
        delta += vec2(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        float blur = 0.0024*abs(dist-6.0*focus-1.2);
        float rad = (0.0027+0.004*id+blur+dist*0.00074)/span;
        float r = dot(delta,delta)/sq(rad);
        float shine = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        float fade = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3(0.88024,1.74,1.74)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*motes*0.13;
}

vec4 draw(vec2 uv) {
    ivec2 pixel = ivec2(uv*vec2(textureSize(worldTex,0)));
    vec4 sampleColor = texelFetch(worldTex,pixel,0);
    vec3 radiance = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(time));
    vec3 ray = viewRay(uv);
    vec3 mist = saltFog(camera(),ray,sampleColor.a);
    vec3 spray = spindrift(camera(),ray,sampleColor.a)+lace(camera(),ray,sampleColor.a);
    radiance = mix(radiance,vec3(0.761,1.037,1.43)*mist.y,mist.x);
    float cover = 1.0-exp(-spray.y*(0.39+0.711*motes));
    vec3 sunlit = mix(vec3(0.719,1.053,1.551),vec3(1.451,1.281,1.171),smoothstep(0.417,1.0,spray.z/max(0.001,spray.y)));
    radiance = mix(radiance,sunlit*(0.211+0.517*spray.x/max(spray.y,0.001)),cover*(1.0-0.197*mist.x));
    vec3 halo = vec3(0.0);
    ivec2 hi = ivec2(textureSize(worldTex,0))-ivec2(1);
    for (int i = 0; i < 8; i++) {
        float a = float(i)*2.39996;
        vec2 delta = vec2(cos(a),sin(a))*(0.96+0.14*float(i*i))*resolution.y/720.0;
        vec3 spill = texelFetch(worldTex,clamp(pixel+ivec2(round(delta)),ivec2(0),hi),0).rgb;
        halo += max(spill-vec3(0.54),vec3(0.0));
    }
    radiance += halo*0.033;
    float grain = (hashCell(vec2(pixel))-0.5)*0.007;
    return vec4(clamp(expose(radiance)+vec3(grain),vec3(0.0),vec3(1.0)),1.0);
}

void main() { fragColor = draw(v_texCoord); }
