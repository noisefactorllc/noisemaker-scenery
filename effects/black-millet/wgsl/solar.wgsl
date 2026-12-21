// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    wind: f32,
    ember: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var scatterTex: texture_2d<f32>;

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

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.029*uniforms.wind*sin(2.0*phase+0.64));
    var yz: vec2f = turn(vec2f(film.y,0.946),0.046+0.061*uniforms.approach);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.087*sin(phase+0.48));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn sundir() -> vec3f { return normalize(vec3f(-0.078,0.324,1.0)); }


// Composite the illuminated slices front to back. The integration step
// follows the wind shear, keeping the column continuous under the dolly.
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera()/49.0;
    var sun: vec3f = sundir();
    var t: f32 = tau();
    var disk: f32 = length(ray-sun);
    var through: f32 = 1.0;
    var smoke: vec3f = vec3f(0.0);
    var slope: vec3f = ray/max(ray.z,0.001);
    var dy: f32 = eye.y-slope.y*eye.z-0.068;
    var dx: f32 = eye.x-0.094-slope.x*eye.z-0.54*dy;
    var stepX: f32 = slope.x-0.54*slope.y;
    var left: f32 = dx+0.622*stepX;
    var right: f32 = dx+1.378*stepX;
    if (dy+1.378*slope.y>0.0 && min(left,right)<0.425 && max(left,right)>-0.425) {
        for (var j: i32 = 0; j<64; j++) {
            var z: f32 = 0.616+(f32(j)+0.5)*0.012;
            var p: vec3f = eye+slope*(z-eye.z);
            var height: f32 = p.y-0.068;
            var q: vec2f = vec2f((p.x-0.094-0.54*height)/0.85+0.5,height/0.75);
            if (q.x<=0.004 || q.y<=0.004 || q.x>=0.996 || q.y>=0.996) { continue; }
            var index: vec2f = q*128.0-vec2f(0.5);
            var i: vec2i = vec2i(j%8,j/8)*128+vec2i(index);
            var f: vec2f = fract(index);
            var lo: vec4f = mix(textureLoad(scatterTex,i,0),textureLoad(scatterTex,i+vec2i(1,0),0),f.x);
            var hi: vec4f = mix(textureLoad(scatterTex,i+vec2i(0,1),0),textureLoad(scatterTex,i+vec2i(1),0),f.x);
            var cloud: vec4f = mix(lo,hi,f.y);
            smoke += through*cloud.rgb;
            through *= 1.0-cloud.a;
            if (through<0.006) { break; }
        }
    }
    var wisp: f32 = fbm(ray.xy*5.17+vec2f(cos(t)*0.126,sin(t)*0.219));
    var haze: f32 = fbm(ray.xy*14.1+vec2f(wisp)+vec2f(cos(t),sin(t))*0.443);
    var storm: f32 = smoothstep(0.23,0.94,0.749*wisp+0.46*haze);
    var sky: vec3f = mix(vec3f(0.148,0.154,0.169),vec3f(0.413,0.415,0.424),storm);
    sky += vec3f(1.0,0.876,0.749)*(0.197*exp(-5.91*disk)+0.211*exp(-24.0*disk)+4.64*(1.0-smoothstep(0.026,0.030,disk)));
    sky *= 0.736+0.513*haze;
    return vec4f(smoke+sky*through,through);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
