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

fn stroke(d: f32, r: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(r-aa,r+aa,d);
}

// A wet stroke can turn sharply at the joint and taper to a dry point.
fn brush(p: vec2f, a: vec2f, b: vec2f, ra: f32, rb: f32) -> f32 {
    var axis: vec2f = b-a;
    var along: f32 = clamp(dot(p-a,axis)/max(0.00001,dot(axis,axis)),0.0,1.0);
    return length(p-a-along*axis)-mix(ra,rb,along);
}

// The shoulder, wrist and tips follow the same stroke with a delay.
// The near and far wings separate in projection as the pair banks.
fn primaries(bg: vec3f, q: vec2f, side: f32, beat: f32, bank: f32, aa: f32) -> vec3f {
    var lead: f32 = sin(beat);
    var wrist: f32 = sin(beat-0.47);
    var curl: f32 = sin(beat-0.86);
    var tilt: f32 = side*bank;
    var lift: f32 = 0.46*lead+tilt;
    var joint: vec2f = vec2f(-0.084+0.16*side,0.25*lift);
    var shoulder: vec2f = vec2f(-0.053,0.015);
    var bend: vec2f = joint+vec2f(0.114+0.134*side-0.063*cos(beat),0.31*(0.78*wrist+tilt));
    var fore: f32 = brush(q,shoulder,joint,0.093,0.118);
    var arm: f32 = brush(q,joint,bend,0.118,0.082);
    var wing: f32 = min(fore,arm);
    var jet: vec3f = vec3f(0.024,0.043,0.047);
    var shadow: vec3f = vec3f(0.46,0.55,0.514);
    var feather: vec3f = mix(vec3f(0.824,0.84,0.746),vec3f(1.0,0.977,0.863),0.5+0.5*side);
    var plume: f32 = 2.0;
    var barbs: f32 = 2.0;
    var groove: f32 = 2.0;
    for (var i: i32 = 0; i<9; i++) {
        var f: f32 = f32(i)*0.125;
        var s: f32 = sin(3.14159265*f);
        var base: vec2f = mix(bend,joint,f*0.63)+vec2f(0.018-0.116*f,0.0);
        var tip: vec2f = bend+vec2f(0.20*side-0.548*f+0.038,0.52*(0.84*curl+tilt)*(1.0-0.46*f+0.19*s));
        tip += vec2f(-0.039,0.04*side)*sin(beat-0.91-f*0.3);
        var elbow: vec2f = mix(base,tip,0.55)+vec2f(0.019,0.025*lift);
        var shaft: f32 = min(brush(q,base,elbow,0.059,0.052),brush(q,elbow,tip,0.052,0.001));
        var rootFeather: vec2f = mix(shoulder,bend,0.74-0.63*f)+vec2f(0.047,0.017*lift);
        var quill: vec2f = mix(elbow,base,0.66);
        barbs = min(barbs,brush(q,rootFeather,quill,0.002,0.011));
        plume = min(plume,shaft);
        groove = min(groove,brush(q,base,elbow,0.012,0.002));
    }
    var tips: vec3f = mix(jet,shadow,0.47*stroke(groove,0.0,aa));
    var c: vec3f = mix(bg,tips,stroke(plume,0.0,aa));
    var aft: vec2f = joint+vec2f(-0.12,-0.011);
    var cover: f32 = min(wing,min(brush(q,aft,bend,0.079,0.069),brush(q,shoulder,aft,0.086,0.079)));
    c = mix(c,jet,stroke(cover,0.012,aa));
    var stripe: f32 = stroke(groove,0.0,aa)*smoothstep(-0.12,-0.029,cover);
    feather = mix(feather,shadow,0.47*stripe+0.22*smoothstep(-0.074,0.0,cover));
    feather = mix(feather,shadow,0.68*stroke(barbs,0.0,aa));
    return mix(c,feather,stroke(cover,-0.007,aa));
}

fn crane(bg: vec3f, p: vec2f, companion: f32, phase: f32, aa: f32) -> vec3f {
    // The turn back to the start happens beyond either margin even when
    // the stage is unusually wide. The second crane follows its own arc.
    var halfSpan: f32 = 0.5*uniforms.resolution.x*aa+0.28;
    var passT: f32 = fract(uniforms.time+0.5+(0.132-0.239*companion)/(2.0*halfSpan));
    var x: f32 = (2.0*passT-1.0)*halfSpan;
    var glide: f32 = phase*2.0-0.68*companion;
    var beat: f32 = phase*(18.0+3.0*companion)+1.8*sin(glide)+0.97+1.61*companion;
    var y: f32 = 0.283+0.046*sin(glide)+0.017*cos(phase*3.0+companion)+0.073*companion-0.006*sin(beat-0.4);
    var span: f32 = (0.093+0.014*uniforms.flock)*(1.0-0.32*companion);
    var q: vec2f = (p-vec2f(x,y))/span;
    if (abs(q.x)>1.55 || abs(q.y)>1.55) { return bg; }
    var angle: f32 = 0.175*cos(glide)-0.104*sin(phase*3.0+companion);
    q = vec2f(q.x*cos(angle)+q.y*sin(angle),q.y*cos(angle)-q.x*sin(angle));
    var bank: f32 = 0.49+0.13*sin(phase+companion);
    var px: f32 = 0.78*aa/span;
    var c: vec3f = primaries(bg,q,1.0,beat,bank,px);
    var jet: vec3f = vec3f(0.021,0.043,0.052);
    var cream: vec3f = vec3f(1.0,0.976,0.859);
    // Trailing legs and hooked toes turn slightly with the breeze.
    for (var i: i32 = 0; i<2; i++) {
        var k: f32 = f32(i);
        var heel: vec2f = vec2f(-0.90-0.064*k,-0.075+0.048*k+0.027*sin(glide+0.55*k));
        var leg: f32 = brush(q,vec2f(-0.17,0.0),heel,0.014,0.007);
        var toe: f32 = brush(q,heel,heel-vec2f(0.09,0.038),0.015,0.002);
        c = mix(c,jet,stroke(min(leg,toe),0.0,px));
    }
    var body: f32 = min(brush(q,vec2f(-0.402,-0.016),vec2f(-0.022,0.0),0.022,0.117),
                     brush(q,vec2f(-0.022,0.0),vec2f(0.201,0.013),0.117,0.058));
    c = mix(c,jet,stroke(body,0.011,px));
    c = mix(c,mix(vec3f(0.655,0.72,0.69),cream,smoothstep(-0.092,-0.027,q.y)),stroke(body,-0.004,px));
    var head: vec2f = vec2f(0.729,0.116+0.031*sin(glide));
    var base: vec2f = vec2f(0.201,0.015);
    var bend: vec2f = vec2f(0.456,0.123);
    var bill: vec2f = head+vec2f(0.258,-0.018);
    var neck: f32 = min(brush(q,base,bend,0.051,0.027),brush(q,bend,head,0.027,0.031));
    var eye: f32 = length(q-head);
    c = mix(c,jet,stroke(min(neck,eye-0.048),0.004,px));
    c = mix(c,jet,stroke(brush(q,head,bill,0.021,0.0005),0.0,px));
    c = mix(c,cream,stroke(brush(q,bend+vec2f(0.0,0.017),head+vec2f(0.0,0.024),0.011,0.012),0.0,px));
    c = mix(c,vec3f(0.91,0.078,0.024),stroke(length((q-head-vec2f(-0.003,0.035))*vec2f(0.65,1.0)),0.03,px));
    c = mix(c,cream,stroke(eye,0.010,px));
    c = mix(c,vec3f(0.831,0.516,0.134),stroke(brush(q,head+vec2f(0.039,0.009),bill,0.008,0.0),0.0,px));
    return primaries(c,q,-1.0,beat,bank,px);
}

// Slow ridges and fast cliff faces cross one another along the gorge.
// Local rock coordinates keep the brush marks attached to each cliff.
fn mountain(p: vec2f, k: f32, phase: f32, aa: f32) -> vec4f {
    var x: f32 = p.x+(uniforms.travel-0.5)*(0.065+0.15*k)+k*3.7;
    var gap: f32 = 0.13+0.045*k;
    var m: f32 = x-3.7*k-0.09;
    var canyon: f32 = smoothstep(0.0,gap+0.24,abs(m));
    var w: f32 = 0.18+0.085*k;
    var id: f32 = floor(x/w);
    var u: f32 = fract(x/w)-0.5;
    var seed: f32 = hashCell(vec2f(id,k+91.0));
    var h: f32 = noise2(vec2f(x*3.2,15.0*k));
    var cut: f32 = strata(vec2f(x*16.0,47.0*k));
    var summit: f32 = 0.17-0.10*k+0.43*h+0.23*(cut-0.5);
    summit -= (0.16+0.08*k)*(1.0-canyon);
    if (summit-p.y < -0.015) { return vec4f(0.0); }
    var rib: f32 = strata(vec2f(x*55.0+16.0,p.y*3.1+35.0*k));
    summit -= (0.12+0.05*k)*smoothstep(0.05+0.16*seed,0.5,abs(u)+0.1*(rib-0.5));
    var d: f32 = summit-p.y;
    if (d < -0.015) { return vec4f(0.0); }
    var needles: f32 = noise2(vec2f(x*470.0,p.y*95.0));
    var edge: f32 = smoothstep(-aa,aa,d+0.017*(needles-0.54));
    if (edge<=0.0) { return vec4f(0.0); }
    var textureWash: f32 = strata(vec2f(x*21.0+rib*1.3,p.y*12.0));
    var shade: f32 = smoothstep(0.26,0.73,0.31*textureWash+0.36*rib+0.16*needles+0.17*(1.0-cut));
    var vein: f32 = smoothstep(0.55,0.64,rib+0.15*(textureWash-0.5));
    var carve: f32 = smoothstep(0.42,0.84,needles)*smoothstep(0.55,0.78,textureWash);
    var fog: vec3f = vec3f(0.977,0.936,0.802);
    var pigment: vec3f = mix(vec3f(0.59,0.71,0.65),vec3f(0.025,0.117,0.144),k/3.0);
    var col: vec3f = mix(pigment,vec3f(0.7,0.80,0.66),0.04+0.28*shade+0.16*vein+0.39*carve);
    col *= 0.85+0.23*smoothstep(0.0,0.026,d);
    // A wash gathers in the split grain of the rock. Leave streaks
    // of bare paper on the narrow side of the ridges.
    var slip: f32 = p.y*0.36+rib*0.092+textureWash*0.041;
    var seam: f32 = noise2(vec2f(135.0*x+7.0*slip,10.0*slip));
    var stain: f32 = smoothstep(0.54,0.78,seam)*smoothstep(0.36,0.68,rib);
    col = mix(col,vec3f(0.043,0.132,0.157),0.45*stain);
    var rim: f32 = smoothstep(0.52,0.79,1.0-seam)*smoothstep(0.46,0.72,shade);
    col = mix(col,vec3f(0.952,0.903,0.71),0.46*rim);
    // Broken streaks descend at different speeds in the same channel.
    if (k > 1.5 && seed > 0.30) {
        var level: f32 = 0.079+0.12*seed-0.119*(k-2.0);
        var xf: f32 = (u-0.04)*w+0.0022*(textureWash-0.5);
        var line: f32 = noise2(vec2f(xf*720.0,seed*96.0));
        var spray: f32 = 0.81+0.19*sin(p.y*146.0+phase*10.0+line*8.0);
        var fall: f32 = stroke(abs(xf),0.011+0.013*uniforms.torrent+0.004*line,aa);
        fall *= smoothstep(-0.012,0.0,level-p.y+0.008*(line-0.5));
        col = mix(col,vec3f(0.98,0.995,0.905),fall*spray*(0.48+0.5*line));
    }
    var drift: vec2f = vec2f(1.12*sin(phase+k),0.55*cos(phase));
    var vapour: f32 = strata(p*vec2f(3.8,22.0)+drift+vec2f(k*5.0));
    var bank: f32 = smoothstep(0.02,0.36,d+0.22*(vapour-0.5));
    var heightFog: f32 = smoothstep(0.0,0.19,0.10*(1.0-k)-p.y+0.19*(vapour-0.43));
    var fogAmount: f32 = 0.13+0.39*bank+0.46*heightFog+uniforms.mist*0.18;
    var strength: f32 = min(0.99,0.58+0.14*k)*(1.0-0.95*min(1.0,fogAmount));
    return vec4f(mix(fog,col,strength),edge);
}

fn sky(p: vec2f, phase: f32, aa: f32) -> vec3f {
    var sun: vec2f = vec2f(0.155-0.032*(uniforms.travel-0.5),0.222+0.16*(uniforms.solar-0.5));
    var paper: vec3f = vec3f(0.991,0.946,0.822);
    var c: vec3f = mix(paper,vec3f(0.898,0.805,0.632),smoothstep(0.14,0.74,p.y));
    var n: f32 = strata(p*vec2f(2.4,13.0)+vec2f(sin(phase),0.32*cos(phase)));
    var dist: f32 = length(p-sun);
    var disc: f32 = stroke(dist,0.169+0.032*uniforms.approach,aa);
    var cinnabar: vec3f = mix(vec3f(1.0,0.46,0.21),vec3f(0.82,0.095,0.067),smoothstep(-0.18,0.13,p.y-sun.y));
    c = mix(c,cinnabar,disc);
    var cloud: f32 = strata(p*vec2f(4.6,70.0)+vec2f(1.5*sin(phase),cos(phase)));
    c = mix(c,paper,0.88*smoothstep(0.58,0.78,0.46*n+0.54*cloud));
    c += vec3f(0.047*(n-0.5));
    // A distant flock wheels in front of the sun.
    var flight: vec2f = p-vec2f(0.458*cos(phase+1.1)-0.096,0.344+0.055*sin(phase));
    if (abs(flight.x)<0.31 && abs(flight.y)<0.24) {
        for (var i: i32 = 0; i<18; i++) {
            var k: f32 = f32(i);
            var seed: f32 = hashCell(vec2f(k,71.0));
            var v: f32 = (k-8.5)/8.5;
            var q: vec2f = flight-vec2f(v*0.24+0.023*sin(k+phase),-0.11*abs(v)+0.12*(seed-0.5)+0.06*sin(phase*2.0+v*1.9));
            var span: f32 = (0.005+0.011*seed)*(0.58+uniforms.flock);
            var u: f32 = abs(q.x)/span;
            if (u>=1.08) { continue; }
            var beat: f32 = sin(phase*11.0+7.0*seed);
            var f: f32 = q.y-span*(0.67*beat*u+0.34*sin(3.14*u)+0.14*q.x/span);
            var wing: f32 = stroke(abs(f),span*0.114*max(0.0,1.0-u),aa*0.66)*(1.0-smoothstep(0.78,1.08,u));
            c = mix(c,vec3f(0.045,0.068,0.063),wing);
        }
    }
    return c;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = sheet(pixel);
    var aa: f32 = scaleFactor()/uniforms.resolution.y;
    var waterline: f32 = -0.31-0.09*(uniforms.altitude-0.5);
    // Only the crest of a ripple samples below the waterline.
    if (p.y<waterline-0.006-aa) { return vec4f(0.0,0.0,0.0,1.0); }
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var land: vec2f = p*mix(1.05,0.92,uniforms.approach)+vec2f(0.0,0.03*(uniforms.altitude-0.5));
    // Each cliff already contains its atmospheric wash. Only the
    // antialiased edge needs another ridge behind it.
    var c: vec3f = vec3f(0.0);
    var clearPaper: f32 = 1.0;
    for (var i: i32 = 3; i>=0; i--) {
        var layer: vec4f = mountain(land,f32(i),phase,aa);
        c += layer.rgb*(clearPaper*layer.a);
        clearPaper *= 1.0-layer.a;
        if (clearPaper<=0.0) { break; }
    }
    if (clearPaper>0.0) { c += clearPaper*sky(p,phase,aa); }
    c = crane(c,p,1.0,phase,aa);
    c = crane(c,p,0.0,phase,aa);
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
