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
uniform highp sampler2D mistTex;
uniform highp sampler2D vaporTex;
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
vec4 clouds(vec2 p) {
    vec2 uv = fract(p)*640.0-vec2(0.5);
    ivec2 a = (ivec2(floor(uv))+ivec2(640))%ivec2(640);
    ivec2 b = (a+ivec2(1))%ivec2(640);
    vec4 x = texelFetch(mistTex,a,0);
    vec4 y = texelFetch(mistTex,ivec2(b.x,a.y),0);
    vec4 z = texelFetch(mistTex,ivec2(a.x,b.y),0);
    vec4 w = texelFetch(mistTex,b,0);
    vec2 f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}

vec2 volumeAt(vec3 p) {
    vec3 q = min(fract(p)*64.0,vec3(63.99991));
    float z = floor(q.z);
    vec2 tile = vec2(z-8.0*floor(z/8.0),floor(z/8.0));
    vec2 coord = q.xy+tile*65.0;
    ivec2 i = ivec2(coord);
    vec2 u = fract(coord);
    vec4 a = mix(texelFetch(vaporTex,i,0),texelFetch(vaporTex,i+ivec2(1,0),0),u.x);
    vec4 b = mix(texelFetch(vaporTex,i+ivec2(0,1),0),texelFetch(vaporTex,i+ivec2(1,1),0),u.x);
    vec4 f = mix(a,b,u.y);
    return mix(f.xz,f.yw,fract(q.z));
}
// A shallow bank of billowing cloud above the glowing air layer.
// Integrate the lit faces and cooler shadow separately from the solar disk.
vec3 skyColor(vec3 rd) {
    vec3 light = sun();
    float solar = length(rd-light);
    float h = rd.y/max(length(rd.xz),0.31);
    float x = atan(rd.x,rd.z);
    float t = wave();
    float warmth = 0.69+0.63*sunset;
    float halo = 1.0/(1.0+38.0*solar*solar);
    vec3 gold = vec3(2.63,1.097,0.451)*warmth;
    vec3 sky = mix(vec3(1.411,0.583,0.277),vec3(0.071,0.187,0.393),smoothstep(0.129,0.343,h));
    sky += gold*(0.471*halo+0.089*exp(-2.3*solar));
    if (h>0.109) {
        vec2 flow = vec2(0.049*sin(t),0.022*cos(t))*wind;
        vec2 coord = vec2(x,h)*vec2(0.61,1.181)+flow;
        vec4 high = clouds(coord);
        float upper = high.z+0.37*high.w;
        sky += vec3(0.217,0.153,0.131)*smoothstep(0.689,0.921,upper);
        float streak = h-0.247-0.067*x+0.011*sin(x*8.1-0.131)+0.041*(high.w-0.5);
        float altitudeBias = 0.049*bell((x+0.213)*8.31)+0.039*bell((x+0.591)*13.31);
        altitudeBias += 0.043*bell((x+0.087)*33.31)+0.028*bell((x+0.261)*39.131);
        altitudeBias += 0.061*(high.w-0.5)+0.043*(high.z-0.5);
        float tail = max(0.011,0.051+altitudeBias+0.017*(high.z-0.51));
        float bank = bell((streak-0.211*altitudeBias)/tail)*smoothstep(0.263,0.637,high.x+0.337*high.z);
        bank *= 0.281+0.819*bell((x+0.171)*5.671)+0.993*bell((x+0.553)*10.711)+0.61*bell((x-0.107)*11.431);
        bank = max(bank,0.651*bell((streak+0.063)*51.0)*smoothstep(0.191,0.561,high.z));
        bank = max(bank,0.509*bell((h-0.367-0.079*x+0.037*high.w)*52.0)*bell((x-0.481)*6.137));
        bank = sat(bank*smoothstep(0.157,0.207,h));
        if (bank>0.034) {
            float trans = 1.0;
            vec3 color = vec3(0.0);
            for (int j = 0; j<13; j++) {
                float u = float(j)*0.083333;
                vec3 p = vec3(coord+vec2(0.029*high.w,0.041*high.z)+0.067*u*vec2(x,h),0.193*u+0.019*cos(t));
                vec2 n = volumeAt(p);
                vec2 fine = volumeAt(p*4.91+vec3(0.217*n.x,0.163*high.z,0.037*sin(t)));
                float dens = n.x+0.637*(fine.x-0.5)+0.233*(high.w-0.5);
                float tau = 0.659*sat(smoothstep(0.673,0.937,dens+0.491*bank)*bank);
                if (tau>0.001) {
                    float direct = sat(0.491-0.343*n.y-0.171*fine.y-2.89*(dens-0.52)+0.337*(1.0-bank));
                    vec3 shade = mix(vec3(0.189,0.129,0.229),vec3(0.673,0.191,0.083),sat(halo*1.77));
                    vec3 lit = mix(shade,gold*(0.381+0.619*halo),sq(direct));
                    lit += halo*gold*0.17;
                    color += lit*tau*trans;
                    trans *= 1.0-tau;
                }
                if (trans<0.011) { break; }
            }
            sky = color+trans*sky+gold*(0.333+1.037*halo)*4.11*trans*sq(1.0-trans);
        }
    }
    return sky+vec3(9.71,8.03,5.173)*(1.0-smoothstep(0.015,0.019,solar));
}
vec2 slab(vec2 span, float norm, float d) {
    if (abs(d)<0.000001) {
        if (norm<0.0) { return vec2(301.0,0.0); }
        return span;
    }
    if (d<0.0) { return vec2(max(span.x,norm/d),span.y); }
    return vec2(span.x,min(span.y,norm/d));
}

vec2 boxSpan(vec3 ro, vec3 rd, vec3 ext) {
    vec3 inv = vec3(1.0)/max(abs(rd),vec3(0.000001));
    vec3 center = -ro*mix(vec3(-1.0),vec3(1.0),step(vec3(0.0),rd))*inv;
    vec3 size = ext*inv;
    vec3 nearT = center-size;
    vec3 farT = center+size;
    return vec2(max(max(nearT.x,nearT.y),nearT.z),min(min(farT.x,farT.y),farT.z));
}

vec2 attic(vec3 ro, vec3 rd, vec3 ext, float k) {
    vec2 span = boxSpan(ro,rd,ext);
    span = slab(span,ext.y-ro.y-k*ro.z,rd.y+k*rd.z);
    return slab(span,ext.y-ro.y+k*ro.z,rd.y-k*rd.z);
}
vec3 stone(vec3 p, vec3 ext, float slope, float wing) {
    bool west = (abs(abs(p.x)-ext.x)<abs(abs(p.z)-ext.z));
    float u = p.x;
    float width = ext.x;
    float exposure = 0.079;
    float top = ext.y-slope*abs(p.z)-p.y;
    if (west) { u = p.z; width = ext.z; exposure = 0.966; }
    float h = p.y+ext.y;
    vec2 pt = vec2(u,h);
    float grit = noise2(pt*139.0+vec2(wing));
    float row = h*19.713+0.157*grit;
    float seed = hashCell(vec2(floor(row),wing));
    vec2 q = vec2(u*(7.091+5.71*seed)+0.177*grit+seed*4.83,row);
    vec2 joint = abs(fract(q)-vec2(0.5));
    float mortar = smoothstep(0.377,0.5,max(joint.x,joint.y));
    float masonry = 0.68+0.43*hashCell(floor(q))+0.33*grit-0.27*mortar;
    vec3 brick = vec3(0.646,0.477,0.321)*masonry;
    brick *= 0.59+0.59*noise2(pt*4.37);
    brick *= (1.0-0.379*bell((width-abs(u))*23.0))*(0.61+0.39*smoothstep(0.11,0.47,h));
    float bay = 0.677;
    if (wing>0.5) { bay = 0.821; }
    float paneX = (fract(u/bay+0.5)-0.5)*bay;
    float paneY = h-0.709;
    if (wing<0.5 && h>1.091) { paneY = h-1.581; }
    if (west && wing<0.5) { paneY = h-1.641; }
    if (wing<3.5 && abs(u)<width-0.193 && top>0.071) {
        if (abs(paneX)<0.173 && abs(paneY)<0.18) {
            brick *= 1.28;
            if (abs(paneX)<0.139 && abs(paneY)<0.147) {
                brick = vec3(0.123,0.136,0.123)*(0.793+0.227*cos(189.0*h));
                if (abs(paneX)<0.081) {
                    brick = vec3(0.427,0.319,0.213)*(0.147+0.437*smoothstep(0.021,0.069,paneX));
                    float returnX = paneX-0.021;
                    if (abs(returnX)<0.067 && abs(paneY)<0.133) {
                        brick = vec3(0.02,0.023,0.029);
                        if (abs(returnX)>0.009 && abs(paneY)>0.011) {
                            brick += vec3(0.179,0.163,0.171)*smoothstep(0.27,0.916,grit+0.7*paneY);
                        }
                    }
                }
            }
        }
    }
    if (wing>3.5) { return brick*vec3(0.86,0.719,0.651)*(exposure+0.37); }
    float shade = smoothstep(0.043,0.181+0.061*grit,top);
    vec3 sun = vec3(1.293,0.841,0.397)*(0.58+0.65*sunset);
    vec3 col = brick*(vec3(0.207,0.249,0.334)+sun*exposure*shade);
    return col*(0.63+0.37*shade);
}

vec3 roof(vec3 p, vec3 e, float k) {
    vec2 uv = vec2(p.x*26.191,abs(p.z)*11.317);
    vec2 grid = fract(uv);
    float grain = hashCell(floor(uv));
    float roundTile = pow(sat(1.0-abs(2.0*grid.x-1.0)),0.661);
    float seam = smoothstep(0.0,0.143,grid.y);
    float ridge = bell(p.z*21.0)+bell((abs(p.x)-e.x)*34.0);
    float tone = 0.207+0.493*roundTile+0.109*ridge+0.253*seam;
    if (p.y<e.y-k*abs(p.z)-0.003) { tone *= 0.291; }
    vec3 clay = mix(vec3(0.131,0.081,0.071),vec3(0.367,0.211,0.149),grain);
    return clay*tone*vec3(1.13,1.02,1.041)+vec3(0.077,0.066,0.067)*ridge;
}

// The tile cap and the masonry underneath share pitch and ridge,
// but the cap projects beyond the walls and has its own underside.
vec4 lodge(vec3 origin, vec3 rd, vec4 hit, vec3 center, vec3 extent, float pitch, float wing) {
    vec3 ro = origin-center;
    vec2 w = attic(ro,rd,extent,pitch);
    vec4 best = hit;
    if (w.x<w.y && w.x<best.a) {
        best = vec4(stone(ro+rd*w.x,extent,pitch,wing),w.x);
    }
    vec3 e = extent+vec3(0.083,0.063,0.081);
    if (wing>3.5) { e = extent+vec3(0.019,0.033,0.019); }
    vec2 r = attic(ro,rd,e,pitch);
    if (r.x<r.y && r.x<best.a) {
        vec3 p = ro+rd*r.x;
        if (p.y>e.y-pitch*abs(p.z)-0.077) {
            best = vec4(roof(p,e,pitch),r.x);
        }
    }
    return best;
}

vec4 joinery(vec3 ro, vec3 rd, vec4 old, vec3 center, vec3 ext, vec3 color) {
    vec2 span = boxSpan(ro-center,rd,ext);
    if (span.x>span.y || span.x>old.a) { return old; }
    vec3 p = ro+span.x*rd-center;
    float side = smoothstep(ext.x-0.009,ext.x,abs(p.x));
    float dirt = noise2(p.xy*139.11+vec2(center.x));
    return vec4(color*(0.611+0.409*dirt+0.561*side+0.149*cos(p.y*193.31)),span.x);
}

vec4 villa(vec3 eye, vec3 ray, vec4 back) {
    vec3 p = eye-vec3(16.107,5.477,29.61);
    vec2 loc = turn(p.xz,-0.193);
    vec2 aim = turn(ray.xz,-0.193);
    vec3 origin = vec3(loc.x,p.y,loc.y);
    vec3 rd = vec3(aim.x,ray.y,aim.y);
    vec4 result = lodge(origin,rd,back,vec3(0.0,0.821,0.0),vec3(1.687,1.121,0.983),0.411,0.0);
    result = lodge(origin,rd,result,vec3(1.583,0.384,-0.831),vec3(0.983,0.821,0.971),0.337,1.0);
    result = lodge(origin,rd,result,vec3(-0.813,1.893,0.139),vec3(0.073,0.31,0.067),0.0,4.0);
    result = lodge(origin,rd,result,vec3(0.211,0.081,-1.261),vec3(1.033,0.479,0.173),0.319,4.0);
    for (int j = -2; j<=2; j++) {
        vec3 c = vec3(float(j)*0.433,0.211,-1.671);
        result = joinery(origin,rd,result,c,vec3(0.043,0.449,0.051),vec3(0.423,0.319,0.23));
    }
    result = joinery(origin,rd,result,vec3(0.0,0.711,-1.321),vec3(1.057,0.067,0.567),vec3(0.219,0.063,0.051));
    return result;
}
float groundLine(float x) {
    return 0.051+0.141*sin(2.31*x-0.17)+0.013*sin(5.1*x+0.3);
}

vec3 valley(vec3 eye, vec3 ray) {
    vec2 s = ray.xy/ray.z;
    vec2 uv = s+eye.xy/29.61;
    float below = groundLine(uv.x)-uv.y;
    float solar = length(ray-sun());
    vec3 gold = vec3(2.83,1.211,0.31);
    vec3 sky = vec3(0.0);
    if (below<=0.0) {
        bool covered = false;
        if (s.y<0.177) {
            for (int j = 0; j<4; j++) {
                float k = 3.0-float(j);
                float x = 3.1*(s.x+eye.x/(337.0-68.0*k))+11.71*k;
                float top = 0.031+0.139*fbm(vec2(x,1.71))-0.043*k;
                float drop = top-s.y;
                if (drop>0.0) {
                    vec2 q = vec2(7.14*x,drop*89.0+3.2*x);
                    float crop = fbm(q+vec2(noise2(q*0.41)));
                    float lite = 0.227+0.77*crop;
                    float terraces = 0.53+0.39*sin(24.1*crop+q.x+1.73*drop);
                    vec3 ridge = mix(vec3(0.119,0.117,0.169),vec3(0.204,0.193,0.051)*lite,0.289*k);
                    ridge *= (0.83+0.337*lite)*(0.991-0.201*k*terraces);
                    sky = ridge+vec3(0.517,0.297,0.181)*(0.48+drop*4.73)*exp(-0.59*k);
                    sky += gold*exp(-5.83*solar)*0.237;
                    covered = true;
                    break;
                }
            }
        }
        if (!covered) { sky = skyColor(ray); }
    } else {
        vec2 q = vec2(uv.x*7.8,below*34.0);
        float furrow = fbm(q+vec2(0.45*sin(3.14*uv.x)));
        float swath = fbm(uv*vec2(11.0,36.0)+0.211*q);
        float fine = noise2(uv*vec2(431.0,537.0));
        float stems = noise2(uv*vec2(271.0,133.1));
        float red = smoothstep(0.491,0.779,swath+0.473*fine-0.137*furrow);
        float islands = noise2(vec2(4.73*q.x+1.69*furrow,1.17*q.y+0.871*swath));
        red *= smoothstep(0.019,0.091,below+0.053*(islands-0.51));
        red *= smoothstep(0.21,0.69,islands+0.33*fine);
        float lit = (0.037+1.33*sq(stems)+0.531*fine)*(0.511+0.733*swath);
        sky = mix(vec3(0.619,0.291,0.047),vec3(0.067,0.097,0.007),smoothstep(0.3,0.759,furrow));
        sky = mix(sky,vec3(1.97,0.021,0.003)*(0.163+1.176*stems),red);
        sky *= lit;
        sky += vec3(0.119,0.079,0.019)*sq(fine);
        sky *= 1.0-0.679*bell((uv.y-0.101-0.131*uv.x-0.016*furrow)*51.0);
        float white = smoothstep(0.84,0.931,fine)*smoothstep(0.49,0.717,furrow);
        sky += vec3(1.793,1.163,0.6)*white;
        float lane = below-0.047-0.008*sin(uv.x*7.1)+0.005*furrow;
        sky *= 1.0-0.779*bell(lane*81.0)-0.176*bell(below*43.0);
        sky += gold*exp(-6.61*solar)*0.17;
    }
    if (uv.x>0.377 && uv.x<0.727 && uv.y>0.091 && uv.y<0.34) {
        vec4 estate = villa(eye,ray,vec4(sky,150.0));
        if (estate.a<149.0 && below<0.011+0.021*noise2(uv*231.1)) {
            sky = estate.rgb*vec3(1.311,1.013,0.81)+vec3(0.011,0.009,0.007);
        }
    }
    for (int i = 0; i < 12; i++) {
        float k = float(i);
        float a = hashCell(vec2(k, 61.0));
        float x = 0.101 + 0.024 * k + 0.00191 * k * k + 0.021 * a;
        if (i > 8) { x += 0.203; }
        float h = 0.043 + 0.139 * x + 0.021 * a;
        vec2 tree = (uv - vec2(x, groundLine(x) - 0.007)) / h;
        if (abs(tree.x) > 0.17 || tree.y < -0.051 || tree.y > 1.16) { continue; }
        float leaf = fbm(tree * vec2(39.0, 31.0));
        float r = length(vec2(10.33 * tree.x + 0.18 * (tree.y - 0.61), 2.21 * (tree.y - 0.58)));
        if (abs(tree.x) < 0.017 && tree.y < 0.32) { sky = vec3(0.037, 0.019, 0.004); }
        if (r + 0.31 * tree.y < 0.91 + 0.61 * leaf) {
            sky = vec3(0.026, 0.036, 0.005) * (0.34 + leaf) + vec3(0.38, 0.24, 0.015) * sq(leaf) * sat(-9.0 * tree.x);
        }
    }
    if (below > -0.071 && below < 0.14) {
        float grove = uv.x * 13.71;
        float a = hashCell(vec2(floor(grove), 6.1));
        float b = hashCell(vec2(floor(grove),71.1));
        float h = 0.013 + 0.016 * b;
        float x = (floor(grove) + 0.5) / 13.71;
        vec2 q = vec2(uv.x - x, uv.y - groundLine(x) + 0.087 * (1.0 - a)) / h;
        float foliage = fbm(q * 7.1);
        float d = length(q * vec2(0.93, 1.26));
        if (a > 0.17 && abs(q.x) < 0.071 && q.y < -0.29 && q.y > -1.17) { sky *= 0.47; }
        if (d < 0.43 + 1.033 * foliage && a > 0.17) {
            sky = vec3(0.143, 0.177, 0.079) * (0.24 + foliage) * sat(0.46 + q.y - q.x);
            sky += vec3(0.639, 0.419, 0.179) * sq(foliage) * sat(-q.x + 0.63);
        }
    }
    return sky;
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float offset = (eye.y-soilAt(eye.x))/max(0.001,0.061*ray.x-ray.y);
    float slope = 0.061+0.041*flank(eye.x+ray.x*offset);
    float d = min(91.0,(eye.y-slope*eye.x)/max(0.001,slope*ray.x-ray.y));
    vec3 color = vec3(0.0);
    if (d>5.731) {
        vec3 local = vec3(eye.x,eye.y+0.03*cos(wave()),0.0);
        color = valley(local,ray);
    }
    if (d<13.37) {
        vec3 p = eye+ray*d;
        float cut = p.x-pathX(p.z);
        vec2 coord = vec2(p.x,p.z)*0.1;
        vec4 bed = clouds(2.0*coord);
        vec4 moss = clouds(5.0*coord);
        vec4 grit = clouds(17.0*coord);
        float width = abs(cut)+0.093*(bed.z-0.5)+0.123*(moss.x-0.5);
        float rut = smoothstep(0.09,0.253,width);
        float rub = sat(0.49+1.51*(grit.w-0.53)+1.13*(moss.w-0.51)+0.93*(bed.z-0.5));
        float swale = smoothstep(0.433,0.713,bed.y+0.391*(moss.z-0.33));
        vec3 earth = vec3(0.133,0.057,0.019)*(0.327+0.97*rub+0.991*sq(grit.x));
        earth += vec3(0.371,0.171,0.073)*bell((grit.z-0.73)*19.1);
        vec3 grass = mix(vec3(0.023,0.041,0.004),vec3(0.211,0.173,0.029),swale);
        grass *= (0.13+0.641*rub+0.831*sq(grit.w))*(0.431+0.813*bed.w);
        vec3 path = mix(earth,grass,sat(rut+0.253*rub));
        float dapple = smoothstep(0.367,0.647,bed.x+0.24*(moss.z-0.43));
        path *= 0.231+dapple*(0.34+1.341*rub);
        color = mix(path,color,smoothstep(5.731,13.37,d));
    }
    return vec4(color,d);
}

void main() { fragColor = draw(v_texCoord); }
