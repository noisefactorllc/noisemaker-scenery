// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    dawn: f32,
    patina: f32,
    mist: f32,
    rings: f32,
    ripples: f32,
    petals: f32,
    motes: f32,
    focus: f32,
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

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f((uniforms.travel-0.5)*1.98,0.638+0.29*(uniforms.altitude-0.5)+0.033*sin(3.0*t),2.44*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var upright: f32 = 1.0-smoothstep(0.6,1.48,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = turn((uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.16),0.014*sin(2.0*t));
    var yz: vec2f = turn(vec2f(p.y,0.989+0.028*upright),-0.085-0.068*upright+0.016*cos(2.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.084*(uniforms.travel-0.5)-0.205*upright+0.014*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sunway() -> vec3f {
    return normalize(vec3f(-0.367,0.184+0.172*uniforms.dawn,1.0));
}

// Inverse perspective from the sunward slopes. Each profile has its own
// distance to the boat so that the gaps change as the boat crosses the bay.
fn summit(x: f32, width: f32) -> f32 {
    var d: f32 = abs(x)/width;
    return 1.0/sqrt(1.0+sq(sq(d)));
}


// A V of egrets crosses the pass. The outer primaries open behind the
// elbow on the downstroke, slightly out of phase from bird to bird.
fn feather(q: vec2f, a: vec2f, b: vec2f, r0: f32, r1: f32) -> f32 {
    var v: vec2f = b-a;
    var f: f32 = sat(dot(q-a,v)/max(0.00001,dot(v,v)));
    return length(q-a-f*v)-mix(r0,r1,f);
}

fn flight(base: vec3f, eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var result: vec3f = base;
    if (ray.y < 0.071 || ray.y > 0.489) { return result; }
    for (var j: i32 = 0; j < 5; j++) {
        var k: f32 = f32(j);
        var side: f32 = 1.0-4.0*fract(0.5*k);
        var z: f32 = 27.0+1.61*k+7.4*sin(t+0.1);
        var d: f32 = (z-eye.z)/max(0.1,ray.z);
        var bird: vec3f = vec3f(12.6*sin(t+0.016*k)-0.11*k,6.57+0.44*k+0.585*cos(t*2.0+0.44*k),z);
        bird.x += side*k*1.104;
        bird.y += side*0.537+0.068*sin(14.0*t+k);
        var q: vec2f = (eye.xy+d*ray.xy-bird.xy)*1.396;
        if (abs(q.x) > 1.19 || abs(q.y) > 1.11) { continue; }
        var beat: f32 = t*14.0+1.146*k+0.36*cos(t*2.0+k);
        var stroke: f32 = sin(beat);
        var v: vec2f = turn(q,0.15*sin(3.0*t+1.47*k));
        var a: vec2f = vec2f(abs(v.x),v.y);
        var elbow: vec2f = vec2f(0.464,0.137+0.27*stroke);
        var tip: vec2f = vec2f(1.004-0.28*sq(stroke),0.109+0.687*sin(beat-0.45));
        var wing: f32 = min(feather(a,vec2f(0.0),elbow,0.044,0.084),feather(a,elbow,tip,0.082,0.002));
        var body: f32 = length(q*vec2f(0.69,1.0))-0.112;
        var throat: f32 = feather(q,vec2f(0.0,0.025),vec2f(0.043,0.169),0.043,0.062);
        var contour: f32 = min(min(body,throat),wing);
        var day: f32 = sat(0.42+1.6*v.y+0.27*stroke+0.19*v.x);
        var white: vec3f = mix(vec3f(0.531,0.362,0.224),vec3f(2.2,1.33,0.927),day);
        white += vec3f(0.476,0.322,0.154)*smoothstep(-0.06,0.0,contour);
        var mask: f32 = 1.0-smoothstep(-0.041,0.041,contour);
        result = mix(result,white,mask*smoothstep(0.0,11.0,d));
    }
    return result;
}

fn hills(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var p: vec2f = ray.xy/max(ray.z,0.1);
    var light: vec3f = sunway();
    var sep: f32 = length(ray-light);
    var air: f32 = exp(-sep*4.25);
    var weather: vec2f = vec2f(p.x*3.5+0.21*sin(t),p.y*9.0+0.22*cos(t));
    var vapor: f32 = fbm(weather+vec2f(fbm(weather*1.75)));
    var sky: vec3f = mix(vec3f(1.43,0.481,0.126),vec3f(0.58,0.254,0.337),smoothstep(0.19,0.66,p.y+vapor*0.15));
    sky += vec3f(0.48,0.105,0.106)*smoothstep(0.27,0.71,vapor);
    var cirrus: f32 = fbm(weather*vec2f(2.8,4.2)+vec2f(0.12*cos(t),vapor*3.77));
    sky = mix(sky,vec3f(0.8,0.209,0.126)+vec3f(0.7,0.53,0.318)*vapor,0.86*smoothstep(0.428,0.78,cirrus));
    sky += vec3f(1.025,0.356,0.103)*air + vec3f(5.7,3.6,1.35)*exp(-35.0*sep);
    sky += vec3f(14.0,11.0,6.0)*(1.0-smoothstep(0.015,0.018,sep));
    if (p.y > 0.86) { return sky; }
    for (var j: i32 = 0; j < 5; j++) {
        var f: f32 = f32(j);
        var z: f32 = 535.0/(1.0+0.49*f*f);
        if (z <= eye.z) { continue; }
        var q: vec2f = p*(1.0-eye.z/z)+eye.xy/z;
        var x: f32 = q.x;
        var r: f32 = x+f*17.0;
        var h: f32 = 0.0;
        if (j == 0) { h = 0.071+0.37*summit(x-0.76,0.58); }
        if (j == 1) { h = 0.052+0.211*summit(x-0.02,0.25)+0.47*summit(x-0.67,0.32); }
        if (j == 2) { h = 0.023+0.427*summit(x-0.32,0.201)+0.17*summit(x-0.81,0.34); }
        if (j == 3) { h = -0.027+0.555*summit(x+0.821,0.256)+0.507*summit(x-0.948,0.31); }
        if (j == 4) { h = -0.04+0.248*summit(x+0.915,0.348)+0.18*summit(x-0.064,0.172)+0.212*summit(x-0.72,0.36); }
        if (q.y > h+0.126) { continue; }
        h += 0.117*(fbm(vec2f(r*8.7,7.913*f))-0.462);
        var crowns: f32 = noise2(vec2f(r*155.0,f));
        h += 0.008*crowns+0.003*noise2(vec2f(r*485.0,f));
        // Distinct clumped tree canopies round off the limestone crest.
        var copse: vec2f = vec2f(r*78.0, f);
        var lobe: f32 = 0.0;
        for (var s: i32 = -1; s < 2; s++) {
            var cell: vec2f = floor(copse)+vec2f(f32(s),0.0);
            var u: f32 = abs(copse.x-cell.x-0.5);
            lobe = max(lobe,0.012*sqrt(max(0.0,sq(0.47+0.84*hashCell(cell))-u*u)));
        }
        h += lobe;
        var bank: f32 = h-q.y;
        if (bank < -0.002) { continue; }
        var uv: vec2f = vec2f(r,q.y);
        var grove: f32 = fbm(uv*48.0);
        var cut: f32 = fbm(uv*vec2f(52.0,8.0)+vec2f(0.64*grove));
        var crown: f32 = smoothstep(0.38,0.64,grove+0.4*cut-0.24+0.5*exp(-bank*19.0));
        var leaf: f32 = sq(sat(1.8*grove-0.46));
        var flute: f32 = fbm(uv*vec2f(185.0,17.0)+vec2f(grove));
        var leaflets: f32 = noise2(uv*332.0);
        leaf += sq(sat((leaflets-0.27)*1.18))*0.39;
        var slope: vec3f = mix(vec3f(0.091,0.067,0.057),vec3f(0.473,0.237,0.149),sq(cut)*(0.352+1.64*flute));
        slope = mix(slope,vec3f(0.025,0.028,0.022)+leaf*vec3f(0.122,0.109,0.036),crown);
        var fog: f32 = fbm(uv*vec2f(8.7,17.0)+vec2f(0.42*cos(t),0.11*sin(t)+f));
        var wisp: f32 = smoothstep(0.52,0.81,fog+0.12-0.42*q.y);
        var extinction: f32 = (0.276+uniforms.mist)*((0.13+0.59*exp(-9.0*q.y))*z*0.016+1.01*wisp+1.5*exp(-19.0*max(0.0,q.y)));
        var veil: vec3f = mix(vec3f(0.417,0.279,0.313),vec3f(0.91,0.488,0.346),exp(-q.y*6.5));
        veil += vec3f(1.34,0.492,0.095)*air;
        var ridge: vec3f = mix(veil,slope,exp(-extinction));
        ridge += vec3f(0.565,0.208,0.041)*air*air;
        sky = mix(sky,ridge,smoothstep(-0.0017,0.0017,bank)*smoothstep(0.0,10.0,z-eye.z));
    }
    // A bank of ground fog masks the open water behind the last bells.
    var ground: f32 = exp(-max(0.0,ray.y)*55.0-fbm(p*vec2f(8.0,27.0))*0.69);
    sky = mix(sky,vec3f(0.803,0.419,0.299)+vec3f(0.47,0.154,0.034)*air,ground);
    return flight(sky,eye,ray,t);
}

fn bell(j: i32) -> vec4f {
    if (j == 0) { return vec4f(3.938,-0.145,8.48,3.035); }
    if (j == 1) { return vec4f(-12.2,-0.21,20.54,2.82); }
    if (j == 2) { return vec4f(-9.1,-0.375,31.75,2.31); }
    if (j == 3) { return vec4f(-5.9,-0.42,47.0,1.82); }
    return vec4f(1.42,-0.24,43.8,1.69);
}

fn lean(j: i32) -> f32 {
    if (j == 0) { return -0.041; }
    if (j == 2) { return 0.263; }
    return 0.05*sin(4.0*f32(j));
}

// Cast bronze. The lip, shoulder, finial and lifting eye all participate
// in the silhouette of both the direct and water-reflected rays.
fn casting(p: vec3f) -> f32 {
    var r: f32 = length(p.xz);
    var d: f32 = (r+0.235*p.y-1.022)*0.96;
    d = min(d,max(r+0.235*p.y-1.035,abs(p.y-0.451)-0.014));
    d = min(d,max(r+0.235*p.y-1.035,abs(p.y-0.668)-0.012));
    {
        var shoulder: f32 = length(vec2f(max(0.0,r-0.234),max(0.0,p.y-0.617)))-0.636;
        shoulder -= 0.37*max(0.0,0.635-p.y);
        var shoulderMix: f32 = sat(0.5+0.5*(d-shoulder)/0.047);
        d = mix(shoulder,d,shoulderMix)+0.047*shoulderMix*(1.0-shoulderMix);
        d = min(d,max(r-0.368,abs(p.y-1.225)-0.056));
        d = min(d,max(r-0.323,abs(p.y-1.262)-0.05));
        var arch: vec2f = vec2f(p.x*0.85,p.y-1.454);
        var eye: f32 = length(vec2f(length(arch)-0.178,p.z))-0.052;
        var crown: f32 = length(vec2f(length(arch)-0.178,p.z))-0.069;
        eye = min(eye,max(crown,abs(p.x)-0.038));
        var coil: vec2f = vec2f(abs(p.x)-0.215,p.y-1.396);
        eye = min(eye,length(vec2f(length(coil)-0.043,p.z+0.059))-0.021);
        eye = min(eye,length(vec3f(coil,p.z+0.048))-0.033);
        var cuff: f32 = length(vec3f(abs(p.x)-0.198,p.y-1.333,p.z))-0.094;
        d = min(d,min(eye,cuff));
    }
    d = min(d,length(vec2f(max(0.0,r-1.001),p.y-0.042))-0.029);
    return d;
}

fn castNormal(p: vec3f) -> vec3f {
    var b: vec2f = vec2f(0.001,-0.001);
    return normalize(b.xyy*casting(p+b.xyy)+b.yyx*casting(p+b.yyx)+b.yxy*casting(p+b.yxy)+b.xxx*casting(p+b.xxx));
}

fn bellRay(ro: vec3f, rd: vec3f, farD: f32) -> vec2f {
    var best: f32 = farD;
    var which: f32 = -1.0;
    for (var k: i32 = 0; k < 5; k++) {
        var b: vec4f = bell(k);
        var q: vec3f = (ro-b.xyz)/b.w;
        var v: vec3f = q-vec3f(0.0,0.55,0.0);
        var nearD: f32 = -dot(v,rd);
        var h: f32 = nearD*nearD+1.68-dot(v,v);
        if (h <= 0.0 || nearD < -1.3 || (nearD-sqrt(h))*b.w > best) { continue; }
        q = vec3f(turn(q.xy,-lean(k)),q.z);
        var dir: vec3f = vec3f(turn(rd.xy,-lean(k)),rd.z);
        var a: f32 = max(0.0,nearD-sqrt(h));
        var e: f32 = min(nearD+sqrt(h),best/b.w);
        for (var i: i32 = 0; i < 53; i++) {
            if (a > e) { break; }
            var pos: vec3f = q+a*dir;
            var d: f32 = casting(pos);
            if (d < 0.00048) {
                best = a*b.w;
                which = f32(k);
                break;
            }
            a += d*0.875;
        }
    }
    return vec2f(best,which);
}

fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }

// Periodic chisel relief. UV.x is azimuth in turns, with the seam behind
// the bell. Alternate scalloped rosette nest between the ribs.
fn emboss(uv: vec2f) -> f32 {
    var a: f32 = uv.x;
    var y: f32 = uv.y;
    var g: f32 = 0.0;
    if (y < 0.476) {
        var x: f32 = 2.0*abs(fract(a*19.0)-0.5);
        var s: f32 = (y-0.071)/0.362;
        var edge: f32 = pow(max(0.0,1.0-sq(s)),0.60)*(1.0-0.191*cos(6.71*s));
        var d: f32 = x-edge*0.89;
        var furrow: f32 = ridge(d+0.326,0.016);
        var behind: f32 = ridge(x-0.993,0.023)*ridge(s-0.668,0.282);
        g = 0.009*furrow+0.008*behind+0.028*sat(-d)*(1.0+0.2*cos(28.0*x));
        g += 0.009*ridge(d,0.046)+0.0045*ridge(d+0.145,0.022);
        g *= smoothstep(0.0,0.08,s)*(1.0-smoothstep(0.95,1.0,s));
        g += 0.005*ridge(y-0.094,0.006);
        g += 0.008*ridge(y-0.445,0.009);
    }
    if ((y > 0.45 && y < 0.68) || (y > 1.015 && y < 1.19)) {
        var point: vec2f = vec2f(fract(a*14.0)-0.5,(y-0.56)*3.42);
        if (y > 1.0) { point = vec2f(fract(a*18.0)-0.5,(y-1.105)*5.0); }
        var z: f32 = abs(point.y);
        var u: f32 = abs(point.x);
        g += 0.007*ridge(z-0.253,0.019)+0.004*ridge(z-0.341,0.012);
        var rad: f32 = length(point);
        var rosette: f32 = cos(8.0*atan2(point.y,point.x));
        g += 0.0065*ridge(rad-0.138-0.043*rosette,0.02)+0.009*ridge(rad,0.058);
        var scroll: vec2f = vec2f(u-0.361,z-0.099);
        var path: f32 = fract(7.5*length(scroll)+atan2(scroll.y,scroll.x)*0.159155);
        g += 0.004*ridge(path-0.5,0.124)*smoothstep(0.19,0.26,u)*(1.0-smoothstep(0.115,0.156,length(scroll)));
    }
    if (y > 0.68 && y < 1.01) {
        var p: vec2f = vec2f((fract(a*6.0+0.185)-0.5)*0.843,y-0.864);
        var bead: vec2f = clamp(floor(p*10.5+vec2f(0.5)),vec2f(-1.0),vec2f(1.0))/10.5;
        var gap: f32 = length(p-bead);
        g += 0.034*sqrt(sat(1.0-sq(gap/0.036)))+0.004*ridge(gap-0.038,0.003);
    }
    if (y > 1.17) {
        g += 0.006*ridge(y-1.201,0.008)+0.008*ridge(y-1.264,0.009);
        var cable: f32 = cos(150.79645*a+28.0*y);
        g += (0.004+0.003*cable)*smoothstep(1.292,1.314,y);
    }
    return g;
}

fn bronze(point: vec3f, ray: vec3f, dist: f32, j: i32) -> vec3f {
    var b: vec4f = bell(j);
    var q: vec3f = (point-b.xyz)/b.w;
    var p: vec3f = vec3f(turn(q.xy,-lean(j)),q.z);
    var n: vec3f = castNormal(p);
    var a: f32 = atan2(p.x,-p.z)*0.159154943;
    var uv: vec2f = vec2f(a,p.y);
    var v: vec3f = vec3f(turn(ray.xy,-lean(j)),ray.z);
    if (p.y > 0.104 && p.y < 1.16 && dist < 24.0) {
        // Intersect recessed relief in a local tangent frame. Fade to
        // normal detail at grazing angles where the profile takes over.
        var stop: f32 = -dot(n,v);
        var limit: f32 = smoothstep(0.16,0.47,stop)/max(0.25,stop);
        var driftUV: vec2f = vec2f(dot(v.xz,vec2f(-p.z,p.x))/(6.2831853*max(0.08,dot(p.xz,p.xz))),v.y);
        driftUV *= -limit;
        var top: f32 = 0.036;
        for (var k: i32 = 0; k < 7; k++) {
            var delta: f32 = top-emboss(uv+driftUV*top);
            top -= 0.52*clamp(delta,-0.004,0.011);
        }
        uv += driftUV*top;
    }
    var r: f32 = length(p.xz);
    var e: f32 = clamp(0.00079*dist/b.w,0.00183,0.0112);
    var da: vec2f = vec2f(e/(6.28318*max(r,0.18)),0.0);
    var dh: vec2f = vec2f(0.0,e);
    var g: f32 = emboss(uv);
    var grad: vec2f = vec2f(emboss(uv+da)-emboss(uv-da),emboss(uv+dh)-emboss(uv-dh))/(2.0*e);
    var tangent: vec3f = normalize(vec3f(-p.z,0.0,p.x)+vec3f(0.0001,0.0,0.0001));
    var metal: vec2f = vec2f(uv.x*5.7+f32(j)*7.2,uv.y);
    var stain: f32 = fbm(metal*7.0);
    var pit: f32 = fbm(metal*52.0+vec2f(stain*3.91));
    var grain: f32 = noise2(metal*vec2f(407.0,183.0));
    var oxide: f32 = smoothstep(0.767-0.342*uniforms.patina,0.798-0.342*uniforms.patina,stain*0.83+pit*0.3+grain*0.076-0.125-g*7.0);
    var wear: f32 = sat((pit-0.28)*1.7+0.42*grain+g*29.0);
    var chip: f32 = smoothstep(0.64,0.83,pit)*0.66;
    var rim: f32 = sat(length(grad)*1.16)*(1.0-0.42*smoothstep(13.0,24.0,dist));
    var scar: vec2f = vec2f(grain-0.5,pit-0.5);
    grad += scar*(0.147+chip*0.3);
    var cut: vec3f = tangent*grad.x+vec3f(0.0,grad.y,0.0);
    n = normalize(n-(0.923-0.38*smoothstep(11.5,26.0,dist))*(cut-n*dot(n,cut)));
    n = vec3f(turn(n.xy,lean(j)),n.z);
    var refl: vec3f = reflect(ray,n);
    var sun: vec3f = sunway();
    var diff: f32 = max(0.0,dot(n,sun));
    var fres: f32 = 1.0-sat(dot(-ray,n));
    var fleck: f32 = pow(sat(dot(refl,sun)),52.0);
    var glint: f32 = pow(sat(dot(refl,sun)),618.0);
    var warmth: f32 = sat(0.35+0.65*n.y);
    var umber: vec3f = mix(vec3f(0.021,0.016,0.014),vec3f(0.112,0.083,0.052),wear*wear);
    var alloy: vec3f = mix(umber,vec3f(0.073,0.215,0.152)*(0.4+1.5*pit),oxide);
    var gild: f32 = (0.21+wear*0.68+rim*0.37)*(1.0-0.93*oxide);
    var col: vec3f = alloy*(vec3f(0.32,0.39,0.54)+warmth*vec3f(0.33,0.32,0.247)+vec3f(2.2,1.03,0.21)*diff);
    col += vec3f(1.11,0.532,0.155)*(0.226*rim*warmth+3.64*fleck+7.6*glint+1.27*diff*diff)*gild;
    col += vec3f(0.1,0.075,0.052)*sat(refl.y)*(0.125+0.72*gild);
    col += vec3f(0.47,0.258,0.143)*pow(fres,3.0)*(0.58+1.55*diff);
    col *= 0.76+0.25*grain+0.15*wear;
    col *= mix(0.54,1.0,smoothstep(-0.01,0.20,point.y));
    var fog: f32 = (0.58+uniforms.mist)*(0.000399*dist*dist)*(0.549+1.44*exp(-1.65*max(0.0,point.y)));
    var haze: vec3f = vec3f(0.78,0.403,0.314)+vec3f(0.74,0.25,0.082)*exp(-length(ray-sun)*6.7);
    return mix(haze,col,exp(-fog));
}

fn lakeNormal(p: vec3f, t: f32) -> vec3f {
    var flow: vec2f = p.xz*vec2f(0.964,2.53);
    var adv: vec2f = vec2f(0.624*cos(t),0.96*sin(t));
    var chop: f32 = fbm(flow*1.49+adv);
    var run: f32 = fbm(flow*3.42-adv+vec2f(0.38*chop));
    var tilt: vec2f = vec2f((chop-0.48)*0.592,run-0.50);
    for (var j: i32 = 0; j < 3; j++) {
        var b: vec4f = bell(j);
        var outward: vec2f = p.xz-b.xz;
        var x: f32 = length(outward)-b.w;
        var pulse: f32 = 0.59+0.41*cos(t*2.0-f32(j)*3.0-x*2.3);
        tilt += normalize(outward)*cos(19.0*x-6.0*t+chop)*pulse*exp(-abs(x)*1.24)*(0.09+uniforms.rings*0.46);
    }
    var catspaw: f32 = noise2(12.0*flow+adv*2.04);
    tilt += vec2f(catspaw-0.5,noise2(20.0*flow-adv)-0.5)*0.135/(1.0+sq(p.z*0.17));
    tilt *= (0.032+0.134*uniforms.ripples)/(1.0+max(0.0,p.z)*0.011);
    return normalize(vec3f(tilt.x,1.0,tilt.y));
}

// The inside and outside faces of the weathered bow converge on one stem.
fn prow(ro: vec3f, ray: vec3f, t: f32) -> vec4f {
    var plan: vec2f = turn(ray.xz,-0.105+0.042*sin(t));
    var rd: vec3f = vec3f(plan.x,ray.y+0.018*sin(2.0*t),plan.y);
    var z: f32 = 2.14;
    var roof: f32 = -0.39+0.018*cos(3.0*t);
    var deck: f32 = (roof-0.105)/rd.y;
    var lip: f32 = roof/rd.y;
    if (rd.y > -0.041 || lip*rd.z > z) { return vec4f(0.0); }
    var side: f32 = sign(rd.x);
    var slope: f32 = abs(rd.x)+0.266*rd.z;
    var inner: f32 = (0.266*z-0.081)/max(0.01,slope);
    if (slope*lip > 0.266*z) { return vec4f(0.0); }
    var hit: f32 = max(lip,min(inner,deck));
    var p: vec3f = rd*hit;
    var rim: f32 = smoothstep(-0.003,0.006,0.081+lip*slope-0.266*z);
    var wall: f32 = smoothstep(0.0,0.008,deck-inner);
    var s: f32 = mix(p.x,p.y*0.81+side*1.2,wall);
    s = mix(s,slope*lip*1.251,rim);
    var grain: vec2f = vec2f(s,p.z);
    var burl: f32 = fbm(grain*vec2f(32.0,2.74));
    var knots: f32 = fbm(grain*vec2f(119.0,14.0)+vec2f(burl*1.91));
    var stain: f32 = smoothstep(0.22,0.75,knots)*0.47+0.40*burl;
    var board: f32 = floor(s*10.3+0.53);
    var bead: f32 = length(vec2f(fract(s*10.3+0.53)-0.52,fract(p.z*3.5)*3.0-1.5));
    stain += hashCell(vec2f(board,5.0))*0.24;
    var joint: f32 = ridge(fract(s*10.3+0.53)-0.5,0.029);
    var wet: f32 = smoothstep(0.54,0.76,knots)*0.46+0.066*rim;
    var teak: vec3f = mix(vec3f(0.037,0.015,0.008),vec3f(0.312,0.117,0.061),stain*stain);
    teak *= 0.906+0.421*rim-0.63*wall-0.45*joint;
    teak += vec3f(0.294,0.181,0.145)*wet*(0.7+side*0.27);
    teak += vec3f(1.963,0.645,0.167)*(1.0-side)*rim*wet;
    var nail: f32 = 1.0-smoothstep(0.039,0.064,bead);
    teak = mix(teak,vec3f(0.117,0.081,0.055)*knots,nail);
    teak += vec3f(0.186,0.094,0.037)*ridge(bead-0.031,0.014);
    teak *= mix(0.68,1.06,smoothstep(0.0,0.08,abs(slope*hit-0.266*z+0.081)));
    return vec4f(teak,hit);
}

// Shallow radial bowls and curled rims float just above the water. Find
// the bent leaf height along the eye ray before shading the veins.
fn lilies(ro: vec3f, rd: vec3f, water: vec3f, t: f32) -> vec4f {
    if (water.z > 12.5 || rd.y > -0.031) { return vec4f(0.0); }
    var grid: vec2f = (ro.xz+rd.xz*((0.014-ro.y)/rd.y))*1.76;
    var best: vec4f = vec4f(0.0,0.0,0.0,1e3);
    var shade: f32 = 0.0;
    var start: vec2f = floor(grid)-vec2f(1.0);
    for (var j: i32 = 0; j < 9; j++) {
        var tile: vec2f = start+vec2f(f32(j%3),f32(j/3));
        var id: f32 = hashCell(tile);
        var center: vec2f = (tile+vec2f(0.25+0.54*id,0.25+0.50*hashCell(tile+vec2f(3.0))))/1.76;
        if (abs(center.x) < 1.13+0.38*center.y+0.25*sin(center.y*1.51)-0.605*sign(center.x) || center.y > 6.16 || id < 0.13) { continue; }
        var a: f32 = id*148.1;
        center += 0.057*vec2f(cos(t+a),sin(2.0*t+a));
        var rad: f32 = (0.166+0.156*hashCell(tile+vec2f(0.0,24.0)))*(0.63+0.59*uniforms.petals);
        var q: vec2f = (water.xz-center)/rad;
        var y0: f32 = 0.014+0.009*sin(2.0*t+a);
        var pivot: f32 = (y0-ro.y)/rd.y;
        var pivotPt: vec2f = (ro.xz+rd.xz*pivot-center)/rad;
        var len: f32 = length(pivotPt);
        shade = max(shade,1.0-smoothstep(0.872,1.23,len));
        if (len < 1.45) {
            var angle: f32 = atan2(pivotPt.y,pivotPt.x)+a;
            var h: f32 = 0.019*sq(len)*(0.67+0.42*cos(angle*5.0)+0.22*sin(angle*14.0));
            var z: f32 = pivot+h/rd.y;
            q = (ro.xz+rd.xz*z-center)/rad;
            var l: f32 = length(q);
            var az: f32 = atan2(q.y,q.x)+a;
            var notch: f32 = 1.0-0.965*smoothstep(0.981,0.996,cos(az));
            var lip: f32 = notch+0.036*cos(14.0*az)+0.014*sin(37.0*az);
            if (l < lip && z < best.a) {
                var capillary: f32 = ridge(sin(12.0*az+0.29*sin(35.0*l)),0.143);
                var wax: f32 = fbm(q*8.77+vec2f(a));
                var drop: f32 = noise2(q*46.0);
                var dew: f32 = smoothstep(0.841,0.97,drop);
                var rim: f32 = smoothstep(lip-0.033,lip,l);
                var glow: f32 = sat(0.43+0.21*cos(az*5.0)+0.41*wax-0.36*l+0.14*capillary);
                var leaf: vec3f = mix(vec3f(0.033,0.052,0.011),vec3f(0.418,0.457,0.083),glow*(0.51+id*0.96));
                leaf += vec3f(0.286,0.142,0.039)*(rim+0.28*capillary);
                leaf += vec3f(0.97,0.665,0.38)*dew*(0.43+glow);
                best = vec4f(leaf,z);
            }
        }
    }
    // A blossom above the surface can project several cells away
    // from the ray's intersection with the water at grazing incidence.
    var first: vec2f = (ro.xz+rd.xz*((0.021-ro.y)/rd.y))*1.76;
    var last: vec2f = (ro.xz+rd.xz*((0.19-ro.y)/rd.y))*1.76;
    start = floor(min(first,last)-vec2f(0.26));
    var endCell: vec2f = floor(max(first,last)+vec2f(0.26));
    var columns: i32 = i32(endCell.x-start.x)+1;
    var cells: i32 = columns*(i32(endCell.y-start.y)+1);
    for (var j: i32 = 0; j < 121; j++) {
        if (j >= cells) { break; }
        var tile: vec2f = start+vec2f(f32(j%columns),f32(j/columns));
        var id: f32 = hashCell(tile);
        var center: vec2f = (tile+vec2f(0.25+0.54*id,0.25+0.50*hashCell(tile+vec2f(3.0))))/1.76;
        if (abs(center.x) < 1.13+0.38*center.y+0.25*sin(center.y*1.51)-0.605*sign(center.x) || center.y > 6.16 || id < 0.795) { continue; }
        var a: f32 = id*148.1;
        center += 0.057*vec2f(cos(t+a),sin(2.0*t+a));
        var y0: f32 = 0.014+0.009*sin(2.0*t+a);
        var bloom: vec3f = vec3f(center.x,y0+0.043,center.y);
        var to: vec3f = bloom-ro;
        var testD: f32 = dot(to,rd);
        if (length(to-testD*rd) > 0.169) { continue; }
        for (var k: i32 = 0; k < 16; k++) {
            var turnA: f32 = f32(k)*2.4+a;
            var incline: f32 = 0.48+f32(k)*0.052+0.094*cos(2.0*t+a);
            var side: vec3f = vec3f(cos(turnA),0.0,sin(turnA));
            var axis: vec3f = side*cos(incline)+vec3f(0.0,sin(incline),0.0);
            var across: vec3f = vec3f(side.z,0.0,-side.x);
            var norm: vec3f = cross(axis,across);
            var base: vec3f = to+0.048*axis;
            var w: vec3f = vec3f(dot(base,across),dot(base,norm),dot(base,axis))/vec3f(0.026,0.009,0.068);
            var v: vec3f = vec3f(dot(rd,across),dot(rd,norm),dot(rd,axis))/vec3f(0.026,0.009,0.068);
            var b: f32 = dot(w,v)/dot(v,v);
            var c: vec3f = w-b*v;
            var hh: f32 = 1.0-dot(c,c);
            if (hh > 0.0) {
                var d: f32 = b-sqrt(hh/dot(v,v));
                if (d < best.a) {
                    var core: f32 = smoothstep(-0.6,0.68,d*v.z-w.z);
                    var petal: vec3f = mix(vec3f(0.68,0.196,0.038),vec3f(2.61,1.85,1.32),core);
                    best = vec4f(petal*(0.465+0.42*hh),d);
                }
            }
        }
    }
    if (best.a < 990.0) { return best; }
    return vec4f(shade,0.0,0.0,0.0);
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = clockPhase();
    var ro: vec3f = camera();
    var rd: vec3f = viewRay(uv);
    var boat: vec4f = prow(ro,rd,t);
    if (boat.a > 0.0) { return boat; }
    var dist: f32 = 184.0;
    if (rd.y < -0.001) { dist = min(dist,-ro.y/rd.y); }
    var object: vec2f = bellRay(ro,rd,dist);
    var p: vec3f = ro+rd*dist;
    var leaf: vec4f = lilies(ro,rd,p,t);
    if (leaf.a > 0.0 && leaf.a < object.x) { return leaf; }
    if (object.y >= 0.0) { return vec4f(bronze(ro+rd*object.x,rd,object.x,i32(object.y)),object.x); }
    if (dist >= 184.0) { return vec4f(hills(ro,rd,t),dist); }
    var n: vec3f = lakeNormal(p,t);
    var bounce: vec3f = reflect(rd,n);
    bounce.y = max(0.001,bounce.y);
    var mirrored: vec2f = bellRay(p,bounce,185.0);
    var color: vec3f = vec3f(0.0);
    if (mirrored.y >= 0.0) {
        color = bronze(p+bounce*mirrored.x,bounce,dist+mirrored.x,i32(mirrored.y));
    } else {
        color = hills(p,bounce,t);
    }
    var fres: f32 = 0.294+0.703*pow(1.0-sat(dot(-rd,n)),2.55);
    var tide: vec3f = vec3f(0.011,0.062,0.046)*(0.76+0.45*noise2(p.xz));
    color = mix(tide,color,fres);
    color += vec3f(1.44,0.627,0.079)*pow(sat(dot(sunway(),bounce)),789.0);
    // Detached petal boats with small menisci, carried by the breeze.
    var flotsam: vec2f = p.xz*vec2f(1.66,1.73)+vec2f(0.32*cos(t),0.44*sin(t));
    var tile: vec2f = floor(flotsam);
    var seed: f32 = hashCell(tile);
    if (seed > 0.695 && dist < 12.0) {
        var pos: vec2f = fract(flotsam)-vec2f(0.35,0.46);
        pos = turn(pos,seed*57.36+0.42*sin(2.0*t+seed));
        var fold: f32 = length(vec2f(pos.x,pos.y*1.65+0.016*cos(pos.x*34.0)));
        var edge: f32 = 1.0-smoothstep(0.043,0.064,fold);
        var blush: vec3f = mix(vec3f(1.85,0.574,0.394),vec3f(2.12,1.77,1.14),sat(pos.x*9.0+0.5));
        color = mix(color,blush,edge*(1.0-smoothstep(6.0,12.0,dist))*uniforms.petals);
    }
    return vec4f(color*(1.0-0.66*leaf.x),dist);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
