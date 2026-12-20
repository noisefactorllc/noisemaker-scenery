// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    surf: f32,
    foam: f32,
    basalt: f32,
    horizonGlow: f32,
    mist: f32,
    exposure: f32,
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

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn course() -> f32 {
    return 48.0*fract(uniforms.travel)-3.2*sin(6.28318530718*fract(uniforms.travel));
}
fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2f(i.x, y0)), hashCell(vec2f(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2f(i.x, y1)), hashCell(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn fbm3Z(p: vec2f, repY: f32) -> f32 {
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    var q: vec2f = p;
    var r: f32 = repY;
    for (var i: i32 = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

// Sweeping black-sand beach centerline curving gently along the sea-cave arcade
fn coveCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (6.28318530718 / 24.0);
    return 0.72 * sin(a) - 0.24 * cos(2.0 * a + 0.4);
}


// The columns live on a staggered triangular lattice. Each vertical prism
// carries a broken ceiling interval, a separate ledge and a material key.
fn draw(pixel: vec2f) -> vec4f {
    var id: vec2f = floor(pixel);
    var z: f32 = id.y*0.5;
    var x: f32 = (id.x-24.0+fract(0.5*id.y))*0.577350269;
    var h: f32 = hashCell(id);
    var r: f32 = hashCell(id+vec2f(71.0));
    var f: f32 = hashCell(id+vec2f(37.0));
    var a: f32 = z*0.13089969;
    var cx: f32 = coveCenterX(z);
    var dx: f32 = x-cx;
    var bz: f32 = wrapMod(z+20.97,48.0)-24.0;
    var fold: f32 = fbm3Z(vec2f(1.117*x,z*0.291666667),14.0)-0.451;
    var scar: f32 = (h-0.5)*(0.49+0.471*uniforms.basalt);
    var left: f32 = -3.981+0.39*sin(4.0*a+0.79)-1.17*sin(2.0*a)+2.74*fold+scar;
    var slope: f32 = 1.831*max(0.0,left-dx);
    var crown: f32 = 3.517+slope+1.31*sin(2.0*a+0.731)-0.53*cos(5.0*a)+1.43*fold;
    var high: f32 = -3.0;
    var low: f32 = -4.0;
    var toe: f32 = -4.0;
    if (dx<left) {
        high = min(crown,11.23)+1.71*scar;
    }
    var u: f32 = (dx-0.071-0.089*bz)/3.231;
    var radius: f32 = abs(u);
    var flank: f32 = smoothstep(2.411,7.011,dx);
    var taper: f32 = abs(bz+0.351*dx-0.491+0.631*fold);
    var deep: f32 = 4.29+0.917*cos(1.91*u)-1.071*flank+0.511*scar;
    var tip: f32 = 6.91-0.193*taper*taper+0.71*fold+0.911*scar;
    var dome: f32 = 6.317-0.377*max(0.0,dx)-1.31*flank-0.391*abs(bz)+scar+1.151*fold;
    var floorY: f32 = 0.459+3.247*sqrt(max(0.0,1.0-u*u))+0.21*sin(dx*2.17)+0.781*scar+0.57*fold;
    if (taper<deep && dx<tip && dx> -6.7) {
        if (radius>=0.98 || high>0.0) { floorY = -3.0; }
        low = floorY;
        high = max(high,max(floorY+0.49+0.711*r,dome-0.731*max(dx-4.91,0.0)));
    }

    var fin: f32 = length(vec2f((dx-10.51-0.67*cos(a))*0.59,(z-21.0+1.1*cos(x*1.31))*0.317));
    if (fin<1.22+fold*0.81 && dx>3.05) {
        high = max(high,1.471-1.181*fin+1.87*fold+0.71*scar);
    }
    var buttress: f32 = (left+1.72+0.48*sin(2.91*x+0.26179939*z)-dx)*(0.682+0.81*r)+1.51*fold;
    var spit: f32 = length(vec2f((dx-4.651)*0.731,bz*0.471));
    var pillar: f32 = 1.417-spit+0.531*scar;
    toe = max(buttress-0.471,pillar*2.01-0.187+0.67*scar);
    if (f>0.59 && toe<0.77) { toe += 0.471*r; }
    toe = max(toe,1.76-fin+1.19*scar-1.013);
    var rubble: f32 = 1.37-length(vec2f((dx+2.744-0.231*sin(4.0*a))*1.21,(z-3.71)*0.53));
    if (rubble> -0.25) { toe = max(toe,0.691*rubble+0.951*scar); }
    if (dx> -1.399 && dx<1.291) { toe = min(toe,-0.511); }
    return vec4f(low,high,toe,h);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
