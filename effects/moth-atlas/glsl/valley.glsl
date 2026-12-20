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
uniform float flight;
uniform float wingbeat;
uniform float silkTint;
uniform float lanterns;
uniform float mist;
uniform float ripples;
uniform float motes;
uniform float focus;
uniform highp sampler2D bedTex;
uniform highp sampler2D fieldTex;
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

float phase() { return 6.28318530718*fract(time); }
vec3 camera() {
    float a = phase();
    return vec3(0.179*(travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(altitude-0.5)+0.018*sin(a*3.0),0.413*(approach-0.5));
}
vec3 viewRay(vec2 uv) {
    float t = phase();
    vec2 p = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    vec2 yz = turn(vec2(p.y,1.011),-0.231+0.023*(altitude-0.5));
    vec2 xz = turn(vec2(p.x,yz.y),0.051*(travel-0.5)-0.017*sin(t));
    return normalize(vec3(xz.x,yz.x,xz.y));
}

float fourth(float a) { return sq(sq(a)); }
float repeatAt(float v) { return abs(fract(v+0.5)-0.5); }
vec4 orb(vec3 eye, vec3 rd, vec3 p, vec3 rad) {
    vec3 o = (eye-p)/rad;
    vec3 r = rd/rad;
    float a = dot(r,r);
    float b = -dot(o,r)/a;
    vec3 u = o+b*r;
    float disc = 1.0-dot(u,u);
    if (b < 0.0 || disc <= 0.0) { return vec4(0.0,0.0,0.0,120.0); }
    float h = sqrt(disc/a);
    return vec4(normalize((u-r*h)/rad),b-h);
}
vec3 nearest(vec3 eye, vec3 rd, vec3 root, vec3 tip) {
    vec3 axis = tip-root;
    vec3 side = axis-rd*dot(rd,axis);
    float u = sat(dot(eye-root,side)/max(0.00000001,dot(side,side)));
    vec3 t = mix(root,tip,u)-eye;
    float d = dot(t,rd);
    return vec3(length(t-d*rd),u,d);
}
float bank(vec2 p) {
    float x = abs(p.x+0.071*sin(2.11*p.y+0.029*p.x));
    float coast = x-0.627-0.087*sin(p.y*1.761)+0.074*cos(p.y*4.81);
    float h = 0.537*coast+0.163*max(0.0,x-1.311);
    float rocks = noise2(p*vec2(3.367,2.714))+0.43*noise2(p*11.91);
    return h+0.306*(rocks-0.697)+0.041*cos(5.81*x+2.311*p.y);
}

vec3 moonlight(vec3 rd, float t) {
    vec2 u = rd.xy/max(0.031,rd.z);
    vec2 q = u-vec2(0.231,0.704);
    float r = length(q);
    vec3 c = mix(vec3(0.014,0.094,0.139),vec3(0.089,0.51,0.63),exp(-4.11*r));
    float veil = fbm(u*vec2(4.27,7.61)+vec2(sin(t),cos(t))*0.17);
    c *= 0.61+0.76*veil;
    c += vec3(0.817,1.916,2.461)*(1.0-smoothstep(0.039,0.044,r))*(0.47+0.76*fbm(q*121.0));
    return c;
}

// Depth-ordered, tapered boughs growing toward the light.
vec4 canopy(vec3 eye, vec3 rd, float t) {
    vec3 color = moonlight(rd,t);
    vec2 plane = rd.xy/max(0.051,rd.z);
    float depth = 91.0;
    vec2 delta = plane-vec2(0.231,0.704);
    float angle = atan(delta.y,delta.x);
    float shaft = noise2(vec2(17.1*angle,2.73+0.271*sin(t)));
    float vapor = fbm(plane*vec2(7.13,9.76)+vec2(0.179*sin(t),0.131*cos(t)));
    float streak = exp(-2.07*length(delta))*smoothstep(-0.1,0.44,-delta.x-0.41*delta.y);
    for (int j = 0; j < 11; j++) {
        float k = float(j);
        float z = 2.771+1.41*k+0.091*k*k;
        float side = sign(eye.x+rd.x*z);
        float id = hashCell(vec2(k,11.0*side));
        float span = 1.986+0.19*k+0.79*id;
        float yaw = -0.081+0.171*sin(k*2.73);
        float top = 2.91+1.11*k;
        if (side > 0.0) { span += smoothstep(0.71,3.0,k)*0.619; }
        // Let the crowns on either side grow toward an opening in the canopy.
        if (side > 0.0) {
            float toLight = 0.231*z-yaw*(0.704*z+0.981);
            float gap = 0.754+0.077*z;
            if (span > toLight-0.411) { span = max(span,toLight+gap); }
            else { span = min(span,toLight-gap); }
        }
        vec3 root = vec3(side*span,-0.71,z);
        float crown = max(top+2.91,1.419*z+2.0);
        vec3 end = root+vec3(side*crown*yaw,crown,0.471*cos(2.1*k));
        vec3 stem = nearest(eye,rd,root,end);
        float radius = (0.281+0.381*id+0.27*exp(-1.31*stem.y*top));
        float gap = stem.x-radius;
        vec3 center = mix(root,end,stem.y);
        float at = stem.z;
        float amount = 1.0;
        vec3 a = mix(root,end,(top+2.91)/crown*(0.241+0.143*id+0.139*cos(k*2.147+side)));
        vec3 b = a+vec3(-side*span*(0.296+0.571*id),-0.411+id*1.793+0.731*sin(k+side*1.81),0.619+id);
        b.x = side*max(0.171,side*b.x);
        vec3 middle = mix(a,b,0.53)+vec3(0.0,0.247+0.341*sin(4.1*k+side),0.227);
        vec3 first = nearest(eye,rd,a,middle);
        vec3 second = nearest(eye,rd,middle,b);
        vec3 fork = first;
        vec3 branch = mix(a,middle,first.y);
        fork.y *= 0.53;
        if (second.x < first.x) {
            fork = second;
            branch = mix(middle,b,second.y);
            fork.y = 0.53+0.47*second.y;
        }
        float arm = (0.106+0.081*id)*(1.0-0.83*fork.y);
        if (fork.x-arm < gap) {
            center = branch;
            gap = fork.x-arm;
            radius = arm;
            at = fork.z;
            amount = 0.341;
        }
        if (gap > 0.619) { continue; }
        vec3 p = eye+rd*at;
        vec2 q = vec2(p.x+p.z*0.413,p.y);
        float moss = noise2(q*vec2(5.37,3.817));
        float tuft = noise2(q*vec2(53.7,9.41));
        float cover = (0.101+0.181*(1.0-amount))*sq(tuft)*(0.29+1.19*sq(moss));
        cover += 0.093*noise2(q*vec2(2.71,5.413))*amount;
        if (gap > cover) { continue; }
        float edge = gap-cover;
        float d = at-sqrt(max(0.0,-edge*(2.0*radius+edge)));
        if (d >= depth) { continue; }
        vec3 n = normalize(eye+d*rd-center+vec3(0.001));
        float key = sat(dot(n,normalize(vec3(-side,0.631,1.391)))+0.13);
        float grit = fbm(q*vec2(21.7,1.911));
        vec3 foliage = mix(vec3(0.007,0.011,0.008),vec3(0.089,0.171,0.036),sq(moss));
        float fissure = noise2(q*vec2(53.11,4.151)+vec2(1.841*grit));
        foliage *= (0.131+0.981*sq(tuft)+0.721*grit)*(0.51+1.137*fissure)*(0.161+1.79*sq(key));
        foliage += vec3(0.173,0.49,0.341)*exp(33.0*edge)*sq(tuft)*(0.181+key);
        float haze = 1.0-exp(-0.081*(d-1.41));
        vec3 fog = vec3(0.056,0.239,0.273)*(0.39+0.73*vapor+0.71*streak);
        depth = d;
        color = mix(foliage,fog,haze);
        if (gap < -0.13) { break; }
    }
    float fog = smoothstep(1.61,19.41,depth);
    float light = exp(-5.1*length(delta))*fog;
    color += vec3(0.111,0.317,0.341)*light*(0.34+0.89*vapor);
    color += vec3(0.117,0.551,0.581)*fog*(0.081+0.411*sq(shaft))*streak;
    color += vec3(0.116,0.314,0.301)*mist*sq(vapor)*exp(-4.71*abs(plane.y-0.151));
    return vec4(color,depth);
}
float hill(vec3 eye, vec3 rd, float limit) {
    if (eye.y > 0.17 && rd.y > 0.68*abs(rd.x)+0.071) { return 112.0; }
    float d = 0.041;
    float last = 0.0;
    for (int j = 0; j < 63; j++) {
        if (d >= min(limit,29.0)) { break; }
        vec3 p = eye+d*rd;
        float height = p.y-bank(p.xz);
        if (height < 0.001) {
            for (int k = 0; k < 6; k++) {
                float mid = 0.5*(last+d);
                vec3 q = eye+mid*rd;
                if (q.y > bank(q.xz)) { last = mid; }
                else { d = mid; }
            }
            return d;
        }
        last = d;
        d += max(0.027+0.047*d,0.461*height);
    }
    return 112.0;
}
vec3 peat(vec3 p, vec3 rd, float depth) {
    vec2 uv = p.xz;
    float grain = noise2(uv*261.0);
    float flock = fbm(uv*23.11);
    float wet = 1.0-smoothstep(0.001,0.169,p.y+0.031*flock);
    float stone = smoothstep(0.521,0.723,noise2(uv*5.97)-flock*0.13+wet*0.176);
    vec2 e = vec2(0.008,0.0);
    vec3 n = normalize(vec3(bank(uv-e.xy)-bank(uv+e.xy),0.016,bank(uv-e.yx)-bank(uv+e.yx)));
    vec3 normal = normalize(n+vec3(0.711*(flock-0.51),0.11*(grain-0.5),0.52*(grain-0.5)));
    vec3 reflected = reflect(rd,normal);
    vec3 src = normalize(vec3(0.24,0.61,0.981));
    float rim = fourth(1.0-sat(-dot(rd,normal)));
    float light = sat(0.31+0.91*dot(src,normal));
    vec3 green = mix(vec3(0.009,0.033,0.005),vec3(0.391,0.513,0.057),sq(flock));
    vec3 rock = vec3(0.031,0.036,0.034)*(0.27+0.76*grain);
    vec3 base = mix(green,rock,stone);
    base *= (0.14+1.97*grain)*(0.26+1.47*sq(flock));
    float amber = exp(-2.36*abs(abs(p.x)-1.071))*(0.63+0.37*cos(3.41*p.z));
    vec3 gold = vec3(3.139,1.091,0.071)*(0.24+lanterns)*amber;
    gold *= 0.49+1.87*smoothstep(0.023,0.31,p.y);
    float spec = pow(sat(dot(reflected,src)),43.0);
    float flint = pow(sat(dot(reflected,normalize(vec3(-sign(p.x),0.631,0.479)))),37.0);
    vec3 outCol = base*(vec3(0.071,0.211,0.146)+gold*(0.23+sq(light))+vec3(0.537,0.899,0.329)*sq(light));
    outCol += (0.026+wet+0.101*stone)*(vec3(0.177,0.611,0.979)*spec+gold*flint)*(0.491+grain*1.36);
    outCol += rim*vec3(0.099,0.191,0.049)*(0.11+0.37*light);
    return mix(outCol,vec3(0.026,0.147,0.167),smoothstep(2.19,23.0,depth)*(0.31+mist));
}

vec4 toadstools(vec3 eye, vec3 rd, vec4 bg, int reflected, float t) {
    ivec2 tile = clamp(ivec2(floor(32.0*rd.xy/rd.z))+ivec2(48,24),ivec2(0),ivec2(95,79));
    tile.y += 80*reflected;
    vec4 hit = bg;
    float halo = 0.0;
    float glow = 0.436+1.13*lanterns;
    float kind = -1.0;
    vec3 normal = vec3(0.0);
    vec3 axis = normal;
    vec3 st = normal;
    float id = 0.0;
    for (int g = 0; g < 5; g++) {
        vec4 bins = texelFetch(fieldTex,tile+ivec2(96*g,0),0);
        for (int c = 0; c < 4; c++) {
            uint bits = uint(bins[c]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                uint on = bits & 1u;
                bits = bits >> 1u;
                if (on == 0u) { continue; }
                int i = g*96+c*24+j;
                vec4 stem = texelFetch(bedTex,ivec2(0,i),0);
                vec4 head = texelFetch(bedTex,ivec2(1,i),0);
                float r = stem.w;
                vec3 up = normalize(head.xyz-stem.xyz);
                vec3 foot = nearest(eye,rd,stem.xyz,head.xyz);
                if (i >= 384) {
                    if (head.w < 0.0) {
                        if (foot.x < r && foot.z < hit.a) {
                            kind = 6.0;
                            hit.a = foot.z;
                            st = foot;
                        }
                        continue;
                    }
                    if (foot.x > 1.19*r) { continue; }
                    vec3 across = normalize(cross(up,vec3(0.027,0.131,1.0)));
                    vec3 face = cross(across,up);
                    float den = dot(face,rd);
                    if (abs(den) < 0.081) { continue; }
                    float d = dot(stem.xyz-eye,face)/den;
                    float len = length(head.xyz-stem.xyz);
                    vec3 rel = eye+rd*d-stem.xyz;
                    float v = dot(rel,up)/len;
                    if (v <= 0.0 || v >= 1.0) { continue; }
                    float u = dot(rel,across)/r;
                    float shape = sin(v*3.14159);
                    d += (0.479*shape-0.317*abs(u))*r/den;
                    rel = eye+rd*d-stem.xyz;
                    v = dot(rel,up)/len;
                    u = dot(rel,across)/r;
                    if (v <= 0.0 || v >= 1.0 || d >= hit.a) { continue; }
                    float width = pow(sin(3.14159265*v),0.717)*(0.877+0.093*sin(27.41*v+head.w*8.1));
                    if (abs(u) > width) { continue; }
                    hit.a = d;
                    kind = 5.0;
                    st = vec3(u,v,width-abs(u));
                    normal = -sign(den)*normalize(face+0.41*sign(u)*across-0.473*cos(v*3.14159)*up);
                    id = head.w;
                    continue;
                }
                if (i >= 192) {
                    float size = r;
                    if (i >= 288) { size = 0.00169; }
                    if (foot.x < size) {
                        float d = foot.z-sqrt(max(0.0,size*size-foot.x*foot.x));
                        if (d < hit.a) {
                            normal = normalize(eye+rd*d-mix(stem.xyz,head.xyz,foot.y));
                            st = vec3(foot.x/size,foot.y,float(i));
                            hit.a = d;
                            id = head.w;
                            kind = 3.0;
                        }
                    }
                    if (i >= 288) {
                        vec4 drop = orb(eye,rd,head.xyz,vec3(r));
                        if (drop.a < hit.a && drop.a < 119.0) {
                            normal = drop.xyz;
                            st = head.xyz;
                            id = head.w;
                            kind = 4.0;
                            hit.a = drop.a;
                        }
                    }
                    continue;
                }
                float thickness = r*(0.071+0.041*sq(foot.y)+0.047*(1.0-foot.y));
                if (foot.x < thickness) {
                    float d = foot.z-sqrt(max(0.0,thickness*thickness-foot.x*foot.x));
                    if (d < hit.a) {
                        normal = normalize(eye+rd*d-mix(stem.xyz,head.xyz,foot.y));
                        st = vec3(foot.x/thickness,foot.y,0.0);
                        kind = 0.0;
                        id = head.w;
                        hit.a = d;
                    }
                }
                vec3 rel = eye-head.xyz;
                float mid = -dot(rd,rel);
                vec3 q = (rel+rd*mid)/r;
                float dist = dot(q,q);
                if (dist > 4.81 || mid-r > bg.a) { continue; }
                halo += exp(-1.691*dist)*(0.31+0.69*head.w)*(1.0-smoothstep(11.0,29.0,mid));
                if (dist > 1.0 || mid-r > hit.a) { continue; }
                float tilt = dot(rd,up);
                float h = dot(q,up);
                float aspect = 0.427+0.271*head.w;
                float e = 1.0/(aspect*aspect)-1.0;
                float a = 1.0+e*tilt*tilt;
                float b = e*h*tilt;
                float disc = b*b-a*(dist+e*h*h-1.0);
                if (disc < 0.0) { continue; }
                float dx = (-b-sqrt(disc))/a;
                float cap = 1.0;
                if (h+tilt*dx < 0.0) {
                    if (tilt <= 0.000001) { continue; }
                    dx = -h/tilt;
                    if (dot(q+rd*dx,q+rd*dx) > 1.0) { continue; }
                    cap = 2.0;
                }
                float d = mid+r*dx;
                if (d < hit.a) {
                    st = q+rd*dx;
                    normal = normalize(st+e*up*dot(st,up));
                    axis = up;
                    kind = cap;
                    id = head.w;
                    hit.a = d;
                }
            }
        }
    }
    vec3 color = bg.rgb;
    if (kind >= 0.0) {
        float pulse = glow*(0.851+0.149*sin(2.0*t+id*93.4));
        vec3 src = normalize(vec3(0.161,0.61,0.819));
        float spec = pow(sat(dot(reflect(rd,normal),src)),41.0);
        float rim = fourth(1.0-sat(-dot(rd,normal)));
        vec3 amber = vec3(1.71,0.53,0.041)*pulse;
        if (kind == 6.0) {
            color = vec3(0.027,0.027,0.013);
        } else if (kind == 5.0) {
            float vein = repeatAt(9.11*st.y-0.961*abs(st.x)+0.171*sq(st.x));
            float blade = 1.0-smoothstep(0.021,0.061,abs(st.x));
            float crystal = noise2(st.xy*vec2(37.0,171.0));
            color = mix(vec3(0.004,0.027,0.007),vec3(0.109,0.269,0.027),id);
            color *= 0.27+0.31*sq(crystal)+0.39*sat(dot(normal,src))+0.29*rim;
            color *= 0.43+0.57*smoothstep(0.021,0.079,vein);
            color += vec3(0.167,0.207,0.046)*(0.41*blade+exp(-26.1*st.z))*crystal;
            color += vec3(0.213,0.871,1.471)*spec*sq(crystal);
            color += vec3(0.317,1.13,1.73)*sq(crystal)*smoothstep(0.641,0.921,crystal)*exp(-14.3*st.z);
        } else if (kind == 4.0) {
            vec3 key = reflect(rd,normal);
            vec3 transmission = refract(rd,normal,0.751);
            float sky = smoothstep(0.11,0.61,key.y);
            float dropLight = pow(sat(dot(key,normalize(vec3(0.311,0.46,-0.681)))),27.0);
            float gleam = exp(-13.3*sq(dot(transmission,src)+0.44));
            color = bg.rgb*0.173+vec3(0.023,0.19,0.169)*(0.29+0.53*sky);
            color += vec3(0.49,1.193,1.67)*(0.629*rim+2.41*spec+5.131*dropLight);
            color += vec3(0.961,0.681,0.136)*gleam*(0.11+rim);
        } else if (kind == 3.0) {
            float velvet = noise2(st.xy*47.13+vec2(st.z));
            color = vec3(0.51,0.611,0.047)*(0.411+0.841*sq(velvet));
            color *= 0.27+1.771*sat(0.261+dot(normal,src))+1.261*rim;
            if (st.z >= 288.0) { color *= 0.23; }
        } else if (kind == 0.0) {
            color = amber*(0.013+0.781*sq(st.y))*(0.31+0.69*sat(0.41+dot(normal,src)));
            float striae = noise2(st.xy*vec2(33.0,4.1));
            color *= 0.489+0.781*striae;
            color *= 0.51+0.49*smoothstep(0.29,0.331+0.211*id,abs(st.y-0.33));
            color += vec3(0.141,0.079,0.021)*(0.31+0.69*sat(dot(src,normal)));
        } else {
            vec3 across = normalize(cross(axis,vec3(0.0,0.0,1.0)));
            float theta = atan(dot(st,cross(axis,across)),dot(st,across)+0.00001);
            float r = length(st-dot(st,axis)*axis);
            float gills = 0.5+0.5*sin(theta*floor(34.0+19.0*id)+0.41*sin(5.0*r));
            float skin = fbm(vec2(theta*21.7,r*73.1));
            if (kind > 1.5) {
                color = amber*(0.134+2.111*sq(gills)+0.213*skin)*(1.11-0.46*r);
                color += vec3(3.31,1.47,0.311)*pulse*exp(-6.71*r*r);
            } else {
                color = amber*(0.071+0.239*fourth(r)+0.083*gills)*(0.541+0.89*skin);
                color += vec3(0.491,1.361,1.913)*(0.189+1.81*sq(skin))*(spec+rim*0.319);
            }
            color += amber*1.31*smoothstep(0.949,1.0,r);
        }
        color = mix(color,vec3(0.056,0.196,0.193),smoothstep(2.61,24.0,hit.a)*0.871);
    }
    return vec4(color+vec3(0.381,0.121,0.011)*halo*glow,hit.a);
}

vec4 draw(vec2 uv) {
    float t = phase();
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float d = 110.0;
    if (rd.y < -0.001) { d = -eye.y/rd.y; }
    bool pool = d < 27.0;
    float stone = hill(eye,rd,d);
    vec4 hit = vec4(0.0,0.0,0.0,100.0);
    if (stone < d) {
        hit = vec4(peat(eye+rd*stone,rd,stone),stone);
        if (stone > 3.211 && rd.y > 0.017) {
            vec4 woods = canopy(eye,rd,t);
            if (woods.a < stone) { hit = woods; }
        }
    } else if (pool) {
        vec3 p = eye+rd*d;
        vec2 flow = vec2(0.51*sin(2.0*t),0.43*cos(t));
        float wave = fbm(p.xz*vec2(8.31,31.91)+flow);
        float ripple = noise2(p.xz*vec2(4.741,17.31)-flow);
        vec3 rr = reflect(rd,vec3(0.0,1.0,0.0));
        rr = normalize(rr+vec3(0.087*(wave-0.5),0.147*(ripple-0.5),0.0)*(0.19+ripples));
        rr.y = max(0.021,rr.y);
        rr = normalize(rr);
        vec3 o = vec3(eye.x,-eye.y,eye.z);
        float waterT = eye.y/max(0.0001,rr.y);
        p = o+rr*waterT;
        float land = hill(p+rr*0.009,rr,19.0);
        vec3 water = vec3(0.091,0.296,0.36)*(0.19+1.47*sq(wave));
        if (land < 24.0) { water = peat(p+rr*(land+0.009),rr,land+d); }
        vec4 mirror = toadstools(o,rr,vec4(water,land+waterT),1,t);
        float shine = smoothstep(0.643,0.771,wave+0.31*ripple);
        vec3 glint = vec3(0.069,0.299,0.376)*sq(shine);
        hit = vec4(mirror.rgb*(0.57+0.73*ripple)+glint,d);
        hit = vec4(hit.rgb*(0.067+0.76*fourth(1.0+rd.y))+vec3(0.007,0.017,0.021),d);
    } else {
        hit = canopy(eye,rd,t);
    }
    return toadstools(eye,rd,hit,0,t);
}

void main() { fragColor = draw(v_texCoord); }
