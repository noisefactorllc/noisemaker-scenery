// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    caustics: f32,
    coral: f32,
    clarity: f32,
    surface: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var rootTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }

// Radially competing leaders bifurcate into upward-seeking branchlets.
// Cache rod centers and radii in world space. Adjacent forks share joints.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(floor(pixel.y));
    var base: vec4f = textureLoad(rootTex,vec2i(0,i),0);
    var gene: vec4f = textureLoad(rootTex,vec2i(1,i),0);
    var j: f32 = floor(pixel.x/2.0);
    var stem: f32 = floor(j/8.0);
    var shoot: f32 = j-8.0*stem;
    var id: vec2f = vec2f(f32(i),stem);
    var a: f32 = stem*2.39996+6.28*gene.x;
    var b: f32 = hashCell(id+vec2f(55.0));
    var spoke: vec3f = vec3f(cos(a),0.0,sin(a));
    var fork: vec3f = vec3f(-spoke.z,0.0,spoke.x);
    var up: vec3f = vec3f(-0.29*gene.w,0.86,0.0);
    var spread: f32 = sqrt((stem+0.63)/12.0);
    var h: f32 = (1.0-0.43*spread*spread)*(0.803+0.352*b);
    var brush: f32 = smoothstep(0.36,0.79,gene.z);
    var k: f32 = 1.08-0.32*brush;
    var p0: vec3f = up*0.013;
    var axis: vec3f = spoke*spread*(0.76+0.26*b)*k;
    var p1: vec3f = up*(h*0.47)+axis*0.516+fork*((b-0.5)*0.291);
    p1.y *= 0.58+0.48*b;
    var p2: vec3f = up*(h*0.726)+axis*0.895+fork*(b-0.5)*0.17;
    var p3: vec3f = up*h+axis+vec3f(0.0,0.062+0.158*b,0.0);
    var radius: f32 = (0.043+0.023*brush)*(0.83+0.33*b);
    var pointA: vec3f = p0;
    var pointB: vec3f = p1;
    if (shoot>0.5) {
        pointA = p1;
        pointB = p2;
        radius *= 0.69;
    }
    if (shoot>1.5) {
        pointA = p2;
        pointB = p3;
        radius *= 0.72;
    }
    if (shoot>2.5) {
        var f: f32 = hashCell(vec2f(j,f32(i)+33.0));
        var u: f32 = 1.0-4.0*fract(shoot*0.5);
        pointA = mix(p1,p2,sat((shoot-2.68)*0.25));
        if (shoot<3.5) { pointA = mix(p0,p1,0.653); }
        if (shoot>6.5) { pointA = mix(p2,p3,0.37); }
        pointB = pointA+fork*(0.067+0.181*f)*u*k+spoke*((b-0.31)*0.222)+up*(0.111+0.174*f)+vec3f(0.0,0.101+0.134*b,0.0);
        radius *= 0.72+0.27*f;
    }
    if (gene.z<0.235) {
        // Laminar colonies rest on a fluted peduncle. The scaled radii
        // below denote oblate lobes instead of branches.
        var q: f32 = 0.92+0.079*b+0.113*cos(a+gene.x*6.28);
        pointA = mix(vec3f(0.0),up*0.735,q);
        pointB = pointA+spoke*(0.295+0.215*b)*q;
        pointB.y += 0.042*b;
        radius = 0.365+0.089*b;
        if (stem<0.5) {
            pointA = vec3f(0.0);
            pointB = up*0.63;
            radius = 0.129;
        }
    }
    if (i32(pixel.x)%2==0) { return vec4f(base.xyz+pointA*base.w,radius*base.w); }
    return vec4f(base.xyz+pointB*base.w,(1.0+shoot)/8.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
