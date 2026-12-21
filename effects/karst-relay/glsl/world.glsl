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
uniform float sag;
uniform float sunrise;
uniform float overgrowth;
uniform float haze;
uniform float enamel;
uniform float swing;
uniform highp sampler2D karstTex;
uniform highp sampler2D groveTex;
uniform highp sampler2D maskTex;
uniform highp sampler2D ridgeTex;
uniform highp sampler2D contactTex;
uniform highp sampler2D cloudTex;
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
float wrap(float v, float per) { return per*fract(v/per+0.5)-0.5*per; }
float bell(float v) { return exp(-v*v); }
float taper(float y) { return 0.0171*(y+13.0); }
float bedJoint(float layer) {
    return max(0.0,0.107-0.671*abs(fract(layer)-0.5));
}
float bedding(vec3 p) { return 0.431*p.y+0.079*p.x; }
float cycle() { return 6.28318530718*fract(time); }
float lineHeight(float z) {
    float x = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*sag);
}
vec3 camera() {
    float z = 48.0*fract(travel);
    float t = cycle();
    return vec3(-2.137+0.111*sin(3.0*t)+0.191*(approach-0.5),lineHeight(z)-3.041+(altitude-0.5)*1.1,z);
}
vec3 viewRay(vec2 uv) {
    float t = cycle();
    float tall = 1.0-smoothstep(0.69,1.59,resolution.x/resolution.y);
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,1.157*resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    vec2 yz = turn(vec2(p.y,1.073-0.307*tall),0.103+0.031*sin(2.0*t+0.171)+0.031*tall);
    vec2 xz = turn(vec2(p.x,yz.y),-0.057-0.121*(approach-0.5)-0.071*tall);
    return normalize(vec3(xz.x,yz.x,xz.y));
}
vec3 sun() { return normalize(vec3(-0.311,0.049+0.043*sunrise,1.0)); }
vec4 field(vec2 p) {
    vec2 q = vec2(clamp(p.x*10.66666667+511.5,0.0,1022.99),p.y*10.66666667-0.5);
    vec2 f = fract(q);
    int k = int(q.x);
    int m = int(floor(q.y)) & 511;
    int n = (m+1) & 511;
    vec4 a = mix(texelFetch(karstTex,ivec2(k,m),0),texelFetch(karstTex,ivec2(k+1,m),0),f.x);
    vec4 b = mix(texelFetch(karstTex,ivec2(k,n),0),texelFetch(karstTex,ivec2(k+1,n),0),f.x);
    return mix(a,b,f.y);
}
float rock(vec3 p) {
    vec2 h = field(p.xz).xy;
    return max(h.x+taper(p.y)+bedJoint(bedding(p)),p.y-h.y);
}
vec3 limestone(vec3 p, vec3 ray, float depth, vec3 n) {
    vec4 m = field(p.xz);
    vec2 q = vec2(p.x + abs(wrap(p.z, 48.0)) * 0.771, p.y);
    // Crisp vertical Zhangjiajie sandstone fluting & strata fractures.
    float flute = fbm(q * vec2(7.8, 0.42));
    float strata = 0.5 + 0.5 * sin(p.y * 2.8 + 4.2 * flute);
    float grain = fbm(q * 9.5);
    float foliage = smoothstep(0.39, 0.67, m.w * 0.31 + 0.31 * grain + 0.41 * n.y + 0.17 * flute + 0.27 * overgrowth - 0.13);
    float shelf = smoothstep(0.117,0.57,n.y);
    float drape = smoothstep(0.41,0.73,m.w+0.31*(grain-0.51)+0.43*(flute-0.57));
    float velour = smoothstep(0.53,0.81,grain+0.19*(strata-0.5));
    float cap = smoothstep(-1.13,0.0,p.y-m.y);
    foliage *= sat(0.051+0.73*shelf+0.791*drape*velour+0.817*cap);
    float fissure = smoothstep(0.24, 0.58, m.z * 0.28 + flute * 0.48 + grain * 0.24);
    vec3 rockDark = vec3(0.036, 0.028, 0.022);
    vec3 rockOchre = vec3(0.84, 0.62, 0.42) * (0.76 + 0.24 * strata);
    vec3 base = mix(rockDark, rockOchre, fissure);
    vec3 lushPine = mix(vec3(0.012, 0.044, 0.024), vec3(0.145, 0.365, 0.042), smoothstep(0.24, 0.72, grain));
    base = mix(base, lushPine, foliage);
    float lit = sat(dot(n, sun()));
    float occl = sat(1.791 * rock(p + sun() * 0.911));
    float rim = sq(1.0 - sat(dot(-ray, n)));
    vec3 ambient = vec3(0.131, 0.219, 0.239) * (0.107 + 0.33 * n.y + 0.59 * grain);
    vec3 direct = vec3(4.25, 1.85, 0.52) * (lit + 0.14 * foliage + 0.15 * rim) * occl;
    vec3 col = (direct + ambient) * base * (0.109 + 1.31 * grain);
    float moss = smoothstep(0.28, 0.68, grain + 0.28 * flute - 0.12);
    float breakup = noise2(q * 29.0);
    vec3 leafRim = vec3(0.22, 0.34, 0.035) * sq(moss) * sq(breakup) * foliage;
    float glint = pow(sat(dot(reflect(ray, n), sun())), 36.0);
    col += (leafRim + glint * vec3(1.15, 0.74, 0.24)) * (1.0 - smoothstep(18.0, 42.0, depth));
    float seam = abs(flute-0.39+0.037*(grain-0.5));
    float charBand = 1.0-0.73*bell(seam*41.0);
    vec2 mark = vec2(abs(wrap(p.z,48.0)),p.y);
    float quarry = noise2(mark*vec2(17.3,1.31));
    float sunStreaks = smoothstep(0.391,0.77,quarry+0.43*m.z);
    vec3 warmth = vec3(1.31,0.79,0.37)*(0.21+0.41*grain);
    col *= 0.57+0.81*quarry;
    col += warmth*(1.0-foliage)*sq(sat(-n.x+0.31*n.y))*sunStreaks*occl*sunrise;
    col *= 1.0-0.41*smoothstep(0.031,0.107,bedJoint(bedding(p)));
    float east = smoothstep(0.07,0.83,-n.x+0.61*n.z+0.39*n.y);
    float scar = bell((p.y+16.1)*0.131)*(0.37+0.931*bell(p.x*0.179));
    col += vec3(2.39,1.337,0.631)*scar*sat(east+0.137)*sq(fissure)*sunStreaks*(1.0-foliage)*sunrise;
    float face = sat(0.23-0.67*n.x+0.37*n.z+0.29*n.y);
    float chalk = sq(sat(0.31*grain+0.63*flute+0.39*quarry));
    vec3 light = vec3(0.83,0.471,0.219)*face*chalk;
    float gouge = smoothstep(0.311,0.581,0.47*grain+0.53*flute);
    col += light*(0.17+0.79*sq(gouge))*(1.0-foliage);
    col *= 0.531+0.61*gouge;
    float dew = sat(-n.z+0.31*n.y)*gouge*bell((p.x+9.17)*0.311)*bell((p.y+5.0)*0.211);
    col += vec3(0.391,0.233,0.117)*dew*sq(chalk)*(1.0-foliage);
    return col*mix(charBand,1.0,0.677*foliage);
}
vec3 vista(vec3 ray) {
    float t = cycle();
    vec2 q = ray.xy / max(ray.z, 0.29);
    float d = length(ray - sun());
    vec3 disk = vec3(28.0, 17.5, 6.2) * (1.0 - smoothstep(0.007, 0.011, d));
    vec3 fire = vec3(1.691, 0.481, 0.211);
    vec2 st = vec2(q.x, 2.937*q.y+0.11*q.x) + 0.032 * vec2(sin(t), cos(t));
    st += 0.041*vec2(fbm(st*6.31),fbm(st*13.31+vec2(19.71)));
    float f = fbm(st * 4.4);
    float g = fbm(st * 16.8 + vec2(7.0));
    float clouds = f * 0.68 + g * 0.32;
    // Deep slate-cerulean twilight sky grading into molten gold-apricot sunrise.
    vec3 c = mix(vec3(1.07, 0.311, 0.101), vec3(0.14, 0.23, 0.32), smoothstep(0.015, 0.65, d));
    c += fire * bell(7.8 * d) + fire * 0.48 * bell(q.y * 5.6);
    // Dramatic golden-underside cumulus clouds over slate cloud bellies.
    vec3 cloudDark = vec3(0.11, 0.12, 0.16);
    vec3 cloudAmber = vec3(1.48, 0.78, 0.42);
    vec3 cloudCol = mix(cloudDark, cloudAmber, sat(1.65 - 2.15 * clouds) * (0.117 + 0.67 * bell(d * 2.1)));
    float opacity = smoothstep(0.26, 0.54, clouds) * smoothstep(0.031, 0.201, q.y);
    c = mix(c, cloudCol, opacity) + fire * 1.25 * bell((clouds - 0.39) * 10.0) * opacity * bell(d * 2.8);
    float solar = smoothstep(0.017,0.197,q.y);
    float relief = fbm(st*44.1+vec2(11.0,7.0));
    float curl = 0.53*clouds+0.29*g+0.18*relief;
    float pit = smoothstep(0.39,0.71,curl);
    float rim = bell((curl-0.431)*23.73);
    float forwardGlow = 0.091+0.91*bell(d*2.73);
    vec3 wisps = vec3(1.611,0.491,0.117)*rim*forwardGlow*(0.27+0.961*relief);
    c = mix(c,c*vec3(0.43,0.47,0.57),pit*solar)+wisps*solar;
    c *= 0.51+0.49*bell(d*4.13);
    c = mix(c,c*vec3(0.43,0.691,0.91)+vec3(0.041,0.077,0.107),smoothstep(0.019,0.57,q.x));
    c += disk+vec3(0.031,0.041,0.057);
    c *= vec3(1.0,0.93,0.87);
    // Field channels carry ridge height, sun-facing ridges, gullies and mist.
    for (int i = 0; i < 6; i++) {
        float id = float(i);
        float u = clamp(q.x*291.0+1023.5,0.0,2046.99);
        vec4 a = texelFetch(ridgeTex,ivec2(int(u),i),0);
        vec4 b = texelFetch(ridgeTex,ivec2(int(u)+1,i),0);
        vec4 m = mix(a,b,fract(u));
        float coast = m.x-q.y;
        float dusk = smoothstep(-0.31,0.411,q.x);
        float taperOff = smoothstep(-0.0017,0.0047,coast);
        float tops = sq(sat(1.0-8.3*coast));
        float pitLight = sat(0.53+53.0*(b.x-a.x));
        vec3 base = mix(vec3(0.123,0.117,0.139),vec3(0.021,0.061,0.061),id*0.2);
        float shore = 0.097+0.891*bell(d*3.41);
        vec3 glow = vec3(0.897,0.349,0.11)*shore;
        float slope = noise2(vec2((q.x-0.3*q.y)*79.31,id+q.y*21.71));
        vec3 patina = base*(0.39+0.49*m.z+0.53*slope);
        patina += glow*tops*(0.13+0.19*pitLight)*m.y;
        float mist = sat((1.0-tops)*(0.51+0.471*m.w)+0.139*relief+0.021*(5.0-id));
        vec3 valley = vec3(0.131,0.207,0.23)+glow*0.31;
        patina += vec3(0.019,0.067,0.087)*dusk;
        c = mix(c,mix(patina,valley,mist)+glow*(0.43-0.069*id),taperOff);
    }
    return c;
}
vec4 columnAt(vec2 st) {
    vec2 p = vec2(384.0+clamp(st.x,-47.99,47.99)*8.0,384.0*fract(st.y/48.0));
    ivec2 i = ivec2(p);
    vec2 f = fract(p);
    vec4 a = mix(texelFetch(cloudTex,i,0),texelFetch(cloudTex,i+ivec2(1,0),0),f.x);
    vec4 b = mix(texelFetch(cloudTex,i+ivec2(0,1),0),texelFetch(cloudTex,i+ivec2(1),0),f.x);
    return mix(a,b,f.y);
}
// Integrate along the part of the view ray between the cloud deck's
// upper and lower limits. Stop at the first pine or stone in front of it.
vec3 air(vec3 eye,vec3 ray,vec3 c,float depth) {
    float lim = min(depth,87.0);
    float d = length(ray-sun());
    vec3 tint = vec3(1.93,0.791,0.219)*(0.37+sunrise);
    float phase = bell(d*3.41);
    float slope = (ray.x+0.311*ray.z)/max(0.031,sun().y-ray.y);
    float u = slope*8.21+0.113*sin(cycle());
    float shafts = noise2(vec2(u,17.0))*0.61+noise2(vec2(2.73*u,11.0))*0.39;
    float fan = smoothstep(0.017,0.23,sun().y-ray.y)*(1.0-smoothstep(0.431,1.41,abs(slope)));
    float flares = smoothstep(0.371,0.731,shafts)*fan;
    float entry = (eye.y+7.0)/max(-ray.y,0.0001);
    float last = min(lim,(eye.y+28.31)/max(-ray.y,0.0001));
    vec3 sum = vec3(0.0);
    float through = 1.0;
    if (entry<last) {
        float stepD = (last-entry)/20.0;
        for (int j = 0; j<20; j++) {
            float dist = entry+(float(j)+0.51)*stepD;
            vec3 p = eye+dist*ray;
            vec2 curl = vec2(sin(1.37*p.y+0.52359878*p.z),cos(1.631*p.y-0.57*p.x));
            vec4 cloud = columnAt(p.xz+0.711*curl);
            float h = p.y-cloud.x;
            float low = 1.0-smoothstep(-7.0,-1.1,h);
            float plume = bell(h*0.731);
            float mist = bell((h-3.61)*1.13)*sq(cloud.y);
            float density = (0.293*plume*cloud.y+0.067*mist+0.0171*low)*smoothstep(-28.31,-26.7,p.y);
            float absorbed = 1.0-exp(-density*stepD*haze);
            float layers = smoothstep(-1.91,3.37,p.y-cloud.w);
            float daylight = sat(cloud.z*(0.69+0.231*h));
            vec3 silver = mix(vec3(0.034,0.089,0.108),vec3(0.637,0.719,0.691),daylight);
            vec3 inscatter = silver+tint*(0.21*layers+0.29*cloud.z)*phase;
            sum += through*absorbed*inscatter;
            through *= 1.0-absorbed;
        }
    }
    float summitHaze = smoothstep(21.0,71.0,depth)*(1.0-smoothstep(64.0,87.0,depth));
    vec3 high = mix(vec3(0.111,0.19,0.231),vec3(0.551,0.271,0.153),phase);
    vec3 shaded = mix(c,high,0.67*summitHaze*haze);
    float hazeLight = 1.0-exp(-lim*0.033);
    vec3 streak = tint*(0.037*phase+0.127*flares*smoothstep(12.0,53.0,lim)+0.273*bell(17.31*d))*hazeLight*haze;
    return shaded*through+sum+streak*(0.51+0.49*through);
}
float limb(vec3 p, vec3 ray, vec3 axis) {
    vec3 b = axis-ray*dot(axis,ray);
    return sat(dot(b,p)/max(0.000001,dot(b,b)));
}
vec4 groveShade(vec3 eye, vec3 ray, vec4 bg) {
    if (ray.z <= 0.0) { return bg; }
    vec2 qdir = ray.xy/(abs(ray.xy)+vec2(ray.z));
    ivec2 tile = clamp(ivec2(floor((qdir+vec2(1.0))*vec2(32.0,24.0))),ivec2(0),ivec2(63,47));
    vec4 result = bg;
    float layerDepth = bg.a;
    for (int k = 0; k < 4; k++) {
        vec4 bits = texelFetch(maskTex,tile+ivec2(k*64,0),0);
        for (int ch = 0; ch < 4; ch++) {
            uint data = uint(bits[ch]);
            if (data==0u) { continue; }
            for (int j = 0; j < 24; j++) {
                if (data == 0u) { break; }
                int tree = int(floatBitsToUint(float(data & (~data + 1u))) >> 23u)-127;
                data = data & (data-1u);
                int index = k*96+ch*24+tree;
                vec4 a = texelFetch(groveTex,ivec2(index%192,index/192),0);
                vec3 p = (vec3(eye.xy,0.0)-a.xyz)/a.w;
                vec3 center = vec3(0.0,0.57,0.0)-p;
                float d = dot(center,ray);
                if (d<0.0 || length(center-ray*d)>1.23 || (d-1.23)*a.w > result.a) { continue; }
                float id = float(index%192);
                float lean = 0.213*sin(id*53.11);
                if (id >= 180.0) { lean = 0.521+0.131*sin(3.11*id); }
                vec3 axis = vec3(lean,0.997,0.0);
                bool rimPine = id>=162.0 && id<180.0;
                if (rimPine) {
                    float bearing = 0.34906585*(id-162.0)+0.071;
                    axis = vec3(0.361*sin(bearing),0.86,0.361*cos(bearing));
                }
                float s = limb(p,ray,axis);
                float nearest = result.a/a.w;
                vec3 col = vec3(0.011,0.013,0.007);
                vec3 v = p-axis*s;
                float t = -dot(v,ray);
                if (length(v+t*ray)<0.031-0.023*s) { nearest = min(nearest,t); }
                for (int i = 0; i < 6; i++) {
                    float b = float(i);
                    float z = id*17.71+b*2.39;
                    float h = 0.39+0.107*b;
                    vec3 delta = vec3(sin(z),0.27+0.171*cos(17.0*z),cos(z))*(0.341-0.041*b);
                    if (rimPine && i<3) {
                        h = 0.117*b;
                        delta = vec3(axis.x*0.87,-0.207+0.107*b,axis.z*0.87)+0.127*delta;
                    }
                    vec3 off = p-axis*h;
                    float u = limb(off,ray,delta);
                    vec3 stem = off-u*delta;
                    float along = -dot(ray,stem);
                    if (along < nearest && length(stem+ray*along) < 0.017-0.01*u) {
                        nearest = along;
                        col = vec3(0.019,0.017,0.013);
                    }
                    vec3 scale = vec3(1.0,1.911+0.361*sin(7.13*z),1.0);
                    if (rimPine && i<3) { scale = vec3(1.0,1.31,1.0); }
                    vec3 oc = (off-delta)*scale;
                    vec3 dir = ray*scale;
                    float mid = -dot(oc,dir)/dot(dir,dir);
                    float span = 0.297-0.021*b;
                    vec3 hit = oc+dir*mid;
                    float r = length(hit)/span;
                    if (r > 1.24 || mid > nearest+1.26*span) { continue; }
                    vec2 q = vec2(hit.x+hit.z*0.31,hit.y)/span+vec2(z,b);
                    float leaf = noise2(q*7.3);
                    float twig = noise2(q*21.17);
                    float pine = noise2(q*51.31);
                    float wd = 0.427+0.523*leaf+0.189*twig+0.097*pine;
                    if (r > wd) { continue; }
                    float depth = mid-span*sqrt(max(0.0,wd*wd-r*r))/length(dir);
                    if (depth >= nearest) { continue; }
                    nearest = depth;
                    float light = sat(0.171+(hit.y-hit.x)*1.71+0.51*(twig-0.5)+0.43*(leaf-0.5)+0.57*(pine-0.5));
                    vec3 bark = vec3(0.004,0.021,0.019)+vec3(0.071,0.11,0.021)*light;
                    col = bark+vec3(0.631,0.541,0.091)*sq(light)*twig;
                }
                float depth = nearest*a.w;
                if (depth <= 0.0 || depth >= result.a-0.0001) { continue; }
                float amount = 1.0-smoothstep(61.0,71.0,depth);
                if (amount<=0.0) { continue; }
                result = vec4(mix(result.rgb,col,amount),depth);
                layerDepth = mix(layerDepth,depth,amount);
            }
        }
    }
    return vec4(result.rgb,layerDepth);
}
vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    ivec2 size = ivec2(textureSize(contactTex,0));
    vec4 hit = texelFetch(contactTex,min(ivec2(uv*vec2(size)),size-ivec2(1)),0);
    float dist = hit.w;
    vec3 fog = vec3(0.0);
    float fade = 1.0;
    vec3 col = vec3(0.0);
    if (dist < 90.0) {
        vec3 p = eye+ray*dist;
        fade = max(smoothstep(63.0,88.0,dist),smoothstep(41.0,47.0,abs(p.x)));
        col = limestone(p,ray,dist,hit.xyz);
    }
    if (fade>0.0) { fog = vista(ray); }
    col = mix(col,fog,fade);
    vec4 result = groveShade(eye,ray,vec4(col,dist));
    return vec4(air(eye,ray,result.rgb,result.a),result.a);
}

void main() { fragColor = draw(v_texCoord); }
