// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    solar: f32,
    mist: f32,
    torrent: f32,
    breeze: f32,
    flock: f32,
    petals: f32,
    focus: f32,
    ink: f32,
    grain: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var printTex: texture_2d<f32>;

// Keep the paper fibres and the silhouettes in register on both backends.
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

fn strata(origin: vec2f) -> f32 {
    var p: vec2f = origin;
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    for (var i: i32 = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}


fn scaleFactor() -> f32 {
    return max(1.0,1.14*uniforms.resolution.y/uniforms.resolution.x);
}

fn sheet(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*(scaleFactor()/uniforms.resolution.y);
}

fn river() -> f32 {
    return -0.31-0.09*(uniforms.altitude-0.5);
}

fn stroke(d: f32, r: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(r-aa,r+aa,d);
}

fn twig(p: vec2f, a: vec2f, b: vec2f, ra: f32, rb: f32, aa: f32) -> f32 {
    var ax: vec2f = b-a;
    var t: f32 = clamp(dot(p-a,ax)/dot(ax,ax),0.0,1.0);
    return stroke(length(p-a-t*ax),mix(ra,rb,t),aa);
}
// Each broad bough forks into branchlets. A low, uneven crown of needles
// grows at the tips. The lighter marks follow the grain of the bent trunk.
fn trunk(y: f32, seed: f32, phase: f32) -> f32 {
    var bend: f32 = 0.24*sin(35.0*seed);
    var sway: f32 = 0.057*uniforms.breeze*sin(phase*3.0+seed*6.0);
    return bend*y+0.055*sin(y*8.0+seed*7.0)+0.012*sin(y*27.0+seed*5.0)+sway*y*y;
}

fn pad(q: vec2f, span: f32, aa: f32) -> f32 {
    var v: vec2f = q/vec2f(span,span*0.52);
    if (abs(v.x)>1.41 || abs(v.y)>1.32) { return 0.0; }
    var front: f32 = 0.47+0.19*cos(9.0*v.x)+0.13*cos(20.0*v.x+1.4);
    var canopy: f32 = length(vec2f(v.x,v.y-front*0.43));
    var dry: f32 = noise2(v*vec2f(17.0,10.0));
    var fine: f32 = noise2(v*vec2f(53.0,34.0));
    var edge: f32 = canopy+0.69*(dry-0.5)+0.37*(fine-0.5);
    var mass: f32 = min(front+0.49,0.91);
    var clipY: f32 = smoothstep(-0.46,-0.20,v.y+0.37*(fine-0.5));
    return stroke(edge,mass,aa/span)*clipY;
}

fn pine(p: vec2f, seed: f32, phase: f32, aa: f32) -> f32 {
    if (p.y < -0.04 || p.y>1.19 || abs(p.x)>0.86) { return 0.0; }
    var x: f32 = trunk(p.y,seed,phase);
    var width: f32 = 0.037*(1.0-p.y)+0.004;
    var tree: f32 = stroke(abs(p.x-x),width,aa)*stroke(p.y,1.0,aa);
    if (tree>0.0) {
        var bark: f32 = noise2(vec2f((p.x-x)*373.0,p.y*11.0));
        tree *= 1.0-0.22*smoothstep(0.64,0.91,bark);
    }
    for (var i: i32 = 0; i<8; i++) {
        var k: f32 = f32(i);
        var rnd: f32 = hashCell(vec2f(k,seed*322.0));
        var h: f32 = 0.24+0.098*k+0.055*(rnd-0.5);
        if (p.y<h-0.21 || p.y>h+0.27) { continue; }
        var d: f32 = 1.0-4.0*fract(0.5*k);
        if (seed<0.43) { d = -d; }
        var len: f32 = (0.081+0.48*(1.0-h))*(0.74+0.61*rnd);
        var lift: f32 = 0.03+0.069*sin(k*7.5+seed*24.0)+0.027*uniforms.breeze*sin(phase*3.0+11.0*seed+h);
        var q: vec2f = vec2f((p.x-trunk(h,seed,phase))*d,p.y-h);
        // Exclude points beyond the widest needle pad and the twig base.
        if (q.x < -0.104-aa || q.x>len+0.23*len+0.104+aa) { continue; }
        var rootJoint: vec2f = vec2f(0.0);
        var elbow: vec2f = vec2f(0.42*len,lift*0.74+0.026);
        var tip: vec2f = vec2f(len,lift);
        var fork: vec2f = vec2f(len*0.61,lift+0.071);
        var w: f32 = 0.0034+0.026*len;
        tree = max(tree,twig(q,rootJoint,elbow,w,0.62*w,aa));
        tree = max(tree,twig(q,elbow,tip,w*0.65,0.002,aa));
        tree = max(tree,twig(q,elbow,fork,w*0.48,0.0015,aa));
        tree = max(tree,pad(q-tip,0.073+0.16*len,aa));
        tree = max(tree,pad(q-fork,0.04+0.15*len,aa));
        tree = max(tree,pad(q-elbow,0.031+0.11*len,aa));
    }
    var crown: vec2f = vec2f(trunk(1.0,seed,phase),1.0);
    tree = max(tree,pad(p-crown,0.121,aa));
    return tree;
}

// Shear each moving lattice into the current and displace the petal
// independently. The lattice wraps by a whole hash period at the seam.
fn leaves(bg: vec3f, p: vec2f, phase: f32, aa: f32, mask: f32, nearMask: f32) -> vec3f {
    var c: vec3f = bg;
    if (uniforms.petals<=0.0) { return c; }
    for (var i: i32 = 0;i<6;i++) {
        var k: f32 = f32(i);
        var z: f32 = k/5.0;
        var pitch: f32 = 0.083+0.268*z*z;
        var q: vec2f = (p+vec2f((uniforms.travel-0.5)*(0.66+1.14*z),0.13*uniforms.altitude))/pitch;
        var cycle: f32 = phase*0.15915494309;
        q += vec2f(-7.0,5.0)*cycle;
        // Keep the current's shear bounded even on the nearest plane.
        var stream: vec2f = vec2f(0.61*sin(p.y*5.0+phase+k),0.56*cos(p.x*6.0-2.0*phase+k));
        q += stream*(0.71/(1.0+2.3*pitch));
        var cell: vec2f = floor(q);
        var id: vec2f = cell-vec2f(7.0,5.0)*floor(cell/vec2f(7.0,5.0))+vec2f(19.0*k);
        var seed: f32 = hashCell(id);
        if (seed>uniforms.petals*0.73) { continue; }
        var a: f32 = hashCell(id+vec2f(59.0,12.0));
        var b: f32 = hashCell(id+vec2f(87.0,31.0));
        var twirl: f32 = phase*(3.0+floor(4.0*a))+23.0*b;
        var r: vec2f = (fract(q)-vec2f(0.5)-0.58*(vec2f(a,b)-vec2f(0.5))-0.059*vec2f(cos(twirl),sin(twirl)))*pitch;
        var size: f32 = pitch*(0.019+0.057*b);
        var blur: f32 = 0.53*abs(uniforms.focus-z)*size;
        if (length(r)>1.4*(size+blur+aa)) { continue; }
        var axis: vec2f = vec2f(cos(twirl),sin(twirl));
        var uv: vec2f = vec2f(dot(r,axis),dot(r,vec2f(-axis.y,axis.x)))/size;
        uv.y += 0.19*(uv.x*uv.x-0.31)*sin(3.0*phase+a*16.0);
        var d: f32 = length(vec2f(uv.x,uv.y*(1.74+1.09*abs(sin(phase*5.0+31.0*a)))))-0.8+0.24*uv.x;
        var coverage: f32 = stroke(d*size,0.0,aa+blur)*smoothstep(seed,seed+0.07,uniforms.petals*0.73);
        coverage *= size*size/(size*size+blur*blur+0.18*aa*aa);
        if (k<2.0) { coverage *= 1.0-mask; }
        if (k<4.0) { coverage *= 1.0-nearMask; }
        var tint: vec3f = mix(vec3f(0.67,0.047,0.024),vec3f(1.0,0.492,0.065),a);
        var vein: f32 = stroke(abs(uv.y),0.022,aa/size);
        tint = mix(tint,vec3f(0.992,0.602,0.125),0.58*vein*z);
        c = mix(c,tint,coverage*(0.61+0.36*z));
    }
    return c;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = sheet(pixel);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var aa: f32 = scaleFactor()/uniforms.resolution.y;
    var depth: f32 = river()-p.y;
    var printed: vec4f = textureLoad(printTex,vec2i(pixel),0);
    var c: vec3f = printed.rgb;
    var nearMask: f32 = 0.0;
    if (depth>0.0) {
        var flow: vec2f = vec2f(0.52*sin(phase),0.88*cos(phase));
        var ripples: f32 = noise2(p*vec2f(19.0,313.0)+flow);
        var turbulence: f32 = strata(p*vec2f(8.1,102.0)+flow);
        var waves: f32 = (ripples-0.5)*0.62+(turbulence-0.5)*0.96;
        var q: vec2f = p+vec2f(0.029*waves,depth*(2.12+0.66*waves)+0.004*waves);
        var hi: vec2i = vec2i(textureDimensions(printTex,0))-vec2i(1);
        var uv: vec2i = vec2i(clamp(q/aa+0.5*uniforms.resolution,vec2f(0.0),vec2f(hi)));
        var mirrored: vec3f = textureLoad(printTex,uv,0).rgb;
        c = mix(mirrored,vec3f(0.258,0.419,0.423),0.24+0.55*smoothstep(0.05,0.56,depth));
        c += vec3f(waves*0.24);
        // Broken strokes of gold follow the lantern reflections downstream.
        var dock: f32 = q.x/(0.77+0.34*uniforms.approach)+((uniforms.travel-0.5)*0.83+0.124)/scaleFactor();
        var dx: f32 = abs(dock)-0.180+0.035*waves;
        var flare: f32 = exp(-1040.0*dx*dx-7.0*abs(depth-0.13));
        var cuts: f32 = smoothstep(0.18,0.5,abs(waves)+0.18*turbulence);
        c += vec3f(0.79,0.372,0.086)*flare*cuts;
        c = mix(c,vec3f(1.0,0.921,0.692),smoothstep(0.42,0.63,waves));
    }
    // A close stand of windblown pines slides past the water.
    if (p.y<0.67) {
        for (var i: i32 = 0;i<5;i++) {
            var k: f32 = f32(i);
            var seed: f32 = hashCell(vec2f(k,168.0));
            var ht: f32 = 0.28+0.78*seed+0.34*(scaleFactor()-1.0);
            var x: f32 = 0.776+0.22*k;
            if (i>1) { x = -x+0.33; }
            var v: vec2f = vec2f(p.x-x+(uniforms.travel-0.5)*0.89,p.y+0.5*scaleFactor()+0.11+0.1*uniforms.altitude)/ht;
            var a: f32 = pine(v,seed,phase,aa/ht);
            nearMask = max(nearMask,a);
            c = mix(c,vec3f(0.028,0.054,0.06),a);
        }
    }
    c = leaves(c,p,phase,aa,printed.a,nearMask);
    var fleck: f32 = hashCell(floor(pixel))-0.5;
    var fibre: f32 = noise2(p*vec2f(64.0,650.0))-0.5;
    var wash: f32 = strata(p*14.0)-0.5;
    var paper: vec3f = vec3f(0.985,0.954,0.865);
    c = mix(paper,c,0.82+0.24*uniforms.ink);
    c += (0.042*fleck+0.073*fibre+0.069*wash)*vec3f(uniforms.grain);
    return vec4f(clamp(c,vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
