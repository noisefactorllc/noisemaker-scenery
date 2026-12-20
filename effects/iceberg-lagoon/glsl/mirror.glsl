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
uniform float icebergs;
uniform float glacierBlue;
uniform float ripples;
uniform float twilight;
uniform float warmth;
uniform highp sampler2D floeTex;
uniform highp sampler2D groupTex;
uniform highp sampler2D ridgeTex;
uniform highp sampler2D grainTex;
uniform highp sampler2D cloudTex;
uniform highp sampler2D stonesTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }
float sq(float a) { return a*a; }

float wrapMod(float x, float m) { return x-m*floor(x/m); }
float bell(float x) { return exp(-x*x); }
float phase() { return 6.28318530718*fract(time); }

float noise2Z(vec2 p, float repY) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    float y0 = wrapMod(i.y, repY);
    float y1 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2(i.x, y0)), hashCell(vec2(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2(i.x, y1)), hashCell(vec2(i.x + 1.0, y1)), u.x),
        u.y
    );
}

vec4 mineral(vec2 p) {
    vec2 q = abs(fract(p*0.5)*2.0-vec2(1.0))*574.999;
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(grainTex,i,0),texelFetch(grainTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(grainTex,i+ivec2(0,1),0),texelFetch(grainTex,i+ivec2(1,1),0),f.x),f.y);
}

vec3 skyLight(vec3 ray) {
    float az = atan(ray.x,max(ray.z,0.00001));
    vec2 q = clamp(vec2(((az+0.479)/2.24+0.5)*1024.0,sqrt(abs(ray.y))*256.0)-vec2(0.5),vec2(0.0),vec2(1022.99,254.99));
    ivec2 uv = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(texelFetch(cloudTex,uv,0).rgb,texelFetch(cloudTex,uv+ivec2(1,0),0).rgb,f.x),
        mix(texelFetch(cloudTex,uv+ivec2(0,1),0).rgb,texelFetch(cloudTex,uv+ivec2(1,1),0).rgb,f.x),f.y);
}

vec4 massif(ivec2 p) {
    return texelFetch(ridgeTex,clamp(p,ivec2(0),ivec2(1439,111)),0);
}

// Follow a radial cross-section through the moraine, tongue and cirque.
vec3 valley(vec3 ray) {
    vec3 col = skyLight(ray);
    if (ray.y>0.174) { return col; }
    float az = atan(ray.x,max(0.0001,ray.z))+0.479;
    float x = clamp((az/2.24+0.5)*1440.0-0.5,0.0,1438.99);
    float y = max(-0.017,ray.y);
    float lastH = -0.033;
    for (int i = 0; i<112; i++) {
        ivec2 cell = ivec2(int(x),i);
        vec4 a = massif(cell);
        vec4 b = massif(cell+ivec2(1,0));
        float h = mix(a.x,b.x,fract(x));
        if (h>=y) {
            float v = sat((y-lastH)/max(0.00001,h-lastH));
            vec4 data = mix(a,b,fract(x));
            vec4 previous = mix(massif(cell-ivec2(0,1)),massif(cell+ivec2(1,-1)),fract(x));
            vec4 soil = mix(previous,data,v);
            float dz = h-lastH;
            float dx = mix(previous.w,b.x-a.x,v);
            vec3 n = normalize(vec3(-dx*531.0,1.0,-dz*94.0));
            float sun = sat(dot(n,normalize(vec3(-1.0,0.51,-0.16))));
            float snow = smoothstep(0.137,0.519,soil.y-0.481*(1.0-n.y)+0.381*(soil.z-0.761));
            vec3 rock = vec3(0.017,0.023,0.037)*(0.73+0.903*soil.z);
            vec3 glacier = vec3(0.159,0.199,0.261)*(0.27+soil.z);
            vec3 outcrop = mix(rock,glacier,snow);
            outcrop *= vec3(0.279,0.371,0.431)*(0.41+n.y)+vec3(1.031,0.754,0.541)*sun;
            float f = float(i)/112.0;
            vec3 air = vec3(0.026,0.031,0.049)*(0.123+0.873*f);
            return outcrop+air;
        }
        lastH = h;
    }
    return col;
}

vec4 slab(int i, int j) { return texelFetch(floeTex,ivec2(j,i),0); }

vec3 relative(vec3 p, vec3 origin) {
    vec3 delta = p-origin;
    return vec3(wrapMod(delta.x+12.0,24.0)-12.0,delta.yz);
}

// Intersect the front and rear faces of each convex cut, retaining
// the entry facet and the chord length through cold ice.
vec4 traceIce(vec3 eye, vec3 ray, float limit, bool gems) {
    vec4 best = vec4(limit,-1.0,0.0,0.0);
    float slope = ray.x/max(0.007,ray.z);
    int first = 0;
    int end = 21;
    if (gems) { first = 21; end = 39; }
    for (int cluster = first; cluster<end; cluster++) {
        vec4 center = texelFetch(groupTex,ivec2(0,cluster),0);
        vec4 extent = texelFetch(groupTex,ivec2(1,cluster),0);
        float dz = center.z-eye.z;
        if (dz+extent.z<0.0 || dz-extent.z>ray.z*best.x) { continue; }
        float gap = wrapMod(eye.x+dz*slope-center.x+12.0,24.0)-12.0;
        if (abs(gap)>extent.x+extent.z*abs(slope)) { continue; }
        float rise = ray.y/max(0.007,ray.z);
        if (abs(eye.y+rise*dz-center.y)>extent.y+extent.z*abs(rise)) { continue; }
        for (int i = int(center.w); i<int(extent.w); i++) {
            vec4 sphere = slab(i,0);
            float shift = 24.0*floor((eye.x+slope*(sphere.z-eye.z)-sphere.x+12.0)/24.0);
            vec3 o = eye-sphere.xyz-vec3(shift,0.0,0.0);
            float ahead = -dot(ray,o);
            if (ahead< -sphere.w || ahead>best.x+sphere.w) { continue; }
            vec3 d = o+ray*ahead;
            if (dot(d,d)>sphere.w*sphere.w) { continue; }
            float lo = -1000.0;
            float hi = best.x+5.0;
            float face = 0.0;
            for (int j = 1; j<13; j++) {
                vec4 plane = slab(i,j);
                float u = dot(o,plane.xyz);
                float v = dot(ray,plane.xyz);
                float div = 1.0/max(abs(v),0.0000001);
                if (v<0.0) { div = -div; }
                float m = -u*div;
                float span = abs(plane.w*div);
                if (m-span>lo) { lo = m-span; face = -sign(div)*float(j); }
                hi = min(hi,m+span);
            }
            if (lo<hi && hi>0.001 && lo<best.x) {
                // An undercut at the waterline and the uneven cleavage of
                // the surface trim the same solid in both views.
                vec3 q = (o+ray*max(0.0,lo))/sphere.w;
                vec2 erosionUV = vec2(q.x+0.49*q.z,q.y-0.557*q.z);
                vec4 peel = mineral(erosionUV*0.343+vec2(float(i)));
                float loss = 0.004+0.067*sq(peel.x)+0.004*(1.0-peel.z);
                if (gems) {
                    float split = sat(1.0-abs(q.x-0.347*q.y+0.249*q.z)*3.971);
                    loss += 0.249*split*split*sat(q.y+0.217);
                } else {
                    loss += 0.039*bell((eye.y+ray.y*lo-0.083)*9.13);
                }
                float cut = sphere.w*loss;
                if (lo+cut<hi-cut && lo+cut<best.x) {
                    best = vec4(max(0.0,lo+cut),float(i),face,hi-lo-2.0*cut);
                }
            }
        }
    }
    return best;
}

vec4 floorNode(ivec2 i) {
    return texelFetch(stonesTex,ivec2(i.x%1536,i.y),0);
}
vec4 bed(vec2 p) {
    vec2 q = vec2(wrapMod(p.x*64.0-0.5,1536.0),clamp(p.y*64.0-0.5,0.0,286.999));
    ivec2 i = ivec2(q);
    vec2 f = fract(q);
    return mix(mix(floorNode(i),floorNode(i+ivec2(1,0)),f.x),
               mix(floorNode(i+ivec2(0,1)),floorNode(i+ivec2(1,1)),f.x),f.y);
}

vec3 sunDir() { return normalize(vec3(-0.882,0.137,0.47)); }

vec3 basalt(vec3 p, vec3 ray) {
    vec2 e = vec2(0.013,0.0);
    vec4 rock = bed(p.xz);
    float dx = bed(p.xz+e).x-bed(p.xz-e).x;
    float dz = bed(p.xz+e.yx).x-bed(p.xz-e.yx).x;
    float wet = 1.0-smoothstep(0.029,0.131,p.y+0.031*(rock.w-0.5));
    float grit = noise2Z(p.zx*109.0,2616.0);
    vec3 n = normalize(vec3(-dx,0.026,-dz)+0.003*vec3(grit-0.5,0.0,rock.a-0.5));
    float spot = pow(sat(dot(n,normalize(sunDir()-ray))),73.0+119.0*wet);
    float rim = 1.0-sat(dot(-ray,n));
    float sheen = (0.039+0.37*pow(rim,3.71))*(0.253+0.551*wet);
    vec3 spec = skyLight(reflect(ray,n))*sheen+vec3(0.189,0.121,0.089)*spot;
    float occlusion = (0.551+0.449*n.y)*(0.414+rock.z*0.69);
    vec3 sand = vec3(0.021,0.025,0.035)*(0.447+1.217*rock.y+0.35*grit);
    float silt = 1.0-smoothstep(0.021,0.049,p.y+0.006*(grit-0.5));
    vec3 film = skyLight(reflect(ray,normalize(vec3((rock.a-0.5)*0.07,1.0,0.039+0.13*(grit-0.5)))));
    return occlusion*(sand+spec+film*silt*0.119)*(0.37+1.129*grit);
}

vec3 iceSurface(vec3 p, vec3 ray, vec4 hit, bool clear) {
    int i = int(hit.y);
    vec4 center = slab(i,0);
    vec3 local = relative(p,center.xyz);
    vec3 axis = sign(hit.z)*slab(i,int(abs(hit.z))).xyz;
    vec3 u = slab(i,1).xyz;
    vec3 v = slab(i,2).xyz;
    vec3 w = slab(i,3).xyz;
    vec3 q = vec3(dot(local,u),dot(local,v),dot(local,w))/center.w;
    vec2 uv = vec2(q.x+q.z*0.83,q.y-0.337*q.z)*0.327+vec2(hit.y*0.324,0.491);
    vec4 frost = mineral(uv);
    vec4 grit = mineral(uv*3.671);
    vec4 flutes = mineral(uv*vec2(1.73,0.378));
    float fine = grit.y+0.26*frost.a;
    float cracks = sat((1.0-frost.z)*0.87+(1.0-grit.z)*0.37);
    vec3 radial = vec3(0.0);
    for (int j = 1; j<13; j++) {
        vec4 plane = slab(i,j);
        float depth = dot(plane.xyz,local);
        float edge = sat(1.0-(plane.w-abs(depth))/(center.w*0.23));
        radial += plane.xyz*(sign(depth)*edge*edge);
    }
    vec3 rounded = normalize(radial+0.01*axis);
    float wave = flutes.x*0.613+flutes.y-0.831;
    vec3 n = normalize(mix(rounded,axis,0.161)+u*wave*1.337+v*(fine-0.648)*1.079+w*(frost.x-0.5)*0.691);
    float grazing = 1.0-sat(-dot(n,ray));
    vec3 r = reflect(ray,n);
    float roughness = clamp(0.26+0.671*(grit.y-0.281)+0.151*cracks,0.21,0.781);
    float alpha2 = sq(sq(roughness));
    vec3 halfDir = normalize(sunDir()-ray);
    float lobe = (alpha2-1.0)*sq(sat(dot(n,halfDir)))+1.0;
    float shine = min(1.93,0.0231*alpha2/(lobe*lobe))*sat(dot(n,sunDir()));
    vec3 glint = vec3(1.07,0.613,0.321)*shine;
    float factor = 0.018+0.891*pow(grazing,4.6);
    vec3 sky = skyLight(r);
    if (clear) {
        // Follow the refracted ray to the first exit plane of the same
        // convex chip. At a grazing exit part of the sky reflects inside.
        vec3 facet = n;
        if (dot(ray,n)>-0.011) { facet = axis; }
        vec3 through = refract(ray,facet,0.763);
        float chord = 2.0*center.w;
        vec3 rear = -axis;
        for (int j = 1; j<13; j++) {
            vec4 plane = slab(i,j);
            float cosExit = dot(through,plane.xyz);
            float path = (plane.w-sign(cosExit)*dot(local,plane.xyz))/max(0.00001,abs(cosExit));
            if (path<chord && abs(cosExit)>0.00001) {
                chord = max(0.0,path);
                rear = sign(cosExit)*plane.xyz;
            }
        }
        vec3 exitPoint = p+chord*through;
        float ct = sat(dot(rear,through));
        vec3 bent = refract(through,-rear,1.31);
        vec3 bounce = reflect(through,rear);
        float total = 1.0-smoothstep(0.611,0.687,ct);
        vec3 behind = normalize(mix(bent,through,total)+through*0.0001);
        vec3 ground = exitPoint+behind*clamp((exitPoint.y-bed(exitPoint.xz).x)/max(-behind.y,0.075),0.0,0.341);
        vec3 below = mix(basalt(ground,behind),skyLight(behind),smoothstep(-0.11,0.09,behind.y));
        vec3 absorb = exp(-chord*vec3(3.571,1.519,0.811));
        below = below*absorb+vec3(0.037,0.096,0.129)*(vec3(1.0)-absorb);
        vec3 prism = skyLight(bounce);
        below += prism*(0.057+0.331*total)*smoothstep(-0.33,0.46,bounce.y);
        float bubbles = smoothstep(0.56,0.907,0.911*grit.y+0.211*frost.x);
        float fleck = smoothstep(0.17,0.961,bubbles+cracks);
        float band = pow(sat(0.49+0.51*dot(n,sunDir())),3.671);
        float fault = 1.0-smoothstep(0.011,0.032,abs(0.33*q.x+q.y+0.19*(grit.y-0.39)-0.219));
        float rim = sat(grazing+0.731*abs(n.x));
        vec3 core = below+prism*(0.032+0.109*band)+vec3(0.153,0.217,0.311)*(fleck+rim*0.219+fault*0.33);
        core += vec3(1.031,0.593,0.279)*band*(0.417*fleck+0.069);
        return mix(core,sky,factor)+1.411*glint;
    }
    float az = hashCell(vec2(floor(hit.y/5.0),0.57));
    float bedding = q.y*(1.13-az)+q.x*(az+0.167)+q.z*0.184+0.59*(frost.x-0.5)+0.193*(grit.y-0.5);
    float carbon = 1.0-smoothstep(0.017,0.061,min(abs(bedding),abs(bedding-0.071)*2.37));
    float ash = carbon*smoothstep(0.241,0.703,flutes.x+0.11*az);
    float rim = smoothstep(0.39,0.87,n.y+0.391*(grit.y-0.417));
    float frostCover = sat(0.391*rim+0.411*flutes.y+0.149*cracks+0.41*(flutes.x-0.511))*smoothstep(0.0,0.391,p.y);
    vec3 albedo = mix(vec3(0.146,0.167,0.21),vec3(0.039,0.172,0.216),glacierBlue);
    vec3 deep = albedo*exp(-vec3(1.473,0.649,0.519)*hit.w);
    vec3 light = vec3(0.847,0.911,1.0)*(0.383+0.591*sat(n.y));
    light += vec3(1.0,0.59,0.391)*sat(dot(n,sunDir()))*twilight;
    vec3 col = mix(0.17*albedo+deep,vec3(0.376,0.421,0.518),frostCover);
    col *= light*(0.321+frost.y+0.411*grit.y);
    col += vec3(0.004,0.026,0.031)*glacierBlue*(1.0-rim);
    col = mix(col,vec3(0.019,0.023,0.036),ash);
    col += (sky*((1.0-roughness)*0.211*factor)+glint*0.413)*(1.0-0.881*ash);
    // Sparse buried ash laminae and brighter wind-abraded planes.
    float vein = 0.39*q.y+0.221*q.x+0.671*q.z+0.047*flutes.x+0.016*(grit.y-0.51);
    float seam = 1.0-smoothstep(0.002,0.016,abs(vein-0.147*az));
    float melt = 1.0-smoothstep(0.041,0.241,p.y+0.081*(frost.x-0.5));
    col *= 1.0-0.46*seam*smoothstep(0.31,0.69,frost.x);
    col += vec3(0.061,0.093,0.121)*melt*glacierBlue*sat(n.y+0.56);
    col += vec3(0.219,0.232,0.256)*frostCover*sat((n.y-0.34)*1.51)*smoothstep(0.32,0.63,grit.y);
    float waterline = smoothstep(-0.03,0.187,p.y);
    return col*(0.298+0.702*waterline);
}

vec3 camera() {
    float t = phase();
    return vec3(9.481+24.0*fract(travel)-0.713*sin(t),0.912+altitude*0.811+0.037*cos(2.0*t),0.07*sin(t));
}
vec3 glacialIce(vec3 eye, vec3 ray, vec4 hit) {
    vec3 p = eye+ray*hit.x;
    vec3 shade = iceSurface(p,ray,hit,false);
    return mix(shade,vec3(0.103,0.134,0.181),0.63*smoothstep(12.0,51.0,hit.x));
}

// Reflect from the virtual eye below the swash plane. Store depth so the
// water normal cannot drag a reflection away from its contact line.
vec4 draw(vec2 pixel) {
    float az = 2.24*(pixel.x/1152.0-0.5)-0.479;
    float y = 0.89*sq(pixel.y/256.0);
    float r = sqrt(1.0-y*y);
    vec3 ray = vec3(sin(az)*r,y,cos(az)*r);
    vec3 eye = camera()*vec3(1.0,-1.0,1.0);
    float d = -eye.y/y;
    vec3 start = eye+ray*d;
    if (d<73.0 && y<0.73) {
        vec4 ice = traceIce(start,ray,81.0,false);
        if (ice.y>=0.0) {
            ice.x += d;
            return vec4(glacialIce(eye,ray,ice),ice.x);
        }
    }
    return vec4(valley(ray),239.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
