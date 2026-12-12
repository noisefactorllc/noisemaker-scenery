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
@group(0) @binding(1) var rangeTex: texture_2d<f32>;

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

fn bar(v: vec2f, extent: vec2f, aa: f32) -> f32 {
    var d: vec2f = abs(v)-extent;
    return stroke(max(d.x,d.y),0.0,aa);
}

fn twig(p: vec2f, a: vec2f, b: vec2f, ra: f32, rb: f32, aa: f32) -> f32 {
    var ax: vec2f = b-a;
    var t: f32 = clamp(dot(p-a,ax)/dot(ax,ax),0.0,1.0);
    return stroke(length(p-a-t*ax),mix(ra,rb,t),aa);
}

// Tapered posts, scarf joints, a rope with suspended paper offerings,
// and the swept silhouette of the black coping.
fn torii(bg: vec3f, p: vec2f, aa: f32, phase: f32) -> vec3f {
    if (abs(p.x)>0.31 || p.y<0.0 || p.y>0.46) { return bg; }
    var red: vec3f = vec3f(0.80,0.102,0.054);
    var umber: vec3f = vec3f(0.44,0.052,0.040);
    var black: vec3f = vec3f(0.037,0.048,0.051);
    var gold: vec3f = vec3f(0.96,0.674,0.295);
    var c: vec3f = bg;
    var x: f32 = abs(p.x);
    var post: f32 = x-0.157+0.066*p.y;
    var span: f32 = 0.0208-0.014*p.y;
    var beam: f32 = stroke(abs(post),span,aa)*stroke(p.y,0.37,aa);
    var lacquer: vec3f = mix(umber,red,smoothstep(-0.62,-0.24,post/span));
    lacquer += vec3f(0.134,0.092,0.044)*stroke(abs(post-0.71*span),0.0015,aa);
    var grainLine: f32 = noise2(vec2f(616.0*post,p.y*13.0));
    lacquer *= 0.86+0.22*grainLine;
    c = mix(c,lacquer,beam);
    var foot: f32 = bar(vec2f(post,p.y-0.046),vec2f(0.024,0.037),aa);
    foot = max(foot,bar(vec2f(post,p.y-0.009),vec2f(0.032,0.01),aa));
    foot = max(foot,bar(vec2f(post,p.y-0.083),vec2f(0.027,0.003),aa));
    c = mix(c,black,foot);
    c = mix(c,gold,beam*stroke(abs(p.y-0.091),0.0016,aa));
    c = mix(c,black,bar(vec2f(post,p.y-0.346),vec2f(0.029,0.009),aa));
    c = mix(c,umber,bar(vec2f(post,p.y-0.359),vec2f(0.036,0.006),aa));
    c = mix(c,umber,bar(vec2f(x,p.y-0.288),vec2f(0.204,0.013),aa));
    c = mix(c,red,bar(vec2f(x,p.y-0.291),vec2f(0.205,0.010),aa));
    c = mix(c,black,bar(vec2f(x-0.192,p.y-0.289),vec2f(0.005,0.013),aa));
    c = mix(c,gold,bar(vec2f(x,p.y-0.331),vec2f(0.026,0.045),aa));
    c = mix(c,black,bar(vec2f(x,p.y-0.331),vec2f(0.022,0.041),aa));

    // Highlights gather on the engraved caps of the posts.
    var metal: f32 = bar(vec2f(post,p.y-0.077),vec2f(0.022,0.0038),aa);
    metal = max(metal,bar(vec2f(post,p.y-0.019),vec2f(0.022,0.0014),aa));
    c = mix(c,vec3f(0.74,0.391,0.134),metal);
    c = mix(c,gold,stroke(length(vec2f(post,p.y-0.05)),0.0035,aa));
    var arch: f32 = p.y-0.374-0.052*pow(x/0.284,3.0);
    c = mix(c,red,bar(vec2f(x,arch),vec2f(0.25,0.013),aa));
    c = mix(c,black,bar(vec2f(x,arch-0.017),vec2f(0.286,0.011+0.016*x),aa));
    c = mix(c,gold,bar(vec2f(x,arch-0.029-0.016*x),vec2f(0.286,0.001),aa)*0.89);
    var rib: f32 = sin(x*377.0);
    var tile: f32 = bar(vec2f(x,arch-0.018),vec2f(0.263,0.009),aa)*smoothstep(0.51,0.87,rib);
    c = mix(c,vec3f(0.222,0.219,0.184),tile);
    // A scalloped band carved into the underside of the lacquered roof.
    var scallop: f32 = length(vec2f((fract(x*63.0)-0.5)/63.0,arch+0.001));
    var lip: f32 = bar(vec2f(x,arch+0.006),vec2f(0.25,0.006),aa);
    c = mix(c,umber,0.84*lip);
    c = mix(c,gold,0.79*lip*stroke(abs(scallop-0.0063),0.00084,aa));
    // Gilded plum blossom crest recessed in the lintel.
    var seal: vec2f = p-vec2f(0.0,0.328);
    if (length(seal)<0.023) {
        var dist: f32 = length(seal);
        var blossom: f32 = abs(dist-0.017);
        for (var i: i32 = 0; i<5; i++) {
            var a: f32 = 1.25663706*f32(i);
            blossom = min(blossom,length(seal-0.0072*vec2f(sin(a),cos(a)))-0.0030);
        }
        c = mix(c,gold,stroke(blossom,0.00105,aa));
    }
    // Copper heads on the ends of the lintel and on the top rail.
    c = mix(c,gold,stroke(length(vec2f(x-0.146,p.y-0.292)),0.004,aa));
    c = mix(c,gold,bar(vec2f(x-0.268,arch-0.017),vec2f(0.0022,0.014),aa));
    var line: f32 = p.y-0.213-2.18*x*x;
    if (x<0.132) {
        c = mix(c,black,stroke(abs(line),0.0036,aa));
        c = mix(c,gold,stroke(abs(line-0.002),0.0017,aa));
        var knot: f32 = floor((p.x+0.024)/0.048);
        var dy: f32 = p.y-0.213-2.18*knot*knot*0.048*0.048;
        var dx: f32 = p.x-0.048*knot+dy*0.26*uniforms.breeze*sin(phase*4.0+knot)+0.0031*(fract(floor(dy*131.0)*0.5)-0.25)*3.0;
        c = mix(c,black,bar(vec2f(dx,dy+0.019),vec2f(0.0047,0.019),aa));
        c = mix(c,vec3f(1.0,0.933,0.764),bar(vec2f(dx,dy+0.02),vec2f(0.0036,0.015),aa));
    }
    // Ribbed paper lanterns swing from the curved tips of the gate.
    // Use the same rotation for the knot, the shade and its silk tassel.
    if (x>0.168 && x<0.30 && p.y>0.24 && p.y<0.42) {
        var side: f32 = sign(p.x);
        var turn: f32 = uniforms.breeze*(0.127*sin(3.0*phase+side)+0.044*cos(7.0*phase+side));
        var delta: vec2f = p-vec2f(side*0.229,0.391);
        var lamp: vec2f = vec2f(dot(delta,vec2f(cos(turn),sin(turn))),dot(delta,vec2f(-sin(turn),cos(turn))));
        lamp.y += 0.074;
        var hang: f32 = stroke(abs(lamp.x),0.0015,aa)*bar(lamp-vec2f(0.0,0.046),vec2f(0.003,0.029),aa);
        var y: f32 = lamp.y+0.038;
        var trail: f32 = lamp.x+0.006*uniforms.breeze*sin(phase*5.0+side+39.0*y)*smoothstep(0.0,0.016,-y);
        var braid: f32 = bar(vec2f(trail,y),vec2f(0.0031-0.055*y,0.012),aa);
        c = mix(c,red,braid);
        c = mix(c,black,hang);
        c = mix(c,gold,stroke(length(lamp-vec2f(0.0,0.064)),0.0037,aa));
        var shade: f32 = length(lamp*vec2f(1.0,0.69));
        c = mix(c,black,stroke(shade,0.0178,aa));
        var shine: f32 = stroke(length((lamp+vec2f(0.003,0.0))*vec2f(1.0,0.58)),0.006,0.009);
        var reeds: f32 = cos(lamp.y*1000.0+3.0*lamp.x*lamp.x*1530.0);
        var light: vec3f = mix(red,vec3f(1.0,0.79,0.337),shine)*(0.92+0.084*reeds);
        c = mix(c,light,stroke(shade,0.0158,aa));
        var cap: f32 = bar(vec2f(lamp.x,abs(lamp.y)-0.022),vec2f(0.0107,0.0034),aa);
        c = mix(c,black,cap);
        c = mix(c,gold,bar(vec2f(lamp.x,abs(lamp.y)-0.023),vec2f(0.009,0.00084),aa));
        c = mix(c,gold,stroke(length(lamp+vec2f(0.0,0.029)),0.0031,aa));
        c = mix(c,umber,0.69*bar(vec2f(trail+0.0016,y+0.003),vec2f(0.00071,0.009),aa));
    }
    return c;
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
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = sheet(pixel);
    var c: vec3f = textureLoad(rangeTex,vec2i(pixel),0).rgb;
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var aa: f32 = scaleFactor()/uniforms.resolution.y;
    // Pull the dolly back inside the paper when a portrait crop narrows it.
    var pan: f32 = (uniforms.travel-0.5)*0.83/scaleFactor();
    var zoom: f32 = 0.77+0.34*uniforms.approach;
    var world: vec2f = vec2f(p.x/zoom+pan+0.124/scaleFactor(),(p.y-river())/zoom);
    if (world.y<0.0 || world.y>0.60+aa) { return vec4f(c,0.0); }
    var isle: vec2f = vec2f(world.x-0.71-0.32*pan,world.y);
    // Beyond the upper ledge, only the lintel and pagoda can cover a pixel.
    if (world.y>0.32+aa && abs(world.x)>0.312 && abs(isle.x)>0.141) {
        return vec4f(c,0.0);
    }
    var dark: vec3f = vec3f(0.038,0.075,0.075);
    var q: vec2f = world;
    var rough: f32 = 0.0;
    var grit: f32 = 0.0;
    if (world.y<0.30+aa) {
        rough = strata(q*vec2f(10.0,19.0));
        grit = noise2(q*vec2f(180.0,96.0));
    }
    var rock: f32 = 0.116-0.28*max(0.0,abs(q.x)-0.17)+0.069*(rough-0.5)+0.017*(grit-0.5);
    var distant: vec3f = c;
    var hill: f32 = 0.23-0.61*abs(isle.x)+0.089*(rough-0.5)+0.019*(grit-0.5);
    var slate: vec3f = vec3f(0.125,0.232,0.227);
    c = mix(c,mix(slate,vec3f(0.33,0.411,0.376),rough),stroke(world.y,hill,aa));
    if (abs(isle.x)<0.14 && isle.y>0.16 && isle.y<0.56) {
        var px: f32 = aa/zoom;
        var x: f32 = abs(isle.x);
        var copper: vec3f = vec3f(0.711,0.487,0.236);
        var shade: vec3f = vec3f(0.095,0.180,0.183);
        // Stacked discs gather around the bronze mast above the ridge.
        var z: f32 = isle.y-0.453;
        var spire: f32 = bar(vec2f(x,z-0.030),vec2f(0.0021,0.047),px);
        var bead: f32 = abs(fract(z*142.0)-0.5);
        var rings: f32 = stroke(x,0.013-0.14*z,px)*stroke(bead,0.19,px*112.0);
        rings *= smoothstep(0.01,0.015,z)*stroke(z,0.066,px);
        c = mix(c,shade,max(spire,rings));
        c = mix(c,copper,stroke(length(vec2f(x,z-0.074)),0.0049,px));
        for (var i: i32 = 0; i<4; i++) {
            var k: f32 = f32(i);
            var h: f32 = isle.y-0.264-0.054*k;
            if (h < -0.078 || h>0.055) { continue; }
            var w: f32 = 0.123-0.018*k;
            var a: f32 = x/w;
            if (a>1.06) { continue; }
            var peak: f32 = 0.033*exp(-a*3.0)+0.024*a*a*a*a;
            var rib: f32 = h-peak;
            var wall: f32 = bar(vec2f(x,h+0.037),vec2f(0.46*w,0.038),px);
            c = mix(c,shade,wall);
            var column: f32 = isle.x*78.0;
            var bay: f32 = abs(fract(column)-0.5);
            var lit: f32 = bar(vec2f(x,h+0.024),vec2f(0.407*w,0.011),px);
            lit *= stroke(bay,0.382,px*61.0);
            var cell: f32 = hashCell(vec2f(floor(column)+24.0,k+7.0));
            lit *= 0.53+0.37*cell+0.088*sin(phase*2.0+cell*31.0);
            c = mix(c,vec3f(1.0,0.77,0.381),lit);
            var rail: f32 = bar(vec2f(x,h+0.037),vec2f(0.57*w,0.0021),px);
            rail = max(rail,bar(vec2f(x,h+0.033),vec2f(0.557*w,0.0064),px)*stroke(bay,0.073,px*56.0));
            c = mix(c,shade,rail);
            c = mix(c,copper,bar(vec2f(x,h+0.028),vec2f(0.563*w,0.001),px)*0.74);
            var eave: f32 = bar(vec2f(x,rib),vec2f(w,0.013*(1.0-0.78*a)),px);
            var tiles: f32 = abs(fract(x*103.0)-0.5);
            c = mix(c,mix(shade,slate,0.28+1.1*tiles),eave);
            c = mix(c,copper,eave*stroke(abs(rib-0.011+0.010*a),0.0012,px)*0.8);
            var bell: f32 = bar(vec2f(x-w*0.918,h-0.007),vec2f(0.001,0.010),px);
            c = mix(c,shade,bell);
            c = mix(c,copper,stroke(length(vec2f(x-w*0.918,h+0.004)),0.0035,px));
        }
    }
    if (q.y<0.32 && abs(q.x)<0.54) {
        for (var i: i32 = 0;i<8;i++) {
            var k: f32 = f32(i);
            var seed: f32 = hashCell(vec2f(k,42.0));
            var tx: f32 = 0.225+0.041*k;
            if (i>3) { tx = -tx+0.153; }
            var b: vec2f = vec2f(tx,0.074-0.28*(abs(tx)-0.17));
            var ht: f32 = 0.084+0.119*seed;
            c = mix(c,dark,pine((q-b)/ht,seed,phase,aa/ht));
        }
    }
    var local: vec2f = vec2f(q.x,q.y-0.124);
    c = torii(c,local,aa/zoom,phase);
    var stone: vec3f = mix(dark,vec3f(0.302,0.373,0.316),smoothstep(0.44,0.72,rough*0.75+0.25*grit));
    c = mix(c,stone,stroke(q.y,rock,aa));
    c = mix(c,dark,bar(vec2f(q.x,local.y+0.013),vec2f(0.208,0.017),aa));
    if (q.y<0.13) {
        var stepId: f32 = floor(q.y*80.0);
        var w: f32 = 0.131-stepId*0.004;
        var joints: f32 = 1.0-smoothstep(0.0,0.049,abs(fract(q.x*18.0+0.47*stepId)-0.5));
        var ns: f32 = 0.13*grit+0.095*rough-0.22*joints;
        ns -= 0.092*stroke(fract(q.y*80.0),0.21,0.12);
        ns += 0.07*noise2(vec2f(q.x*277.0,stepId))*stroke(abs(q.x),0.045,0.056);
        var steps: vec3f = vec3f(0.25,0.304,0.257)+vec3f(ns+0.27*smoothstep(0.71,0.81,fract(q.y*80.0)));
        c = mix(c,steps,stroke(abs(q.x),w,aa));
        c = mix(c,dark,stroke(abs(abs(q.x)-w),0.006,aa));
    }
    // The pair of carved stone lanterns catches warm light from the shrine.
    var lamp: vec2f = vec2f(abs(q.x)-0.180,q.y-0.166);
    if (abs(lamp.x)<0.046 && abs(lamp.y)<0.07) {
        var eaves: f32 = 0.021+0.012*exp(-abs(lamp.x)*149.0);
        var foot: f32 = bar(lamp+vec2f(0.0,0.034),vec2f(0.007,0.022),aa);
        foot = max(foot,bar(lamp+vec2f(0.0,0.018),vec2f(0.021,0.003),aa));
        foot = max(foot,bar(lamp+vec2f(0.0,0.046),vec2f(0.016,0.009),aa));
        foot = max(foot,bar(lamp,vec2f(0.014,0.017),aa));
        foot = max(foot,bar(lamp-vec2f(0.0,eaves),vec2f(0.025,0.005),aa));
        foot = max(foot,stroke(length(lamp-vec2f(0.0,0.04)),0.005,aa));
        c = mix(c,dark,foot);
        var slit: f32 = bar(vec2f(abs(lamp.x)-0.0053,lamp.y),vec2f(0.0038,0.012),aa);
        var warmth: vec3f = vec3f(1.0,0.71+0.09*cos(phase*7.0+13.0*q.x),0.209);
        c = mix(c,warmth,slit);
        var falloff: f32 = exp(-2490.0*dot(lamp,lamp));
        c += vec3f(0.34,0.139,0.018)*falloff;
    }
    // Store foreground coverage for the drifting petals.
    var mask: f32 = smoothstep(0.014,0.21,length(c-distant));
    return vec4f(c,mask);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
