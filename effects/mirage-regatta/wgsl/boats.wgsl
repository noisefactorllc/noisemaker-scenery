// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    spray: f32,
    daylight: f32,
    caustics: f32,
    breakers: f32,
    cloudsHigh: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var depthTex: texture_2d<f32>;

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

fn tau() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }

fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(1.917*(uniforms.travel-0.5),0.711+0.517*uniforms.altitude+0.117*sin(4.0*t),1.717*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.61,1.4,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.11);
    p = turn(p,0.021*sin(3.0*t)+0.015*sin(t));
    var yz: vec2f = turn(vec2f(p.y,0.917-0.341*tall),0.009+0.013*sin(t)+0.009*sin(5.0*t)-0.142*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.111*(uniforms.travel-0.5)+0.039*sin(t)-0.251*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn polarity(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }

fn reciprocal(ray: vec3f) -> vec3f {
    var direction: vec3f = 2.0*step(vec3f(0.0),ray)-vec3f(1.0);
    return direction/max(abs(ray),vec3f(0.0000001));
}

fn vessel(i: i32, t: f32) -> vec4f {
    var f: f32 = f32(i);
    var a: f32 = hashCell(vec2f(3.0,f));
    var b: f32 = hashCell(vec2f(7.0,f));
    var z: f32 = 39.7+10.71*(f-2.0)+16.0*a;
    var x: f32 = z*(0.537+0.081*(f-2.0))+5.1*sin(t*2.0+f);
    var yaw: f32 = 0.33+0.151*b;
    if (i == 0) {
        x = 1.691+0.337*sin(t)+0.314*sin(2.0*t);
        z = 8.031+0.311*sin(2.0*t)+0.261*cos(t);
        yaw = -0.233+0.053*sin(t+0.21);
    }
    if (i == 1) {
        x = -12.117+0.531*sin(t+0.39);
        z = 19.73+1.87*sin(t*2.0+1.7);
        yaw = -0.171+0.231*cos(t);
    }
    return vec4f(x,0.039*sin(4.0*t+f)+0.021*cos(7.0*t+3.0*f),z,yaw);
}
fn boatRay(p: vec3f, boat: vec4f, a: f32) -> vec3f {
    var q: vec2f = turn(p.xz,-boat.w);
    return vec3f(turn(vec2f(q.x,p.y),a),q.y);
}

// The luff and leech meet at a swept tip. The concave foot tightens in a gust.
fn edges(v: f32) -> vec2f {
    var curl: f32 = sq(sq(v));
    return vec2f(-2.717+4.717*v+0.973*curl,1.179+0.181*v+0.297*v*v+1.316*curl);
}
fn tension(u: f32, v: f32) -> f32 {
    return 0.443+0.874*(1.0-v)*u*(1.0-u);
}
fn panel(u: f32, v: f32, t: f32) -> f32 {
    var s: f32 = sin(3.14159265*u)*(1.0-v);
    return -s*(0.351+0.217*uniforms.wind+0.057*sin(t*4.0+v*7.419))-0.19*v;
}
fn cloth(o: vec3f, d: vec3f, h: vec4f, i: i32, t: f32, mirror: bool) -> vec4f {
    if (d.z < 0.051) { return h; }
    var dist: f32 = -o.z / d.z;
    var p: vec2f = o.xy + d.xy * dist;
    if (p.y < -0.187 || p.y > 5.13 || abs(p.x) > 3.74 || dist > h.a + 1.84 || dist < 0.0) { return h; }
    var v: f32 = sat((p.y - 0.51) * 0.26041667);
    var u: f32 = 0.5;
    for (var k: i32 = 0; k < 5; k++) {
        var ab: vec2f = edges(v);
        u = sat((p.x - ab.x) / max(0.001, ab.y - ab.x));
        dist = (panel(u, v, t) - o.z) / d.z;
        p = o.xy + d.xy * dist;
        v = sat((p.y - tension(u, v)) * 0.26041667);
    }
    var edge: vec2f = edges(v);
    var y: f32 = p.y - tension(u, v) - 3.84 * v;
    var margin: f32 = min(p.x - edge.x, edge.y - p.x);
    var trim: f32 = min(margin, 3.84 * v);
    if (y > 0.012 || y < -0.012 || margin < -0.013 || dist < 0.01 || dist >= h.a) { return h; }

    var a: f32 = v + 0.028 * sin(v * 6.283185 + 0.78 * u);
    var band: f32 = abs(a - 0.275);

    // Rich sunlit vermilion-tangerine hero sail, warm saffron-gold left canoe sail
    var base: vec3f = vec3f(4.31, 0.211, 0.007);
    if (i == 1) { base = vec3f(3.18, 1.32, 0.065); }
    if (i > 1) {
        base = mix(vec3f(2.25, 0.14, 0.025), vec3f(2.85, 1.18, 0.12), hashCell(vec2f(f32(i), 9.0)));
    }
    var creamStripe: vec3f = vec3f(3.893, 3.011, 1.947);
    if ((u > 0.885 || abs(v - 0.845) < 0.032 || v > 0.942) && i != 1) {
        base = creamStripe;
    }

    if (mirror) {
        var folded: f32 = 0.77+0.17*sin(28.11*u+v*5.31)+0.11*cos(v*21.11);
        var tapa: f32 = 1.0-smoothstep(0.081,0.113,band);
        base = mix(base,vec3f(0.827,0.293,0.074),tapa*(1.0-smoothstep(0.83,0.93,u)));
        return vec4f(base*folded,dist);
    }
    var seam: f32 = abs(fract(12.0 * u) - 0.5);
    var batten: f32 = abs(fract(6.0 * v + 0.5) - 0.5);
    var weave: f32 = noise2(vec2f(480.0 * u, 340.0 * v));
    // Diagonal billow creases radiating from clew and tack
    var crease: f32 = 0.5 + 0.5 * sin(24.0 * (u * 0.65 - v * 0.85) + 2.4 * noise2(vec2f(u * 11.0, v * 9.0)));
    var fold: f32 = noise2(vec2f(u * 42.0 + v * 1.1, 6.2 * v));

    var translucency: f32 = 0.62 + 0.42 * sin(u * 3.14159) + 0.24 * fold + 0.16 * crease;
    translucency *= 0.84 + 0.24 * smoothstep(0.0, 0.43, seam);
    translucency *= 0.64 + 0.36 * (1.0 - smoothstep(0.435, 0.496, seam));

    var hem: f32 = bell((u-0.881)*137.0)+bell((v-0.812)*187.0);
    var seamLight: f32 = bell((seam-0.421)*53.1)+0.717*bell((seam-0.451)*87.3);
    var foldDark: f32 = cos(4.0*t+v*11.7+u*5.311);
    translucency *= 0.791+0.179*foldDark+0.313*seamLight+0.213*sin(u*75.39+0.619*fold);
    var paint: vec3f = base*(1.0-0.671*hem);
    if (band < 0.112 && u < 0.885) {
        // Intricate Polynesian bark-cloth (tapa) rosette & chevron geometric motif
        var tile: vec2f = vec2f(6.331*u-1.917*(a-0.275),(a-0.275)*6.13);
        if (band > 0.082) { tile *= 2.0; }
        var q: vec2f = abs(fract(tile + vec2f(0.0, 0.5)) - vec2f(0.5));
        var diamond: f32 = abs(q.x + q.y - 0.50);
        var rosette: f32 = abs(length(vec2f(min(q.x, q.y) * 2.55, max(q.x, q.y) - 0.24)) - 0.152);
        var chevron: f32 = abs(abs(q.x - q.y) - 0.163);
        var theta: f32 = atan2(q.y,q.x+0.000001);
        var ray: f32 = 0.5+0.5*cos(8.0*theta);
        var flower: f32 = abs(length(q)-0.081-0.291*ray);
        if (band<0.082) { chevron = min(flower,abs(q.x-q.y)*1.379); }
        var leaf: f32 = abs(q.x*q.x+q.y*q.y-0.071);
        var motif: f32 = 1.0 - smoothstep(0.011, 0.041, min(diamond, min(rosette, chevron)));
        motif = max(motif,(1.0-smoothstep(0.013,0.027,leaf))*sat(1.7-12.0*abs(q.x-q.y)));
        if (band > 0.103 || abs(band - 0.082) < 0.0065) { motif = 1.0; }
        var darkBark: vec3f = vec3f(0.183, 0.047, 0.011);
        var warmTapa: vec3f = vec3f(2.45, 1.56, 0.64);
        paint = mix(darkBark, warmTapa, motif);
    }

    var shirr: f32 = noise2(vec2f(215.0 * u, 6.5 * v + fold * 0.55));
    paint *= translucency * (0.72 + 0.38 * shirr + 0.14 * weave);
    // Warm sunlit subsurface orange glow near billowing center-lower belly
    paint += vec3f(1.18, 0.351, 0.041) * sq(1.0 - u) * sat(1.65 - 1.85 * v) * uniforms.daylight;
    paint *= 1.0 - 0.38 * bell(20.0 * (batten - 0.012));

    if (batten < 0.022 || trim < 0.026) {
        var m: f32 = min(trim * 32.0, batten * 34.0);
        paint = vec3f(0.24, 0.078, 0.022) * (0.45 + 0.65 * weave) + vec3f(1.15, 0.74, 0.36) * bell(4.2 * (m - 0.31));
        if (seam > 0.38) { paint = mix(paint, creamStripe, 0.52); }
    }
    return vec4f(paint, dist);
}

fn timber(p: vec3f, n: vec3f, ray: vec3f) -> vec3f {
    var seam: f32 = p.y+0.11*p.z-0.017*p.x*p.x;
    var grain: f32 = noise2(vec2f(3.71*p.x,331.73*seam));
    var rib: f32 = noise2(vec2f(11.31*p.x,97.11*seam+0.61*grain));
    var v: vec3f = normalize(n+vec3f(0.037*(grain-0.5),0.071*(rib-0.5),0.01));
    var r: vec3f = reflect(ray,v);
    var sky: f32 = smoothstep(-0.19,0.71,r.y);
    var fres: f32 = 0.037+0.791*pow(sat(1.0+dot(v,ray)),4.0);
    var sun: f32 = pow(sat(dot(r,normalize(vec3f(0.791,0.511,0.317)))),83.31);
    var top: f32 = sat(dot(v,vec3f(0.71,0.63,-0.286)));
    var varnish: vec3f = vec3f(0.071,0.023,0.009)*(0.17+0.63*sq(grain)+0.591*sq(rib));
    var glint: vec3f = mix(vec3f(0.019,0.147,0.173),vec3f(0.617,1.071,1.511),sky);
    return varnish*(0.137+top)+glint*(fres+0.027*grain)+vec3f(8.71,6.11,3.171)*sun;
}
fn hull(eye: vec3f, d: vec3f, h: vec4f, i: i32) -> vec4f {
    var o: vec3f = eye;
    var scale: vec3f = vec3f(3.891,0.327,0.461);
    if (i == 1) {
        o += vec3f(1.319,0.071,2.107);
        scale = vec3f(1.89,0.211,0.181);
    }
    var inv: vec3f = reciprocal(d);
    var ta: vec3f = (-scale*vec3f(1.0,2.46,1.0)-o)*inv;
    var tb: vec3f = (scale*vec3f(1.0,2.46,1.0)-o)*inv;
    var front: vec3f = min(ta,tb);
    var back: vec3f = max(ta,tb);
    var z: f32 = max(0.001,max(front.x,max(front.y,front.z)));
    var end: f32 = min(h.a,min(back.x,min(back.y,back.z)));
    for (var k: i32 = 0; k < 18; k++) {
        if (z > end) { break; }
        var p: vec3f = o+z*d;
        var f: f32 = clamp(p.x/scale.x,-1.0,1.0);
        var up: f32 = 0.377*f*f+0.967*sq(f*f);
        var y: f32 = p.y/scale.y-up;
        var taper: f32 = 1.0-0.903*sq(f);
        var q: vec2f = vec2f(y,p.z/scale.z/taper);
        var r: f32 = length(q);
        var tip: f32 = 1.0-smoothstep(0.803,1.0,abs(f));
        var gap: f32 = max(r-1.0,max(y-0.85,0.81-y-1.93*tip));
        if (gap < 0.012) {
            var du: f32 = (0.754+3.868*f*f)*f;
            var dx: f32 = (-q.x*du+1.806*f*sq(q.y)/taper)/scale.x;
            var n: vec3f = normalize(vec3f(dx,q.x/scale.y,q.y/(taper*scale.z)));
            if (y > 0.831) { n = normalize(vec3f(-0.29*f,1.0,0.0)); }
            var c: vec3f = timber(p,n,d);
            var rail: f32 = bell((y-0.661)*17.3)+0.591*bell((y-0.79)*43.71);
            var carve: f32 = bell((y-0.417-0.031*cos(51.17*p.x))*41.71);
            var gild: f32 = 0.37+0.611*noise2(vec2f(p.x*10.73,y*47.9));
            c += vec3f(0.791,0.281,0.053)*gild*(rail+0.31*carve);
            c += vec3f(1.131,0.391,0.071)*smoothstep(0.71,0.85,y)*(0.11+1.39*sat(n.y));
            if (y > 0.819) { c = mix(c,vec3f(0.051,0.023,0.011),1.0-smoothstep(0.267,0.419,abs(q.y))); }
            return vec4f(c,z);
        }
        z += max(0.003,0.631*gap*min(scale.y,taper*scale.z));
    }
    return h;
}

fn spar(o: vec3f, d: vec3f, h: vec4f, a: vec3f, b: vec3f, r: f32) -> vec4f {
    var axis: vec3f = b-a;
    var p: vec3f = a-o;
    var proj: vec3f = axis-d*dot(d,axis);
    var u: f32 = sat(-dot(p,proj)/max(dot(proj,proj),0.00001));
    var v: vec3f = p+axis*u;
    var z: f32 = dot(v,d);
    var delta: vec3f = z*d-v;
    var gap: f32 = r*r-dot(delta,delta);
    if (gap < 0.0 || z > h.a+r) { return h; }
    var dist: f32 = z-sqrt(gap);
    if (dist >= h.a || dist <= 0.0) { return h; }
    var n: vec3f = normalize(dist*d-v);
    var c: vec3f = timber(o+dist*d,n,d)*1.71;
    if (r<0.009) { c = mix(c,vec3f(0.891,0.511,0.231),0.51); }
    if (r>0.009 && r<0.041) { c += vec3f(0.317,0.091,0.029)*(0.57+sat(n.y)); }
    if (r>0.041 && (u < 0.14 || u > 0.86)) { c = vec3f(0.96,0.569,0.183)*(0.317+0.341*sin(u*199.7)+0.616*sat(n.y)); }
    if (r>0.049) {
        var pt: vec3f = o+dist*d;
        var light: f32 = sat(dot(n,vec3f(0.611,0.717,-0.481)));
        var grain: f32 = noise2(vec2f(131.1*(pt.x+pt.y),pt.z*7.33));
        var rim: f32 = pow(sat(dot(reflect(d,n),normalize(vec3f(0.571,0.677,0.217)))),29.0);
        var tie: f32 = min(abs(pt.z+2.071),abs(pt.z+0.351));
        var color: vec3f = vec3f(0.793,0.231,0.041)*(0.271+1.171*grain)*(0.211+1.271*light);
        if (tie<0.167) {
            var turnA: f32 = atan2(n.y,n.x+0.00001);
            var wrap: f32 = 0.5+0.5*cos(pt.z*241.0+turnA);
            color = vec3f(1.711,1.061,0.381)*(0.37+light)*(0.17+1.171*wrap);
            rim *= 0.271;
        }
        c = color+vec3f(4.911,3.391,1.97)*rim;
    }
    return vec4f(c,dist);
}

// Intersect only the nearby segments of each curved yard. These use
// the same edge and tension functions as the sail, including its billow.
fn yard(o: vec3f, d: vec3f, prior: vec4f, t: f32) -> vec4f {
    var hit: vec4f = prior;
    if (d.z<0.051) { return hit; }
    var slope: f32 = d.y/d.z;
    var y: f32 = o.y-o.z*slope;
    var v: f32 = (y-0.443)/max(0.117,3.84+0.19*slope);
    if (v>1.031 || v< -0.147) { return hit; }
    var row: f32 = floor(clamp(v,0.0,0.999)*18.0);
    for (var j: i32 = 0; j<3; j++) {
        var a: f32 = clamp((row+f32(j)-1.0)/18.0,0.0,1.0);
        var b: f32 = min(a+1.0/18.0,1.0);
        if (a>=b) { continue; }
        var left: vec2f = edges(a);
        var right: vec2f = edges(b);
        var da: f32 = -0.19*a-0.003;
        var db: f32 = -0.19*b-0.003;
        hit = spar(o,d,hit,vec3f(left.x,0.443+3.84*a,da),vec3f(right.x,0.443+3.84*b,db),0.019-0.013*a);
        hit = spar(o,d,hit,vec3f(left.y,0.443+3.84*a,da),vec3f(right.y,0.443+3.84*b,db),0.027-0.017*a);
    }
    if (y>0.291-abs(slope) && y<0.711+abs(slope)) {
        var pt: vec3f = vec3f(-2.717,0.443,0.0);
        for (var j: i32 = 1; j<=11; j++) {
            var u: f32 = f32(j)/11.0;
            var b: vec3f = vec3f(-2.717+3.896*u,tension(u,0.0),panel(u,0.0,t));
            hit = spar(o,d,hit,pt,b,0.031);
            pt = b;
        }
    }
    return hit;
}
fn regatta(eye: vec3f, ray: vec3f, scene: vec4f, t: f32, count: i32) -> vec4f {
    var hit: vec4f = scene;
    for (var i: i32 = 0; i < 9; i++) {
        if (i >= count) { break; }
        if (i>=2 && (ray.y>0.117 || ray.x<0.239)) { break; }
        var boat: vec4f = vessel(i,t);
        var w: vec3f = boat.xyz-eye;
        var mid: f32 = dot(w,ray);
        var delta: vec3f = w-mid*ray;
        if (mid > hit.a+5.81 || dot(delta,delta) > 32.1) { continue; }
        var rock: f32 = 0.026*sin(t*4.0+f32(i)*2.311)+0.019*sin(2.0*t);
        var o: vec3f = boatRay(-w,boat,rock);
        var d: vec3f = boatRay(ray,boat,rock);
        var obj: vec4f = vec4f(vec3f(0.0),hit.a);
        obj = cloth(o,d,obj,i,t,count<9);
        obj = hull(o,d,obj,0);
        if (i < 2) {
            obj = hull(o,d,obj,1);
            var refT: f32 = -o.z/max(0.011,d.z);
            if (abs(o.y+refT*d.y)<0.711+2.317*abs(d.y)/max(0.11,d.z)) {
                for (var k: i32 = 0; k < 2; k++) {
                    var x: f32 = f32(k)*2.031-1.83;
                    var a: vec3f = vec3f(x,0.179,0.127);
                    for (var j: i32 = 1; j<=9; j++) {
                        var u: f32 = f32(j)/9.0;
                        var arch: f32 = sin(3.14159265*u);
                        var b: vec3f = vec3f(x-0.891*u+0.117*arch,0.179+0.253*arch-0.093*sq(sq(u)),0.127-2.235*u);
                        var radius: f32 = 0.057+0.021*smoothstep(0.83,0.96,u)+0.017*bell((u-0.217)*11.3);
                        obj = spar(o,d,obj,a,b,radius);
                        a = b;
                    }
                }
            }
            obj = yard(o,d,obj,t);
            obj = spar(o,d,obj,vec3f(1.177,0.14,0.0),vec3f(1.179,0.471,0.0),0.043);
            obj = spar(o,d,obj,vec3f(-2.717,0.19,0.0),vec3f(-2.717,0.461,0.0),0.034);
            obj = spar(o,d,obj,vec3f(2.119,0.229,0.021),vec3f(edges(0.571).y,2.635,-0.109),0.0073);
            obj = spar(o,d,obj,vec3f(-3.591,0.579,0.0),vec3f(2.973,4.283,-0.19),0.0061);
        }
        if (obj.a < hit.a) {
            hit = vec4f(mix(obj.rgb,vec3f(0.247,0.627,1.06),1.0-exp(-max(0.0,obj.a-11.1)*0.0064)),obj.a);
        }
    }
    return hit;
}

fn seaDepth(uv: vec2f) -> f32 {
    var cell: vec2i = vec2i(uv*vec2f(textureDimensions(depthTex,0)));
    return textureLoad(depthTex,cell,0).x;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var z: f32 = seaDepth(uv);
    var prior: vec4f = vec4f(0.0,0.0,0.0,z);
    if (z<3.011 || ray.x< -0.881) { return vec4f(0.0); }
    var h: vec4f = regatta(eye,ray,prior,tau(),9);
    if (h.a>=z) { return vec4f(0.0); }
    return h;
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
