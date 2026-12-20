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
    curl: f32,
    pulse: f32,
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
    return vec3f(0.69*sin(phase*2.0)+0.91*(uniforms.travel-0.5),0.57+0.67*uniforms.altitude,1.16*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.038*cos(phase*2.0));
    var yz: vec2f = turn(vec2f(film.y,0.76),-(0.184+0.079*sin(phase)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.21*cos(phase*2.0+1.11)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 14; g++) {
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
fn sun() -> vec3f { return normalize(vec3f(0.036,0.12,1.0)); }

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


fn grotto(p: vec3f) -> f32 {
    var u: f32 = p.z*0.1745329252+6.28318531*fract(uniforms.time);
    var q: vec2f = vec2f(p.x-0.76*sin(u*2.0),p.y-0.87);
    var arch: f32 = length(q*vec2f(0.78,1.0));
    var flute: f32 = 0.39*cos(q.x*2.14+5.0*u)+0.21*sin(2.84*q.y-9.0*u);
    return 4.01+flute+0.76*cos(u*6.0)-arch;
}

fn vaultLight(p: vec3f, t: f32) -> vec3f {
    var d: vec2f = vec2f(0.012,0.0);
    var n: vec3f = normalize(vec3f(grotto(p+d.xyy),grotto(p+d.yxy),grotto(p+d.yyx))-vec3f(grotto(p)));
    var u: f32 = p.z*0.1745329252+t;
    var coord: vec2f = vec2f(p.x+p.y+3.61*cos(u),p.y+5.71*sin(u));
    var calcite: f32 = fbm(coord*4.1);
    var pits: f32 = noise2(coord*21.3);
    var wet: vec3f = mix(vec3f(0.004,0.019,0.014),vec3f(0.17,0.21,0.061),sq(calcite));
    var light: f32 = uniforms.pulse*sq(sat(cos(4.0*u-2.0*t)));
    return wet*(0.26+1.61*pits)*(0.54-n.y*0.53+light)+vec3f(0.011,0.19,0.21)*sat(n.z)*calcite;
}
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    return vec3f(0.026,0.28,0.31);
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

    var grad: vec3f = st/size;
    var normal: vec3f = normalize(grad.x*u.xyz+grad.y*v.xyz+grad.z*w.xyz);


    var beat: f32 = 0.42+0.58*sin(3.0*t+p.z*0.89);
    var drop: f32 = smoothstep(0.46,0.96,st.y)*step(0.71,key);
    return vec3f(0.31,0.49,0.009)*(0.41+uniforms.pulse+beat)*sq(0.58+key)+vec3f(5.11,3.41,0.031)*drop;

}

fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.053*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(0.016,0.23,0.24)*(0.5+vapor),path);

    return color;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var level: f32 = 0.065;
    var waterT: f32 = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    var hit: vec3f = trace(eye,ray,waterT);
    var landT: f32 = 180.0;
    var d: f32 = 0.19;
    for (var i: i32 = 0; i < 84; i++) {
        if (d > hit.x || d > 46.0) { break; }
        var h: f32 = grotto(eye+ray*d);
        if (h < 0.005) { landT = d; break; }
        d += max(0.121,h*0.48);
    }
    var depth: f32 = min(hit.x,landT);
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (landT < hit.x) {
        color = vaultLight(p,t)*transmission(p);
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (waterT < 180.0) {
        var flow: vec2f = vec2f(cos(t*2.0),sin(t*2.0));
        var eddy: f32 = fbm(p.xz*vec2f(3.2,5.0)+flow);
        var current: f32 = noise2(p.xz*vec2f(8.0,23.0)+flow*1.1+vec2f(eddy*2.3));
        var up: vec3f = normalize(vec3f((eddy-0.5)*0.21,1.0,(current-0.5)*0.16));
        var bounce: vec3f = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        var rh: vec3f = trace(p,bounce,65.0);
        var reflection: vec3f = vec3f(0.009,0.093,0.11)*(0.41+eddy);
        if (rh.y > -0.5) {
            var rp: vec3f = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        var sheen: f32 = 0.18+0.18*floorAt(p.xz)+sq(1.0+ray.y)*0.76;
        color = reflection*sheen+vec3f(0.003,0.084,0.067)*current;
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4f(mist(eye,ray,color,depth,t,hashCell(floor(uv*uniforms.resolution))),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
