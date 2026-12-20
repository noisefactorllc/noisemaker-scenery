// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fan: f32,
    sunrise: f32,
    luster: f32,
    chop: f32,
    salinity: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;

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
    return vec3f(2.86*(uniforms.travel-0.5)+1.04*sin(phase*2.0),0.36+0.83*uniforms.altitude+0.32*sq(sin(phase)),5.47*(uniforms.approach-0.5));

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.036*sin(2.0*phase+0.41));
    var yz: vec2f = turn(vec2f(film.y,0.88),-(0.086+0.067*uniforms.fan));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(-0.23*(uniforms.travel-0.5)+0.079*sin(phase)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 26; g++) {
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

fn sun() -> vec3f { return normalize(vec3f(0.052,0.078+0.103*uniforms.sunrise,1.0)); }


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

fn haze(ray: vec3f) -> vec3f {
    var r: f32 = length(ray-sun());
    return vec3f(0.63,0.39,0.49)+vec3f(2.6,0.81,0.27)*exp(-5.1*r);
}

fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var h: f32 = max(0.0,ray.y);
    var r: f32 = length(ray-sun());
    var warm: vec3f = vec3f(1.0,0.388,0.115);
    var col: vec3f = mix(vec3f(0.139,0.121,0.31),haze(ray),exp(-5.3*h));
    var loc: vec2f = (ray.xy+vec2f(0.0,0.033))/max(0.14,ray.z);
    var q: vec2f = vec2f(loc.x,loc.y*4.0)+vec2f(0.04*sin(t),0.028*cos(t));
    var mist: f32 = fbm(q*3.6+vec2f(noise2(q*5.0))*0.38);
    var cirrus: f32 = smoothstep(0.39,0.82,mist)*smoothstep(0.023,0.22,h);
    col += vec3f(0.49,0.306,0.29)*cirrus*exp(-1.4*h);
    var bands: f32 = fbm(q*vec2f(4.0,13.0)+vec2f(mist*2.7));
    col += warm*(exp(-r*9.0)*1.3+exp(-r*40.0)*5.0);
    col += vec3f(8.1,4.7,1.6)*(1.0-smoothstep(0.044,0.046,r));
    col *= 1.0-0.7*smoothstep(0.53,0.86,bands*0.5+mist*0.6);
    for (var k: i32 = 0; k < 3; k++) {
        var j: f32 = f32(k);
        var x: f32 = eye.x+ray.x*(215.0-j*58.0-eye.z)/max(ray.z,0.1);
        var terrain: f32 = fbm(vec2f(x*0.054,19.2*j+0.4));
        var level: f32 = (0.044+0.21*terrain-0.019*j)*(0.35+0.8*smoothstep(0.02,0.57,abs(loc.x)));
        var rock: vec3f = mix(vec3f(0.042,0.046,0.13),haze(ray),0.68-0.24*j);
        rock += warm*0.26*exp(-abs(level-h)*87.0)*terrain;
        col = mix(col,rock,smoothstep(-0.001,0.001,level-h));
    }
    return col;
}

// The transmitted path length is the thickness of the clipped prism.
fn crystal(p: vec3f, ray: vec3f, hit: vec3f, t: f32) -> vec3f {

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
    var refl: vec3f = reflect(ray,normal);
    var fresnel: f32 = sq(sq(1.0-facing));
    var grain: f32 = fbm(vec2f((q.x+q.z*0.33)*22.0,q.y*0.8)+vec2f(key*73.0));
    var fault: f32 = fbm(vec2f(q.x+q.z*0.4,q.y*3.6+q.x*1.2)+vec2f(key*33.0));
    var seam: f32 = abs(fract(6.0*fault+q.y*1.7)-0.5);
    var lamina: f32 = mix(0.21,1.96,smoothstep(0.24,0.8,grain));
    var tint: vec3f = exp(-vec3f(2.75,1.06,0.41)*hit.z*lamina);
    var gleam: f32 = max(0.0,dot(normal,sun()));
    var light: vec3f = vec3f(0.034,0.061,0.134)*lamina*lamina;
    light += vec3f(0.72,0.45,0.28)*gleam;
    light += vec3f(0.19,0.74,1.07)*tint*(0.17+0.67*grain);
    light *= 0.28+0.82*fault+0.3*smoothstep(0.25,0.48,seam);
    // Transmitted horizon and solar dispersion through variable thickness.
    var inside: vec3f = refract(ray,normal,0.672);
    var distanceInSalt: f32 = min(3.6,hit.z);
    var bent: vec3f = normalize(ray+distanceInSalt*0.36*(inside-ray));
    var alignment: f32 = length(bent-sun());
    var caustic: vec3f = exp(-71.0*abs(vec3f(alignment)-vec3f(0.036,0.054,0.071)));
    var layers: f32 = smoothstep(0.33,0.91,fault+0.17*grain);
    light += haze(bent)*mix(vec3f(0.61,0.36,0.31),tint,0.74)*(0.19+0.71*layers);
    light += vec3f(1.67,1.13,1.24)*caustic*(0.43+grain)*uniforms.luster;
    light += vec3f(1.61,0.83,0.51)*(0.39+grain)*exp(-37.0*seam)*smoothstep(0.26,0.57,fault);
    var reflected: vec3f = mix(vec3f(0.024,0.083,0.17),haze(refl),exp(-abs(refl.y)*8.7));
    reflected += vec3f(6.8,3.5,1.4)*exp(-23.0*length(refl-sun()));
    var rim: f32 = exp(-max(0.0,edge.x+abs(cut))*70.0)+exp(-max(0.0,edge.z+abs(cut))*70.0);
    light += reflected*(0.028+0.69*fresnel+rim*0.72);
    var pulse: f32 = 0.5+0.5*cos(t*2.0-1.8*p.y+key*8.0+0.3*fault);
    light += vec3f(0.18,0.78,0.94)*uniforms.luster*(0.17+sq(pulse))*(rim+exp(-seam*43.0)*0.27+0.08*tint.g);
    light += vec3f(1.6,0.43,0.12)*exp(-p.y*1.48)*tint.r;
    light *= vec3f(0.27,0.38,0.56)+vec3f(0.96,0.76,0.58)*transmission(p);
    return light*mix(0.38,1.0,smoothstep(0.0,0.96,p.y));
}

fn distant(eye: vec3f, ray: vec3f, hit: vec3f, t: f32) -> vec3f {
    if (hit.y < 0.0) { return horizon(eye,ray,t); }
    var p: vec3f = eye+ray*hit.x;
    var fog: f32 = exp(-hit.x*(0.008+0.026*exp(-0.72*max(0.0,p.y))));
    return mix(haze(ray),crystal(p,ray,hit,t),fog);
}

fn brine(q: vec2f) -> f32 {
    var id: vec2f = floor(q);
    var f: vec2f = fract(q);
    var nearD: f32 = 8.0;
    var nextD: f32 = 8.0;
    for (var i: i32 = -1; i <= 1; i++) {
        for (var j: i32 = -1; j <= 1; j++) {
            var v: vec2f = vec2f(f32(i),f32(j));
            var d: vec2f = v+vec2f(0.2)+0.6*vec2f(hashCell(v+id),hashCell(v+id+vec2f(7.0,51.0)))-f;
            var r: f32 = dot(d,d);
            nextD = min(nextD,max(r,nearD));
            nearD = min(r,nearD);
        }
    }
    return sqrt(nextD)-sqrt(nearD);
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var floorT: f32 = min(210.0,eye.y/max(0.00001,-ray.y));
    var hit: vec3f = trace(eye,ray,floorT);
    if (hit.y >= 0.0 || floorT >= 210.0) {
        return vec4f(distant(eye,ray,hit,t),hit.x);
    }
    var p: vec3f = eye+ray*floorT;
    var q: vec2f = p.xz*vec2f(1.6,8.4);
    var off: vec2f = vec2f(sin(t),cos(t));
    var swell: f32 = fbm(q*0.63+off);
    var ripple: f32 = noise2(q*3.1+off*2.0+vec2f(swell));
    var wind: f32 = uniforms.chop*(0.21+0.61*exp(-floorT*0.08));
    var normal: vec3f = normalize(vec3f((swell-0.5)*0.108*wind,1.0,(ripple+swell-1.0)*0.146*wind));
    var reflected: vec3f = reflect(ray,normal);
    reflected.y = max(0.002,reflected.y);
    var mirror: vec3f = distant(p,reflected,trace(p,reflected,210.0),t);
    var spec: f32 = exp(-length(reflected-sun())*71.0);
    var mineral: f32 = fbm(p.xz*2.74);
    var crust: f32 = brine(p.xz*0.72+vec2f(0.1*mineral));
    var line: f32 = 1.0-smoothstep(0.025,0.083,crust+0.175*(0.55-mineral));
    var salt: f32 = sat(line+smoothstep(0.57,0.78,mineral))*exp(-floorT*0.063)*uniforms.salinity;
    var ground: vec3f = mix(vec3f(0.005,0.021,0.046),vec3f(0.16,0.41,0.53),sq(mineral));
    var color: vec3f = mix(ground,mirror,0.28+0.71*sq(1.0+ray.y));
    var foam: vec3f = mix(vec3f(0.11,0.19,0.33),vec3f(1.1,0.68,0.47),ripple);
    color = mix(color,foam,salt)+vec3f(4.7,1.92,0.53)*spec;
    var distanceFade: f32 = exp(-0.091*floorT);
    var tide: f32 = noise2(p.xz*2.41+off*0.34);
    var sparkle: f32 = smoothstep(0.63,0.91,noise2(p.xz*64.0));
    var lightNet: f32 = brine(p.xz*1.24+vec2f(0.19*tide));
    color += vec3f(1.71,0.89,0.44)*distanceFade*exp(-76.0*lightNet)*uniforms.luster;
    color += vec3f(1.14,1.11,1.26)*sparkle*sat(1.6*salt);
    var direct: f32 = transmission(p);
    color *= 0.66+0.34*direct;
    color += vec3f(0.94,0.49,0.18)*salt*(0.18+0.64*ripple)*direct;
    return vec4f(color,floorT);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
