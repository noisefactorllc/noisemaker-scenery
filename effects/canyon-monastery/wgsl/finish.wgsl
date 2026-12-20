// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    lamps: f32,
    sunlight: f32,
    haze: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;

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

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 4.17*uniforms.approach-2.577;
    return vec3f(-1.297+0.571*(uniforms.travel-0.5)-0.307*z+0.131*sin(2.0*t),1.701+0.671*uniforms.altitude+0.056*sin(8.0*t),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.67,1.49,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.241);
    p = turn(p,0.019*sin(2.0*t)-0.016*cos(t));
    var yz: vec2f = turn(vec2f(p.y,0.949-0.316*tall),0.017+0.121*(0.5-uniforms.altitude)+0.043*cos(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.131-0.134*(uniforms.travel-0.5)-0.219*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = f32(k)*2.45+1.5;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.47+0.027*z;
        var flow: vec2f = (p-(vec2f(0.73*sin(t+z),0.39*cos(2.0*t+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.65;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.00089*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0027+0.004*id+blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(1.783,0.591,0.071)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes;
}

fn faceX(z: f32) -> f32 { return 4.331-0.307*z; }
fn keyLight() -> vec3f { return normalize(vec3f(-0.761,0.441,0.681)); }

fn kernel(f: f32) -> vec4f {
    var g: f32 = 1.0-f;
    return vec4f(-0.5*f*g*g, g*(1.0+f*(1.0-1.5*f)), f*(1.0+g*(1.0-1.5*g)), -0.5*g*f*f);
}
fn reconstruct(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var p: vec2f = uv*vec2f(size)-vec2f(0.5);
    var base: vec2i = vec2i(floor(p));
    var wx: vec4f = kernel(fract(p.x));
    var wy: vec4f = kernel(fract(p.y));
    var v: vec3f = vec3f(0.0);
    var hi: vec3f = vec3f(0.0);
    var lo: vec3f = vec3f(100.0);
    for (var j: i32 = 0; j < 4; j++) {
        for (var i: i32 = 0; i < 4; i++) {
            var pos: vec2i = clamp(base+vec2i(i-1,j-1),vec2i(0),size-vec2i(1));
            var c: vec3f = textureLoad(worldTex,pos,0).rgb;
            if (i > 0 && i < 3 && j > 0 && j < 3) {
                lo = min(lo,c);
                hi = max(hi,c);
            }
            v += c*wx[i]*wy[j];
        }
    }
    var z: f32 = textureLoad(worldTex,clamp(vec2i(p+vec2f(0.5)),vec2i(0),size-vec2i(1)),0).a;
    return vec4f(clamp(v,lo,hi),z);
}

fn scree(eye: vec3f, ray: vec3f, background: vec4f, t: f32) -> vec4f {
    if (ray.y > 0.036 || ray.x < -0.71 || ray.x > 0.83) { return background; }
    var result: vec4f = background;
    var ground: vec3f = eye+ray*background.a;
    var occlusion: f32 = 1.0;
    var visible: f32 = 1.0;
    for (var i: i32 = 0; i < 15; i++) {
        var id: f32 = f32(i);
        var seed: f32 = hashCell(vec2f(id,13.0));
        var rand: f32 = hashCell(vec2f(id,27.0));
        var z: f32 = 1.82+0.64*id+0.411*rand;
        var h: f32 = clamp(floor((z-4.617)/0.483),0.0,6.0)*0.149;
        var edge: f32 = -3.651-0.419*rand+0.361*seed;
        var x: f32 = faceX(z)+edge-0.071;
        var r: f32 = 0.131+0.279*seed;
        if (i == 2 || i == 6) { r = 0.531; x -= 0.311; }
        if (i == 0) { r = 0.59; }
        var center: vec3f = vec3f(x,h-0.211*r,z);
        var rel: vec3f = ground-center;
        var radial: vec3f = rel-dot(rel,keyLight())*keyLight();
        var shadeMask: f32 = smoothstep(-0.17,0.13,-dot(rel,keyLight()));
        var castShade: f32 = (1.0-smoothstep(0.513,1.36,dot(radial,radial)/(r*r)))*shadeMask;
        occlusion = min(occlusion,1.0-0.631*castShade);
        var nearZ: f32 = center.z-eye.z;
        if (nearZ < -r || nearZ > result.a*ray.z+1.7) { continue; }
        var delta: vec3f = eye+ray*nearZ/max(0.04,ray.z)-center;
        if (abs(delta.x) > 2.86*r || abs(delta.y) > 0.97+1.69*r) { continue; }
        var origin: vec3f = eye-center;
        var a: f32 = (rand-0.5)*1.71;
        var q: vec3f = vec3f(turn(origin.xy,a),origin.z);
        var v: vec3f = vec3f(turn(ray.xy,a),ray.z);
        var width: vec3f = vec3f(0.911,0.491+0.371*rand,1.231)*r;
        // Chamfered blocks, split at a second oblique fracture plane.
        var inv: vec3f = sign(v)/max(abs(v),vec3f(0.000001));
        var b: vec3f = -q*inv;
        var e: vec3f = abs(inv)*width;
        var f: vec3f = b-e;
        var g: vec3f = b+e;
        var lo: f32 = max(f.x,max(f.y,f.z));
        var hi: f32 = min(g.x,min(g.y,g.z));
        if (hi >= lo && lo > 0.0 && lo < result.a) {
            var norm: vec3f = vec3f(0.0,0.0,-sign(v.z));
            if (lo == f.x) { norm = vec3f(-sign(v.x),0.0,0.0); }
            else if (lo == f.y) { norm = vec3f(0.0,-sign(v.y),0.0); }
            for (var j: i32 = 0; j < 4; j++) {
                var l: f32 = 1.571*f32(j)+seed;
                var axis: vec3f = normalize(vec3f(cos(l),0.911,sin(l)));
                var den: f32 = dot(axis,v);
                var cut: f32 = (r*(0.67+0.211*rand)-dot(axis,q))/(den+0.000001);
                if (den < 0.0 && cut > lo) { lo = cut; norm = axis; }
                if (den > 0.0) { hi = min(hi,cut); }
            }
            if (hi >= lo && lo < result.a) {
                var p: vec3f = eye+ray*lo;
                var uv: vec2f = vec2f(p.x+0.711*p.z,p.y+0.271*p.z);
                var k: f32 = fbm(uv*vec2f(7.61,24.71));
                var du: f32 = noise2(uv*171.711);
                var n: vec3f = normalize(vec3f(turn(norm.xy,-a),norm.z)+vec3f(k-0.5,du-0.5,0.0)*0.611);
                var ao: f32 = smoothstep(-0.217,0.21,p.y-h);
                var lit: f32 = sat(dot(n,keyLight()));
                var albedo: vec3f = mix(vec3f(0.091,0.021,0.013),vec3f(0.83,0.451,0.291),smoothstep(0.161,0.87,k+0.231*(du-0.5)));
                var col: vec3f = albedo*(vec3f(0.461,0.253,0.241)+vec3f(2.16,1.13,0.611)*lit*uniforms.sunlight)*(0.62+0.38*ao);
                result = vec4f(col,lo);
                visible = 0.0;
            }
        }
    }
    var solid: vec3f = result.rgb-visible*(1.0-occlusion)*background.rgb;
    // Back to front, after all opaque intersections are known.
    for (var i: i32 = 14; i >= 0; i--) {
        var id: f32 = f32(i);
        var seed: f32 = hashCell(vec2f(id,13.0));
        var rand: f32 = hashCell(vec2f(id,27.0));
        var z: f32 = 1.82+0.64*id+0.411*rand;
        var h: f32 = clamp(floor((z-4.617)/0.483),0.0,6.0)*0.149;
        var edge: f32 = -3.651-0.419*rand+0.361*seed;
        var x: f32 = faceX(z)+edge-0.071;
        var r: f32 = 0.131+0.279*seed;
        if (i == 2 || i == 6) { r = 0.531; x -= 0.311; }
        if (i == 0) { r = 0.59; }
        var center: vec3f = vec3f(x,h-0.211*r,z);
        var nearZ: f32 = center.z-eye.z;
        if (nearZ <= 0.0 || nearZ >= result.a*ray.z) { continue; }
        var delta: vec3f = eye+ray*nearZ/max(0.04,ray.z)-center;
        if (abs(delta.x) > 0.931+0.711*r || abs(delta.y) > 0.97+1.69*r) { continue; }
        var stalk: f32 = nearZ/max(0.04,ray.z);
        if (stalk > 0.071 && stalk < result.a && delta.y > 0.051 && delta.y < 0.881) {
            var root: vec2f = delta.xy-vec2f(0.719*r+0.161,0.051);
            var s: f32 = root.x/max(0.091,root.y)-0.171*root.y*sin(t*2.0+id);
            var stem: f32 = floor(14.0*s);
            var lengthY: f32 = (0.191+0.291*hashCell(vec2f(stem,id)))*bell(0.981*s);
            var d: f32 = abs(fract(14.0*s)-0.5)*max(0.091,root.y);
            var blade: f32 = (1.0-smoothstep(0.014,0.037+0.009*stalk,d))*(1.0-smoothstep(lengthY-0.041,lengthY,root.y));
            var hay: vec3f = mix(vec3f(0.119,0.039,0.007),vec3f(1.31,0.671,0.237),sat(root.y*1.43));
            solid = mix(solid,hay,0.89*blade);
        }
    }
    return vec4f(solid,result.a);
}
// Swifts bank on different thermals. Project each pair of tapered,
// articulated wings through the same ray as the terrain.
fn flock(eye: vec3f, ray: vec3f, scene: vec4f, t: f32) -> vec3f {
    if (ray.y < -0.061 || ray.x > 0.043 || scene.a < 14.0) { return scene.rgb; }
    var m: f32 = 0.0;
    for (var i: i32 = 0; i < 23; i++) {
        var k: f32 = f32(i);
        var id: f32 = hashCell(vec2f(k,34.0));
        var phase: f32 = t+1.93*id+0.097*k;
        var z: f32 = 26.13+6.11*sin(phase)+9.031*id;
        var pos: vec3f = vec3f(-13.17+4.73*cos(phase)+2.631*cos(3.61*k),9.51+2.31*sin(2.0*phase+1.21*k)+1.71*cos(0.71*k),z);
        var d: f32 = (z-eye.z)/max(ray.z,0.05);
        if (d > scene.a) { continue; }
        var q: vec2f = (eye+ray*d-pos).xy;
        if (dot(q,q) > 0.751) { continue; }
        q = turn(q,sin(phase+k)*0.941)/(0.69+0.371*id);
        var u: f32 = abs(q.x)*2.137;
        var flap: f32 = 0.19*sin(8.0*t+6.21*id);
        var wing: f32 = abs(q.y-u*(flap+0.24-0.24*u))-0.057*(1.0-u);
        var hull: f32 = length(vec2f(q.x*1.87,q.y))-0.096;
        var aa: f32 = d/max(uniforms.resolution.y,120.0);
        var body: f32 = min(hull,max(wing,u-1.0));
        m = max(m,1.0-smoothstep(-aa,aa,body));
    }
    return mix(scene.rgb,vec3f(0.059,0.031,0.049),m);
}
fn draw(uv: vec2f) -> vec4f {
    var field: vec4f = reconstruct(uv);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = tau();
    var layer: vec4f = scree(eye,ray,field,t);
    var c: vec3f = flock(eye,ray,layer,t);
    var radiance: vec3f = c+scatter(eye,ray,layer.a,t);
    var grain: f32 = (hashCell(floor(uv*uniforms.resolution))-0.5)*0.016;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
