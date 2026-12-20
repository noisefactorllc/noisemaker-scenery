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
    traffic: f32,
    wave: f32,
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
    return vec3f(3.4*(uniforms.travel-0.5),1.06+0.49*uniforms.altitude+0.143*uniforms.wave*sin(5.0*phase),2.6*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,uniforms.wave*(0.031*sin(3.0*phase)+0.011*cos(7.0*phase)));
    var yz: vec2f = turn(vec2f(film.y,0.83),-(0.074+0.017*uniforms.wave*cos(5.0*phase)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.23*(0.5-uniforms.travel)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 19; g++) {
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
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(-0.39,0.236,1.0)); }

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


fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {

    var dir: vec2f = ray.xy/max(0.12,ray.z);
    var cloudUV: vec2f = dir*vec2f(3.2,9.0)+0.29*vec2f(sin(t),cos(t));
    var vapor: f32 = fbm(cloudUV);
    var high: vec3f = vec3f(0.021,0.051,0.16);
    var low: vec3f = vec3f(1.71,0.54,0.21);
    var sky: vec3f = mix(high,low,exp(-4.7*max(0.0,dir.y-0.13*vapor)))*(0.23+1.2*vapor*vapor);
    var glare: f32 = length(ray-sun());
    sky += low*(0.66*exp(-4.0*glare)+3.51*exp(-38.0*glare));
    for (var k: i32 = 0; k < 4; k++) {
        var f: f32 = f32(k);
        var farZ: f32 = 141.0-27.0*f;
        var a: vec2f = (eye.xy+dir*(farZ-eye.z))/farZ;
        var x: f32 = a.x*(4.1-f*0.44)+61.71*f;
        var peak: f32 = fbm(vec2f(x,8.23+f));
        var h: f32 = (0.054+0.99*sq(peak))*(1.0-0.205*f)*(0.21);
        var below: f32 = h-a.y;
        if (below > 0.0) {
            var crag: f32 = fbm(vec2f(18.0*x,9.0*below+32.0*peak));
            var stone: f32 = (0.23+1.01*crag)*exp(-below*4.13);
            sky = mix(vec3f(0.057,0.071,0.11)*stone,low,0.016+(3.0-f)*0.098);

        }
    }

    var skyline: vec2f = eye.xy+dir*(84.0-eye.z);
    var block: f32 = floor(skyline.x*0.33);
    var h: f32 = hashCell(vec2f(block,9.3));
    if (skyline.y < 1.9+12.0*sq(h) && abs(fract(skyline.x*0.33)-0.5) < 0.45) {
        var w: vec2f = skyline*vec2f(1.9,2.11);
        var lit: f32 = smoothstep(0.69,0.94,hashCell(floor(w)));
        sky = vec3f(0.049,0.068,0.091)+vec3f(2.36,1.11,0.42)*lit*step(length(fract(w)-vec2f(0.5)),0.29);
    }
    return sky;
}

fn ground(p: vec3f, ray: vec3f, t: f32, sunlit: f32) -> vec3f {
    var e: f32 = 0.073;
    var off: vec2f = vec2f(e,0.0);
    var normal: vec3f = normalize(vec3f(floorAt(p.xz-off)-floorAt(p.xz+off),2.0*e,
                                 floorAt(p.xz-off.yx)-floorAt(p.xz+off.yx)));
    var vein: f32 = fbm(p.xz*1.8+vec2f(9.63));
    var grain: f32 = fbm(p.xz*34.0+vec2f(vein*0.91));
    var bank: f32 = smoothstep(0.09,0.92,p.y+vein-0.33);
    var lambert: f32 = sat(dot(normal,sun())+0.46*(grain-0.45));
    var glaze: f32 = max(0.0,dot(reflect(ray,normal),sun()));
    var rough: f32 = 0.21+0.76*grain;
    var base: vec3f = mix(vec3f(0.01843,0.03133,0.0682),vec3f(0.09141,0.20259,0.25694),sat(1.3*vein+0.39*bank-0.39));
    var color: vec3f = base*rough*(0.29+sunlit*lambert*1.67);
    color += vec3f(2.1,1.34235,0.53529)*sunlit*pow(glaze,51.0)*sq(grain);

    return color;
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


    var face: vec2f = vec2f(q.x+q.z,q.y);
    var grit: f32 = fbm(face*9.1);
    var ribs: f32 = pow(fract((p.z*0.825+p.x*0.565)*2.37),8.0);
    var color: vec3f = vec3f(0.021,0.031,0.054)*(0.41+1.01*grit+1.75*ribs)*(0.4+0.6*sunlit);
    var chase: f32 = sq(sq(sat(cos(0.86*p.z-2.0*t+uniforms.traffic*3.0))));
    var rivet: f32 = exp(-53.0*abs(fract(p.z*1.2)-0.5));
    var bulb: vec3f = vec3f(2.7,0.83,0.16);
    if (key == 2.0) { color += bulb*(0.11+chase)*rivet; }
    if (key < 1.0) {
        color += bulb*exp(-16.0*abs(p.y-6.36))*(0.031+rivet*chase*3.11);
        color += vec3f(0.41,0.16,0.033)*grit*pow(abs(st.x*st.y),8.0);
    } else if (key == 3.0) {
        color += vec3f(0.001,0.091,0.076)*grit+bulb*0.25*step(0.54,st.y);
    } else if (key == 4.0) {
        var windowY: f32 = 1.0-smoothstep(0.61,0.78,abs(st.y));
        color += bulb*windowY*smoothstep(0.04,0.12,abs(fract(face.x*2.36)-0.5))*grit;
    } else if (key == 5.0) { color += vec3f(0.71,0.64,0.47)*(0.21+grit); }
    return color;

}

fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.012*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(0.14,0.13,0.16)*(0.5+vapor),path);

    return color;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var level: f32 = 0.065;
    var waterT: f32 = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    var hit: vec3f = trace(eye,ray,waterT);
    var landT: f32 = terrain(eye,ray,hit.x);
    var depth: f32 = min(hit.x,landT);
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (landT < hit.x) {
        color = ground(p,ray,t,transmission(p));
    } else if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (waterT < 180.0) {

        var flow: vec2f = vec2f(sin(t*2.0),cos(t*2.0));
        var hull: vec2f = p.xz-vec2f(uniforms.traffic*11.9-6.4,13.7);
        var wake: f32 = abs(abs(hull.y)-1.13+0.24*hull.x);
        var foam: f32 = exp(-wake*3.5)*smoothstep(-2.7,0.4,-hull.x)*exp(-0.11*abs(hull.x));
        var roll: f32 = fbm(p.xz*vec2f(1.21,4.2)+flow);
        var chop: f32 = noise2(p.xz*vec2f(6.1,23.0)-flow+vec2f(4.2*roll));
        var up: vec3f = normalize(vec3f((chop-0.5)*0.16,1.0,(roll-0.5)*(0.39+uniforms.wave*0.68)));
        var r: vec3f = reflect(ray,up);
        r.y = abs(r.y);
        var rh: vec3f = trace(p,r,58.0);
        var reflected: vec3f = vec3f(0.37,0.24,0.31)*exp(-6.1*r.y);
        if (rh.y > -0.5) { reflected = objectLight(p+r*rh.x,r,rh,t,1.0); }
        var froth: f32 = smoothstep(0.69,0.91,roll+foam*chop);
        color = vec3f(0.011,0.046,0.093)*(0.43+1.61*chop)+reflected*sq(1.0+ray.y)*0.72;
        color += vec3f(0.71,0.82,0.94)*(froth+0.71*foam*chop);
        color += vec3f(1.92,0.68,0.25)*exp(-12.1*length(r-sun()))*sq(chop);

    } else {
        color = horizon(eye,ray,t);
    }
    return vec4f(mist(eye,ray,color,depth,t,hashCell(floor(uv*uniforms.resolution))),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
