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
uniform highp sampler2D soilTex;
uniform highp sampler2D groveTex;
uniform highp sampler2D shineTex;
uniform highp sampler2D peakTex;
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

float polarity(float x) { return 2.0*step(0.0,x)-1.0; }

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

vec2 lattice(vec2 p) {
    return p/0.0546875+vec2(384.0,12.0);
}
float bank(vec2 p) {
    vec2 q = clamp(lattice(p),vec2(0.0),vec2(766.999));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    float a = mix(texelFetch(soilTex,i,0).x,texelFetch(soilTex,i+ivec2(1,0),0).x,f.x);
    float b = mix(texelFetch(soilTex,i+ivec2(0,1),0).x,texelFetch(soilTex,i+ivec2(1,1),0).x,f.x);
    return mix(a,b,f.y);
}
vec4 forest(vec2 uv) {
    ivec2 hi = ivec2(textureSize(groveTex,0))-ivec2(1);
    vec2 p = uv*(vec2(hi)+vec2(1.0))-vec2(0.5);
    ivec2 i = ivec2(floor(p));
    ivec2 j = min(i+ivec2(1),hi);
    i = max(i,ivec2(0));
    vec2 f = fract(p);
    vec4 a = mix(texelFetch(groveTex,i,0),texelFetch(groveTex,ivec2(j.x,i.y),0),f.x);
    vec4 b = mix(texelFetch(groveTex,ivec2(i.x,j.y),0),texelFetch(groveTex,j,0),f.x);
    return mix(a,b,f.y);
}
// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
float hill(vec3 eye, vec3 ray, float limit) {
    vec2 origin = lattice(eye.xz);
    vec2 velocity = ray.xz/0.0546875;
    vec2 dir = step(vec2(0.0),velocity);
    vec2 inv = (dir*2.0-vec2(1.0))/max(abs(velocity),vec2(0.0000001));
    float span = min(28.0,limit);
    float a = 0.0;
    float checkTo = 0.0;
    for (int k = 0; k<256; k++) {
        if (a>=span) { break; }
        float h = eye.y+ray.y*a;
        if (ray.y>0.0 && h>3.167) { break; }
        vec2 g = origin+velocity*(a+0.000015);
        if (min(g.x,g.y)<0.0 || g.x>=767.0 || g.y>=767.0) { break; }
        if (a>=checkTo-0.000001) {
            vec2 tile = floor(g*0.125);
            vec2 boundary = ((tile+dir)*8.0-origin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            float ceiling = texelFetch(peakTex,ivec2(tile),0).x;
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        vec2 cell = floor(g);
        vec2 next = (cell+dir-origin)*inv;
        float b = min(span,min(next.x,next.y));
        ivec2 i = ivec2(cell);
        float h00 = texelFetch(soilTex,i,0).x;
        float h10 = texelFetch(soilTex,i+ivec2(1,0),0).x;
        float h01 = texelFetch(soilTex,i+ivec2(0,1),0).x;
        float h11 = texelFetch(soilTex,i+ivec2(1,1),0).x;
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            vec2 uv = origin+velocity*a-cell;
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
    vec3 green = mix(vec3(0.009,0.033,0.005),vec3(0.283,0.593,0.049),sq(flock));
    vec3 rock = vec3(0.031,0.036,0.034)*(0.27+0.76*grain);
    vec3 base = mix(green,rock,stone);
    base *= (0.14+1.97*grain)*(0.26+1.47*sq(flock));
    float amber = exp(-2.36*abs(abs(p.x)-1.071))*(0.71+0.29*cos(3.41*p.z));
    vec3 gold = vec3(3.17,1.083,0.063)*(0.24+lanterns)*amber;
    gold *= 0.49+1.87*smoothstep(0.023,0.31,p.y);
    float dew = smoothstep(0.681,0.83,grain);
    float glow = sq(1.0-stone)*sat(0.41+1.19*flock)*pow(sat(dot(reflected,src)),7.0);
    gold += vec3(0.49,0.43,0.147)*dew*glow;
    float spec = pow(sat(dot(reflected,src)),43.0);
    float flint = pow(sat(dot(reflected,normalize(vec3(-polarity(p.x),0.631,0.479)))),37.0);
    vec3 outCol = base*(vec3(0.067,0.231,0.141)+gold*(0.23+sq(light))+vec3(0.537,0.899,0.329)*sq(light));
    outCol += (0.026+wet+0.101*stone)*(vec3(0.177,0.611,0.979)*spec+gold*flint)*(0.491+grain*1.36);
    outCol += vec3(0.433,0.593,0.319)*glow*(0.17+1.49*dew);
    outCol += rim*vec3(0.099,0.191,0.049)*(0.11+0.37*light);
    return mix(outCol,vec3(0.026,0.147,0.167),smoothstep(2.19,23.0,depth)*(0.31+mist));
}

vec3 honeyCap(float kind, vec3 st, vec3 normal, vec3 axis, vec3 rd, vec3 src, float id, float pulse) {
    float spec = pow(sat(dot(reflect(rd, normal), src)), 56.0);
    float rim = fourth(1.0 - sat(-dot(rd, normal)));
    vec3 amberGlow = vec3(1.719, 0.531, 0.039) * pulse;
    if (kind == 0.0) {
        // Slender luminous cream-gold translucent mushroom stem glowing brightest just under the gills
        float striae = noise2(vec2(19.0*sin(st.x),4.5*st.y+17.0*cos(st.x)));
        float subGlow = 0.057 + 0.873 * pow(sat(st.y), 1.65);
        vec3 stemCol = mix(vec3(0.153, 0.051, 0.009), vec3(1.391, 0.679, 0.167) * pulse, subGlow);
        stemCol *= (0.56 + 0.64 * striae) * (0.64 + 0.59 * sat(0.35 + dot(normal, src)));
        stemCol += vec3(0.413, 0.217, 0.057) * rim;
        return stemCol;
    }
    vec3 acrossRef = vec3(0.0, 0.0, 1.0);
    if (abs(axis.z) > 0.95) { acrossRef = vec3(1.0, 0.0, 0.0); }
    vec3 across = normalize(cross(axis, acrossRef));
    float theta = atan(dot(st, cross(axis, across)), dot(st, across) + 0.00001);
    float r = length(st - dot(st, axis) * axis);
    float gills = 0.5 + 0.5 * sin(theta * floor(38.0 + 22.0 * id) + 0.38 * sin(5.5 * r));
    vec2 disk = vec2(dot(st,across),dot(st,cross(axis,across)));
    float skin = fbm(disk*31.71);
    if (kind > 1.5) {
        // Incandescent backlit radial gills glowing molten cream-gold at the stipe center
        vec3 gillCol = amberGlow * (0.119 + 2.417 * fourth(gills) + 0.161 * skin) * (1.16 - 0.44 * r);
        gillCol += vec3(3.31, 1.37, 0.237) * pulse * exp(-5.6 * r * r);
        gillCol += vec3(1.01, 0.411, 0.046) * pulse * smoothstep(0.92, 1.0, r);
        return gillCol;
    }
    // Wet glossy chestnut-amber cap crown with bright translucent honey rim & crystal moonlit dewdrop sheen
    vec3 capCrown = vec3(0.297, 0.081, 0.007) * (0.55 + 0.65 * skin);
    vec3 capRimGlow = vec3(0.717, 0.197, 0.013) * pulse;
    vec3 capCol = mix(capCrown, capRimGlow, smoothstep(0.69, 0.993, fourth(r)) * 0.67);
    capCol *= 0.81 + 0.27 * gills;
    // Crisp wet lacquer moonlit cyan-white specular highlights & edge dewdrops
    vec2 condensation = disk*27.31;
    vec2 bead = fract(condensation)-vec2(0.5);
    float dewBead = exp(-19.0*dot(bead,bead))*smoothstep(0.739,0.973,hashCell(floor(condensation)))*smoothstep(0.93,0.991,r);
    vec3 reflected = reflect(rd,normal);
    float lacquer = exp(-sq((reflected.y-0.391)*4.77))*sq(sat(reflected.x*0.57+0.63));
    capCol += vec3(0.361,0.739,0.847)*lacquer*(0.47+0.711*skin);
    capCol *= 0.831+0.331*skin;
    capCol += vec3(0.68, 1.38, 1.85) * (0.35 + 1.45 * sq(skin)) * (spec * 1.93 + rim * 0.14);
    capCol += vec3(2.95, 2.55, 1.65) * dewBead * (0.5 + 1.2 * rim);
    capCol += amberGlow * 0.691 * smoothstep(0.987, 1.0, r);
    return capCol;
}

vec4 toadstools(vec3 eye, vec3 rd, vec4 bg, int reflected, float t) {
    ivec2 tile = clamp(ivec2(floor(32.0*rd.xy/max(0.00001,rd.z)))+ivec2(48,24),ivec2(0),ivec2(95,79));
    tile.y += 80*reflected;
    vec4 hit = bg;
    float halo = 0.0;
    float glow = 0.411+1.361*lanterns;
    float kind = -1.0;
    vec3 normal = vec3(0.0);
    vec3 axis = normal;
    vec3 st = normal;
    float id = 0.0;
    for (int g = 0; g < 8; g++) {
        if (reflected==1 && g>=5) { break; }
        vec4 bins = texelFetch(fieldTex,tile+ivec2(96*g,0),0);
        if (dot(bins,vec4(1.0))<0.5) { continue; }
        for (int c = 0; c < 4; c++) {
            uint bits = uint(bins[c]);
            for (int j = 0; j < 24; j++) {
                if (bits == 0u) { break; }
                uint first = bits & (~bits+1u);
                bits = bits & (bits-1u);
                int i = g*96+c*24+int(floatBitsToUint(float(first))>>23u)-127;
                vec4 stem = texelFetch(bedTex,ivec2(0,i),0);
                vec4 head = texelFetch(bedTex,ivec2(1,i),0);
                float r = stem.w;
                vec3 up = normalize(head.xyz-stem.xyz);
                vec3 foot = nearest(eye,rd,stem.xyz,head.xyz);
                if (i>=480) {
                    if (foot.x>r || foot.z-r>hit.a) { continue; }
                    float width = r*(0.11+0.89*sqrt(max(0.0,1.0-sq(2.0*foot.y-1.0))));
                    if (foot.x>width) { continue; }
                    float d = foot.z-sqrt(max(0.0,sq(width)-sq(foot.x)));
                    if (d>=hit.a) { continue; }
                    kind = 7.0;
                    normal = normalize(eye+rd*d-mix(stem.xyz,head.xyz,foot.y)+vec3(0.000001));
                    st = vec3(foot.x/width,foot.y,float(i));
                    id = head.w;
                    hit.a = d;
                    continue;
                }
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
                    normal = -polarity(den)*normalize(face+0.41*polarity(u)*across-0.473*cos(v*3.14159)*up);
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
                // Nearest point on a bowed stipe in the plane normal
                // to this ray. Then intersect the local tapered tube.
                vec3 axis0 = head.xyz-stem.xyz;
                vec3 bow = vec3(0.671*(head.w-0.31)+0.219*sin(float(i)*13.3),0.0,0.19*cos(float(i)*7.13))*r;
                if (foot.x<0.911*r) {
                    float u = foot.y;
                    for (int j1 = 0; j1<2; j1++) {
                        vec3 tangent = axis0+4.0*(1.0-2.0*u)*bow;
                        vec3 side = tangent-rd*dot(rd,tangent);
                        vec3 pos = stem.xyz+u*axis0+bow*(4.0*u*(1.0-u));
                        u = sat(u+dot(eye-pos,side)/max(0.000001,dot(side,side)));
                    }
                    vec3 axisPoint = stem.xyz+u*axis0+bow*(4.0*u*(1.0-u));
                    vec3 line = normalize(axis0+4.0*(1.0-2.0*u)*bow);
                    vec3 offset = axisPoint-eye;
                    float at = dot(offset,rd);
                    float thickness = r*(0.061+0.055*sq(u)+0.057*(1.0-u)+0.009*cos(16.3*u+head.w));
                    vec3 closest = offset-rd*at;
                    float chord = sq(thickness)-dot(closest,closest);
                    if (chord>0.0) {
                        float d = at-sqrt(chord/max(0.011,1.0-sq(dot(rd,line))));
                        if (d<hit.a) {
                            vec3 n = rd*d-offset;
                            normal = normalize(n-line*dot(n,line)+vec3(0.000001));
                            st = vec3(atan(normal.x,normal.z),u,0.0);
                            kind = 0.0;
                            id = head.w;
                            hit.a = d;
                        }
                    }
                }
                up = normalize(up+vec3(0.21*(head.w-0.51),0.0,0.22*cos(float(i)*5.137)));
                vec3 rel = eye-head.xyz;
                float mid = -dot(rd,rel);
                vec3 q = (rel+rd*mid)/r;
                float dist = dot(q,q);
                if (dist > 2.31 || mid-r > bg.a) { continue; }
                halo += exp(-1.691*dist)*(1.0-smoothstep(1.71,2.31,dist))*(0.31+0.69*head.w)*(1.0-smoothstep(11.0,29.0,mid));
                if (dist > 1.0 || mid-r > hit.a) { continue; }
                float tilt = dot(rd,up);
                float h = dot(q,up);
                float aspect = 0.453+0.183*head.w;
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
                    normal = normalize(st+e*up*dot(st,up)+0.000001*up);
                    if (cap>1.5) { normal = -up; }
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

        if (kind==7.0) {
            float tip = sq(st.y);
            float vein = 1.0-smoothstep(0.0,0.211,st.x);
            color = mix(vec3(0.009,0.046,0.004),vec3(0.141,0.337,0.013),id);
            color *= (0.27+0.77*tip+0.43*vein)*(0.419+1.07*sat(dot(normal,src)));
            color += vec3(0.493,0.631,0.083)*(rim*0.79+tip*0.33);
            color += vec3(1.21,1.51,0.983)*spec;
        } else if (kind == 6.0) {
            color = vec3(0.027,0.027,0.013);
        } else if (kind == 5.0) {
            float vein = repeatAt(9.11*st.y-0.961*abs(st.x)+0.171*sq(st.x));
            float blade = 1.0-smoothstep(0.021,0.061,abs(st.x));
            float crystal = noise2(st.xy*vec2(37.0,171.0));
            color = mix(vec3(0.011,0.043,0.003),vec3(0.173,0.323,0.029),id);
            color *= 0.27+0.31*sq(crystal)+0.39*sat(dot(normal,src))+0.29*rim;
            color *= 0.311+0.689*smoothstep(0.021,0.079,vein);
            color += vec3(0.167,0.207,0.046)*(0.41*blade+exp(-26.1*st.z))*crystal;
            color += vec3(0.213,0.871,1.471)*spec*sq(crystal);
            color += vec3(0.317,1.13,1.73)*sq(crystal)*smoothstep(0.573,0.879,crystal)*exp(-14.3*st.z);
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
            color = vec3(0.739,0.921,0.083)*(0.411+0.841*sq(velvet));
            color *= 0.41+1.661*sat(0.47+dot(normal,src))+2.419*rim;
            color += vec3(0.617,0.811,0.137)*pow(sat(st.x),7.3)*(0.291+0.69*velvet);
            if (st.z >= 288.0) { color *= 0.23; }
        } else {
            color = honeyCap(kind,st,normal,axis,rd,src,id,pulse);
        }
        color = mix(color,vec3(0.034,0.151,0.149),smoothstep(4.61,33.0,hit.a)*0.871);
    }
    return vec4(color+vec3(0.179,0.047,0.002)*halo*glow,hit.a);
}

vec4 draw(vec2 uv) {
    float t = phase();
    vec3 eye = camera();
    vec3 rd = viewRay(uv);
    float d = 110.0;
    if (rd.y < -0.001) { d = -eye.y/rd.y; }
    bool pool = d < 27.0;
    vec4 woods = forest(uv);
    float stone = hill(eye,rd,min(d,woods.a));
    vec4 hit = vec4(0.0,0.0,0.0,100.0);
    if (stone < min(d,woods.a)) {
        hit = vec4(peat(eye+rd*stone,rd,stone),stone);
    } else if (pool && d<woods.a) {
        vec3 p = eye+rd*d;
        vec2 flow = vec2(0.51*sin(2.0*t),0.43*cos(t));
        float wave = fbm(p.xz*vec2(8.31,31.91)+flow);
        float ripple = noise2(p.xz*vec2(4.741,17.31)-flow);
        vec3 rr = reflect(rd,vec3(0.0,1.0,0.0));
        rr = normalize(rr+vec3(0.071*(wave-0.5),0.117*(ripple-0.5),0.0)*(0.19+ripples));
        rr.y = max(0.021,rr.y);
        rr = normalize(rr);
        vec3 o = vec3(eye.x,-eye.y,eye.z);
        float waterT = eye.y/max(0.0001,rr.y);
        p = o+rr*waterT;
        float land = hill(p+rr*0.009,rr,19.0);
        vec3 water = vec3(0.011,0.037,0.047)*(0.19+1.47*sq(wave));
        if (land < 24.0) { water = peat(p+rr*(land+0.009),rr,land+d); }
        vec4 mirror = toadstools(o,rr,vec4(water,land+waterT),1,t);
        float shine = smoothstep(0.643,0.771,wave+0.31*ripple);
        vec3 glint = vec3(0.053,0.211,0.237)*sq(shine);
        hit = vec4(mirror.rgb*(0.57+0.73*ripple)+glint,d);
        vec2 slope = rr.xy/max(0.011,rr.z);
        vec2 grid = slope*vec2(213.33333,133.33333)+vec2(256.0,0.0);
        vec2 gold = texelFetch(shineTex,clamp(ivec2(grid),ivec2(0),ivec2(511,95)),0).xy;
        float ridge = noise2(p.xz*vec2(8.11,53.17)-flow);
        float glimmer = smoothstep(0.34,0.81,wave*0.39+0.61*ridge);
        float indirect = (gold.x*0.317+gold.y*0.121)*(0.061+2.57*sq(glimmer));
        float silver = exp(-sq((slope.x-0.063)/0.093))*pow(sat(0.41+ridge-0.57*wave),9.0);
        vec3 scatter = vec3(1.637,0.517,0.033)*indirect*(0.31+lanterns)+vec3(0.091,0.461,0.591)*silver;
        hit = vec4(hit.rgb*(0.197+0.65*fourth(1.0+rd.y))+vec3(0.003,0.008,0.011)+scatter,d);
    } else {
        hit = woods;
    }
    // A near, water-polished pebble cuts through the reflection plane.
    if (rd.y< -0.031) {
        vec4 stoneHit = orb(eye,rd,vec3(-0.117,-0.063,1.133),vec3(0.193,0.137,0.207));
        if (stoneHit.a<hit.a) {
            vec3 p = eye+rd*stoneHit.a;
            float grade = fbm(p.xz*17.0);
            vec3 n = normalize(stoneHit.xyz+vec3(0.217*(grade-0.5),0.11,0.163*(noise2(p.xz*93.0)-0.5)));
            vec3 shine = reflect(rd,n);
            float flash = pow(sat(dot(shine,normalize(vec3(0.317,0.51,0.871)))),29.0);
            vec3 polished = vec3(0.003,0.017,0.031)*(0.19+0.81*grade);
            polished += vec3(0.29,0.93,1.319)*flash+vec3(0.317,0.149,0.031)*fourth(abs(shine.x));
            hit = vec4(polished,stoneHit.a);
        }
    }
    vec4 result = toadstools(eye,rd,hit,0,t);
    return result;
}

void main() { fragColor = draw(v_texCoord); }
