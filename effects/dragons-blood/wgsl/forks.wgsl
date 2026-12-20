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

fn camera() -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.11+1.91*(uniforms.travel-0.5),1.53+0.71*(uniforms.altitude-0.5)+0.057*sin(3.0*t),2.26*(uniforms.approach-0.5)+0.27*sin(2.0*t));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.32);
    var yz: vec2f = turn(vec2f(film.y,0.923),-0.039+0.03*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.213*(uniforms.travel-0.5)+0.02);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn plateau(p: vec2f) -> f32 {
    var z: f32 = p.y;
    var edge: f32 = 4.06+0.69*sin(p.y*0.571)+0.91*sin(p.y*0.24+0.6);
    return 0.041-0.057*p.x+0.086*sin(p.x*0.76+z*0.81)+0.069*cos(z*0.49)-3.91*smoothstep(edge,edge+1.3,p.x);
}
fn karst(p: vec2f) -> f32 {
    var x: f32 = p.x-0.19-0.071*p.y-0.41*sin(p.y*0.69+0.73);
    var bank: f32 = smoothstep(0.26,1.21,abs(x));
    var small: f32 = noise2(p*11.0);
    var rock: f32 = noise2(p*vec2f(1.56,1.11)+vec2f(0.116*small));
    var shelf: f32 = noise2(p*3.67);
    var crack: f32 = smoothstep(0.12,0.36,abs(rock-0.42));
    var fall: f32 = smoothstep(0.0,7.4,max(-p.x-16.3,p.y-26.3));
    return plateau(p)-7.11*fall+0.019*small+0.081*shelf+bank*(0.093*rock+0.27*crack+0.061*small+0.089*shelf)*smoothstep(0.51,1.91,distance(p,vec2f(-2.86,7.53)));
}

fn spoke(a: f32) -> vec3f { return vec3f(cos(a),0.0,sin(a)); }

// A fork has a shared parent endpoint. Alternating radial and angular
// splits distribute leaf rosettes across the dome rather than on its rim.
fn junction(path: f32, theta: f32, id: f32, stages: f32, t: f32, rest: f32) -> vec4f {
    if (path < 0.5) { return vec4f(spoke(theta)*0.34+vec3f(0.091,1.21+0.23*sin(4.1*theta),0.0),0.27); }
    var depth: f32 = floor(log2(path)+0.001);
    var h: f32 = (depth+1.0)/(stages+1.0);
    var node: f32 = path;
    var alpha: f32 = theta;
    var outward: f32 = 0.0;
    for (var j: i32 = 0; j < 4; j++) {
        var k: f32 = depth-f32(j);
        if (k < 0.5) { break; }
        var signX: f32 = 4.0*fract(node*0.5)-1.0;
        var a: f32 = hashCell(vec2f(node,id+1.0));
        if (k == 1.0) { alpha += signX*(0.069+0.061*a); }
        if (k == 2.0) { outward += signX*(0.32+0.40*a)*min(1.0,0.61+0.23*(depth-2.0)); }
        if (k == 3.0) { alpha += signX*(0.047+0.035*a); }
        if (k == 4.0) { outward += signX*(0.17+0.21*a); }
        node = floor(node*0.5);
    }
    var roll: f32 = hashCell(vec2f(id+2.0,path));
    var r: f32 = 0.34+2.39*(1.0-pow(max(0.0,1.0-h),1.45))+outward+0.16*roll;
    r *= 0.81+0.26*mix(uniforms.spread,0.56,rest)+0.12*sin(theta*3.0);
    var rise: f32 = 1.34+2.46*h+0.71*sq(h)-0.093*sq(r)*h+0.23*roll;
    var sway: f32 = 0.136*uniforms.wind*h*h*sin(t*2.0+theta*0.91)+0.021*sin(3.0*t+theta*7.0)*h;
    var pos: vec3f = vec3f(0.11+sway*(1.0-rest),rise,0.0)+spoke(alpha+0.15*sin(3.1*h+theta))*r;
    return vec4f(pos,0.236*exp(-1.39*h)+0.013);
}

// Paired endpoints and their radii, followed by the projected bounds.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*6.28318531;
    var rest: f32 = step(3.0,pixel.x);
    var i: f32 = floor(pixel.y);
    var tree: f32 = 0.0;
    var site: vec2f = vec2f(-2.86,7.53);
    var scale: f32 = 1.0;
    var arms: f32 = 16.0;
    var count: f32 = 50.0;
    var stages: f32 = 4.0;
    if (i >= 800.0 && i < 1034.0) {
        tree = 1.0;
        i -= 800.0;
        site = vec2f(2.56,16.81);
        scale = 0.77;
        arms = 9.0; count = 26.0; stages = 3.0;
    } else if (i >= 1034.0 && i < 1242.0) {
        tree = 2.0;
        i -= 1034.0;
        site = vec2f(-5.16,18.2);
        scale = 0.73;
        arms = 8.0; count = 26.0; stages = 3.0;
    } else if (i >= 1242.0) {
        i -= 1242.0;
        tree = 3.0+floor(i/84.0);
        i -= (tree-3.0)*84.0;
        var rnd: f32 = hashCell(vec2f(tree,55.0));
        site = vec2f(-12.7+2.74*(tree-3.0)+0.53*rnd,12.61+1.91*(tree-3.0)+1.9*rnd);
        scale = 0.31+0.28*rnd;
        arms = 6.0; count = 14.0; stages = 2.0;
    }
    if (tree > 8.0) { return vec4f(0.0); }
    var k: f32 = floor(i/count);
    var j: f32 = i-count*k;
    var id: f32 = 31.0*tree+k;
    var a: f32 = hashCell(vec2f(id,7.0));
    var b: f32 = hashCell(vec2f(id,13.0));
    var theta: f32 = (k+0.41*a)*6.28318531/arms+1.23*tree;
    var root: vec3f = vec3f(site.x,plateau(site)+0.21,site.y);
    if (tree == 0.0) { root.y -= 0.11; }
    var base: vec3f = spoke(theta)*(0.39+0.14*a)+vec3f(0.0,0.267+0.31*b,0.0);
    var start: vec4f = vec4f(base,0.32);
    var end: vec4f = junction(0.0,theta,id,stages,t,rest);
    if (j == 0.0) {
        end = vec4f(spoke(theta)*(1.13+0.51*a)+vec3f(0.0,0.086*b,0.0),0.21);
        start = vec4f(base,0.33);
    } else if (j == 1.0) {
        start = vec4f(spoke(theta)*(1.13+0.51*a)+vec3f(0.0,0.086*b,0.0),0.21);
        end = vec4f(spoke(theta+0.113)*(2.13+0.71*b)+vec3f(0.0,-0.46,0.0),0.081);
    } else if (j >= 3.0) {
        var leaves: f32 = exp2(stages);
        var first: f32 = count-leaves;
        var path: f32 = j-2.0;
        if (j >= first) { path = j-first+leaves; }
        start = junction(floor(path*0.5),theta,id,stages,t,rest);
        end = junction(path,theta,id,stages,t,rest);
        if (j >= first) {
            var r: f32 = 0.39+0.143*a+0.146*(4.0-stages);
            start = vec4f(end.xyz+vec3f(0.0,0.11,0.0),-r);
            end = vec4f(start.xyz,r);
        }
    }
    // Different exposures to prevailing wind give the smaller trees a lean.
    if (tree > 0.5) {
        var lean: f32 = 0.28*cos(tree*7.16);
        var shape: f32 = 0.79+0.17*hashCell(vec2f(79.0,tree));
        start.x += lean*start.y;
        end.x += lean*end.y;
        start.y *= shape;
        end.y *= shape;
    }
    start = vec4f(root+scale*start.xyz,scale*start.w);
    end = vec4f(root+scale*end.xyz,scale*end.w);
    if (j == 0.0) { end.y = mix(end.y,karst(end.xz),0.43); }
    if (j == 1.0) {
        start.y = mix(start.y,karst(start.xz),0.43);
        end.y = min(end.y,karst(end.xz)-0.13);
    }
    // Bind grain and resin to the undeformed endpoints, including the joins.
    if (pixel.x > 4.0) { return end; }
    if (pixel.x > 3.0) { return start; }
    if (pixel.x < 1.0) { return start; }
    if (pixel.x < 2.0) { return end; }
    var p: vec3f = start.xyz-camera();
    var q: vec3f = end.xyz-camera();
    var r: vec2f = vec2f(abs(start.w)*1.66/max(0.03,p.z-abs(start.w)));
    var w: vec2f = vec2f(end.w*1.66/max(0.03,q.z-end.w));
    return vec4f(min(p.xy/p.z-r,q.xy/q.z-w),max(p.xy/p.z+r,q.xy/q.z+w));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
