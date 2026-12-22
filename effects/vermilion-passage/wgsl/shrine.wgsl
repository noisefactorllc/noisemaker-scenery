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
    return -0.291-0.073*(uniforms.altitude-0.5);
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
    var red: vec3f = vec3f(0.779,0.311,0.197);
    var umber: vec3f = vec3f(0.417,0.131,0.071);
    var black: vec3f = vec3f(0.151,0.141,0.119);
    var gold: vec3f = vec3f(0.96,0.674,0.295);
    var c: vec3f = bg;
    // Shorter posts stand behind the uprights in pairs.
    var x: f32 = abs(p.x);
    var brace: f32 = x-0.193;
    var postB: f32 = x-0.129;
    if (p.y<0.241) {
        var shaft: f32 = bar(vec2f(brace,p.y-0.089),vec2f(0.011,0.103),aa);
        var rear: f32 = bar(vec2f(postB,p.y-0.079),vec2f(0.008,0.083),aa);
        var rail: f32 = min(abs(p.y-0.046),abs(p.y-0.131));
        var tie: f32 = bar(vec2f(x-0.163,rail),vec2f(0.047,0.009),aa);
        c = mix(c,black,max(max(shaft,rear),tie));
        var paint: f32 = bar(vec2f(brace,p.y-0.091),vec2f(0.0087,0.098),aa);
        paint = max(paint,bar(vec2f(postB,p.y-0.084),vec2f(0.0057,0.073),aa));
        paint = max(paint,bar(vec2f(x-0.163,rail),vec2f(0.043,0.006),aa));
        c = mix(c,mix(umber,red,max(smoothstep(-0.013,0.004,brace),stroke(rail,0.005,aa))),paint);
        c = mix(c,black,bar(vec2f(brace,p.y-0.193+0.21*abs(brace)),vec2f(0.019,0.008),aa));
        c = mix(c,black,bar(vec2f(postB,p.y-0.157),vec2f(0.014,0.006),aa));
        c = mix(c,gold,bar(vec2f(brace,p.y-0.191),vec2f(0.013,0.001),aa));
    }
    var post: f32 = x-0.149+0.037*p.y;
    var span: f32 = 0.0179-0.012*p.y;
    var beam: f32 = stroke(abs(post),span,aa)*stroke(p.y,0.37,aa);
    var lacquer: vec3f = mix(umber,red,smoothstep(-0.62,-0.24,post/span));
    lacquer += vec3f(0.134,0.092,0.044)*stroke(abs(post-0.71*span),0.0015,aa);
    var grainLine: f32 = noise2(vec2f(616.0*post,p.y*13.0));
    lacquer *= 0.86+0.22*grainLine;
    c = mix(c,black,stroke(abs(post),span+0.002,aa)*stroke(p.y,0.37,aa));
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
    var arch: f32 = p.y-0.374-0.033*pow(x/0.284,3.0);
    c = mix(c,red,bar(vec2f(x,arch),vec2f(0.25,0.013),aa));
    c = mix(c,black,bar(vec2f(x,arch-0.017),vec2f(0.286,0.011+0.016*x),aa));
    c = mix(c,gold,bar(vec2f(x,arch-0.029-0.016*x),vec2f(0.286,0.001),aa)*0.89);
    var rib: f32 = sin(x*377.0);
    var tile: f32 = bar(vec2f(x,arch-0.018),vec2f(0.263,0.009),aa)*smoothstep(0.51,0.87,rib);
    c = mix(c,vec3f(0.291,0.331,0.273),tile);
    var roof: f32 = arch-0.028-0.017*x;
    c = mix(c,vec3f(0.239,0.301,0.267),bar(vec2f(x,roof),vec2f(0.289,0.0061),aa));
    c = mix(c,black,bar(vec2f(x,roof-0.007),vec2f(0.291,0.0017),aa));
    c = mix(c,gold,bar(vec2f(x,roof-0.004),vec2f(0.29,0.00071),aa)*0.591);
    c = mix(c,black,bar(vec2f(x,arch-0.018),vec2f(0.053,0.017),aa));
    c = mix(c,red,bar(vec2f(x,arch-0.016),vec2f(0.049,0.011),aa));
    // A scalloped band carved into the underside of the lacquered roof.
    var scallop: f32 = length(vec2f((fract(x*63.0)-0.5)/63.0,arch+0.001));
    var lip: f32 = bar(vec2f(x,arch+0.006),vec2f(0.25,0.006),aa);
    c = mix(c,umber,0.84*lip);
    c = mix(c,gold,0.371*lip*stroke(abs(scallop-0.0063),0.00084,aa));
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
    // Twist the strands along the catenary. A fold in each paper strip
    // reverses the direction of its edge and catches the pale sky.
    var line: f32 = p.y-0.222-2.811*x*x;
    if (x<0.143 && p.y>0.137 && p.y<0.314) {
        var a: f32 = p.x+0.049*(p.x*19.7)*x*x;
        var cord: f32 = fract(57.71*(a+line*0.417));
        var w: f32 = 0.0081+0.0013*cos(6.283185*cord);
        c = mix(c,black,stroke(abs(line),w+0.00171,aa));
        var flax: f32 = 0.377+0.411*cos(4.71*(cord-0.417))+0.13*cos(line*411.0);
        var straw: vec3f = mix(vec3f(0.417,0.237,0.107),vec3f(0.997,0.871,0.579),flax);
        c = mix(c,straw,stroke(abs(line),w,aa));
        var knot: f32 = floor((p.x+0.019)/0.038);
        var dy: f32 = p.y-0.222-2.811*knot*knot*0.038*0.038;
        var dx: f32 = p.x-0.038*knot+dy*0.23*uniforms.breeze*sin(phase*4.0+knot);
        var pleat: f32 = -dy*63.0;
        var val: f32 = fract(pleat);
        var stripe: f32 = fract(floor(pleat)*0.5);
        if (abs(knot)==1.0) {
            var zig: f32 = dx+(val-0.5)*(0.011-0.047*stripe);
            var strip: vec2f = vec2f(zig,dy+0.031);
            c = mix(c,black,bar(strip,vec2f(0.0067,0.026),aa));
            var ivory: vec3f = mix(vec3f(0.997,0.967,0.871),vec3f(0.717,0.691,0.577),stripe+0.331*val);
            c = mix(c,ivory,bar(strip,vec2f(0.0051,0.0247),aa));
        } else if (abs(knot)<2.5) {
            var tail: f32 = abs(dx)+0.231*dy;
            var bunch: f32 = max(tail-0.001,abs(dy+0.027)-0.019);
            c = mix(c,black,stroke(bunch,0.0019,aa));
            c = mix(c,straw,stroke(bunch,0.0,aa));
            c = mix(c,umber,bar(vec2f(dx,dy+0.015),vec2f(0.0061,0.0027),aa));
        }
    }
    // Ribbed paper lanterns swing below the tie beam of the gate.
    // Use the same rotation for the knot, the shade and its silk tassel.
    if (x>0.031 && x<0.159 && p.y>0.099 && p.y<0.291) {
        var side: f32 = 2.0*step(0.0,p.x)-1.0;
        var turn: f32 = uniforms.breeze*(0.127*sin(3.0*phase+side)+0.044*cos(7.0*phase+side));
        var delta: vec2f = p-vec2f(side*0.097,0.259);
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
    var front: f32 = 0.435+0.119*cos(9.0*v.x)+0.071*cos(20.0*v.x+1.4);
    var canopy: f32 = length(vec2f(v.x,v.y-front*0.43));
    var dry: f32 = noise2(v*vec2f(17.0,10.0));
    var fine: f32 = noise2(v*vec2f(53.0,34.0));
    var edge: f32 = canopy+0.241*(dry-0.5)+0.105*(fine-0.5);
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
// Layered planes of warm granite. A single broken outline encloses
// the lighter top facet, iron seams and dark contact wash.
fn boulder(paper: vec3f, p: vec2f, pos: vec2f, scale: vec2f, seed: f32, aa: f32) -> vec3f {
    var q: vec2f = (p-pos)/scale;
    if (abs(q.x)>1.331 || abs(q.y)>1.331) { return paper; }
    var v: vec2f = q;
    v.x += (0.211-0.431*seed)*q.y;
    var f: f32 = strata(v*3.13+vec2f(13.7*seed));
    var n: f32 = noise2(v*17.71);
    var h: f32 = max(abs(v.x)*0.931+0.149*abs(v.y),abs(v.y)+0.171*abs(v.x));
    var d: f32 = max(h,0.771*abs(v.x-0.119)+0.73*abs(v.y));
    d += 0.231*(f-0.47)+0.037*(n-0.51)-0.947;
    var px: f32 = aa/scale.y;
    var crack: f32 = abs(v.x+0.317*v.y+0.379*seed+0.317*f-0.31);
    var ridge: f32 = q.y+0.217*q.x-0.119+0.541*(f-0.49);
    var stone: vec3f = mix(vec3f(0.229,0.237,0.199),vec3f(0.763,0.671,0.547),smoothstep(-0.611,0.371,ridge));
    stone *= 0.711+0.417*f+0.177*n;
    stone = mix(stone,vec3f(0.231,0.307,0.133),smoothstep(0.73,1.11,n+0.71*ridge)*0.81);
    var shadow: f32 = stroke(crack,0.011,px)*smoothstep(-0.27,0.19,ridge);
    var joinLine: f32 = stroke(abs(ridge),0.023,px)*smoothstep(0.17,0.61,f);
    stone *= (1.0-0.591*shadow)*(1.0-0.311*joinLine);
    var c: vec3f = mix(paper,vec3f(0.147,0.131,0.103),stroke(d,0.037,px));
    c = mix(c,stone,stroke(d,-0.031,px));
    return c;
}
fn blades(paper: vec3f, p: vec2f, seed: f32, phase: f32, px: f32) -> vec3f {
    if (abs(p.x)>0.047 || p.y<0.0 || p.y>0.069) { return paper; }
    var lean: f32 = 0.157*uniforms.breeze*sin(phase*3.0+seed);
    var mass: f32 = 0.0;
    for (var i: i32 = 0; i<9; i++) {
        var id: f32 = f32(i);
        var a: f32 = (id-4.0)/4.0;
        var rand: f32 = hashCell(vec2f(id,seed));
        var lengthY: f32 = 0.017+0.037*(1.0-a*a)*(0.57+0.431*rand);
        var v: f32 = p.y/lengthY;
        if (v>=1.0) { continue; }
        var x: f32 = 0.043*lean*v*v+0.041*a*v*(0.411+0.41*v);
        var blade: f32 = stroke(abs(p.x-x),0.00161*(1.0-v),px);
        mass = max(mass,blade*(0.43+0.57*rand));
    }
    return mix(paper,vec3f(0.117,0.181,0.063),mass);
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = sheet(pixel);
    var c: vec3f = textureLoad(rangeTex,vec2i(pixel),0).rgb;
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var aa: f32 = scaleFactor()/uniforms.resolution.y;
    // Pull the dolly back inside the paper when a portrait crop narrows it.
    var pan: f32 = (uniforms.travel-0.5)*0.349/scaleFactor();
    var zoom: f32 = 0.887+0.221*uniforms.approach;
    var world: vec2f = vec2f(p.x/zoom+pan+0.007/scaleFactor(),(p.y-river())/zoom);
    if (world.y<0.0 || world.y>0.747+aa) { return vec4f(c,0.0); }
    var isle: vec2f = vec2f(world.x-0.643-0.817*pan,world.y-0.114);
    // Beyond the upper ledge, only the lintel and pagoda can cover a pixel.
    if (world.y>0.467+aa && abs(world.x)>0.312 && abs(isle.x)>0.161) {
        return vec4f(c,0.0);
    }
    var dark: vec3f = vec3f(0.113,0.099,0.071);
    var q: vec2f = world;
    var rough: f32 = 0.0;
    var grit: f32 = 0.0;
    if (world.y<0.30+aa) {
        rough = strata(q*vec2f(10.0,19.0));
        grit = noise2(q*vec2f(180.0,96.0));
    }
    var distant: vec3f = c;

    var slate: vec3f = vec3f(0.207,0.249,0.217);
    var behind: vec3f = c;
    // A projecting headland reaches the far bank. Carry the same
    // foot and roof profile into its rippled image below the shore.
    var ripple: f32 = 0.0;
    var waveline: f32 = 0.0071*(noise2(isle*vec2f(71.0,11.17))-0.47);
    var reflection: f32 = max(0.0,waveline-isle.y);
    if (reflection>0.0) {
        ripple = strata(isle*vec2f(11.13,181.1)+vec2f(sin(phase),cos(phase)))-0.5;
        isle += vec2f(0.073*ripple,(3.273+1.211*ripple)*reflection);
    }
    if (abs(isle.x)<0.53) {
        var xx: f32 = isle.x+0.061*isle.y;
        var fog: f32 = strata(isle*vec2f(9.11,53.1));
        var gr: f32 = strata(isle*vec2f(17.3,21.1));
        var stepX: f32 = xx+0.043*(gr-0.53);
        var flank: f32 = smoothstep(0.021,0.291,abs(stepX-0.031));
        var cliff: f32 = 0.217-0.311*flank+0.19*max(stepX,0.0)-0.11*smoothstep(0.311,0.47,abs(stepX));
        cliff += (0.119*gr+0.057*fog-0.081)*smoothstep(0.041,0.11,abs(xx));
        var shadow: f32 = smoothstep(0.073,0.237,abs(xx));
        var wash: f32 = strata(isle*vec2f(61.3,23.1)+vec2f(0.67*gr));
        var slope: f32 = 0.41*gr+0.211*wash+0.317*fog;
        var verdure: vec3f = mix(slate,vec3f(0.713,0.679,0.441),smoothstep(0.231,0.671,slope));
        var terrace: f32 = smoothstep(0.31,0.69,gr+0.231*(wash-0.43));
        verdure = mix(verdure,vec3f(0.739,0.647,0.517),0.711*terrace*shadow);
        verdure *= 0.719+0.437*wash;
        var route: f32 = isle.x+0.019+0.043*sin(47.1*isle.y)+0.017*(gr-0.49);
        var path: f32 = stroke(abs(route),0.011+0.021*isle.y,0.007);
        var tread: f32 = abs(fract(isle.y*111.0+0.31*gr)-0.5);
        var trail: vec3f = vec3f(0.719,0.627,0.49)*(0.57+0.47*wash+0.17*smoothstep(0.21,0.31,tread));
        verdure = mix(verdure,trail,path*smoothstep(0.021,0.11,isle.y));
        var cover: f32 = stroke(isle.y,cliff,aa*1.7);
        c = mix(c,verdure,cover);
        if (isle.y<0.351) {
            for (var j: i32 = 0; j<9; j++) {
                var k: f32 = f32(j);
                var seed: f32 = hashCell(vec2f(k,171.0));
                var side: f32 = 2.0*step(0.5,fract(0.5*k))-1.0;
                var x: f32 = side*(0.069+0.021*k+0.017*seed);
                var y: f32 = 0.171-0.249*smoothstep(0.021,0.291,abs(x-0.031))+0.14*max(x,0.0);
                var root: vec2f = vec2f(x,max(0.013,y));
                var h: f32 = 0.073+0.089*seed;
                var b: vec2f = (isle-root)/h;
                var pineInk: f32 = pine(b,seed,phase,aa/h);
                c = mix(c,mix(vec3f(0.179,0.211,0.119),vec3f(0.349,0.357,0.217),wash),pineInk);
                c = boulder(c,isle,root,vec2f(0.081,0.067)*(0.33+0.819*seed),seed,aa);
            }
        }
    }
    if (abs(isle.x)<0.151 && isle.y>0.143 && isle.y<0.611) {
        var px: f32 = aa/zoom;
        var x: f32 = abs(isle.x);
        var copper: vec3f = vec3f(0.697,0.457,0.271);
        var shade: vec3f = vec3f(0.311,0.181,0.119);
        // Stacked discs gather around the bronze mast above the ridge.
        var z: f32 = isle.y-0.469;
        var spire: f32 = bar(vec2f(x,z-0.049),vec2f(0.0021,0.064),px);
        var bead: f32 = abs(fract(z*111.0)-0.5);
        var rings: f32 = stroke(x,0.011-0.083*z,px)*stroke(bead,0.201,px*89.0);
        rings *= smoothstep(0.011,0.017,z)*stroke(z,0.101,px);
        c = mix(c,shade,max(spire,rings));
        c = mix(c,copper,stroke(length(vec2f(x,z-0.114)),0.0041,px));
        for (var i: i32 = 0; i<5; i++) {
            var k: f32 = f32(i);
            var h: f32 = isle.y-0.237-0.047*k;
            if (h < -0.071 || h>0.061) { continue; }
            var w: f32 = 0.113-0.0097*k;
            var a: f32 = x/w;
            if (a>1.119) { continue; }
            var peak: f32 = (0.017+0.023*step(3.5,k))*exp(-a*2.31)+0.017*a*a*a*a;
            var rib: f32 = h-peak;
            var wall: f32 = bar(vec2f(x,h+0.021),vec2f(0.391*w,0.034),px);
            c = mix(c,shade,wall);
            var column: f32 = isle.x*3.47/w;
            var bay: f32 = abs(fract(column)-0.5);
            var lit: f32 = bar(vec2f(x,h+0.029),vec2f(0.337*w,0.013),px);
            lit *= stroke(bay,0.381,px*3.11/w);
            var cell: f32 = hashCell(vec2f(floor(column)+24.0,k+7.0));
            lit *= 0.613+0.297*cell+0.087*sin(phase*2.0+cell*31.0);
            c = mix(c,vec3f(1.0,0.801,0.511),lit);
            var beam: f32 = bar(vec2f(x,h+0.031),vec2f(0.471*w,0.0027),px);
            var rail: f32 = max(beam,bar(vec2f(x,h+0.026),vec2f(0.461*w,0.0097),px)*stroke(bay,0.109,px*3.37/w));
            c = mix(c,shade,rail);
            c = mix(c,copper,bar(vec2f(x,h+0.019),vec2f(0.487*w,0.0011),px));
            var thickness: f32 = 0.017-0.011*a;
            var eave: f32 = max(x-w,abs(rib)-thickness);
            var tiles: f32 = abs(fract(x*117.0)-0.5);
            c = mix(c,shade,stroke(eave,0.0021,px));
            var roof: vec3f = mix(slate,vec3f(0.431,0.471,0.411),0.39+tiles);
            c = mix(c,roof,stroke(eave,0.0,px));
            c = mix(c,copper,bar(vec2f(x,rib+thickness-0.001),vec2f(w,0.001),px));
            var bell: f32 = bar(vec2f(x-w*0.911,h-0.001),vec2f(0.001,0.011),px);
            c = mix(c,shade,bell);
            c = mix(c,copper,stroke(length(vec2f(x-w*0.911,h+0.011)),0.0031,px));
        }
    }
    var haze: f32 = 1.0-smoothstep(0.0,0.111,isle.y);
    c = mix(c,behind,0.417*haze);
    if (reflection>0.0) {
        var blend: f32 = mix(0.0,0.577+0.097*smoothstep(0.017,0.11,reflection),smoothstep(0.0,0.013,reflection));
        c = mix(c,behind,blend);
    }
    if (q.y<0.32 && abs(q.x)<0.54) {
        for (var i: i32 = 0;i<8;i++) {
            var k: f32 = f32(i);
            var seed: f32 = hashCell(vec2f(k,42.0));
            var tx: f32 = 0.241+0.033*k;
            if (i>3) { tx = -tx+0.127; }
            var b: vec2f = vec2f(tx,0.074-0.28*(abs(tx)-0.17));
            var ht: f32 = 0.097+0.101*seed;
            var branch: vec3f = mix(vec3f(0.131,0.151,0.077),vec3f(0.467,0.479,0.271),smoothstep(0.037,0.17,q.y)*(0.31+0.69*noise2(q*vec2f(177.13,291.11))));
            c = mix(c,branch,pine((q-b)/ht,seed,phase,aa/ht));
        }
    }

    var local: vec2f = vec2f(q.x,(q.y-0.093)*1.111);
    c = torii(c,local,aa/zoom,phase);
    var ax: f32 = abs(q.x);
    var px: f32 = aa/zoom;
    if (q.y<0.189 && ax<0.49) {
        var stairs: f32 = 0.153-0.39*q.y;
        var shelf: f32 = 0.097-0.497*max(0.0,ax-0.239);
        var weeds: f32 = 0.059*(rough-0.5)+0.029*(grit-0.41);
        var land: f32 = q.y-shelf-weeds;
        land = max(land,q.y-0.091-0.061*smoothstep(0.123,0.227,ax));
        land = max(land,ax-0.409+0.017*rough);
        var shade: f32 = smoothstep(0.21,0.691,rough+0.431*(grit-0.531));
        var island: vec3f = mix(vec3f(0.179,0.203,0.113),vec3f(0.563,0.571,0.316),shade);
        island *= 0.697+0.339*grit+0.129*smoothstep(0.031,0.097,q.y);
        c = mix(c,dark,stroke(land,0.0017,px));
        c = mix(c,island,stroke(land,0.0,px));
        var bank: vec2f = vec2f(ax,q.y);
        var signX: f32 = 2.0*step(0.0,q.x)-1.0;
        for (var j: i32 = 0; j<9; j++) {
            var id: f32 = f32(j);
            var seed: f32 = hashCell(vec2f(id,signX+3.0));
            var x: f32 = 0.181+0.097*f32(j%3)+0.079*(seed-0.5);
            var y: f32 = 0.079-0.031*floor(id/3.0)-0.31*(x-0.179);
            var extent: vec2f = vec2f(0.029+0.053*seed,0.017+0.043*seed*seed);
            var root: vec2f = vec2f(x,max(0.003,y));
            c = boulder(c,bank,root,extent,seed,px);
            c = blades(c,bank-root-vec2f(0.011,extent.y*0.49),id+3.0*signX,phase,px);
        }
        var paving: f32 = q.y+0.00073*(grit-0.5);
        var stepId: f32 = min(4.0,floor(max(0.0,paving)*61.1));
        var v: f32 = clamp(paving*61.1-stepId,0.0,1.0);
        var cut: f32 = ax-stairs;
        var gap: f32 = abs(fract((q.x+0.0023*(rough-0.5))*(8.131+stepId*0.57)+0.417*stepId)-0.5);
        var ashlar: f32 = 0.23*rough+0.131*grit+0.061*smoothstep(0.173,0.53,gap);
        var tread: vec3f = vec3f(0.537,0.468,0.357)+vec3f(ashlar);
        tread *= 0.637+0.299*smoothstep(0.231,0.473,v);
        tread *= 1.0-0.611*stroke(gap,0.007,9.0*px);
        tread *= 1.0-0.53*stroke(min(v,1.0-v),0.067,px*53.0);
        tread += vec3f(0.151*stroke(abs(v-0.47),0.037,51.0*px));
        var crossJoint: f32 = abs(fract(paving*147.0)-0.5);
        var tileTop: f32 = smoothstep(0.081,0.084,paving);
        tread *= 1.0-tileTop*0.341*stroke(crossJoint,0.041,px*111.0);
        var seam: f32 = max(cut,q.y-0.097);
        c = mix(c,tread,stroke(seam,0.0,px));
        var kerb: f32 = max(abs(cut-0.013)-0.013,q.y-0.089);
        c = mix(c,dark,stroke(kerb,0.0011,px));
        c = mix(c,vec3f(0.417,0.397,0.317)+vec3f(ashlar-0.091),stroke(kerb,-0.0017,px));
        c *= 1.0-0.411*bar(vec2f(cut-0.019,q.y-0.043),vec2f(0.004,0.043),px);
        c = mix(c,vec3f(0.907,0.813,0.641),bar(vec2f(cut-0.004,q.y-0.043),vec2f(0.002,0.041),px));
        var lip: f32 = 0.0017*sin(q.x*137.1)+0.0091*rough+0.0031*grit;
        c = mix(c,vec3f(0.471,0.439,0.311),stroke(q.y,lip,px)*stroke(ax,0.397,0.041));
    }
    // A jointed stone shaft, flared canopy and a pierced firebox.
    var lamp: vec2f = vec2f(abs(q.x)-0.229,q.y-0.169);
    if (abs(lamp.x)<0.071 && abs(lamp.y)<0.131) {
        var x: f32 = abs(lamp.x);
        var y: f32 = lamp.y;
        var b: f32 = 0.009+0.011*smoothstep(0.041,0.071,-y);
        var stem: f32 = max(x-b,abs(y+0.053)-0.033);
        var base: f32 = max(x-0.031,abs(y+0.089)-0.006);
        var sill: f32 = max(x-0.031,abs(y+0.023)-0.0049);
        var window: f32 = max(x-0.019,abs(y)-0.019);
        var flare: f32 = 0.019+0.027*exp(-59.11*x)+0.0047*smoothstep(0.031,0.043,x);
        var roof: f32 = max(x-0.041,abs(y-flare)-0.0059-0.151*(0.039-x));
        var ball: f32 = length(lamp-vec2f(0.0,0.057))-0.0091;
        var d: f32 = min(min(min(stem,base),sill),min(window,min(roof,ball)));
        var grainLine: f32 = noise2(lamp*211.0);
        var stone: vec3f = vec3f(0.321,0.301,0.243)+vec3f(0.23*grainLine+0.171*smoothstep(-0.009,0.003,lamp.x));
        c = mix(c,dark,stroke(d,0.0019,px));
        c = mix(c,stone,stroke(d,0.0,px));
        c = mix(c,dark,bar(lamp,vec2f(0.014,0.014),px));
        c = mix(c,dark,bar(vec2f(x,y+0.035),vec2f(0.017,0.002),px));
        var slit: f32 = bar(vec2f(x-0.0053,y),vec2f(0.0043,0.011),px);
        var warmth: vec3f = vec3f(1.0,0.71+0.09*cos(phase*7.0+13.0*q.x),0.209);
        c = mix(c,warmth,slit);
        c += vec3f(0.34,0.139,0.018)*exp(-2137.0*dot(lamp,lamp));
    }
    var mask: f32 = smoothstep(0.014,0.21,length(c-distant));
    return vec4f(c,mask);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
