// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    eruption: f32,
    wind: f32,
    charge: f32,
    river: f32,
    shimmer: f32,
    embers: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var sceneTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(p: vec2f) -> f32 {
    var q: vec2f = p;
    var a: f32 = 0.52;
    var h: f32 = 0.0;
    for (var i: i32 = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2f(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2f(3.75);
        a *= 0.5;
    }
    return h;
}

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn film(c: vec3f) -> vec3f {
    var x: vec3f = max(c,vec3f(0.0));
    var mapped: vec3f = x*(x*2.51+vec3f(0.03))/(x*(2.43*x+vec3f(0.59))+vec3f(0.14));
    return sqrt(clamp(mapped,vec3f(0.0),vec3f(1.0)));
}

fn summit(pixel: vec2f) -> vec2f {
    return view(pixel)/(0.85+0.34*uniforms.approach)+vec2f(0.51*(uniforms.travel-0.5),0.17*(uniforms.altitude-0.5)+0.065);
}
fn blast(t: f32) -> f32 {
    return 0.31+0.39*uniforms.eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = summit(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var c: vec3f = textureLoad(sceneTex,vec2i(pixel),0).rgb;
    // Broken crust and an open river in the near field.
    var v: vec2f = p+vec2f(0.63*(uniforms.travel-0.5),0.286+0.089*(uniforms.altitude-0.5));
    var shelf: f32 = fbm(vec2f(v.x*7.1,3.18));
    var lip: f32 = v.y-0.146*abs(v.x)-0.16*(shelf-0.5)-0.029*(fbm(vec2f(v.x*68.0,0.0))-0.5);
    if (lip<scaleView()) {
        var depth: f32 = 1.0/(1.0+max(-0.21,v.y*-2.6));
        var bed: vec2f = vec2f(v.x*12.0,v.y*29.0)*depth;
        var basaltN: f32 = fbm(bed*3.47);
        var chip: f32 = fbm(bed*vec2f(5.1,13.4));
        var side: f32 = fbm(bed*3.47+vec2f(0.047,0.163));
        var bevel: f32 = sat(5.7*(side-basaltN)+0.117);
        var track: f32 = v.x-0.093-0.158*sin(13.0*v.y+0.173*sin(t));
        var cut: f32 = abs(track)-0.141*uniforms.river+0.231*(basaltN-0.53);
        // Transport the crust along the thalweg. Wrap its cell indices
        // downstream without reversing the current as the camera returns.
        var speed: f32 = 4.0*fract(uniforms.time);
        var transport: vec2f = vec2f(track*15.3,24.0*v.y+speed);
        var fold: f32 = 0.48*cos(transport.y*3.14159265+6.2*track+1.6*basaltN);
        var w: f32 = 0.32*fbm(bed+unit(t*2.0))+0.24*fold+0.394;
        var pour: f32 = sq(0.5+0.5*sin(24.0*v.y+3.0*t+2.34*basaltN));
        var hot: f32 = smoothstep(0.354,0.771,w+0.247*basaltN);
        // Cellular rafts of crust expose incandescent boundaries.
        var u: vec2f = transport+vec2f(0.51*fold+basaltN*0.69,0.66*basaltN+0.31*chip);
        u.y += 0.21*sin(13.0*track+1.7*fold);
        var local: vec2f = fract(u);
        var first: f32 = 9.0;
        var second: f32 = 9.0;
        for (var k: i32 = 0; k<9; k++) {
            var j: f32 = f32(k);
            var b: vec2f = vec2f(j-3.0*floor(j/3.0),floor(j/3.0))-vec2f(1.0);
            var id: vec2f = floor(u)+b;
            id.y = 4.0*fract(id.y*0.25);
            var delta: vec2f = b+vec2f(0.07)+0.86*vec2f(hashCell(id),hashCell(id+vec2f(0.0,239.0)))-local;
            var d: f32 = dot(delta,delta);
            second = min(second,max(first,d));
            first = min(first,d);
        }
        var face: f32 = sqrt(second)-sqrt(first);
        var fracture: f32 = glow(face,0.011+0.048*hot)*smoothstep(0.26,0.71,w+0.33*uniforms.river);
        var core: f32 = ink(cut,0.019)*sq(hot)*smoothstep(0.0,0.1,0.587-basaltN);
        var ground: vec3f = vec3f(0.014,0.015,0.018)*sq(basaltN)*(0.29+1.85*bevel);
        ground += vec3f(0.39,0.048,0.006)*glow(lip,0.033)*sq(bevel)*(0.1+1.81*chip);
        ground += vec3f(0.63,0.061,0.001)*ink(cut,0.061)*hot*(0.19+bevel);
        var plates: f32 = fracture*smoothstep(0.38,0.71,chip+0.19*bevel)*smoothstep(0.01,0.09,-lip);
        ground += vec3f(1.92,0.249,0.003)*core+vec3f(1.28,0.11,0.001)*plates*(0.103+ink(cut,0.093));
        var flow: f32 = ink(cut,0.038)*smoothstep(0.036,0.111,-lip);
        var crust: f32 = smoothstep(0.041,0.249,face-0.157*chip+0.047*pour);
        ground *= 1.0-0.946*crust*flow;
        ground += vec3f(2.4,0.428,0.013)*fracture*flow*(0.33+0.97*pour);
        ground += vec3f(1.73,0.154,0.002)*flow*(1.0-crust)*sq(pour)*hot;
        c = mix(c,ground,ink(lip,scaleView()));
    }
    for (var j: i32 = 0; j<8; j++) {
        var k: f32 = f32(j);
        var s: f32 = 3.1+1.87*k;
        var q: vec2f = spin(p,-0.45+uniforms.wind)*s+vec2f(0.34*k*uniforms.travel,-fract(uniforms.time)*(3.0+floor(k/4.0)*3.0))+0.43*unit(t*2.0+k);
        var id: vec2f = floor(q);
        var r: f32 = hashCell(vec2f(id.x+31.0*k,3.0*fract(id.y/3.0)+0.15));
        var d: vec2f = fract(q)-vec2f(0.5+0.21*sin(83.0*r),0.43+0.24*cos(55.0*r));
        var a: f32 = 0.004+0.022*sq(1.0-k/8.0);
        var wobble: f32 = 0.033*sin(t*(3.0+k)+r*64.0);
        d.x += wobble;
        var spinRate: f32 = 4.0+floor(r*8.0);
        var fleck: vec2f = spin(d,t*spinRate+71.0*r);
        var core: f32 = length(fleck*vec2f(1.49,0.69));
        var bright: f32 = (0.72*glow(core,a*0.7)+0.39*glow(length(d),1.77*a))*ink(length(d)-0.17,0.051);
        if (k<2.0) {
            var chip: f32 = ink(core-a*(0.51+0.14*sin(8.0*t+r)),0.64*a);
            c *= 1.0-chip*(0.35+0.48*r);
            bright += 0.48*glow(core-a,0.29*a);
        }
        c += vec3f(2.6,0.38,0.019)*uniforms.embers*sq(sq(r))*bright*(0.51+0.48*sin(4.0*t+51.0*r));
    }
    return vec4f(film(c*1.21),1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
