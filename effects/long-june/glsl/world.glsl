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
uniform highp sampler2D plantsTex;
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
    float t = fract(time)*6.28318531;
    return vec3(0.21*(travel-0.5)+0.057*sin(t*2.0),0.87+0.33*(altitude-0.5)+0.039*sin(t*3.0),0.47*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    float t = fract(time)*6.28318531;
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.32);
    film = turn(film,0.017*cos(2.0*t+0.5));
    vec2 yz = turn(vec2(film.y,0.96),0.077+0.033*sin(t+0.86));
    vec2 xz = turn(vec2(film.x,yz.y),0.083*(travel-0.5)+0.047*cos(2.0*t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

vec3 sun() { return normalize(vec3(-0.58,0.123+0.071*sunset,1.0)); }

// Curves are evaluated at their own depths. The farm sits on the last meadow ridge.
float groundLine(float x) {
    return 0.111+0.091*sin(2.74*x-0.22)+0.009*sin(5.1*x+0.3);
}

vec3 valley(vec3 eye, vec3 ray, float t) {
    vec2 s = ray.xy/ray.z;
    vec2 uv = s+eye.xy/78.0;
    float solar = length(ray-sun());
    vec3 gold = vec3(2.41,1.02,0.29);
    vec3 sky = vec3(0.0);
    float below = groundLine(uv.x)-uv.y;
    if (below <= 0.0) {
        vec2 skyUV = s*vec2(2.81,7.4)+0.18*vec2(sin(t),cos(t));
        float vapor = fbm(skyUV+vec2(1.86*fbm(skyUV*0.67)));
        float cloud = smoothstep(0.49,0.63,vapor);
        float lining = exp(-49.0*abs(vapor-0.54));
        sky = mix(vec3(0.089,0.39,0.78),vec3(1.71,0.84,0.42),exp(-6.1*max(s.y-0.11,0.0)));
        sky = mix(sky,vec3(0.091,0.057,0.084)+gold*(0.51+lining)*exp(-2.71*solar),cloud);
        sky += gold*(0.51+sunset)*(0.27+0.39*(1.0-cloud))*exp(-4.1*solar);
        sky += vec3(4.1,2.91,1.6)*(1.0-smoothstep(0.017,0.019,solar)+0.17*exp(-24.0*solar));
        for (int j = 0; j < 4; j++) {
            float k = 3.0-float(j);
            float x = 3.1*(s.x+eye.x/(337.0-68.0*k))+11.71*k;
            float top = 0.089+0.131*fbm(vec2(x,1.71))-0.042*k;
            float drop = top-s.y;
            if (drop > 0.0) {
                vec2 field = vec2(7.14*x,drop*88.0+3.2*x);
                float crop = fbm(field+vec2(noise2(field*0.41)));
                vec3 ridge = mix(vec3(0.16,0.21,0.29),vec3(0.21,0.26,0.041)*crop,0.28*k);
                sky = ridge+vec3(0.59,0.31,0.16)*(0.41+drop*3.1)*exp(-0.49*k)+gold*exp(-4.3*solar)*0.29;
                break;
            }
        }
    } else {
        vec2 cropUV = vec2(uv.x*9.1,below*39.1);
        float furrow = fbm(cropUV+vec2(0.37*sin(3.14*uv.x)));
        float meadow = noise2(uv*vec2(189.0,317.0));
        float bank = smoothstep(0.019,0.13,below);
        float red = smoothstep(0.32,0.76,furrow+0.77*meadow-0.39)*bank;
        sky = mix(vec3(0.39,0.29,0.041),vec3(0.12,0.14,0.013),furrow);
        sky *= 0.41+1.31*meadow;
        sky += vec3(2.91,0.011,0.002)*red*red;
        float lane = abs(below-0.049-0.008*sin(uv.x*7.1));
        float hedge = exp(-206.0*abs(lane-0.009-0.006*furrow));
        sky *= 1.0-0.47*hedge;
        sky += gold*exp(-4.61*solar)*0.19;
    }
    // A farmhouse with two wings, hipped tiled roofs and a chimney.
    vec2 p = uv-vec2(0.561,groundLine(0.561)-0.006);
    if (abs(p.x) < 0.156 && p.y > -0.027 && p.y < 0.128) {
        for (int j = 0; j < 2; j++) {
            float k = float(j);
            vec2 q = (p-vec2(0.071*k,-0.012*k))/(1.0-0.28*k);
            float roof = 0.061-0.166*abs(q.x);
            float side = smoothstep(-0.031,-0.029,q.x);
            float y = q.y+0.211*abs(q.x+0.031);
            float stone = noise2(q*vec2(641.0,811.0));
            if (abs(q.x) < 0.082 && y > 0.0 && y < 0.061) {
                float windows = length((fract(vec2(q.x*46.0,y*34.0))-vec2(0.5))*vec2(1.46,0.87));
                sky = vec3(1.97,0.79,0.24)*(0.46+stone)*(1.0-0.81*side);
                sky *= 0.136+0.864*smoothstep(0.16,0.22,windows);
            }
            if (abs(q.x) < 0.087 && y > 0.057 && q.y < roof+0.013) {
                sky = vec3(0.31,0.051,0.013)*(0.43+0.51*stone+0.36*cos(1840.0*q.x));
            }
            if (abs(q.x+0.024) < 0.0039 && q.y > 0.062 && q.y < 0.085) { sky = vec3(0.39,0.12,0.023); }
        }
    }
    for (int i = 0; i < 12; i++) {
        float k = float(i);
        float a = hashCell(vec2(k,61.0));
        float x = 0.106+0.024*k+0.00191*k*k+0.034*a;
        if (i > 8) { x += 0.199; }
        float h = 0.047+0.102*x+0.061*a;
        vec2 tree = (uv-vec2(x,groundLine(x)-0.007))/h;
        if (abs(tree.x) > 0.17 || tree.y < -0.051 || tree.y > 1.16) { continue; }
        float leaf = fbm(tree*vec2(39.0,31.0));
        float r = length(vec2(8.7*tree.x+0.18*(tree.y-0.61),2.21*(tree.y-0.58)));
        if (abs(tree.x) < 0.017 && tree.y < 0.32) { sky = vec3(0.037,0.019,0.004); }
        if (r+0.31*tree.y < 0.91+0.61*leaf) {
            sky = vec3(0.029,0.031,0.003)*(0.31+leaf)+vec3(0.33,0.21,0.011)*sq(leaf)*sat(-9.0*tree.x);
        }
    }
    // Olive crowns break up the exposed break in slope.
    if (below > -0.071 && below < 0.14) {
        float grove = uv.x*13.71;
        float a = hashCell(vec2(floor(grove),6.1));
        float h = 0.016+0.014*a;
        float x = (floor(grove)+0.5)/13.71;
        vec2 q = vec2(uv.x-x,uv.y-groundLine(x)+0.041*(1.0-a))/h;
        float foliage = fbm(q*5.1);
        float d = length(q*vec2(0.93,1.26));
        if (a > 0.17 && abs(q.x) < 0.071 && q.y < -0.29 && q.y > -1.17) { sky *= 0.47; }
        if (d < 0.66+0.69*foliage && a > 0.17) {
            sky = vec3(0.12,0.15,0.041)*(0.21+foliage)*sat(0.46+q.y-q.x);
            sky += vec3(0.31,0.21,0.091)*sq(foliage)*sat(-q.x+0.63);
        }
    }
    return sky;
}

// Perspective into the wheel ruts. Advect the near plants by a full field length.
vec4 track(vec3 eye, vec3 ray, float t) {
    float d = min(87.0,eye.y/max(-ray.y,0.001));
    vec3 pos = eye+ray*d;
    vec3 color = vec3(0.0);
    if (d > 3.9) { color = valley(eye,ray,t); }
    float depth = 149.0;
    if (ray.y < -0.003) {
        float theta = pos.z*0.62831853+t;
        float cut = pos.x-0.18*sin(theta)-0.013*pos.z;
        vec2 soil = vec2(8.0*pos.x+2.7*sin(theta),6.1*cos(theta)+1.7*pos.x);
        float pebble = fbm(soil*7.6+vec2(1.7*noise2(soil*14.0)));
        float gravel = noise2(vec2(57.1*pos.x,28.11*sin(theta*3.0)));
        float moss = fbm(soil*0.77);
        vec3 path = vec3(0.143,0.067,0.017)*(0.19+1.61*sq(pebble)+0.61*sq(gravel));
        float clover = smoothstep(0.191,0.46,abs(cut)+0.24*pebble+0.19*moss);
        path = mix(path,vec3(0.071,0.081,0.009)*(0.22+pebble),clover);
        color = mix(path,color,smoothstep(3.9,10.1,d));
        depth = d;
    }
    return vec4(color,depth);
}

// Solve the ray against a cupped corolla in its own moving frame.
// Evaluate both roots so a near notch can reveal the opposite petal.
vec4 poppy(vec3 eye, vec3 ray, vec4 tip, vec4 pose, vec4 back, float t) {
    vec3 axis = pose.xyz;
    vec3 right = normalize(cross(axis,vec3(0.0,0.0,1.0)));
    vec3 up = cross(axis,right);
    vec3 v = eye-tip.xyz;
    vec3 o = vec3(dot(v,right),dot(v,up),dot(v,axis))/tip.w;
    vec3 d = vec3(dot(ray,right),dot(ray,up),dot(ray,axis));
    float cup = 0.72-0.41*bloom+0.11*sin(3.0*t+pose.w*7.1);
    float aa = max(0.000001,cup*dot(d.xy,d.xy));
    float ab = cup*dot(o.xy,d.xy)-0.5*d.z;
    float ac = cup*dot(o.xy,o.xy)-o.z;
    float det = ab*ab-aa*ac;
    vec4 hit = back;
    if (det > 0.0) {
        for (int j = 0; j < 2; j++) {
            float root = (-ab+(1.0-2.0*float(j))*sqrt(det))/aa;
            if (root <= 0.01 || tip.w*root > hit.a) { continue; }
            vec3 p = o+d*root;
            // Tilt neighbouring petals and slide along the ray to the folded surface.
            float len = length(p.xy);
            if (len > 1.18) { continue; }
            vec2 uv = p.xy/max(0.001,len);
            float fluteZ = 0.057*sin(7.1*uv.x+5.71*uv.y+t)+0.041*cos(11.0*uv.y+pose.w*14.1);
            float jacobian = d.z-2.0*cup*dot(d.xy,p.xy);
            if (abs(jacobian) > 0.081) {
                root += clamp(fluteZ*len*len/jacobian,-0.083,0.083);
                if (root <= 0.01 || root*tip.w >= hit.a) { continue; }
                p = o+d*root;
            }
            float r = length(p.xy);
            if (r > 1.13) { continue; }
            vec2 radial = turn(p.xy/max(0.0001,r),pose.w*5.9+wind*0.11*sin(3.0*t+11.0*pose.w));
            float lobe = sq(2.0*radial.x*radial.y);
            float flute = noise2(radial*17.0+vec2(2.81*r));
            float flutter = 0.049*sin(11.1*radial.x+6.4*radial.y+2.0*t);
            float lip = 0.876+0.09*sqrt(sat(lobe))+0.061*flute+flutter-0.113*pow(sat(1.0-lobe),16.0);
            if (r > lip) { continue; }
            float crease = fbm(p.xy*5.9+radial*4.2);
            vec2 silkUV = radial+vec2(0.064*crease,0.036*flute);
            float tissue = fbm(silkUV*29.0+p.xy*2.71);
            float wrinkle = noise2(silkUV*84.1+vec2(4.21*crease));
            float strand = noise2(silkUV*131.1+vec2(3.81*tissue+r*7.0));
            float groove = 1.0-smoothstep(0.003,0.036,lobe);
            vec3 tangent = right*radial.y-up*radial.x;
            vec3 normal = normalize(axis-2.0*cup*(right*p.x+up*p.y)+tangent*(0.91*(flute-0.5)+1.87*(crease-0.5)+0.61*(tissue-0.5)));
            float trans = sat(-dot(normal,sun()));
            float fold = (0.14+0.91*sq(trans)+0.43*sat(normal.y))*(0.41+1.27*crease);
            fold *= 0.54+0.64*lobe;
            float speck = sq(sat(1.0-abs(dot(ray,normal))));
            float edge = exp(-61.0*(lip-r));
            vec3 silk = mix(vec3(0.17,0.001,0.004),vec3(4.91,0.137,0.015),sq(r)*0.83+0.28*tissue);
            silk *= (0.06+1.69*sq(tissue)+0.81*sq(strand)+0.34*wrinkle)*fold*(1.0-0.63*groove);
            silk += vec3(1.27,0.13,0.037)*(0.26*speck+edge*0.91+0.13*pow(wrinkle,4.0))*trans;
            silk *= 0.22+0.78*smoothstep(0.11,0.31,r+0.057*flute);
            hit = vec4(silk,root*tip.w);
        }
    }
    // Fluted capsule with a crown of anthers.
    vec3 seed = o-vec3(0.0,0.0,0.139);
    float mid = -dot(seed,d);
    vec3 projected = seed+mid*d;
    float r2 = dot(projected,projected);
    if (mid > 0.0 && mid*tip.w < hit.a && r2 < 0.081) {
        float rho = sqrt(r2);
        vec2 dir = projected.xy/max(length(projected.xy),0.0001);
        float pods = noise2(dir*31.0);
        float spikes = noise2(dir*79.0+vec2(rho*6.1));
        float rim = 0.161+0.087*pods;
        if (rho < 0.127) {
            float cap = sqrt(0.016129-r2);
            vec3 normal = (projected-d*cap)/0.127;
            float flutes = 2.0*dir.x*dir.y;
            float ribs = sq(1.0-2.0*sq(flutes));
            vec3 velvet = vec3(0.54,0.29,0.069)*(0.21+0.51*pods+0.36*ribs)*(0.31+0.81*sat(normal.y-normal.x));
            velvet += vec3(1.1,0.54,0.21)*pow(sat(-normal.x),6.0)*ribs;
            hit = vec4(velvet,(mid-cap)*tip.w);
        } else if (rho < rim && spikes > 0.29) {
            float dust = smoothstep(rim-0.041,rim,rho)*sq(spikes);
            hit = vec4(vec3(0.019,0.006,0.004)+vec3(2.61,1.24,0.16)*dust,mid*tip.w);
        }
    }
    return hit;
}

vec4 stalk(vec3 eye, vec3 ray, vec3 a, vec3 b, vec4 behind, float width, float headZ) {
    vec3 seg = b-a;
    vec3 perp = seg-ray*dot(seg,ray);
    vec3 p = a-eye;
    float u = sat(-dot(perp,p)/max(0.000001,dot(perp,perp)));
    vec3 pos = p+seg*u;
    float dist = dot(pos,ray);
    vec3 separation = ray*dist-pos;
    float r = length(separation);
    float pixel = max(0.0001,dist/resolution.y);
    if (r > width+pixel || dist >= behind.a || dist < 0.12) { return behind; }
    float light = dot(separation,sun())/width;
    vec3 hue = mix(vec3(0.011,0.024,0.001),vec3(0.53,0.46,0.046),sq(sat(0.61+light)));
    float cover = 1.0-smoothstep(width-pixel,width+pixel,r);
    cover *= smoothstep(0.12,0.33,dist)*(1.0-smoothstep(7.4,9.41,headZ));
    return vec4(mix(behind.rgb,hue,cover),mix(behind.a,dist,step(0.5,cover)));
}

vec4 grasses(vec3 eye, vec3 ray, vec4 back, float t) {
    vec4 sf = back;
    float start = 10.0*fract(time);
    float invZ = 1.0/ray.z;
    float shift = floor(start*3.0);
    for (int i = 0; i < 30; i++) {
        float k = 28.0-float(i);
        float z = (k+shift)/3.0-start;
        float dist = (z-eye.z)*invZ;
        if (dist < 0.13 || dist > sf.a) { continue; }
        vec2 p = eye.xy+ray.xy*dist;
        if (p.y < -0.081 || p.y > 1.27+0.041*p.x) { continue; }
        float id = floor(30.0*fract((k+shift)/30.0)+0.17);
        float x = p.x-0.18*sin((k+shift)*0.20943951)-0.013*z;
        if (abs(x) < 0.16) { continue; }
        float verge = smoothstep(0.17,0.64,abs(x));
        float h = p.y-0.047*max(p.x,0.0);
        float gust = wind*sin(2.0*t+0.56*id+x*1.14);
        float tend = sin(id*6.13+2.66*x);
        float w = 0.26*gust+0.19*tend+0.09*sin(id*4.1);
        // This slice passes through an integral row of the noise lattice.
        float u0 = 9.1*x;
        float fracX = fract(u0);
        float strawNoise = mix(hashCell(vec2(floor(u0),id)),hashCell(vec2(floor(u0)+1.0,id)),fracX*fracX*(3.0-2.0*fracX));
        h += 0.23*strawNoise-0.079;
        float bend = x-h*h*w-0.24*h*sin(id*1.47);
        float u = bend*33.0+id*7.11;
        float herb = h-0.11*sin(1.41*x+id);
        float shoots = abs(fract(8.71*bend+id*9.11+herb*herb*tend*2.49)-0.5);
        float frond = (1.0-smoothstep(0.006,0.021,shoots))*(1.0-smoothstep(0.13,0.63,herb));
        float cover = frond*(1.0-smoothstep(7.0,9.09,z))*smoothstep(0.16,0.41,abs(x))*smoothstep(0.23,0.74,dist);
        if (cover > 0.5) { sf.a = min(sf.a,dist); }
        sf = vec4(mix(sf.rgb,vec3(0.081,0.13,0.014)*(0.36+strawNoise+herb+0.46*tend),cover),sf.a);
        vec2 cell = vec2(floor(u),id);
        float a = hashCell(cell);
        float b = hashCell(cell+vec2(11.0,61.0));
        float height = (0.16+0.46*a+0.54*b)*verge;
        if (h > height || height < 0.01) { continue; }
        float y = h/height;
        float dx = (fract(u)-0.5)+(0.5-b)*0.47*y;
        float grain = fract(y*11.31+a);
        float radius = (0.071+0.181*b)*(1.0-y*0.96);
        float wheat = smoothstep(0.79,0.89,y)*step(0.71,a);
        radius += wheat*((0.119+0.055*sin(26.41*grain))*sqrt(sat(5.9*(1.0-y))));
        float foot = min(0.41,19.1*dist/resolution.y);
        float coverage = 1.0-smoothstep(radius-foot,radius+foot,abs(dx));
        float lit = sat(0.41+0.47*gust+0.27*a-0.84*dx);
        vec3 straw = mix(vec3(0.029,0.046,0.004),vec3(1.21,0.54,0.046),sat(0.66*lit+0.26*b));
        straw *= (0.16+1.01*sat(y))*(0.091+0.69*sq(a)+0.39*strawNoise);
        straw += vec3(1.61,0.83,0.24)*wheat*grain*lit;
        float fade = smoothstep(-0.057,0.16,h)*smoothstep(0.14,0.46,dist)*(1.0-smoothstep(7.0,9.09,z));
        sf = vec4(mix(sf.rgb,straw,fade*coverage),sf.a);
        if (fade*coverage > 0.5) { sf.a = min(sf.a,dist); }
    }
    return sf;
}
vec4 draw(vec2 uv) {
    float t = fract(time)*6.28318531;
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 pixel = track(eye,ray,t);
    if (ray.y < 0.61) {
        for (int i = 0; i < 36; i++) {
            vec4 head = texelFetch(plantsTex,ivec2(0,i),0);
            float d = (head.z-eye.z)/ray.z;
            if (d < -0.34 || d-0.84 > pixel.a) { continue; }
            float x = eye.x+ray.x*d;
            float y = eye.y+ray.y*d;
            float reach = 1.61*head.w;
            if (y > head.y+max(0.04+0.15*abs(ray.y/ray.z),reach*length(vec2(1.0,ray.y/ray.z)))) { continue; }
            if (abs(x-head.x) > 0.36+head.w*1.66) { continue; }

            if (abs(x-head.x) < 0.291+0.15*abs(ray.x/ray.z) && y < head.y+0.041+0.15*abs(ray.y/ray.z)) {
                vec3 joint = texelFetch(plantsTex,ivec2(2,i),0).xyz;
                vec3 base = texelFetch(plantsTex,ivec2(3,i),0).xyz;
                pixel = stalk(eye,ray,base,joint,pixel,0.0091,head.z);
                pixel = stalk(eye,ray,joint,head.xyz,pixel,0.0071,head.z);
            }
            vec4 prev = pixel;
            vec3 offset = head.xyz-eye;
            float closest = length(offset-ray*dot(offset,ray));
            if (closest < 1.61*head.w) {
                pixel = poppy(eye,ray,head,texelFetch(plantsTex,ivec2(1,i),0),pixel,t);
            }
            if (pixel.a < prev.a) {
                float fade = smoothstep(0.08,0.33,pixel.a)*(1.0-smoothstep(7.4,9.41,head.z));
                // A barely visible petal must not occlude the next plant.
                pixel = vec4(mix(prev.rgb,pixel.rgb,fade),mix(prev.a,pixel.a,step(0.5,fade)));
            }
        }
        pixel = grasses(eye,ray,pixel,t);
    }
    float flare = length(ray-sun());
    float rays = fbm(vec2(ray.x*6.81,ray.y*5.1)+vec2(0.26*sin(t),0.17*cos(t)));
    float haze = (0.051+0.43*smoothstep(0.3,3.41,pixel.a))*exp(-4.82*flare);
    vec3 light = vec3(2.81,1.21,0.21)*(0.081+1.01*rays*rays)*haze;
    return vec4(pixel.rgb+light,pixel.a);
}

void main() { fragColor = draw(v_texCoord); }
