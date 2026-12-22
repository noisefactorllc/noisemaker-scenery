// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flight: f32,
    wingbeat: f32,
    silkTint: f32,
    lanterns: f32,
    mist: f32,
    ripples: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var valleyTex: texture_2d<f32>;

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

fn polarity(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var a: f32 = phase();
    return vec3f(0.179*(uniforms.travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(uniforms.altitude-0.5)+0.018*sin(a*3.0),0.413*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    var yz: vec2f = turn(vec2f(p.y,1.011),-0.231+0.023*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.051*(uniforms.travel-0.5)-0.017*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn fourth(a: f32) -> f32 { return sq(sq(a)); }
fn repeatAt(v: f32) -> f32 { return abs(fract(v+0.5)-0.5); }
fn orb(eye: vec3f, rd: vec3f, p: vec3f, rad: vec3f) -> vec4f {
    var o: vec3f = (eye-p)/rad;
    var r: vec3f = rd/rad;
    var a: f32 = dot(r,r);
    var b: f32 = -dot(o,r)/a;
    var u: vec3f = o+b*r;
    var disc: f32 = 1.0-dot(u,u);
    if (b < 0.0 || disc <= 0.0) { return vec4f(0.0,0.0,0.0,120.0); }
    var h: f32 = sqrt(disc/a);
    return vec4f(normalize((u-r*h)/rad),b-h);
}
fn nearest(eye: vec3f, rd: vec3f, root: vec3f, tip: vec3f) -> vec3f {
    var axis: vec3f = tip-root;
    var side: vec3f = axis-rd*dot(rd,axis);
    var u: f32 = sat(dot(eye-root,side)/max(0.00000001,dot(side,side)));
    var t: vec3f = mix(root,tip,u)-eye;
    var d: f32 = dot(t,rd);
    return vec3f(length(t-d*rd),u,d);
}

fn eyeSpot(base: vec3f, delta: vec2f, fold: f32) -> vec3f {
    var r: f32 = length(delta);
    if (r > 1.85) { return base; }
    var c: vec3f = base * (1.0 - 0.34 * exp(-sq((r - 1.04) * 3.4)));
    // Dark velvety sepia-charcoal outer ring
    var outerInk: vec3f = vec3f(0.022, 0.014, 0.008);
    c = mix(c, outerInk, 1.0 - smoothstep(0.937, 1.03, r));
    // Warm golden-amber crescent
    var eye: f32 = length(delta - vec2f(-0.10, -0.04));
    var cut: f32 = length(delta - vec2f(0.42, 0.24));
    var amberRing: vec3f = mix(vec3f(0.055, 0.024, 0.006), vec3f(1.95, 1.02, 0.14), smoothstep(0.42, 0.68, cut));
    amberRing *= 0.64 + 0.62 * fold;
    c = mix(c, amberRing, 1.0 - smoothstep(0.689, 0.749, eye));
    // Dark obsidian pupil crescent + delicate pearly inner window
    var pupil: f32 = length(delta - vec2f(0.18, 0.08));
    c = mix(c, vec3f(0.018, 0.014, 0.012), (1.0 - smoothstep(0.46, 0.56, pupil)) * 0.85);
    c = mix(c, vec3f(1.39, 1.37, 1.48), (1.0 - smoothstep(0.32, 0.48, length(delta + vec2f(0.24, 0.10)))) * 0.88);
    c += vec3f(1.15, 1.12, 0.85) * exp(-85.0 * dot(delta - vec2f(0.30, 0.14), delta - vec2f(0.30, 0.14)));
    return c;
}

// Backlit translucent lime-chartreuse Luna moth wing silk with golden costal edge & delicate glowing veins
fn silk(p: vec2f, w: f32, h: f32, margin: f32, upper: f32, key: f32, scatter: f32, side: f32) -> vec3f {
    var r: f32 = length(p);
    var a: f32 = atan2(p.y, p.x);
    var rad: f32 = noise2(p * 620.0);
    var scale: f32 = noise2(vec2f(480.0 * a, 86.0 * r));
    var bend: f32 = a + 0.24 * p.x - 0.15 * p.y + 0.038 * sin(6.0 * r + 2.1 * a);
    var fork: f32 = sin(27.0*bend+6.73*r)*0.037*smoothstep(0.37,0.87,r);
    bend += fork;
    var vein: f32 = repeatAt(7.85 * bend);
    var secondary: f32 = repeatAt(16.2 * bend + 0.04 * sin(14.0 * r));
    var pixel: f32 = 3.71/min(uniforms.resolution.y,uniforms.resolution.x*1.33);
    var blur: f32 = min(0.089,7.71*pixel);
    var rib: f32 = (1.0-smoothstep(0.0,0.019+blur,vein*r))*0.035/(0.019+blur);
    var veinlet: f32 = (1.0-smoothstep(0.0,0.034+blur,secondary*r))*0.057/(0.034+blur);
    var trim: f32 = min(upper,abs(margin));

    // Luminous yellow-chartreuse to pale seafoam-lime translucent wing membrane
    var limeCore: vec3f = mix(vec3f(0.091, 0.367, 0.037), vec3f(0.123, 0.537, 0.237), uniforms.silkTint);
    var warmTrans: vec3f = vec3f(0.693, 1.039, 0.201);
    var membrane: vec3f = mix(limeCore, warmTrans, sat(0.22 + 0.52 * scatter) * (1.0 - smoothstep(0.18, 0.92, r)));
    membrane *= 0.571 + 0.57 * scatter + 0.237 * key;
    membrane *= 0.63 + 0.119 * cos(46.0 * bend) + 0.31 * rad + 0.17 * scale;

    // Warm sunlit vein glow and delicate golden secondary reticulation
    membrane = mix(membrane, vec3f(0.95, 0.88, 0.34), 0.127 * veinlet);
    var rootVein: f32 = abs(dot(p, normalize(vec2f(0.213, -1.0))) - 0.049 * sin(p.x * 6.76));
    if (w > 0.5) { rootVein = abs(dot(p, normalize(vec2f(1.0, 0.714))) - 0.051 * sin(h * 8.13)); }
    membrane *= (1.0 - rib * 0.42) * (1.0 - 0.38 * exp(-210.0 * rootVein));
    membrane += vec3f(0.167, 0.177, 0.037) * (1.0 - smoothstep(0.0, 0.019+blur, abs(0.031 - vein * r)));

    if (w < 0.5) {
        var hook: f32 = length((p - vec2f(0.143, -0.034)) * vec2f(2.79, 7.3));
        membrane *= 1.0 - 0.28 * (1.0 - smoothstep(0.017, 0.079, abs(hook - 0.831)));
        membrane = eyeSpot(membrane, (p - vec2f(0.437, 0.131)) * vec2f(21.1, 14.1), scatter);
        // Characteristic warm amber-russet Luna moth leading costal border
        var costalTrim: vec3f = vec3f(0.051, 0.013, 0.003) * (0.65 + 0.65 * key);
        membrane = mix(membrane, costalTrim, 1.0 - smoothstep(0.034, 0.061, upper));
    } else {
        membrane = eyeSpot(membrane, (p - vec2f(0.267, -0.44)) * vec2f(16.8, 18.0), scatter);
        // Glowing golden-lime translucent hindwing swallowtail ribbon
        membrane += vec3f(0.55, 0.48, 0.12) * exp(-sq(11.0 * (h - 0.90)));
    }

    // Fine warm golden-cream silk fringe around scalloped outer margin
    var edge: f32 = exp(-210.0 * max(0.0, trim));
    membrane += vec3f(0.081,0.197,0.157)*smoothstep(0.53,0.967,r);
    membrane *= 0.54 + 0.46 * smoothstep(0.035, 0.28, r);
    membrane += vec3f(2.15, 1.62, 0.58) * edge * (0.65 + 0.45 * rad);
    var veinRoot: f32 = exp(-17.1*abs(r-0.71));
    var comb: f32 = repeatAt(23.71*bend+0.13*sin(47.0*r));
    membrane += vec3f(0.61,0.53,0.19)*veinRoot*exp(-19.0*comb);
    var rootHeat: f32 = (0.19+0.81*smoothstep(0.027,0.097,upper))*exp(-sq(r*1.69))*(0.39+0.91*rib+0.491*veinlet);
    membrane += vec3f(0.391,0.457,0.087)*rootHeat;
    return membrane * (0.631 + 0.291 * scatter + 0.161 * key + 0.06 * side);
}

fn wing(eye: vec3f, rd: vec3f, side: f32, w: f32, t: f32, bg: vec4f) -> vec4f {
    var flutter: f32 = t*7.0+0.67*sin(t*3.0)-0.61*w+0.14*side;
    var swing: f32 = (0.097+0.517*uniforms.wingbeat)*sin(flutter)-0.107+0.107*w;
    var across: vec3f = vec3f(side*cos(swing),0.0,sin(swing));
    var up: vec3f = vec3f(0.0,1.0,0.0);
    var normal: vec3f = vec3f(-side*sin(swing),0.0,cos(swing));
    var o: vec3f = vec3f(dot(eye,across),dot(eye,up),dot(eye,normal))-vec3f(0.0,-0.009*w,0.036*w);
    var r: vec3f = vec3f(dot(rd,across),dot(rd,up),dot(rd,normal));
    var k: f32 = -0.14+0.21*cos(flutter);
    var l: f32 = -0.071+0.23*w*cos(t*7.0);
    var a: f32 = k*r.x*r.x+l*r.y*r.y;
    var b: f32 = 2.0*(k*r.x*o.x+l*r.y*o.y)-r.z;
    var c: f32 = k*o.x*o.x+l*o.y*o.y-o.z;
    var disc: f32 = b*b-4.0*a*c;
    if (disc < 0.0000001) { return bg; }
    var stable: f32 = -0.5*(b+mix(-1.0,1.0,step(0.0,b))*sqrt(disc));
    var hit: vec4f = bg;
    for (var j: i32 = 0; j < 2; j++) {
        var d: f32 = c/stable;
        if (j == 1) {
            if (abs(a) < 0.000001) { continue; }
            d = stable/a;
        }
        if (d < 0.0 || d >= hit.a) { continue; }
        var p: vec3f = o+r*d;
        if (p.x < 0.0 || p.x > 1.0) { continue; }
        var u: f32 = p.x;
        var h: f32 = -p.y;
        var margin: f32 = 0.0;
        var upper: f32 = 0.0;
        if (w < 0.5) {
            var tip: f32 = pow(max(0.0,1.0-fourth(u)),0.719);
            var lead: f32 = 0.073+0.29*(1.0-exp(-5.1*u))+0.139*sin(2.977*u);
            var mid: f32 = lead-0.229;
            var top: f32 = mid+0.229*tip;
            var bottom: f32 = mid-(0.219+0.153*sq(sin(2.431*u+0.117)))*tip;
            bottom += 0.0231*(abs(sin(31.0*u))-0.39)+0.0031*sin(127.0*u)*smoothstep(0.43,0.81,u);
            upper = top-p.y;
            margin = min(p.y-bottom,upper);
        } else {
            if (h < 0.0 || h > 1.19) { continue; }
            var tail: f32 = smoothstep(0.59,0.919,h);
            var center: f32 = 0.217+0.121*sin(h*5.31)+tail*(0.047*sin(h*17.0+t*2.0+side)+0.047*sin(flutter));
            var halfSpan: f32 = (0.091+0.236*sin(3.89*h+0.31))*(1.0-tail);
            halfSpan = max(0.0,halfSpan)+tail*(0.023+0.014*sin(21.0*h+2.0*t+side))*smoothstep(0.0,0.079,1.19-h);
            halfSpan += 0.013*sin(41.0*h+1.411)*(1.0-tail);
            margin = halfSpan-abs(u-center);
            upper = h;
        }
        if (margin < 0.0 || upper < 0.0) { continue; }
        var n: vec3f = normalize(normal-2.0*k*u*across-2.0*l*p.y*up);
        var key: f32 = sat(0.27+0.79*dot(n,normalize(vec3f(0.41,0.77,0.39))));
        var scatter: f32 = sat(0.258+0.741*dot(n,normalize(vec3f(-0.721,0.41,0.871))));
        var cWing: vec3f = silk(p.xy,w,h,margin,upper,key,scatter,side);
        var alpha: f32 = 0.791+0.118*sq(1.0-abs(dot(n,rd)))+0.016*key;
        alpha += 0.031*(1.0-smoothstep(0.0,0.041,margin));
        var body: f32 = exp(-sq(p.x/0.141)-sq((p.y+0.057)/0.231));
        cWing *= 1.0-0.517*body;
        hit = vec4f(mix(bg.rgb,cWing,alpha),d);
    }
    return hit;
}

// A combed coat in the moth's local frame. Roots repeat around each
// latitude. The growing tips drift outward from the spine as they turn.
fn filaments(arc: f32, y: f32, loft: f32, collar: f32, part: f32, px: f32) -> vec2f {
    var flare: f32 = sin(arc)*(0.159+0.253*collar);
    var lean: f32 = 0.31*flare+0.061*sin(arc*5.0+5.7*y+part);
    var s: f32 = arc+0.071*sin(y*37.0+arc*2.0)-lean*(loft+0.17)+y*(1.7*flare+0.64*sin(3.0*arc));
    var v: f32 = y+0.045*loft+0.017*cos(arc*3.0);
    var bunch: f32 = noise2(vec2f(7.1*s+part,v*11.0));
    s += 0.057*(bunch-0.5);
    var count: f32 = 23.0+23.0*collar;
    var family: f32 = s*count;
    var line: f32 = floor(family);
    var tip: f32 = v*(9.0-2.9*collar)+hashCell(vec2f(line,part));
    var id: vec2f = vec2f(line,floor(tip));
    var seed: f32 = hashCell(id);
    var depth: f32 = fract(tip);
    var strand: f32 = abs(fract(family)-0.5+(seed-0.5)*(0.23+depth*0.57));
    var width: f32 = (0.29-0.19*loft)*(0.47+0.53*depth);
    var aa: f32 = clamp(0.31*px*count/(0.067+0.043*collar),0.061,0.32);
    var hair: f32 = (1.0-smoothstep(width-aa,width+aa,strand))*smoothstep(0.0,0.27,depth)*(1.0-smoothstep(0.83,1.0,depth));
    return vec2f(hair,0.41*seed+0.31*bunch+0.28*noise2(vec2f(19.0*s+0.71,v*8.9)));
}

fn coat(eye: vec3f, rd: vec3f, root: vec3f, size: vec3f, j: i32, bg: vec4f) -> vec4f {
    var q: vec3f = (eye-root)/size;
    var v: vec3f = rd/size;
    var a: f32 = dot(v,v);
    var mid: f32 = -dot(q,v)/a;
    var axis: vec3f = q+v*mid;
    if (dot(axis,axis)>2.91 || mid<0.0) { return bg; }
    var collar: f32 = 0.0;
    if (j==1) { collar = 1.0; }
    var part: f32 = f32(j)*11.0;
    var px: f32 = mid/min(uniforms.resolution.y,uniforms.resolution.x*1.33);
    var hit: vec4f = bg;
    for (var i: i32 = 0; i<8; i++) {
        var loft: f32 = f32(i)/7.0;
        var offset: vec3f = vec3f(0.0,-loft*(0.021+0.013*collar),0.0);
        var cap: vec3f = size+loft*vec3f(0.014+0.013*collar,0.009,0.013+0.017*collar);
        var face: vec4f = orb(eye,rd,root+offset,cap);
        if (face.a>=hit.a || face.a>=120.0) { continue; }
        var n: vec3f = face.xyz;
        var p: vec3f = eye-root+rd*face.a-offset;
        var arc: f32 = atan2(p.x,max(0.0001,-p.z));
        var wave: f32 = 0.11*cos(arc*2.0)+0.013*sin(5.0*arc);
        var segment: f32 = repeatAt(p.y*17.3+wave);
        var band: f32 = smoothstep(0.019,0.29,segment);
        var mane: f32 = collar*exp(-sq((p.y-0.041)/0.083));
        var depth: f32 = 1.0-sat(-dot(n,rd));
        var warm: f32 = sat(0.53+dot(n,vec3f(0.417,0.49,-0.21)));
        var tufts: vec2f = filaments(arc,p.y,loft,collar,part,px);
        var locks: f32 = tufts.y;
        var tip: f32 = tufts.x;
        var guard: f32 = smoothstep(0.067,0.27,abs(p.x/cap.x));
        var extinction: f32 = (1.0-smoothstep(0.13,0.55,loft-0.53*locks-0.21*mane*guard));
        var alpha: f32 = sat(extinction*(0.17+0.76*tip+0.25*locks)+tip*smoothstep(0.39,0.89,locks));
        var join: f32 = 1.0;
        if (i==0) { alpha = 1.0; }
        if (j==0) {
            join = (0.49+0.51*band)*(0.57+0.43*smoothstep(0.0,0.129,-p.y));
            join *= 0.79+0.27*sat(-p.y*3.0);
        }
        if (j==1) { join *= 0.83+0.17*smoothstep(-0.15,-0.061,p.y); }
        var ao: f32 = 1.0-0.419*mane*sq(sin(arc));
        var shade: f32 = (0.049+0.691*locks+0.53*tip)*(0.317+0.791*warm)*join*ao;
        var col: vec3f = mix(vec3f(0.059,0.026,0.011),vec3f(1.471,1.129,0.579),sat(shade));
        col += vec3f(1.21,1.139,0.797)*(0.97*sq(tip)+0.16*sq(loft)+0.13*mane)*locks;
        col += vec3f(1.511,1.19,0.703)*sq(depth)*(0.097+0.731*locks);
        if (alpha>0.019) { hit = vec4f(mix(hit.rgb,col,alpha),face.a); }
    }
    return hit;
}
fn down(eye: vec3f, rd: vec3f, bg: vec4f, t: f32) -> vec4f {
    var hit: vec4f = bg;
    for (var j: i32 = 0; j < 5; j++) {
        var root: vec3f = vec3f(0.0, -0.319, -0.034);
        var size: vec3f = vec3f(0.053, 0.291, 0.056);
        if (j == 1) { root = vec3f(0.0, -0.079, -0.083); size = vec3f(0.116, 0.154, 0.102); }
        if (j == 2) { root = vec3f(0.0, 0.061, -0.094); size = vec3f(0.080, 0.070, 0.072); }
        if (j > 2) { root = vec3f(0.127 * f32(j) - 0.444, 0.084, -0.139); size = vec3f(0.0265); }
        if (j<3) {
            hit = coat(eye,rd,root,size,j,hit);
            continue;
        }
        var face: vec4f = orb(eye, rd, root, size);
        if (face.a >= 120.0 || face.a >= hit.a) { continue; }
        var n: vec3f = face.xyz;
        var rim: f32 = fourth(1.0-sat(-dot(n,rd)));
        var col: vec3f = vec3f(0.012,0.008,0.006)+vec3f(1.95,1.65,0.85)*rim;
        col += vec3f(3.8)*pow(sat(dot(reflect(rd,n),normalize(vec3f(0.31,0.61,-0.57)))),22.0);
        hit = vec4f(col,face.a);
    }
    // Delicate warm golden-amber feathered comb antennae curving gracefully
    for (var j: i32 = 0; j < 2; j++) {
        var s: f32 = 2.0 * f32(j) - 1.0;
        var d: f32 = (-0.171 - eye.z) / max(0.001, rd.z);
        if (d<=0.0 || d > hit.a) { continue; }
        var q: vec3f = eye + d * rd;
        var uv: vec2f = turn(vec2f(q.x * s - 0.033, q.y - 0.071), 0.191 + 0.041 * sin(3.0 * t + s));
        var v: f32 = uv.y / 0.427;
        if (v > 0.0 && v < 1.0) {
            var x: f32 = abs(uv.x - 0.084 * v * v);
            var width: f32 = 0.051 * pow(max(0.0,sin(3.14159265 * v)), 0.68);
            var hairs: f32 = 1.0-smoothstep(0.071,0.42,repeatAt((uv.y-x*0.77-3.7*x*x)*69.0));
            hairs *= 0.81+0.19*sin(uv.y*183.0);
            var alpha: f32 = max(1.0 - smoothstep(0.0019, 0.0067, x), hairs * (1.0 - smoothstep(width, width + 0.004, x)));
            if (alpha > 0.046) {
                var plumeCol: vec3f = mix(vec3f(0.713, 0.317, 0.079), vec3f(1.919, 1.471, 0.711), v);
                hit = vec4f(mix(hit.rgb, plumeCol, alpha), d);
            }
        }
    }
    return hit;
}

fn mothFlight(eye: vec3f, rd: vec3f, bg: vec4f) -> vec4f {
    var t: f32 = phase();
    var frame: f32 = smoothstep(0.59,1.56,uniforms.resolution.x/uniforms.resolution.y);
    var z: f32 = 2.119+0.111*sin(t)+0.081*cos(2.0*t);
    var x: f32 = (-0.377+0.791*(uniforms.flight-0.51))*(0.21+0.79*frame);
    var h: f32 = 0.251-0.231*uniforms.approach+(0.391+0.063*frame)*z+0.047*sin(2.0*t+0.011)+0.021*cos(t*7.0)+0.11*sin(t);
    var center: vec3f = vec3f(x,h,z);
    var radius: f32 = 0.437+0.19*frame;
    var o: vec3f = (eye-center)/radius;
    var distanceTo: f32 = -dot(o,rd);
    if (length(o+distanceTo*rd) > 1.537 || distanceTo*radius > bg.a+0.946) { return bg; }
    var roll: f32 = 0.623+0.141*cos(t)+0.073*sin(3.0*t);
    var bank: f32 = 0.221*sin(t*2.0)+0.107*cos(t);
    var rel: vec3f = vec3f(turn(o.xy,roll),o.z);
    var dir: vec3f = vec3f(turn(rd.xy,roll),rd.z);
    var xz: vec2f = turn(rel.xz,bank);
    var xzDir: vec2f = turn(dir.xz,bank);
    var localEye: vec3f = vec3f(xz.x,turn(vec2f(rel.y,xz.y),-0.359));
    var localRay: vec3f = vec3f(xzDir.x,turn(vec2f(dir.y,xzDir.y),-0.359));
    var hit: vec4f = vec4f(bg.rgb,bg.a/radius);
    for (var j: i32 = 1; j >= 0; j--) {
        hit = wing(localEye,localRay,-1.0,f32(j),t,hit);
        hit = wing(localEye,localRay,1.0,f32(j),t,hit);
    }
    hit = down(localEye,localRay,hit,t);
    return vec4f(hit.rgb,hit.a*radius);
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(valleyTex,0)));
    var bed: vec4f = textureLoad(valleyTex,pixel,0);
    return mothFlight(camera(),viewRay(uv),bed);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
