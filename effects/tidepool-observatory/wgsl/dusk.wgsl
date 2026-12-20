// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    revolve: f32,
    tide: f32,
    basalt: f32,
    rain: f32,
    patina: f32,
    ember: f32,
    storm: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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

fn tauTime() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn solar() -> vec3f { return normalize(vec3f(-0.649,0.057,1.0)); }

// Equirectangular light probe warped toward the horizon and the sea arch.
fn draw(pixel: vec2f) -> vec4f {
    var w: f32 = (pixel.x/1920.0-0.5)*2.0;
    var angle: f32 = w*(1.217+1.92459265*abs(w));
    var v: f32 = pixel.y/576.0;
    var y: f32 = v*(0.371+0.629*v);
    var dir: vec2f = vec2f(sin(angle),cos(angle));
    var t: f32 = tauTime();
    // Blend the reverse azimuth into a continuous profile behind the eye.
    var x: f32 = mix(angle,sin(angle),smoothstep(1.31,2.711,abs(angle)));
    var dusk: f32 = length(dir-normalize(solar().xz));
    var warmth: f32 = bell(dusk*4.113)*bell(11.71*(y-0.049));
    var sky: vec3f = mix(vec3f(0.171,0.271,0.471),vec3f(0.013,0.041,0.117),1.0-exp(-8.91*y));
    sky += vec3f(1.71,0.331,0.049)*warmth;
    var sun: f32 = bell(91.0*length(vec2f(dusk,y-0.057)));
    sky += vec3f(7.1,2.19,0.271)*sun;
    var plane: vec2f = dir/(0.39+1.411*y);
    var flow: vec2f = turn(vec2f(0.291,0.073),t);
    var haze: f32 = fbm(plane*1.73+flow);
    var p: vec2f = plane*vec2f(3.171,7.711)+vec2f(1.119*haze);
    var cloud: f32 = fbm(p*1.371+flow);
    var fine: f32 = fbm(p*5.171+vec2f(1.191*cloud)+flow);
    var tuft: f32 = fbm(p*13.71+vec2f(1.371*fine)+flow);
    fine = 0.711*fine+0.289*tuft;
    var rolls: f32 = 0.41*cloud+0.39*haze+0.2*fine;
    var deck: f32 = 0.371+0.171*uniforms.storm-0.057*bell((y-0.191)*6.11);
    var windowGap: f32 = bell(dusk*6.1)*bell((y-0.061)*43.0);
    var crest: f32 = fbm(vec2f(x*13.71+0.731*haze,y*47.311+1.011*fine)+flow);
    var cover: f32 = smoothstep(deck,deck+0.117,rolls+0.147*crest-0.091*windowGap);
    cover *= 0.93+0.07*tuft;
    cover *= 1.0-smoothstep(0.261,0.43,y);
    var vapor: vec3f = vec3f(0.011,0.027,0.073)*(0.57+0.79*fine);
    vapor += vec3f(0.13,0.191,0.311)*sq(sat(1.79-2.37*rolls))*fine;
    vapor += vec3f(0.179,0.041,0.011)*warmth*sq(fine+0.171);
    sky = mix(sky,vapor,cover);
    sky += vec3f(0.049,0.091,0.171)*sq(crest)*cover;
    sky += vec3f(1.713,0.391,0.011)*windowGap*(1.0-cover)*crest;
    var edge: f32 = smoothstep(0.021,0.17,y);
    var starCell: vec2f = vec2f(w*217.0,v*139.0);
    var seed: f32 = hashCell(floor(starCell));
    var star: vec2f = fract(starCell)-vec2f(0.5);
    sky += vec3f(0.731,0.891,1.17)*smoothstep(0.923,1.0,seed)*exp(-dot(star,star)*151.0)*(1.0-cover)*edge;
    var moon: vec2f = vec2f(x+0.547,y-0.379);
    var lunar: f32 = 1.0-smoothstep(0.019,0.021,length(moon));
    var cut: f32 = smoothstep(0.019,0.021,length(moon-vec2f(0.0031,0.0041)));
    sky += vec3f(7.71,6.319,4.317)*lunar*cut+vec3f(0.041,0.071,0.121)*bell(length(moon)*21.1);
    if (y<0.29) {
        for (var k: i32 = 0; k<3; k++) {
            var layer: f32 = f32(k);
            var ridge: f32 = fbm(dir*vec2f(9.71,5.171)+vec2f(9.171*layer));
            var plate: f32 = smoothstep(-0.491+0.11*layer,0.31+0.171*layer,x);
            var scree: f32 = fbm(dir*91.71+vec2f(1.19*ridge));
            var h: f32 = 0.011+0.039*ridge-0.037*layer+0.131*plate+0.041*scree;
            h *= smoothstep(-0.511+0.19*layer,-0.331+0.33*layer,x);
            if (k==0) {
                h += 0.047*bell((x+0.431)*81.0)+0.039*bell((x+0.333)*17.3);
                var arch: f32 = length(vec2f((x+0.331)*27.0,(y-0.011)*23.0));
                if (arch<0.617+0.219*scree) { continue; }
            }
            var z: f32 = h-y;
            if (z<=0.0) { continue; }
            var rock: f32 = fbm(vec2f(111.0*x+0.79*ridge-29.31*y,17.39*y));
            var cleft: f32 = fbm(vec2f(73.71*x-57.7*y,97.31*y)+vec2f(1.77*rock));
            var c: vec3f = vec3f(0.013,0.037,0.071)*(sq(rock+0.311)+0.117);
            c += vec3f(0.061,0.139,0.113)*rock*bell(z*73.7)*cleft;
            var mist: f32 = bell((z+0.031*haze-0.061)*41.13)*sq(fine);
            c += vec3f(0.047,0.081,0.149)*mist;
            sky = mix(sky,c+vec3f(0.031,0.053,0.111)*(0.91-0.411*layer),smoothstep(0.0,0.00171,z));
        }
    }
    var rim: f32 = smoothstep(2.691,3.117,abs(angle));
    sky = mix(sky,vec3f(0.031,0.071,0.139)*(1.119-0.71*y),rim);
    return vec4f(sky,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
