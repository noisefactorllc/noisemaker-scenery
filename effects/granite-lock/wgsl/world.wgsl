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
@group(0) @binding(1) var skyTex: texture_2d<f32>;
@group(0) @binding(2) var stoneTex: texture_2d<f32>;
@group(0) @binding(3) var poseTex: texture_2d<f32>;
@group(0) @binding(4) var boundsTex: texture_2d<f32>;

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
fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.041+0.981*(uniforms.travel-0.5)+0.171*cos(t),2.061+0.571*(uniforms.altitude-0.5),0.19+1.919*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var narrow: f32 = 1.0-smoothstep(0.69,1.31,uniforms.resolution.x/uniforms.resolution.y);
    var screen: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    var yz: vec2f = turn(vec2f(screen.y,1.081-0.047*narrow),-0.013+0.027*sin(tide()));
    var xz: vec2f = turn(vec2f(screen.x,yz.y),-0.149-0.061*narrow+0.091*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.01,xz.y)));
}
fn lantern(k: f32) -> vec3f {
    return vec3f(-3.913,3.921-0.337*k,4.421+2.69*k);
}
fn swing(k: f32) -> f32 { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
fn flame(k: f32) -> f32 { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*uniforms.lamps); }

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
            var m: vec3f = -o*invLocal;
            var r: vec3f = abs(invLocal)*extent;
            var a: vec3f = m-r;
            var b: vec3f = m+r;
            var nearT: f32 = max(a.x,max(a.y,a.z));
            var farT: f32 = min(b.x,min(b.y,b.z));
            if (g>=11 && (i%9==1 || i%9==6)) {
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
        }
    }
    return best;
}

fn vista(ray: vec3f) -> vec3f {
    var q: vec2f = ray.xy/max(0.017,ray.z);
    var uv: vec2f = (q+vec2f(1.091,0.0))/vec2f(2.911,0.891);
    return textureLoad(skyTex,vec2i(clamp(uv,vec2f(0.0),vec2f(0.99999))*vec2f(1440.0,360.0)),0).rgb;
}
fn mineral(q: vec2f) -> vec4f {
    var st: vec2f = abs(fract(q*0.179)*2.0-vec2f(1.0));
    return textureLoad(stoneTex,vec2i(767.99*st),0);
}
fn lampAt(j: f32) -> vec3f {
    var a: f32 = swing(j);
    return lantern(j)-vec3f(sin(a),cos(a),0.0)*0.379;
}
fn hue() -> vec3f { return vec3f(1.0,0.331,0.061); }
fn lit(p: vec3f, n: vec3f, ray: vec3f, albedo: vec3f, wet: f32, metal: f32) -> vec3f {
    var r: vec3f = reflect(ray,n);
    var rim: f32 = pow(sat(1.0+dot(n,ray)),3.0);
    var sky: vec3f = vec3f(0.271,0.411,0.711)*(0.591+0.311*n.y);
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
        var gold: vec3f = hue()*(2.31*flame(j)/(0.17+s));
        c += gold*(albedo*sat(dot(key,n))+vec3f(shine*(0.391+1.31*wet+0.19*metal)));
    }
    var slit: vec3f = vec3f(1.041,2.841,11.69)-p;
    c += hue()*(0.317*wet+0.41*metal)*pow(sat(dot(r,normalize(slit))),23.0)*bell(slit.x*0.77);
    return c;
}
fn solidsAt(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var hit: vec3f = trace(eye,ray,limit);
    if (hit.y<0.0) {
        if (ray.y>0.0) {
            var slot: vec3f = eye+ray*((11.97-eye.z)/max(ray.z,0.0001));
            if (abs(slot.x-1.041)<0.147 && slot.y<4.29) { return vec4f(vec3f(1.71,0.67,0.09)*bell((slot.y-3.51)*1.39),limit); }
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
        return vec4f(glass*(0.371+8.17*core)*(1.0-0.63*smoothstep(0.71,0.93,lip))*flame(j),hit.x);
    }
    if (key==3.0) {
        var pos: vec2f = vec2f(p.z,p.y);
        var h: vec3f = vec3f(0.0,0.0,1.0);
        var j: vec3f = vec3f(0.0,1.0,0.0);
        if (abs(n.y)>0.9) { pos = p.zx; j = vec3f(1.0,0.0,0.0); }
        if (abs(n.z)>0.9) { pos = p.xy; h = vec3f(1.0,0.0,0.0); }
        var tile: vec2f = pos*vec2f(1.09,1.851);
        tile.x += 0.43*floor(tile.y);
        var seed: f32 = hashCell(floor(tile));
        var cracks: vec2f = abs(fract(tile)-vec2f(0.5));
        var gap: vec2f = (vec2f(0.5)-cracks)*vec2f(0.917,0.54);
        gap -= vec2f(0.029*(m.y-0.49)+0.011*s.x);
        var bevel: vec2f = vec2f(1.0)-smoothstep(vec2f(0.0),vec2f(0.039),gap);
        var mortar: f32 = smoothstep(-0.003,0.011,min(gap.x,gap.y));
        var ridge: vec2f = bevel*sign(fract(tile)-vec2f(0.5));
        n = normalize(n+h*ridge.x*0.511+j*ridge.y*0.431+(h*(s.x-0.47)+j*(m.y-0.55))*0.891);
        var moss: f32 = smoothstep(0.471,0.71,m.x+0.137*(seed-0.5)+0.131*s.y-0.047*p.y);
        albedo = mix(vec3f(0.061,0.051,0.057),vec3f(0.311,0.29,0.271),sat(s.x+m.y-0.591+0.37*seed));
        albedo = mix(albedo,vec3f(0.141,0.141,0.013)*sq(s.y*1.71),moss*uniforms.weather);
        ao = (0.19+0.811*mortar)*(0.41+0.731*seed)*(0.71+0.53*s.w);
        wet = sat((m.x-0.47)*2.711+0.41+0.27*normal.y+0.29*(s.w-0.5));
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
        var moss: f32 = smoothstep(0.47,0.69,0.37*m.x+0.571*m.z+0.151*s.x);
        c = mix(c,vec3f(0.071,0.071,0.009)*(0.51+0.911*s.w),moss*uniforms.weather*0.83);
        if (normal.y>0.9) {
            var puddle: f32 = smoothstep(0.341,0.571,0.51*m.x+0.41*m.y+0.13*s.y);
            c *= 1.0-0.41*puddle;
            var forward: vec3f = reflect(ray,normalize(vec3f(0.11*(s.y-0.5),1.0,0.17*(m.y-0.5))));
            for (var k: i32 = 0; k<3; k++) {
                var keyDir: vec3f = normalize(lampAt(f32(k))-p);
                var d: f32 = dot(keyDir,forward);
                c += hue()*(0.29*pow(sat(d),37.11)+1.31*pow(sat(d),191.1))*puddle;
            }
            c += vec3f(0.041,0.091,0.171)*puddle;
        } else {
            var leak: f32 = sq(sat((p.z-1.17)/8.71))*bell((p.y-1.611)*0.97);
            c += hue()*uniforms.lamps*(0.11+0.53*s.w)*leak*sq(sat(m.y+s.x-0.571));
        }
    }
    if (key<3.0 && p.z>10.49) {
        var wetEdge: f32 = exp(-min(max(edge.x,edge.y),min(max(edge.y,edge.z),max(edge.z,edge.x)))*73.0);
        c += vec3f(0.019,0.031,0.051)*(0.31+1.71*m.z+wetEdge);
    }
    if (p.z>11.37) {
        var crack: f32 = abs(p.x-1.041);
        c += hue()*(2.39*bell(crack*51.0)+0.121*bell(crack*6.1))*bell((p.y-3.451)*1.631);
    }
    return vec4f(c,hit.x);
}

// Solve the projected free fall from each leaking lintel.
// The velocity and release altitude also locate the foam source below.
fn outlet(k: i32) -> vec4f {
    var wing: f32 = 1.0;
    if (k%2==0) { wing = -1.0; }
    var along: f32 = 1.211-0.151*wing;
    var y: f32 = 4.277;
    if (k>=2) { along = 2.371+0.237*wing; y = 2.971; }
    if (k>=4) { along = 0.691+0.237*wing; y = 1.66; }
    if (k>=6) { along = 3.091; y = 4.23; }
    if (k==8) { along = 0.0; y = 2.411; }
    var angle: f32 = 0.213+0.011*uniforms.pressure+0.0017*sin(2.0*tide());
    var z: f32 = 11.97-sin(angle)*along-0.39;
    var v: f32 = 0.311+uniforms.pressure*(0.531+0.271*sin(17.91*f32(k)));
    return vec4f(1.041+wing*along*cos(angle),y,z,v);
}
fn cascade(eye: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    if (ray.z<0.01 || eye.z+hit.w*ray.z<8.77) { return hit.rgb; }
    var slope: f32 = ray.y/ray.z;
    var scatter: f32 = 0.0;
    var streak: f32 = 0.0;
    var cloud: f32 = 0.0;
    var c: vec3f = hit.rgb;
    for (var k: i32 = 0; k<9; k++) {
        var p: vec4f = outlet(k);
        var id: f32 = f32(k);
        var a: f32 = p.w*slope;
        var h: f32 = p.y-eye.y-slope*(p.z-eye.z);
        var disc: f32 = a*a+19.62*h;
        if (disc<=0.0) { continue; }
        var t: f32 = (a+sqrt(disc))/9.81;
        var drop: f32 = max(0.0,p.y-4.905*t*t);
        var deflect: f32 = (1.0-smoothstep(2.47,2.971,drop))*step(3.319,p.y);
        deflect += (1.0-smoothstep(1.131,1.669,drop))*step(2.117,p.y);
        var offset: f32 = 0.219*deflect;
        t = (a+sqrt(max(0.0,disc+19.62*offset*slope)))/9.81;
        var z: f32 = p.z-p.w*t-offset;
        var d: f32 = (z-eye.z)/ray.z;
        var y: f32 = p.y-4.905*t*t;
        if (t<=0.0 || d<0.0 || d>hit.w || y<level()) { continue; }
        var span: f32 = 0.201+0.211*t+0.057*cos(id*5.31);
        if (k>5) { span = 0.069+0.113*t; }
        span += 0.113*deflect;
        var kick: f32 = 0.11*deflect*sin(id*7.11);
        var x: f32 = (eye.x+ray.x*d-p.x-kick)/span;
        if (abs(x)>2.31) { continue; }
        var distanceTo: f32 = (y-level())*1.917;
        var puff: f32 = noise2(vec2f(x*2.71+0.211*sin(tide()*2.0),distanceTo*4.71+0.531*cos(tide()*3.0)));
        cloud += bell(distanceTo*(1.63-1.31*puff))*bell(x*0.79)*(0.31+puff);
        var u: f32 = x*(1.0+0.071*cos(7.131*y+id))+0.11*sin(13.17*t+id+2.0*tide())+0.19*t*sin(2.0*tide()+9.1*x);
        var env: f32 = 1.0-smoothstep(0.31,1.111,abs(u));
        env *= 0.21+0.79*smoothstep(0.29,0.67,noise2(vec2f(u*7.91+id*7.71,t*0.61)));
        var phase: f32 = 31.41592653*t-4.0*tide();
        var q: vec2f = vec2f(3.131*u+id*11.19,0.131*t);
        var m: vec4f = mineral(q*vec2f(0.49,1.0)+vec2f(0.041*cos(phase),0.37*sin(phase)));
        var mass: f32 = smoothstep(0.491,0.741,m.z+0.17*m.y-0.13*t);
        var thread: f32 = sq(smoothstep(0.31,0.73,m.z*0.81+0.41*m.w));
        var spray: f32 = smoothstep(level()+0.001,level()+0.31,y);
        scatter += 1.11*env*(0.071+t*0.219+mass*0.41*spray);
        streak += 1.27*env*(0.197*thread+0.091*mass+0.291*bell((m.z-0.71)*19.11))*spray;
    }
    return mix(c,vec3f(0.119,0.23,0.411),sat(scatter+cloud*0.611))+vec3f(0.711,0.871,1.31)*streak;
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
fn swell(p: vec2f) -> f32 {
    var t: f32 = tide();
    var s: vec2f = vec2f(cos(t),sin(t));
    return noise2(p*2.311+0.79*s)+0.291*noise2(p*6.71+s)+0.113*noise2(p*17.13-s)+0.131*sin(13.71*p.y+2.71*p.x+6.0*t+5.731*noise2(p*1.71-s));
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var dist: f32 = (eye.y-level())/max(0.00001,-ray.y);
    var depth: f32 = min(121.0,dist);
    var hit: vec4f = solidsAt(eye,ray,depth);
    if (dist>hit.a) { return vec4f(sparkle(eye,ray,hit),hit.a); }
    var p: vec3f = eye+ray*dist;
    var h: f32 = swell(p.xz);
    var wash: f32 = 0.0;
    var white: f32 = 0.0;
    var current: f32 = tide();
    for (var j: i32 = 0; j < 9; j++) {
        var source: vec4f = outlet(j);
        var x: f32 = source.x-p.x;
        var deflect: f32 = step(3.319,source.y)+step(2.117,source.y);
        x += 0.11*deflect*sin(f32(j)*7.11);
        var z: f32 = source.z-source.w*sqrt(max(0.0,(source.y-p.y)/4.905))-p.z-0.219*deflect;
        var radius: f32 = length(vec2f(x,z));
        var breath: f32 = 0.059*sin(26.19*radius-9.0*current);
        var rim: f32 = bell(radius*1.491);
        wash += (0.81+3.71*breath)*rim;
        white += bell(radius*3.11);
    }
    var tail: f32 = bell((p.x-1.531-1.31*sin(p.z*0.917+0.411*sin(current)))*1.119);
    wash += 1.11*tail;
    var e: vec2f = vec2f(0.043,0.0);
    var n: vec3f = normalize(vec3f(h-swell(p.xz+e),1.117-0.191*sat(wash),h-swell(p.xz+e.yx)));
    var r: vec3f = reflect(ray,n);
    r.y = max(0.001,r.y);
    r = normalize(r);
    var mirrorHit: vec4f = solidsAt(p,r,91.0);
    var sky: vec3f = sparkle(p,r,mirrorHit);
    var f: f32 = 0.13+0.83*pow(sat(1.0+dot(n,ray)),4.71);
    var water: vec3f = mix(vec3f(0.013,0.057,0.097)*sq(0.31+h),sky,f);
    var q: vec2f = p.xz;
    var curl: f32 = noise2(q*2.11+vec2f(0.29*cos(current),0.47*sin(current)));
    var radial: f32 = 4.17*q.y+4.0*current;
    var flow: vec2f = vec2f(sin(radial),cos(radial))*0.19;
    var breaker: f32 = noise2(q*3.71+flow*2.11+vec2f(curl));
    var small: f32 = noise2(q*21.13+flow*3.13);
    var levelSet: f32 = breaker+0.267*curl+0.111*small;
    var cell: f32 = bell((levelSet-0.691)*27.17)+0.671*bell((levelSet-0.913)*37.71);
    wash *= 0.23+1.11*breaker+0.41*small;
    var foam: f32 = sat(white*0.51+(0.719*cell+0.131*small)*wash);
    water += vec3f(0.013,0.151,0.213)*sat(wash)*curl;
    water = mix(water,vec3f(0.361,0.613,0.831)*(0.671+0.331*small),foam);
    water += vec3f(0.51,0.691,0.871)*sat(wash)*pow(sat(dot(r,normalize(vec3f(0.31,0.33,1.0)))),91.0);
    var flameDist: f32 = r.x*0.7+0.3*ray.x+(p.x-1.041)/max(2.1,11.97-p.z)*r.z;
    var glint: f32 = smoothstep(0.491,0.771,small*0.33+0.51*breaker+0.31*curl);
    var fire: f32 = bell(flameDist*11.1)*1.17;
    fire += bell((r.x+0.21*r.z+0.031*p.x)*9.31);
    water += hue()*uniforms.lamps*glint*glint*fire*(0.73+small);
    return vec4f(water,dist);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
