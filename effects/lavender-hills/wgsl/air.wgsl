// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    lavender: f32,
    sunlight: f32,
    breeze: f32,
    haze: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var vaporTex: texture_2d<f32>;
@group(0) @binding(3) var mistTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn tile(p: vec2f, count: vec2f) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-count*floor(l/count);
    var b: vec2f = a+vec2f(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}

fn ribbon(z: f32) -> f32 {
    var a: f32 = cp(z);
    return 1.301*sin(a-0.719)+0.173*sin(2.0*a+0.811);
}

fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = fract(uniforms.travel)*24.0;
    var x: f32 = ribbon(z)+0.473+2.791*(uniforms.drift-0.5)+0.161*sin(2.0*t);
    var y: f32 = 1.577+0.976*(uniforms.altitude-0.48)+0.119*cos(cp(z)*2.0)+0.073*sin(t);
    return vec3f(x,y,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.62,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.21*uniforms.resolution.x);
    p = turn(p,0.0057*sin(t*2.0));
    var yz: vec2f = turn(vec2f(p.y,1.046-0.179*tall),0.071+0.071*(uniforms.altitude-0.48)+0.011*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.126-0.151*tall+0.036*sin(t+0.691)+0.113*(uniforms.drift-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn mas() -> vec3f {
    var a: f32 = cp(camera().z);
    return vec3f(6.37,1.285,15.81-1.413*sin(a));
}
fn anchor() -> f32 { return floor(camera().z*32.0); }
fn clouds(p: vec2f) -> vec4f {
    var uv: vec2f = fract(p)*512.0-vec2f(0.5);
    if (min(uv.x,uv.y)>=0.0 && max(uv.x,uv.y)<511.0) { return textureSampleLevel(mistTex,fieldSampler,fract(p),0.0); }
    var a: vec2i = (vec2i(floor(uv))+vec2i(512))%vec2i(512);
    var b: vec2i = (a+vec2i(1))%vec2i(512);
    var x: vec4f = textureLoad(mistTex,a,0);
    var y: vec4f = textureLoad(mistTex,vec2i(b.x,a.y),0);
    var z: vec4f = textureLoad(mistTex,vec2i(a.x,b.y),0);
    var w: vec4f = textureLoad(mistTex,b,0);
    var f: vec2f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}

fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
// Forward scattering around a sunset just beyond the edge of the frame.
fn draw(uv: vec2f) -> vec4f {
    var rd: vec3f = viewRay(uv);
    var light: f32 = 0.58+0.65*uniforms.sunlight;
    var t: f32 = wave();
    var sun: vec3f = normalize(vec3f(-0.866,0.163,0.726));
    var cosine: f32 = sat(dot(rd,sun));
    var g: f32 = 0.68;
    var phase: f32 = (1.0-g*g)/(12.566*pow(max(0.0001,1.0+g*g-2.0*g*cosine),1.5));
    var h: f32 = rd.y/ max(0.35,length(rd.xz));
    var x: f32 = atan2(rd.x,max(0.001,rd.z));
    if (h>0.047) {
        var wind: vec2f = vec2f(0.043*sin(t),0.021*cos(t))*uniforms.breeze;
        var coord: vec2f = vec2f(x,h)*vec2f(0.697,1.471);
        var cirrus: vec4f = clouds(coord*0.813+wind);
        var center: f32 = 0.207+0.044*sin(x*4.341-1.173)+0.019*cos(x*9.3)+0.031*cirrus.w;
        var layer: f32 = bell((h-center)*17.93);
        var mask: f32 = smoothstep(0.091,0.693,cirrus.x*0.73+0.41*cirrus.z)*layer;
        var swollen: f32 = 0.873*bell(length((vec2f(x,h)-vec2f(0.647,0.177)-wind)*vec2f(4.31,17.71)));
        swollen += 0.839*bell(length((vec2f(x,h)-vec2f(-0.331,0.227)-wind)*vec2f(10.13,35.13)));
        mask = max(mask*0.713,swollen);
        if (mask>0.017) {
            var col: vec3f = vec3f(0.0);
            var trans: f32 = 1.0;
            for (var j: i32 = 0; j<10; j++) {
                if (trans<0.0013) { break; }
                var depth: f32 = f32(j)*0.11111;
                var q: vec3f = vec3f(coord+wind+vec2f(0.019*cirrus.w,0.021*cirrus.z),0.233*depth+0.017*cos(t));
                q.x += 0.049*x*depth;
                q.y += 0.049*h*depth;
                var n: vec2f = volumeAt(q);
                var fine: vec2f = volumeAt(q*6.11+vec3f(0.271*n.x,0.113*cirrus.z,0.031*sin(t)));
                var dens: f32 = n.x+0.479*(fine.x-0.5)+0.19*(cirrus.w-0.5);
                var tau: f32 = smoothstep(0.613,0.786,dens+0.411*mask)*mask;
                if (tau>0.001) {
                    var direct: f32 = sat(0.553-0.313*n.y-0.121*fine.y-2.611*(dens-0.517)+0.229*(1.0-mask));
                    var shade: vec3f = mix(vec3f(0.223,0.173,0.271),vec3f(0.636,0.329,0.318),cosine);
                    var scattering: vec3f = mix(shade,vec3f(1.729,0.861,0.459)*light,direct);
                    scattering += vec3f(0.771,0.491,0.316)*phase*light;
                    col += scattering*tau*trans;
                    trans *= 1.0-tau;
                }
            }
            return vec4f(col,trans);
        }
    }
    return vec4f(0.0,0.0,0.0,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
