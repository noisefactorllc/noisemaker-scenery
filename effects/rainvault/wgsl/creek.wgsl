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
    wind: f32,
    runnel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;
@group(0) @binding(5) var visibilityTex: texture_2d<f32>;
@group(0) @binding(6) var peakTex: texture_2d<f32>;
@group(0) @binding(7) var worldTex: texture_2d<f32>;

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
    return vec3f(0.791*(uniforms.travel-0.5),0.839+0.37*(uniforms.altitude-0.5),1.37*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*vec2f(textureDimensions(worldTex,0))/min(f32(textureDimensions(worldTex,0).y),f32(textureDimensions(worldTex,0).x)*1.24);
    var yz: vec2f = turn(vec2f(film.y,0.89),-(0.099+0.033*(uniforms.altitude-0.5)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.12*(uniforms.travel-0.5)-0.036);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn sun() -> vec3f { return normalize(vec3f(0.613,0.554,1.0)); }

// Clip the fitted river stones by bedding and oblique joint planes.
// The same cuts apply below the surface and in the canopy shadow pass.
fn joint(side: i32, seed: f32) -> vec4f {
    if (side==0) { return vec4f(0.28,1.0,0.17,0.74+0.18*seed); }
    if (side==1) { return vec4f(0.75,0.17,0.68,0.76+0.19*seed); }
    if (side==2) { return vec4f(-0.69,0.61,-0.51,0.92-0.13*seed); }
    return vec4f(0.38,0.53,-0.84,0.97-0.27*seed);
}
fn brokenStone(p: vec3f, d: vec3f, entry: f32, exitT: f32, seed: f32) -> vec2f {
    var slab: vec2f = vec2f(entry,exitT);
    for (var j: i32 = 0; j<4; j++) {
        var cut: vec4f = joint(j,seed);
        var delta: f32 = cut.w-dot(cut.xyz,p);
        var slope: f32 = dot(cut.xyz,d);
        if (abs(slope)<0.0000001) {
            if (delta<0.0) { return vec2f(1.0,-1.0); }
        } else if (slope<0.0) {
            slab.x = max(slab.x,delta/slope);
        } else {
            slab.y = min(slab.y,delta/slope);
        }
    }
    return slab;
}

fn trace(eye: vec3f, ray: vec3f, limit: f32, mask: vec2f) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = (2.0*step(vec3f(0.0),ray)-vec3f(1.0))/max(abs(ray),vec3f(0.0000001));
    var groups: u32 = u32(mask.x);
    var remaining: u32 = u32(mask.y);
    var baseIndex: i32 = 0;
    for (var stepId: i32 = 0; stepId<35; stepId++) {
        if (groups==0u) {
            if (remaining==0u) { break; }
            groups = remaining;
            remaining = 0u;
            baseIndex = 18;
        }
        var g: i32 = baseIndex + i32(bitcast<u32>(f32(groups & (~groups+1u)))>>23u)-127;
        groups = groups & (groups-1u);
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var t0g: vec3f = (lo.xyz-eye)*inv;
        var t1g: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(t0g,t1g);
        var exitT: vec3f = max(t0g,t1g);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(exitT.x,min(exitT.y,exitT.z))) { continue; }
        var activeSet: u32 = 4095u;
        if (mask.x!=262143.0 || mask.y!=131071.0) {
            var tile: vec2f = (ray.xy/ray.z)/vec2f(0.04,0.05)+vec2f(64.0,32.0);
            var row: i32 = 64*(1+g/8);
            var words: vec4f = textureLoad(visibilityTex,vec2i(tile)+vec2i(0,row),0);
            activeSet = (u32(words[(g/2)%4]) >> u32(12*(g%2))) & 4095u;
        }
        for (var bit: i32 = 0; bit<12; bit++) {
            if (activeSet==0u) { break; }
            var i: i32 = i32(lo.w)+i32(bitcast<u32>(f32(activeSet & (~activeSet+1u)))>>23u)-127;
            activeSet = activeSet & (activeSet-1u);
            var rel: vec3f = eye-textureLoad(poseTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,rel),dot(v.xyz,rel),dot(w.xyz,rel));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var extent: vec3f = vec3f(u.w,v.w,w.w);
            var a: vec3f = o/extent;
            var b: vec3f = d/extent;
            var scale: f32 = 1.0/dot(b,b);
            var mid: f32 = -dot(a,b)*scale;
            var foot: vec3f = a+b*mid;
            var r2: f32 = 1.0-dot(foot,foot);
            if (r2 <= 0.0) { continue; }
            var halfT: f32 = sqrt(r2*scale);
            var nearT: f32 = mid-halfT;
            var farT: f32 = mid+halfT;
            if (g>=18 && g<32 && nearT<best.x) {
                var slab: vec2f = brokenStone(foot,b,-halfT,halfT,fract(textureLoad(poseTex,vec2i(0,i),0).w));
                nearT = mid+slab.x;
                farT = mid+slab.y;
            }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}

fn channelAt(p: vec2f) -> vec4f {
    var grid: vec2f = clamp(p/0.033+vec2f(206.5,31.5),vec2f(0.0),vec2f(510.999,446.999));
    var i: vec2i = vec2i(grid);
    var f: vec2f = fract(grid);
    var a: vec4f = mix(textureLoad(landTex,i,0),textureLoad(landTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(landTex,i+vec2i(0,1),0),textureLoad(landTex,i+vec2i(1),0),f.x);
    return mix(a,b,f.y);
}
fn floorAt(p: vec2f) -> f32 { return channelAt(p).x; }

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn terrain(eye: vec3f, ray: vec3f, limit: f32, layer: i32) -> f32 {
    var gridOrigin: vec2f = eye.xz/0.033+vec2f(206.5,31.5);
    var velocity: vec2f = ray.xz/0.033;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    var bounds: vec2f = vec2f(510.997,446.997);
    if (min(gridOrigin.x,gridOrigin.y)<0.0 || gridOrigin.x>=bounds.x || gridOrigin.y>=bounds.y) { return 180.0; }
    var exitT: vec2f = (mix(vec2f(0.001),bounds,dir)-gridOrigin)*inv;
    var span: f32 = min(limit,min(exitT.x,exitT.y));
    var a: f32 = 0.0;
    if (layer==1 && eye.y>0.111) {
        if (ray.y>=0.0) { return 180.0; }
        a = (0.111-eye.y)/ray.y;
    }
    var coarseTo: f32 = 0.0;
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<974; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>2.11) { break; }
        var g: vec2f = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            if (a>=coarseTo-0.000001) {
                var block: vec2f = floor(g*0.03125);
                var edge: vec2f = ((block+dir)*32.0-gridOrigin)*inv;
                coarseTo = min(span,min(edge.x,edge.y));
                var upper: f32 = textureLoad(peakTex,vec2i(block)*4,0)[layer+2];
                if (min(h,eye.y+ray.y*coarseTo)>upper) {
                    a = max(a+0.00001,coarseTo);
                    continue;
                }
            }
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(tile),0)[layer];
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-gridOrigin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(cell);
        var j: vec2i = i+vec2i(1);
        var h00: f32 = textureLoad(landTex,i,0)[layer];
        var h10: f32 = textureLoad(landTex,vec2i(j.x,i.y),0)[layer];
        var h01: f32 = textureLoad(landTex,vec2i(i.x,j.y),0)[layer];
        var h11: f32 = textureLoad(landTex,j,0)[layer];
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = gridOrigin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}

fn shaft(p: vec3f) -> f32 {
    var at: vec2f = (p.xy-p.z*sun().xy/sun().z)/0.045333333+vec2f(287.5,220.0);
    var pos: vec2f = clamp(at,vec2f(0.0),vec2f(382.999,286.999));
    var i: vec2i = vec2i(floor(pos));
    var f: vec2f = fract(pos);
    var a: vec2f = textureLoad(solarTex,i,0).rg;
    var b: vec2f = textureLoad(solarTex,i+vec2i(1,0),0).rg;
    var c: vec2f = textureLoad(solarTex,i+vec2i(0,1),0).rg;
    var d: vec2f = textureLoad(solarTex,i+vec2i(1,1),0).rg;
    var lit: vec4f = vec4f(a.y,b.y,c.y,d.y)*smoothstep(vec4f(-0.04),vec4f(0.11),vec4f(p.z+0.083)-vec4f(a.x,b.x,c.x,d.x));
    var sunlit: f32 = mix(mix(lit.x,lit.y,f.x),mix(lit.z,lit.w,f.x),f.y);
    return mix(sunlit,0.22,smoothstep(0.0,16.0,length(pos-at)));
}

// A split runs with the grain, while moss and water respond to gravity.
fn weather(p: vec3f, n: vec3f, ray: vec3f, grain: f32, stain: f32, moss: f32, roughness: f32, bark: vec3f) -> vec3f {
    var glow: f32 = shaft(p);
    var incidence: f32 = max(0.0, dot(n, sun()));
    var fresnel: f32 = sq(1.0 - abs(dot(ray, n)));
    var glaze: f32 = sat(dot(reflect(ray, n), sun()));
    var wet: f32 = 1.0 - smoothstep(0.06, 0.46, p.y);

    // Plush backlit emerald-chartreuse Pacific rainforest moss thriving on upward-facing roots & stones
    var upBias: f32 = smoothstep(0.08, 0.76, n.y);
    var nap: f32 = sat(moss * (0.72 + 0.48 * upBias) + 0.46 * sq(grain) - wet * 0.52);
    var deepMoss: vec3f = vec3f(0.022, 0.068, 0.010);
    var sunlitMoss: vec3f = vec3f(0.279, 0.476, 0.035);
    var lichen: vec3f = mix(deepMoss, sunlitMoss, sat(sq(grain + 0.22) * (0.55 + 0.65 * glow)));
    var base: vec3f = mix(bark, lichen, nap);

    var sky: f32 = 0.075 + 0.44 * sat(n.y + 0.36);
    var indirect: f32 = 0.38 + 0.62 * stain;
    var coolMistLight: vec3f = vec3f(0.30, 0.49, 0.66) * sky * indirect;
    var warmSun: vec3f = vec3f(1.18, 0.86, 0.42);
    var light: vec3f = coolMistLight + warmSun * glow * (0.183 + 2.19 * incidence);

    var color: vec3f = base * light * (0.36 + grain * 1.15) * (1.0 - 0.38 * wet);
    // Warm sunlit velvet moss subsurface translucency along grazing rims
    color += vec3f(0.34, 0.54, 0.048) * nap * glow * fresnel * 0.78;
    var reflection: vec3f = vec3f(0.18, 0.35, 0.44) * sky + warmSun * glow * 0.84;
    color += reflection * fresnel * (0.028 + 0.34 * wet + 0.213 * nap);
    color += warmSun * (0.18 + glow) * pow(glaze, 22.0 + 93.0 * roughness) * (0.061 + 1.37 * wet);
    return color;
}

// Fine grain falls below a pixel at walking distance. Keep its average
// energy and evaluate the low frequencies that survive the footprint.
fn fineGrain(p: vec2f) -> f32 {
    var q: vec2f = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
    return 0.54*noise2(p)+0.27*noise2(q)+0.095;
}

fn redwood(p: vec3f, ray: vec3f, hit: vec3f) -> vec3f {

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

    var grad: vec3f = st/size;
    if (key>2.7) {
        for (var j: i32 = 0; j<4; j++) {
            var cut: vec4f = joint(j,fract(key));
            grad = mix(grad,cut.xyz/size,smoothstep(-0.11,-0.007,dot(st,cut.xyz)-cut.w));
        }
    }
    var normal: vec3f = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);

    var projected: vec2f = vec2f(q.x*0.83+q.z*0.52,q.y+key*4.81);
    if (key<1.0) {
        projected = vec2f(p.x-0.613*p.z+0.117*noise2(p.zy*vec2f(1.1,0.73)),0.57*p.y);
    } else if (key<2.7) {
        projected = vec2f(dot(p,vec3f(0.779,-0.477,0.32)),p.z+0.74*p.y);
        projected.x += 0.17*noise2(projected*vec2f(1.73,2.47));
    }
    if (key > 2.7) { projected = vec2f(q.x+q.z,q.y+0.744*q.z); }
    var stain: f32 = fbm(projected*vec2f(2.4,1.38));
    var knots: f32 = fbm(projected*vec2f(8.0,2.76)+vec2f(stain*1.36));
    var scale: vec2f = vec2f(72.0);
    if (key<1.0) { scale = vec2f(109.0,38.7); }
    var grain: f32 = fineGrain(projected*scale+vec2f(3.41*knots));
    var grooves: f32 = fbm(projected*vec2f(45.0,3.85)+vec2f(4.02*knots,0.47*stain));
    var ridge: f32 = smoothstep(0.27,0.68,grooves);
    var moss: f32 = smoothstep(0.56,0.79,stain+normal.y*0.29+grain*0.14-0.039*p.y);
    var wood: vec3f = mix(vec3f(0.007,0.002,0.001),vec3f(0.381,0.091,0.026),ridge*ridge);
    var bumpy: vec3f = normalize(normal+vec3f(0.22*(grain-0.5),0.31*(knots-0.5),0.0)+u.xyz*(grooves-0.5)*1.12);
    if (key > 2.7) {
        wood = mix(vec3f(0.052,0.073,0.067),vec3f(0.18,0.14,0.093),smoothstep(0.28,0.69,knots));
        moss *= smoothstep(0.03,0.25,p.y);
        var chips: vec2f = p.xy+vec2f(-0.72,0.63)*p.z;
        var fracture: f32 = fbm(chips*23.0);
        bumpy = normalize(normal+0.57*vec3f(grain-0.5,fracture-0.5,grooves-0.5));
    }
    // Split ridges catch a hairline of light. Pin the breakup to the
    // world rather than restarting the grain at each section of a root.
    var cut: vec2f = vec2f(p.x*0.78+p.z*0.61,p.y);
    cut.x += 0.071*noise2(p.xy*vec2f(3.7,1.1)+vec2f(p.z));
    var fissure: f32 = noise2(cut*vec2f(17.0,1.9)+vec2f(stain*2.1));
    var fiber: f32 = noise2(cut*vec2f(174.0,9.7)+vec2f(7.0*fissure,0.0));
    var pore: vec2f = (p.xy+p.z*vec2f(0.64,0.23))*214.0;
    if (key<1.0) { pore = projected*vec2f(213.0,109.1)+vec2f(4.6*knots,3.73*stain); }
    var pits: f32 = noise2(pore);
    var patina: f32 = smoothstep(0.36,0.71,grain+0.32*(pits-0.5));
    var col: vec3f = weather(p,bumpy,ray,grain,stain,moss,knots,wood);
    col *= 0.43+0.77*patina+0.36*pits;
    if (key<1.0) {
        var fold: f32 = fbm(projected*vec2f(6.36,1.18)+vec2f(0.613*stain));
        var flake: f32 = smoothstep(0.14,0.48,fissure);
        var cedar: vec3f = vec3f(0.213,0.069,0.023)*sq(0.24+fold)*flake*(0.37+grain);
        col = col*(0.47+0.63*flake)+cedar*(1.0-moss)*(0.47+0.81*max(0.0,normal.x))*(0.56+0.97*sq(patina));
    }
    var glancing: f32 = sq(sat(dot(bumpy,sun())+0.37));
    if (key < 2.7) {
        var seam: f32 = smoothstep(0.49,0.89,fiber)*sq(ridge);
        col *= 0.48+0.751*fiber;
        col += vec3f(0.71,0.19,0.039)*seam*(0.13+glancing)*(0.27+0.91*grain);
        col *= 0.56+0.86*smoothstep(0.18,0.59,fissure);
        col += vec3f(0.32,0.089,0.012)*sq(fissure)*sq(fiber)*patina;
        col += vec3f(0.297,0.41,0.019)*moss*patina*max(0.0,normal.y+0.16)*pits;
    } else {
        var sheen: f32 = pow(sat(dot(bumpy,normalize(sun()-ray+vec3f(0.0,0.036,0.0)))),26.0);
        col += vec3f(0.37,0.36,0.26)*sheen*sq(pits);
    }
    return col;
}

fn mossyBank(p: vec3f, ray: vec3f) -> vec3f {
    var stepX: vec2f = vec2f(0.024,0.0);
    var n: vec3f = normalize(vec3f(floorAt(p.xz-stepX)-floorAt(p.xz+stepX),0.048,floorAt(p.xz-stepX.yx)-floorAt(p.xz+stepX.yx)));
    var clump: f32 = fbm(p.xz*6.2);
    var root: vec2f = p.xz+p.y*vec2f(-0.91,-0.51);
    var tuft: f32 = noise2(root*141.0);
    var grain: f32 = 0.62*fineGrain(root*77.0+vec2f(clump*1.71))+0.38*tuft;
    var soil: f32 = noise2(root*33.0);
    var down: vec3f = normalize(n+vec3f(0.81*(grain-0.5),0.0,0.67*(soil-0.5)));
    var moss: f32 = smoothstep(0.37,0.699,clump+0.113*n.y);
    var earth: vec3f = vec3f(0.104,0.047,0.021)*sq(0.36+clump);
    var flock: f32 = noise2(p.yz*vec2f(179.1,81.3)+vec2f(11.31*p.x));
    var base: vec3f = weather(p,down,ray,grain,clump,moss,0.59,earth);
    base += vec3f(0.071,0.131,0.008)*moss*smoothstep(0.59,0.91,tuft)*sat(0.47+down.y);
    return base*(0.069+0.81*tuft*soil+0.091*grain+0.38*flock);
}

// Reproject successive stands beyond the near ray bounds. The stream mouth
// stays clear of the last trees, leaving a shaft of cool skylight.

fn backscatter(p: vec3f, ray: vec3f, hit: vec3f) -> vec3f {
    // The rough stream reflects the broad bands of the trunk and the
    // backlit moss. Resolve the water surface ripples at full resolution.
    var root: vec4f = textureLoad(poseTex,vec2i(0,i32(hit.y)),0);
    var vertical: f32 = noise2(vec2f(5.4*p.x+2.7*p.z,0.68*p.y));
    var moss: f32 = sat(1.0-0.61*p.y)*smoothstep(0.31,0.71,vertical);
    var base: vec3f = mix(vec3f(0.077,0.033,0.011),vec3f(0.17,0.26,0.013),moss);
    if (root.w > 2.7) { base = vec3f(0.042,0.047,0.033); }
    var dapple: f32 = shaft(p);
    var azimuth: f32 = max(0.0,dot(ray,sun()));
    return base*(0.16+dapple*sq(0.42+vertical))+vec3f(0.45,0.32,0.14)*dapple*pow(azimuth,13.0);
}

// Advect periodic wave trains downstream and refract them around the shoals.
fn creek(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var bottom: f32 = floorAt(p.xz);
    var gravel: f32 = noise2(p.xz * 11.5);
    var riffle: f32 = smoothstep(-0.08, 0.058, bottom);
    var v: vec2f = p.xz;
    var phase: f32 = 2.0 * t;
    var bend: f32 = fbm(v * vec2f(3.71, 1.36) + vec2f(cos(t), sin(t)) * 0.34);
    var wave: f32 = sin(21.4 * v.y + 4.9 * v.x + 13.0 * bend + 6.0 * gravel + 3.0 * phase);
    var fine: f32 = cos(74.0 * v.y - 13.9 * v.x + 12.0 * gravel + 5.0 * phase);
    var crossFlow: f32 = sin(32.4 * v.x + 9.24 * v.y + 11.0 * bend + phase);
    var rough: f32 = 0.26 + 0.73 * riffle;
    var dx: vec2f = vec2f(0.021,0.0);
    var up: vec3f = normalize(vec3f(channelAt(v-dx).y-channelAt(v+dx).y+0.00068*crossFlow*rough,0.042,
                              channelAt(v-dx.yx).y-channelAt(v+dx.yx).y+0.00088*fine*rough));

    var bounce: vec3f = reflect(ray, up);
    bounce.y = max(0.003, bounce.y);
    bounce = normalize(bounce);
    var wall: f32 = terrain(p,bounce,18.0,0);
    var hit: vec3f = trace(p, bounce, min(32.0,wall), vec2f(262143.0, 131071.0));
    var refl: vec3f = vec3f(0.061,0.123,0.099);
    var toward: f32 = abs(bounce.x - 0.36 + 0.32*(bend-0.5));
    var glitter: f32 = exp(-7.5 * toward) * sq(0.54 + 0.36 * wave + 0.39*(gravel-0.43));
    if (hit.y > -0.5) {
        var rp: vec3f = p + bounce * hit.x;
        if (hit.x<8.0) {
            var nearCol: vec3f = redwood(rp,bounce,hit);
            refl = mix(nearCol,backscatter(rp,bounce,hit),smoothstep(4.1,8.0,hit.x));
        } else {
            refl = backscatter(rp,bounce,hit);
        }
        refl = mix(refl,vec3f(0.09,0.17,0.191),1.0-exp(-0.048*hit.x));
    } else if (wall<18.0) {
        refl = mossyBank(p+bounce*wall,bounce);
    } else {
        refl += vec3f(1.17, 1.05, 0.79) * glitter;
    }

    var fresnel: f32 = 0.077 + 0.714 * pow(max(0.0, 1.0 + ray.y), 3.0);
    var mu: f32 = sat(-dot(ray,up));
    var refracted: vec3f = 0.749*ray+(0.749*mu-sqrt(0.439+0.561*mu*mu))*up;
    var depth: f32 = min(0.68,terrain(p,refracted,0.68,0));
    var st: vec3f = trace(p,refracted,depth,vec2f(262143.0,131071.0));
    var q: vec3f = p+refracted*st.x;
    var uv: vec2f = q.xz;
    var sl: vec2f = vec2f(0.027,0.0);
    var slopeX: f32 = floorAt(uv-sl)-floorAt(uv+sl);
    var slopeZ: f32 = floorAt(uv-sl.yx)-floorAt(uv+sl.yx);
    var stoneN: vec3f = normalize(vec3f(slopeX,0.054,slopeZ));
    var pebbles: f32 = 0.18+0.37*noise2(uv*15.0+vec2f(0.58*gravel))+0.47*sat(dot(stoneN,sun()));
    var stoneVar: f32 = noise2(uv * 32.0);
    // Warm sunlit emerald-amber translucent stream bed showing smooth wet river cobbles
    var bed: vec3f = mix(vec3f(0.012, 0.056, 0.048), vec3f(0.36, 0.237, 0.091), sq(pebbles) * (0.55 + 0.45 * stoneVar));
    if (st.y>=0.0) {
        bed = redwood(q,refracted,st)*vec3f(0.69,0.84,0.67);
    }
    // Estimate the solar ray footprint on the bed from the local wave
    // curvature. Crests focus light, while troughs spread it out.
    var ds: vec2f = vec2f(0.051,0.0);
    var at: vec2f = uv+st.x*sun().xz;
    var h0: f32 = channelAt(at).y;
    var xx: f32 = channelAt(at+ds).y+channelAt(at-ds).y-2.0*h0;
    var zz: f32 = channelAt(at+ds.yx).y+channelAt(at-ds.yx).y-2.0*h0;
    var xz: f32 = channelAt(at+ds+ds.yx).y-channelAt(at+ds-ds.yx).y
             -channelAt(at-ds+ds.yx).y+channelAt(at-ds-ds.yx).y;
    var path: f32 = 371.0*st.x;
    var area: f32 = (1.0+xx*path)*(1.0+zz*path)-sq(0.25*xz*path);
    var caustic: f32 = min(1.7,0.37/(0.19+abs(area)))*(0.31+shaft(q));
    bed += vec3f(0.21, 0.153, 0.051) * caustic * (0.45 + 0.55 * gravel);
    bed = mix(bed,vec3f(0.003,0.071,0.067),1.0-exp(-2.71*st.x));
    return mix(bed,refl,fresnel);
}

// Use a real receiver from the primary pass, including its lens ray.
// Film coordinates use the full camera aspect even at odd resolutions.
fn draw(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var px: vec2i = clamp(vec2i(uv*vec2f(size)),vec2i(0),size-vec2i(1));
    var d: f32 = -textureLoad(worldTex,px,0).w;
    if (d<=0.0) { return vec4f(0.0); }
    var lens: vec2f = (vec2f(px)+vec2f(0.5))/vec2f(size);
    var ray: vec3f = viewRay(lens);
    var p: vec3f = camera()+d*ray;
    return vec4f(creek(p,ray,6.28318530718*fract(uniforms.time)),d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
