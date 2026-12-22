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
    draft: f32,
    flame: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;
@group(0) @binding(4) var solarTex: texture_2d<f32>;
@group(0) @binding(5) var landTex: texture_2d<f32>;
@group(0) @binding(6) var atlasTex: texture_2d<f32>;
@group(0) @binding(7) var windowsTex: texture_2d<f32>;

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
fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }
fn flank(x: f32) -> f32 { return mix(-1.0,1.0,step(0.0,x)); }
fn safeUnit(p: vec3f) -> vec3f { return p*inverseSqrt(max(1.0e-12,dot(p,p))); }

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f(0.774*(uniforms.travel-0.5),1.282+0.321*(uniforms.altitude-0.5)+0.066*sin(t),0.882*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var portrait: f32 = 1.0-smoothstep(0.631,1.466,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = turn((uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.131),0.013*sin(t*2.0));
    var yz: vec2f = turn(vec2f(p.y,0.961+0.04*portrait),-0.009+0.018*cos(t+0.1)+0.051*portrait);
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.082*(uniforms.travel-0.5)+0.119*portrait);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn fieldAt(p: vec2f) -> vec4f {
    let q = abs(fract(p/9.0)*2.0-vec2f(1.0))*766.999;
    return textureSampleLevel(atlasTex,fieldSampler,(q+vec2f(0.5))/768.0,0.0);
}
// Open at the base. Join two ellipsoidal shells of different height
// along their common equator. Both roots matter through the aperture.
fn envelope(p: vec3f, v: vec3f, limit: f32) -> f32 {
    var nearT: f32 = limit;
    for (var j: i32 = 0; j < 2; j++) {
        var scale: f32 = 0.59;
        if (j==1) { scale = 1.66666667; }
        var a: vec3f = vec3f(p.x,(p.y-0.4)*scale,p.z);
        var d: vec3f = vec3f(v.x,v.y*scale,v.z);
        var k: f32 = 1.0/dot(d,d);
        var m: f32 = -dot(a,d)*k;
        var foot: vec3f = a+m*d;
        var h: f32 = (1.0-dot(foot,foot))*k;
        if (h<=0.0) { continue; }
        var halfT: f32 = sqrt(h);
        var first: f32 = m-halfT;
        var last: f32 = m+halfT;
        var y0: f32 = p.y+v.y*first;
        var y1: f32 = p.y+v.y*last;
        if (first>0.0 && y0>=-1.0 && ((j==0 && y0<=0.4) || (j==1 && y0>=0.4))) { nearT = min(first,nearT); }
        if (last>0.0 && y1>=-1.0 && ((j==0 && y1<=0.4) || (j==1 && y1>=0.4))) { nearT = min(last,nearT); }
    }
    return nearT;
}

fn flocks(ray: vec3f) -> u32 {
    if (ray.z<=0.0) { return 33554431u; }
    var cell: vec2f = floor(ray.xy/ray.z*32.0+vec2f(64.0,32.0));
    if (cell.x<0.0 || cell.x>=128.0 || cell.y<0.0 || cell.y>=64.0) { return 33554431u; }
    var words: vec4f = textureLoad(windowsTex,vec2i(cell),0);
    return u32(words.x) | (u32(words.y)<<13u);
}

fn trace(eye: vec3f, ray: vec3f, limit: f32, groups: u32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    if (groups==0u) { return best; }
    var inv: vec3f = vec3f(flank(ray.x),flank(ray.y),flank(ray.z))/max(abs(ray),vec3f(0.0000001));
    var rayInv: f32 = 1.0/dot(ray,ray);
    var bits: u32 = groups;
    for (var j2: i32 = 0; j2<25; j2++) {
        if (bits==0u) { break; }
        var g: i32 = i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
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
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var foot: vec3f = rel-dot(ray,rel)*rayInv*ray;
            if (dot(foot,foot)>sq(u.w*1.411)) { continue; }
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var size: vec3f = vec3f(u.w,v.w,w.w);
            var a: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel))/size;
            var b: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray))/size;
            var hit: f32 = envelope(a,b,best.x);
            if (hit<best.x) { best = vec3f(hit,f32(i),0.0); }
            if (abs(b.y)>0.00001) {
                var span: f32 = (-1.0-a.y)/b.y;
                var r: f32 = length(a.xz+span*b.xz);
                if (span>0.0 && span<best.x && r<0.574 && r>0.528) {
                    best = vec3f(span,f32(i),1.0);
                }
            }
            var p: vec3f = (a+vec3f(0.0,0.867,0.0))*vec3f(11.91,4.37,11.91);
            var d: vec3f = b*vec3f(11.91,4.37,11.91);
            var invD: f32 = 1.0/dot(d,d);
            var z: f32 = -dot(p,d)*invD;
            var q: vec3f = p+z*d;
            var h: f32 = 1.0-dot(q,q);
            if (h>0.0) {
                var flameT: f32 = z-sqrt(h*invD);
                if (flameT>0.0 && flameT<best.x) { best = vec3f(flameT,f32(i),2.0); }
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(-0.14,0.07,1.0)); }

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

    var burn: f32 = (0.431+uniforms.flame*1.37)*(0.86+0.14*cos(8.0*t+key*23.0));
    if (hit.z>1.5) {
        var wick: f32 = smoothstep(-1.053,-1.011,st.y);
        var fire: vec3f = vec3f(12.7,6.27,2.03)+vec3f(23.0,19.3,11.0)*ridge(st.y+0.94,0.11);
        return mix(vec3f(0.181,0.083,0.014),fire*burn,wick);
    }
    if (hit.z>0.5) { return vec3f(1.671,0.503,0.056)*burn; }
    var scale: f32 = 0.59;
    if (st.y>0.4) { scale = 1.66666667; }
    var grad: vec3f = vec3f(st.x,(st.y-0.4)*scale*scale,st.z)/size;
    var normal: vec3f = safeUnit(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);
    var az: f32 = atan2(st.z,st.x+0.0000001);
    var paperUV: vec2f = vec2f(st.x*2.317+st.z*0.917+key*2.1,st.y*2.4+st.z*0.693);
    var pulp: vec4f = fieldAt(paperUV*3.77);
    var fiber: vec4f = fieldAt(paperUV*vec2f(13.7,19.4));
    var crepe: vec4f = fieldAt(paperUV*2.17);
    var crinkle: f32 = noise2(paperUV*vec2f(29.0,22.0)+fiber.xy);
    // A crease has one illuminated bank and a much thinner occluded fold.
    var wrinkle: f32 = sin(51.0*pulp.y+7.3*crepe.x+7.0*crinkle);
    var crimp: f32 = smoothstep(0.34,0.87,abs(wrinkle))*wrinkle;
    var rib: f32 = ridge(sin(5.0*az+0.018*(fiber.y-0.5)),0.048);
    var seam: f32 = max(ridge(st.y+0.565,0.011),max(ridge(st.y-0.026,0.008),ridge(st.y-0.419,0.013)));
    var split: f32 = ridge(cos(5.0*az),0.21);
    var frame: f32 = sat(0.456*crimp*seam+0.513*ridge(sin(5.0*az+0.023*st.y),0.037)+0.081*rib+0.36*seam+0.12*split);
    var collar: f32 = ridge(st.y+1.0,0.021);
    var facing: f32 = abs(dot(normal,ray));
    var inside: f32 = smoothstep(-0.01,0.021,dot(normal,ray));
    var radius: f32 = length(st.xz);
    var dist: f32 = length(vec2f(0.53*radius,st.y+0.73));
    var coreLight: f32 = 1.0/(0.068+sq(dist)*3.07);
    var topSoft: f32 = smoothstep(-0.81,0.66,st.y);
    var whiteFlame: vec3f = vec3f(4.8,3.1,1.05);
    var warmGold: vec3f = vec3f(2.55,0.592,0.053);
    var softPeach: vec3f = vec3f(1.183,0.261,0.179);
    var tissue: vec3f = mix(warmGold,softPeach,topSoft);
    tissue = mix(tissue,whiteFlame,sat(0.063*coreLight));
    var spread: f32 = sat(18.0/max(hit.x,0.1));
    var scatter: f32 = 0.31+0.63*pulp.x+0.45*crepe.y+0.54*crinkle+0.251*crimp+0.47*(fiber.y-0.5);
    var thin: f32 = sat(0.4+0.33*sat(facing)+0.271*(pulp.z-0.36));
    var paper: vec3f = tissue*(0.026+0.617*(coreLight+0.201*exp(-max(0.0,st.y+0.39)*1.8))*burn)*(0.301+0.75*thin);
    paper *= mix(1.0,max(0.031,scatter),spread);
    paper *= max(0.101,1.0-frame*mix(0.143,1.353,spread));
    var moon: vec3f = vec3f(0.081,0.133,0.27)*(0.87+0.631*sunlit)*(0.68+0.48*crinkle);
    paper += moon*sat(0.51*normal.y+0.49)*topSoft;
    paper *= (0.603+0.393*facing)*(1.0-0.38*inside);
    var folds: f32 = sin(17.0*az+1.71*st.y+1.03*crepe.x)*0.057;
    paper *= 1.0+folds-0.261*frame*spread;
    paper += vec3f(0.24,0.081,0.027)*(1.0-facing)*burn*ridge(st.y+0.83,0.45);
    paper += vec3f(0.039,0.087,0.18)*ridge(st.y-0.64,0.531)*(1.0-frame*spread);
    paper += vec3f(1.715,0.441,0.041)*collar*burn;
    return paper;
}
fn contour(p: vec2f) -> vec4f {
    let uv = vec2f(p.x/(2.88*(3.0+p.y))+0.5,log(max(0.0001,1.0+0.25*p.y))/3.2);
    return textureSampleLevel(landTex,fieldSampler,uv,0.0);
}

// Visit water levels from top to bottom. Check the rolled crest before
// descending to the next mirror. A near edge projects above its own pool.
fn terrace(eye: vec3f, v: vec3f) -> vec4f {
    if (v.y>=-0.001) { return vec4f(314.0,-1.0,0.0,0.0); }
    var inv: f32 = -1.0/v.y;
    for (var j: i32 = 0; j<9; j++) {
        var i: f32 = f32(j);
        var planeT: f32 = (eye.y+0.39*i)*inv;
        if (planeT*v.z>76.0) { break; }
        if (i>1.0 && eye.x+planeT*v.x>1.173+(8.0-i)*0.617+0.619*sin(1.596*i)) { continue; }
        var rim: f32 = (eye.y+0.37*i-0.091)*inv;
        var c: vec4f = contour(eye.xz+v.xz*rim);
        var w: vec4f = contour(eye.xz+v.xz*planeT);
        var bank: f32 = w.x-i;
        if (max(w.x,c.x)<i-c.y) { return vec4f(planeT,i,0.0,bank); }
        if (c.x>i+c.y && c.x<i+0.66 && i<6.0) {
            // Short blades on the crest. Reconstruct the position where
            // the ray crosses this contour above the water plane.
            var highT: f32 = (eye.y+0.376*i-0.413)*inv;
            var pre: f32 = contour(eye.xz+highT*v.xz).x;
            if (pre<i && c.x>pre+0.0001) {
                var bladeT: f32 = mix(highT,rim,(i-pre)/(c.x-pre));
                var q: vec3f = eye+v*bladeT;
                var x: f32 = q.x-0.673*q.z;
                var s: f32 = q.y+0.37*i-0.079;
                var a: f32 = sat(0.14+1.073*noise2(vec2f(x*2.319,i)));
                var bent: f32 = x+0.181*s*sin(3.619*x+clockPhase())+0.039*s*sin(17.0*x);
                var tuft: f32 = bent*6.73;
                for (var n: i32 = -1; n<=1; n++) {
                    var id: f32 = floor(tuft)+f32(n);
                    var key: f32 = hashCell(vec2f(id,i));
                    var span: f32 = tuft-id-0.16-0.69*key;
                    var mask: f32 = smoothstep(0.196,0.73,key);
                    var dx: f32 = span/(0.59+2.91*s);
                    var point: f32 = 4.17*dx+0.261*sin(11.0*dx+key)+key;
                    var seed: f32 = hashCell(vec2f(floor(point)+21.11*id,i));
                    var bladeH: f32 = (0.047+0.25*a)*(0.36+0.64*seed)*mask*ridge(dx,0.473);
                    var taper: f32 = 0.41*(1.0-sat(s/max(0.001,bladeH)));
                    if (s<bladeH && abs(fract(point)-0.153-0.667*seed)<taper) { return vec4f(bladeT,i,2.0,seed); }
                }
            }
        }
        if (min(w.x,c.x)>i+c.y) { continue; }
        var u: f32 = sat((i-c.y-c.x)/max(w.x-c.x,0.0001));
        if (c.x>i+c.y && w.x<c.x) { u = sat((c.x-i-c.y)/(c.x-w.x)); }
        var h: f32 = max(0.014,c.z*(0.85+0.26*c.w)*(1.0-sq(sat(abs(c.x-i)*9.7))));
        var d: f32 = mix(planeT-h*inv,planeT,u);
        return vec4f(d,i,1.0,bank);
    }
    return vec4f(314.0,-1.0,0.0,0.0);
}
// The moon is just below the pass. Overlapping limestone domes
// separate into the mist each time a valley opens up between them.
fn dome(q: vec2f, i: f32) -> f32 {
    var u: f32 = floor(q.x)+i;
    var key: f32 = hashCell(vec2f(u,39.0+q.y));
    var x: f32 = q.x-u-0.31-0.37*key;
    var h: f32 = 0.316+0.191*fract(key*31.7);
    return h*inverseSqrt(1.0+sq(sq(x/(0.376+0.273*key))));
}
fn mountain(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var dir: vec2f = ray.xy/max(0.12,ray.z);
    var cloudUV: vec2f = dir*vec2f(2.6,7.2)+0.18*vec2f(sin(t),cos(t));
    var head: vec4f = fieldAt(cloudUV);
    var vapor: f32 = head.x+0.247*(head.z-0.5);
    var zenith: vec3f = vec3f(0.051,0.134,0.314);
    var moonHorizon: vec3f = vec3f(0.236,0.386,0.669);
    var sky: vec3f = mix(zenith,moonHorizon,exp(-4.2*max(0.0,dir.y-0.10*vapor)))*(0.48+0.72*vapor);
    var glare: f32 = length(ray-sun());
    sky += moonHorizon*(0.42*exp(-3.8*glare)+0.72*exp(-28.0*glare));
    // Composite front to back so a solid bluff hides all farther ridges.
    var ridges: vec3f = vec3f(0.0);
    var through: f32 = 1.0;
    for (var k: i32 = 4; k>=0; k--) {
        var f: f32 = f32(k);
        var z: f32 = 391.0/(1.0+0.288*f*f);
        if (z<=eye.z) { continue; }
        var q: vec2f = (eye.xy+dir*(z-eye.z))/z;
        var x: f32 = q.x*(6.07-0.971*f)+41.3*f;
        var uv: vec2f = vec2f(x,5.0+f);
        var h: f32 = max(max(dome(uv,-1.0),dome(uv,0.0)),dome(uv,1.0));
        var hill: f32 = smoothstep(0.051,0.71,abs(q.x-0.098));
        h = -0.016*f+h*(1.0-0.089*f)*(0.74+0.364*hill);
        h -= f*0.055*ridge(q.x-0.023,0.151+0.031*f);
        if (q.y>h+0.18) { continue; }
        var p: vec2f = q+vec2f(3.393*f,4.047*f);
        var ridgeV: vec4f = fieldAt(p*vec2f(6.71,4.79));
        var fissure: vec4f = fieldAt(p*vec2f(18.31,3.17)+0.231*ridgeV.zy);
        var trees: vec4f = fieldAt(p*vec2f(21.5,26.0)+ridgeV.xy*0.47);
        var canopy: f32 = 0.41*trees.x+0.34*trees.z+0.266*trees.w;
        var below: f32 = h-q.y+0.048*(ridgeV.y-0.41)+0.032*(fissure.y-0.39)+0.027*(canopy-0.55);
        if (below< -0.002) { continue; }
        var limestone: f32 = smoothstep(0.493,0.801,0.71*fissure.x+0.59*fissure.y+0.187*fissure.w-0.491*canopy);
        limestone *= smoothstep(0.029,0.16,below+0.21*(ridgeV.x-0.55));
        var forest: vec3f = vec3f(0.0037,0.011,0.023)*(0.274+2.69*canopy*canopy);
        var karst: vec3f = mix(forest,vec3f(0.091,0.133,0.215)*(0.17+1.71*sq(fissure.w)),limestone);
        var drift: vec2f = vec2f(0.306*sin(t+f),0.131*cos(t+f));
        var fog: vec4f = fieldAt(p*vec2f(4.871,13.41)+drift+0.431*ridgeV.xy);
        var puff: vec4f = fieldAt(p*vec2f(9.17,27.0)+0.21*fog.xy+drift);
        var layer: f32 = ridge(q.y-0.231+0.041*f+0.073*(ridgeV.x-0.49),0.021+0.051*fog.x);
        var mist: f32 = layer*smoothstep(0.281,0.82,0.54*fog.x+0.21*puff.y+0.31*ridgeV.y+0.099);
        var density: f32 = (0.357+uniforms.veil)*(0.00297*z+1.081*mist+0.27*ridge(q.y,0.055));
        var air: vec3f = mix(vec3f(0.063,0.142,0.289),vec3f(0.239,0.398,0.691),mist);
        var bluff: vec3f = mix(karst,air,1.0-exp(-density));
        var opacity: f32 = smoothstep(-0.001,0.001,below)*smoothstep(0.0,13.0,z-eye.z);
        ridges += bluff*(opacity*through);
        through *= 1.0-opacity;
        if (through<=0.0) { break; }
    }
    sky = ridges+sky*through;
    var q: vec2f = (eye.xy+dir*(41.7-eye.z))/41.7;
    if (eye.z<41.7 && q.x>0.171) {
        var crown: vec4f = fieldAt(q*vec2f(12.173,11.931));
        var leaf: vec4f = fieldAt(q*vec2f(29.3,17.47)+0.319*crown.yz);
        var bank: f32 = -0.18+0.37*smoothstep(0.267,1.22,q.x)+0.093*sin(q.x*7.31);
        var h: f32 = bank+0.16*(crown.x-0.5)+0.067*(leaf.y-0.43)+0.039*(leaf.w-0.37)-q.y;
        var tint: f32 = sq(sat(0.71*crown.y+0.97*leaf.w-0.39));
        var soil: vec3f = vec3f(0.003,0.011,0.016)+tint*vec3f(0.019,0.046,0.033);
        sky = mix(sky,soil,smoothstep(-0.001,0.001,h)*smoothstep(0.0,4.0,41.7-eye.z)*smoothstep(0.23,0.31,q.x));
    }
    return sky;
}

fn river(z: f32) -> f32 {
    var mainFlow: f32 = 10.011+6.97*cos(0.163*(z-20.0))+0.107*(z-20.0)+2.4*sin(0.313*z);
    var wall: f32 = smoothstep(21.0,25.0,z)*(1.0-smoothstep(33.0,38.0,z));
    return mix(mainFlow,55.76-1.52*z,wall);
}
fn embankment(p: vec2f) -> f32 {
    return abs(p.x-river(p.y))-8.031-0.913*noise2(p*0.344);
}

// Stagger houses on the opposite bank. Each cluster looks into the same
// water from above and from below through the reflected ray.
fn village(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var sky: vec3f = mountain(eye,ray,t);
    if (ray.y>0.097 || ray.z<=0.0) { return sky; }
    for (var i: i32 = 0; i < 7; i++) {
        var f: f32 = f32(i);
        var z: f32 = 181.0/(1.0+0.123*f*f);
        var d: f32 = (z-eye.z)/max(0.1,ray.z);
        if (d<=0.0) { continue; }
        var p: vec2f = eye.xy+d*ray.xy;
        var x: f32 = p.x-river(z);
        var span: f32 = 1.793+0.81*fract(f*0.631);
        var j: f32 = floor(x/span);
        var key: f32 = hashCell(vec2f(j,17.0+f));
        var gap: f32 = abs(x)-7.907;
        if (gap<0.0 || gap>=21.0 || (x<0.0 && f>2.0)) { continue; }
        var ridgeLine: f32 = 0.21+0.0687*gap+0.19*sin(x*0.373+f)+0.34*key;
        var y: f32 = p.y+4.67-ridgeLine;
        if (y>3.7 || (ray.y<0.0 && p.y< -4.87)) { continue; }
        var group: f32 = noise2(vec2f(f,j*0.319));
        var halfW: f32 = 0.61+0.283*key;
        var dx: f32 = abs(fract(x/span)-0.5)*2.0/halfW;
        var roof: f32 = 0.426+0.419*key+0.46*sq(1.0-dx)+0.171*sq(sq(dx));
        var shingle: f32 = smoothstep(0.123,0.317,key)*smoothstep(0.12,1.0,gap)*(1.0-smoothstep(0.91,1.07,dx));
        shingle *= smoothstep(0.301,0.538,group)*(1.0-smoothstep(6.0,21.0,gap));
        var window: f32 = ridge(y-0.286,0.143)*(0.183+0.817*smoothstep(-0.4,0.18,sin(13.0*dx)));
        var wall: f32 = 1.0-smoothstep(0.68,0.895,dx);
        var lit: f32 = sat(0.637+0.38*cos(key*21.71+2.0*t));
        var timber: vec3f = vec3f(0.024,0.051,0.081)*(0.49+0.31*key);
        var building: vec3f = timber+vec3f(8.153,2.159,0.294)*window*wall*uniforms.flame*lit;
        building += vec3f(0.67,0.217,0.053)*ridge(y-roof+0.17,0.089)*uniforms.flame*lit;
        sky = mix(sky,building,shingle*(1.0-smoothstep(roof,roof+0.071,y))*smoothstep(0.0,5.0,d));
        var path: f32 = ridge(y+0.13,0.147)*ridge(dx-0.63,0.19)*(1.0-smoothstep(5.0,17.0,gap));
        sky += vec3f(3.37,0.927,0.13)*path*key;
    }
    return sky;
}
// Trace light from the procession at the far bend in several depth
// bands. The lowest strings follow switchbacks on the hillsides.
fn procession(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var dir: vec2f = ray.xy/max(ray.z,0.17);
    if (dir.y>0.27 || dir.y< -0.16 || depth<40.0) { return vec3f(0.0); }
    var glow: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j<4; j++) {
        var f: f32 = f32(j);
        var z: f32 = 61.0+26.17*f;
        var d: f32 = (z-eye.z)/max(0.1,ray.z);
        if (d>=depth || d<0.0) { continue; }
        var p: vec2f = eye.xy+dir*(z-eye.z);
        var x: f32 = p.x/z;
        var y: f32 = p.y/z;
        var shelf: f32 = -0.026+0.092*abs(x-0.13)*sin(f+0.39)+0.014*sin(17.0*x+4.13*f);
        var q: vec2f = turn(p,0.217+f*1.319)*(1.36-0.253*f)+vec2f(0.149*sin(p.y*0.794),0.213*sin(p.x*1.19));
        if (j>=2) {
            q -= vec2f(1.31*sin(t+f),1.33*sin(t*2.0-f));
            shelf += 0.081+0.031*cos(6.31*x+f);
        }
        var cell: vec2f = floor(q);
        var seed: f32 = hashCell(cell+vec2f(17.0,f));
        var bright: f32 = hashCell(cell+vec2f(0.0,134.0+f));
        var c: vec2f = fract(q)-vec2f(0.251+seed*0.471,0.279+0.431*fract(seed*41.91));
        var width: f32 = 0.008+0.0034*f;
        var line: f32 = ridge(y-shelf,width);
        var path: f32 = ridge(x-0.09,0.39+0.026*f)*line;
        var fire: f32 = smoothstep(0.441,0.971,bright);
        var dotR: f32 = length(c);
        var glowR: f32 = ridge(dotR,0.161)*0.41+ridge(dotR,0.073)*1.91;
        glowR *= 1.0-smoothstep(0.19,0.249,dotR);
        var strength: f32 = 1.0;
        if (j>=2) {
            strength = 0.619;
            path = ridge(x-0.079,0.293)*ridge(y-shelf,0.071);
            fire = smoothstep(0.833,0.966,bright);
        }
        var lamp: f32 = fire*glowR*(0.78+0.22*sin(3.0*t+13.17*seed));
        var light: vec3f = vec3f(8.16,2.171,0.34)*lamp+vec3f(0.131,0.029,0.01)*ridge(y-shelf,0.067);
        glow += light*strength*(0.37+0.71*uniforms.flame)*path*smoothstep(0.0,3.51,depth-d);
    }
    return glow;
}
// The near turn of the river runs along a timber quay. Trace the
// veranda and swept roof faces in the local frame of the waterfront.
fn waterfront(eye: vec3f, ray: vec3f, limit: f32, t: f32) -> vec4f {
    var N: vec2f = vec2f(0.54962,0.83539);
    var U: vec2f = vec2f(N.y,-N.x);
    var along: f32 = dot(ray.xz,N);
    var best: vec4f = vec4f(0.0,0.0,0.0,limit);
    if (along<0.113 || ray.y>0.611) { return best; }
    var rcp: f32 = 1.0/along;
    var z0: f32 = dot(eye.xz,N);
    var dx: f32 = dot(ray.xz,U);
    for (var j: i32 = 0; j<3; j++) {
        var f: f32 = f32(2-j);
        var d: f32 = (35.156+f*1.573-z0)*rcp;
        if (d<0.0 || d-0.417>best.a) { continue; }
        var p: vec3f = eye+d*ray;
        var v: f32 = p.y+4.67-0.133-0.416*f;
        if (p.x<7.4 || p.x>26.1 || v< -0.34 || v>3.3) { continue; }
        var lateral: f32 = dot(p.xz,U)+0.331*f;
        var clump: f32 = noise2(vec2f(lateral*0.376,12.41*f));
        if (p.x<11.5+1.47*f || clump<0.291) { continue; }
        var cell: f32 = floor(lateral/1.731);
        var key: f32 = hashCell(vec2f(cell,11.0+f));
        var a: f32 = hashCell(vec2f(cell,89.0+f));
        var u: f32 = lateral-1.731*(cell+0.5)+0.14*(key-0.5);
        var base: f32 = 0.261*a+0.041*f+0.31*abs(sin(1.91*cell+3.413*f));
        var r: f32 = 0.339+0.256*a;
        var height: f32 = 0.513+floor(1.594*key)*0.289;
        var edge: f32 = abs(u)/r;
        var y: f32 = v-base;
        var visible: f32 = smoothstep(7.91,11.0,p.x)*(1.0-smoothstep(23.51,25.99,p.x));
        var warm: f32 = 0.73+0.17*cos(3.0*t+a*34.0)+0.22*uniforms.flame;
        var crack: f32 = 0.51+0.47*ridge(fract(u*4.11)-0.31,0.314);
        var wood: vec3f = vec3f(0.047,0.031,0.027)*crack;
        var gold: vec3f = vec3f(3.31,1.113,0.221)*warm*(0.49+0.44*a);
        gold *= 0.271+0.911*smoothstep(0.381,0.748,key);
        var yFloor: f32 = fract((height-y)*2.81);
        var bay: f32 = abs(fract(u*3.61+0.5)-0.5);
        var win: f32 = (1.0-smoothstep(0.29,0.437,bay))*ridge(yFloor-0.481,0.25);
        win *= smoothstep(0.101,0.274,y)*smoothstep(0.11,0.46,hashCell(vec2f(floor(lateral*3.61),6.0+floor(y*2.81))));
        if (edge<0.943 && y<height && y> -0.251 && key>0.13 && visible>0.15 && d<best.a) {
            var walls: vec3f = wood+gold*win*visible;
            walls += gold*0.43*ridge(height-y-0.09,0.04)*visible;
            walls += vec3f(0.098,0.047,0.013)*crack*sat(height-y);
            if (y<0.031) { walls = vec3f(0.016,0.023,0.027)*crack; }
            best = vec4f(walls,d);
        }
        // Roof extends over the facade. The rise towards the ridge is
        // linear in the depth of each tile, with a kick up at the ends.
        var pitch: f32 = 0.831;
        var den: f32 = pitch*along-ray.y;
        if (abs(den)<0.001) { continue; }
        var lift: f32 = 0.159*sq(sq(sat(edge*0.921)));
        var delta: f32 = (v-base-height-lift-0.181)/den;
        var depth: f32 = delta*along;
        var eave: f32 = abs(u+delta*dx)/(r+0.112);
        if (eave<=1.0 && depth>=-0.219 && depth<0.381 && d+delta<best.a && key>0.13 && visible>0.15) {
            var tile: f32 = 0.604+0.371*cos(97.0*(u+delta*dx));
            var roof: vec3f = vec3f(0.031,0.077,0.156)*tile;
            roof += vec3f(0.064,0.119,0.187)*ridge(depth-0.346,0.031);
            roof += gold*visible*0.217*ridge(depth+0.213,0.057);
            best = vec4f(roof,d+delta);
        }
    }
    // A thicket at the waterline leaves glimpses of the facades.
    var dist: f32 = (34.787-z0)*rcp;
    var p: vec3f = eye+dist*ray;
    if (dist>0.0 && dist<best.a && p.x>8.9 && p.x<32.0 && p.y> -4.67 && p.y< -1.71) {
        var s: f32 = dot(p.xz,U);
        var id: f32 = floor(s*0.69);
        var seed: f32 = hashCell(vec2f(id,271.0));
        var x: f32 = fract(s*0.69)-0.41-0.166*seed;
        var y: f32 = p.y+4.67;
        var fol: vec4f = fieldAt(vec2f(s*0.467,y*0.693));
        var rough: f32 = 0.68*(fol.y-0.49)+0.57*(fol.w-0.5);
        var h: f32 = 0.241+2.086*sq(seed);
        var radius: f32 = (0.19+0.234*seed);
        var branch: f32 = abs(x-0.091*sin(y*3.71))*(1.411+0.4*y);
        var twig: vec2f = vec2f(x/radius,(y-h*0.74)/(0.51*h));
        var canopy: f32 = length(twig);
        canopy = min(canopy,length((twig-vec2f(-0.681,0.07+0.29*seed))*1.32));
        canopy = min(canopy,length((twig-vec2f(0.61,-0.49+0.72*seed))*1.37))+rough;
        var shrubs: f32 = 0.067+0.329*fol.x+0.174*fol.z;
        if (canopy<0.97 || (branch<0.041 && y<h) || y<shrubs) {
            var leaves: vec3f = vec3f(0.011,0.031,0.027)*(0.24+0.71*fol.w);
            leaves += vec3f(0.173,0.081,0.013)*ridge(canopy-0.89,0.16)*fol.z*fol.w*sat(1.31*twig.x);
            best = vec4f(leaves,dist);
        }
    }
    return best;
}
fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {
    var stalk: vec2f = p.xz*vec2f(2.171,2.47)+vec2f(0.056*sin(t+0.91*p.z),0.0);
    var clump: vec4f = fieldAt(stalk*0.44);
    var straw: vec4f = fieldAt(stalk*vec2f(1.119,0.517));
    var blade: f32 = smoothstep(0.21,0.714,0.34*straw.y+0.79*clump.x);
    var tuft: f32 = 0.346*straw.w+0.547*clump.z;
    var deepPaddy: vec3f = vec3f(0.002,0.009,0.011);
    var lushGrass: vec3f = vec3f(0.044,0.113,0.036);
    var leaves: vec3f = mix(deepPaddy,lushGrass,blade);
    var moonSheen: vec3f = vec3f(0.08,0.17,0.317)*pow(tuft,7.0);
    var amber: vec3f = vec3f(0.261,0.102,0.013)*uniforms.flame*smoothstep(0.59,0.95,tuft)*(0.28+0.72*sunlit);
    return leaves*(0.267+0.61*tuft*(0.297+0.55*sunlit))+moonSheen+amber;
}
fn bankLight(p: vec3f, t: f32, col: vec3f) -> vec3f {
    var grove: vec4f = fieldAt(p.xz*0.17);
    var thicket: f32 = 0.407*grove.x+0.44*grove.y+0.124*grove.w;
    var trees: vec3f = col*(0.23+0.77*thicket);
    var d: f32 = abs(embankment(p.xz));
    var trail: f32 = ridge(d-1.477,0.67)+0.273*ridge(d-7.11,1.713);
    var house: vec2f = p.xz*vec2f(1.19,0.671);
    var j: vec2f = floor(house);
    var key: f32 = hashCell(j);
    var delta: vec2f = fract(house)-vec2f(0.207+0.519*key,0.241+0.467*fract(key*21.03));
    var a: f32 = 0.629+0.34*cos(2.0*t+key*38.17);
    var lights: f32 = key*trail*(ridge(length(delta),0.124)+0.039*ridge(length(delta),0.41));
    return trees+vec3f(10.0,3.17,0.51)*lights*uniforms.flame*a;
}
// Spill follows the same lanterns that cast a reflection in the paddy.
fn terraceGrass(p: vec3f, ray: vec3f, info: vec4f, t: f32) -> vec3f {
    var wet: vec3f = ground(p,ray,t,transmission(p));
    var fiber: f32 = noise2(p.xz*vec2f(53.0,47.0));
    var light: f32 = 0.0;
    if (info.y<6.0) {
        for (var j: i32 = 0; j<8; j++) {
            var bulb: vec4f = textureLoad(poseTex,vec2i(0,152+i32(info.y)*8+j),0);
            var d: vec3f = bulb.xyz-p;
            var flicker: f32 = 0.71+0.29*cos(3.0*t+bulb.w*29.131);
            light += 0.041*flicker/(0.037+dot(d,d));
        }
    }
    wet *= 0.711+0.77*fiber;
    wet += vec3f(0.649,0.276,0.031)*light*uniforms.flame*(0.31+fiber);
    if (info.z>1.5) { wet *= 0.79+info.w*1.393; }
    return wet;
}
fn terraceWater(p: vec3f, ray: vec3f, eye: vec3f, t: f32, edge: f32) -> vec3f {
    var flow: vec2f = vec2f(cos(t * 2.0), sin(t * 2.0));
    var eddy: f32 = fbm(p.xz * vec2f(2.4, 3.8) + flow * 0.55);
    var current: f32 = noise2(p.xz * vec2f(7.0, 18.0) + flow * 0.8 + vec2f(eddy * 1.8));
    var up: vec3f = normalize(vec3f((eddy - 0.5) * 0.022, 1.0, (current - 0.5) * 0.071));
    var bounce: vec3f = reflect(ray, up);
    bounce.y = max(0.002, bounce.y);
    bounce = normalize(bounce);
    var rh: vec3f = trace(p, bounce, 140.0,33554431u);
    var skyMirror: vec3f = village(p, bounce, t) * 1.43;
    var reflection: vec3f = skyMirror;
    if (rh.y > -0.5) {
        var rp: vec3f = p + bounce * rh.x;
        reflection = mix(objectLight(rp, bounce, rh, t, transmission(rp))*(1.0+step(151.5,rh.y)*3.151), skyMirror, 1.0 - exp(-0.014 * rh.x));
    }
    if (p.y< -4.1) {
        var wharf: vec4f = waterfront(p,bounce,rh.x,t);
        if (wharf.a<rh.x) { reflection = wharf.rgb; }
    }
    var bundEdge: f32 = exp(-12.0*abs(edge));
    var fres: f32 = 0.45 + 0.531 * pow(1.0 - sat(-ray.y), 2.8);
    var col: vec3f = mix(vec3f(0.031, 0.067, 0.131), reflection, fres);
    col += vec3f(0.079, 0.041, 0.017) * bundEdge * (0.22 + 0.55 * current) * uniforms.flame;
    return col;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = clockPhase();
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var stepHit: vec4f = terrace(eye,ray);
    var riverT: f32 = min(311.0,(eye.y+4.67)/max(0.0001,-ray.y));
    var limit: f32 = min(riverT,stepHit.x);
    var hit: vec3f = trace(eye,ray,limit,flocks(ray));
    var depth: f32 = hit.x;
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (hit.y>=0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
        color *= mix(1.0,4.8,smoothstep(17.0,53.0,depth));
        if (hit.y>=152.0) { color *= vec3f(2.78,2.16,0.799); }
    } else if (stepHit.y>=0.0) {
        if (stepHit.z>0.5) {
            color = terraceGrass(p,ray,stepHit,t);
        } else {
            color = terraceWater(p,ray,eye,t,stepHit.w);
        }
    } else if (riverT<180.0) {
        var bank: f32 = embankment(p.xz);
        if (bank>0.0) {
            color = bankLight(p,t,ground(p,ray,t,transmission(p)));
        } else {
            color = terraceWater(p,ray,eye,t,bank);
            var ripple: f32 = fieldAt(p.xz*vec2f(0.29,1.34)+vec2f(sin(t),cos(t))).y;
            var lamp: f32 = exp(-0.369*abs(bank))*sq(ripple);
            color += vec3f(0.661,0.18,0.041)*lamp*uniforms.flame;
        }
    } else {
        color = village(eye,ray,t);
    }
    if (hit.y<0.0 && stepHit.y<0.0 && riverT>96.0 && riverT<180.0) {
        var distant: vec3f = village(eye,ray,t);
        color = mix(color,distant,smoothstep(96.0,180.0,riverT));
    }
    if (ray.x>0.0 && ray.y<0.0) {
        var wharf: vec4f = waterfront(eye,ray,depth,t);
        if (wharf.a<depth) { color = wharf.rgb; depth = wharf.a; }
    }
    color += procession(eye,ray,depth,t);
    var haze: f32 = 1.0-exp(-min(depth,74.0)*0.00371*(0.37+uniforms.veil));
    var air: vec3f = vec3f(0.039,0.097,0.24)*(0.64+0.38*ray.y);
    return vec4f(mix(color,air,haze),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
