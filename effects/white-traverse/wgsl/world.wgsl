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


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 11; g++) {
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
            // Analytic tapered icicle, apex at the lower end.
            var a: vec3f = o/extent;
            var b: vec3f = d/extent;
            var radius: f32 = 0.5+0.5*a.y;
            var aa: f32 = dot(b.xz,b.xz)-0.25*b.y*b.y;
            var ab: f32 = dot(a.xz,b.xz)-radius*0.5*b.y;
            var det: f32 = ab*ab-aa*(dot(a.xz,a.xz)-radius*radius);
            if (det < 0.0 || aa < 0.00001) { continue; }
            var nearT: f32 = (-ab-sqrt(det))/aa;
            var farT: f32 = nearT+2.0*sqrt(det)/aa;
            if (abs(a.y+nearT*b.y) > 1.0) { continue; }
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(0.21,0.29,1.0)); }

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


fn vault(p: vec3f) -> f32 {
    var x: f32 = p.x;
    var z: f32 = p.z;
    var edge: f32 = z-8.24-1.83*cos(x*0.71);
    var shell: f32 = 3.96+uniforms.arc*0.91-0.064*sq(x-1.71)+0.28*sin(z*1.69)-p.y;
    var waves: f32 = sin(2.29*x+1.83*z+0.49*sin(4.2*x-z)+0.41*sin(3.0*z))+0.56*cos(3.81*z-2.13*x);
    return max(edge-0.54*waves,shell+0.24*waves);
}

fn glaze(p: vec3f, ray: vec3f) -> vec3f {
    var d: vec2f = vec2f(0.016,0.0);
    var uv: vec2f = vec2f(p.x+p.y*0.61,p.z+0.48*p.y);
    var frost: f32 = fbm(uv*3.1);
    var grad: vec3f = vec3f(vault(p+d.xyy),vault(p+d.yxy),vault(p+d.yyx))-vec3f(vault(p));
    var norm: vec3f = normalize(grad+vec3f(0.003*frost,0.0,0.004*noise2(uv*14.0)));
    var edge: f32 = sq(1.0-abs(dot(norm,ray)));
    var creases: f32 = abs(fbm(uv*vec2f(0.81,3.2))-0.48);
    var caustic: f32 = exp(-44.0*creases);
    var glitter: f32 = pow(sat(dot(reflect(ray,norm),sun())),14.0);
    var through: f32 = sat(0.15*p.z+0.54*norm.x+0.41*frost-0.51);
    var col: vec3f = mix(vec3f(0.001,0.021,0.059),vec3f(0.004,0.71,0.94),through*through);
    return col*(0.16+1.17*frost)+vec3f(0.19,0.67,0.98)*(0.37*caustic+0.76*edge)*frost+vec3f(2.11,1.86,1.56)*glitter;
}
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {

    var dir: vec2f = ray.xy/max(0.12,ray.z);
    var cloudUV: vec2f = dir*vec2f(3.2,9.0)+0.29*vec2f(sin(t),cos(t));
    var vapor: f32 = fbm(cloudUV);
    var high: vec3f = vec3f(0.036,0.081,0.19);
    var low: vec3f = vec3f(0.92,0.63,0.39);
    var sky: vec3f = mix(high,low,exp(-4.7*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    var glare: f32 = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (var k: i32 = 0; k < 4; k++) {
        var f: f32 = f32(k);
        var farZ: f32 = 141.0-27.0*f;
        var a: vec2f = (eye.xy+dir*(farZ-eye.z))/farZ;
        var x: f32 = a.x*(4.1-f*0.44)+61.71*f;
        var peak: f32 = fbm(vec2f(x,8.23+f));
        var h: f32 = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(0.81);
        var below: f32 = h-a.y;
        if (below > 0.0) {
            var crag: f32 = fbm(vec2f(4.1*x,21.0*below+3.0*peak));
            var stone: f32 = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3f(0.17,0.29,0.47)*stone,low,0.17+(3.0-f)*0.116);

            sky += vec3f(1.1,1.24,1.41)*smoothstep(0.47,0.79,crag-1.13*below)*stone;
        }
    }
    return sky;
}

fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {

    var d: vec2f = vec2f(0.081,0.0);
    var norm: vec3f = normalize(vec3f(floorAt(p.xz-d)-floorAt(p.xz+d),0.162,floorAt(p.xz-d.yx)-floorAt(p.xz+d.yx)));
    var snow: f32 = fbm(p.xz*vec2f(1.2,19.0)+vec2f(sin(t),cos(t))*uniforms.drift);
    var fine: f32 = 0.53*fbm(p.xz*13.9)+0.47*snow;
    var field: f32 = fbm(p.xz*1.86);
    var light: f32 = max(0.0,dot(norm,sun()))*sunlit;
    var glare: f32 = pow(max(0.0,dot(reflect(ray,norm),sun())),14.0);
    var soil: vec3f = mix(vec3f(0.011,0.137,0.29),vec3f(0.84,1.22,1.44),smoothstep(0.29,0.76,field));
    return soil*(0.3+1.8*fine*fine)*(0.24+1.22*light)+vec3f(0.81,1.32,1.97)*glare*fine*sunlit;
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

    var edge: vec3f = size-abs(q);
    var normal: vec3f = u.xyz*sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz*sign(q.y); }
    if (edge.z < min(edge.x,edge.y)) { normal = w.xyz*sign(q.z); }

    var cut: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    var tip: f32 = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }


    var ice: vec3f = normalize(st.x*u.xyz+st.z*w.xyz-v.xyz*0.05);
    var light: f32 = pow(abs(dot(ray,ice)),6.0);
    return vec3f(0.24,0.54,0.91)*light+vec3f(2.24,1.61,0.89)*(0.31+0.69*noise2(p.xy*54.0))*sq(1.0-light);

}

fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.017*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(0.41,0.54,0.81)*(0.5+vapor),path);

    return color;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var hit: vec3f = trace(eye,ray,180.0);
    var landT: f32 = terrain(eye,ray,hit.x);
    var depth: f32 = min(hit.x,landT);
    var previous: f32 = 0.0;
    var d: f32 = 0.08;
    for (var i: i32 = 0; i < 88; i++) {
        if (d >= depth || d > 17.0) { break; }
        var shell: f32 = vault(eye+ray*d);
        if (shell < 0.001) {
            var a: f32 = previous;
            var b: f32 = d;
            for (var j: i32 = 0; j < 9; j++) {
                var m: f32 = 0.5*(a+b);
                if (vault(eye+ray*m) > 0.0) { a = m; } else { b = m; }
            }
            depth = b;
            break;
        }
        previous = d;
        d += max(0.081+0.004*d,shell*0.41);
    }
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
