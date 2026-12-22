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
uniform float sunlight;
uniform float clouds;
uniform float wind;
uniform float lichen;
uniform float haze;
uniform highp sampler2D worldTex;
uniform highp sampler2D rowTex;
uniform highp sampler2D topsTex;
uniform highp sampler2D rootsTex;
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

float fbm4Clean(vec2 p) {
    float s = 0.0;
    float a = 0.50;
    vec2 q = p;
    for (int i = 0; i < 4; i++) {
        s += a * noise2(q);
        q = vec2(0.80 * q.x - 0.60 * q.y, 0.60 * q.x + 0.80 * q.y) * 2.03 + vec2(13.7, 9.3);
        a *= 0.50;
    }
    return s;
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

float hill(vec2 p) {
    float a = cp(p.y);
    float ridge = 0.261*cos(0.217*p.x+0.361*sin(a)-1.03);
    float swell = 0.121*sin(a+0.431*p.x)+0.091*cos(2.0*a-0.131*p.x);
    return ridge+swell-0.061+0.153*min(0.0,p.x*0.337+1.23)+0.137*bell((p.x-2.491)*0.49);
}

vec3 sun() { return normalize(vec3(-0.09,0.099,1.0)); }
vec3 camera() {
    float z = fract(travel)*24.0;
    float a = cp(z);
    float x = (drift-0.5)*0.441-0.091*sin(a)-0.411*(1.0-cos(a));
    return vec3(x,1.377+0.59*(altitude-0.5)+0.053*cos(2.0*wave())+hill(vec2(x,z)),z);
}
vec3 viewRay(vec2 uv) {
    float a = wave();
    float tall = 1.0-smoothstep(0.601,1.497,resolution.x/resolution.y);
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.17);
    film = turn(film,0.008*sin(2.0*a));
    float yaw = 0.261+0.191*tall+0.071*sin(a)+0.089*(drift-0.5);
    vec2 yz = turn(vec2(film.y,0.99-0.251*tall),0.007-0.009*cos(2.0*a)+0.033*tall);
    vec2 xz = turn(vec2(film.x,yz.y),-yaw);
    return normalize(vec3(xz.x,yz.x,xz.y));
}

// Invert the droop and wind shear at each root. Angle then indexes
// one tapered blade in a fan, with a separate length and plume.
// Convert transverse distance to pixel coverage before compositing.
vec4 draw(vec2 uv) {
    vec3 ro = camera();
    vec3 rd = viewRay(uv);
    vec4 back = texelFetch(worldTex,ivec2(uv*vec2(textureSize(worldTex,0))),0);
    float limit = back.a;
    float trans = 1.0;
    float depth = limit;
    vec3 color = vec3(0.0);
    float spread = 0.671/min(resolution.y,resolution.x*1.171);
    float sBoost = 0.58+0.62*sat(sunlight);
    float axis = length(rd-sun());
    float backLight = exp(-3.79*axis);
    if (rd.y< -0.011 && rd.z>0.001) {
        float inv = 1.0/rd.z;
        float reach = min(13.31*rd.z,limit*rd.z);
        int first = max(0,int(5.0*max(0.0,ro.y-1.371)*rd.z/(-rd.y))-1);
        for (int j = first; j<69; j++) {
            vec4 r = texelFetch(rowTex,ivec2(j,0),0);
            float z = r.x-ro.z;
            if (z<0.071) { continue; }
            if (z>reach || trans<0.021) { break; }
            float d = z*inv;
            vec2 p = ro.xy+d*rd.xy;
            if (p.y>1.371) { continue; }
            int cell = int(floor(p.x*2.0+32.0));
            vec2 extents = texelFetch(topsTex,ivec2(clamp(cell,0,63),int(r.y)),0).xy;
            if (p.y<extents.x || p.y>extents.y) { continue; }
            float blur = min(0.011,0.00031+d*spread);
            float reachFade = (1.0-smoothstep(8.13,13.31,d))*smoothstep(-0.021,0.041,limit-d);
            for (int k = -2; k<=1; k++) {
                int i = cell+k;
                if (i<0 || i>=64) { continue; }
                vec4 root = texelFetch(rootsTex,ivec2(i,int(r.y)),0);
                float y = p.y-root.x;
                float size = root.y;
                if (size<0.029 || y< -0.019 || y>size+0.019) { continue; }
                vec2 id = vec2(float(i),r.y);
                float seed = hashCell(id);
                float x = p.x-(float(i)-31.5)*0.5-0.359*(seed-0.5);
                if (x>size*1.177 || x< -0.83*size) { continue; }
                float h = y/size;
                float dx = x/size;
                float dy = h+sq(dx)*(0.447+0.161*seed);
                float sx = dx-0.937*root.w*dy*dy-0.071*dy*root.w;
                float radius = length(vec2(sx,dy));
                if (radius>1.031 || dy<0.001) { continue; }
                float angle = atan(sx,dy);
                float fan = angle+0.153*(seed-0.57)+0.077*sin(5.11*radius+9.71*seed)+0.019*r.z*wind*sq(radius);
                if (abs(fan)>1.221) { continue; }
                float bend = 0.81*sin(13.17*fan+4.31*radius+seed*17.11);
                float pack = (fan+1.17)*(43.37+11.91*seed)+bend;
                float span = size*max(0.057,radius)/(43.37+11.91*seed);
                float radial = 0.811+0.071*seed+0.11*sin(17.71*fan+5.711*seed);
                if (radius>radial*0.9841*(1.0-0.269*fan*fan)+0.0211) { continue; }
                // Project the footprint through the two shears. Keep the
                // average silhouette coverage when multiple hairs share a pixel.
                float sy = -(sx+dy*root.w*(1.874*dy+0.071))/max(0.017,radius);
                float gx = dy/max(0.017,radius)+sy*dx*(0.894+0.322*seed);
                float footprint = blur*max(0.79,length(vec2(gx,sy)));
                int start = 0;
                int stop = 0;
                if (footprint>0.131*span && radius>0.17) {
                    // Even the widest flowering tip cannot reach beyond
                    // this interval, including the blade's lateral bend.
                    float reachTip = footprint+0.0031;
                    float lane = fract(pack);
                    if ((lane+0.0589)*span<=reachTip) { start = -1; }
                    if ((1.0579-lane)*span<=reachTip) { stop = 1; }
                }
                for (int strand = start; strand<=stop; strand++) {
                    float idx = floor(pack)+float(strand);
                    float a = hashCell(vec2(idx,seed*11731.0));
                    float b = fract(119.731*a);
                    float len = radial*(0.593+0.391*a)*(1.0-0.269*fan*fan);
                    if (radius>len+0.021) { continue; }
                    float u = sat(radius/max(len,0.017));
                    float offset = (pack-idx-0.139-0.721*b+0.081*sin(5.731*u+7.17*a))*span;
                    float head = smoothstep(0.471,0.749,u)*smoothstep(0.607,0.927,a);
                    float fibers = 0.511+0.211*cos(73.71*u+offset*279.1+11.3*b)+0.037*cos(141.0*u);
                    float stalk = 0.00034+(0.00091+0.0013*b)*(1.0-u);
                    float width = stalk+head*(0.00121)*sqrt(sat(13.0*(1.0-u)));
                    float rBlade = max(abs(offset)-width,(radius-len)*size);
                    if (rBlade>footprint) { continue; }
                    float filterW = min(footprint,1.173*span+0.000211);
                    float cover = (1.0-smoothstep(-filterW,filterW,rBlade))*min(1.0,1.57*width/filterW);
                    cover *= reachFade*smoothstep(-0.011,0.017,y);
                    float gustLit = sat(0.517+0.39*root.w+0.271*r.w+0.841*(b-0.5)-0.21*fan);
                    float tip = smoothstep(0.411,0.839,u);
                    float glint = sq(1.0-abs(0.47-b));
                    float face = sat(0.51+0.197*offset/width);
                    float sh = root.z;
                    vec3 rootShadow = vec3(0.012,0.018,0.008);
                    vec3 oliveStalk = vec3(0.089,0.141,0.036)*(0.38+0.62*seed)*(0.46+0.54*sh);
                    vec3 warmStraw = vec3(0.189,0.157,0.049)*(0.38+0.62*gustLit)*(0.46+0.54*sh);
                    vec3 silverPlume = vec3(1.417,0.913,0.483)*sBoost*(0.19+0.81*sh);
                    vec3 base = mix(rootShadow,oliveStalk,smoothstep(0.0,0.3,u));
                    base = mix(base,warmStraw,smoothstep(0.261,0.671,u));
                    vec3 blade = mix(base,silverPlume,head*(0.171+0.431*glint));
                    blade *= (0.451+0.417*face+0.311*fibers)*(0.377+0.66*smoothstep(-0.031,0.691,h));
                    blade += vec3(1.371,0.871,0.317)*sh*(0.067+2.291*backLight)*sq(tip*gustLit)*(0.17+head);
                    blade *= (0.471+0.731*sq(a)+0.211*b)*(0.651+0.519*seed);
                    color += trans*cover*blade;
                    trans *= 1.0-cover;
                    if (trans<0.5) { depth = min(depth,d); }
                }
            }
        }
    }
    color += trans*back.rgb;
    vec3 delta = rd-sun();
    float angle = atan(delta.y,delta.x+0.00001);
    float star = pow(abs(cos(angle*6.0)),19.0)*exp(-21.73*axis);
    float air = 0.003+0.021*smoothstep(2.911,17.1,depth);
    color += vec3(2.913,1.411,0.417)*sBoost*(0.197*star+air*backLight);
    return vec4(color,depth);
}

void main() { fragColor = draw(v_texCoord); }
