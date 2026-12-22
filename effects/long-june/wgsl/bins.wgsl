// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    bloom: f32,
    sunset: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var plantsTex: texture_2d<f32>;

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

fn flank(v: f32) -> f32 { return step(0.0,v)*2.0-1.0; }
fn pathX(z: f32) -> f32 {
    var k: f32 = 0.628318531*z;
    return 0.274*sin(k)+0.084*sin(2.0*k-0.79);
}
fn soilAt(x: f32) -> f32 { return 0.061*x+0.041*abs(x); }
fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = 10.0*fract(uniforms.time)+0.327*(uniforms.approach-0.5);
    return vec3f(0.831*pathX(z)+0.203*(uniforms.travel-0.5)+0.051*sin(t*2.0),0.978+0.267*(uniforms.altitude-0.59)+0.037*sin(t*3.0),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    film = turn(film,0.013*cos(2.0*t+0.5));
    var yz: vec2f = turn(vec2f(film.y,0.954),0.081+0.019*sin(t+0.86));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.103*(uniforms.travel-0.5)-0.021*cos(t)+0.023*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.497,0.119+0.061*uniforms.sunset,1.0)); }
// Slope tiles reject the empty sky and the spaces between stems.
// Clip the projected stalk and the actual curved span of each awn.
fn draw(pixel: vec2f) -> vec4f {
    var layer: i32 = i32(pixel.y)/96;
    var eye: vec3f = camera();
    var lo: vec2f = (floor(pixel)-vec2f(64.0,48.0+96.0*f32(layer)))/vec2f(32.0,48.0);
    var hi: vec2f = lo+vec2f(0.03125,0.020833334);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j<20; j++) {
            var i: i32 = layer*80+lane*20+j;
            var head: vec4f = textureLoad(plantsTex,vec2i(0,i),0);
            var mid: vec3f = textureLoad(plantsTex,vec2i(2,i),0).xyz-eye;
            var root: vec3f = textureLoad(plantsTex,vec2i(3,i),0).xyz-eye;
            var top: vec3f = head.xyz-eye;
            var extent: f32 = 0.043;
            var low: vec2f = min(root.xy-hi*root.z,mid.xy-hi*mid.z)-vec2f(extent);
            var high: vec2f = max(root.xy-lo*root.z,mid.xy-lo*mid.z)+vec2f(extent);
            var r: f32 = 1.571*head.w;
            var reach: f32 = 0.0;
            if (i>=60) {
                r = head.w*1.871+0.011;
                var vel: vec3f = top-mid;
                var k: f32 = textureLoad(plantsTex,vec2i(1,i),0).x;
                var vy: f32 = vel.y-lo.y*vel.z+k;
                var u: f32 = sat(0.5*vy/k);
                reach = mid.y-lo.y*mid.z+u*(vy-u*k);
                high.y = max(high.y,reach+r);
                low = min(low,mid.xy-hi*mid.z-vec2f(r));
                high = max(high,mid.xy-lo*mid.z+vec2f(r));
            }
            low = min(low,top.xy-hi*top.z-r*sqrt(vec2f(1.0)+hi*hi));
            high = max(high,top.xy-lo*top.z+r*sqrt(vec2f(1.0)+lo*lo));
            if (low.x<=0.0 && low.y<=0.0 && high.x>=0.0 && high.y>=0.0) { bits = bits | (1u<<u32(j)); }
        }
        words[lane] = f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
