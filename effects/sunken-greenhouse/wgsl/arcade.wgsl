// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    foliage: f32,
    daylight: f32,
    steam: f32,
    ripple: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var gardenTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}


fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(a: f32) -> f32 { return exp(-a*a); }
fn camera() -> vec3f {
    var w: f32 = season();
    return vec3f(-1.617+1.271*(uniforms.travel-0.5)+0.137*sin(w*2.0),0.157+uniforms.altitude*0.217,1.417*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var mobile: f32 = 1.0-smoothstep(0.68,1.49,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var yz: vec2f = turn(vec2f(film.y,0.987-0.081*mobile),-0.189-0.047*(uniforms.altitude-0.5)-0.091*mobile);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.279-0.193*mobile-0.171*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.013,xz.y)));
}
fn sunDir() -> vec3f { return normalize(vec3f(-0.13+0.169*(uniforms.daylight-0.5),0.537,1.0)); }

fn bark(q: vec2f) -> vec4f {
    var uv: vec2f = abs(fract(q/6.0)*2.0-vec2f(1.0));
    return textureLoad(gardenTex,vec2i(uv*767.99),0);
}
fn grid(x: f32, w: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(max(0.0,w-aa),w+aa,abs(fract(x+0.5)-0.5));
}
fn shadow(p: vec3f) -> f32 {
    var d: vec3f = sunDir();
    var q: vec2f = p.xz-d.xz*(p.y/d.y);
    var b: vec4f = bark(q*0.41+vec2f(0.47,0.13));
    var opening: f32 = min(abs(q.y-2.11),abs(q.y-6.73)*1.31);
    var vent: f32 = max(bell(opening*2.11),bell((q.x+2.091)*3.11));
    var openSky: f32 = smoothstep(-0.019,0.071,b.z-0.103+0.131*vent)*0.731+0.539*vent;
    return 0.073+0.927*openSky*(1.0-0.891*grid(q.y/3.71,0.041,0.037))*(1.0-0.81*grid(q.x/1.71,0.032,0.019));
}
fn canopy(ray: vec3f, q: vec2f) -> vec3f {
    var bend: vec2f = 0.23*vec2f(sin(q.y*3.17+q.x),cos(q.x*2.71-q.y));
    var b: vec4f = bark(turn(q+bend,0.43));
    var back: f32 = max(0.0,dot(ray,sunDir()));
    var sky: f32 = smoothstep(-0.047,0.051,b.z+0.081*ray.y-0.093);
    sky = max(sky,pow(back,157.0)*0.93);
    var color: vec3f = vec3f(0.51,0.71,0.87)+vec3f(0.87,0.71,0.319)*pow(back,13.0);
    color += vec3f(2.41,1.41,0.391)*pow(back,911.0);
    var green: vec3f = vec3f(0.619,0.751,0.091)*sq(sat(b.x*1.13+b.z*1.93+0.04))*mix(0.47,1.1,b.w);
    return mix(green,color,sky);
}
fn bronze(p: vec3f, n: vec3f, ray: vec3f, q: vec2f, gold: f32) -> vec3f {
    var m: vec4f = bark(q);
    var s: vec4f = bark(q*4.1);
    var age: f32 = smoothstep(0.437,0.61,m.x*0.81+s.y*0.291+0.131*(m.w-0.5));
    var albedo: vec3f = mix(vec3f(0.061,0.187,0.143),vec3f(0.319,0.111,0.019),age);
    albedo = mix(albedo,vec3f(0.831,0.447,0.091),gold*(0.47+0.53*m.y));
    var l: f32 = shadow(p);
    var h: vec3f = normalize(sunDir()-ray);
    var spec: f32 = pow(sat(dot(n,h)),23.0+101.0*m.y);
    var edge: f32 = sq(sat(1.0+dot(ray,n)));
    var spark: f32 = smoothstep(0.59,0.77,m.y+0.087*s.w);
    var lambert: f32 = 0.39+0.571*sat(n.x-n.z);
    albedo *= (0.51+1.71*lambert);
    spec += 0.171*edge*lambert+spark*0.131*lambert;
    var light: vec3f = vec3f(1.0,0.871,0.49);
    var soil: vec3f = mix(albedo,vec3f(0.149,0.223,0.009),smoothstep(0.071,0.211,s.z+0.17*(0.49-p.y))*0.89);
    return (soil*(0.237+0.11*n.y+1.21*l*sat(dot(n,sunDir()))+0.471*gold)+light*(spec*(l+0.23)+edge*(0.137+0.391*gold)))*(0.431+m.y*s.y*1.91);
}

// Barrel vault, terminal fanlight and arched side bays.
fn shell(eye: vec3f, ray: vec3f) -> vec4f {
    var endD: f32 = (24.19-eye.z)/max(0.001,ray.z);
    var side: f32 = sign(ray.x);
    var wallD: f32 = (3.281-side*eye.x)/max(0.0001,abs(ray.x));
    var o: vec2f = (eye.xy-vec2f(0.0,3.551))/vec2f(3.281,3.19);
    var d: vec2f = ray.xy/vec2f(3.281,3.19);
    var b: f32 = dot(o,d);
    var a: f32 = max(0.00001,dot(d,d));
    var h: f32 = b*b-a*(dot(o,o)-1.0);
    var topD: f32 = (sqrt(max(0.0,h))-b)/a;
    var roof: bool = h>0.0 && topD>0.0 && eye.y+ray.y*topD>3.551;
    var depth: f32 = wallD;
    if (roof) { depth = topD; }
    depth = min(depth,endD);
    var p: vec3f = eye+ray*depth;
    var aa: f32 = min(0.13,depth*0.0021);
    var q: vec2f = vec2f(p.z-1.611,p.y);
    var n: vec3f = vec3f(-side,0.0,0.0);
    var core: f32 = 0.0;
    var gild: f32 = 0.0;
    var glass: f32 = 0.0;
    if (depth==endD) {
        var e: vec2f = p.xy-vec2f(0.0,3.371);
        var r: f32 = length(e);
        var angle: f32 = atan2(e.y,e.x);
        q = p.xy;
        n = vec3f(0.0,0.0,-1.0);
        if (e.y>0.0) {
            glass = max(grid(r*2.0,0.031,aa),grid(angle*6.366198,0.057,aa));
            core = max(1.0-step(0.31,r),max(step(2.731,r),grid(r/2.49,0.017,aa*0.31)));
            gild = grid(r*2.0,0.051,aa);
        } else {
            glass = max(grid(q.x*2.0,0.029,aa),grid(q.y*1.63,0.031,aa));
            core = max(grid(q.x/1.871,0.071,aa*0.47),step(3.241,p.y));
        }
    } else if (roof) {
        n = -normalize(vec3f(p.x/3.281,(p.y-3.551)/3.19,0.0));
        q.y = 3.281*atan2(-n.x,-n.y);
        core = max(grid(q.x/3.71,0.031,0.31*aa),grid(q.y/2.801,0.011,0.39*aa));
        gild = grid((abs(fract(q.x/3.71+0.5)-0.5)-0.022)*2.0,0.004,0.61*aa);
        glass = max(grid(q.x*1.887,0.017,aa),grid(q.y*1.786,0.021,aa));
    } else {
        var x: f32 = (fract(q.x/3.71)-0.5)*3.71;
        var r: f32 = length(vec2f(x,max(0.0,(p.y-1.971)*1.13)));
        var scroll: f32 = length(vec2f(abs(x)-1.413,p.y-3.211));
        var phi: f32 = atan2(p.y-3.211,abs(x)-1.413);
        core = max(step(1.619,r),step(3.39,p.y));
        gild = max(bell(91.0*(r-1.671)),bell(91.0*(r-1.721)));
        gild += bell(121.0*(scroll-0.181))+step(scroll,0.161)*grid(phi*1.911,0.063,aa);
        gild += 0.131*grid(sin(23.0*x)+p.y*7.1,0.09,aa)*smoothstep(1.71,1.98,r);
        glass = 0.71*max(grid(q.x*1.887,0.043,aa),grid(q.y*1.786,0.041,aa));
    }
    var wear: vec4f = bark(q*0.61);
    var sky: vec3f = canopy(ray,q*0.53+ray.xy*0.39);
    if (depth==wallD) { sky = mix(sky,canopy(ray,q*0.311+ray.zy*1.119),0.417); sky *= vec3f(0.547,0.631,0.319); }
    var material: vec3f = bronze(p,n,ray,q*0.71,sat(gild));
    if (depth==wallD) {
        var x: f32 = (fract(q.x/3.71)-0.5)*3.71;
        var r: f32 = length(vec2f(x,max(0.0,(p.y-1.971)*1.13)));
        var r0: f32 = length(vec2f(abs(x)-1.373,p.y-3.177));
        var phi: f32 = atan2(p.y-3.177,abs(x)-1.373);
        var filigree: f32 = bell(91.0*(r0-0.219))+bell(91.0*(r0-0.157))+step(r0,0.181)*grid(phi*2.546,0.081,aa);
        filigree += 0.211*grid(q.x*5.31+sin(p.y*31.711),0.131,aa)*step(0.247,r0);
        core = max(core,smoothstep(1.431,1.471,r));
        filigree *= core;
        var jewel: f32 = bell((r-1.579)*71.0);
        material += vec3f(0.71,0.387,0.011)*jewel;
        material += vec3f(1.231,0.713,0.131)*(filigree+bell((r-1.511)*81.0))*(0.31+0.691*wear.x);
    }
    var keep: f32 = step(0.217,hashCell(floor(q*vec2f(1.887,1.786))));
    var pane: vec3f = mix(sky,vec3f(0.111,0.121,0.091),keep*(0.061+0.239*wear.y));
    var c: vec3f = mix(pane,material,sat(max(core,glass*0.93)));
    return vec4f(c,depth);
}

fn posts(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var side: f32 = sign(ray.x);
    var depth: f32 = hit.w;
    var normal: vec3f = vec3f(0.0);
    var p: vec3f = vec3f(0.0);
    var gilt: f32 = 0.0;
    var inv: f32 = 1.0/max(dot(ray.xz,ray.xz),0.00001);
    for (var k: i32 = 0; k < 7; k++) {
        var center: vec2f = vec2f(side*3.261,1.611+3.71*f32(k));
        if (center.y-0.57>eye.z+depth*ray.z) { break; }
        var o: vec2f = eye.xz-center;
        var b: f32 = dot(o,ray.xz)*inv;
        var delta: f32 = sq(b)-dot(o,o)*inv;
        if (delta+0.23*inv<0.0) { continue; }
        for (var j: i32 = 0; j < 7; j++) {
            var r: f32 = 0.241;
            var lo: f32 = 0.0;
            var hi: f32 = 3.911;
            var f: f32 = 0.0;
            if (j==1) { r = 0.431; hi = 0.529; }
            if (j==2) { r = 0.391; hi = 0.731; }
            if (j==3) { r = 0.421; hi = 0.807; lo = 0.701; f = 1.0; }
            if (j==4) { r = 0.313; hi = 0.859; }
            if (j==5) { r = 0.353; lo = 3.329; f = 1.0; }
            if (j==6) { r = 0.397; lo = 3.431; }
            var h: f32 = delta+r*r*inv;
            if (h<=0.0) { continue; }
            var s: f32 = sqrt(h);
            var t: f32 = -b-s;
            var y: f32 = eye.y+ray.y*t;
            var cap: f32 = 0.0;
            if (y<lo || y>hi) {
                var edge: f32 = lo;
                if (ray.y<0.0) { edge = hi; }
                var z: f32 = (edge-eye.y)/(ray.y+0.000001);
                if (z<t || z>s-b) { continue; }
                t = z;
                cap = -sign(ray.y);
            }
            if (t<=0.0 || t>=depth) { continue; }
            p = eye+ray*t;
            var v: vec2f = (p.xz-center)/r;
            normal = vec3f(v.x,0.0,v.y);
            var phi: f32 = atan2(v.x,v.y);
            var phase: f32 = phi*27.0;
            if (j==0) { normal = normalize(normal+vec3f(v.y,0.0,-v.x)*sin(phase)*0.71); }
            var lip: f32 = min(p.y-lo,hi-p.y);
            normal = normalize(normal+vec3f(0.0,(0.671-1.342*step((hi+lo)*0.5,p.y))*bell(lip*79.0),0.0));
            if (cap!=0.0) { normal = vec3f(0.0,cap,0.0); }
            depth = t;
            gilt = max(f*(0.67+0.31*cos(2.0*phase)),0.671*bell(241.0*(lip-0.013)));
        }
    }
    if (depth==hit.a) { return hit; }
    var c: vec3f = bronze(p,normal,ray,vec2f(p.z+p.x*0.61,p.y)*1.61,gilt);
    var ribs: f32 = sin(p.y*276.1+0.17*sin(71.0*p.z));
    c += vec3f(0.491,0.211,0.013)*gilt*(0.431+0.41*ribs)*(0.39+noise2(p.zy*151.0));
    c *= (0.59+0.41*smoothstep(0.07,0.31,p.y));
    return vec4f(c,depth);
}

fn balustrade(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    if (abs(ray.x)<0.00001) { return hit; }
    var side: f32 = sign(ray.x);
    var t: f32 = (side*3.231-eye.x)/ray.x;
    var y: f32 = eye.y+t*ray.y;
    if (t<=0.0 || t-0.34/abs(ray.x)>=hit.w || y>1.13+0.34*abs(ray.y/ray.x)) { return hit; }
    var depth: f32 = hit.w;
    var normal: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j < 3; j++) {
        var lo: f32 = -0.371;
        var hi: f32 = 0.241;
        var w: f32 = 0.251;
        if (j==1) { lo = 0.169; hi = 0.319; w = 0.219; }
        if (j==2) { lo = 0.817; hi = 0.939; w = 0.179; }
        var nearX: f32 = t-w/abs(ray.x);
        var nearY: f32 = (lo-eye.y)/(ray.y+0.000001);
        var farY: f32 = (hi-eye.y)/(ray.y+0.000001);
        var d: f32 = max(nearX,min(nearY,farY));
        var bay: f32 = abs(fract((eye.z+d*ray.z-1.611)/3.71+0.5)-0.5)*3.71;
        var joint: f32 = 0.371;
        if (j==2) { joint = 0.197; }
        if (bay<joint) {
            var along: f32 = joint+1.855-3.71*fract((eye.z+d*ray.z-1.611)/3.71+0.5);
            d += along/max(ray.z,0.0001);
        }
        if (d>0.0 && d<depth && d<min(t+w/abs(ray.x),max(nearY,farY))) {
            depth = d;
            normal = vec3f(-side,0.0,0.0);
            if (d>nearX) { normal = vec3f(0.0,-sign(ray.y),0.0); }
        }
    }
    if (y>0.17 && y<1.07) {
        var z: f32 = eye.z+t*ray.z;
        var row: f32 = floor((z-1.611)/0.371+0.5);
        var r: f32 = 0.039+0.047*bell(9.17*(y-0.431))+0.027*bell(29.0*(y-0.751));
        var inv: f32 = 1.0/max(dot(ray.xz,ray.xz),0.00001);
        for (var j: i32 = -2; j < 3; j++) {
            if (abs(fract((row+f32(j))*0.1+0.5)-0.5)<0.121) { continue; }
            var v: vec2f = eye.xz-vec2f(3.231*side,1.611+(row+f32(j))*0.371);
            var b: f32 = dot(v,ray.xz)*inv;
            var h: f32 = b*b-inv*(dot(v,v)-r*r);
            if (h>0.0) {
                var d: f32 = -b-sqrt(h);
                var sy: f32 = eye.y+d*ray.y;
                if (d>0.0 && d<depth && sy>=0.31 && sy<0.82) {
                    depth = d;
                    var m: vec2f = (v+d*ray.xz)/r;
                    normal = normalize(vec3f(m.x,0.59*sin(19.0*(sy-0.431)),m.y));
                }
            }
        }
    }
    if (depth==hit.w) { return hit; }
    var p: vec3f = eye+ray*depth;
    var q: vec4f = bark(vec2f(p.z*2.17+p.x*1.31,p.y*2.17+p.x*0.17));
    var l: f32 = (0.17+shadow(p)*(0.29+0.71*sat(dot(normal,sunDir()))))*(0.47+q.y);
    var c: vec3f = mix(vec3f(0.39,0.289,0.171),vec3f(0.167,0.211,0.017),smoothstep(-0.171,0.081,q.z-0.13*p.y))*l;
    c *= smoothstep(-0.071,0.21,p.y)*(0.571+0.417*smoothstep(0.003,0.061,abs(p.y-0.817)));
    return vec4f(c,depth);
}
fn sight(eye: vec3f, ray: vec3f) -> vec4f {
    var hit: vec4f = shell(eye,ray);
    hit = posts(hit,eye,ray);
    hit = balustrade(hit,eye,ray);
    return hit;
}

fn draw(uv: vec2f) -> vec4f {
    return sight(camera(),viewRay(uv));
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
