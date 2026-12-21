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
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
uniform highp sampler2D strataTex;
uniform highp sampler2D bankTex;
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
    return 0.213*z+0.197*sin(0.493*z)+0.276*smoothstep(4.0,8.0,z)+10.63*smoothstep(11.0,26.0,z);
}
float scaleAt(float z) {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
float crest(float z) {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}
vec3 camera() {
    float phase = 6.28318530718*fract(time);
    return vec3(spine(6.3*approach-0.27)+0.113+0.591*(travel-0.5),1.419+0.699*altitude+crest(6.3*approach-0.27),6.3*approach-0.27);

}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    float phase = 6.28318530718*fract(time);
    film = turn(film,0.013*cos(phase));
    vec2 yz = turn(vec2(film.y,0.749),0.211+0.021*sin(phase));
    vec2 xz = turn(vec2(film.x,yz.y),-(0.029*cos(0.417*(6.3*approach+2.47))+0.417));
    return normalize(vec3(xz.x,yz.x,xz.y));
}


vec3 trace(vec3 eye, vec3 ray, float limit) {
    vec3 best = vec3(limit,-1.0,0.0);
    vec3 inv = vec3(1.0)/(ray+vec3(1e-8));
    for (int g = 0; g < 28; g++) {
        vec4 lo = texelFetch(boundsTex,ivec2(0,g),0);
        vec4 hi = texelFetch(boundsTex,ivec2(1,g),0);
        vec3 t0g = (lo.xyz-eye)*inv;
        vec3 t1g = (hi.xyz-eye)*inv;
        vec3 entry = min(t0g,t1g);
        vec3 exitT = max(t0g,t1g);
        float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        for (int i = int(lo.w); i < int(hi.w); i++) {

            // A swept sphere with linearly changing radius. Intersect the
            // tangent cone between its end caps and both spherical joints.
            vec4 startP = texelFetch(poseTex,ivec2(0,i),0);
            vec4 endP = texelFetch(poseTex,ivec2(1,i),0);
            vec4 basis = texelFetch(poseTex,ivec2(2,i),0);
            vec3 o = eye-startP.xyz;
            float len = abs(basis.w);
            float k = (startP.w-endP.w)/len;
            float axial = dot(o,basis.xyz);
            float proj = dot(ray,basis.xyz);
            float rel = dot(o,ray);
            float rem = dot(o,o);
            float ortho = 1.0-k*k;
            float a = ortho-proj*proj;
            float b = ortho*rel+proj*(k*startP.w-axial);
            float c = ortho*rem-axial*axial+2.0*k*startP.w*axial-startP.w*startP.w;
            float disc = b*b-a*c;
            if (disc>0.0 && abs(a)>0.0000001) {
                float at = (-b-sqrt(disc))/a;
                float h = axial+at*proj;
                if (h>=k*startP.w && h<=len+k*endP.w && at>0.0 && at<best.x) {
                    best = vec3(at,float(i),sqrt(disc));
                }
            }
            float r = rel*rel-rem+startP.w*startP.w;
            if (r>0.0) {
                float t = -rel-sqrt(r);
                if (t>0.0 && t<best.x) { best = vec3(t,float(i),sqrt(r)); }
            }
            // Assign shared joints to the next segment's initial sphere.
            // Preserve an enlarged cap when the taper had to be limited.
            vec3 tail = eye-endP.xyz;
            float u = dot(tail,ray);
            float v = u*u-dot(tail,tail)+endP.w*endP.w;
            if (v>0.0 && basis.w>0.0) {
                float t = -u-sqrt(v);
                if (t>0.0 && t<best.x) { best = vec3(t,float(i),sqrt(v)); }
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(1.213,0.396,1.0)); }
float transmission(vec3 p) {
    vec2 xy = (p.xy-p.z*sun().xy/sun().z)/0.091+vec2(457.5,170.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.15),vec4(0.36),vec4(p.z)-z+vec4(0.139));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}


float floorAt(vec2 p) {
    vec2 pixel = clamp(vec2((p.x-spine(p.y))/0.014,p.y/0.027)+vec2(159.5,64.5),vec2(0.0),vec2(318.999,1150.999));
    return textureLod(landTex,(pixel+vec2(0.5))/vec2(320.0,1152.0),0.0).x;
}
float terrain(vec3 eye, vec3 ray, float limit) {
    if (ray.y>0.163) { return 180.0; }
    float d = 0.35;
    float last = 0.0;
    for (int k = 0; k < 66; k++) {
        d = min(d,min(38.0,limit));
        vec3 p = eye+ray*d;
        if (p.z>28.0) { break; }
        float separation = abs(p.x-spine(p.z))-2.103;
        if (separation>0.5) {
            if (d>=limit || d>=38.0) { break; }
            last = d;
            d += separation/(abs(ray.x)+0.511*abs(ray.z)+0.001+1.291*smoothstep(6.0,13.0,p.z));
            continue;
        }
        float h = p.y-floorAt(p.xz);
        if (h < 0.0) {
            for (int i = 0; i < 7; i++) {
                float mid = (last+d)*0.5;
                vec3 pos = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.013+d*0.009,min(0.52+d*0.037,h*0.39));
    }
    return 180.0;
}


vec4 mineral(vec2 p) {
    vec2 uv = (abs(fract(p*0.5)*2.0-vec2(1.0))*638.999+vec2(0.5))/640.0;
    return textureLod(strataTex,uv,0.0);
}

vec3 cancellous(vec3 p, vec3 rawN, vec3 ray, vec2 patchUV, vec3 tangent, float weathering, float distance, float lit) {
    vec3 n = rawN;
    vec3 east = normalize(tangent);
    vec3 north = cross(n,east);
    vec2 stepUV = vec2(0.0029,0.0)*max(1.0,0.19*distance);
    float quality = 1.0-smoothstep(3.0,23.0,distance);
    vec2 slope = vec2(dot(ray,east),dot(ray,north));
    vec2 uv = patchUV;
    // The compact crust gives way to a cellular core. Intersect the
    // visible wall before sampling its normal and aperture to the sky.
    float view = sat(-dot(ray,n));
    vec2 delta = slope*(0.049*quality/(0.47+0.53*view));
    float lumen = mineral(patchUV).z*weathering;
    float recess = 0.0;
    if (lumen>0.017 && quality>0.03) {
        float prev = lumen;
        for (int j = 1; j<=9; j++) {
            float level = float(j)*0.111111111;
            float gap = mineral(patchUV+delta*level).z*weathering-level;
            if (gap<0.0) {
                recess = level-0.111111111*(-gap)/max(0.0001,prev-gap);
                break;
            }
            prev = gap;
            recess = level;
        }
        uv = patchUV+delta*recess;
    }
    vec4 base = mineral(uv);
    vec4 micro = mineral(uv*4.0);
    vec4 fibers = mineral(uv*vec2(3.0,0.331));
    float density = sat(weathering*(0.57+base.x));
    float coarse = base.y+(0.371-0.86*density)*base.z;
    vec4 du = mineral(uv+stepUV);
    vec4 dv = mineral(uv+stepUV.yx);
    float ex = du.y+(0.371-0.86*density)*du.z-coarse;
    float ey = dv.y+(0.371-0.86*density)*dv.z-coarse;
    float fissure = smoothstep(0.62,0.81,micro.z+0.23*base.z);
    float knot = smoothstep(0.39,0.81,fibers.x+base.y*0.31);
    float rough = sat(0.19+0.273*base.x+0.173*micro.a+0.213*weathering+0.19*recess);
    n = normalize(n-(east*ex+north*ey)*(0.471+1.61*quality)+north*(micro.w-0.5)*0.173*quality+east*(fibers.y-0.449)*0.351*quality);
    float wear = sat(0.013+0.873*base.x+0.34*micro.y+0.32*knot);
    vec3 ivory = mix(vec3(0.246,0.19,0.151),vec3(0.957,0.897,0.803),wear);
    float ambient = sat(0.517+0.431*n.y);
    float direct = sat(dot(n,sun()))*lit;
    float rim = pow(sat(1.0-dot(n,-ray)),4.0);
    float occl = 1.0-sat(0.543*recess+0.351*lumen+0.193*fissure*density*quality);
    vec2 lateralSun = vec2(dot(east,sun()),dot(north,sun()));
    float roof = mineral(uv+lateralSun*0.017).z*weathering;
    float recessShadow = smoothstep(0.031,0.471,recess-roof);
    direct *= 1.0-0.93*recessShadow;
    float up = sat(0.311-0.547*n.y);
    vec3 diffuse = vec3(0.447,0.451,0.486)*(0.219+1.087*ambient);
    diffuse += vec3(0.899,0.471,0.203)*up*(0.721+0.417*veil)*sat(1.0-0.37*recess);
    diffuse += vec3(4.59,3.17,1.91)*direct;
    // Mineral gloss follows the individual lamellae. Broad porous patches
    // scatter their glint across a wider angle than polished ivory.
    float alpha = max(0.084,rough*rough);
    vec3 hv = sun()-ray;
    vec3 halfDir = hv*inversesqrt(max(0.0001,dot(hv,hv)));
    float nv = max(0.021,dot(n,-ray));
    float nl = sat(dot(n,sun()));
    float nh = sat(dot(n,halfDir));
    float vm = nv*sqrt(sq(nl)*(1.0-sq(alpha))+sq(alpha));
    float lm = nl*sqrt(sq(nv)*(1.0-sq(alpha))+sq(alpha));
    float d = sq(alpha)/max(0.00001,3.14159265*sq(1.0+sq(nh)*(sq(alpha)-1.0)));
    float fresnel = 0.038+0.962*pow(1.0-sat(dot(sun(),halfDir)),5.0);
    float glaze = nl*d*0.5*fresnel/max(0.005,vm+lm);
    vec3 backlit = vec3(1.0,0.673,0.418)*(0.613*rim*(0.19+0.81*lit)+3.31*glaze*lit);
    float contact = mix(0.867,1.0,smoothstep(0.07,1.11,p.y-crest(p.z)));
    vec3 poreTint = mix(vec3(1.0),vec3(1.29,0.839,0.533),sat(1.1*recess));
    return (poreTint*ivory*diffuse*mix(0.793,1.253,micro.w)+backlit)*(0.227+0.773*occl)*contact;
}

vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float lit) {
    int i = int(hit.y);
    vec4 a = texelFetch(poseTex,ivec2(0,i),0);
    vec4 basis = texelFetch(poseTex,ivec2(2,i),0);
    vec4 key = texelFetch(poseTex,ivec2(3,i),0);
    float k = key.x;
    float f = clamp((dot(p-a.xyz,basis.xyz)-k*a.w)/(1.0-k*k),0.0,abs(basis.w));
    vec3 n = normalize(p-a.xyz-f*basis.xyz);
    // Wrap once over the transported radial frame. Arc length fixes
    // the position along the bone as its joints articulate.
    vec3 lateral = normalize(cross(vec3(0.0,0.0,1.0),basis.xyz));
    vec3 field = cross(basis.xyz,lateral);
    vec2 circle = vec2(-dot(n,field),dot(n,lateral));
    float phi = atan(circle.y,circle.x+0.00001)*0.3183098862;
    float s = key.z+f+dot(n,basis.xyz)*0.219;
    vec2 uv = vec2(phi+0.21*key.y,s*0.769+key.y*3.611);
    uv += vec2(0.047,-0.037)*mineral(uv).x;
    vec3 tangent = cross(basis.xyz,n)+0.00001*lateral;
    float damage = 0.063+0.811*(1.0-smoothstep(0.0,2.491,s));
    damage += 0.191*smoothstep(0.53,0.78,mineral(uv).x);
    if (key.w>0.5) {
        damage = 0.197+0.311*key.y;
        uv = vec2(p.z+0.319*p.y,p.x+0.547*p.y)*0.491;
    }
    damage = min(1.0,damage);
    float foot = 0.717+0.283*smoothstep(-0.17,0.203,p.y-floorAt(p.xz+n.xz*0.13));
    return foot*cancellous(p,n,ray,uv,tangent,damage,hit.x,lit);
}

vec3 ground(vec3 p, vec3 ray, float d, float lit) {
    vec2 e = vec2(0.021+min(0.073,d*0.0043),0.0);
    vec3 n = normalize(vec3(floorAt(p.xz-e)-floorAt(p.xz+e),2.0*e.x,floorAt(p.xz-e.yx)-floorAt(p.xz+e.yx)));
    float center = (p.x-spine(p.z))/scaleAt(p.z);
    float drift = 0.079*sin(1.97*p.z)+0.129*(mineral(p.xz*0.267).x-0.47);
    float dirt = 1.0-smoothstep(0.389,1.011,abs(center+drift));
    // Local horizons also shade the recesses between transverse ridges.
    float horizon = 0.0;
    for (int j = 0; j<5; j++) {
        float stepSize = 0.048*pow(2.0,float(j));
        vec3 testP = p+stepSize*sun();
        horizon = max(horizon,(floorAt(testP.xz)-testP.y-0.007)/stepSize);
    }
    float visible = 1.0-smoothstep(0.021,0.191,horizon);
    vec2 q = vec2(p.x-0.29*spine(p.z),p.z+0.18*p.y);
    vec3 bone = cancellous(p,n,ray,q*0.79,vec3(n.y,-n.x,0.0),0.029+0.271*(1.0-dirt),d,lit*visible);
    float pebbles = mineral(p.xz*0.941).y;
    vec2 off = vec2(0.21,0.0);
    float bowl = floorAt(p.xz+off)+floorAt(p.xz-off)+floorAt(p.xz+off.yx)+floorAt(p.xz-off.yx)-4.0*p.y;
    float cavities = smoothstep(0.0,0.391,bowl);
    vec4 gravel = mineral(q*2.317);
    float driftSand = mineral(q*0.381+vec2(gravel.x*0.013)).x;
    vec3 pigment = mix(vec3(0.291,0.19,0.103),vec3(0.549,0.387,0.273),sat(pebbles+0.31*gravel.a));
    vec3 warmSun = vec3(3.83,2.37,1.39)*lit*visible*sat(dot(n,sun()));
    vec3 gravelLight = vec3(0.363,0.343,0.349)*(0.69+0.431*n.y)+warmSun;
    vec3 track = pigment*gravelLight*(0.379+0.871*gravel.a+0.317*driftSand);
    return (1.0-0.571*cavities*(1.0-0.769*dirt))*mix(bone,track,dirt*0.763);
}

vec4 background(vec2 uv) {
    ivec2 dim = ivec2(textureSize(bankTex,0));
    vec2 q = clamp(vec2(dim)*uv-vec2(0.5),vec2(0.0),vec2(dim)-vec2(1.001));
    vec2 f = fract(q);
    ivec2 i = ivec2(q);
    return mix(mix(texelFetch(bankTex,i,0),texelFetch(bankTex,i+ivec2(1,0),0),f.x),
               mix(texelFetch(bankTex,i+ivec2(0,1),0),texelFetch(bankTex,i+ivec2(1,1),0),f.x),f.y);
}

vec4 draw(vec2 uv) {
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    vec4 cloud = background(uv);
    vec3 front = viewRay(vec2(0.5));
    float glare = 0.679*length(ray/dot(ray,front)-sun()/max(dot(sun(),front),0.13));
    vec3 bg = cloud.rgb+vec3(2.37,1.88,1.61)*(1.0-smoothstep(0.016,0.021,glare));
    vec3 hit = trace(eye,ray,180.0);
    float landT = terrain(eye,ray,hit.x);
    vec3 ledge = eye+ray*landT;
    if (ledge.y<crest(ledge.z)-0.327*scaleAt(ledge.z) || ledge.z>23.87) { landT = 180.0; }
    float depth = min(hit.x,landT);
    vec3 p = eye+ray*depth;
    if (depth>=179.0 || p.y< -4.5) { return vec4(bg,cloud.w); }
    vec3 color = vec3(0.0);
    float lit = transmission(p);
    if (landT<hit.x) {
        color = ground(p,ray,depth,lit);
    } else {
        color = objectLight(p,ray,hit,lit);
    }
    float air = 1.0-exp(-0.013*depth*(0.48+veil));
    float edge = max(smoothstep(23.0,32.0,depth),1.0-smoothstep(-4.21,-1.01,p.y));
    vec3 mist = vec3(0.621,0.479,0.411)*(0.471+0.611*exp(-4.17*glare));
    color = mix(color,mist,air);
    return vec4(mix(color,bg,edge),depth);
}

void main() { fragColor = draw(v_texCoord); }
