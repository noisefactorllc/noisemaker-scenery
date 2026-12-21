// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    spread: f32,
    wind: f32,
    veil: f32,
    resin: f32,
    sunset: f32,
    focus: f32,
    motes: f32,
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

fn plateau(p: vec2f) -> f32 {
    var z: f32 = p.y;
    var edge: f32 = 4.06+0.69*sin(p.y*0.571)+0.91*sin(p.y*0.24+0.6);
    return 0.041-0.057*p.x+0.086*sin(p.x*0.76+z*0.81)+0.069*cos(z*0.49)-3.91*smoothstep(edge,edge+1.3,p.x);
}
fn trailOff(p: vec2f) -> f32 {
    var s: f32 = p.y;
    return p.x-0.42-0.064*s-0.87*sin(0.73*s-1.5)-0.24*sin(1.28*s+0.67)+0.079*noise2(p*1.57);
}

fn basin(p: vec2f, trail: f32) -> f32 {
    var nearBowl: f32 = length(vec2f((trail-0.027)*2.91,(p.y-4.55)*1.61));
    var farBowl: f32 = length(vec2f((trail+0.085)*2.4,(p.y-7.45)*1.47));
    return min(nearBowl,farBowl)+0.79*(noise2(p*5.6)-0.5)+0.441*(noise2(p*13.3)-0.5);
}

fn karst(p: vec2f) -> f32 {
    var track: f32 = trailOff(p);
    var bank: f32 = smoothstep(0.33,1.17,abs(track));
    var small: f32 = noise2(p*11.0);
    var crumble: f32 = noise2(p*4.64);
    var uv: vec2f = turn(p,0.38)*vec2f(1.28,1.93);
    uv += vec2f(0.15,0.087)*noise2(1.3*p)+vec2f(0.043*small,0.083*crumble);
    // Project intersecting sets of joints through the sloped bedding.
    var cell: vec2f = floor(uv);
    var f: vec2f = fract(uv);
    var seam: vec2f = min(f,vec2f(1.0)-f);
    var fissure: f32 = min(seam.x,seam.y*0.82);
    var stratum: f32 = hashCell(cell);
    var folded: f32 = noise2(vec2f(p.x*1.13+p.y*0.39,2.35*p.y));
    var cap: f32 = 0.46*stratum+0.54*folded-0.55*f.x*0.26+0.18*f.y;
    var lip: f32 = smoothstep(0.008,0.103+0.081*small,fissure+0.039*(crumble-0.5));
    var slab: f32 = 0.061+0.167*cap+0.14*smoothstep(0.33,0.41,cap)+0.11*smoothstep(0.62,0.71,cap);
    var floorZ: f32 = plateau(p)-7.11*smoothstep(0.0,7.4,max(-p.x-16.3,p.y-26.3));
    var debris: f32 = 0.016*small+0.047*crumble+0.035*smoothstep(0.41,0.68,folded);
    var fracture: f32 = 0.036*small+0.061*crumble+0.27*slab+0.67*slab*lip;
    var level: f32 = p.y*0.73+0.37*p.x+0.22*folded+0.15*noise2(turn(p,0.84)*0.52)+0.076*crumble;
    var band: f32 = fract(level);
    var bed: f32 = smoothstep(0.016,0.079,band)*(1.0-smoothstep(0.66,0.993,band));
    var flint: f32 = smoothstep(0.03,0.17,seam.x+0.035*small);
    var ledge: f32 = 0.032+0.13*bed+0.154*bed*flint+0.062*stratum;
    var ridges: f32 = mix(fracture,ledge+0.196*fracture,1.0-smoothstep(3.1,11.8,p.y));
    var height: f32 = floorZ+debris+(0.72+0.15*smoothstep(3.0,9.0,p.y))*ridges*bank*smoothstep(0.46,1.95,distance(p,vec2f(-2.86,7.53)));
    var shore: f32 = basin(p,track);
    var water: f32 = mix(-0.136,-0.036,step(6.0,p.y));
    var stones: f32 = smoothstep(0.57,0.83,0.58*small+0.42*crumble);
    return mix(water+0.059*stones,height,smoothstep(0.98,1.43,shore));
}

fn draw(px: vec2f) -> vec4f {
    var p: vec2f = (px-vec2f(699.0,124.0))*0.028;
    p.x += 1.37*min(p.x+10.01,0.0);
    p.y += 2.41*max(p.y-17.99,0.0);
    var h: f32 = karst(p);
    return vec4f(h,0.0,0.0,0.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
