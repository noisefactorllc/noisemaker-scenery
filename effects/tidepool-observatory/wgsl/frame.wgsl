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

fn tauTime() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn draw(pixel: vec2f) -> vec4f {
    var k: f32 = floor(pixel.y);
    var t: f32 = tauTime();
    var s: f32 = t+3.117*uniforms.revolve;
    var heading: f32 = -0.417;
    var grade: f32 = 0.597;
    var r: f32 = 1.697-0.131*k;
    var height: f32 = 0.041+0.059*(1.0-step(0.5,k));
    var thickness: f32 = 0.057;
    if (k==1.0) { heading = -1.219+0.39*cos(s); grade = 0.671+0.319*sin(s); }
    if (k==2.0) { heading = 0.733+0.271*sin(s); grade = 1.191+0.191*cos(s); }
    if (k==3.0) { heading = -0.79+0.519*sin(s); grade = -0.817+0.671*cos(s); }
    if (k==4.0) { heading = 0.39+0.41*cos(s); grade = 0.711+0.47*sin(2.0*s); }
    if (k==5.0) { heading = 0.617; grade = 0.459+0.341*cos(s); }
    if (k>=4.0) { thickness=0.011; height=0.011; }
    var az: vec3f = vec3f(cos(heading),0.0,-sin(heading));
    var axis: vec3f = vec3f(sin(heading)*cos(grade),sin(grade),cos(heading)*cos(grade));
    var meridian: vec3f = cross(axis,az);
    if (pixel.x<1.0) { return vec4f(az,r); }
    if (pixel.x<2.0) { return vec4f(meridian,thickness); }
    return vec4f(axis,height);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
