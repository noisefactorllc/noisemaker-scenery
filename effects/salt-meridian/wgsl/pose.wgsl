// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fan: f32,
    sunrise: f32,
    luster: f32,
    chop: f32,
    salinity: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// Store the local frame and the surface key once per solid.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var g: f32 = floor(pixel.y/12.0);
    var j: f32 = floor(pixel.y)-g*12.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    // Selenite twins rise from a common foot, then fan away from the vein.
    var row: f32 = floor(g*0.5);
    var scale: f32 = 1.0+row*0.132;
    var z: f32 = 7.2+row*(4.7+0.26*row)+2.65*seed;
    var x: f32 = side*(3.91+z*0.34*seed+0.65*sin(g*1.71));
    if (g == 3.0) { x = -4.9; }
    if (g == 1.0) { x = -3.9; z = 5.91; }
    if (g == 6.0) { x = 6.1; }
    if (row > 2.0) { x = side*max(abs(x),z*(0.15+0.09*seed)+3.7)+0.052*z; }
    var radius: f32 = 0.19+0.56*seed;
    var height: f32 = (2.63+6.7*hashCell(vec2f(g,91.0)))*scale;
    var spread: f32 = j/11.0;
    var lean: f32 = (0.23+uniforms.fan*0.89)*(a-0.53)*spread*2.8;
    var angle: f32 = seed*6.28+j*2.4;
    var width: f32 = radius*scale*(1.14-0.9*spread)*(0.71+a*0.39);
    var lengthY: f32 = height*(1.0-spread*0.8)*(0.68+b*0.38);
    var foot: vec3f = vec3f(x+cos(angle)*spread*scale*2.1,-width-0.3,z+sin(angle)*spread*scale*2.8);
    var direction: vec3f = vec3f(-side*0.094+lean+0.71*(seed-0.5),1.0,0.53*(c-0.5));
    if (g == 1.0 || g == 0.0 || g == 3.0) {
        var nearZ: f32 = 3.86;
        var base: f32 = -3.28;
        if (g == 0.0) { base = 5.81; nearZ = 6.16; }
        if (g == 3.0) { base = -4.3; nearZ = 8.51; }
        width = (0.53+0.32*c)*(1.0-0.86*spread);
        lengthY = (5.43+2.91*a)*(1.0-0.74*spread);
        foot = vec3f(base+cos(angle)*spread*1.61,-width-0.17,nearZ+sin(angle)*spread*1.19);
        direction = vec3f(-side*(0.25+0.12*uniforms.fan)+lean,1.0,0.43*(c-0.5));
    }
    if (row >= 2.0) {
        foot.x = side*(2.01+z*(0.087+0.511*seed))+0.234*z+cos(angle)*spread*scale*1.37;
        lengthY *= 0.65;
        if (row>9.0) {
            foot.z = 21.0+seed*42.0+1.4*cos(angle);
            foot.x = 0.234*foot.z+side*(3.15+(row-10.0)*4.15)+1.8*sin(angle)*spread;
            lengthY = (2.1+4.38*seed)*(1.0-spread*0.81);
            width = (0.25+0.35*c)*(1.1-0.91*spread);
        }
    }
    if (g<4.0 && j>=8.0) {
        lengthY *= 0.23+0.53*a;
        width *= 0.81;
        direction.x -= side*(0.51*c);
        foot.y = -0.07;
    }
    var reach: f32 = max(0.0,(abs(foot.x-0.234*foot.z)-0.042*foot.z-width*1.1)/lengthY);
    direction.x = side*max(direction.x*side,-reach);
    var extent: vec3f = vec3f(width,lengthY*0.5,width*(0.37+c*0.42));
    // Reserve the entire camera corridor, even at full manual dolly.
    // The projected cross section cannot exceed its diagonal. Bound
    // forward lean before normalization so the foot stays still in wind.
    var reserve: f32 = length(extent.xz)+max(0.0,-direction.z)*lengthY;
    foot.z = max(foot.z,3.62+reserve);
    var center: vec3f = foot+normalize(direction)*extent.y;
    var yaw: f32 = angle+0.21*sin(t+seed*7.0)*uniforms.fan;

    var axis: vec3f = normalize(direction);
    var right: vec3f = normalize(cross(axis,vec3f(sin(yaw),0.0,cos(yaw))));
    var front: vec3f = cross(right,axis);
    if (pixel.x < 1.0) { return vec4f(center,key); }
    if (pixel.x < 2.0) { return vec4f(right,extent.x); }
    if (pixel.x < 3.0) { return vec4f(axis,extent.y); }
    return vec4f(front,extent.z);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
