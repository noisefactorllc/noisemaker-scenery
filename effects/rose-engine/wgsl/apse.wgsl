// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    palette: f32,
    light: f32,
    inclination: f32,
    precession: f32,
    corona: f32,
    incense: f32,
    polish: f32,
    dust: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn rnd(j: f32) -> f32 {
    return hashCell(vec2f(j,87.0));
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(p: vec2f) -> f32 {
    var q: vec2f = p;
    var a: f32 = 0.52;
    var h: f32 = 0.0;
    for (var i: i32 = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2f(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2f(3.75);
        a *= 0.5;
    }
    return h;
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn sector(a: f32, n: f32) -> f32 {
    return (fract(a*n*0.159154943+0.5)-0.5)*(6.2831853/n);
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn angleOf(p: vec2f) -> f32 {
    if (abs(p.x)<0.0000001) { return 1.570796327*(step(0.0,p.y)-step(p.y,0.0)); }
    return atan2(p.y,p.x);
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

// The rose window is on the far wall. Turn the camera up slightly
// so the verticals converge as the eye moves down the aisle.
fn eyePoint() -> vec3f {
    return vec3f(0.35*(uniforms.travel-0.5),-0.087+0.134*(uniforms.altitude-0.5),1.0-0.96/(0.82+0.31*uniforms.approach));
}

fn pitch() -> vec2f {
    return unit(0.096+0.014*(uniforms.altitude-0.5));
}

fn nave(pixel: vec2f) -> vec2f {
    var s: vec2f = view(pixel);
    var cs: vec2f = pitch();
    var eye: vec3f = eyePoint();
    var ray: vec2f = vec2f(s.x,cs.x*s.y+0.96*cs.y)/max(0.08,0.96*cs.x-cs.y*s.y);
    return eye.xy+ray*(1.0-eye.z);
}
fn centre() -> vec2f {
    return vec2f(0.0,0.103);
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn glasswork(p: vec2f, a: f32, t: f32) -> vec3f {
    var r: f32 = length(p);
    var theta: f32 = angleOf(p);
    var ray: f32 = sector(theta,16.0);
    var q: vec2f = unit(ray)*r;
    var heart: vec2f = q-vec2f(0.583,0.0);
    // A lancet is the intersection of arcs through two offset centres.
    var petal: f32 = length(vec2f(heart.x,abs(heart.y)+0.384))-0.475;
    var pearl: f32 = length(q-vec2f(0.721,0.0))-0.057;
    var spandrel: vec2f = unit(sector(theta+0.19634954,16.0))*r-vec2f(0.776,0.0);
    var cusp: f32 = length(spandrel)-0.104;
    var cinque: f32 = length(unit(sector(angleOf(spandrel),5.0))*length(spandrel)-vec2f(0.052,0.0))-0.032;
    var nail: vec2f = unit(sector(theta,48.0))*r-vec2f(0.934,0.0);
    var bead: f32 = length(nail)-0.044;
    var crown: f32 = length(q-vec2f(0.286,0.0))-0.049;
    var tracery: f32 = min(min(abs(petal),abs(cusp)),min(abs(crown),abs(bead)));
    tracery = min(tracery,min(abs(pearl),min(abs(r-0.882),abs(r-0.991))));
    var lead: f32 = min(abs(petal+0.027),abs(cusp+0.019));
    lead = min(lead,min(abs(cinque),abs(bead+0.022)));
    var panel: f32 = 19.0*r+0.29*sin(32.0*theta);
    var facet: f32 = floor(panel)+67.0*floor(theta*10.18591636+0.5);
    var shade: f32 = rnd(facet);
    var grit: f32 = noise2(p*vec2f(147.0,209.0));
    var stria: f32 = noise2(p*vec2f(63.0,36.0));
    // Cobalt pot metal, flashed ruby, pale silver stain.
    var blue: vec3f = mix(vec3f(0.012,0.064,0.43),vec3f(0.043,0.243,0.35),uniforms.palette);
    var garnet: vec3f = mix(vec3f(0.58,0.065,0.018),vec3f(0.25,0.017,0.039),uniforms.palette);
    var jewel: vec3f = blue*(0.18+0.52*shade);
    if (petal<0.0) { jewel = mix(blue,garnet,smoothstep(0.32,0.64,0.54+0.33*sin(panel*0.93)+0.15*shade)); }
    if (cusp<0.0 || bead<0.0) { jewel = blue*1.74; }
    if (pearl<0.0 || crown<0.0 || cinque<0.0) { jewel = vec3f(1.48,0.85,0.41)*(0.28+shade); }
    // The light crosses successive panes as the window turns.
    var azimuth: f32 = 8.0*theta-3.0*t+3.14*r;
    var chase: f32 = sq(sq(0.5+0.5*sin(azimuth+1.02*sin(16.0*theta+t))));
    var sun: f32 = glow(r-0.5-0.37*sin(4.0*t+8.0*theta),0.099);
    jewel *= 0.61+0.67*chase+0.48*sun;
    jewel += vec3f(0.461,0.17,0.032)*glow(r-0.71,0.118)*chase;
    var seam: f32 = min(abs(sin(panel*3.141593))*0.017,abs(sin(theta*32.0+1.570796))*0.031*r);
    jewel *= 0.18+0.82*smoothstep(0.001,0.006,min(lead,seam));
    jewel *= sq(0.36+0.73*grit+0.51*stria)*(0.29+1.13*uniforms.light+0.15*cos(24.0*r-4.0*t));
    // Small diamonds of silver stain between the lead cames.
    var shard: f32 = r*24.0+noise2(p*46.0)*0.16;
    var cutA: f32 = abs(fract(theta*7.6394373+shard*0.69)-0.5);
    var cutB: f32 = abs(fract(theta*7.6394373-shard*0.69)-0.5);
    var diamond: f32 = min(cutA,cutB);
    var leadLine: f32 = 1.0-smoothstep(0.006,0.062,diamond);
    var silver: vec3f = vec3f(1.47,1.02,0.62)*smoothstep(0.61,0.94,shade)*smoothstep(0.4,0.66,stria);
    jewel = jewel*(1.0-0.44*leadLine)+silver*(0.31+0.87*uniforms.light)+jewel.rrb*0.047;
    jewel += vec3f(1.38,0.692,0.169)*exp(-sq((r-0.247)*6.12))*(0.12+0.72*chase)*uniforms.light;
    var stone: vec3f = vec3f(0.003,0.004,0.009)+vec3f(0.13,0.102,0.09)*glow(tracery-0.009,0.002);
    return mix(jewel,stone,ink(tracery-0.009,a));
}
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = nave(pixel);
    var v: vec2f = p-centre();
    var a: f32 = scaleView();
    var t: f32 = 6.2831853*fract(uniforms.time);
    var r: f32 = length(v);
    var theta: f32 = angleOf(v);
    var stone: f32 = fbm(p*vec2f(54.0,31.0));
    var seam: f32 = abs(fract(0.5+p.y*21.0)-0.5);
    var c: vec3f = vec3f(0.038,0.032,0.026)*(0.44+0.63*stone)*(0.37+0.63*smoothstep(0.0,0.062,seam));
    var voussoir: f32 = abs(fract(theta*10.18591636+0.5)-0.5);
    var block: f32 = noise2(p*vec2f(365.0,271.0));
    var ashlar: f32 = 0.34+0.53*stone+0.32*block;
    c *= ashlar*(0.6+0.4*smoothstep(0.0,0.063,voussoir));
    if (p.y< -0.099 && r>0.337) {
        var riser: f32 = abs(fract((p.y+0.174)*78.0+0.5)-0.5);
        c *= 0.66+0.74*smoothstep(0.0,0.18,riser);
        c += vec3f(0.08,0.054,0.026)*glow(riser-0.063,0.05);
    }
    var radius: f32 = length(vec2f(abs(p.x)+0.092,p.y-0.124));
    var surround: f32 = min(abs(radius-0.424),abs(radius-0.461));
    var arch: f32 = smoothstep(0.12,0.18,p.y);
    c *= 1.0-arch*0.61*glow(surround,0.016);
    c += vec3f(0.108,0.079,0.049)*arch*glow(surround-0.004,0.0023)*ashlar;
    if (p.y< -0.104 && r>0.329) {
        var stepUV: vec2f = vec2f(abs(p.x),p.y+0.209);
        var plinth: f32 = max(stepUV.x-0.118,stepUV.y-0.021);
        var cornice: f32 = max(stepUV.x-0.124,abs(stepUV.y-0.023)-0.003);
        var panel: f32 = max(abs(stepUV.x-0.054)-0.043,abs(stepUV.y-0.0115)-0.006);
        var shade: vec3f = vec3f(0.037,0.026,0.017)*ashlar+vec3f(0.076,0.047,0.021)*glow(panel,0.00092);
        c = mix(c,shade,ink(plinth,a));
        c += vec3f(0.063,0.042,0.027)*ink(cornice,a)*ashlar;
    }
    if (r<0.293) { c = glasswork(spin(v/0.293,0.072*sin(2.0*t)+0.113*uniforms.palette),a*2.45,t); }
    if (r>0.291 && r<0.344) {
        var rib: f32 = min(abs(r-0.3),min(abs(r-0.315),abs(r-0.336)));
        var tile: f32 = abs(sin(theta*55.0));
        c += vec3f(0.151,0.136,0.123)*(0.24+0.85*stone)*glow(rib,0.0029)*smoothstep(0.0,0.26,tile);
        c += vec3f(0.089,0.045,0.017)*glow(abs(r-0.324),0.0031)*sq(sq(tile));
    }
    c += vec3f(0.059,0.041,0.022)*glow(r-0.287,0.026)*uniforms.light;
    var x: f32 = abs(p.x);
    if (x>0.347) {
        // The side walls recede along the same depth axis as the piers.
        var eye: vec3f = eyePoint();
        var along: f32 = 0.0;
        var wall: vec2f = p;
        var bay: f32 = 0.2;
        if (x>0.547) {
            var dist: f32 = ((2.0*step(0.0,p.x)-1.0)*0.547-eye.x)/(p.x-eye.x);
            along = (1.0-dist)*(1.0-eye.z);
            wall = vec2f(along,mix(eye.y,p.y,dist));
            a *= 0.5+0.74*dist;
            var grain: f32 = noise2(wall*vec2f(112.0,83.0));
            var joint: f32 = abs(fract(wall.y*21.0+0.5)-0.5);
            c = vec3f(0.087,0.072,0.054)*(0.36+0.56*grain)*(0.53+0.47*smoothstep(0.0,0.071,joint));
            bay = 0.181;
        } else {
            along = x-0.347;
        }
        var k: f32 = floor(along/bay);
        var u: f32 = (fract(along/bay)-0.5)*0.161;
        var d: f32 = length(vec2f(abs(u)+0.077,max(0.0,wall.y-0.106)))-0.132;
        d = max(d,-0.174-wall.y);
        var small: f32 = abs(abs(u)-0.025);
        var leaf: f32 = length(vec2f(small+0.064,max(0.0,wall.y-0.089)))-0.086;
        var mullion: f32 = length(vec2f(u,wall.y-0.159))-0.014;
        var sill: f32 = abs(wall.y+0.168);
        var relief: f32 = min(abs(d-0.006),abs(d-0.015));
        var grey: f32 = fbm(wall*vec2f(69.0,62.0));
        c *= 1.0-0.54*glow(d-0.023,0.006);
        c += vec3f(0.092,0.074,0.048)*(0.43+grey)*(glow(relief,0.002)+glow(sill,0.0034));
        var pane: f32 = abs(sin(251.0*u)*sin(103.0*wall.y+cos(127.0*u)));
        var jewel: f32 = sin(33.0*wall.y+k+uniforms.palette*4.0+cos(157.0*u));
        var medallion: vec2f = vec2f(u,0.63*(wall.y+0.017));
        var rho: f32 = length(medallion);
        var clover: f32 = length(abs(medallion)-vec2f(0.017))-0.017;
        var motif: f32 = min(abs(rho-0.043),abs(clover));
        jewel = mix(jewel,0.67+0.31*cos(131.0*rho+0.99*k),ink(clover,a));
        var lancet: vec3f = mix(vec3f(0.035,0.231,0.418),vec3f(0.391,0.036,0.024),smoothstep(0.48,0.82,jewel));
        lancet *= smoothstep(0.028,0.24,pane)*(0.21+1.03*noise2(wall*154.0))*uniforms.light;
        lancet += vec3f(0.68,0.54,0.34)*glow(abs(jewel)-0.372,0.069)*noise2(wall*54.0);
        lancet *= 0.05+0.95*ink(min(leaf,mullion),a);
        var tint: f32 = noise2(wall*vec2f(195.0,117.0));
        var diamond: vec2f = vec2f(u*101.0,wall.y*61.0);
        var lattice: vec2f = abs(fract(vec2f(diamond.x+diamond.y,diamond.x-diamond.y))-vec2f(0.5));
        var lead: f32 = min(lattice.x,lattice.y);
        var bar: f32 = min(abs(fract(wall.y*15.0+0.5)-0.5)*0.067,abs(u));
        var opening: f32 = ink(min(leaf,mullion),a);
        lancet = (lancet*0.66+vec3f(0.61,0.485,0.359)*sq(tint)*opening*(0.24+uniforms.light))*smoothstep(0.0,0.11,lead);
        lancet += vec3f(1.17,0.71,0.171)*glow(motif,0.0017)*(0.49+tint)*uniforms.light;
        lancet *= 0.18+0.82*smoothstep(0.0007,0.0025,bar);
        c = mix(c,lancet,ink(d,a));
        if (wall.y>0.234) {
            var sillY: f32 = abs(wall.y-0.249);
            var clerestory: f32 = max(length(vec2f(abs(u)+0.037,max(0.0,wall.y-0.354)))-0.077,0.266-wall.y);
            var rib: f32 = min(abs(u),abs(abs(u)-0.021));
            var upper: vec3f = mix(vec3f(0.162,0.218,0.296),vec3f(0.81,0.568,0.256),tint);
            upper *= (0.24+uniforms.light)*smoothstep(0.003,0.11,lead)*smoothstep(0.002,0.004,rib);
            c = mix(c,upper,ink(clerestory,a));
            c += vec3f(0.084,0.062,0.049)*ashlar*(glow(sillY,0.0018)+glow(clerestory-0.005,0.0021));
        }
        c += vec3f(0.089,0.068,0.047)*glow(d-0.006,0.004);
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
