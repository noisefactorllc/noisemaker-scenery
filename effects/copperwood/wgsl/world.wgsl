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
    spread: f32,
    twist: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;
@group(0) @binding(5) var binsTex: texture_2d<f32>;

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
    return vec3f(0.28*sin(phase)+0.69*(uniforms.travel-0.5),1.07+0.53*uniforms.altitude,1.11*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.021*sin(phase));
    var yz: vec2f = turn(vec2f(film.y,0.84),-(0.202+0.052*uniforms.spread));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.079*sin(phase)-0.011*cos(2.0*phase));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
// A split outer lip and a narrow petiole share one curved sheet.
fn lip(ang: f32, key: f32) -> f32 {
    var scallop: f32 = 0.051*sin(ang*13.0+key*6.2831853)+0.031*cos(ang*25.0);
    return 1.72+scallop-0.27*exp(-ang*ang*36.0);
}
fn bladeAt(p: vec2f, key: f32) -> bool {
    if (p.y<0.0 || p.y>1.81 || abs(p.x)>1.55) { return false; }
    if (abs(p.x)<0.027 && p.y<0.45) { return true; }
    if (key>=2.0) {
        var width: f32 = 0.35*sin(max(0.0,p.y-0.11)*1.86);
        return abs(p.x-0.13*sin(p.y*2.27))<width;
    }
    var curve: f32 = 1.71*(p.y-0.21)+0.17*sin((p.y-0.21)*4.51);
    if (abs(p.x)>curve || abs(p.x)>1.41-0.92*(p.y-0.87)*(p.y-0.87)) { return false; }
    var ang: f32 = atan2(p.x,max(p.y,0.0001));
    var r: f32 = dot(p,p);
    if (r<1.66) { return true; }
    var edge: f32 = lip(ang,key);
    return r<=edge*edge;
}
fn fan(orig: vec3f, d: vec3f, key: f32) -> f32 {
    var o: vec3f = orig+vec3f(0.0,1.0,0.0);
    var a: f32 = 0.19*d.x*d.x-0.17*d.y*d.y;
    var b: f32 = 0.38*d.x*o.x+(0.19-0.34*o.y)*d.y-d.z;
    var c: f32 = 0.19*o.x*o.x+o.y*(0.19-0.17*o.y)-o.z;
    var disc: f32 = b*b-4.0*a*c;
    if (disc<=0.0) { return 10000.0; }
    var q: f32 = -0.5*(b+mix(-1.0,1.0,step(0.0,b))*sqrt(disc));
    var t0: f32 = q/max(1e-9,abs(a))*sign(a);
    var t1: f32 = c/q;
    var best: f32 = 10000.0;
    if (abs(a)>1e-9 && abs(t0)<2.1 && bladeAt(o.xy+t0*d.xy,key)) { best=t0; }
    if (t1<best && abs(t1)<2.1 && bladeAt(o.xy+t1*d.xy,key)) { best=t1; }
    return best;
}
// Envelope of a ball whose radius varies continuously along the axis.
fn capAt(o: vec3f, d: vec3f, r: f32) -> f32 {
    var along: f32 = dot(o,d);
    var perp: vec3f = o-d*along;
    var disc: f32 = r*r-dot(perp,perp);
    if (disc<0.0) { return 1000.0; }
    return -along-sqrt(disc);
}
fn timber(o: vec3f, d: vec3f, ra: f32, rb: f32, h: f32) -> f32 {
    var k: f32 = (rb-ra)/(2.0*h);
    var r: f32 = 0.5*(ra+rb);
    var m: f32 = 1.0-k*k;
    var a: f32 = m-d.y*d.y;
    var b: f32 = m*dot(o.xz,d.xz)-(r+k*o.y)*k*d.y;
    var c: f32 = m*dot(o.xz,o.xz)-(r+k*o.y)*(r+k*o.y);
    var disc: f32 = b*b-a*c;
    if (disc>=0.0 && abs(a)>1e-8) {
        var t: f32 = (-b-sqrt(disc))/a;
        if (abs(o.y+t*d.y+k*r)<m*h) { return t; }
    }
    return min(capAt(o+vec3f(0.0,h,0.0),d,ra),capAt(o-vec3f(0.0,h,0.0),d,rb));
}
fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    var dir: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var tile: vec2i = vec2i(clamp((dir+vec2f(1.0))*vec2f(48.0,36.0),vec2f(0.0),vec2f(95.0,71.0)));
    var words: vec4f = textureLoad(binsTex,tile,0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var bits: u32 = u32(words[lane]);
        for (var j: i32 = 0; j < 15; j++) {
            if (bits==0u) { break; }
            var g: i32 = lane*15+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
            var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
            var t0g: vec3f = (lo.xyz-eye)*inv;
            var t1g: vec3f = (hi.xyz-eye)*inv;
            var entry: vec3f = min(t0g,t1g);
            var exitT: vec3f = max(t0g,t1g);
            var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
            if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
            for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
                var center: vec4f = textureLoad(poseTex,vec2i(0,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var off: vec3f = eye-center.xyz;
                var proj: f32 = -dot(off,ray);
                var rel: vec3f = off+proj*ray;
                var r0: f32 = 2.05*v.w;
                if (center.w<1.0) { r0=v.w+textureLoad(poseTex,vec2i(1,i),0).w; }
                if (dot(rel,rel)>r0*r0 || proj-r0>=best.x) { continue; }
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
                var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
                var hit: f32 = proj;
                if (center.w>=1.0) {
                    hit += u.w*fan(o/u.w,d,center.w);
                } else {
                    hit += timber(o,d,u.w,w.w,v.w);
                }
                if (hit>0.0 && hit<best.x) { best=vec3f(hit,f32(i),0.0); }
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.61,0.578,1.0)); }
fn transmission(p: vec3f) -> f32 {
    var xy: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.069+vec2f(354.5,171.5);
    if (min(xy.x,xy.y) < 0.0 || xy.x > 510.99 || xy.y > 254.99) { return 1.0; }
    var base: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var a: vec4f = textureLoad(solarTex,base,0);
    var b: vec4f = textureLoad(solarTex,base+vec2i(1,0),0);
    var c: vec4f = textureLoad(solarTex,base+vec2i(0,1),0);
    var d: vec4f = textureLoad(solarTex,base+vec2i(1,1),0);
    var z: vec4f = vec4f(a.x,b.x,c.x,d.x);
    var leaf: vec4f = vec4f(a.y,b.y,c.y,d.y);
    var amount: vec4f = smoothstep(vec4f(-0.32),vec4f(0.58),vec4f(p.z)-z+vec4f(0.29))*(vec4f(1.0)-leaf);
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
    // Bound the step by clearance and the steepest bank. Close
    // to a crest, the hit tolerance keeps grazing rays from stalling.
    var d: f32 = 0.35;
    var last: f32 = 0.0;
    var scale: f32 = 1.0/(4.23+max(0.0,-ray.y));
    for (var k: i32 = 0; k < 768; k++) {
        if (eye.y+ray.y*d>1.65) { break; }
        d = min(d,min(38.0,limit));
        var p: vec3f = eye+ray*d;
        var h: f32 = p.y-floorAt(p.xz);
        if (h < 0.0033) {
            for (var i: i32 = 0; i < 7; i++) {
                var mid: f32 = (last+d)*0.5;
                var pos: vec3f = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.0041,h*scale);
    }
    return 180.0;
}



fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var dir: vec2f = ray.xy/max(0.14,ray.z);
    var glare: f32 = length(ray-sun());
    var light: vec3f = vec3f(1.0,0.729,0.384);
    var color: vec3f = light*(0.76+3.17*exp(-4.11*glare)+8.15*exp(-27.0*glare));
    for (var k: i32 = 0; k < 3; k++) {
        var layer: f32 = f32(k);
        var z: f32 = 86.0-23.0*layer;
        var p: vec2f = (eye.xy+dir*(z-eye.z))*0.136+vec2f(17.41*layer,0.0);
        var f: f32 = fbm(p*vec2f(0.94,1.49)+vec2f(0.03*sin(t+layer),0.0));
        var split: f32 = abs(fract(p.x+0.31*f+0.17*sin(p.y*1.93+layer))-0.5);
        var trunk: f32 = 1.0-smoothstep(0.051,0.079,split-0.19*exp(-max(0.0,p.y)*2.91));
        var leaf: f32 = noise2(p*vec2f(24.0,37.0));
        var crown: f32 = smoothstep(0.43,0.67,f+0.24*leaf-0.33*exp(-abs(p.y)));
        var forest: vec3f = mix(vec3f(0.026,0.042,0.031),vec3f(0.26,0.166,0.076),leaf*crown);
        color = mix(color,forest+0.113*light*(2.0-layer),max(trunk,crown)*(0.49+0.17*layer));
    }
    return color;
}
fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {
    var d: vec2f = vec2f(0.081, 0.0);
    var norm: vec3f = normalize(vec3f(floorAt(p.xz - d) - floorAt(p.xz + d), 0.162, floorAt(p.xz - d.yx) - floorAt(p.xz + d.yx)));
    var field: f32 = fbm(p.xz * 1.35);
    var cushion: f32 = fbm(p.xz * 5.2 + vec2f(field * 1.4));
    var crisp: f32 = 1.0-smoothstep(2.97,9.73,length(p-camera()));
    var turf: vec2f = p.xz+vec2f(0.39,0.916)*p.y;
    var tuft: f32 = fbm(turf*37.0);
    var moss: f32 = mix(0.5,noise2(turf*149.0),crisp);
    var grit: f32 = fbm(turf*8.83);
    tuft = mix(0.35+0.21*grit,sat(1.67*tuft+0.71*moss+0.71*grit-1.03),crisp);
    var mossN: vec3f = normalize(norm + vec3f((tuft - 0.5) * 0.26, 0.0, (cushion - 0.5) * 0.26));

    mossN = normalize(mossN+vec3f(moss-0.5,grit-0.5,tuft-0.5)*0.82);
    var light: f32 = max(0.0, dot(mossN, sun())) * sunlit;
    var rim: f32 = pow(1.0 - sat(dot(mossN, -ray)), 3.0);
    var humus: vec3f = vec3f(0.022, 0.018, 0.012);
    var deepMoss: vec3f = vec3f(0.032, 0.082, 0.018);
    var velvetMoss: vec3f = vec3f(0.221, 0.317, 0.032);
    var mossMask: f32 = smoothstep(0.24,0.66,field*0.41+cushion*0.33+grit*0.381);
    var soil: vec3f = mix(humus, mix(deepMoss, velvetMoss, sat(cushion * 0.65 + tuft * 0.35)), mossMask);

    var fallen: f32 = smoothstep(0.76, 0.90, noise2(p.xz * 11.5 + vec2f(3.1, -2.4))) * (1.0 - mossMask * 0.45);
    soil = mix(soil, vec3f(0.42, 0.15, 0.045), fallen * 0.55);

    var amb: vec3f = mix(vec3f(0.25, 0.29, 0.163), vec3f(0.37, 0.31, 0.181), sat(mossN.y * 0.5 + 0.5));
    var col: vec3f = soil * (amb + vec3f(1.45, 1.05, 0.52) * light) + vec3f(0.24, 0.32, 0.08) * rim * sunlit * mossMask * 0.35;
    return col*smoothstep(0.03,0.63,cushion*0.59+0.41*moss)*(0.37+1.38*tuft+0.68*mix(0.47,noise2(p.xz*99.0),crisp))+vec3f(0.51,0.437,0.056)*pow(tuft,4.0)*rim;
}

// Twisted oxidized verdigris-and-copper spiral trunks & pleated hammered-copper fan-shaped ginkgo leaves.
fn objectLight(p: vec3f, ray: vec3f, hit: vec3f, t: f32, sunlit: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex, vec2i(0, i), 0);
    var u: vec4f = textureLoad(poseTex, vec2i(1, i), 0);
    var v: vec4f = textureLoad(poseTex, vec2i(2, i), 0);
    var w: vec4f = textureLoad(poseTex, vec2i(3, i), 0);
    var rel: vec3f = p - origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    var size: vec3f = vec3f(u.w, v.w, w.w);
    var st: vec3f = q / size;
    var key: f32 = origin.w;

    var k: f32 = (w.w-u.w)/(2.0*v.w);
    var foot: f32 = clamp((q.y+k*0.5*(u.w+w.w))/(1.0-k*k),-v.w,v.w);
    var normal: vec3f = normalize(q.x*u.xyz+(q.y-foot)*v.xyz+q.z*w.xyz);
    var rim: f32 = sq(1.0 - abs(dot(ray, normal)));

    if (key >= 1.0) {
        var fanP: vec2f = vec2f(st.x, st.y + 1.0);
        var fanAng: f32 = atan2(fanP.x, max(0.08, fanP.y));
        var fanR: f32 = length(fanP);
        normal = normalize(w.xyz-0.38*st.x*u.xyz+(0.34*fanP.y-0.19)*v.xyz);
        rim = sq(1.0-abs(dot(ray,normal)));
        var hammer: f32 = fbm(st.xy * 8.5 + vec2f(key * 3.1));
        var pleat: f32 = sin(fanAng * 36.0 + 0.35 * sin(fanR * 9.0));
        var fineVein: f32 = 0.5 + 0.5 * sin(fanAng * 127.0 + 2.9 * hammer + 0.51*sin(fanR*13.0));
        var groove: f32 = 0.5 + 0.5 * pleat;
        var rib: vec3f = u.xyz*cos(fanAng)-v.xyz*sin(fanAng);
        var leafN: vec3f = normalize(normal+rib*(cos(fanAng*36.0+0.61*sin(fanR*4.7))*0.37+(hammer-0.5)*0.36+(fineVein-0.5)*0.26));
        if (dot(ray,leafN)>0.0) { leafN=-leafN; }

        var refl: vec3f = reflect(ray, leafN);
        var ndl: f32 = sat(dot(leafN, sun()));
        var backTrans: f32 = pow(sat(dot(ray, sun())), 4.0) * (0.45 + 0.55 * sat(fanR * 0.55));
        var spec: f32 = pow(sat(dot(refl, sun())), 22.0) * (0.62 + 0.58 * fineVein);
        var broadSpec: f32 = pow(sat(dot(refl, sun())), 5.0);

        var deepCopper: vec3f = vec3f(0.24, 0.068, 0.022);
        var burnishedCopper: vec3f = vec3f(1.51, 0.37, 0.095);
        var roseGoldEdge: vec3f = vec3f(1.75, 0.88, 0.42);
        var leafCol: vec3f = mix(deepCopper, burnishedCopper, sat(0.03 + 0.21 * groove + 0.27 * fineVein + 1.19*(hammer-0.5)));
        var margin: f32 = 1.0-smoothstep(0.006,0.043,lip(fanAng,key)-fanR);
        leafCol = mix(leafCol, roseGoldEdge, sat(margin * 0.42 + backTrans * 0.26));

        var amb: vec3f = vec3f(0.18, 0.16, 0.12) * (0.55 + 0.45 * leafN.y);
        var col: vec3f = leafCol * (amb + vec3f(1.35, 0.92, 0.48) * (0.13 + 0.78 * ndl) * (0.45 + 0.65 * sunlit));
        col += vec3f(2.85, 1.48, 0.68) * (spec * 0.95 + broadSpec * 0.24) * (0.35 + 0.85 * sunlit);
        col += vec3f(0.42, 0.18, 0.05) * rim * (0.45 + 0.55 * sunlit);
        var glint: f32 = pow(sat(dot(reflect(ray,leafN),normalize(vec3f(0.617,0.74,-0.29)))),34.0);
        var reflection: f32 = pow(sat(reflect(ray,leafN).y),4.0);
        col += vec3f(1.0,0.52,0.243)*(glint*4.7+reflection*0.26+margin*0.81+0.068*pow(fineVein,7.0))*(.29+.71*sunlit);
        if (key>=2.0) {
            return mix(vec3f(0.018,0.025,0.003),vec3f(0.617,0.717,0.031),sat(0.7*hammer+0.31*fineVein+0.43*margin))*(0.41+0.71*sunlit+0.27*backTrans);
        }
        var through: f32 = smoothstep(0.19,1.91,fanR)*pow(sat(dot(ray,sun())),3.0);
        col += vec3f(1.0,0.241,0.053)*through*(0.26+0.93*sq(hammer))*(0.29+0.53*groove);
        var skyLight: f32 = pow(sat(dot(refl,normalize(vec3f(0.31,-0.62,-0.69)))),17.0);
        var curl: f32 = pow(sat(0.44+0.59*cos(157.0*fanAng+6.11*hammer)),6.0);
        col += vec3f(1.18,0.56,0.22)*(0.71*curl+1.37*skyLight)*smoothstep(0.79,1.71,fanR);
        return col*(0.46+0.78*hammer+0.17*fineVein);
    }

    var rock: vec2f = p.xy+vec2f(0.71,-0.69)*p.z;
    var wear: f32 = fbm(rock*6.391);
    var hammered: f32 = fbm(rock*49.13+vec2f(wear*6.11));
    if (key<0.0) { return vec3f(0.091,0.097,0.007)*(0.351+0.83*sunlit); }
    var spiral: f32 = p.x+0.28*p.z+0.19*p.y+0.321*sin(p.y*1.67+p.z*0.78)+0.53*fbm(rock*1.13)+0.071*wear;
    var barkUV: vec2f = vec2f(spiral * 3.2, p.y * 1.45);
    var macroBark: f32 = fbm(barkUV);
    var flutePhase: f32 = spiral * 8.57 + 3.1 * macroBark;
    var flute: f32 = 0.5 + 0.5 * sin(flutePhase);
    var fineGrain: f32 = fbm(barkUV*vec2f(9.5,4.2)+vec2f(4.17*macroBark));
    var softness: f32 = 1.0/(1.0+0.14*hit.x);
    var striae: f32 = sin(4.17*flutePhase+fineGrain*9.47)*softness;
    var pit: f32 = mix(0.5,noise2((p.xy+p.zz)*87.0),softness);
    fineGrain = sat(1.21*fineGrain+0.37*striae+0.29*pit-0.25);
    var grainAxis: vec3f = normalize(vec3f(1.0,0.39+0.76*cos(p.y*1.821+p.z*0.819),0.41));
    var detail: f32 = 0.26*cos(flutePhase)+0.29*striae+0.48*(fineGrain-0.5);
    var barkN: vec3f = normalize(normal+grainAxis*detail+vec3f(hammered-0.5,pit-0.5,wear-0.5)*0.37);

    var oxMask: f32 = smoothstep(0.43,0.67,0.061*(1.0-flute)+1.08*(wear-0.5)+0.71*hammered+1.31*(macroBark-0.486)+0.19*sat(barkN.y)+0.14*(1.0-fineGrain));
    var trunk: f32 = smoothstep(0.10,0.24,max(u.w,w.w));
    oxMask *= trunk;
    var rawCopper: vec3f = mix(vec3f(0.034, 0.015, 0.007), vec3f(0.82, 0.26, 0.068), sat(flute*0.24+fineGrain*0.39+0.48*(wear-0.391)));
    var verdigris: vec3f = mix(vec3f(0.032, 0.155, 0.118), vec3f(0.14, 0.62, 0.513), sat((wear-0.37)*1.4 + fineGrain * 0.59));
    var barkAlb: vec3f = mix(rawCopper, verdigris, oxMask);

    var baseMoss: f32 = (1.0 - smoothstep(0.38, 1.45, p.y - floorAt(p.xz))) * smoothstep(0.34, 0.54, wear) * sat(barkN.y + 0.25);
    barkAlb = mix(barkAlb, vec3f(0.085, 0.165, 0.025), baseMoss * 0.78);

    var ndl: f32 = sat(dot(barkN, sun()));
    var spec: f32 = pow(sat(dot(reflect(ray, barkN), sun())), 18.0) * (1.0 - oxMask * 0.75) * (1.0 - baseMoss);
    var amb: vec3f = mix(vec3f(0.138, 0.162, 0.14), vec3f(0.34, 0.32, 0.21), sat(barkN.y * 0.5 + 0.5));
    var col: vec3f = barkAlb * (amb + vec3f(1.38, 0.94, 0.48) * ndl * (0.35 + 0.75 * sunlit));
    col += vec3f(2.95, 1.52, 0.62) * spec * (0.35 + 0.85 * sunlit) + rawCopper * rim * 0.22;
    var reflected: vec3f = reflect(ray,barkN);
    var windowLight: f32 = pow(sat(dot(reflected,normalize(vec3f(0.691,0.51,-0.41)))),31.0);
    var opening: f32 = smoothstep(0.41,0.88,reflected.y);
    col += vec3f(1.0,0.55,0.31)*(windowLight*0.77+opening*0.32)*(1.0-0.87*oxMask)*(0.27+0.73*fineGrain);
    var edgeLight: f32 = pow(sat(1.0-abs(dot(barkN,ray))),3.0);
    var coat: f32 = pow(sat(dot(reflected,normalize(vec3f(-0.41,0.58,-0.431)))),21.0);
    var streak: f32 = pow(sat(0.61+0.44*cos(flutePhase*3.0+1.13*striae)),6.0);
    col += vec3f(1.0,0.51,0.23)*(0.771*coat+streak*(1.61*edgeLight+0.231*fineGrain))*(1.0-0.821*oxMask);
    col += vec3f(0.039,0.231,0.221)*oxMask*sq(fineGrain)*softness;
    col *= 0.71+0.36*sat(barkN.y+0.19)+0.12*rim;
    var cavity: f32 = smoothstep(0.15,0.76,0.26*flute+0.74*hammered);
    var cover: f32 = trunk*smoothstep(0.43,0.71,wear+(hammered-0.41)*0.67)*smoothstep(0.31,0.93,normal.y);
    var pile: f32 = 0.33*pit+0.81*hammered;
    var velvet: vec3f = mix(vec3f(0.021,0.034,0.007),vec3f(0.49,0.531,0.037),sq(pile))*(0.41+0.93*sunlit+0.61*rim);
    return mix(col*(0.46+0.63*cavity+0.47*(fineGrain-0.52)),velvet,cover);
}
fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {
    var wind: vec2f = vec2f(cos(t),sin(t));
    var shaft: f32 = 0.0;
    var low: f32 = 0.0;
    var span: f32 = min(21.0,depth);
    for (var i: i32 = 0; i < 16; i++) {
        var d: f32 = (f32(i)+offset)*span/16.0;
        var p: vec3f = eye+ray*d;
        var through: f32 = transmission(p);
        shaft += through;
        low += exp(-sq(1.61*(p.y-0.471)))*(0.34+0.66*through);
    }
    var vapor: f32 = noise2((eye+span*ray).xz*0.41+wind*0.51);
    var optical: f32 = min(42.0,depth)*(0.012+uniforms.veil*0.039)+span*low*(0.004+0.015*vapor);
    var path: f32 = 1.0-exp(-optical*min(1.0,depth*0.116));
    var groundFog: f32 = 1.0-exp(-span*low*0.033);
    var color: vec3f = mix(col,vec3f(0.125,0.121,0.097)*(0.741+0.54*vapor),path);
    color += vec3f(0.209,0.224,0.231)*groundFog;
    var glow: f32 = exp(-3.71*length(ray-sun()));
    color += vec3f(1.0,0.76,0.477)*shaft*(0.0013+0.0061*glow)*span*(0.23+uniforms.veil);
    return color;
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec3f = trace(eye,ray,180.0);
    var landT: f32 = terrain(eye,ray,hit.x);
    var depth: f32 = min(hit.x,landT);
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    var dither: f32 = fract(52.9829189*fract(dot(floor(uv*uniforms.resolution),vec2f(0.06711056,0.00583715)))+0.211*hashCell(floor(uv*uniforms.resolution)));
    return vec4f(mist(eye,ray,color,depth,t,dither),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
