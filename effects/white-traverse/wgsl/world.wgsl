// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    arc: f32,
    drift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var solarTex: texture_2d<f32>;
@group(0) @binding(3) var landTex: texture_2d<f32>;
@group(0) @binding(4) var massifTex: texture_2d<f32>;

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
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(1.91*(uniforms.travel-0.5),1.41+0.46*uniforms.altitude-0.33*uniforms.approach,4.2*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.032*cos(2.0*phase));
    var yz: vec2f = turn(vec2f(film.y,0.83),-(0.19-0.15*uniforms.approach));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.14*(0.5-uniforms.travel)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// Clip a ray against opposite faces of one bevelled crystal. Keep
// both distances to estimate the optical path through the plate.
fn faces(span: vec2f, p: f32, v: f32, h: f32) -> vec2f {
    var a: f32 = (-h-p)*v;
    var b: f32 = (h-p)*v;
    return vec2f(max(span.x,min(a,b)),min(span.y,max(a,b)));
}
fn inverseRay(d: vec3f) -> vec3f {
    var side: vec3f = step(vec3f(0.0),d)*2.0-vec3f(1.0);
    return side/max(abs(d),vec3f(0.000001));
}
fn facetSpan(p: vec3f, d: vec3f) -> vec2f {
    var inv: vec3f = inverseRay(d);
    var a: vec3f = (-vec3f(1.0)-p)*inv;
    var b: vec3f = (vec3f(1.0)-p)*inv;
    var nearV: vec3f = min(a,b);
    var farV: vec3f = max(a,b);
    var span: vec2f = vec2f(max(nearV.x,max(nearV.y,nearV.z)),min(farV.x,min(farV.y,farV.z)));
    if (span.x>=span.y) { return span; }
    var slant: vec3f = inverseRay(vec3f(d.x+0.53*d.z,d.x-0.81*d.z,d.y-0.37*d.x+0.21*d.z));
    span = faces(span,p.x+0.53*p.z,slant.x,1.317);
    span = faces(span,p.x-0.81*p.z,slant.y,1.493);
    span = faces(span,p.y-0.37*p.x+0.21*p.z,slant.z,1.279);
    return span;
}
fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var tile: vec2i = clamp(vec2i(floor(32.0*ray.xy/max(0.051,ray.z)))+vec2i(48,40),vec2i(0),vec2i(95,79));
    for (var g: i32 = 0; g < 9; g++) {
        var bits: u32 = u32(textureLoad(solarTex,tile+vec2i(96*(g%5),80*(g/5)),0).w);
        if (ray.z<=0.051) { bits = 16777215u; }
        for (var j: i32 = 0; j < 24; j++) {
            if (bits==0u) { break; }
            var first: u32 = bits & (~bits+1u);
            var slot: i32 = i32(bitcast<u32>(f32(first)) >> 23u)-127;
            bits = bits & (bits-1u);
            var i: i32 = g*24+slot;
            if (i>=200) { break; }
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            // Analytic tapered icicle, apex at the lower end.
            var a: vec3f = o/extent;
            var b: vec3f = d/extent;
            if (i>=110) {
                var chord: vec2f = facetSpan(a,b);
                if (chord.x>0.0 && chord.x<min(best.x,chord.y)) {
                    best = vec3f(chord.x,f32(i),chord.y-chord.x);
                }
                continue;
            }
            // Shift to closest axis approach before solving the
            // cone. The two roots can be millimetres apart.
            var middle: f32 = -dot(a.xz,b.xz)/max(0.000001,dot(b.xz,b.xz));
            a += middle*b;
            var radius: f32 = 0.5+0.5*a.y;
            var aa: f32 = dot(b.xz,b.xz)-0.25*b.y*b.y;
            var ab: f32 = dot(a.xz,b.xz)-radius*0.5*b.y;
            var det: f32 = ab*ab-aa*(dot(a.xz,a.xz)-radius*radius);
            if (det < 0.0 || aa < 0.00001) { continue; }
            var nearT: f32 = (-ab-sqrt(det))/aa;
            var farT: f32 = nearT+2.0*sqrt(det)/aa;
            if (abs(a.y+nearT*b.y) > 1.0) { continue; }
            nearT += middle;
            farT += middle;
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.771,0.281,1.0)); }

fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.077+vec2f(255.5,127.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var z: vec4f = vec4f(textureLoad(solarTex,base,0).x,textureLoad(solarTex,base+vec2i(1,0),0).x,
                  textureLoad(solarTex,base+vec2i(0,1),0).x,textureLoad(solarTex,base+vec2i(1,1),0).x);
    var amount: vec4f = smoothstep(vec4f(-0.15),vec4f(0.36),vec4f(p.z)-z+vec4f(0.29));
    var light: f32 = mix(mix(amount.x,amount.y,f.x),mix(amount.z,amount.w,f.x),f.y);
    var border: f32 = min(min(xy.x,xy.y),min(511.0-xy.x,255.0-xy.y));
    return mix(1.0,light,smoothstep(0.0,19.0,border));
}

fn floorAt(p: vec2f) -> f32 {
    var pixel: vec2f = clamp(p/0.084+vec2f(319.5,85.5),vec2f(0.0),vec2f(638.999,510.999));
    var i: vec2i = vec2i(floor(pixel));
    var f: vec2f = fract(pixel);
    return mix(mix(textureLoad(landTex,i,0).r,textureLoad(landTex,i+vec2i(1,0),0).r,f.x),
               mix(textureLoad(landTex,i+vec2i(0,1),0).r,textureLoad(landTex,i+vec2i(1,1),0).r,f.x),f.y);
}

fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    // The peak elevation is bounded by the sum of the field amplitudes.
    if (eye.y+min(ray.y,0.0)*min(38.0,limit)>0.661) { return 180.0; }
    var d: f32 = 0.35;
    var last: f32 = 0.0;
    for (var k: i32 = 0; k < 60; k++) {
        d = min(d,min(38.0,limit));
        var p: vec3f = eye+ray*d;
        var h: f32 = p.y-floorAt(p.xz);
        if (h < 0.0) {
            for (var i: i32 = 0; i < 7; i++) {
                var mid: f32 = (last+d)*0.5;
                var pos: vec3f = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.06+d*0.039,h*0.52);
    }
    return 180.0;
}

// A tube of ice opening to the right. The elevation of the cornice
// and the points of attachment of the pendants use the same curve.
fn ceilingRadius() -> f32 { return 3.73+0.991*uniforms.arc; }
fn endOfIce(x: f32) -> f32 {
    return 8.97-0.479*(x+2.37)+0.249*cos(x*1.31)+0.107*sin(3.09*x);
}
fn bulge(p: vec3f) -> f32 {
    var u: f32 = 0.73*p.y+0.491*p.x;
    var broad: f32 = p.z+0.317*u+0.291*sin(u*1.31+p.z*0.331);
    var roll: f32 = 0.211*cos(3.11*broad)+0.127*sin(1.27*u-1.391*p.z);
    var fold: f32 = 0.091*sin(6.17*broad-1.781*u+1.11*cos(p.z+u*2.17));
    return roll+fold;
}

// The land texture carries both the snow bed and a second chart
// unrolled along the glacier. Pendants and eye rays meet the same lip.
fn chart(p: vec3f) -> vec2f {
    return vec2f(0.749*p.y+0.619*p.x,p.z);
}
fn hollow(q: vec2f) -> vec3f {
    var pos: vec2f = clamp((q+vec2f(6.0,4.0))*32.0-vec2f(0.5),vec2f(0.0),vec2f(638.999,510.999));
    var f: vec2f = fract(pos);
    var a: vec2i = vec2i(floor(pos));
    var r: vec3f = mix(textureLoad(landTex,a,0).yzw,textureLoad(landTex,a+vec2i(1,0),0).yzw,f.x);
    var s: vec3f = mix(textureLoad(landTex,a+vec2i(0,1),0).yzw,textureLoad(landTex,a+vec2i(1),0).yzw,f.x);
    return mix(r,s,f.y);
}
fn vault(p: vec3f) -> f32 {
    var height: f32 = ceilingRadius();
    var left: f32 = max(0.0,4.61-p.x-0.049*p.z);
    var q: vec2f = vec2f(left/8.23,(p.y-0.531)/height);
    var roof: f32 = height*(1.0-length(q));
    var face: f32 = p.z-endOfIce(p.x);
    var ripple: f32 = bulge(p);
    roof += ripple;
    if (abs(roof)<0.347) { roof += hollow(chart(p)).x*(1.0-smoothstep(0.211,0.347,abs(roof))); }
    face += 0.341*ripple;
    var h: f32 = max(0.0,0.317-abs(face-roof));
    return max(face,roof)+0.789*h*h;
}
fn headroom(p: vec3f) -> f32 {
    var height: f32 = ceilingRadius();
    var q: vec2f = vec2f(max(0.0,4.61-p.x-0.049*p.z)*height/8.23,p.y-0.531);
    return height-length(q);
}

fn glazeHit(eye: vec3f, ray: vec3f, stopT: f32) -> f32 {
    // The tunnel inside the maximum fold and melt displacement is
    // convex. Beyond the slanted lip the open face bounds the field.
    var rate: f32 = ray.z+0.479*ray.x;
    var exitT: f32 = (9.491-0.479*(eye.x+2.37)-eye.z)/max(0.001,rate);
    var endT: f32 = stopT;
    if (rate>0.001) { endT = min(endT,exitT); }
    if (headroom(eye)>0.561 && headroom(eye+ray*endT)>0.561) { return stopT; }
    var d: f32 = 0.073;
    var last: f32 = 0.0;
    for (var j: i32 = 0; j < 74; j++) {
        if (d>endT) { break; }
        var p: vec3f = eye+ray*d;
        if (p.z>15.71 || (p.z>endOfIce(p.x)+0.281 && ray.x>0.0 && ray.z>0.397)) { break; }
        var gap: f32 = vault(p);
        if (gap<0.007) {
            var hi: f32 = d;
            for (var k: i32 = 0; k < 6; k++) {
                var m: f32 = 0.5*(last+hi);
                if (vault(eye+ray*m)>0.007) { last=m; } else { hi=m; }
            }
            return hi;
        }
        last = d;
        d += max(0.017,0.461*gap);
    }
    return stopT;
}

fn glaze(p: vec3f, ray: vec3f) -> vec3f {
    var e: vec3f = vec3f(0.017,0.0,0.0);
    var grad: vec3f = vec3f(vault(p+e),vault(p+e.yxz),vault(p+e.yzx))-vec3f(vault(p));
    var uv: vec2f = chart(p);
    var cup: vec3f = hollow(uv);
    var q: vec2f = uv+vec2f(0.19*bulge(p),0.217*sin(uv.x)+0.31*uv.x);
    var frost: f32 = fbm(q*3.19);
    var glitter: f32 = noise2(q*63.77);
    var n: vec3f = normalize(grad+vec3f(0.003*(frost-0.5),0.001*(glitter-0.5),0.002*(noise2(q*17.13)-0.5)));
    var bounce: vec3f = reflect(ray,n);
    var bent: vec3f = refract(ray,n,0.763);
    var lip: f32 = exp(-0.641*abs(endOfIce(p.x)-p.z));
    var edge: f32 = sq(1.0-sat(-dot(n,ray)));
    var beam: f32 = pow(sat(dot(bounce,sun())),87.0);
    var light: f32 = sat(0.61+0.41*bent.z+0.317*n.z+0.331*cup.z-0.37*frost);
    var path: f32 = max(0.051,1.94-5.41*cup.x-0.417*lip-0.67*light+0.211*cup.y);
    var transmitted: vec3f = exp(-vec3f(4.711,0.947,0.821)*path);
    var inside: vec2f = chart(p+0.59*bent);
    var inner: vec3f = hollow(inside);
    var lobe: f32 = sat(0.481+cup.z*2.171+0.317*n.z);
    var rawLight: f32 = 0.113+3.017*sq(lobe)+0.817*lip+0.37*sq(bounce.y);
    var glow: f32 = rawLight/(1.0+0.087*rawLight);
    var clear: vec3f = vec3f(0.001,0.079,0.117)+transmitted*glow*vec3f(0.071,1.217,1.117)*(0.373+0.547*frost);
    var crack: f32 = exp(-111.0*abs(fbm(inside*vec2f(0.871,3.641))-0.459));
    var scale: f32 = (0.571+0.471*sat(0.317+0.11*p.z)+0.317*inner.z);
    var sapphire: vec3f = clear*(0.491+0.431*frost+0.149*glitter)*scale;
    sapphire *= 1.0-0.491*inner.y*sq(light);
    sapphire += vec3f(0.21,0.71,0.99)*(0.113*crack+0.417*edge+0.431*cup.y)*frost;
    var rib: f32 = sin(8.71*(p.z+0.37*p.y+0.417*n.x+0.41*q.x)+1.17*frost);
    var gold: f32 = pow(sat(dot(bounce,sun())),6.0)*(0.21+1.17*sq(rib))*(0.173+0.47*sq(glitter));
    sapphire += vec3f(1.771,1.137,0.621)*(0.611*beam+0.917*gold+0.477*lip*sq(sat(n.z+0.311))*sq(frost));
    var cold: f32 = sat(0.731*bounce.y+0.311*bounce.z);
    sapphire += vec3f(0.341,0.571,0.73)*edge*(0.231+0.917*cold);
    sapphire += vec3f(0.271,0.537,0.817)*sq(inner.y)*sq(light)*glow;
    // A finer scale of hollows, seen through refracted ice. Mirror
    // the chart at its limits and break up the thin sun-facing lips.
    var sub: vec2f = chart(p+0.191*bent)*2.711+vec2f(0.213,1.71);
    var span: vec2f = vec2f(19.87,15.87);
    var coord: vec2f = abs(fract(sub/(span*2.0))*2.0-vec2f(1.0))*span-vec2f(5.931,3.931);
    var lace: vec3f = hollow(coord);
    var detail: f32 = smoothstep(0.331,0.817,glitter+0.417*inner.z+0.671*(frost-0.5));
    var underside: f32 = smoothstep(-0.17,0.317,cup.z);
    sapphire *= 1.037+1.511*lace.x+0.127*lip;
    sapphire += vec3f(0.517,0.711,0.971)*sq(lace.y)*underside*detail;
    var faults: f32 = 0.0;
    for (var i: i32 = 0; i < 5; i++) {
        var k: f32 = f32(i);
        var plane: vec3f = vec3f(0.37-0.241*k,0.631-0.137*k,1.0);
        var pt: vec3f = p+bent*(0.131+0.07*k);
        var cut: f32 = dot(plane,pt)-(k*2.197-0.391)+0.019*glitter;
        faults += exp(-sq(cut*57.3));
    }
    var glint: f32 = sat(bounce.x+0.47)*sq(edge);
    sapphire += vec3f(0.511,0.731,0.837)*faults*(0.041+glint+0.271*detail);
    sapphire += vec3f(1.37,0.937,0.571)*glint*sq(detail)*sat(1.19-0.341*p.y);
    return sapphire;
}

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn sunlight(ray: vec3f, t: f32) -> vec3f {
    var glint: f32 = length(ray-sun());
    var s: vec2f = ray.xy/max(0.091,ray.z);
    var uv: vec2f = s*vec2f(3.71,17.1);
    uv.y -= 1.89*uv.x;
    var layer: f32 = fbm(uv+0.49*vec2f(cos(t),sin(t)));
    var band: f32 = bell((s.y-0.221-0.27*(layer-0.481))*12.97);
    var c: vec3f = mix(vec3f(0.016,0.039,0.071),vec3f(0.241,0.317,0.431),sq(layer))*1.171;
    var haze: vec3f = vec3f(1.71,0.87,0.29);
    c += haze*(0.087+1.13*exp(-glint*8.31))*band;
    c += vec3f(1.31,0.931,0.581)*(0.339+layer)*(1.717*exp(-29.17*glint)+4.17*bell(139.1*glint));
    return c;
}

fn summit(p: vec2f) -> vec4f {
    var a: vec2f = vec2f(447.5+349.125*p.x/max(1.0,p.y),(p.y-21.0)/0.4764-0.5);
    var q: vec2f = clamp(a,vec2f(0.0),vec2f(894.991,318.991));
    var w: vec2f = fract(q);
    var i: vec2i = vec2i(floor(q));
    var x: vec4f = mix(textureLoad(massifTex,i,0),textureLoad(massifTex,i+vec2i(1,0),0),w.x);
    var y: vec4f = mix(textureLoad(massifTex,i+vec2i(0,1),0),textureLoad(massifTex,i+vec2i(1),0),w.x);
    return mix(x,y,w.y);
}

fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var sky: vec3f = sunlight(ray,t);
    var slope: vec2f = ray.xy/max(0.091,ray.z);
    if (slope.y>0.337) { return sky; }
    var z: f32 = 21.0;
    var last: f32 = z;
    var col: vec3f = sky;
    var gold: vec3f = vec3f(1.57,0.847,0.319);
    var blaze: f32 = exp(-5.37*length(ray-sun()));
    for (var j: i32 = 0; j < 76; j++) {
        if (z>171.0) { break; }
        var xy: vec2f = eye.xy+slope*(z-eye.z);
        var gap: f32 = xy.y-summit(vec2f(xy.x,z)).x;
        if (gap<0.0) {
            for (var k: i32 = 0; k < 7; k++) {
                var m: f32 = 0.5*(z+last);
                var pt: vec2f = eye.xy+slope*(m-eye.z);
                if (pt.y>summit(vec2f(pt.x,m)).x) { last=m; } else { z=m; }
            }
            var p: vec2f = vec2f(eye.x+slope.x*(z-eye.z),z);
            var rock: vec4f = summit(p);
            var e: vec2f = vec2f(0.451,0.0);
            var n: vec3f = normalize(vec3f(summit(p-e).x-summit(p+e).x,0.902,summit(p-e.yx).x-summit(p+e.yx).x));
            var light: f32 = sat(dot(n,sun()));
            var shade: f32 = 1.0;
            for (var i: i32 = 1; i <= 5; i++) {
                var d: f32 = 0.811*sq(f32(i));
                shade = min(shade,smoothstep(-0.271,0.331,rock.x+sun().y*d-summit(p+d*sun().xz).x));
            }
            var seam: f32 = noise2(p*4.197);
            var cold: f32 = 0.231*rock.z+0.243*rock.y+0.079*seam;
            var snow: f32 = smoothstep(0.581,0.861,n.y+cold);
            var detail: f32 = 0.391+0.611*rock.w+0.531*seam;
            var stone: vec3f = vec3f(0.031,0.059,0.087)*detail;
            var ice: vec3f = vec3f(0.291,0.351,0.471)*(0.67+0.337*detail);
            var body: vec3f = mix(stone,ice,snow)*(0.211+0.371*n.y);
            body += gold*(0.47+1.37*snow)*shade*(0.071+light)*detail;
            var haze: f32 = 1.0-exp(-z*0.0061);
            col = mix(body,vec3f(0.211,0.267,0.337),haze);
            col += gold*blaze*(0.371+1.397*haze*shade);
            break;
        }
        last = z;
        z += max(0.731+0.013*z,0.431*gap);
    }
    return col;
}

// Snow sheltered under a plate receives little light from the sky.
// Sample the vertical clearance chart on both sides of the contact.
fn shelter(p: vec3f) -> f32 {
    var center: vec2f = vec2f(155.5,23.5)+p.xz/0.063;
    if (min(center.x,center.y)<2.0 || center.x>308.0 || center.y>169.0) { return 1.0; }
    var a: vec2i = vec2i(floor(center));
    var f: vec2f = fract(center);
    var total: f32 = 0.0;
    for (var i: i32 = 0; i<4; i++) {
        var b: vec2i = a+vec2i(i%2,i/2);
        var high: vec4f = vec4f(textureLoad(solarTex,b+vec2i(-1,-1),0).z,textureLoad(solarTex,b+vec2i(1,-1),0).z,textureLoad(solarTex,b+vec2i(-1,1),0).z,textureLoad(solarTex,b+vec2i(1,1),0).z);
        var occ: vec4f = smoothstep(vec4f(0.0),vec4f(0.237),high-vec4f(p.y));
        var w: vec2f = mix(vec2f(1.0)-f,f,vec2f(f32(i%2),f32(i/2)));
        total += dot(occ,vec4f(0.25))*w.x*w.y;
    }
    return 1.0-0.857*total*smoothstep(0.0,11.0,min(min(center.x,center.y),min(309.0-center.x,170.0-center.y)));
}

fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {
    var d: vec2f = vec2f(0.061,0.0);
    var wind: vec2f = vec2f(sin(t),cos(t));
    var uv: vec2f = vec2f(p.x,p.z+0.39*p.x);
    var sand: f32 = noise2(uv*131.97);
    var groove: f32 = fbm(uv*vec2f(0.931,17.19));
    var ridge: f32 = noise2(uv*vec2f(1.17,39.17)+wind*uniforms.drift);
    var norm: vec3f = normalize(vec3f(floorAt(p.xz-d)-floorAt(p.xz+d),0.122,floorAt(p.xz-d.yx)-floorAt(p.xz+d.yx))+vec3f(0.053*(sand-0.5),0.0,0.049*(ridge-0.5)));
    var light: f32 = sat(dot(norm,sun()))*sunlit;
    var glitter: f32 = smoothstep(0.877,0.971,sand)*sq(ridge);
    var sky: vec3f = vec3f(0.411,0.477,0.617)*(0.317+0.49*groove+0.39*sand+0.219*ridge);
    return (sky*(0.719+0.471*sunlit)+vec3f(1.611,1.19,0.83)*(glitter+0.517*light*light))*shelter(p);
}

fn objectLight(p: vec3f, ray: vec3f, hit: vec3f, t: f32, sunlit: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var rel: vec3f = p-origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
    var size: vec3f = vec3f(u.w,v.w,w.w);
    var st: vec3f = q/size;
    var key: f32 = origin.w;
    var light: vec3f = vec3f(1.91,1.211,0.531);
    if (i<110) {
        // The transmitted sky bends in the long axial flutes. Disturb
        // the vertical slope gently so glints break into separate beads.
        var scale: f32 = max(0.051,0.5+0.5*st.y);
        var disk: vec2f = st.xz/scale;
        var keyline: f32 = dot(disk,vec2f(0.917,-0.471));
        var flake: f32 = noise2(vec2f(keyline*7.317,0.971*q.y+key*63.77));
        var uv: vec2f = vec2f(53.3*st.y+2.37*disk.x,12.71*keyline+41.17*key);
        var air: f32 = noise2(uv);
        var ring: f32 = noise2(vec2f(q.y*31.3+0.67*flake,2.11*keyline+key*71.1));
        var side: vec3f = u.xyz*(disk.x+0.211*(flake-0.5))+w.xyz*disk.y;
        var n: vec3f = normalize(side-v.xyz*(0.5*u.w/v.w+0.077*(ring-0.5)+0.093*(air-0.5)));
        var through: vec3f = refract(ray,n,0.761);
        var center: f32 = bell(4.71*length(ray-sun()));
        var rim: f32 = sq(1.0-sat(-dot(n,ray)));
        var lens: f32 = pow(sat(dot(through,sun())),197.0);
        var back: f32 = pow(sat(dot(reflect(ray,n),sun())),97.0);
        var glint: f32 = smoothstep(0.611,0.911,air)*sq(flake);
        var face: vec3f = sunlight(through,t)*vec3f(0.317,0.471,0.519)*exp(-5.31*hit.z);
        var ice: vec3f = mix(vec3f(0.107,0.211,0.271),vec3f(0.631,0.411,0.241),center);
        var body: vec3f = ice*exp(-2.31*hit.z)*(0.41+0.731*flake+0.63*air);
        var silver: vec3f = vec3f(0.541,0.711,0.871)+light*(0.137+1.911*center);
        var flash: f32 = (0.121+0.917*rim)*sq(air+0.113)+glint;
        var point: f32 = 1.0-smoothstep(-1.0,-0.951,st.y);
        return face+body+silver*(flash+point+0.271*lens)+light*(0.771*lens+3.11*back)*sunlit;
    }
    var a: vec3f = abs(st);
    var g: vec3f = vec3f(0.0,1.0,0.0);
    if (a.x>max(a.y,a.z)) { g=vec3f(1.0,0.0,0.0); }
    if (a.z>max(a.x,a.y)) { g=vec3f(0.0,0.0,1.0); }
    if (abs(st.x+0.53*st.z)>1.316) { g=vec3f(1.0,0.0,0.53); }
    if (abs(st.x-0.81*st.z)>1.492) { g=vec3f(1.0,0.0,-0.81); }
    if (abs(st.y-0.37*st.x+0.21*st.z)>1.278) { g=vec3f(-0.37,1.0,0.21); }
    var grad: vec3f = g/size;
    var n: vec3f = normalize(u.xyz*grad.x+v.xyz*grad.y+w.xyz*grad.z);
    if (dot(n,ray)>0.0) { n = -n; }
    var uv: vec2f = vec2f(q.x+q.y*0.571,q.z+q.y*1.27)+vec2f(key*13.11);
    var iceFog: f32 = fbm(uv*2.41);
    var grit: f32 = noise2(uv*129.31);
    var rough: vec2f = vec2f(noise2(uv*33.19),grit)-vec2f(0.5);
    n = normalize(n+(u.xyz*rough.x+w.xyz*rough.y)*0.083);
    var edge: f32 = sq(1.0-sat(-dot(n,ray)));
    var thin: f32 = exp(-2.711*hit.z);
    var mirror: vec3f = reflect(ray,n);
    var bent: vec3f = refract(ray,n,0.751);
    var cover: f32 = smoothstep(0.579,0.777,0.297*iceFog+0.531*n.y+0.017*grit);
    var glint: f32 = pow(sat(dot(mirror,sun())),71.1);
    // Refract into the plate, clip against the exit bevels and
    // attenuate the light travelling back through the crystal.
    var local: vec3f = vec3f(dot(u.xyz,bent),dot(v.xyz,bent),dot(w.xyz,bent))/size;
    var thickness: f32 = max(0.0,facetSpan(st,local).y);
    var d: f32 = 1.341*(1.0-exp(-0.93*thickness));
    var exitPoint: vec3f = st+local*thickness;
    var aExit: vec3f = abs(exitPoint);
    var gExit: vec3f = vec3f(0.0,1.0,0.0);
    if (aExit.x>max(aExit.y,aExit.z)) { gExit=vec3f(1.0,0.0,0.0); }
    if (aExit.z>max(aExit.x,aExit.y)) { gExit=vec3f(0.0,0.0,1.0); }
    if (abs(exitPoint.x+0.53*exitPoint.z)>1.316) { gExit=vec3f(1.0,0.0,0.53); }
    if (abs(exitPoint.x-0.81*exitPoint.z)>1.492) { gExit=vec3f(1.0,0.0,-0.81); }
    if (abs(exitPoint.y-0.37*exitPoint.x+0.21*exitPoint.z)>1.278) { gExit=vec3f(-0.37,1.0,0.21); }
    var eGrad: vec3f = gExit/size;
    var outN: vec3f = normalize(eGrad.x*u.xyz+eGrad.y*v.xyz+eGrad.z*w.xyz);
    if (dot(outN,bent)>0.0) { outN = -outN; }
    var outRay: vec3f = refract(bent,outN,1.331);
    var clear: f32 = dot(outRay,outRay);
    var internal: vec3f = mix(reflect(bent,outN),outRay,clear);
    var skyGlow: f32 = sat(internal.y+0.49);
    var blue: vec3f = vec3f(0.083,0.491,0.61)*(0.179+0.817*sq(skyGlow));
    var absorbed: vec3f = exp(-d*vec3f(3.971,0.731,0.691));
    var sunlightIn: vec3f = light*pow(sat(dot(internal,sun())),21.37)*sunlit;
    var transmitted: vec3f = (blue+sunlightIn+vec3f(0.191,0.117,0.079)*sq(skyGlow))*absorbed;
    var vein: f32 = 0.0;
    var frost: f32 = 0.0;
    var fault: f32 = 0.0;
    for (var j: i32 = 0; j < 3; j++) {
        var k: f32 = f32(j);
        var plane: vec3f = normalize(vec3f(0.271+key-0.61*k,0.991-1.37*key,0.411+0.13*k));
        var pt: vec3f = p+bent*(d*(0.11+0.29*k));
        var coord: vec2f = vec2f(pt.x+0.53*pt.z,pt.y-0.31*pt.x+0.17*pt.z);
        var bubbles: f32 = noise2(coord*vec2f(27.1,61.37)+vec2f(k));
        var view: f32 = dot(plane,pt-origin.xyz)+0.57*key-0.317*k+0.019*bubbles;
        fault += bell(119.71*view)*(0.19+sq(bubbles));
        var fissure: f32 = noise2(coord*vec2f(7.11,17.51)+vec2f(k,key));
        vein += bell(41.11*(fissure+0.147*bubbles-0.697))*sq(fissure);
        frost += smoothstep(0.731,0.941,bubbles)*sq(noise2(coord*83.17));
    }
    var ice: vec3f = mix(vec3f(0.013,0.109,0.187),vec3f(0.061,0.311,0.347),thin);
    ice += vec3f(0.067,0.231,0.297)*sq(iceFog)*smoothstep(-0.571,0.413,st.x);
    ice *= 0.33+0.511*iceFog+0.171*grit;
    ice += transmitted*(0.417+1.171*sq(iceFog)+0.431*vein);
    ice += vec3f(0.231,0.311,0.417)*frost*(0.131+sq(iceFog));
    var glimmer: f32 = pow(sat(dot(mirror,sun())),21.71);
    var channel: f32 = bell((iceFog+0.067*grit-0.579)*34.11);
    ice += vec3f(0.13,0.411,0.671)*channel*vein;
    ice += light*sat(0.17+mirror.x)*glimmer*(0.411+1.071*grit);
    ice *= 0.679+0.521*sat(n.y+0.179)+0.671*sat(dot(n,sun()));
    ice += vec3f(0.231,0.413,0.511)*(0.61*fault+0.191*frost+0.091*edge);
    var reflected: vec3f = mix(vec3f(0.071,0.191,0.291),sunlight(mirror,t),sat(mirror.y*2.17));
    ice += (0.091+1.317*edge)*reflected;
    var border: f32 = max(min(a.x,a.y),max(min(a.x,a.z),min(a.z,a.y)));
    var bevel: f32 = max(abs(st.x+0.53*st.z)-0.317,abs(st.x-0.81*st.z)-0.493);
    bevel = max(bevel,abs(st.y-0.37*st.x+0.21*st.z)-0.279);
    var join: f32 = min(bevel,max(a.x,max(a.y,a.z)));
    var rime: f32 = smoothstep(0.971,1.011,max(border,join)+0.017*(grit-0.5))*(0.073+1.37*sat(n.y+0.041))*(0.27+0.971*iceFog);
    var beam: f32 = sat(dot(n,sun()))*sunlit;
    var snow: vec3f = vec3f(0.297,0.397,0.541)*(0.47+0.531*grit+0.49*iceFog)+beam*light*0.771;
    var twinkle: f32 = smoothstep(0.871,0.973,grit)*(0.017+0.539*edge+0.137*sat(n.y));
    var bright: vec3f = light*(glint*1.417+0.911*rime+twinkle)*sunlit*(0.17+sq(grit));
    var foot: f32 = p.y-floorAt(p.xz);
    var footFrost: f32 = 1.0-smoothstep(0.017,0.097+0.119*iceFog,foot-0.039*(grit-0.5));
    var occlusion: f32 = smoothstep(0.0,0.197,foot);
    if (i>=140 && p.y<0.63) { occlusion *= 0.61+0.39*shelter(p); }
    var plate: vec3f = (mix(ice,snow,sat(max(cover,rime)))+bright)*(0.319+0.681*occlusion)*(0.793+0.419*sunlit);
    return mix(plate,snow*(0.31+0.111*sunlit),footFrost);
}

// A cold suspension in the cave, followed by layers of spindrift high
// in the pass. Integrate only the portion in front of the hit.
fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {
    var zFar: f32 = eye.z+depth*ray.z;
    var dir: vec2f = ray.xy/max(0.13,ray.z);
    var eddy: vec2f = vec2f(cos(t),sin(t));
    var nearAir: f32 = 1.0-exp(-min(depth,27.0)*0.0111*(0.21+uniforms.veil));
    var color: vec3f = mix(col,vec3f(0.309,0.417,0.53),nearAir*nearAir);
    if (zFar<=3.0 || dir.y>0.37) { return color; }
    var glare: f32 = length(ray-sun());
    var fan: f32 = bell((dir.x-0.69-dir.y*0.371)*4.39);
    var gold: vec3f = vec3f(1.81,1.017,0.421);
    var diffuse: vec3f = vec3f(0.517,0.591,0.697);
    var warm: f32 = exp(-4.37*glare);
    var scatter: vec3f = vec3f(0.0);
    var passThrough: f32 = 1.0;
    for (var k: i32 = 1; k < 8; k++) {
        var f: f32 = f32(k)+0.137*offset;
        var z: f32 = 3.091+1.831*f+0.743*f*f;
        if (z>=zFar) { break; }
        var p: vec3f = vec3f(eye.xy+(z-eye.z)*dir,z);
        var lift: f32 = p.y-0.043*z-0.277*sin(0.417*p.x+0.23*z);
        var under: f32 = 1.0/(1.017+0.077*z);
        var density: f32 = bell(1.83*lift*under);
        if (abs(lift*under)>2.617) { continue; }
        var uv: vec2f = vec2f(p.x*0.671,p.y*3.11-p.x*0.937)*under+vec2f(floor(f)*11.47);
        var curl: f32 = noise2(uv*1.731+eddy*uniforms.drift);
        var cloud: f32 = noise2(uv*4.131+vec2f(0.41*curl)+0.517*eddy.yx);
        var ash: f32 = smoothstep(0.157,0.917,0.671*curl+0.471*cloud);
        var light: f32 = transmission(p);
        var weight: f32 = smoothstep(3.91,17.1,z)*smoothstep(0.0,4.17,zFar-z);
        var bank: f32 = density*(0.11+ash)*0.163;
        var beam: f32 = bell(0.93*lift*under)*light*fan*0.059;
        var alpha: f32 = (0.079+1.631*uniforms.veil)*weight*(bank+beam);
        var radiance: vec3f = diffuse*(0.419+0.411*light)+gold*warm*(light+0.117)*(0.931+1.471*ash);
        scatter += passThrough*radiance*alpha;
        passThrough *= 1.0-alpha;
    }
    return color*passThrough+scatter;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec3f = trace(eye,ray,180.0);
    var landT: f32 = terrain(eye,ray,hit.x);
    var depth: f32 = min(hit.x,landT);
    depth = glazeHit(eye,ray,depth);
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (depth < min(hit.x,landT)) {
        color = glaze(p,ray);
    } else if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    var dither: f32 = hashCell(floor(uv*uniforms.resolution));
    return vec4f(mist(eye,ray,color,depth,t,dither),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
