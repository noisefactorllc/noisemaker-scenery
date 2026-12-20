// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    icebergs: f32,
    glacierBlue: f32,
    ripples: f32,
    twilight: f32,
    warmth: f32,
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

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }

// Elevation is stored as projected slope along each bearing. Dark bands
// follow the displaced drainage coordinates, splitting around the peaks.
fn relief(u: f32, v: f32) -> vec3f {
    var az: f32 = u+0.011*sin(phase())/(0.51+v);
    var q: vec2f = vec2f(az*(1.19+0.61*v)+0.33,v+0.127*az);
    var ridge: f32 = fbm(q*vec2f(3.1,6.97));
    var cut: f32 = fbm(q*vec2f(13.07,26.3));
    var moraine: f32 = fbm(q*vec2f(73.61,46.71));
    var peak: f32 = 1.0-abs(2.0*ridge-1.0);
    var rib: f32 = 1.0-abs(2.0*cut-1.0);
    var height: f32 = 0.0001+0.055*v+0.019*(ridge-0.5)+0.007*(cut-0.5)+0.002*(moraine-0.5);
    var massif: f32 = 0.029*bell((az+0.631)*5.61)+0.009*bell((az-0.509)*5.89);
    var warp: f32 = (cut-0.51)*0.043+0.013*(moraine-0.5);
    var horn: f32 = sat(1.0-4.41*abs(az+0.524+warp)-2.12*abs(v-0.377));
    var saddle: f32 = sat(1.0-6.23*abs(az+0.419+warp)-3.361*abs(v-0.329));
    horn = max(horn,0.913*saddle);
    var cape: f32 = sat(1.0-9.713*abs(az-0.739)-4.13*abs(v-0.137));
    var island: f32 = sat(1.0-8.713*abs(az+0.026+warp)-4.69*abs(v-0.781));
    var reef: f32 = sat(1.0-6.713*abs(az-0.36+warp)-3.77*abs(v-0.863));
    var notch: f32 = max(island,reef);
    var black: f32 = 0.089*horn+0.123*cape+0.039*notch;
    height += 0.007*sin(13.41*az+v*5.371)*sin(4.37*v);
    height += smoothstep(0.71,0.947,v)*(0.004+0.013*ridge);
    var base: f32 = min(0.0,(v-0.046)*0.39);
    height += black*(0.34+0.311*ridge+0.19*rib+0.183*cut)+base;
    height += 0.008*bell((v-0.171)*11.0)*(1.0-0.57*cut-0.339*ridge);
    height += smoothstep(0.63,0.83,v)*(-0.0041+massif+0.006*(peak-0.761)+0.003*(moraine-0.59));
    var line: f32 = 14.9*v+16.1*az+2.81*sin(9.19*az+2.51*v)+2.31*ridge+0.71*cut;
    var striation: f32 = smoothstep(0.471,0.989,cos(line));
    var tongue: f32 = smoothstep(-0.53,-0.308,az)*(1.0-smoothstep(0.53,0.71,v));
    var smoothIce: f32 = 0.611-0.471*striation+0.213*(rib-0.47);
    var settle: f32 = smoothstep(0.051,0.079,height+0.026*(moraine-0.5))*smoothstep(0.489,0.771,v);
    var cover: f32 = 1.0-smoothstep(0.012,0.032,black+0.027*(ridge-0.53)+0.037*(cut-0.5));
    var snow: f32 = mix(0.083+0.719*settle,smoothIce,sat(0.93*tongue+0.27))*cover;
    snow = mix(snow,smoothIce,sat(0.759+0.16*cut-4.19*v)*(1.0-horn));
    snow += 0.083*ridge;
    return vec3f(height,snow,0.29*peak+0.831*moraine+0.27*cut);
}
fn draw(pixel: vec2f) -> vec4f {
    var x: f32 = (pixel.x/1440.0-0.5)*2.24;
    var y: f32 = pixel.y/112.0;
    var column: vec3f = relief(x,y);
    return vec4f(column,relief(x+2.24/1440.0,y).x-column.x);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
