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
    heave: f32,
    wash: f32,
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
    return vec3f(4.1*(uniforms.travel-0.5),1.74+0.7*(uniforms.altitude-0.5),4.3*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var yz: vec2f = turn(vec2f(film.y,1.09),-(0.085+0.027*(uniforms.altitude-0.5)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.22*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 22; g++) {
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
            // Clip the two bevel families and the sloping termination.
            var face: vec3f = vec3f(0.74*o.x+o.z,0.74*o.x-o.z,o.y+o.x*0.64+o.z*0.46);
            var rate: vec3f = vec3f(0.74*d.x+d.z,0.74*d.x-d.z,d.y+d.x*0.64+d.z*0.46);
            var halfSize: vec3f = vec3f(vec2f(0.55*extent.x+0.74*extent.z),extent.y-0.31*extent.x);
            var t0: vec3f = (-halfSize-face)/(rate+vec3f(1e-8));
            var t1: vec3f = (halfSize-face)/(rate+vec3f(1e-8));
            var ins: vec3f = min(t0,t1);
            var outs: vec3f = max(t0,t1);
            nearT = max(nearT,max(ins.x,max(ins.y,ins.z)));
            farT = min(farT,min(outs.x,min(outs.y,outs.z)));
            if (nearT > 0.0 && nearT < min(farT,best.x)) {
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(-0.49,0.143,1.0)); }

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
    var slope: vec2f = ray.xy/max(0.15,ray.z);
    var h: f32 = max(0.0,ray.y);
    var radius: f32 = length(ray-sun());
    var q: vec2f = vec2f(slope.x,1.8*slope.y)*2.4+vec2f(0.26*cos(t),0.19*sin(t));
    var vapor: f32 = fbm(q+vec2f(fbm(q*1.36)*1.25));
    var edge: f32 = fbm(q*vec2f(2.6,8.3)+vec2f(vapor*1.54));
    var cloud: f32 = smoothstep(0.39,0.77,vapor*0.77+edge*0.35);
    var color: vec3f = mix(vec3f(0.00471,0.03294,0.08784),vec3f(0.25412,0.52518,0.54776),exp(-4.1*h));
    color = mix(color,color*0.31+vec3f(1.37,1.12286,0.84886)*(0.24+0.38*edge)*exp(-3.8*radius),cloud);
    color += vec3f(1.37,1.12286,0.84886)*(0.66*exp(-5.1*radius)+1.6*exp(-22.0*radius)+5.0*(1.0-smoothstep(0.03,0.03+0.002,radius)))*(1.0-0.64*cloud);

    var index: vec2f = vec2f(floor(382.0*slope.x),floor(382.0*slope.y));
    var seed: f32 = hashCell(index);
    var site: vec2f = fract(382.0*slope)-vec2f(0.5);
    var star: f32 = smoothstep(0.975,1.0,seed)*exp(-13.0*dot(site,site));
    color += vec3f(0.53,0.72,1.0)*star*(0.72+0.28*cos(t*3.0+seed*93.0));

    var orbit: vec2f = (slope-vec2f(-0.21,0.294))/0.196;
    var edgeD: f32 = length(orbit);
    var heightD: f32 = sqrt(max(0.0,1.0-dot(orbit,orbit)));
    var lunar: f32 = fbm(orbit*3.8+vec2f(0.21*heightD));
    var incidence: f32 = max(0.0,dot(vec3f(orbit,heightD),normalize(vec3f(-0.72,0.39,0.4))));
    var maria: vec3f = vec3f(1.37,1.12286,0.84886)*(0.21+0.87*lunar)*incidence+vec3f(0.00471,0.03294,0.08784)*(0.32+0.54*lunar);
    color = mix(color,maria,(1.0-smoothstep(0.989,1.0,edgeD))*(1.0-0.47*cloud));
    color += vec3f(1.37,1.12286,0.84886)*0.19*exp(-8.0*abs(edgeD-1.0));

    var rings: vec2f = turn(slope-vec2f(-0.21,0.294),-0.37);
    var ring: f32 = length(rings*vec2f(1.0,5.7));
    if (rings.y < 0.0 || edgeD > 1.0) {
        color += vec3f(0.52,0.87,1.0)*uniforms.wash*smoothstep(0.24,0.31,ring)*(1.0-smoothstep(0.44,0.48,ring))*(0.7+0.31*cos(301.0*ring));
    }

    // Reproject the mountain profiles at their own distances.
    for (var i: i32 = 0; i < 4; i++) {
        var j: f32 = f32(i);
        var x: f32 = eye.x+slope.x*(187.0-j*43.0-eye.z);
        var m: vec2f = vec2f(x*0.054,71.21*j);
        var rock: f32 = fbm(m);
        var ridge: f32 = (0.022+0.33*rock-0.04*j)*0.49;
        var top: f32 = ridge-slope.y;
        var snow: f32 = smoothstep(0.47,0.73,rock+0.23*noise2(m*6.3)-1.72*max(top,0.0));
        var peak: vec3f = mix(vec3f(0.01631,0.02761,0.06275),vec3f(0.25412,0.52518,0.54776),0.79-0.193*j);
        peak += vec3f(1.37,1.12286,0.84886)*(snow*0.44+0.08)*exp(-max(0.0,top)*13.0)*(0.4+0.6*edge);
        peak += vec3f(1.37,1.12286,0.84886)*0.32*exp(-radius*7.0);
        color = mix(color,peak,smoothstep(-0.001,0.001,top));
    }
    return color;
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
    var base: vec3f = mix(vec3f(0.01631,0.02761,0.06275),vec3f(0.0949,0.176,0.20533),sat(1.3*vein+0.39*bank-0.39));
    var color: vec3f = base*rough*(0.29+sunlit*lambert*1.67);
    color += vec3f(1.37,1.12286,0.84886)*sunlit*pow(glaze,51.0)*sq(grain);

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

    var cut: f32 = 0.55*size.x+0.74*size.z-abs(q.x)*0.74-abs(q.z);
    if (cut < min(edge.x,min(edge.y,edge.z))) {
        normal = normalize(0.74*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    var tip: f32 = q.y+q.x*0.64+q.z*0.46;
    if (size.y-0.31*size.x-abs(tip) < min(cut,min(edge.x,min(edge.y,edge.z)))) {
        normal = sign(tip)*normalize(v.xyz+0.64*u.xyz+0.46*w.xyz);
    }

    var facing: f32 = abs(dot(ray,normal));
    var diffuse: f32 = sat(dot(normal,sun()));
    var fresnel: f32 = sq(sq(1.0-facing));
    var spec: f32 = max(0.0,dot(reflect(ray,normal),sun()));
    var anchor: f32 = sat((p.y-floorAt(p.xz))*1.7);

    var face: vec2f = vec2f(q.x+0.69*q.z,q.y+0.42*q.z);
    var vein: f32 = fbm(face*vec2f(4.1,2.0)+vec2f(key*11.0));
    var grain: f32 = fbm(face*vec2f(23.0,16.0)+vec2f(vein*2.7));
    var light: f32 = (0.21+0.83*diffuse*sunlit)*(0.41+0.59*anchor);
    var rim: f32 = 0.13+0.87*fresnel;
    var rhythm: f32 = 0.5+0.5*cos(t*2.0+key*5.0-1.4*p.y);
    var base: vec3f = mix(vec3f(0.01631,0.02761,0.06275),vec3f(0.0949,0.176,0.20533),smoothstep(0.27,0.71,vein));
    var color: vec3f = base*light*(0.29+1.12*grain);

    var beds: f32 = sin(58.0*p.y+vein*19.0+3.0*grain);
    var fractures: f32 = smoothstep(0.34,0.52,abs(vein+grain*0.43-0.62));
    var flake: f32 = smoothstep(0.1,0.86,grain+0.12*beds);
    color *= 0.51+0.87*flake+0.43*fractures;
    color += vec3f(1.37,1.12286,0.84886)*(0.18+0.72*sunlit)*rim*sq(grain)*0.59;
    color += vec3f(0.0949,0.176,0.20533)*sat(normal.y)*flake*sunlit;

    color += vec3f(0.13,0.46,0.52)*exp(-4.7*abs(p.y-0.32))*(0.26+grain);
    color += vec3f(1.37,1.12286,0.84886)*pow(spec,19.0)*vein;

    return color*(0.23+0.77*anchor);

}

fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {
    var path: f32 = min(depth,60.0);
    var mass: f32 = 0.0;
    var shafts: f32 = 0.0;
    var alignment: f32 = exp(-4.7*length(ray-sun()));
    var breeze: vec2f = vec2f(sin(t),cos(t))*0.52;
    for (var j: i32 = 0; j < 10; j++) {
        var p: vec3f = eye+ray*(path*(f32(j)+offset)*0.1);
        var f: f32 = 0.28+0.88*noise2(p.xz*0.21+vec2f(0.26*p.y)+breeze);
        var fog: f32 = (0.31+0.93*exp(-abs(p.y-0.84)*0.73))*f;
        mass += fog;
        shafts += fog*transmission(p);
    }
    var density: f32 = 0.018*path*(0.25+uniforms.veil)*0.1;
    var tau: f32 = mass*density;
    var inscatter: vec3f = vec3f(0.25412,0.52518,0.54776)*(0.41+0.76*shafts/max(0.001,mass));
    inscatter += vec3f(1.37,1.12286,0.84886)*(0.14+alignment*1.68)*(shafts*0.096);
    return mix(col,inscatter,1.0-exp(-tau))+vec3f(1.37,1.12286,0.84886)*alignment*shafts*0.013*min(1.0,path*0.12);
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
        var flow: vec2f = vec2f(cos(t*2.0),sin(t*2.0));
        var eddy: f32 = fbm(p.xz*vec2f(3.2,5.0)+flow);
        var current: f32 = noise2(p.xz*vec2f(8.0,23.0)+flow*1.1+vec2f(eddy*2.3));
        var up: vec3f = normalize(vec3f((eddy-0.5)*0.21,1.0,(current-0.5)*0.16));
        var bounce: vec3f = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        var rh: vec3f = trace(p,bounce,65.0);
        var reflection: vec3f = vec3f(0.25412,0.52518,0.54776)+vec3f(1.37,1.12286,0.84886)*0.87*exp(-9.0*length(bounce-sun()));
        if (rh.y > -0.5) {
            var rp: vec3f = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        var rim: f32 = exp(-62.0*abs(level-floorAt(p.xz)));
        color = mix(vec3f(0.009,0.058,0.046),reflection,0.17+0.69*sq(1.0+ray.y));
        color += vec3f(1.37,1.12286,0.84886)*(0.14*rim*current+exp(-length(bounce-sun())*39.0)*transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4f(mist(eye,ray,color,depth,t,hashCell(floor(uv*uniforms.resolution))),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
