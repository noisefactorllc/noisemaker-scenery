// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fill: f32,
    pressure: f32,
    lamps: f32,
    weather: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var stoneSampler: sampler;
@group(0) @binding(2) var skyTex: texture_2d<f32>;
@group(0) @binding(3) var stoneTex: texture_2d<f32>;
@group(0) @binding(4) var poseTex: texture_2d<f32>;
@group(0) @binding(5) var boundsTex: texture_2d<f32>;
@group(0) @binding(6) var screenTex: texture_2d<f32>;
@group(0) @binding(7) var ashlarTex: texture_2d<f32>;
@group(0) @binding(8) var foldTex: texture_2d<f32>;
@group(0) @binding(9) var basinTex: texture_2d<f32>;
@group(0) @binding(10) var crestTex: texture_2d<f32>;
@group(0) @binding(11) var cornersTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn level() -> f32 { return -0.291+0.761*uniforms.fill+0.037*sin(2.0*tide()); }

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

fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.465+0.876*(uniforms.travel-0.5)+0.171*cos(t),1.916+0.487*(uniforms.altitude-0.5),0.43+1.549*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var narrow: f32 = 1.0-smoothstep(0.69,1.31,uniforms.resolution.x/uniforms.resolution.y);
    var screen: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    var yz: vec2f = turn(vec2f(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    var xz: vec2f = turn(vec2f(screen.x,yz.y),-0.216-0.059*narrow+0.091*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.01,xz.y)));
}

fn lantern(k: f32) -> vec3f {
    return vec3f(-3.913,4.105-0.387*k,5.918+2.177*k);
}
fn swing(k: f32) -> f32 { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
fn flame(k: f32) -> f32 { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*uniforms.lamps); }

fn boxHit(eye: vec3f, ray: vec3f, i: i32, keep: vec3f) -> vec3f {
    var best: vec3f = keep;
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
    if (i>=99 && (i%9==1 || i%9==6)) {
        // Taper the lantern and flare its rain hood in the swinging frame.
        var tilt: f32 = 0.091;
        if (i%9==6) { tilt = -0.911; }
        var miter: vec4f = vec4f(o.x,-o.x,o.z,-o.z)-vec4f(tilt*o.y);
        var velocity: vec4f = vec4f(d.x,-d.x,d.z,-d.z)-vec4f(tilt*d.y);
        var span: vec4f = (vec4f(extent.x-abs(tilt)*extent.y)-miter)/(velocity+vec4f(1e-8));
        for (var f: i32 = 0; f<4; f++) {
            if (velocity[f]>0.0) { farT = min(farT,span[f]); }
            else { nearT = max(nearT,span[f]); }
        }
    }
    if (nearT > 0.0 && nearT < min(farT,best.x)) {
        best = vec3f(nearT,f32(i),farT-nearT);
    }
    return best;
}
fn primary(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var tile: vec2i = clamp(vec2i((q+vec2f(1.0))*384.0),vec2i(0),vec2i(767));
    for (var g: i32 = 0; g < 2; g++) {
        var columns: vec4f = textureLoad(screenTex,vec2i(tile.x,g),0);
        var rows: vec4f = textureLoad(screenTex,vec2i(tile.y,g+2),0);
        for (var lane: i32 = 0; lane < 3; lane++) {
            var mask: u32 = u32(columns[lane]) & u32(rows[lane]);
            for (var j: i32 = 0; j < 21; j++) {
                if (mask==0u) { break; }
                var next: u32 = mask & (mask-1u);
                var index: i32 = i32(bitcast<u32>(f32(next ^ mask))>>23u)-127;
                mask = next;
                best = boxHit(eye,ray,63*g+21*lane+index,best);
            }
        }
    }
    return best;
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
            best = boxHit(eye,ray,i,best);
        }
    }
    return best;
}

// Logarithmic radial spacing preserves detail in the nearer glens.
fn ridgeDistance(row: f32) -> f32 { return 13.0*exp2(row/47.0); }
fn compass(col: f32) -> vec2f {
    var a: f32 = (col-895.5)*(3.144/1792.0);
    return vec2f(sin(a),cos(a));
}
fn ridgeAt(i: i32, j: i32, f: f32) -> vec4f {
    var a: vec4f = textureLoad(skyTex,vec2i(i,j),0);
    var b: vec4f = textureLoad(skyTex,vec2i(i+1,j),0);
    return mix(a,b,f);
}
fn ridge(ray: vec3f) -> vec4f {
    var col: f32 = clamp(895.5+atan2(ray.x,ray.z)*(1792.0/3.144),1.0,1789.99);
    var i: i32 = i32(col);
    var f: f32 = fract(col);
    var height: f32 = ray.y/length(ray.xz);
    if (height > 0.74) { return vec4f(-1.0); }
    for (var j: i32 = 0; j < 6; j++) {
        var a: vec4f = textureLoad(foldTex,vec2i(i,j),0);
        var b: vec4f = textureLoad(foldTex,vec2i(i+1,j),0);
        var bounds: vec4f = mix(a,b,f);
        for (var k: i32 = 0; k < 4; k++) {
            if (height > bounds[k]) { continue; }
            var line: i32 = j*32+k*8;
            var prev: vec4f = ridgeAt(i,line,f);
            for (var u: i32 = 1; u <= 8; u++) {
                var y: i32 = line+u;
                var next: vec4f = ridgeAt(i,y,f);
                if (next.x >= height) {
                    var w: f32 = sat((height-prev.x)/max(0.000001,next.x-prev.x));
                    return vec4f(col,f32(y-1)+w,mix(prev.zw,next.zw,w));
                }
                prev = next;
            }
        }
    }
    return vec4f(-1.0);
}

fn squall(ray: vec3f) -> vec3f {
    var t: f32 = tide();
    var wind: vec2f = vec2f(sin(t),cos(t));
    var up: f32 = ray.y/max(0.001,length(ray.xz));
    var x: f32 = ray.x;
    var glow: f32 = bell((x-0.44)*5.98);
    var dusk: f32 = bell((up-0.326)*43.11)*glow;
    var p: vec2f = ray.xz/max(ray.y+0.021,0.104);
    p = p*vec2f(2.98,4.716)+vec2f(19.3,13.22)+wind*0.249;
    var roll: f32 = noise2(p*1.69-0.19*wind);
    var upper: f32 = fbm(p+vec2f(0.37*roll));
    var lower: f32 = fbm(p*1.73+vec2f(31.41,17.2)+wind*0.35);
    var cover: f32 = upper*0.72+lower*0.28;
    var shadow: f32 = fbm(p+vec2f(0.16*(0.42-x),0.16)+vec2f(0.37*roll));
    var w: f32 = cover+1.73*(up-0.385);
    var lip: f32 = bell((w-0.404)*22.0)*glow;
    var overcast: f32 = smoothstep(0.316,0.533,w);
    var openSky: vec3f = vec3f(0.116,0.197,0.372)+vec3f(3.11,0.847,0.183)*dusk;
    var cloud: vec3f = mix(vec3f(0.119,0.209,0.394),vec3f(0.009,0.017,0.061),smoothstep(0.277,0.717,cover+0.19*(shadow-0.5)));
    var bounce: f32 = (0.163+0.496*sat(0.84-shadow))*dusk+0.41*lip;
    return mix(openSky,cloud+vec3f(1.61,0.522,0.132)*bounce,overcast);
}
fn vista(ray: vec3f) -> vec3f {
    var hit: vec4f = ridge(ray);
    if (hit.x < 0.0) { return squall(ray); }
    var i: i32 = i32(hit.x);
    var j: i32 = min(191,i32(hit.y));
    var f: f32 = fract(hit.x);
    var r: f32 = ridgeDistance(hit.y);
    var stepZ: f32 = ridgeDistance(f32(j+1))-ridgeDistance(f32(j));
    var dz: f32 = (ridgeAt(i,j+1,f).y-ridgeAt(i,j,f).y)/stepZ;
    var side0: f32 = ridgeAt(i+1,j,f).y-ridgeAt(i-1,j,f).y;
    var side1: f32 = ridgeAt(i+1,j+1,f).y-ridgeAt(i-1,j+1,f).y;
    var dx: f32 = mix(side0,side1,fract(hit.y))/(r*(6.288/1792.0));
    var dir: vec2f = normalize(ray.xz);
    var grad: vec2f = -dx*vec2f(dir.y,-dir.x)-dz*dir;
    var n: vec3f = normalize(vec3f(grad.x,1.0,grad.y));
    var p: vec3f = camera()+ray*(r/length(ray.xz));
    var rock: f32 = fbm(vec2f(p.x+0.53*p.z,p.y*0.77));
    var drift: f32 = 0.307*sin(tide());
    var mist: f32 = fbm(vec2f(p.x*0.092+p.z*0.033+drift,p.y*0.431+0.11*cos(tide())));
    var snow: f32 = smoothstep(0.82,1.064,0.0063*p.y+0.379*rock+0.321*n.y)*(1.0-smoothstep(-0.132,0.16,ray.x));
    var blue: vec3f = mix(vec3f(0.012,0.026,0.057),vec3f(0.049,0.091,0.176),hit.z);
    var crag: vec3f = mix(blue,vec3f(0.186,0.33,0.478),snow)*(0.63+0.42*n.y+0.54*(rock-0.46));
    var fog: f32 = smoothstep(0.392,0.671,mist)*bell(13.1*(ray.y-0.25+0.13*(mist-0.5)));
    var haze: f32 = sat(0.00264*r+0.69*fog);
    var twilight: vec3f = vec3f(0.13,0.23,0.416)+vec3f(0.522,0.181,0.114)*bell((ray.x-0.423)*7.73)*bell((ray.y-0.306)*20.4);
    return mix(crag,twilight,haze*0.48)+vec3f(0.084,0.142,0.226)*fog;
}

fn stoneAt(texel: vec2f) -> vec4f {
    return textureSampleLevel(stoneTex,stoneSampler,(clamp(texel,vec2f(0.0),vec2f(766.999))+vec2f(0.5))/768.0,0.0);
}
fn mineral(q: vec2f) -> vec4f {
    return stoneAt(abs(fract(q*0.179)*2.0-vec2f(1.0))*767.0);
}

fn reliefAt(texel: vec2f) -> vec4f {
    let p = clamp(texel,vec2f(0.0),vec2f(958.999,430.999));
    return textureSampleLevel(ashlarTex,stoneSampler,(p+vec2f(0.5))/vec2f(960.0,432.0),0.0);
}
fn cutDepth(start: vec2f, velocity: vec2f, rate: f32, span: f32) -> f32 {
    var last: f32 = 0.0;
    var h: f32 = reliefAt(start).x;
    for (var k: i32 = 1; k <= 8; k++) {
        var d: f32 = span*f32(k)*0.125;
        var gap: f32 = reliefAt(start+velocity*d).x-rate*d;
        if (gap < 0.0) { return mix(last,d,h/(h-gap)); }
        last = d;
        h = gap;
    }
    return last;
}

fn lampAt(j: f32) -> vec3f {
    var a: f32 = swing(j);
    return lantern(j)-vec3f(sin(a),cos(a),0.0)*0.379;
}
fn hue() -> vec3f { return vec3f(1.0,0.331,0.061); }
fn lit(p: vec3f, n: vec3f, ray: vec3f, albedo: vec3f, wet: f32, metal: f32) -> vec3f {
    var r: vec3f = reflect(ray,n);
    var rim: f32 = pow(sat(1.0+dot(n,ray)),3.0);
    var sky: vec3f = vec3f(0.255,0.396,0.682)*(0.591+0.311*n.y);
    var spec: vec3f = vec3f(0.011,0.023,0.041)*rim;
    var top: f32 = sat(dot(r,normalize(vec3f(-0.19,0.31,0.91))));
    var edge: f32 = smoothstep(0.031,0.531,r.y);
    spec += vec3f(0.071,0.147,0.271)*(0.19+0.59*metal+1.31*wet)*edge;
    spec += vec3f(0.219,0.371,0.731)*pow(top,51.0)*wet;
    var c: vec3f = albedo*sky+spec*(0.071+0.79*rim+0.37*wet);
    for (var k: i32 = 0; k<3; k++) {
        var j: f32 = f32(k);
        var l: vec3f = lampAt(j)-p;
        var s: f32 = max(dot(l,l),0.001);
        var key: vec3f = l*inverseSqrt(s);
        var shine: f32 = pow(sat(dot(r,key)),29.0+117.0*metal);
        var gold: vec3f = hue()*(1.71*flame(j)/(0.139+s+0.073*s*s));
        c += gold*(albedo*sat(dot(key,n))+vec3f(shine*(0.391+1.31*wet+0.19*metal)));
    }
    var street: vec3f = vec3f(-4.29,2.45,2.67)-p;
    var invD: f32 = 1.0/(0.48+dot(street,street));
    var soft: vec3f = hue()*uniforms.lamps*invD;
    c += soft*(albedo*(0.45+1.21*sat(dot(n,normalize(street))))+vec3f(0.071*rim));
    var slit: vec3f = vec3f(1.041,2.841,11.69)-p;
    c += hue()*(0.317*wet+0.41*metal)*pow(sat(dot(r,normalize(slit))),23.0)*bell(slit.x*0.77);
    return c;
}

fn solidsAt(eye: vec3f, ray: vec3f, limit: f32, record: vec3f) -> vec4f {
    var hit: vec3f = record;
    if (hit.y<0.0) {
        if (ray.y>0.0) {
            var slot: vec3f = eye+ray*((11.97-eye.z)/max(ray.z,0.0001));
            if (abs(slot.x-1.041)<0.109 && slot.y<4.29) { return vec4f(vec3f(1.347,0.453,0.073)*bell((slot.y-3.51)*1.39),limit); }
            return vec4f(vista(ray),limit);
        }
        return vec4f(0.0,0.0,0.0,limit);
    }
    var p: vec3f = eye+hit.x*ray;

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

    var n: vec3f = normal;
    var albedo: vec3f = vec3f(0.0);
    var metal: f32 = 0.0;
    var wet: f32 = 0.0;
    var ao: f32 = 1.0;
    var uv: vec2f = q.xy;
    if (abs(st.y)>0.99991) { uv = q.xz; }
    if (abs(st.x)>0.99991) { uv = q.zy; }
    var m: vec4f = mineral(uv+vec2f(7.733*f32(i)));
    var s: vec4f = mineral(uv*5.79);
    if (key==4.0) {
        var j: f32 = f32(i/9-11);
        var core: f32 = bell(length(vec2f(st.x+st.z*0.43,st.y*0.71))*4.113);
        var glass: vec3f = mix(vec3f(0.891,0.237,0.029),vec3f(1.0,0.751,0.331),m.y);
        var frame: vec3f = abs(st);
        var lip: f32 = min(max(frame.x,frame.y),min(max(frame.x,frame.z),max(frame.y,frame.z)));
        var rain: f32 = smoothstep(0.469,0.744,m.x+0.182*s.w);
        var wick: vec3f = glass*(0.32+5.93*core+0.277*rain)*(1.0-0.87*smoothstep(0.59,0.914,lip));
        var pane: f32 = min(frame.x,frame.z);
        var fret: f32 = 1.0-smoothstep(0.033,0.067,abs(pane-0.55+0.15*st.y));
        return vec4f(wick*flame(j)*(1.0-0.567*fret),hit.x);
    }
    if (key == 3.0) {
        var pos: vec2f = vec2f(p.z, p.y);
        var h: vec3f = vec3f(0.0, 0.0, 1.0);
        var j: vec3f = vec3f(0.0, 1.0, 0.0);
        if (abs(n.y) > 0.9) { pos = p.zx; j = vec3f(1.0, 0.0, 0.0); }
        if (abs(n.z) > 0.9) { pos = p.xy; h = vec3f(1.0, 0.0, 0.0); }
        if (abs(n.y)>0.9) { pos.y += 4.73-8.33*step(0.0,pos.y); }
        if (abs(n.z)>0.9) { pos.x += 5.21; }
        var stoneloc: vec2f = vec2f(28.0,81.0)+pos*70.0;
        var velocity: vec2f = vec2f(dot(h,ray),dot(j,ray))*70.0;
        var rate: f32 = max(0.13,-dot(normal,ray));
        var span: f32 = min(min(0.061/rate,hit.z),limit-hit.x);
        var retreat: f32 = cutDepth(stoneloc,velocity,rate,span);
        hit.x += retreat;
        p += ray*retreat;
        stoneloc += velocity*retreat;
        var stone: vec4f = reliefAt(stoneloc);
        var stepUV: vec2f = vec2f(0.894,0.0);
        var chisels: vec2f = vec2f(reliefAt(stoneloc+stepUV).x-reliefAt(stoneloc-stepUV).x,
                            reliefAt(stoneloc+stepUV.yx).x-reliefAt(stoneloc-stepUV.yx).x);
        var mortar: f32 = stone.y;
        var seed: f32 = stone.w;
        var seed2: f32 = fract(seed*7.41);
        var moss: f32 = stone.z;
        var spot: vec2f = (stoneloc-vec2f(28.0,81.0))/70.0;
        m = mineral(spot*0.67);
        s = mineral(spot*3.19);
        var g: vec2f = chisels*32.61+vec2f(s.x-0.50,s.y-0.49)*0.891;
        n = normalize(n+g.x*h+g.y*j);
        var darkGranite: vec3f = vec3f(0.042, 0.044, 0.056);
        var paleGranite: vec3f = vec3f(0.268, 0.27, 0.289);
        var lichenTint: vec3f = vec3f(0.24, 0.23, 0.17);
        albedo = mix(darkGranite, paleGranite, sat(s.x * 0.75 + m.y * 0.65 - 0.42 + 0.42 * seed));
        albedo = mix(albedo, lichenTint, smoothstep(0.62, 0.88, seed2 * 0.6 + m.z * 0.4) * 0.35);
        albedo = mix(albedo, vec3f(0.166, 0.221, 0.016) * (0.55 + 1.15 * sq(s.y)), moss * (0.571+0.416*uniforms.weather));
        var splashDark: f32 = 0.52 + 0.48 * smoothstep(level() + 0.05, level() + 0.85, p.y);
        ao = (0.281 + 0.719 * mortar) * (0.489 + 0.671 * seed) * (0.51 + 0.78 * s.w) * splashDark;
        wet = sat((m.x - 0.38) * 2.5 + 0.48 + 0.32 * normal.y + 0.28 * (s.w - 0.5) + (1.0 - splashDark) * 0.7);
    } else {
        var grain: f32 = m.z;
        if (key==1.0) { grain = mineral(uv.yx).z; }
        albedo = mix(vec3f(0.037,0.019,0.011),vec3f(0.231,0.127,0.071),smoothstep(0.291,0.717,grain));
        ao = 0.57+0.79*s.w;
        wet = smoothstep(0.27,0.91,m.x+m.y*0.49);
        n = normalize(normal+u.xyz*(grain-0.5)*0.37+v.xyz*(s.y-0.5)*0.23);
        if (key==2.0) {
            metal = 1.0;
            var rust: f32 = smoothstep(0.52,0.721,m.y*0.591+s.y*0.32+s.w*0.111);
            albedo = mix(vec3f(0.021,0.027,0.039),vec3f(0.437,0.137,0.011),rust);
            if (size.y>1.0) {
                var bolt: vec2f = vec2f(abs(uv.x)-0.041,fract(uv.y*4.71)*0.211-0.105);
                var cap: f32 = 1.0-smoothstep(0.011,0.019,length(bolt));
                n = normalize(n+cap*(bolt.x*u.xyz+bolt.y*v.xyz)*61.0);
                ao *= 1.0-0.81*bell(173.0*(length(bolt)-0.021));
            }
        }
    }
    var c: vec3f = lit(p,n,ray,albedo,wet,metal)*ao;
    if (key==3.0) {
        var shade: f32 = bell((p.x+4.461)*3.77)*smoothstep(0.681,0.921,p.y);
        c *= 1.0-0.19*shade;
        if (p.x>3.91) {
            var runoff: f32 = smoothstep(0.41,0.78,mineral(vec2f(p.z*0.81,p.y*0.138)).z);
            var side: f32 = smoothstep(1.32,3.17,p.y+runoff);
            c += vec3f(0.091,0.129,0.168)*side*(0.39+0.72*s.x)*sat(0.48+n.y);
            c = mix(c,vec3f(0.107,0.124,0.017)*(0.24+1.31*s.y),0.69*side*runoff);
            var crossLight: f32 = bell((p.y-1.539)*0.957)*bell((p.z-8.47)*0.421);
            c += hue()*uniforms.lamps*crossLight*(0.049+0.211*runoff)*sq(s.w+0.671*sat(n.y));
        }
        if (normal.y>0.9) {
            var puddle: f32 = smoothstep(0.414,0.56,0.51*m.x+0.41*m.y+0.13*s.y);
            c *= 0.68-0.331*puddle;
            var forward: vec3f = reflect(ray,normalize(vec3f(0.33*(s.y-0.5),1.0,0.48*(m.y-0.5))));
            for (var k: i32 = 0; k<3; k++) {
                var keyDir: vec3f = normalize(lampAt(f32(k))-p);
                var d: f32 = dot(keyDir,forward);
                c += hue()*(0.156*pow(sat(d),69.71)+1.581*pow(sat(d),191.1))*puddle;
            }
            var heat: f32 = bell((p.x+3.61)*3.1)*smoothstep(3.16,7.871,p.z);
            c += vec3f(0.021,0.039,0.061)*puddle+hue()*uniforms.lamps*heat*puddle*sq(s.w)*0.876;
            c *= 1.0-0.51*bell((p.x+3.428)*2.5)*bell((p.z-3.965)*2.43);
        } else {
            var leak: f32 = sq(sat((p.z-1.17)/8.71))*bell((p.y-1.611)*0.97);
            c += hue()*uniforms.lamps*(0.041+0.381*s.w)*leak*sq(sat(m.y+s.x-0.571));
        }
    }
    if (key<3.0 && p.z>10.49) {
        var wetEdge: f32 = exp(-min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)))*73.0);
        c += vec3f(0.011,0.018,0.029)*(0.19+1.41*m.z+1.784*wetEdge);
        var runnel: f32 = bell((p.y-1.645-1.311*floor((p.y-0.994)/1.311))*23.1);
        c += vec3f(0.081,0.126,0.162)*runnel*(0.24+0.83*s.x)*wet;
    }
    if (p.z>11.37) {
        var crack: f32 = abs(p.x-1.041);
        c += hue()*(1.89*bell(crack*43.0)+0.163*bell(crack*6.1))*bell((p.y-3.451)*1.631);
    }
    return vec4f(c,hit.x);
}

// Each lintel has its own lip. The lowest outlets feed the wave
// surface and the ballistic particles with the same launch conditions.
fn spill(k: i32, tier: i32) -> vec4f {
    var wing: f32 = 1.0;
    if (k%2==0) { wing = -1.0; }
    var along: f32 = 0.834-0.097*wing+0.057*f32(tier);
    if (k>=2) { along = 2.42+0.118*wing; }
    if (k>=4) { along = 1.418+0.137*wing; }
    if (k>=6) { along = 2.891+0.051*wing; }
    var lip: f32 = 0.703-0.134*f32(tier);
    var angle: f32 = 0.213+0.011*uniforms.pressure+0.0017*sin(2.0*tide());
    var y: f32 = 1.645+1.311*f32(tier);
    var x: f32 = 1.041+wing*(0.009+0.021*uniforms.pressure+cos(angle)*along-sin(angle)*lip);
    var z: f32 = 11.97-sin(angle)*along-cos(angle)*lip;
    var v: f32 = 0.094+uniforms.pressure*(0.097+0.063*sin(17.91*f32(k)));
    if (tier==0) { v = 0.428+uniforms.pressure*(0.514+0.257*sin(17.91*f32(k))); }
    if (k==8) { x = 1.041; z = 11.281; y = 2.471; }
    return vec4f(x,y,z,v);
}
fn outlet(k: i32) -> vec4f { return spill(k,0); }

// Vertical noise is periodic in flight time. The water speeds up
// under gravity and every filament passes continuously through wrap.
fn ribbon(x: f32, y: f32, cycle: f32) -> f32 {
    var p: vec2f = vec2f(x,y);
    var a: vec2f = floor(p);
    var b: vec2f = a+vec2f(1.0);
    a.y -= cycle*floor(a.y/cycle);
    b.y -= cycle*floor(b.y/cycle);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}
fn cascade(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    if (ray.z < 0.01 || eye.z + hit.w * ray.z < 8.77) { return hit.rgb; }
    var slope: f32 = ray.y / ray.z;
    var mistCloud: f32 = 0.0;
    var veilAcc: f32 = 0.0;
    var threadAcc: f32 = 0.0;
    var c: vec3f = hit.rgb;
    var curT: f32 = tide();
    var midZ: f32 = 10.932;
    var guide: f32 = eye.y+slope*(midZ-eye.z);
    if (guide > 4.52+abs(slope) || guide < level()-0.29-abs(slope)) { return c; }
    for (var strand: i32 = 0; strand < 19; strand++) {
        var tier: i32 = 0;
        var k: i32 = strand;
        if (strand >= 9) { tier = 1; k = strand-9; }
        if (strand >= 13) { k += 2; }
        if (strand >= 15) { tier = 2; k = strand-15; }
        if (strand >= 17) { k += 4; }
        var floorY: f32 = level();
        if (tier>0) { floorY = 0.334+1.311*f32(tier); }
        if (tier>0 && (guide < floorY-abs(slope)-0.071 || guide > floorY+1.393+abs(slope))) { continue; }
        if (tier==0 && guide>2.48+abs(slope)) { continue; }
        var p: vec4f = spill(k,tier);
        var id: f32 = f32(strand);
        var a: f32 = p.w*slope;
        var h: f32 = p.y-eye.y-slope*(p.z-eye.z);
        var disc: f32 = a*a+19.62*h;
        if (disc <= 0.0) { continue; }
        var t: f32 = (a+sqrt(disc))/9.81;
        var z: f32 = p.z-p.w*t;
        var d: f32 = (z-eye.z)/ray.z;
        var y: f32 = p.y-4.905*t*t;
        if (t<=0.0 || d<0.0 || d>hit.w) { continue; }
        var fallSpread: f32 = 0.094*t;
        if (tier==0) { fallSpread = 0.274*t; }
        var span: f32 = 0.436+fallSpread+0.104*cos(id*5.31);
        if (k>5) { span = 0.097+fallSpread; }
        if (k==2 || k==3) { span += 0.132; }
        var x: f32 = (eye.x+ray.x*d-p.x)/span;
        if (abs(x)>2.4) { continue; }
        var wavelet: f32 = 0.043*sin(6.11*x+id+curT*3.0)+0.019*sin(22.31*x+4.0*curT);
        floorY += wavelet;
        if (y<floorY) { continue; }
        var aboveWater: f32 = (y - floorY) * 1.91;
        var puff: f32 = noise2(vec2f(x * 2.4 + 0.24 * sin(curT * 2.0 + id), aboveWater * 3.8 + 0.48 * cos(curT * 3.0)));
        var mistStrength: f32 = 1.0;
        if (tier>0) { mistStrength = 0.31; }
        mistCloud += mistStrength*bell(aboveWater * (1.35 - 0.92 * puff)) * bell(x * 0.72) * (0.27 + 0.73 * puff);

        var u: f32 = x+0.023*sin(13.17*t+id+2.0*curT)+0.041*t*cos(3.0*curT+7.87*x);
        var bank: f32 = 1.0-smoothstep(0.061,1.09,abs(u));
        var lane: f32 = 12.4*u+id*17.44;
        var fall: f32 = t*0.431-fract(uniforms.time);
        var run: f32 = ribbon(lane*0.763,fall*11.0,11.0);
        var spine: f32 = noise2(vec2f(lane*0.591,id+1.314*t));
        var thread: f32 = ribbon(lane*1.67+0.461*run,fall*19.0,19.0);
        var drops: f32 = ribbon(lane*2.17+0.38*thread,fall*53.0,53.0);
        var env: f32 = bank*(0.064+0.936*smoothstep(0.397,0.723,spine+0.371*(run-0.5)));
        var splash: f32 = bell((y-2.87)*6.71)*step(3.319,p.y)+bell((y-1.57)*5.44)*step(2.117,p.y);
        var aerated: f32 = smoothstep(0.312,0.773,0.54*thread+0.46*run+0.29*(spine-0.49));
        var spray: f32 = smoothstep(floorY,floorY+0.061,y);
        veilAcc += env*(0.023+0.167*aerated+0.123*t)*spray;
        threadAcc += env*(0.079*aerated+0.263*sq(thread)+0.931*pow(drops,5.0)+0.178*exp(-9.17*t))*spray;
        var crash: f32 = (1.0-smoothstep(0.0,0.157,y-floorY))*bank;
        var lip: f32 = (1.0-smoothstep(0.0,0.043,p.y-y))*bank;
        threadAcc += (crash*0.51+lip*0.641)*sq(drops+0.21*thread);
        var shelf: f32 = bell((y-floorY)*13.71)*bank;
        threadAcc += shelf*(0.239+0.467*sq(drops))*(0.41+0.74*run);
        mistCloud += 0.693*shelf*(0.41+thread);
        mistCloud += splash*bell(x*1.061)*puff*0.431+0.453*crash*(0.36+run);
    }
    var mistTint: vec3f = vec3f(0.29, 0.45, 0.63) + hue() * 0.12 * uniforms.lamps;
    var along: f32 = eye.x+ray.x*(midZ-eye.z)/ray.z;
    var bounced: vec3f = hue()*uniforms.lamps*bell((along-1.041)*1.31)*bell((guide-2.731)*1.417);
    var outCol: vec3f = mix(c+0.126*bounced, mistTint, sat(veilAcc * 0.68 + mistCloud * 0.253));
    outCol += vec3f(0.84, 0.98, 1.24) * sat(threadAcc);
    return outCol;
}

fn sparkle(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    var c: vec3f = cascade(eye,ray,hit);
    for (var k: i32 = 0; k < 3; k++) {
        var j: f32 = f32(k);
        var lamp: vec3f = lampAt(j)-eye;
        var u: f32 = dot(lamp,ray);
        if (u<0.0 || u-0.211>hit.a) { continue; }
        var d: f32 = length(ray*u-lamp);
        c += hue()*flame(j)*(bell(d*2.1)*0.131+0.017*bell(d*0.91));
    }
    return c;
}

fn basinUV(p: vec2f) -> vec2f { return p*40.0+vec2f(196.0,18.0); }

// Clip to the wave slab, skip dry blocks, then solve the bilinear
// interface in the traversed cells, including tangential crests.
fn contact(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y >= -0.01) { return 121.0; }
    var d: f32 = (eye.y-level()-0.121)/(-ray.y);
    var end: f32 = (eye.y-level()+0.121)/(-ray.y);
    var inv: vec2f = vec2f(1.0)/max(abs(ray.xz),vec2f(0.0000001));
    var side: vec2f = vec2f(step(0.0,ray.x),1.0);
    var v: vec2f = 40.0*ray.xz;
    for (var k: i32 = 0; k < 224; k++) {
        if (d > end+0.0001) { break; }
        var p: vec3f = eye+ray*d;
        var uv: vec2f = basinUV(p.xz);
        if (uv.x < 0.0 || uv.x >= 383.0 || uv.y < 0.0 || uv.y >= 511.0) { break; }
        var high: f32 = textureLoad(crestTex,vec2i(uv*0.125),0).x;
        var nextBlock: vec2f = abs(side-fract(uv*0.125))*inv;
        var skip: f32 = 0.2*min(nextBlock.x,nextBlock.y);
        if (p.y+ray.y*skip > high) {
            d += skip+0.000003;
            continue;
        }
        var a: vec2f = fract(uv);
        var nextCell: vec2f = abs(side-a)*inv;
        var span: f32 = 0.025*min(nextCell.x,nextCell.y);
        var h: vec4f = textureLoad(cornersTex,vec2i(uv),0);
        var bend: f32 = h.w-h.z-h.y+h.x;
        var grad: vec2f = vec2f(h.y-h.x,h.z-h.x);
        var c: f32 = p.y-h.x-dot(a,grad)-bend*a.x*a.y;
        if (c <= 0.0) { return d; }
        var b: f32 = ray.y-dot(v,grad)-bend*(v.x*a.y+v.y*a.x);
        var disc: f32 = b*b+4.0*bend*v.x*v.y*c;
        if (disc >= 0.0) {
            var denom: f32 = sqrt(disc)-b;
            if (denom*span >= 2.0*c) { return d+2.0*c/max(0.0000001,denom); }
        }
        d += span+0.000003;
    }
    return 121.0;
}

fn waterAt(texel: vec2f) -> vec4f {
    var p: vec2f = clamp(texel,vec2f(0.0),vec2f(382.999,510.999));
    var i: vec2i = vec2i(p);
    var f: vec2f = fract(p);
    var low: vec4f = mix(textureLoad(basinTex,i,0),textureLoad(basinTex,i+vec2i(1,0),0),f.x);
    var high: vec4f = mix(textureLoad(basinTex,i+vec2i(0,1),0),textureLoad(basinTex,i+vec2i(1,1),0),f.x);
    return mix(low,high,f.y);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var dist: f32 = contact(eye,ray);
    var record: vec3f = primary(eye,ray,dist);
    if (record.y >= 0.0 || dist >= 121.0) {
        var hit: vec4f = solidsAt(eye,ray,dist,record);
        return vec4f(sparkle(eye,ray,hit),hit.a);
    }
    var p: vec3f = eye+ray*dist;
    var texel: vec2f = basinUV(p.xz);
    var current: vec4f = waterAt(texel);
    var e: vec2f = vec2f(0.92,0.0);
    var slope: vec2f = vec2f(waterAt(texel+e).x-waterAt(texel-e).x,waterAt(texel+e.yx).x-waterAt(texel-e.yx).x);
    var t: f32 = tide();
    var wash: f32 = current.y;
    var foam: f32 = current.z;
    var curl: f32 = current.w;
    var small: vec4f = mineral(p.xz*vec2f(1.14,3.19)+vec2f(0.23*cos(t),0.43*sin(t))+vec2f(0.149*curl));
    slope += (small.xy-vec2f(0.5))*(0.029+0.019*wash);
    var n: vec3f = normalize(vec3f(-slope.x,0.046,-slope.y));
    var r: vec3f = reflect(ray,n);
    var horizon: f32 = smoothstep(-0.181,0.033,r.y);
    r.y = max(0.001,r.y);
    r = normalize(r);
    var mirrorHit: vec4f = solidsAt(p,r,91.0,trace(p,r,91.0));
    var sky: vec3f = sparkle(p,r,mirrorHit);
    var f: f32 = 0.12+0.84*pow(sat(1.0+dot(n,ray)),4.4);
    var basinBody: vec3f = mix(vec3f(0.003,0.021,0.039),vec3f(0.008,0.105,0.139),sat(0.43*curl+0.316*wash));
    var water: vec3f = mix(basinBody,sky,horizon*f*0.944);
    water += vec3f(0.018,0.163,0.208)*wash*(0.087+0.422*curl);
    var lace: f32 = bell(20.6*(small.x+0.286*small.z+foam*0.069-0.705));
    var bubbles: f32 = sat(foam*(0.21+1.29*small.x+1.19*small.w+0.911*lace));
    water = mix(water,vec3f(0.62,0.82,0.94)*(0.59+0.41*small.y),bubbles);
    water += vec3f(0.65,0.82,0.98)*wash*pow(sat(dot(r,normalize(vec3f(0.31,0.33,1.0)))),84.0);
    var slit: f32 = (1.041-p.x)/max(0.12,11.97-p.z);
    var fire: f32 = 2.61*bell(18.1*(r.x-slit*r.z))*bell(3.72*(r.y-0.317));
    for (var j: i32 = 0; j < 3; j++) {
        var key: vec3f = normalize(lampAt(f32(j))-p);
        fire += flame(f32(j))*pow(sat(dot(key,r)),62.0);
        var x: f32 = p.x+max(0.0,9.1-p.z)*r.x;
        fire += 1.047*bell(5.291*(x+1.711-0.76*f32(j)))*bell(3.9*(r.y-0.37));
    }
    water += hue()*uniforms.lamps*fire*(0.067+2.167*small.x*small.w)*(1.0-bubbles);
    return vec4f(water,dist);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
