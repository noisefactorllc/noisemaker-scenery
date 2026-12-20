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
    energy: f32,
    transit: f32,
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
    return vec3f(2.34*(uniforms.travel-0.5),1.09+0.45*(uniforms.altitude-0.5),4.51*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var yz: vec2f = turn(vec2f(film.y,1.04),-(0.161));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.16*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var endBay: f32 = 23.0;
    if (limit < 70.0 && eye.y < 0.09) { endBay = 8.0; }
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 23; g++) {
        if (f32(g) >= endBay) { break; }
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
fn sun() -> vec3f { return normalize(vec3f(-0.42,0.28,1.0)); }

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


fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var slope: vec2f = ray.xy/max(ray.z,0.15);
    var sky: f32 = fbm(slope*vec2f(5.0,8.0)+vec2f(0.12*cos(t),0.12*sin(t)));
    var col: vec3f = vec3f(0.086,0.35,0.57)*sq(0.6+sky);
    for (var j: i32 = 0; j < 5; j++) {
        var k: f32 = f32(j);
        var p: vec2f = eye.xy+slope*(155.0-24.0*k-eye.z);
        var u: f32 = p.x*0.104+k*5.17;
        var id: f32 = hashCell(vec2f(floor(u),k));
        var flank: f32 = abs(fract(u)-0.5);
        var top: f32 = (14.0+66.0*sq(id))*(1.09-0.183*k);
        var roof: f32 = top-p.y;
        var w: f32 = 0.28+0.18*id;
        var edge: f32 = w-flank;
        if (edge > 0.0 && roof > 0.0) {
            var floorUV: vec2f = p*vec2f(1.24,1.09);
            var lamp: f32 = hashCell(floor(floorUV));
            var cell: vec2f = abs(fract(floorUV)-vec2f(0.5));
            var lit: f32 = step(max(cell.x,cell.y),0.213)*smoothstep(0.53,0.96,lamp);
            var wall: vec3f = vec3f(0.007,0.048,0.071)*(0.27+0.69*flank+0.34*fract(p.x));
            wall += vec3f(0.08,0.29,0.56)*exp(-edge*58.0);
            wall += mix(vec3f(0.31,0.87,1.0),vec3f(1.2,0.49,0.12),id)*lit;
            wall += vec3f(1.31,0.009,0.04)*exp(-abs(roof-0.67)*6.9)*step(0.61,id);
            col = mix(wall,vec3f(0.067,0.27,0.44),0.69-0.152*k);
        }
        var mast: f32 = abs(flank-0.12);
        if (mast < 0.009 && abs(roof) < 5.1) { col *= 0.24; }
        col += vec3f(1.02,0.003,0.008)*exp(-12.0*mast-3.7*abs(roof+5.1));
    }
    return col*(0.62+0.58*sky);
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
    var grime: f32 = fbm(face*7.14);
    var wet: f32 = noise2(face*94.0);
    var copper: vec3f = vec3f(0.32,0.067,0.016);
    var blue: vec3f = vec3f(0.021,0.84,1.64);
    var rivet: f32 = length(vec2f(abs(q.x)-size.x+0.048,fract(q.y*5.34)-0.5));
    var rim: f32 = smoothstep(0.93,1.0,max(abs(st.x),abs(st.y)));
    var color: vec3f = mix(vec3f(0.011,0.035,0.053),copper,0.53*smoothstep(0.42,0.83,grime));
    color *= (0.16+wet*1.15)*(0.48+0.71*abs(normal.z));
    color += blue*uniforms.energy*(0.08+0.41*wet)*exp(-1.36*abs(4.12-p.y));
    color += copper*(rim*0.19+0.71*exp(-130.0*rivet));
    if (key > 3.9 && key < 5.1) {
        var pane: vec2f = vec2f(fract(0.82*q.x+0.5)-0.5,q.y-0.15);
        var frame: f32 = max(abs(pane.x)*2.57,abs(pane.y)*1.91);
        var lamp: f32 = 0.38+0.67*noise2(vec2f(floor(q.x*0.82+0.5),floor(43.0*key)));
        var interior: f32 = smoothstep(0.26,0.87,noise2(face*vec2f(8.0,2.41)));
        var tubes: f32 = exp(-48.0*abs(q.y-0.46));
        color += vec3f(2.17,0.88,0.16)*(0.37+0.63*interior+3.1*tubes)*lamp*(1.0-smoothstep(0.92,1.0,frame));
        color += vec3f(0.44,0.091,0.014)*exp(-13.0*abs(q.y+0.69));
        color += blue*sq(wet)*0.066;
        color *= 0.26+0.74*smoothstep(0.01,0.19,size.x-abs(q.x));
    }
    if (key == 6.0) { color = blue*(2.0+3.0*uniforms.energy); }
    if (key == 7.0) {
        var r: f32 = length(q.xy-vec2f(0.0,0.16));
        color += vec3f(14.0,0.32,0.031)*exp(-256.0*r*r);
    }
    return color;


}


fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {
    var q: vec2f = ray.xy/max(0.16,ray.z);
    var steam: f32 = fbm(q*vec2f(13.0,10.8)+vec2f(sin(t),cos(t))*0.44);
    var bank: f32 = exp(-3.1*abs(q.y))*steam;
    var tau: f32 = min(depth,75.0)*(0.003+0.021*uniforms.veil)*(0.74+bank);
    var color: vec3f = mix(col,vec3f(0.044,0.32,0.41)*(0.34+2.3*bank*bank),1.0-exp(-tau));
    for (var j: i32 = 0; j < 8; j++) {
        var f: f32 = f32(j);
        var z: f32 = 3.61+6.7*floor(f*0.5);
        var pos: vec3f = vec3f(-1.73+6.33*step(0.25,fract(f*0.5)),1.92,z)-eye;
        var d: f32 = length(pos);
        var aim: vec3f = normalize(pos);
        var r: f32 = length(aim-ray)*d;
        color += vec3f(1.07,0.003,0.011)*(exp(-r*4.1)+0.09*exp(-1.61*r))*smoothstep(d-0.61,d,depth);
    }
    return color;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var level: f32 = 0.031;
    var waterT: f32 = min(180.0,(eye.y-level)/max(0.0001,-ray.y));
    var hit: vec3f = trace(eye,ray,waterT);
    var depth: f32 = hit.x;
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (hit.y >= 0.0) {

        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (waterT < 180.0) {
        var flow: vec2f = vec2f(cos(t*2.0),sin(t*2.0));
        var eddy: f32 = fbm(p.xz*vec2f(3.2,5.0)+flow);
        var current: f32 = noise2(p.xz*vec2f(8.0,23.0)+flow*1.1+vec2f(eddy*2.3));
        var up: vec3f = normalize(vec3f((eddy-0.5)*0.022,1.0,(current-0.5)*0.051));
        var bounce: vec3f = reflect(ray,up);
        bounce.y = max(0.002,bounce.y);
        bounce = normalize(bounce);
        var rh: vec3f = vec3f(65.0,-1.0,0.0);
        if (p.z < 33.0 && bounce.y > 0.057) { rh = trace(p,bounce,65.0); }
        var reflection: vec3f = vec3f(0.046,0.21,0.34)*(0.3+0.9*eddy);
        if (rh.y > -0.5) {
            var rp: vec3f = p+bounce*rh.x;
            reflection = mix(objectLight(rp,bounce,rh,t,transmission(rp)),reflection,1.0-exp(-0.035*rh.x));
        }
        if (rh.y < -0.5 && depth < 25.0) { reflection = horizon(p,bounce,t); }
        var rim: f32 = smoothstep(0.15,0.74,0.4+floorAt(p.xz)*0.71);
        color = mix(vec3f(0.009,0.058,0.046),reflection,(0.5+rim*0.36)*(0.38+0.62*sq(1.0+ray.y)));
        color += vec3f(0.11,0.52,0.75)*(0.021*rim*current+0.25*exp(-length(bounce-sun())*39.0)*transmission(p));
    } else {
        color = horizon(eye,ray,t);
    }
    if (waterT < 180.0 && depth == waterT) {
        color += vec3f(2.4,0.012,0.009)*sq(noise2(p.xz*vec2f(2.4,32.0)))*exp(-4.0*min(abs(p.x+1.73),abs(p.x-4.6)));
        var x: f32 = abs(p.x-1.81+0.0031*p.z*p.z);
        var rail: f32 = abs(x-1.14);
        var gleam: f32 = exp(-51.0*rail);
        var seam: f32 = abs(fract(p.z*1.36)-0.5);
        var grain: f32 = fbm(p.xz*32.0);
        var slab: f32 = max(abs(fract(p.x*1.53)-0.5),abs(fract(p.z*0.78)-0.5));
        color *= (0.36+1.21*grain)*(1.0-0.71*smoothstep(0.486,0.5,slab));
        color += vec3f(0.057,0.18,0.22)*sq(grain)*exp(-3.0*abs(p.x+1.65));
        color *= 0.46+0.54*smoothstep(0.015,0.113,abs(rail-0.12));
        color += vec3f(0.23,0.43,0.59)*grain*pow(fract(8.41*p.z),6.0)*exp(-3.1*rail);
        color += vec3f(0.32,0.71,0.91)*gleam*(0.41+0.83*grain);
        color += vec3f(0.91,0.17,0.023)*exp(-16.0*seam)*exp(-12.0*rail);
        color += vec3f(1.61,0.009,0.018)*exp(-7.1*abs(p.x+1.73))*sq(grain);
    }
    return vec4f(mist(eye,ray,color,depth,t,hashCell(floor(uv*uniforms.resolution))),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
