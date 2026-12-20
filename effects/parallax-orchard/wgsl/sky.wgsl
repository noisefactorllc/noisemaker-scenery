// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    storm: f32,
    curl: f32,
    ferrous: f32,
    sway: f32,
    charge: f32,
    buoyancy: f32,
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

fn sweep() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(d: f32) -> f32 { return exp(-d*d); }
fn west() -> vec3f { return normalize(vec3f(0.279,0.039,1.0)); }

fn summit(dir: vec2f, layer: f32) -> f32 {
    var p: vec2f = dir*(6.711+layer*3.71)+vec2f(13.117*layer);
    var h: f32 = fbm(p);
    var rough: f32 = fbm(p*5.71+vec2f(3.71))*0.49;
    var ridge: f32 = 1.0-abs(2.0*h-1.0);
    var alpine: f32 = fbm(p*9.13+vec2f(0.1,layer));
    var ground: f32 = (0.019+0.019*sq(ridge)+0.029*rough);
    ground += (0.49-abs(alpine-0.49))*0.051;
    var crest: f32 = 0.083*exp(-26.71*abs(dir.x-0.077+layer*0.49))*(0.63+0.97*alpine);
    crest += 0.053*exp(-19.0*abs(dir.x-0.591+layer*0.11))*(0.53+1.11*alpine);
    crest -= 0.045*bell((dir.x-0.261)*12.3);
    return ground+crest-0.021*layer;
}
// The panorama is sampled by the eye, sand and curved metallic surfaces.
// Pack extra rows around the horizon to resolve the afterglow in reflections.
fn draw(pixel: vec2f) -> vec4f {
    var w: f32 = (pixel.x/1728.0-0.5)*2.0;
    var theta: f32 = w*(1.183+1.95859265*abs(w));
    var q: f32 = 2.0*pixel.y/512.0-1.0;
    var h: f32 = q*(0.271+0.729*abs(q));
    var v: vec2f = vec2f(sin(theta),cos(theta));
    var plane: vec2f = v*sqrt(sat(1.0-h*h));
    var t: f32 = sweep();
    var dx: f32 = length(v-normalize(west().xz));
    var light: f32 = 0.51+1.117*uniforms.sunset;
    var amber: f32 = bell(dx*2.53)*bell((h-0.031)*7.71);
    var low: vec3f = vec3f(0.441,0.211,0.331)+light*vec3f(3.49,0.817,0.103)*amber;
    var disc: f32 = length(vec3f(plane.x,h,plane.y)-west());
    low += light*(vec3f(31.11,19.71,6.31)*bell(disc*83.31)+vec3f(4.11,2.11,0.571)*bell(disc*17.1));
    var color: vec3f = low;
    if (h>0.0) {
        var cloud: vec2f = plane/(0.251+1.91*h);
        var cell: vec2f = cloud-vec2f(0.191,0.931);
        var r: f32 = length(cell);
        var p: vec2f = turn(cell,-1.131/(0.191+r)+0.147*cos(t))+vec2f(5.771,2.431);
        var flow: vec2f = turn(vec2f(0.19,0.41),t);
        var gale: f32 = fbm(p*1.371+flow*0.39);
        var warped: vec2f = p*4.931+vec2f(gale*1.371,gale*1.91);
        var vapor: f32 = fbm(warped+flow);
        var fine: f32 = fbm(warped*3.731+vec2f(1.63*vapor)+flow);
        var strata: f32 = fbm(warped*7.711+vec2f(1.371*fine)+flow);
        var contour: f32 = 1.0-abs(2.0*fine-1.0);
        var roll: f32 = 0.47*gale+0.31*vapor+0.22*fine;
        var iris: f32 = length(vec2f((r-0.57)*1.2,cell.x+0.49));
        var gap: f32 = bell(iris*3.17);
        var lightning: f32 = 0.79+0.147*sin(3.0*t)+0.31*pow(sat(0.53+0.471*cos(11.0*t)),9.0);
        var core: f32 = 1.0-smoothstep(0.217,0.719,r);
        var mist: f32 = 0.091+0.331*smoothstep(0.171,0.691,h);
        var density: f32 = sat(0.671*roll+0.291*uniforms.storm+0.21*core-0.183*gap);
        var scatter: f32 = exp(-7.71*(density-0.391));
        var bolt: f32 = lightning*gap*0.591;
        var wash: vec3f = vec3f(0.079,0.071,0.171)*(1.17-0.71*h);
        var silver: vec3f = vec3f(0.217,0.191,0.39)*scatter*(mist+sq(fine));
        var rim: vec3f = vec3f(1.613,1.219,2.231)*bolt*scatter*sq(fine+0.19);
        var detail: f32 = 0.237+0.619*sq(contour)+0.971*sq(strata);
        var cloudColor: vec3f = wash*0.317+(silver+rim)*detail;
        cloudColor += vec3f(0.311,0.249,0.391)*sq(fine)*sq(contour)*(0.49+bolt);
        var under: f32 = bell((h-0.069)*9.47);
        cloudColor += low*under*(0.071+0.39*sq(scatter));
        var lid: f32 = 0.083+0.071*(roll-0.5)+0.011*sin(17.0*v.x+gale*11.31);
        var rain: f32 = fbm(v*vec2f(16.31,11.0)+vec2f(-9.0*h,123.0*h)+flow);
        low *= 0.37+1.61*sq(rain+0.11);
        low += vec3f(2.13,0.49,0.131)*bell((h-0.053)*121.0)*rain;
        cloudColor *= 0.79+0.87*sq(rain);
        var cover: f32 = smoothstep(lid-0.023,lid+0.049,h);
        color = mix(low,cloudColor,cover);
    }
    if (h < 0.217) {
        for (var i: i32 = 0; i<3; i++) {
            var k: f32 = f32(i);
            var ridge: f32 = summit(v,k);
            var depth: f32 = ridge-h;
            if (depth<0.0) { continue; }
            var dir: vec2f = vec2f(v.x*27.71,v.y*15.71+37.19*h);
            var g: f32 = fbm(dir+vec2f(k*11.71));
            var teeth: f32 = noise2(dir*3.71+vec2f(g));
            var flank: f32 = fbm(vec2f(v.x*137.31+131.31*h,11.9*h)+vec2f(3.17*g));
            var ice: f32 = sq(sat(1.0-depth*17.31))*sq(flank+0.19);
            ice += sq(sat(1.0-depth*11.37))*noise2(vec2f(v.x*211.0+111.0*h,g*1.73+7.0*h));
            var rock: vec3f = vec3f(0.073,0.033,0.071)+vec3f(0.251,0.137,0.261)*ice;
            var serration: f32 = pow(sat(flank),3.71)*ice;
            rock *= 0.39+0.711*teeth;
            rock += vec3f(0.21,0.17,0.291)*serration;
            var air: f32 = (0.491-0.157*k)*(1.0-0.491*ice);
            var dust: f32 = smoothstep(0.03,0.09,depth);
            var glow: vec3f = min(low*0.49,vec3f(0.491,0.231,0.217));
            var peak: vec3f = mix(rock,glow,air+0.117*dust);
            color = mix(color,peak,smoothstep(0.0,0.0031,depth));
        }
        var base: f32 = fbm(plane*17.1+vec2f(h*31.3,0.0));
        var sand: vec3f = vec3f(0.017,0.011,0.021)*(0.37+sq(base));
        sand += vec3f(0.47,0.011,0.003)*bell((base-0.71)*81.3)*sq(base);
        if (h<0.039) {
            // A windblown succession of fine ridges below the mountain line.
            var scud: f32 = fbm(v*vec2f(11.4,37.71)+vec2f(2.71*h+0.31*cos(t),127.0*h));
            for (var i: i32 = 0; i<4; i++) {
                var k: f32 = f32(i);
                var slope: f32 = noise2(v*9.71+vec2f(3.791*k,1.711*k));
                var crest: f32 = 0.017*scud+0.057*(slope-0.71)-0.023*k;
                var gap: f32 = crest-h;
                var edge: f32 = smoothstep(0.0,0.004,gap);
                var ash: vec3f = vec3f(0.31,0.147,0.231)*(1.071-0.131*k);
                ash *= 0.37+0.41*scud+0.731*smoothstep(0.0,0.029,gap);
                ash += vec3f(0.53,0.291,0.417)*scud*bell(gap*197.0);
                color = mix(color,ash,edge);
            }
        }
        color = mix(color,sand,smoothstep(0.117,0.193,-h));
    }
    return vec4f(color,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
