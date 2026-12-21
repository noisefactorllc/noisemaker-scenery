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
    ascend: f32,
    bankAngle: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;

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




// The procession ascends on a rising curve. Keep the distant bends
// in the same frame as the nearest steps and the wind-carved valley.
fn procession(z: f32, t: f32) -> f32 {
    var a: f32 = 0.197*z+0.471*sin(t)+0.131*cos(2.0*t);
    return 0.061*z-(2.17+0.041*z)*sin(a)+0.37*sin(t*2.0+0.051*z);
}


fn camera() -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var z: f32 = 0.78*(uniforms.approach-0.5);
    return vec3f(0.53*procession(z,t)+0.197+0.82*(uniforms.travel-0.5),0.961+0.539*uniforms.altitude+0.023*sin(t*16.0),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.064*uniforms.bankAngle*sin(phase+0.37));
    var yz: vec2f = turn(vec2f(film.y,0.947),-(0.214+0.033*sin(phase*2.0)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.021+0.019*cos(phase+0.71));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 37; g++) {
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
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var invLocal: vec3f = vec3f(1.0)/(d+vec3f(1e-8));
            var m: vec3f = -o*invLocal;
            var r: vec3f = abs(invLocal)*extent;
            var a: vec3f = m-r;
            var b: vec3f = m+r;
            var nearT: f32 = max(a.x,max(a.y,a.z));
            var farT: f32 = min(b.x,min(b.y,b.z));
            // Four tapered faces converge at the finial.
            if (extent.x < 0.51) {
                for (var side: i32 = 0; side < 4; side++) {
                    var signX: f32 = 1.0-2.0*f32(side%2);
                    var n: vec3f = vec3f(signX,0.499*extent.x/extent.y,0.0);
                    if (side > 1) { n = vec3f(0.0,0.499*extent.x/extent.y,signX); }
                    var den: f32 = dot(d,n);
                    var cut: f32 = (extent.x*0.5-dot(o,n))/(den+1e-8);
                    if (den < 0.0) { nearT = max(nearT,cut); } else { farT = min(farT,cut); }
                }
            }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}


fn sun() -> vec3f { return normalize(vec3f(0.347,0.437,1.0)); }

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
    // Bound the step by clearance and the steepest slip face. Close
    // to a crest, the hit tolerance keeps grazing rays from stalling.
    var d: f32 = 0.35;
    var last: f32 = 0.0;
    for (var k: i32 = 0; k < 512; k++) {
        if (eye.y+ray.y*d>6.93) { break; }
        d = min(d,min(38.0,limit));
        var p: vec3f = eye+ray*d;
        var h: f32 = p.y-floorAt(p.xz);
        if (h < 0.00119) {
            for (var i: i32 = 0; i < 7; i++) {
                var mid: f32 = (last+d)*0.5;
                var pos: vec3f = eye+ray*mid;
                if (pos.y > floorAt(pos.xz)) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= limit || d >= 38.0) { break; }
        last = d;
        d += max(0.004,h/(2.55+max(0.0,-ray.y)));
    }
    return 180.0;
}




// The near wall and the outer ejecta respond with opposite slopes.
fn impacts(q: vec2f, seed: f32) -> vec3f {
    var grid: vec2f = floor(q);
    var f: vec2f = fract(q)-vec2f(0.5);
    var jitter: vec2f = vec2f(hashCell(grid+vec2f(seed,0.0)),hashCell(grid+vec2f(0.0,seed)));
    var r: vec2f = f-0.227*(jitter-vec2f(0.5));
    var radius: f32 = 0.067+0.211*sq(jitter.x);
    var d: f32 = length(r)/radius;
    var edge: f32 = exp(-sq((d-1.0)*7.3));
    var bowl: f32 = 1.0-smoothstep(0.39,1.02,d);
    var slope: f32 = (0.071+bowl-edge*0.71)*dot(r,vec2f(0.413,0.891))/radius;
    var fade: f32 = 1.0-smoothstep(1.07,1.37,d);
    return vec3f(edge,bowl,slope)*fade;
}
fn kintsugiVoronoi(p: vec2f) -> vec2f {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var d1: f32 = 8.0;
    var d2: f32 = 8.0;
    var cid: f32 = 0.0;
    for (var y: i32 = -1; y <= 1; y++) {
        for (var x: i32 = -1; x <= 1; x++) {
            var g: vec2f = vec2f(f32(x), f32(y));
            var o: vec2f = vec2f(hashCell(i + g + vec2f(3.1, 7.7)), hashCell(i + g + vec2f(19.3, 11.9)));
            var r: vec2f = g + vec2f(0.16) + 0.68 * o - f;
            var d: f32 = dot(r, r);
            if (d < d1) {
                d2 = d1;
                d1 = d;
                cid = hashCell(i + g + vec2f(41.0, 13.0));
            } else if (d < d2) {
                d2 = d;
            }
        }
    }
    return vec2f(sqrt(d2) - sqrt(d1), cid);
}

fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var slope: vec2f = ray.xy / max(0.15, ray.z);
    var h: f32 = max(0.0, ray.y);
    var radius: f32 = length(ray - sun());
    var q: vec2f = vec2f(slope.x, 1.8 * slope.y) * 2.4 + vec2f(0.26 * cos(t), 0.19 * sin(t));
    var vapor: f32 = fbm(q + vec2f(fbm(q * 1.36) * 1.25));
    var edge: f32 = fbm(q * vec2f(2.6, 8.3) + vec2f(vapor * 1.54));
    var cloud: f32 = smoothstep(0.44, 0.80, vapor * 0.72 + edge * 0.34);

    var color: vec3f = mix(vec3f(0.002, 0.005, 0.021), vec3f(0.047, 0.111, 0.271), exp(-4.6 * h));
    color = mix(color, color * 0.38 + vec3f(0.039, 0.117, 0.429) * (0.23 + 0.56 * edge) * exp(-4.0 * radius), cloud * 0.78);

    var index: vec2f = vec2f(floor(382.0 * slope.x), floor(382.0 * slope.y));
    var seed: f32 = hashCell(index);
    var site: vec2f = fract(382.0 * slope) - vec2f(0.5);
    var star: f32 = smoothstep(0.984, 1.0, seed) * exp(-16.0 * dot(site, site));
    color += vec3f(0.58, 0.78, 1.08) * star * (0.68 + 0.32 * cos(t * 3.0 + seed * 93.0));

    var moon: vec3f = normalize(vec3f(0.397,0.509,1.0));
    var east: vec3f = normalize(vec3f(moon.z,0.0,-moon.x));
    var north: vec3f = cross(moon,east);
    var orbit: vec2f = vec2f(dot(ray,east),dot(ray,north))/0.161;
    var edgeD: f32 = length(orbit);
    if (edgeD < 1.35) {
        var heightD: f32 = sqrt(max(0.0, 1.0 - min(1.0, dot(orbit, orbit))));
        var moonN: vec3f = vec3f(orbit, heightD);
        var mariaNoise: f32 = fbm(orbit * 3.6 + vec2f(0.22 * heightD));
        var craters: f32 = fbm(orbit * 11.5 - vec2f(mariaNoise * 1.4));
        var coords: vec2f = orbit*1.031+vec2f(0.11,-0.177)*heightD;
        var scars: vec3f = impacts(coords*6.3,3.0)+0.54*impacts(coords*17.0,19.0)+0.37*impacts(coords*51.0,37.0);
        var dust: f32 = noise2(coords*151.0);
        var upland: f32 = fbm(coords*34.91+vec2f(0.73*craters));
        var mare: f32 = smoothstep(0.441,0.589,0.53*mariaNoise+0.311*craters+0.173*upland);
        var lamp: vec3f = normalize(vec3f(0.317,0.83,0.419));
        var incidence: f32 = smoothstep(-0.37,0.891,dot(moonN,lamp)+(dust-0.5)*0.11+0.217*scars.z);
        var crust: f32 = dot(scars,vec3f(0.33,-0.117,0.31))+0.13*dust+0.83*upland;
        var ejecta: f32 = max(0.0,sin(coords.x*31.0+upland*37.0))*smoothstep(0.571,0.721,craters);
        var low: vec3f = vec3f(0.491,0.089,0.041);
        var high: vec3f = vec3f(1.77,0.63,0.193);
        var moonCol: vec3f = mix(low,high,mare);
        moonCol *= max(0.017,0.339+crust+0.517*ejecta)*((0.133+1.511*incidence)*(0.41+0.63*smoothstep(-0.39,0.211,dot(lamp,moonN))));
        moonCol += vec3f(2.31,1.111,0.411)*exp(-55.0*abs(edgeD-0.983))*incidence;
        var moonMask: f32 = (1.0 - smoothstep(0.986, 1.002, edgeD)) * (1.0 - 0.10 * cloud);
        color = mix(color, moonCol, moonMask);
        color += vec3f(1.55, 0.58, 0.18) * 0.16 * exp(-7.5 * abs(edgeD - 1.0));
    }

    for (var j: i32 = 0;j<4;j++) {
        var u: f32 = f32(j);
        var base: f32 = 0.189-0.039*u;
        var x: f32 = (eye.x+slope.x*(92.0-13.0*u))*0.137+u*3.47;
        var ridge: f32 = base+0.029-0.051*abs(sin(x+0.31*sin(x*1.831+u)))+0.019*sin(x*1.113+0.371*u);
        var light: f32 = smoothstep(-0.73,0.96,cos(x)+0.931*cos(x*1.831+0.371*u));
        var sand: vec3f = mix(vec3f(0.002,0.004,0.039),vec3f(0.047,0.093,0.417),light);
        sand += vec3f(0.023,0.051,0.191)*exp(-abs(slope.y-ridge)*191.0);
        color = mix(color,sand,smoothstep(-0.0011,0.0011,ridge-slope.y));
    }
    return color;
}
fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {
    var d: vec2f = vec2f(0.081, 0.0);
    var baseN: vec3f = normalize(vec3f(floorAt(p.xz - d) - floorAt(p.xz + d), 0.162, floorAt(p.xz - d.yx) - floorAt(p.xz + d.yx)));
    var field: f32 = fbm(p.xz * 1.45);
    var ripPhase: f32 = p.x*47.91+p.z*21.13+0.73*sin(t)+1.491*field+9.31*sin(p.x*1.071+p.z*0.73);
    var ripWave: f32 = sin(ripPhase)*(1.0-smoothstep(7.0,17.0,p.z));
    var ripSlope: f32 = cos(ripPhase)*(1.0-smoothstep(7.0,17.0,p.z));
    var fine: f32 = fbm(p.xz * 14.2);
    var norm: vec3f = normalize(baseN + vec3f(ripSlope * 0.22, 0.0, ripSlope * 0.11));

    var sandLight: vec3f = normalize(vec3f(0.371,0.29,0.791));
    var light: f32 = sat(dot(norm,sandLight))*sunlit;
    var facing: f32 = sat(dot(baseN,sandLight)*1.31);
    var horizonSlope: f32 = -1.0;
    for (var j: i32 = 0;j<7;j++) {
        var i: f32 = f32(j);
        var stride: f32 = 0.173+0.101*i*i;
        var dune: f32 = floorAt(p.xz+stride*sandLight.xz);
        horizonSlope = max(horizonSlope,(dune-p.y)/stride);
    }
    var ambient: f32 = 1.0-smoothstep(0.21,0.61,horizonSlope);
    var crest: f32 = pow(sat(1.0-dot(baseN,-ray)),4.1);
    var glare: f32 = pow(max(0.0, dot(reflect(ray, norm), sun())), 18.0);
    var deepDune: vec3f = vec3f(0.006, 0.018, 0.105);
    var royalDune: vec3f = vec3f(0.038, 0.125, 0.520);
    var soil: vec3f = mix(deepDune, royalDune, sat(0.25 + 0.55 * smoothstep(0.24, 0.78, field) + 0.20 * ripWave));
    var col: vec3f = soil * (0.77 + 0.37 * fine * fine) * (0.39 + 1.37 * light) + vec3f(0.047,0.131,0.47) * glare * fine * sunlit;

    var band: f32 = 0.59+0.311*sin(0.571*p.x-0.29*p.z+1.49*baseN.z);
    col *= 0.871+1.13*facing;
    col += vec3f(0.061,0.091,0.361)*band*(0.537+0.477*ripWave)*(0.417+0.831*facing);
    col += (0.3+0.67*facing)*vec3f(0.071,0.147,0.63)*crest*(0.37+0.311*ripWave);
    col *= 0.91+0.411*ambient;
    col += vec3f(0.031,0.057,0.217)*(1.0-ambient)*crest;
    var riverPath: f32 = p.x - (1.311*sin(p.z*0.337+1.13)+2.53);
    var riverBand: f32 = exp(-sq(riverPath / 0.61));
    var dustNoise: f32 = noise2(p.xz * 18.5 + vec2f(0.35 * sin(t), -0.65 * cos(t)));
    var spark: f32 = pow(sat(noise2(p.xz * 42.0 + vec2f(dustNoise * 3.1, 0.45 * sin(t)))), 8.0);
    var coreDust: f32 = exp(-sq(riverPath / 0.291)) * (0.35 + 0.65 * dustNoise);
    col += vec3f(0.089, 0.419, 2.97) * riverBand * (0.053 * coreDust + 0.019 * spark);
    var baseShade: f32 = 0.0;
    var bounce: f32 = 0.0;
    for (var j: i32 = 192; j<222; j++) {
        var center: vec3f = textureLoad(poseTex,vec2i(0,j),0).xyz;
        var offset: vec2f = p.xz-center.xz;
        if (abs(offset.y)>2.91 || abs(offset.x)>2.81) { continue; }
        var span: f32 = textureLoad(poseTex,vec2i(1,j),0).w;
        var along: f32 = max(0.0,-dot(offset,vec2f(0.471,0.882)));
        var radial: f32 = length(offset+along*vec2f(0.471,0.882));
        baseShade = max(baseShade,exp(-sq(radial/(span+0.093+along*0.117))-sq(along*0.67)));
        bounce += exp(-dot(offset,offset)*2.71);
    }
    col += vec3f(0.079,0.037,0.017)*bounce;
    return col*(1.0-0.83*baseShade);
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
    var key: f32 = origin.w;

    var edge: vec3f = size - abs(q);
    var normal: vec3f = u.xyz * sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz * sign(q.y); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * sign(q.z); }
    if (key > 40.0) {
        var taperSlope: f32 = 0.499 * size.x / max(0.01, size.y);
        if (abs(q.x) >= abs(q.z)) {
            normal = normalize(u.xyz * sign(q.x) + v.xyz * taperSlope);
        } else {
            normal = normalize(w.xyz * sign(q.z) + v.xyz * taperSlope);
        }
    }

    var d: f32 = hit.x;
    var aa: f32 = max(0.001,d/max(151.0,uniforms.resolution.y));
    var tile: vec2f = vec2f(q.x+0.31*q.z,q.z+q.y)+vec2f(key*0.731,key*0.171);
    var warp: f32 = fbm(tile*2.8);
    var uv: vec2f = tile*1.391+vec2f(0.49*warp,-0.45*warp);
    var vor: vec2f = kintsugiVoronoi(uv);
    var grain: f32 = mix(noise2(tile*97.0),0.47,smoothstep(2.49,8.931,d));
    var fine: f32 = fbm(tile*7.17);
    if (key>40.0) {
        var facUV: vec2f = vec2f(q.x+q.z,q.y*0.97);
        var scar: f32 = fbm(facUV*6.7);
        var fVor: vec2f = kintsugiVoronoi(facUV*11.0+vec2f(1.79*scar));
        var fac: f32 = (fVor.y-0.5)*0.47+(scar-0.5)*1.23;
        var goldN: vec3f = normalize(normal+fac*u.xyz+w.xyz*(warp-0.5)*0.71+v.xyz*(fine-0.5)*0.71);
        var refl: vec3f = reflect(ray,goldN);
        var sunDir: vec3f = normalize(vec3f(0.017,0.317,-0.961));
        var spec: f32 = pow(sat(dot(refl,sunDir)),39.0);
        var broad: f32 = smoothstep(0.131,0.95,dot(goldN,sunDir));
        var stripe: f32 = sq(sat(1.0-abs(refl.x+0.37*refl.z)*2.471));
        var sheen: f32 = 0.16+0.81*sat(dot(normal,sunDir));
        var col: vec3f = mix(vec3f(0.011,0.003,0.001),vec3f(1.57,0.597,0.081),broad*sheen);
        col *= (0.67+0.51*sunlit)*(0.131+1.09*scar);
        col += vec3f(3.73,1.99,0.611)*(stripe*(0.29+fVor.y)*sheen+spec);
        var fill: f32 = sat(dot(goldN,normalize(vec3f(-0.761,0.317,-0.59))));
        var creased: f32 = sq(sat(0.317+1.11*scar+0.41*(fVor.y-0.53)));
        col += vec3f(0.331,0.117,0.049)*sq(fill)*creased*sat(-normal.x);
        col += vec3f(0.13,0.19,0.41)*sat(refl.y)*0.171;
        col *= 0.089+0.497*abs(normal.z);
        var seams: f32 = exp(-sq(fVor.x*15.0));
        var bruise: f32 = smoothstep(0.33,0.76,0.53*warp+0.47*scar);
        var streak: f32 = smoothstep(0.41,0.77,0.31*scar+0.69*fVor.y);
        col *= 0.231+0.931*bruise+0.431*streak;
        col *= (1.0-0.319*seams+0.731*(fVor.y-0.5));
        col += vec3f(0.611,0.331,0.113)*pow(sat(1.0-abs(dot(ray,normal))),3.7);
        var point: f32 = smoothstep(0.411,0.993,q.y/size.y);
        var rivermark: f32 = smoothstep(0.0,0.43,0.43+q.y/size.y+0.71*(scar-0.5));
        col *= 0.47+0.53*rivermark;
        col += vec3f(3.31,1.97,1.49)*point*point*sat(-normal.z);
        if (key>41.5) {
            var contact: f32 = smoothstep(-0.023,0.531,p.y-floorAt(p.xz));
            col = col*(0.23+0.77*contact)+vec3f(0.011,0.021,0.071)*(1.0-abs(normal.z));
        }
        return mix(col,vec3f(0.79,0.411,0.121)*sheen,smoothstep(11.0,29.0,d));
    }
    var fissure: f32 = 1.0-smoothstep(0.0,0.021+aa,vor.x);
    var secondary: f32 = 1.0-smoothstep(0.0,0.029+aa,kintsugiVoronoi(uv*3.1+vec2f(fine*0.713)).x);
    var metal: f32 = sat(fissure+0.319*secondary)*mix(0.173,0.931,grain)*exp(-0.0029*d*d);
    var calcite: f32 = smoothstep(0.667,0.763,0.43*fine+0.57*vor.y)*smoothstep(0.327,0.679,warp);
    var pyrite: f32 = smoothstep(0.819,0.94,grain)*0.49;
    var stone: vec3f = mix(vec3f(0.001,0.003,0.029),vec3f(0.011,0.091,0.797),sat(0.29+0.61*(vor.y-0.35)+1.41*(fine-0.421)));
    stone = mix(stone,vec3f(0.471,0.417,0.37)*(0.611+0.631*grain),calcite);
    stone *= 0.47+0.61*grain+0.39*warp;
    var stoneN: vec3f = normalize(normal+vec3f(grain-0.5,fine-0.5,warp-0.5)*0.311);
    var illum: f32 = 0.471+0.21*sunlit+0.43*sat(stoneN.y);
    var sheen: f32 = pow(sat(dot(reflect(ray,stoneN),sun())),7.0);
    var lateral: f32 = smoothstep(0.71,1.0,abs(dot(normal,u.xyz)));
    var fillet: f32 = exp(-sq(max(edge.y,edge.z)/(0.012+0.43*aa)));
    var rim: f32 = exp(-sq((q.y-size.y)/(0.013+0.39*aa)))*exp(-sq((q.z+size.z)/(0.027+0.39*aa)));
    var gold: vec3f = vec3f(2.311,1.119,0.191)*(0.23+grain*0.91+0.931*sheen*sunlit);
    var col: vec3f = stone*illum+vec3f(0.117,0.091,0.171)*sheen;
    col = mix(col,gold,sat(metal+pyrite*0.37));
    col += vec3f(0.931,0.671,0.411)*rim*(0.241+0.69*grain);
    col += vec3f(0.231,0.271,0.413)*fillet*0.391;
    col += vec3f(0.071,0.037,0.019)*lateral;
    var goldEdge: f32 = smoothstep(0.953,1.0,abs(q.x/size.x));
    lateral = max(lateral,goldEdge);
    var farStone: vec3f = mix(vec3f(0.02,0.061,0.197),vec3f(0.029,0.039,0.099),lateral);
    farStone += vec3f(0.211,0.117,0.047)*goldEdge*smoothstep(0.47,0.97,q.y/size.y);
    return mix(col,farStone,smoothstep(9.0,31.0,d));
}
fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, land: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.013*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(0.003,0.017,0.097)*(0.5+vapor),path);

    var fade: f32 = smoothstep(53.0,93.0,depth);
    if (land>0.0) { fade = smoothstep(28.0,37.0,depth); }
    if (fade > 0.0 && depth < 179.0) { color = mix(color,horizon(eye,ray,t)*(1.0-path)+path*vec3f(0.003,0.017,0.097)*(0.5+vapor),fade); }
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
    var land: f32 = 1.0-step(hit.x,landT);
    return vec4f(mist(eye,ray,color,depth,t,land),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
