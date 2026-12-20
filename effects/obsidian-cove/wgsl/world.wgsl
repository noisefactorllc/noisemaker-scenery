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
@group(0) @binding(1) var fieldTex: texture_2d<f32>;
@group(0) @binding(2) var grainTex: texture_2d<f32>;
@group(0) @binding(3) var cloudTex: texture_2d<f32>;
@group(0) @binding(4) var crestTex: texture_2d<f32>;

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

// Mirror-wet sloping volcanic black sand shore descending into Atlantic surf on the right
fn beachHeight(xz: vec2f, zScroll: f32) -> f32 {
    var pzLin: f32 = xz.y + zScroll;
    var cx: f32 = coveCenterX(pzLin);
    var dx: f32 = xz.x - cx;
    var slope: f32 = -0.062 * clamp(dx,-4.5,6.0) + 0.08 * smoothstep(-3.4, -1.2, -dx);
    var undul: f32 = (noise2Z(vec2f(xz.x * 0.75, pzLin * 0.5), 12.0) - 0.5) * 0.055;
    return -0.22 + slope + undul;
}

// Rolling North Atlantic surf heightfield surging onto the volcanic beach
fn surfHeight(xz: vec2f, zScroll: f32, t: f32) -> f32 {
    var pzLin: f32 = xz.y + zScroll;
    var cx: f32 = coveCenterX(pzLin);
    var dx: f32 = xz.x - cx;
    var sAmp: f32 = 0.45 + 0.75 * sat(uniforms.surf);
    var shoreFade: f32 = smoothstep(-0.2, 2.2, dx);
    var k1: f32 = 6.28318530718 / 8.0;
    var k2: f32 = 6.28318530718 / 4.0;
    var rollA: f32 = sin(dx * 1.45 - pzLin * k1 + t * 5.0);
    var rollB: f32 = sin(dx * 2.45 - pzLin * k2 + t * 7.0 + 1.2);
    var swash: f32 = sin(dx * 0.95 + pzLin * (6.28318530718 / 12.0) + t) * 0.055;
    var crestA: f32 = sq(max(0.0, 0.55 + 0.45 * rollA));
    var crestB: f32 = sq(max(0.0, 0.50 + 0.50 * rollB));
    var chop: f32 = (noise2Z(vec2f(xz.x * 2.2 + 0.25 * sin(t), pzLin * 2.0), 48.0) - 0.5) * 0.07;
    return -0.34 + swash + shoreFade * sAmp * (0.165 * crestA + 0.09 * crestB + chop);
}


fn beachSample(p: vec2f, zScroll: f32) -> f32 {
    var q: vec2f = (p+vec2f(9.0,zScroll))*16.0;
    if (q.x<0.0 || q.x>=640.0) { return beachHeight(p,zScroll); }
    q.y = wrapMod(q.y,384.0);
    var h: vec4f = textureLoad(crestTex,vec2i(q)+vec2i(0,384),0);
    var f: vec2f = fract(q);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

fn crestHeight(p: vec2f, zScroll: f32, t: f32) -> f32 {
    var q: vec2f = (p+vec2f(9.0,zScroll))*16.0;
    if (q.x<0.0 || q.x>=640.0) { return surfHeight(p,zScroll,t); }
    q.y = wrapMod(q.y,384.0);
    var h: vec4f = textureLoad(crestTex,vec2i(q),0);
    var f: vec2f = fract(q);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

// Trace rolling Atlantic surf heightfield cleanly
fn traceSurf(eye: vec3f, ray: vec3f, maxDist: f32, zScroll: f32, t: f32) -> f32 {
    if (ray.y > 0.05) { return maxDist; }
    var tm: f32 = max(0.65,(eye.y-0.065)/max(0.0001,-ray.y));
    var lastT: f32 = min(tm,maxDist);
    for (var i: i32 = 0; i < 40; i++) {
        tm = min(tm,maxDist);
        var p: vec3f = eye + ray * tm;
        var h: f32 = crestHeight(p.xz, zScroll, t);
        if (p.y <= h+0.0015 && p.y <= surfHeight(p.xz,zScroll,t)) {
            var lo: f32 = lastT;
            var hi: f32 = tm;
            for (var b: i32 = 0; b < 6; b++) {
                var mid: f32 = 0.5 * (lo + hi);
                var pm: vec3f = eye + ray * mid;
                if (pm.y <= surfHeight(pm.xz, zScroll, t)) { hi = mid; } else { lo = mid; }
            }
            return hi;
        }
        if (tm>=maxDist) { break; }
        lastT = tm;
        tm += max(0.037, (p.y - h) * 0.601 + 0.004 * tm);
    }
    return maxDist;
}


fn tilt() -> vec2f { return vec2f(0.091,-0.057); }

fn cellOf(p: vec2f) -> vec2f {
    var stride: vec2f = vec2f(0.577350269,1.0);
    var a: vec2f = floor(p/stride+vec2f(0.5))*stride;
    var b: vec2f = (floor(p/stride)+vec2f(0.5))*stride;
    if (dot(p-b,p-b)<dot(p-a,p-a)) { return b; }
    return a;
}

fn stone(c: vec2f) -> vec4f {
    var row: f32 = round(c.y*2.0);
    var col: f32 = round(c.x*1.732050808-fract(row*0.5))+24.0;
    return textureLoad(fieldTex,vec2i(vec2f(clamp(col,0.0,47.0),row-96.0*floor(row/96.0))),0);
}

fn dip(key: f32) -> vec2f {
    return (vec2f(key,fract(key*19.43))-vec2f(0.5))*0.91;
}

fn axes(q: vec2f) -> vec3f {
    return vec3f(q.x,0.5*q.x+0.866025404*q.y,-0.5*q.x+0.866025404*q.y);
}

// Clip the inset prism with a second set of bevels. The chip depth
// varies with the stress of each fracture and falls off below its lip.
fn fractured(q: vec2f, d: vec2f, s: vec2f, y: f32, v: f32, bottom: f32, topY: f32, key: f32, beginT: f32, endT: f32) -> vec4f {
    var topN: vec3f = vec3f(s.x,1.0+dot(s,tilt()),s.y);
    var a: f32 = beginT;
    var b: f32 = endT;
    var normal: vec3f = -sign(v)*topN;
    if (abs(v)>0.000001) {
        var roof: f32 = (topY-y)/v;
        var floorT: f32 = (bottom-y)/v;
        a = max(a,min(roof,floorT));
        b = min(b,max(roof,floorT));
    } else if (y<bottom || y>topY) {
        return vec4f(0.0,0.0,0.0,100.0);
    }
    if (a>b) { return vec4f(0.0,0.0,0.0,100.0); }
    var r: f32 = 0.281-0.022*key;
    var depth: f32 = 0.057+0.113*fract(key*71.11);
    // Clip all side planes together. Only enter the bevel solver if
    // the first point is actually cut away by an oblique end face.
    var oriented: vec3f = axes(d);
    var speed: vec3f = max(abs(oriented),vec3f(0.0000001));
    var lines: vec3f = axes(q);
    var advance: vec3f = lines*sign(oriented);
    var nearT: vec3f = (-vec3f(r)-advance)/speed;
    var farT: vec3f = (vec3f(r)-advance)/speed;
    var sideT: f32 = max(nearT.x,max(nearT.y,nearT.z));
    b = min(b,min(farT.x,min(farT.y,farT.z)));
    if (max(sideT,a)>b || (abs(oriented.x)<1e-7 && abs(lines.x)>r)
        || (abs(oriented.y)<1e-7 && abs(lines.y)>r)
        || (abs(oriented.z)<1e-7 && abs(lines.z)>r)) {
        return vec4f(0.0,0.0,0.0,100.0);
    }
    if (sideT>a) {
        var n: vec2f = vec2f(-sign(oriented.x),0.0);
        if (nearT.y>nearT.x) { n = vec2f(0.5,0.866025404)*(-sign(oriented.y)); }
        if (nearT.z>max(nearT.x,nearT.y)) { n = vec2f(-0.5,0.866025404)*(-sign(oriented.z)); }
        normal = vec3f(n.x,dot(n,tilt()),n.y);
        a = sideT;
    }
    var cutSlope: f32 = 0.41+0.68*fract(key*37.09);
    var atY: f32 = y+a*v;
    var lateral: vec3f = abs(lines+a*oriented);
    var edge: f32 = max(lateral.x,max(lateral.y,lateral.z));
    if (edge<=r-depth+cutSlope*min(topY-atY,atY-bottom)) {
        return vec4f(normalize(normal),a);
    }
    for (var j: i32 = 0; j<3; j++) {
        var axis: vec2f = vec2f(1.0,0.0);
        if (j==1) { axis = vec2f(0.5,0.866025404); }
        if (j==2) { axis = vec2f(-0.5,0.866025404); }
        var side: vec3f = vec3f(axis.x,dot(axis,tilt()),axis.y);
        var o: f32 = dot(q,axis);
        var u: f32 = dot(d,axis);
        for (var i: i32 = 1; i<3; i++) {
            var dist: f32 = y-topY;
            var dy: f32 = v;
            var cap: vec3f = topN;
            if (i==2) { dist = bottom-y; dy = -v; cap = -topN; }
            var bevel: f32 = cutSlope;
            var intercept: f32 = r-depth-bevel*dist;
            var nearV: f32 = -abs(u)+bevel*dy;
            var farV: f32 = abs(u)+bevel*dy;
            var nearD: f32 = intercept+sign(u)*o;
            var farD: f32 = intercept-sign(u)*o;
            if (nearV<0.0) {
                var ta: f32 = nearD/nearV;
                if (ta>a) { a = ta; normal = cap*bevel-side*sign(u); }
            } else { b = min(b,nearD/max(0.000001,nearV)); }
            if (farV>0.0) { b = min(b,farD/farV); }
            else {
                var tb: f32 = farD/min(-0.000001,farV);
                if (tb>a) { a = tb; normal = cap*bevel+side*sign(u); }
            }
        }
    }
    if (b>=a) { return vec4f(normalize(normal),a); }
    return vec4f(0.0,0.0,0.0,100.0);
}

// Walk actual prism boundaries in sheared coordinates. Within a cell,
// intersect the two oblique fault planes and the independent lower ledge.
fn traceRift(eye: vec3f, ray: vec3f, limit: f32, scroll: f32) -> vec4f {
    var e: vec2f = eye.xz+vec2f(0.0,scroll)+tilt()*eye.y;
    var d: vec2f = ray.xz+tilt()*ray.y;
    var c: vec2f = cellOf(e);
    var facing: vec3f = sign(axes(d));
    var inv: vec3f = vec3f(1.0)/max(abs(axes(d)),vec3f(0.000001));
    var face: vec2f = vec2f(0.0);
    var at: f32 = 0.0001;
    for (var i: i32 = 0; i<80; i++) {
        if (at>=limit || abs(c.x)>13.2 || eye.y+at*ray.y>12.61) { break; }
        var q: vec2f = e-c;
        var ends: vec3f = (vec3f(0.288675135)-facing*axes(q))*inv;
        var farT: f32 = min(ends.x,min(ends.y,ends.z));
        var k: vec4f = stone(c);
        if (k.y> -1.0 || k.z> -0.67) {
            var s: vec2f = dip(k.w);
            var y: f32 = eye.y+dot(q,s);
            var v: f32 = ray.y+dot(d,s);
            var here: f32 = y+at*v;
            var nextY: f32 = y+farT*v;
            var cut: vec4f = vec4f(0.0,0.0,0.0,100.0);
            if (max(here,nextY)>=k.x && min(here,nextY)<=k.y) {
                cut = fractured(q,d,s,y,v,k.x,k.y,k.w,at,min(limit,farT));
            }
            if (min(here,nextY)<=k.z && k.z> -0.67) {
                var toe: vec4f = fractured(q,d,s,y,v,-4.0,k.z,k.w,at,min(limit,farT));
                if (toe.w<cut.w) { cut = toe; }
            }
            if (cut.w<99.0) { return cut; }
        }
        face = -vec2f(1.0,0.0)*facing.x;
        if (ends.y<ends.x) { face = -vec2f(0.5,0.866025404)*facing.y; }
        if (ends.z<min(ends.x,ends.y)) { face = -vec2f(-0.5,0.866025404)*facing.z; }
        c -= face*0.577350269;
        at = farT;
    }
    return vec4f(0.0,0.0,0.0,100.0);
}

fn clearance(p: vec3f) -> f32 {
    var q: vec2f = p.xz+tilt()*p.y;
    var c: vec2f = cellOf(q);
    var k: vec4f = stone(c);
    var y: f32 = p.y+dot(q-c,dip(k.w));
    return min(y-k.z,max(y-k.y,k.x-y));
}

// A wet sand reflection covers more than one joint. Interpolate a
// bounded occlusion value on the triangular lattice in the footprint.
fn contactAt(c: vec2f, height: f32, width: f32) -> f32 {
    var k: vec4f = stone(c);
    return smoothstep(-width,width,min(height-k.z,max(height-k.y,k.x-height)));
}

fn reflectionAperture(p: vec3f, l: vec3f) -> f32 {
    var visibility: f32 = 1.0;
    var xAxis: vec2f = vec2f(0.577350269,0.0);
    var zAxis: vec2f = vec2f(0.288675135,0.5);
    for (var i: i32 = 0; i<8; i++) {
        var d: f32 = 0.39+f32(i)*(0.21+0.161*f32(i));
        var q: vec3f = p+d*l;
        var xz: vec2f = q.xz+tilt()*q.y;
        var f: vec2f = fract(vec2f(xz.x*1.732050808-xz.y,xz.y*2.0));
        var side: f32 = 1.0;
        if (f.x+f.y>1.0) { f = vec2f(1.0)-f; side = -1.0; }
        var c: vec2f = xz-side*(xAxis*f.x+zAxis*f.y);
        var w: f32 = 0.39+0.19*d;
        var a: f32 = contactAt(c,q.y,w);
        var b: f32 = contactAt(c+xAxis*side,q.y,w);
        var h: f32 = contactAt(c+zAxis*side,q.y,w);
        var light: f32 = a+(b-a)*f.x+(h-a)*f.y;
        visibility = min(visibility,light);
    }
    return 0.31+0.69*smoothstep(0.04,0.97,visibility);
}

// Integrate penumbra through the opening, including the broken rim.
fn opening(p: vec3f, l: vec3f) -> f32 {
    var shadow: f32 = 1.0;
    for (var i: i32 = 0; i<9; i++) {
        var d: f32 = 0.19+f32(i)*(0.25+f32(i)*0.127);
        var q: vec3f = p+d*l;
        var w: f32 = 0.04+0.084*d;
        shadow = min(shadow,smoothstep(-w,w,clearance(q)));
    }
    return shadow;
}

fn mineral(p: vec2f) -> vec4f {
    var q: vec2f = abs(fract(p*0.5)*2.0-vec2f(1.0))*574.999;
    var i: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(grainTex,i,0),textureLoad(grainTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(grainTex,i+vec2i(0,1),0),textureLoad(grainTex,i+vec2i(1,1),0),f.x),f.y);
}

fn evalCoveSky(rd: vec3f, sun: vec3f) -> vec3f {
    var az: f32 = atan2(rd.x,max(rd.z,0.00001));
    var q: vec2f = clamp(vec2f((az/3.6+0.5)*576.0,max(rd.y,0.0)*208.0)-vec2f(0.5),vec2f(0.0),vec2f(574.99,206.99));
    var uv: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    var sky: vec3f = mix(mix(textureLoad(cloudTex,uv,0).rgb,textureLoad(cloudTex,uv+vec2i(1,0),0).rgb,f.x),
        mix(textureLoad(cloudTex,uv+vec2i(0,1),0).rgb,textureLoad(cloudTex,uv+vec2i(1,1),0).rgb,f.x),f.y);
    var solar: f32 = exp(-sq(length(rd-sun)*88.0));
    return sky+vec3f(3.0,2.06,1.1)*solar*uniforms.horizonGlow;
}

// Offshore pinnacles and a receding promontory.
fn offshore(rd: vec3f, sky: vec3f, t: f32) -> vec3f {
    var x: f32 = atan2(rd.x,max(rd.z,0.001))+0.021*cos(t);
    var y: f32 = rd.y+0.024;
    var p: vec2f = vec2f(x,y);
    var crag: f32 = fbm(p*71.31)-0.5;
    var u: f32 = x+0.081*y+0.005*crag;
    var fin: f32 = max(0.097-1.96*abs(u-0.128+0.019*crag),0.089-3.49*abs(u-0.101));
    var pin: f32 = 0.079-4.35*abs(u-0.313+0.012*crag)+0.009*cos(y*117.0);
    var island: f32 = 0.171-0.87*max(0.0,x+0.111)+0.106*(noise2(p*17.0)-0.5);
    var topY: f32 = max(island,max(fin,pin))+0.013*crag;
    var m: f32 = smoothstep(-0.002,0.002,topY-y)*smoothstep(-0.009,0.001,y+0.003*crag);
    var rock: vec3f = vec3f(0.029,0.041,0.058)*(1.0+crag*1.71+0.418*sat((y-0.061)*27.0));
    return mix(sky,rock+vec3f(0.038,0.051,0.075)*uniforms.mist,m);
}

// Resolve contact-darkened faults, transverse cooling cracks, exposed
// mineral faces and the water film in a basis attached to each column.
fn basaltLight(p: vec3f, n: vec3f, ray: vec3f, sun: vec3f, depth: f32) -> vec3f {
    var xz: vec2f = p.xz+tilt()*p.y;
    var c: vec2f = cellOf(xz-n.xz*0.001);
    var k: vec4f = stone(c);
    var q: vec2f = xz-c;
    var slope: vec2f = dip(k.w);
    var y: f32 = p.y+dot(q,slope);
    var split: f32 = min(abs(k.z-y),min(abs(k.y-y),abs(k.x-y)));
    var h: vec3f = abs(axes(q));
    var lip: f32 = max(max(h.x,h.y),h.z);
    var second: f32 = min(max(h.x,h.y),min(max(h.x,h.z),max(h.z,h.y)));
    var rim: f32 = min(0.285-second,mix(split,0.285-lip,step(0.71,abs(n.y))));
    var axis: vec3f = vec3f(0.0,1.0,0.0);
    if (abs(n.y)>0.61) { axis = vec3f(0.0,0.0,1.0); }
    var side: vec3f = normalize(cross(axis,n));
    var up: vec3f = cross(n,side);
    var rel: vec3f = vec3f(q.x,p.y,q.y);
    var uv: vec2f = vec2f(dot(rel,side),dot(rel,up))+vec2f(9.17,3.631)*k.w;
    var rock: vec4f = mineral(uv*vec2f(0.321,0.237));
    var grainUV: vec2f = uv*vec2f(0.571,0.43);
    var pore: vec4f = mineral(grainUV);
    // Deeper joints collect water and release a thin iron stain downhill.
    var streakUV: vec2f = vec2f(uv.x*0.481+0.013*rock.x+0.009*pore.g,uv.y*0.031);
    var oxide: vec4f = mineral(streakUV);
    var seep: f32 = smoothstep(0.45,0.66,oxide.x+0.11*(rock.y-0.48));
    var shell: f32 = 1.0-smoothstep(0.0,0.13,rock.z*0.127+0.27*(pore.y-0.57));
    var band: f32 = y*(0.811+0.629*k.w)+0.123*rock.x+0.061*pore.y+k.w*8.31;
    var gap: f32 = abs(fract(band)-0.5);
    var joint: f32 = smoothstep(0.002,0.028+0.013*rock.x,gap);
    var chip: f32 = 1.0-smoothstep(0.0,0.046,rim-0.037*(rock.y-0.5));
    var size: f32 = min(depth*0.0014,0.021);
    var offset: vec2f = vec2f(max(size,0.0021),0.0);
    var ex: f32 = mineral(grainUV+offset).y-pore.y;
    var ey: f32 = mineral(grainUV+offset.yx).y-pore.y;
    var sw: f32 = 1.0-smoothstep(4.0,23.0,depth);
    var strength: f32 = (0.27+1.38*sw)*(0.53+0.76*uniforms.basalt);
    var bevel: vec3f = axis*sign(y-k.x)*(-0.173)+side*sign(dot(side,rel))*0.217;
    var erode: f32 = sat((rock.x-0.37)*2.81);
    bevel += vec3f(0.29,0.478,-0.092)*(rock.y-0.494)*2.76;
    var normal: vec3f = normalize(n+bevel*(chip+0.51*erode)-(side*ex+up*ey)*strength+up*(joint-1.0)*0.39);
    var fault: f32 = (0.93*shell+0.57*(1.0-pore.z))*sw;
    normal = normalize(normal+(0.47*side*(oxide.y-0.39)-0.35*up*(rock.y-0.57))*fault);
    var wet: f32 = sat(0.12+0.84*(1.0-smoothstep(-0.2,1.57,y+0.32*rock.x))+0.37*rock.x-0.19*pore.y+0.29*seep*shell);
    var rough: f32 = clamp(0.42+0.34*rock.y+0.16*pore.x-0.39*wet-0.11*chip,0.129,0.91);
    var v: vec3f = -ray;
    var r: vec3f = reflect(ray,normal);
    var nv: f32 = sat(dot(normal,v));
    var fresnel: f32 = 0.037+0.963*pow(1.0-nv,5.0);
    var exposed: f32 = opening(p+n*0.12,sun);
    var sky: f32 = smoothstep(-0.12,1.0,clearance(p+n*0.27+vec3f(0.11,0.58,0.14)));
    var occl: f32 = 0.442+0.79*sat(0.59*sky+0.41*exposed);
    var light: vec3f = vec3f(0.451,0.585,0.71)*(0.46+0.54*normal.y)+vec3f(0.199,0.327,0.553)*sat(-normal.x);
    light += vec3f(1.471,0.938,0.518)*sat(dot(sun,normal))*exposed;
    var albedo: vec3f = mix(vec3f(0.017,0.018,0.023),vec3f(0.089,0.078,0.061),sat(rock.x*1.62-0.47));
    albedo *= vec3f(1.0)+vec3f(0.83,0.33,0.043)*(1.0-wet)*seep*shell;
    albedo += vec3f(0.014,0.013,0.011)*chip*(0.6+rock.y);
    var bounce: f32 = (0.41+0.59*sat(-normal.y))*(0.21+0.79*sky);
    light += vec3f(0.20,0.27,0.32)*bounce;
    var albedoLit: vec3f = light*albedo*(0.241+1.051*rock.y+0.63*chip)*(1.0-0.281*wet);
    var a2: f32 = sq(sq(rough));
    var nh: f32 = sat(dot(normal,normalize(v+sun)));
    var spec: f32 = a2/(0.009+sq(nh*nh*(a2-1.0)+1.0));
    var fill: f32 = sat(dot(r,normalize(vec3f(0.21,0.36,1.0))));
    var glossy: vec3f = vec3f(0.26,0.421,0.613)*(0.063+pow(fill,5.0)+0.18*sat(r.y));
    glossy += vec3f(0.89,0.61,0.39)*exposed*(0.041*spec+0.32*pow(sat(dot(r,sun)),12.0));
    var flake: f32 = smoothstep(0.0,0.12,rock.z+0.53*rock.y-0.41);
    var result: vec3f = albedoLit*(0.73+0.871*joint*chip+0.31*rock.x)+glossy*(0.51+1.13*wet)*min(fresnel,0.41)*(1.0-rough);
    return result*(0.801+0.337*flake)*occl*(0.39+0.61*joint)*(1.0-0.581*(1.0-rock.z)*smoothstep(0.29,0.71,rock.x))*(0.241+1.54*pore.y);
}
fn shadeSand(p: vec3f, nIn: vec3f, ray: vec3f, zScroll: f32, t: f32, breakDir: vec3f) -> vec3f {
    var pzLin: f32 = p.z + zScroll;
    var cx: f32 = coveCenterX(pzLin);
    var dx: f32 = p.x - cx;

    var glowAmt: f32 = 0.35 + 1.05 * sat(uniforms.horizonGlow);
    var fAmt: f32 = sat(uniforms.foam);

    // Mirror-wet black volcanic basalt sand beach with cave-occluded sky reflection and lacy swash webs
    var sandFine: f32 = noise2Z(vec2f(p.x * 16.0, pzLin * 14.0), 336.0);
    var pebble: f32 = noise2Z(vec2f(p.x * 7.5 + 2.1, pzLin * 7.0), 168.0);
    var surfH: f32 = surfHeight(p.xz, zScroll, t);
    var waterEdge: f32 = p.y - surfH;
    var silica: vec4f = mineral(vec2f(p.x*0.217,pzLin*0.25));
    // Tide film left by the previous crest drains through the coarser sand.
    var inland: f32 = max(0.0,-dx);
    var runnels: vec4f = mineral(vec2f(p.x*0.041,pzLin*0.125+0.018*sin(p.x*7.0)));
    var prior: f32 = surfHeight(p.xz,zScroll,t-0.52);
    var spray: f32 = 0.017*silica.g+0.054*runnels.x+0.043*runnels.y;
    var ridge: f32 = 0.006*sin(p.x*41.0+17.0*runnels.x)+0.025*(sandFine-0.5);
    var drawdown: f32 = p.y-max(surfH,prior-0.027)+ridge-spray;
    var film: f32 = (1.0-smoothstep(0.014,0.093,drawdown))*(1.0-smoothstep(0.02,0.83,inland));
    var wetness: f32 = 0.039+0.961*(1.0-smoothstep(0.085,0.258,waterEdge-spray-0.028*sin(pzLin*1.57079633)));

    var n: vec3f = normalize(nIn + vec3f((sandFine - 0.5) * 0.055 * (0.59 - 0.49 * wetness), 0.0, (pebble - 0.5) * 0.048 * (0.59 - 0.49 * wetness)));
    var footprint: f32 = smoothstep(3.1,10.7,length(p));
    var facet: f32 = (0.097-0.074*film)*(1.0-0.91*footprint);
    n = normalize(mix(n,vec3f(0.021,1.0,0.0),0.83*film)
        +vec3f(silica.w-0.5,0.0,runnels.w-0.5)*facet
        +vec3f(sandFine-0.5,0.0,runnels.x-0.5)*0.038);
    var sandAlb: vec3f = mix(vec3f(0.012, 0.014, 0.018), vec3f(0.048, 0.050, 0.054), sat(pebble * 0.55 + sandFine * 0.45));
    sandAlb = mix(sandAlb, sandAlb * 0.55, wetness);

    var bzS: f32 = wrapMod(pzLin + 20.97, 48.0) - 0.5 * 48.0;
    var underCave: f32 = (1.0 - smoothstep(2.4, 5.4, abs(bzS))) * (1.0 - smoothstep(1.2, 3.6, dx));


    var reflDir: vec3f = reflect(ray, n);
    reflDir.y = max(0.01, reflDir.y);
    var reflSky: vec3f = evalCoveSky(normalize(reflDir), breakDir) * reflectionAperture(p+vec3f(0.0,0.176,zScroll),reflDir);
    var fres: f32 = mix(0.078+0.22*film, 0.46+0.39*film, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.2)) * wetness;
    var col: vec3f = mix(sandAlb * vec3f(0.28, 0.32, 0.38) * mix(1.0, 0.48, underCave), reflSky * (0.78+0.36*film), fres);

    var hVec: vec3f = normalize(breakDir - ray);
    var sandGlint: f32 = pow(max(1e-4, sat(dot(n, hVec))), 44.0) * wetness * glowAmt * 0.034*sat(2.0*reflSky.r);
    var grazing: f32 = pow(sat(1.0+dot(ray,n)),3.1);
    var radiance: f32 = sat(reflSky.r*3.2);
    var shards: f32 = smoothstep(0.71,0.91,silica.w)*smoothstep(0.59,0.73,runnels.w);
    var grains: f32 = mix((0.53+0.61*silica.w+0.4*silica.y),1.0,footprint);
    col *= mix(grains,1.0,0.66*film);
    col += (0.016+0.081*grazing)*shards*(1.0-footprint)*vec3f(0.79,0.82,0.93);
    col += vec3f(0.95, 0.72, 0.42)*(sandGlint+film*radiance*0.13*pow(sat(dot(n,hVec)),73.0));

    // Delicate lacy white swash foam webs trailing on the wet black sand along the surf margin
    var swashZone: f32 = exp(-sq((waterEdge - 0.03) * 29.0)) * smoothstep(-1.4, 0.4, dx);
    var laceA: f32 = fbm3Z(vec2f(p.x * 3.8 + 0.16 * sin(t), pzLin * 3.5), 84.0);
    var laceB: f32 = noise2Z(vec2f(p.x * 11.5 + laceA * 2.4, pzLin * 11.0), 264.0);
    var laceWeb: f32 = smoothstep(0.46, 0.81, laceA * 0.46 + laceB * 0.54) * swashZone * (0.45 + 0.65 * fAmt);
    var foamCol: vec3f = mix(vec3f(0.46, 0.54, 0.58), vec3f(0.86, 0.84, 0.80), sat(glowAmt * 0.55 + 0.35));
    col = mix(col, foamCol, sat(laceWeb*0.58*(1.0-smoothstep(0.004,0.059,waterEdge-0.013*(silica.a-0.5)))));
    return col*(0.993+(0.42*(silica.g-0.51)+0.27*(silica.a-0.5))*(1.0-footprint));
}

// Shade foaming North Atlantic breaking rollers sweeping into the cove
fn shadeSurf(p: vec3f, ray: vec3f, zScroll: f32, t: f32, breakDir: vec3f) -> vec3f {
    var pzLin: f32 = p.z + zScroll;
    var glowAmt: f32 = 0.35 + 1.05 * sat(uniforms.horizonGlow);
    var fAmt: f32 = sat(uniforms.foam);

    var e: f32 = 0.055;
    var hC: f32 = surfHeight(p.xz, zScroll, t);
    var hL: f32 = surfHeight(p.xz - vec2f(e, 0.0), zScroll, t);
    var hR: f32 = surfHeight(p.xz + vec2f(e, 0.0), zScroll, t);
    var hD: f32 = surfHeight(p.xz - vec2f(0.0, e), zScroll, t);
    var hU: f32 = surfHeight(p.xz + vec2f(0.0, e), zScroll, t);
    var n: vec3f = normalize(vec3f(hL - hR, 2.0 * e, hD - hU));

    var ripA: f32 = noise2Z(vec2f(p.x * 6.5 + 0.22 * sin(t), pzLin * 6.0), 144.0) - 0.5;
    var ripB: f32 = noise2Z(vec2f(p.x * 14.0 - 0.18 * cos(t), pzLin * 13.0), 312.0) - 0.5;
    n = normalize(n + vec3f(ripA * 0.25 + ripB * 0.117, 0.0, ripA * 0.14 - ripB * 0.09));

    var bY: f32 = beachHeight(p.xz, zScroll);
    var wDepth: f32 = max(0.0, hC - bY);
    var crestH: f32 = sat((hC + 0.32) * 2.87);

    var deepSlate: vec3f = vec3f(0.029, 0.049, 0.065);
    var shallowTeal: vec3f = vec3f(0.061, 0.119, 0.131);
    var waterBody: vec3f = mix(deepSlate, shallowTeal, sat(crestH * 0.72 + exp(-wDepth * 4.5) * 0.35));

    var reflDir: vec3f = reflect(ray, n);
    reflDir.y = max(0.015, reflDir.y);
    var reflSky: vec3f = evalCoveSky(normalize(reflDir), breakDir);
    var fres: f32 = mix(0.08, 0.86, pow(max(1e-4, 1.0 - sat(dot(n, -ray))), 3.2));
    var col: vec3f = mix(waterBody, reflSky * 0.26, fres);

    var hVec: vec3f = normalize(breakDir - ray);
    var glint: f32 = 0.61*pow(max(1e-4, sat(dot(n, hVec))), 44.0) * glowAmt * 0.13;
    col += vec3f(1.05, 0.80, 0.48) * glint;

    // Perforated frothy breaking roller crests and swash lace webs
    var laceA: f32 = fbm3Z(vec2f(p.x * 2.8 + 0.25 * sin(t), pzLin * 2.5), 60.0);
    var laceB: f32 = noise2Z(vec2f(p.x * 9.0 + laceA * 2.6, pzLin * 8.5), 204.0);
    var cavities: f32 = smoothstep(0.28, 0.76, noise2Z(vec2f(p.x * 15.0 - laceB * 1.8, pzLin * 14.0), 336.0));
    var foamUV: vec2f = vec2f(p.x*0.552+0.083*sin(t*5.0),pzLin*(26.0/48.0));
    var aerated: vec4f = mineral(foamUV+vec2f(0.037*laceB,0.037*laceA));
    var spume: vec4f = mineral(foamUV*2.0+vec2f(laceB*0.091));
    var lace: f32 = sat((spume.y-0.45)*2.1+0.52*(1.0-aerated.z)+aerated.x*0.721+0.23*spume.w);
    // Broken aerated lip on the leading face of a crest.
    var lip: f32 = smoothstep(0.014,0.237,-n.x)*smoothstep(0.029,0.161,hC+0.34);
    var comb: f32 = smoothstep(0.32,0.82,0.81*lace+0.31*laceA);
    var shoreBreak: f32 = (1.0 - smoothstep(0.01, 0.081, wDepth)) * (0.56 + 0.44 * cavities);
    var rollerFoam: f32 = smoothstep(0.46, 0.84, crestH + (laceB - 0.5) * 0.36) * (0.45 + 0.60 * fAmt) * (0.38 + 0.62 * cavities);
    var webStreaks: f32 = smoothstep(0.62, 0.86, laceA * 0.45 + laceB * 0.55) * 0.42 * (0.45 + 0.65 * fAmt) * cavities;
    var foamMask: f32 = sat(max(shoreBreak * 0.92, max(rollerFoam, webStreaks)));

    var foamCol: vec3f = mix(vec3f(0.48, 0.56, 0.60), vec3f(0.88, 0.86, 0.82) + vec3f(0.14, 0.09, 0.04) * glowAmt, sat(crestH * 0.55 + 0.45));
    var strike: f32 = smoothstep(0.364,0.737,crestH+0.29*(lace-0.61)+0.19*(laceA-0.51));
    var white: f32 = sat(0.91*foamMask+0.411*strike+(0.52+0.46*fAmt)*lip*comb+0.31*(1.0-smoothstep(0.0,0.019,wDepth)));
    white = sat(white*(0.301+0.921*lace+0.19*(1.0-aerated.z)));
    white *= 0.87+0.29*spume.y;
    var depth: f32 = length(p);
    var farFilter: f32 = smoothstep(5.0,19.0,depth);
    white = mix(white,sat(foamMask*0.81+0.59*lip*comb),0.69*farFilter);
    col = mix(col,waterBody+vec3f(0.099,0.119,0.139),0.61*farFilter);
    var waterPoint: vec3f = p+vec3f(0.0,0.14,zScroll);
    var vis: f32 = opening(waterPoint,normalize(reflDir+vec3f(0.0,0.26,0.0)));
    var wetStone: f32 = smoothstep(0.0,0.73,clearance(waterPoint+vec3f(0.37,0.0,0.29)));
    col *= mix(vec3f(0.419,0.52,0.59),vec3f(1.0),vis);
    col = mix(col*(0.84+0.297*aerated.y),foamCol*(0.73+0.27*spume.a),white*(0.49+0.42*fAmt));
    col *= 0.57+0.43*wetStone;
    return col;
}


fn draw(uv: vec2f) -> vec4f {
    var xy: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var scroll: f32 = course();
    var turnA: f32 = 6.28318530718*fract(uniforms.travel);
    var dx: f32 = coveCenterX(scroll)+1.37*(uniforms.drift-0.5)-0.33;
    var eye: vec3f = vec3f(dx,1.29+0.044*cos(2.0*t),0.0);
    var yaw: f32 = 0.307-0.052*cos(turnA)+0.241*sin(turnA);
    var fwd: vec3f = normalize(vec3f(yaw,-0.067+0.041*cos(2.0*turnA),1.0));
    var right: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),fwd));
    var ray: vec3f = normalize(fwd*0.896+right*xy.x+cross(fwd,right)*xy.y);
    var sun: vec3f = normalize(vec3f(0.639,0.022,1.0));
    var sky: vec3f = evalCoveSky(ray,sun);
    if (ray.y<0.27 && ray.y> -0.026) { sky = offshore(ray,sky,t); }
    var streak: f32 = mineral(vec2f(ray.x*3.19+0.03*sin(t),ray.y*77.0+0.084*cos(t))).x;
    var sheen: f32 = bell((ray.x-0.532)*6.2)*(0.313+0.961*streak);
    var seaway: vec3f = vec3f(0.111,0.153,0.206)*(0.57+0.92*streak)+sheen*vec3f(0.31,0.197,0.099);
    var back: vec3f = mix(seaway,sky,smoothstep(-0.025,-0.021,ray.y));
    var col: vec3f = back;
    var shore: f32 = 92.0;
    if (ray.y< -0.022) {
        var a: f32 = max(0.81,(eye.y-0.168)/(-ray.y));
        var b: f32 = min(92.0,(eye.y+0.621)/(-ray.y));
        for (var i: i32 = 0; i<10; i++) {
            var mid: f32 = 0.5*(a+b);
            var testP: vec3f = eye+ray*mid;
            if (testP.y>beachSample(testP.xz,scroll)) { a = mid; } else { b = mid; }
        }
        if (eye.y+b*ray.y<=beachSample(eye.xz+ray.xz*b,scroll)) { shore = b; }
    }
    var hit: vec4f = traceRift(eye,ray,min(shore,36.0),scroll);
    var ocean: f32 = min(93.0,min(hit.w,shore)+0.001);
    if (ray.y< -0.026) { ocean = traceSurf(eye,ray,ocean,scroll,t); }
    var depth: f32 = min(ocean,min(hit.w,shore));
    var p: vec3f = eye+ray*depth;
    if (depth<91.0) {
        if (hit.w<=depth) {
            col = basaltLight(p+vec3f(0.0,0.0,scroll),hit.xyz,ray,sun,depth);
        } else if (ocean<=depth) {
            col = shadeSurf(p,ray,scroll,t,sun);
        } else {
            col = shadeSand(p,normalize(vec3f(0.065,1.0,0.0)),ray,scroll,t,sun);
        }
        var lowMist: f32 = exp(-max(p.y,0.0)*0.43);
        var fog: f32 = 1.0-exp(-max(0.0,depth-3.51)*(0.003+0.012*uniforms.mist)*(0.46+0.54*lowMist));
        var haze: vec3f = vec3f(0.136,0.205,0.286)+vec3f(0.311,0.138,0.053)*pow(sat(dot(sun,ray)),18.0);
        col = mix(col,haze,fog);
        var edge: f32 = smoothstep(16.0,41.0,depth);
        if (hit.w<=depth) { edge = smoothstep(27.0,36.0,depth); }
        col = mix(col,back,edge);
    }
    // Wind-blown spray in a shallow layer above the water. Each step
    // accounts for the length of the visible ray inside the cove.
    if (ray.y<0.15 && eye.x+max(0.0,ray.x)*min(19.0,depth)>0.51) {
        var path: f32 = min(19.0,depth);
        var tau: f32 = 0.0;
        for (var i: i32 = 0; i<6; i++) {
            var q: vec3f = eye+vec3f(0.0,0.0,scroll)+ray*((f32(i)+0.53)*path/6.0);
            var wave: f32 = mineral(vec2f(0.13*q.x+0.075*sin(t*2.0),q.z*0.125+0.07*cos(t))).x;
            var spray: f32 = smoothstep(0.38,0.81,wave)*smoothstep(0.51,2.87,q.x);
            tau += spray*bell((q.y-0.04)/(0.41+0.39*wave));
        }
        var halo: vec3f = vec3f(0.221,0.302,0.41)+vec3f(0.691,0.392,0.146)*pow(sat(dot(ray,sun)),22.0);
        col = mix(col,halo,1.0-exp(-uniforms.mist*0.011*path*tau));
    }
    return vec4f(max(col,vec3f(0.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
