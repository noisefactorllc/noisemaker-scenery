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
    runnel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var landTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// The creek crosses the fallen shelf before bending toward the clearing.
fn course(z: f32) -> f32 {
    return 0.125*z+0.043*z*z/(1.0+0.034*z)+0.39*sin(z*0.89-0.6)-0.54;
}

fn floorAt(p: vec2f) -> f32 {
    var pixel: vec2f = clamp(p/0.033+vec2f(206.5,31.5),vec2f(0.0),vec2f(510.999,446.999));
    var i: vec2i = vec2i(floor(pixel));
    var f: vec2f = fract(pixel);
    return mix(mix(textureLoad(landTex,i,0).r,textureLoad(landTex,i+vec2i(1,0),0).r,f.x),
               mix(textureLoad(landTex,i+vec2i(0,1),0).r,textureLoad(landTex,i+vec2i(1,1),0).r,f.x),f.y);
}

// The chord, cross direction and face normal describe a frond in world space.
// Group sprays by their root for coarse culling.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var g: f32 = floor(pixel.y/9.0);
    var j: f32 = floor(pixel.y)-g*9.0;
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var seed: f32 = hashCell(vec2f(g,29.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+31.0));
    var z: f32 = 2.1+floor(g*0.5)*1.09;
    var foot: vec3f = vec3f(course(z)-side*(1.36+0.72*seed),0.42+0.27*seed,z);
    var scale: f32 = 0.38+0.64*seed;
    if (g == 0.0) { foot = vec3f(-1.04,0.49,2.12); scale = 1.17; }
    if (g == 1.0) { foot = vec3f(1.32,0.44,2.14); scale = 1.23; }
    if (g == 2.0) { foot = vec3f(-1.13,0.83,4.88); scale = 1.42; }
    if (g == 3.0) { foot = vec3f(2.07,0.82,3.31); scale = 1.84; }
    var yaw: f32 = -1.03+1.93*b+0.28*sin(j*2.42);
    var sweep: f32 = uniforms.wind*0.093*sin(t*2.0+g*0.86+1.43*a);
    var chord: vec3f = vec3f(side*cos(yaw)*(0.61+0.44*a),1.07-1.44*j/9.0+sweep,sin(yaw));
    var species: f32 = a*0.73;
    if (g >= 16.0) {
        // Sprays on the high boughs and little pendants of lichen.
        var tier: f32 = floor((g-16.0)*0.5);
        var u: f32 = 0.23+0.22*seed+0.38*fract(g*0.5)*2.0;
        if (j < 5.0) { u = a; }
        foot = vec3f(-2.46+3.93*u,2.82+0.51*tier+0.37*sin(u*4.3+tier),4.08+tier*1.75+0.47*sin(u*4.0)+0.046*sin(14.0*u));
        chord = vec3f((b-0.47)*1.92,0.68+0.77*(a-0.45)+sweep,0.72*sin(j*2.41));
        scale = 0.91+seed;
        species = 1.19+0.52*b;
        if (j < 5.0) {
            chord = vec3f(sweep+0.04,-1.0,0.06*cos(j*1.96));
            scale = 0.17+0.52*b;
            species = 2.25+0.61*a;
        }
    }
    if (g >= 22.0) {
        var x: f32 = -0.84-0.81*seed;
        foot = vec3f(x,0.74+0.18*seed,4.9+1.37*(g-22.0));
        chord = vec3f(0.54+0.97*(a-0.51),b+0.17+sweep,0.56*sin(j*2.41));
        scale = 1.07+1.47*b;
        species = 1.14+0.81*a;
    }
    // Twigs reach past the end of the main bough. Their leaves face
    // the light at different angles and obscure the last exposed joints.
    if (g >= 26.0) {
        var tier: f32 = floor((g-26.0)*0.5);
        var u: f32 = 0.68+0.31*a;
        foot = vec3f(-2.46+3.93*u,2.82+0.51*tier+0.37*sin(u*4.3+tier),4.08+tier*1.75+0.47*sin(u*4.0)+0.046*sin(14.0*u));
        chord = vec3f(0.63+0.45*cos(j),0.16+1.18*(b-0.46)+sweep,0.68*sin(j*2.4));
        scale = 0.46+1.05*b;
        species = 1.07+0.82*a;
    }
    if (g < 16.0 || (g >= 22.0 && g < 26.0)) {
        foot.y = floorAt(foot.xz)-0.028;
    }
    var along: vec3f = normalize(chord);
    var crosswise: vec3f = normalize(cross(vec3f(0.11,0.03,1.0),along));
    if (species < 2.0 && crosswise.y < 0.0) { crosswise = -crosswise; }
    crosswise = normalize(crosswise+(0.57*sin(3.1*j+seed)+sweep)*cross(along,crosswise));
    var face: vec3f = normalize(cross(along,crosswise));
    if (pixel.x < 1.0) { return vec4f(foot+0.5*along*scale,species); }
    if (pixel.x < 2.0) { return vec4f(along,0.5*scale); }
    if (pixel.x < 3.0) { return vec4f(crosswise,0.36*scale); }
    return vec4f(face,0.003);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
