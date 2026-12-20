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
@group(0) @binding(2) var frondsTex: texture_2d<f32>;
@group(0) @binding(3) var binsTex: texture_2d<f32>;
@group(0) @binding(4) var arcadeTex: texture_2d<f32>;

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

fn ancient(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(24.0,18.0))),vec2i(0),vec2i(47,35));
    if (eye.y<0.0) { cell.y += 36; }
    var nearest: f32 = hit.a;
    var normal: vec3f = vec3f(0.0);
    var tangent: vec3f = vec3f(0.0);
    var leaves: f32 = 0.0;
    for (var i: i32 = 12; i < 16; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(48*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits==0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(frondsTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(frondsTex,vec2i(k,2*i+1),0);
                var axis: vec3f = b.xyz-a.xyz;
                var v: vec3f = a.xyz-eye;
                var proj: vec3f = axis-ray*dot(ray,axis);
                var u: f32 = sat(-dot(proj,v)/max(0.000001,dot(proj,proj)));
                var c: vec3f = v+u*axis;
                var d: f32 = dot(ray,c);
                var r: f32 = mix(a.w,b.w,u);
                var delta: vec3f = ray*d-c;
                var h: f32 = r*r-dot(delta,delta);
                if (h<=0.0 || d<0.0 || d-r>=nearest) { continue; }
                var t: f32 = d-sqrt(h);
                if (t<=0.0 || t>=nearest || eye.y+t*ray.y<0.0) { continue; }
                if (i>=14) {
                    var pt: vec3f = eye+t*ray;
                    if (h<r*r*0.961 && bark(pt.xy*4.27+pt.zx).z< -0.079) { continue; }
                }
                nearest = t;
                normal = normalize(ray*t-c);
                tangent = normalize(axis);
                leaves = step(13.5,f32(i));
            }
        }
    }
    if (nearest==hit.a) { return hit; }
    var p: vec3f = eye+nearest*ray;
    var st: vec2f = vec2f(dot(cross(tangent,vec3f(0.12,0.51,0.711)),p),dot(tangent,p));
    var m: vec4f = bark(st*vec2f(7.31,0.871));
    var s: vec4f = bark(p.xy+p.zx*vec2f(1.071,0.51));
    var moss: f32 = max(leaves,smoothstep(-0.051,0.171,s.z+0.121*normal.y));
    var rim: f32 = pow(sat(1.0+dot(ray,normal)),2.91);
    var l: f32 = shadow(p);
    var c: vec3f = mix(vec3f(0.153,0.079,0.033),vec3f(0.151,0.241,0.011),moss);
    c *= 0.139+2.31*m.x*m.y+0.211*s.w;
    c *= 0.171+(2.19*sat(dot(normal,sunDir())+0.491*leaves)+0.51*rim)*l;
    c += vec3f(0.31,0.211,0.071)*rim*l;
    return vec4f(c*(0.51+0.49*smoothstep(0.0,0.061,p.y)),nearest);
}

// Intersect each bent leaf surface with the ray, then cut individual pinnae and veins.
fn fern(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(24.0,18.0))),vec2i(0),vec2i(47,35));
    if (eye.y<0.0) { cell.y += 36; }
    var nearest: f32 = hit.a;
    var normal: vec3f = vec3f(0.0);
    var albedo: vec3f = vec3f(0.0);
    for (var i: i32 = 0; i < 12; i++) {
        if (i<9 && f32(i)*1.836-1.171-eye.z>nearest*ray.z) { continue; }
        if (i>9 && 6.09-eye.z>nearest*ray.z) { continue; }
        var words: vec4f = textureLoad(binsTex,cell+vec2i(48*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(frondsTex,vec2i(k,2*i),0);
                if (a.z-eye.z-a.w*1.2>nearest*ray.z) { continue; }
                var b: vec4f = textureLoad(frondsTex,vec2i(k,2*i+1),0);
                var origin: vec3f = eye-a.xyz;
                var perp: vec2f = vec2f(-b.y,b.x);
                var slope: f32 = dot(ray.xz,b.xy);
                var root: f32 = dot(origin.xz,b.xy);
                var roll: f32 = 0.411*b.y;
                var m: f32 = b.w/a.w;
                var A: f32 = m*slope*slope;
                var B: f32 = ray.y-b.z*slope+2.0*m*slope*root-roll*dot(ray.xz,perp);
                var C: f32 = origin.y-b.z*root+m*root*root-roll*dot(origin.xz,perp);
                var disc: f32 = B*B-4.0*A*C;
                if (disc<0.0) { continue; }
                var D: f32 = -0.5*(B+sign(B)*sqrt(disc));
                var roots: vec2f = vec2f(D/max(A,0.0000001),C/(D+0.0000001));
                for (var idx: i32 = 0; idx<2; idx++) {
                    var t: f32 = roots.x;
                    if (idx==1) { t = roots.y; }
                    if (t<=0.011 || t>=nearest || eye.y+t*ray.y<0.0) { continue; }
                    var u: f32 = (root+slope*t)/a.w;
                    if (u<=0.0 || u>=1.0) { continue; }
                    var v: f32 = dot(origin.xz+t*ray.xz,perp)/a.w;
                    var width: f32 = 0.129*sqrt(max(0.0,4.0*u*(1.0-u)))*(1.0-0.47*u);
                    var r: f32 = abs(v)/max(width,0.00001);
                    if (r>1.0) { continue; }
                    var phase: f32 = u*25.0-abs(v)*(11.0+3.9*u)+0.13*sign(v);
                    var tooth: f32 = abs(fract(phase+0.5)-0.5);
                    var midrib: f32 = 1.0-smoothstep(0.001,0.007,abs(v)+0.0037*u);
                    if (tooth>0.47-0.29*r && midrib<0.1) { continue; }
                    nearest = t;
                    var tilt: vec2f = (2.0*b.w*u-b.z)*b.xy-roll*perp;
                    tilt += perp*(0.39*sign(v)+0.41*cos(6.283185*phase));
                    normal = normalize(vec3f(tilt.x,1.0,tilt.y));
                    albedo = mix(vec3f(0.023,0.053,0.003),vec3f(0.37,0.481,0.017),0.211+0.71*u);
                    albedo *= 0.57+0.47*r+0.19*b.x+0.47*bell(17.0*tooth)+0.719*midrib;
                }
            }
        }
    }
    if (nearest==hit.w) { return hit; }
    var p: vec3f = eye+nearest*ray;
    var l: f32 = shadow(p);
    var key: f32 = abs(dot(normal,sunDir()));
    var c: vec3f = albedo*(vec3f(0.231,0.271,0.121)+vec3f(2.71,2.41,0.713)*key*l);
    c += vec3f(1.171,1.071,0.371)*l*pow(sat(dot(reflect(ray,normal),sunDir())),27.0);
    return vec4f(c*(0.51+0.49*smoothstep(0.0,0.061,p.y)),nearest);
}

fn lilyCenter(k: i32) -> vec3f {
    var p: vec3f = vec3f(-2.681,0.011,0.707);
    if (k==1) { p = vec3f(-2.091,0.011,3.171); }
    if (k==2) { p = vec3f(1.31,0.011,10.71); }
    if (k==3) { p = vec3f(-1.61,0.011,6.19); }
    if (k==4) { p = vec3f(-2.541,0.017,1.371); }
    return p+vec3f(0.011*cos(season()+p.z),0.007*sin(season()*3.0+p.x),0.021*cos(season()*2.0+p.z));
}
fn lotus(hit: vec4f, eye: vec3f, ray: vec3f) -> vec4f {
    var depth: f32 = hit.w;
    var color: vec3f = hit.rgb;
    for (var i: i32 = 0; i<5; i++) {
        var center: vec3f = lilyCenter(i);
        var o: vec3f = eye-center;
        var t: f32 = -dot(o,ray);
        var mid: vec3f = o+t*ray;
        if (t<0.0 || t-0.137>depth || dot(mid,mid)>0.019) { continue; }
        var h: vec3f = (o+t*ray-vec3f(0.0,0.019,0.0))/vec3f(0.024,0.019,0.024);
        var d: vec3f = ray/vec3f(0.024,0.019,0.024);
        var id: f32 = f32(i);
        var k: f32 = -dot(h,d)/dot(d,d);
        var core: vec3f = h+k*d;
        var disc: f32 = 1.0-dot(core,core);
        if (disc>0.0 && t+k<depth) {
            depth = t+k-sqrt(disc/dot(d,d));
            color = vec3f(0.719,0.371,0.051)*(0.91+0.49*hashCell(floor(core.xy*31.0)));
        }
        for (var j: i32 = 0; j<17; j++) {
            var az: f32 = 2.399963*f32(j)+id+0.091*sin(season()+id);
            var a: f32 = 0.271+0.057*f32(j)+0.113*sin(1.37*f32(j)+id+season()*2.0);
            var axis: vec3f = vec3f(cos(az)*cos(a),sin(a),sin(az)*cos(a));
            var side: vec3f = vec3f(-sin(az),0.0,cos(az));
            var n: vec3f = cross(side,axis);
            var r: f32 = dot(n,ray);
            if (abs(r)<0.00001) { continue; }
            var dist: f32 = (0.003-dot(o,n))/r;
            if (dist>=depth || dist<=0.01) { continue; }
            var p: vec3f = o+dist*ray;
            var u: f32 = dot(p,axis)/0.113;
            var v: f32 = dot(p,side)/0.029;
            var b: f32 = v*v+sq(2.0*u-1.0);
            if (b>1.0 || u<0.091) { continue; }
            depth = dist;
            var normal: vec3f = normalize(n+side*v*0.69-axis*(u-0.71));
            var l: f32 = abs(dot(normal,sunDir()));
            var c: vec3f = mix(vec3f(0.791,0.311,0.061),vec3f(1.39,1.31,1.093),smoothstep(0.13,0.59,u));
            color = c*(0.121+0.171*l+u*(0.411+0.671*l)+0.071*sin(41.1*v));
        }
    }
    return vec4f(color,depth);
}
fn pondLeaf(water: vec3f, q: vec2f, ray: vec3f) -> vec3f {
    for (var k: i32 = 0; k < 5; k++) {
        var d: vec2f = (q-lilyCenter(k).xz)/vec2f(0.183,0.141);
        var r: f32 = length(d);
        if (r<1.0) {
            var a: f32 = atan2(d.y,d.x);
            var veins: f32 = grid(a*2.546479,0.041,0.029);
            var wet: f32 = bark(q*3.71).y;
            return vec3f(0.061,0.11,0.007)*(wet+veins*0.31+0.49)*r+water*wet*0.11+vec3f(0.23,0.31,0.041)*smoothstep(0.93,1.0,r);
        }
    }
    var st: vec2f = q*2.371;
    var tile: vec2f = floor(st);
    var a: f32 = hashCell(tile);
    var b: f32 = hashCell(tile+vec2f(3.0,29.0));
    if (abs(q.x)<1.191+0.89*b && a<0.939) { return water; }
    var size: f32 = 0.317+0.103*a;
    var t: f32 = season();
    var uv: vec2f = (fract(st)-vec2f(0.5)+0.071*vec2f(sin(t+17.0*a),cos(t+31.0*b)))/size;
    var r: f32 = length(uv);
    var phi: f32 = atan2(uv.y,uv.x)+b*6.283185;
    var edge: f32 = 0.959+0.019*sin(11.0*phi)+0.019*cos(19.0*phi);
    if (r>edge || abs(sin(0.5*phi))<0.089*r) { return water; }
    var vein: f32 = grid(phi*2.864789,0.023,0.017);
    var info: vec4f = bark(q*3.91);
    var bead: f32 = smoothstep(0.69,0.731,info.y+0.091*info.w);
    var c: vec3f = mix(vec3f(0.037,0.059,0.011),vec3f(0.191,0.271,0.017),0.51*a+0.71*info.x);
    var l: f32 = 0.31+1.11*shadow(vec3f(q.x,0.0,q.y));
    c *= (l+vein*0.241)*(0.47+1.11*info.y);
    c += mix(vec3f(0.129,0.19,0.051),water,0.761)*(0.131+0.37*bead);
    c += vec3f(1.21,0.971,0.731)*sq(info.w)*bead*l;
    var cup: vec3f = normalize(vec3f(-uv.x*r,2.61,-uv.y*r));
    var dew: f32 = pow(sat(dot(reflect(ray,cup),sunDir())),63.0);
    return c+vec3f(0.317,0.417,0.081)*smoothstep(0.951,1.0,r/edge)+vec3f(1.33,1.071,0.61)*dew*l;
}

fn lightPath(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    var sun: vec3f = sunDir();
    var beam: f32 = sat(dot(ray,sun));
    var distanceTo: f32 = hit.w;
    var start: f32 = 0.0;
    if (eye.y<0.0) { start = min(distanceTo,-eye.y/max(ray.y,0.00001)); }
    var len: f32 = distanceTo-start;
    var l: f32 = 0.0;
    var taps: i32 = 10;
    if (eye.y<0.0) { taps = 6; }
    for (var j: i32 = 0; j < taps; j++) {
        var u: f32 = start+len*(f32(j)+0.5)/f32(taps);
        var p: vec3f = eye+u*ray;
        var w: vec2f = p.xz-sun.xz*(p.y/sun.y);
        var slash: f32 = bell((w.x+2.83)*3.7)*bell((w.y-1.511)*2.61);
        slash += 0.91*bell((w.x-1.147)*1.69)*bell((w.y-6.73)*1.79);
        slash += 0.67*bell((w.x+0.271)*4.1)*bell((w.y-14.11)*0.91);
        var shaft: f32 = bell((w.y-2.11)*2.29)+0.631*bell((w.y-5.131)*1.71)+0.391*bell((w.y-14.3)*1.1);
        l += shadow(p)*(0.47+3.71*shaft)+slash*5.13;
    }
    var mist: f32 = 1.0-exp(-len*(0.017+0.017*uniforms.steam));
    var haze: vec3f = vec3f(0.81,0.697,0.231)*(0.271+1.31*pow(beam,13.0+11.0*uniforms.focus));
    var glow: f32 = 0.51*pow(beam,491.0+671.0*uniforms.focus)+2.11*pow(beam,5917.0);
    return mix(hit.rgb,haze*(0.119+l*1.377/f32(taps)),mist)+vec3f(2.91,1.79,0.619)*glow*mist;
}
fn river(q: vec2f) -> f32 {
    var t: f32 = season();
    var s: vec2f = vec2f(cos(t),sin(t));
    var a: f32 = noise2(q*vec2f(6.91,19.11)+s*1.71);
    var b: f32 = noise2(q*vec2f(1.97,7.01)-s*1.011);
    return a*0.34+b+0.17*sin(71.0*q.y+9.11*q.x+a*2.1+t*7.0);
}
fn sight(eye: vec3f, ray: vec3f) -> vec4f {
    var hit: vec4f = shell(eye,ray);
    hit = posts(hit,eye,ray);
    hit = balustrade(hit,eye,ray);
    return hit;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var d: f32 = eye.y/max(0.000001,-ray.y);
    var raw: vec4f = textureLoad(arcadeTex,vec2i(uv*vec2f(textureDimensions(arcadeTex,0))),0);
    raw.w = min(raw.w,d);
    var hit: vec4f = fern(ancient(raw,eye,ray),eye,ray);
    hit = lotus(hit,eye,ray);
    if (d>hit.w) { return vec4f(lightPath(eye,ray,hit),hit.w); }
    var p: vec3f = eye+d*ray;
    var q: vec2f = p.xz;
    var l: f32 = river(q);
    var e: vec2f = vec2f(0.013,0.0);
    var grad: vec2f = vec2f(l-river(q+e),l-river(q+e.yx));
    var r: vec3f = reflect(ray,normalize(vec3f(grad.x*uniforms.ripple,4.7+0.41*d,grad.y*uniforms.ripple)));
    r.y = max(0.0001,r.y);
    r.z = max(0.013,r.z);
    r = normalize(r);
    // Anchor the reflected ray at the wet surface. Limit motion of the
    // virtual eye to the margin reserved by the reflected foliage bins.
    var flatRay: vec3f = vec3f(ray.x,-ray.y,ray.z);
    var shift: f32 = length(r-flatRay)*d;
    r = normalize(mix(flatRay,r,min(1.0,0.047/max(0.00001,shift))));
    var virtualEye: vec3f = p-d*r;
    var reflected: vec4f = fern(ancient(sight(virtualEye,r),virtualEye,r),virtualEye,r);
    reflected = lotus(reflected,virtualEye,r);
    var f: f32 = 0.149+0.83*pow(sat(1.0+ray.y),3.51);
    var color: vec3f = mix(vec3f(0.019,0.039,0.011)*(l+0.3),lightPath(virtualEye,r,reflected),f);
    return vec4f(pondLeaf(color,q,ray),d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
