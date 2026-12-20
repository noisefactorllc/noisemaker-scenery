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
uniform float energy;
uniform float transit;
uniform highp sampler2D poseTex;
uniform highp sampler2D boundsTex;
uniform highp sampler2D solarTex;
uniform highp sampler2D landTex;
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
    return vec3(-0.39+1.51*(travel-0.5),0.91+0.37*(altitude-0.5),-1.36+3.8*(approach-0.5));
}

vec3 viewRay(vec2 uv) {
    vec2 film = (uv-vec2(0.5))*resolution/min(resolution.y,resolution.x*1.24);
    vec2 yz = turn(vec2(film.y,0.924),-(0.104));
    vec2 xz = turn(vec2(film.x,yz.y),0.094*(travel-0.5)-0.052);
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
            vec3 rel = eye-texelFetch(poseTex,ivec2(0,i),0).xyz;
            vec4 u = texelFetch(poseTex,ivec2(1,i),0);
            vec4 v = texelFetch(poseTex,ivec2(2,i),0);
            vec4 w = texelFetch(poseTex,ivec2(3,i),0);
            vec3 o = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            vec3 d = vec3(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            vec3 extent = vec3(u.w,v.w,w.w);
            vec3 invLocal = vec3(1.0)/(d+vec3(1e-8));
            vec3 m = -o*invLocal;
            vec3 r = abs(invLocal)*extent;
            vec3 a = m-r;
            vec3 b = m+r;
            float nearT = max(a.x,max(a.y,a.z));
            float farT = min(b.x,min(b.y,b.z));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3(nearT,float(i),farT-nearT);
            }
        }
    }
    return best;
}
vec3 sun() { return normalize(vec3(-0.42,0.28,1.0)); }

float transmission(vec3 p) {
    vec2 xy = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    ivec2 base = ivec2(floor(xy));
    vec2 f = fract(xy);
    vec4 z = vec4(texelFetch(solarTex,base,0).x,texelFetch(solarTex,base+ivec2(1,0),0).x,
                  texelFetch(solarTex,base+ivec2(0,1),0).x,texelFetch(solarTex,base+ivec2(1,1),0).x);
    vec4 amount = smoothstep(vec4(-0.15),vec4(0.36),vec4(p.z)-z+vec4(0.29));
    float light = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    float border = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}


float floorAt(vec2 p) {
    vec2 pixel = clamp(p/0.084+vec2(319.5,85.5),vec2(0.0),vec2(638.999,510.999));
    ivec2 i = ivec2(floor(pixel));
    vec2 f = fract(pixel);
    return mix(mix(texelFetch(landTex,i,0).r,texelFetch(landTex,i+ivec2(1,0),0).r,f.x),
               mix(texelFetch(landTex,i+ivec2(0,1),0).r,texelFetch(landTex,i+ivec2(1,1),0).r,f.x),f.y);
}


vec3 horizon(vec3 eye, vec3 ray, float t) {
    vec2 slope = ray.xy/max(ray.z,0.15);
    float sky = fbm(slope*vec2(5.0,8.0)+vec2(0.12*cos(t),0.12*sin(t)));
    vec3 col = vec3(0.108,0.376,0.631)*sq(0.6+sky);
    for (int j = 0; j < 5; j++) {
        float k = float(j);
        vec2 p = eye.xy+slope*(155.0-24.0*k-eye.z);
        float u = p.x*0.104+k*5.17;
        float id = hashCell(vec2(floor(u),k));
        float flank = abs(fract(u)-0.5);
        float top = (14.0+66.0*sq(id))*(1.09-0.183*k);
        float roof = top-p.y;
        float w = 0.28+0.18*id;
        float edge = w-flank;
        if (edge > 0.0 && roof > 0.0) {
            vec2 floorUV = p*vec2(1.46,1.73);
            float arch = abs(fract(p.y*0.236)-0.51);
            float lamp = hashCell(floor(floorUV));
            vec2 cell = abs(fract(floorUV)-vec2(0.5));
            float lit = step(max(cell.x,cell.y),0.213)*smoothstep(0.53,0.96,lamp);
            vec3 wall = vec3(0.007,0.048,0.071)*(0.27+0.69*flank+0.34*fract(p.x));
            wall += vec3(0.08,0.29,0.56)*exp(-edge*58.0);
            wall += mix(vec3(0.31,0.87,1.0),vec3(1.2,0.49,0.12),id)*lit;
            wall += vec3(1.31,0.009,0.04)*exp(-abs(roof-0.67)*6.9)*step(0.61,id);
            wall *= 0.64+0.36*smoothstep(0.039,0.09,arch);
            wall += vec3(0.014,0.34,0.58)*exp(-46.0*abs(edge-0.17))*smoothstep(0.58,0.72,id);
            wall += vec3(0.62,0.088,0.021)*exp(-24.0*arch)*step(0.73,id);
            col = mix(wall,vec3(0.067,0.27,0.44),0.69-0.152*k);
        }
        float mast = abs(flank-0.12);
        if (id < 0.24) { continue; }
        if (mast < 0.009 && abs(roof) < 5.1) { col *= 0.24; }
        col += vec3(1.02,0.003,0.008)*exp(-12.0*mast-3.7*abs(roof+5.1));
    }
    return col*(0.62+0.58*sky);
}


vec3 objectLight(vec3 p, vec3 ray, vec3 hit, float t, float sunlit) {

    int i = int(hit.y);
    vec4 origin = texelFetch(poseTex,ivec2(0,i),0);
    vec4 u = texelFetch(poseTex,ivec2(1,i),0);
    vec4 v = texelFetch(poseTex,ivec2(2,i),0);
    vec4 w = texelFetch(poseTex,ivec2(3,i),0);
    vec3 rel = p-origin.xyz;
    vec3 q = vec3(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    vec3 size = vec3(u.w,v.w,w.w);
    vec3 st = q/size;
    float key = origin.w;

    vec3 edge = size-abs(q);
    vec3 normal = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }


    vec2 face = vec2(q.x+q.z,q.y);
    float grime = fbm(face*7.14);
    float wet = noise2(face*94.0);
    vec3 copper = vec3(0.32,0.067,0.016);
    vec3 blue = vec3(0.021,0.84,1.64);
    float rivet = length(vec2(abs(q.x)-size.x+0.048,fract(q.y*5.34)-0.5));
    float rim = smoothstep(0.93,1.0,max(abs(st.x),abs(st.y)));
    float fixture = sat(abs(normal.y));
    vec3 color = mix(vec3(0.011,0.035,0.053),copper,0.53*smoothstep(0.42,0.83,grime));
    color *= (0.16+wet*1.15)*(0.48+0.71*abs(normal.z));
    color += blue*energy*(0.021+0.17*wet)*exp(-1.36*abs(4.12-p.y));
    color += copper*(rim*0.19+0.71*exp(-130.0*rivet));
    if (key < 0.2) {
        // Wet highlights on plate edges and drain channels.
        float ring = abs(fract((p.z+p.x)*1.41)-0.5);
        color += blue*energy*(0.19+wet)*exp(-35.0*edge.y)*0.24;
        color += vec3(0.37,0.19,0.061)*wet*exp(-52.0*ring)*0.37;
        color *= 0.46+0.021*floor(28.0*wet);
        color += blue*0.041*fixture*sq(wet);
    }
    if (key > 3.9 && key < 5.1) {
        vec2 pane = vec2(fract(0.81*q.x+0.5)-0.5,q.y-0.15);
        float frame = max(abs(pane.x)*2.57,abs(pane.y)*1.91);
        float lamp = 0.28+1.12*noise2(vec2(floor(q.x*0.81+0.5),floor(43.0*key)));
        float mullion = smoothstep(0.013,0.033,abs(pane.x-0.16));
        float interior = smoothstep(0.26,0.87,noise2(face*vec2(8.0,2.41)));
        float tubes = exp(-48.0*abs(q.y-0.46));
        color += vec3(2.17,0.88,0.16)*(0.37+0.93*interior+3.1*tubes)*mullion*lamp*(1.0-smoothstep(0.92,1.0,frame));
        color += vec3(0.44,0.091,0.014)*exp(-13.0*abs(q.y+0.69));
        color += blue*sq(wet)*0.066;
        float ribs = sq(sin(71.0*q.y))*smoothstep(0.21,0.81,-q.y);
        color += vec3(0.088,0.151,0.173)*ribs*(0.16+wet);
        color *= 0.21+0.79*smoothstep(0.013,0.039,abs(abs(q.x)-2.86));
        color *= 0.26+0.74*smoothstep(0.01,0.19,size.x-abs(q.x));
    }
    if (key == 12.0) {
        float arc = abs(st.y);
        float collar = abs(fract(0.58*p.z+origin.x*0.91)-0.5);
        color = mix(vec3(0.036,0.047,0.041),copper,0.46*grime)*(0.14+0.51*wet);
        color += vec3(0.091,0.51,0.72)*exp(-14.0*abs(arc-0.72))*(0.09+0.64*wet);
        color *= 0.61+0.69*smoothstep(0.025,0.053,collar);
        color += vec3(0.72,0.14,0.028)*exp(-31.0*collar);
    }
    if (key == 8.0) {
        color *= 0.17+0.24*sq(sin(42.0*q.x));
    }
    if (key == 8.5) { color += vec3(0.071,0.155,0.218)*(0.34+0.39*wet); }
    if (key == 9.0) {
        float tyre = length(vec2(abs(q.x)-0.461,q.y));
        color *= 0.12+0.34*step(0.28,tyre);
        color += vec3(0.54,0.29,0.056)*exp(-49.0*abs(tyre-0.24))*wet;
    }
    if (key == 11.0) { color = vec3(10.0,4.91,0.32); }
    if (key > 2.0 && key < 3.1) {
        float seam = min(abs(edge.x-0.084)+step(edge.x,0.002),abs(edge.z-0.076)+step(edge.z,0.002));
        vec2 nut = vec2(seam*4.61,fract(3.49*q.y)-0.5);
        float d = length(nut);
        float streak = noise2(vec2((q.x+q.z)*47.0,q.y*1.71));
        float moss = noise2(vec2((q.x+q.z)*5.01,q.y*0.68));
        color *= 0.19+0.31*grime+0.69*wet*wet+0.41*streak;
        color += vec3(0.103,0.031,0.013)*sq(streak)*smoothstep(0.16,0.87,moss);
        color *= 0.41+0.59*smoothstep(0.003,0.015,abs(seam-0.026));
        color += (1.0-smoothstep(0.113,0.136,d))*(blue*0.16+copper)*sat(0.34+3.1*nut.y-1.54*nut.x);
        color += vec3(2.8,1.12,0.27)*(0.18+0.53*wet)*exp(-3.6*distance(p,vec3(-2.21,1.87,5.5)));
    }
    if (key == 6.0) { color = blue*(2.0+3.0*energy); }
    if (key == 7.0) {
        float r = length(q.xy-vec2(0.0,0.16));
        color += vec3(14.0,0.32,0.031)*exp(-256.0*r*r);
    }
    return color;


}


vec3 mist(vec3 eye, vec3 ray, vec3 col, float depth, float t, float offset) {
    vec2 q = ray.xy/max(0.16,ray.z);
    float steam = fbm(q*vec2(13.0,10.8)+vec2(sin(t),cos(t))*0.44);
    float bank = exp(-3.1*abs(q.y))*steam;
    float tau = min(depth,75.0)*(0.003+0.021*veil)*(0.74+bank);
    vec3 color = mix(col,vec3(0.058,0.43,0.58)*(0.28+3.45*bank*bank),1.0-exp(-tau));
    for (int j = 0; j < 8; j++) {
        float f = float(j);
        float z = 3.61+6.7*floor(f*0.5);
        vec3 pos = vec3(-1.73+6.33*step(0.25,fract(f*0.5)),1.92,z)-eye;
        float d = length(pos);
        vec3 aim = normalize(pos);
        float r = length(aim-ray)*d;
        color += vec3(1.07,0.003,0.011)*(exp(-r*4.1)+0.09*exp(-1.61*r))*smoothstep(d-0.61,d,depth);
    }
    // Steam breaking into the colder air between the rails.
    float steamZ = 9.0+(1.6*sin(t));
    float plumeT = (steamZ-eye.z)/max(0.11,ray.z);
    if (plumeT < depth+0.23) {
        vec2 uv = eye.xy+ray.xy*plumeT;
        float y = uv.y+0.14;
        float x = uv.x+1.77-0.34*sin(y*3.1+t)*y;
        vec2 plume = vec2(y*3.1-t,1.5*y-2.0*t);
        float smoke = fbm(vec2(x*2.1+sin(plume.x),1.7*y+cos(plume.y))+vec2(0.53*steam));
        float mask = (1.0-smoothstep(0.17,0.91+0.65*max(0.0,y),abs(x)+0.52*steam))*smoothstep(0.0,0.91,y)*(1.0-smoothstep(1.56,3.65,y));
        color = mix(color,vec3(0.39,0.69,0.81),sq(smoke)*mask*veil*smoothstep(plumeT-0.23,plumeT+0.55,depth));
    }
    vec3 amber = vec3(-2.215,1.86,5.49)-eye;
    float r = length(normalize(amber)-ray)*length(amber);
    color += vec3(1.91,0.67,0.085)*exp(-5.7*r)*smoothstep(length(amber)-0.37,length(amber)-0.04,depth);
    return color;
}

// Bounded curvature leaves clearance at both sides of the platform.
float trackAxis(float z) {
    return 1.81-1.47*z*z/(460.0+z*z);
}

// Intersect the rail head, then the nearer web between that plane and
// the wet sleepers. The side test follows the curved track centreline.
vec3 railHit(vec3 eye, vec3 ray, float groundT) {
    float topT = (eye.y-0.211)/max(0.0001,-ray.y);
    if (topT >= groundT || topT > 58.0) { return vec3(groundT,0.0,0.0); }
    vec3 a = eye+ray*topT;
    vec3 b = eye+ray*groundT;
    float x0 = a.x-trackAxis(a.z);
    float x1 = b.x-trackAxis(b.z);
    float endFade = 1.0-smoothstep(37.0,57.0,a.z);
    float halfW = 0.058*endFade;
    float dist = abs(abs(x0)-1.14);
    if (dist < halfW) { return vec3(topT,1.0,dist); }
    float outside = sign(x1-x0);
    float row = 1.14;
    if (x0 < -1.14 || (x0 < 1.14 && outside < 0.0)) { row = -1.14; }
    float edge = row-outside*0.041*endFade;
    if ((x0-edge)*(x1-edge) < 0.0) {
        float h = (edge-x0)/(x1-x0);
        float d = mix(topT,groundT,h);
        vec3 q = eye+ray*d;
        float slope = ray.x+ray.z*1352.4*q.z/sq(460.0+q.z*q.z);
        if (abs(slope) > 0.001) { d = clamp(d-(q.x-trackAxis(q.z)-edge)/slope,topT,groundT); }
        return vec3(d,2.0,h);
    }
    return vec3(groundT,0.0,0.0);
}

vec4 draw(vec2 uv) {
    float t = 6.28318530718*fract(time);
    vec3 eye = camera();
    vec3 ray = viewRay(uv);
    float level = 0.031;
    float waterT = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    vec3 rail = railHit(eye,ray,waterT);
    vec3 hit = trace(eye,ray,rail.x);
    float depth = hit.x;
    vec3 p = eye+ray*depth;
    vec3 color = vec3(0.0);
    if (hit.y >= 0.0) {

        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (waterT < 180.0) {
        float x = abs(p.x-trackAxis(p.z));
        float axis = abs(x-1.14);
        float margin = min(p.x+1.73,4.6-p.x);
        float width = max(0.003,1.25*depth/resolution.y);
        float platform = smoothstep(-width,width,margin);
        vec2 flow = vec2(cos(t*2.0),sin(t*2.0));
        float grain = fbm(p.xz*32.0);
        float depress = floorAt(p.xz);
        float eddy = noise2(p.xz*vec2(3.2,5.0)+flow);
        float wave = noise2(p.xz*vec2(8.0,23.0)+flow*1.1+vec2(eddy*2.3));
        float puddle = smoothstep(0.22,0.68,0.56+0.55*depress+0.59*(grain-0.5)+0.44*(noise2(p.xz*1.93)-0.5));
        float rough = mix(2.45,0.37,puddle);
        if (rail.y > 0.0) { rough = 0.26; }
        vec3 up = normalize(vec3((eddy-0.5)*0.029*rough,1.0,(wave-0.5)*0.059*rough));
        vec3 bounce = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        vec3 dim = vec3(0.031,0.129,0.186)*(0.3+0.9*eddy);
        float visible = (1.0-smoothstep(27.0,49.0,depth))*smoothstep(0.003,0.036,bounce.y)*platform;
        vec3 reflection = dim;
        if (visible > 0.0) {
            vec3 rh = trace(p,bounce,82.0);
            vec3 reflected = dim;
            if (rh.y > -0.5) {
                vec3 rp = p+bounce*rh.x;
                reflected = mix(dim,objectLight(rp,bounce,rh,t,transmission(rp)),exp(-0.032*rh.x)*(1.0-smoothstep(64.0,82.0,rh.x)));
            } else {
                reflected = horizon(p,bounce,t);
            }
            reflection = mix(dim,reflected,visible);
        }
        float fresnel = sq(1.0+ray.y);
        vec3 asphalt = vec3(0.019,0.029,0.035)*(0.23+2.5*grain*grain);
        vec3 reflected = reflection*(0.14+0.81*fresnel);
        float seam = abs(fract(p.z*1.36)-0.5);
        float slab = max(abs(fract(p.x*1.53)-0.5),abs(fract(p.z*0.78)-0.5));
        color = mix(asphalt,reflected,0.16+0.77*puddle)*(0.54+0.91*grain);
        color *= 1.0-0.67*smoothstep(0.47,0.499,slab)*(1.0-0.79*puddle);
        color += vec3(0.16,0.42,0.57)*sq(grain)*exp(-2.9*abs(margin));
        float sideLamp = min(abs(p.x+1.73),abs(p.x-4.6));
        color += vec3(1.89,0.006,0.009)*sq(wave)*exp(-4.9*sideLamp)*(0.29+puddle);
        color += vec3(1.68,0.57,0.059)*exp(-1.57*abs(p.x+1.37)-0.69*abs(p.z-3.06))*wave*grain;
        // Ballast, stains, creosote and fasteners break up the plane.
        float ties = (1.0-smoothstep(0.13,0.16,seam))*(1.0-smoothstep(1.44,1.5,x));
        float wood = noise2(vec2(3.41*p.x,86.0*p.z));
        vec3 timber = vec3(0.072,0.038,0.021)*(wood+grain*0.44)+reflection*0.073;
        color = mix(color,timber,ties*0.92);
        color *= 0.23+0.77*smoothstep(0.041,0.17,axis);
        float bolt = length(vec2(abs(axis-0.117),0.72*seam));
        color += vec3(0.38,0.37,0.29)*ties*(1.0-smoothstep(0.023,0.037,bolt))*(0.07+grain);
        if (rail.y == 1.0) {
            float bevel = smoothstep(0.022,0.06,rail.z);
            color = vec3(0.023,0.032,0.042)*(0.43+grain);
            color += reflection*(0.25+0.54*bevel+0.21*grain);
            color += vec3(0.23,0.45,0.53)*(0.067+grain*bevel);
        } else if (rail.y > 1.0) {
            float rust = smoothstep(0.32,0.72,grain+0.29*(wave-0.5));
            color = mix(vec3(0.009,0.013,0.019),vec3(0.108,0.033,0.006),rust);
            color *= 0.12+0.73*grain+0.52*step(0.81,rail.z);
            color += reflection*0.041;
        }
        if (margin < width) {
            vec3 drop = vec3(0.007,0.028,0.041)*(0.69+eddy)+vec3(0.034,0.132,0.188)*sq(grain)*exp(-2.6*abs(ray.y));
            color = mix(drop,color,platform);
        }
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4(mist(eye,ray,color,depth,t,hashCell(floor(uv*resolution))),depth);
}

void main() { fragColor = draw(v_texCoord); }
