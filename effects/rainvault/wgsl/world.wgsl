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
    return vec3f(0.96*(uniforms.travel-0.5),0.575+0.28*(uniforms.altitude-0.5),1.7*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var yz: vec2f = turn(vec2f(film.y,1.02),-(0.156+0.03*(uniforms.altitude-0.5)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.13*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn sun() -> vec3f { return normalize(vec3f(0.613,0.554,1.0)); }

fn candidates(ray: vec3f) -> vec2f {
    if (ray.z <= 0.001) { return vec2f(262143.0,131071.0); }
    var coord: vec2f = (ray.xy/ray.z)/vec2f(0.04,0.05)+vec2f(64.0,32.0);
    if (coord.x < 0.0 || coord.y < 0.0 || coord.x >= 128.0 || coord.y >= 64.0) {
        return vec2f(262143.0,131071.0);
    }
    return textureLoad(visibilityTex,vec2i(coord),0).xy;
}
fn trace(eye: vec3f, ray: vec3f, limit: f32, mask: vec2f) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 35; g++) {
        if (g < 18) {
            if ((u32(mask.x) & (1u << u32(g))) == 0u) { continue; }
        } else {
            if ((u32(mask.y) & (1u << u32(g-18))) == 0u) { continue; }
        }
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
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}

fn floorAt(p: vec2f) -> f32 {
    var pixel: vec2f = clamp(p/0.033+vec2f(206.5,31.5),vec2f(0.0),vec2f(510.999,446.999));
    var i: vec2i = vec2i(floor(pixel));
    var f: vec2f = fract(pixel);
    return mix(mix(textureLoad(landTex,i,0).r,textureLoad(landTex,i+vec2i(1,0),0).r,f.x),
               mix(textureLoad(landTex,i+vec2i(0,1),0).r,textureLoad(landTex,i+vec2i(1,1),0).r,f.x),f.y);
}

fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var d: f32 = 0.15;
    var last: f32 = 0.0;
    for (var k: i32 = 0; k < 72; k++) {
        d = min(d,min(13.5,limit));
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
        if (d >= limit || d >= 13.5) { break; }
        last = d;
        d += max(0.019+d*0.049,h*0.52);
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
    var incidence: f32 = max(0.0,dot(n,sun()));
    var fresnel: f32 = sq(1.0-abs(dot(ray,n)));
    var glaze: f32 = sat(dot(reflect(ray,n),sun()));
    var wet: f32 = 1.0-smoothstep(0.08,0.42,p.y);
    var nap: f32 = sat(moss+0.58*sq(grain)-wet*0.61);
    var lichen: vec3f = mix(vec3f(0.027,0.041,0.005),vec3f(0.35,0.49,0.016),sq(grain+0.18));
    var base: vec3f = mix(bark,lichen,nap);
    var sky: f32 = 0.062+0.41*sat(n.y+0.38);
    var indirect: f32 = 0.34+0.61*stain;
    var light: vec3f = vec3f(0.34,0.47,0.63)*sky*indirect;
    var gold: vec3f = vec3f(1.0,0.72,0.32);
    light += gold*glow*(0.36+3.56*incidence);
    var color: vec3f = base*light*(0.31+grain*1.19)*(1.0-0.41*wet);
    var reflection: vec3f = vec3f(0.17,0.32,0.38)*sky+gold*glow*0.76;
    color += reflection*fresnel*(0.045+0.41*wet+0.46*nap);
    color += gold*(0.31+glow)*pow(glaze,22.0+91.0*roughness)*(0.18+1.56*wet);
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
    var normal: vec3f = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);

    var projected: vec2f = vec2f(q.x*0.83+q.z*0.52,q.y+key*4.81);
    if (key > 2.7) { projected = vec2f(q.x+q.z,q.y+0.744*q.z); }
    var stain: f32 = fbm(projected*vec2f(2.4,1.38));
    var knots: f32 = fbm(projected*vec2f(8.0,2.76)+vec2f(stain*1.36));
    var grain: f32 = fineGrain(projected*72.0+vec2f(3.41*knots));
    var grooves: f32 = fbm(projected*vec2f(45.0,3.85)+vec2f(4.02*knots,0.47*stain));
    var ridge: f32 = smoothstep(0.27,0.68,grooves);
    var moss: f32 = smoothstep(0.56,0.79,stain+normal.y*0.22+grain*0.14-0.058*p.y);
    var wood: vec3f = mix(vec3f(0.007,0.002,0.001),vec3f(0.46,0.116,0.029),ridge*ridge);
    var bumpy: vec3f = normalize(normal+vec3f(0.22*(grain-0.5),0.31*(knots-0.5),0.0)+u.xyz*(grooves-0.5)*1.12);
    if (key > 2.7) {
        wood = mix(vec3f(0.052,0.073,0.067),vec3f(0.27,0.23,0.17),smoothstep(0.28,0.69,knots));
        moss *= smoothstep(0.03,0.25,p.y);
        bumpy = normalize(normal+0.29*vec3f(grain-0.5,knots-0.5,grooves-0.5));
    }
    // Split ridges catch a hairline of light. Pin the breakup to the
    // world rather than restarting the grain at each section of a root.
    var cut: vec2f = vec2f(p.x*0.78+p.z*0.61,p.y);
    cut.x += 0.071*noise2(p.xy*vec2f(3.7,1.1)+vec2f(p.z));
    var fissure: f32 = noise2(cut*vec2f(17.0,1.9)+vec2f(stain*2.1));
    var fiber: f32 = noise2(cut*vec2f(174.0,9.7)+vec2f(7.0*fissure,0.0));
    var pits: f32 = noise2((p.xy+p.z*vec2f(0.64,0.23))*214.0);
    var patina: f32 = smoothstep(0.36,0.71,grain+0.32*(pits-0.5));
    var col: vec3f = weather(p,bumpy,ray,grain,stain,moss,knots,wood);
    col *= 0.43+0.77*patina+0.36*pits;
    var glancing: f32 = sq(sat(dot(bumpy,sun())+0.37));
    if (key < 2.7) {
        var seam: f32 = smoothstep(0.49,0.89,fiber)*sq(ridge);
        col *= 0.58+0.75*fiber;
        col += vec3f(0.87,0.24,0.047)*seam*(0.13+glancing)*(0.27+0.91*grain);
        col *= 0.56+0.86*smoothstep(0.18,0.59,fissure);
        col += vec3f(0.32,0.089,0.012)*sq(fissure)*sq(fiber)*patina;
        col += vec3f(0.29,0.39,0.015)*moss*patina*max(0.0,normal.y+0.16)*pits;
    } else {
        var sheen: f32 = pow(sat(dot(bumpy,normalize(sun()-ray+vec3f(0.0,0.036,0.0)))),26.0);
        col += vec3f(0.73,0.69,0.53)*sheen*sq(pits);
    }
    return col;
}

fn mossyBank(p: vec3f, ray: vec3f) -> vec3f {
    var stepX: vec2f = vec2f(0.024,0.0);
    var n: vec3f = normalize(vec3f(floorAt(p.xz-stepX)-floorAt(p.xz+stepX),0.048,floorAt(p.xz-stepX.yx)-floorAt(p.xz+stepX.yx)));
    var clump: f32 = fbm(p.xz*6.2);
    var grain: f32 = fineGrain(p.xz*73.0+vec2f(clump*1.71));
    var moss: f32 = smoothstep(0.27,0.68,clump+0.21*n.y);
    var earth: vec3f = vec3f(0.104,0.047,0.021)*sq(0.36+clump);
    return weather(p,n,ray,grain,clump,moss,0.59,earth);
}

// Reproject successive stands beyond the near ray bounds. The stream mouth
// stays clear of the last trees, leaving a shaft of cool skylight.
fn valley(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var uv: vec2f = ray.xy/max(0.16,ray.z);
    var opening: f32 = exp(-sq(9.0*(uv.x-0.396))-sq(4.8*(uv.y-0.11)));
    var sunD: f32 = length(ray-sun());
    var col: vec3f = vec3f(0.42,0.61,0.69)+vec3f(3.54,2.84,2.41)*opening;
    col += vec3f(2.7,1.81,1.08)*exp(-4.4*sunD);
    for (var k: i32 = 0; k < 7; k++) {
        var f: f32 = f32(k);
        var z: f32 = 66.2-8.4*f;
        var p: vec2f = eye.xy+uv*(z-eye.z);
        var x: f32 = p.x*0.31+2.1*f;
        var axis: f32 = x+0.082*p.y*sin(f+1.47)+0.025*noise2(p*vec2f(1.4,0.53));
        var id: f32 = floor(axis);
        var seed: f32 = hashCell(vec2f(id,f));
        var width: f32 = 0.028+0.101*seed;
        var dist: f32 = abs(fract(axis)-0.17-0.63*seed);
        var branch: f32 = noise2(p*vec2f(0.31,0.59)+vec2f(f));
        var spray: f32 = noise2(p*vec2f(1.75,3.12)+vec2f(sin(t)*0.17*uniforms.wind));
        var leaf: f32 = noise2(p*vec2f(8.4,10.4));
        var bed: f32 = 0.8+0.161*abs(p.x-0.34*z)+1.33*spray;
        var edge: f32 = smoothstep(bed,bed+0.16,p.y);
        var cover: f32 = 1.0-smoothstep(width-0.005,width+0.005,dist);
        var canopy: f32 = smoothstep(0.84,0.94,0.62*branch+0.43*spray+0.34*leaf);
        var shade: f32 = max(1.0-edge,max(cover,canopy));
        var bark: vec3f = mix(vec3f(0.019,0.047,0.039),vec3f(0.17,0.34,0.39),1.0-f*0.157);
        bark *= 0.74+0.66*leaf;
        bark += vec3f(0.21,0.31,0.031)*canopy*sq(leaf)*exp(-sunD*2.1);
        bark += vec3f(0.69,0.58,0.32)*exp(-9.0*sunD)*spray;
        col = mix(col,bark,shade*(0.39+f*0.097)*(1.0-0.89*opening));
    }
    return col;
}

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
fn creek(p: vec3f, ray: vec3f, t: f32, level: f32) -> vec3f {
    var bottom: f32 = floorAt(p.xz);
    var gravel: f32 = noise2(p.xz*11.0);
    var riffle: f32 = smoothstep(-0.08,0.057,bottom);
    var v: vec2f = p.xz;
    var phase: f32 = 2.0*t;
    var bend: f32 = fbm(v*vec2f(3.71,1.36)+vec2f(cos(t),sin(t))*0.34);
    var wave: f32 = sin(29.4*v.y+4.9*v.x+15.0*bend+3.0*phase);
    var fine: f32 = cos(74.0*v.y-13.9*v.x+12.0*gravel+5.0*phase);
    var crossFlow: f32 = sin(32.4*v.x+9.24*v.y+11.0*bend+phase);
    var rough: f32 = 0.46+0.66*riffle;
    var up: vec3f = normalize(vec3f(0.036*crossFlow*rough,1.0,(0.037*wave+0.036*fine+0.018*crossFlow)*rough));
    var bounce: vec3f = reflect(ray,up);
    bounce.y = max(0.003,bounce.y);
    bounce = normalize(bounce);
    var hit: vec3f = trace(p,bounce,32.0,vec2f(262143.0,131071.0));
    var refl: vec3f = vec3f(0.114,0.25,0.21);
    var toward: f32 = abs(bounce.x-0.364);
    var glitter: f32 = exp(-8.1*toward)*sq(0.62+0.42*wave);
    if (hit.y > -0.5) {
        var rp: vec3f = p+bounce*hit.x;
        refl = mix(backscatter(rp,bounce,hit),refl,1.0-exp(-0.067*hit.x));
    } else {
        refl += vec3f(1.07,0.81,0.37)*glitter;
    }
    var fresnel: f32 = 0.087+0.76*pow(max(0.0,1.0+ray.y),3.2);
    var uv: vec2f = p.xz+up.xz*0.22;
    var pebbles: f32 = noise2(uv*14.5+vec2f(0.61*gravel));
    var bed: vec3f = mix(vec3f(0.003,0.027,0.031),vec3f(0.47,0.25,0.061),sq(pebbles)*gravel);
    var caustic: f32 = exp(-7.4*abs(wave+0.43*fine));
    bed += vec3f(0.16,0.21,0.076)*caustic*gravel;
    var glints: f32 = noise2(v*vec2f(81.0,143.0)+vec2f(wave+sin(t),fine));
    var glare: f32 = sq(sq(sat(0.09+0.37*wave+0.42*fine+0.64*(glints-0.4))));
    var water: vec3f = mix(bed,refl,fresnel)+vec3f(3.4,2.1,0.88)*glare*(0.066+1.93*glitter);
    var foam: f32 = exp(-31.0*abs(level-bottom))*smoothstep(0.45,0.81,gravel+0.18*fine);
    return water+vec3f(0.38,0.51,0.52)*foam;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var level: f32 = 0.082*uniforms.runnel;
    var waterT: f32 = min(54.0,(eye.y-level)/max(0.00001,-ray.y));
    var hit: vec3f = trace(eye,ray,waterT,candidates(ray));
    var landT: f32 = terrain(eye,ray,hit.x);
    var depth: f32 = min(hit.x,landT);
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (landT < hit.x) {
        color = mossyBank(p,ray);
    } else if (hit.y >= 0.0) {
        color = redwood(p,ray,hit);
    } else if (waterT < 54.0) {
        color = creek(p,ray,t,level);
    } else {
        color = valley(eye,ray,t);
    }
    return vec4f(color,depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
