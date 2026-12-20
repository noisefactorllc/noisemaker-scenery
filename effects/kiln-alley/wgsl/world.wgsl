// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    heat: f32,
    glaze: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var clayTex: texture_2d<f32>;
@group(0) @binding(4) var hillsTex: texture_2d<f32>;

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

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.107+1.317*(uniforms.approach-0.5)+0.113*sin(2.0*t);
    return vec3f(0.517+0.651*(uniforms.travel-0.5),1.117+0.411*(uniforms.altitude-0.5)+gradeY(z),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = turnTime();
    var narrow: f32 = 1.0-smoothstep(0.69,1.41,uniforms.resolution.x/uniforms.resolution.y);
    var lens: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.397);
    var yz: vec2f = turn(vec2f(lens.y,1.071-0.33*narrow),-0.091+0.021*cos(2.0*t));
    var xz: vec2f = turn(vec2f(lens.x,yz.y),0.157+0.059*sin(t)+0.022*narrow);
    return normalize(vec3f(xz.x,yz.x,max(0.003,xz.y)));
}
fn kilnID(z: f32) -> f32 { return clamp(floor((z-3.931)/3.371+0.5),0.0,4.0); }
fn mouth(k: f32) -> vec3f {
    var z: f32 = 3.931+3.371*k;
    return vec3f(-1.861,gradeY(z)+0.971,z);
}
fn flameTint() -> vec3f { return vec3f(1.0,0.211,0.017); }
fn glow(k: f32) -> f32 {
    var t: f32 = turnTime();
    var f: f32 = 0.131*sin(t*8.0+k*2.71)+0.071*cos(t*13.0-k*1.71)+0.037*sin(t*19.0+k*9.17);
    return (0.51+1.19*uniforms.heat+f)*(0.471+0.27*cos(3.511*k)+0.27*bell(k*9.1));
}

fn clayAt(q: vec2f) -> vec4f {
    var st: vec2f = abs(fract(q/9.0)*2.0-vec2f(1.0));
    return textureLoad(clayTex,vec2i(st*959.99),0);
}
fn fireSpread(z: f32, k: f32) -> f32 {
    var offset: f32 = z-mouth(k).z;
    if (k==0.0 && offset<0.0) { return 1.0; }
    if (k==4.0 && offset>0.0) { return 1.0; }
    return 1.0-smoothstep(1.171,1.6855,abs(offset));
}
fn flameLight(p: vec3f, n: vec3f, ray: vec3f, albedo: vec3f, wet: f32) -> vec3f {
    var k: f32 = kilnID(p.z);
    var source: vec3f = mouth(k);
    var delta: vec3f = source-p;
    var dist: f32 = dot(delta,delta);
    var lightDir: vec3f = delta*inverseSqrt(max(dist,0.00001));
    var r: vec3f = reflect(ray,n);
    var align: f32 = sat(dot(lightDir,r));
    var spread: f32 = fireSpread(p.z,k);
    var power: f32 = glow(k)*1.971*spread/(0.79+dist);
    var sky: vec3f = vec3f(0.381,0.471,0.617)*(0.31+0.61*sat(0.47+0.53*n.y));
    var ambient: f32 = 0.41+0.591*smoothstep(0.13,1.71,1.591-p.x);
    var c: vec3f = albedo*sky*ambient;
    c += flameTint()*power*(albedo*(0.53+1.51*sat(dot(n,lightDir)))+vec3f(wet*pow(align,17.0)*1.71));
    c += vec3f(0.211,0.237,0.279)*ambient*wet*pow(sat(dot(r,normalize(vec3f(0.041,0.491,1.0)))),11.71);
    return c;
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

fn hearth(eye: vec3f, ray: vec3f, start: f32, stopT: f32, back: vec3f, id: f32) -> vec3f {
    var depth: f32 = stopT;
    var c: vec3f = back;
    var t: f32 = turnTime();
    for (var j: i32 = 0; j<8; j++) {
        var k: f32 = f32(j);
        var u: f32 = f32(j%3)-1.0;
        var row: f32 = floor(k/3.0);
        var base: vec3f = vec3f(-0.901+0.189*u,-0.719+0.157*row,0.071*sin(3.71*k));
        var dir: vec3f = normalize(vec3f(0.093*cos(k*9.11),0.057*sin(k*4.931)-0.041,1.0));
        if (row==1.0) {
            base = vec3f(-0.879,-0.559+0.023*u,0.317*u);
            dir = normalize(vec3f(1.0,0.111*cos(4.71*k),0.171*u));
        }
        var o: vec3f = eye-base;
        var rad: f32 = 0.099+0.011*sin(1.731*k);
        var len: f32 = 0.371+0.033*cos(11.71*k);
        var side: f32 = dot(o,dir);
        var slope: f32 = dot(ray,dir);
        var v: vec3f = ray-dir*slope;
        var a: vec3f = o-dir*side;
        var A: f32 = max(dot(v,v),0.000001);
        var B: f32 = dot(v,a);
        var h: f32 = B*B-A*(dot(a,a)-rad*rad);
        if (h<0.0) { continue; }
        var root: f32 = sqrt(h);
        var inv: f32 = 1.0/(slope+0.0000001);
        var cap: f32 = -side*inv-abs(inv)*len;
        var s: f32 = max(cap,(-B-root)/A);
        if (s>=depth || s<start || s>min((-B+root)/A,-side*inv+abs(inv)*len)) { continue; }
        depth = s;
        var n: vec3f = normalize(a+v*s);
        if (cap>=s) { n = -sign(slope)*dir; }
        var p: vec3f = eye+ray*s;
        var coal: vec4f = clayAt(vec2f(dot(p,dir)*0.611,p.y+0.47*p.z));
        var hot: f32 = smoothstep(0.47,0.61,coal.y)*sq(coal.w);
        var rim: f32 = pow(sat(1.0+dot(ray,n)),3.0);
        var rings: f32 = 0.5+0.5*cos(437.17*length(a+v*s)+5.71*coal.y);
        hot += 0.311*rings*coal.y*abs(dot(n,dir));
        c = vec3f(0.017,0.009,0.004)+vec3f(2.37,0.211,0.003)*(0.071*coal.z+2.71*hot+1.11*rim+0.117*coal.x)*glow(id);
    }
    var shear: f32 = 0.231*sin(t*3.0+id);
    var stepT: f32 = min(1.911,max(0.0,depth-start))/13.0;
    var sum: vec3f = vec3f(0.0);
    var tau: f32 = 1.0;
    for (var j: i32 = 0; j<13; j++) {
        var q: vec3f = eye+ray*(start+(f32(j)+0.5)*stepT);
        var y: f32 = q.y+0.811;
        var st: vec2f = vec2f(q.z+0.531*q.x,y);
        var s: vec4f = clayAt(vec2f(st.x*0.69+id,st.y*0.43-9.0*fract(uniforms.time)));
        var sw: vec4f = clayAt(vec2f(st.x*1.61+0.51*s.x+1.39,st.y*0.81-9.0*fract(uniforms.time)+s.y*0.19));
        var plume: f32 = sq((q.z+shear*y+0.33*(s.x-0.47))*1.63)+sq((q.x+0.937)*3.011);
        var field: f32 = 1.081-0.863*y-plume+1.311*(s.x-0.5)+0.471*(sw.y-0.5)+0.31*(s.y-0.5);
        var tongues: f32 = bell((field-0.19)*9.31);
        var density: f32 = smoothstep(-0.131,0.341,field);
        var hue: vec3f = mix(vec3f(1.617,0.121,0.003),vec3f(4.711,2.171,0.097),smoothstep(0.13,0.711,field));
        hue += vec3f(2.31,0.971,0.053)*tongues;
        var a: f32 = 1.0-exp(-stepT*(7.91+2.11*uniforms.heat)*density);
        sum += hue*a*tau;
        tau *= 1.0-a;
    }
    return c*tau+sum*glow(id)*0.877;
}

fn brick(p: vec3f, n: vec3f, ray: vec3f, uv: vec2f, pattern: vec2f, age: f32) -> vec3f {
    var m: vec4f = clayAt(uv*0.771);
    var s: vec4f = clayAt(uv*3.11);
    var t: vec2f = pattern;
    t.x += 0.491*floor(t.y);
    var edge: vec2f = abs(fract(t)-vec2f(0.5));
    var joint: f32 = 0.5-max(edge.x,edge.y);
    var seed: f32 = hashCell(floor(t));
    var erosion: f32 = smoothstep(0.013,0.079,joint+0.19*(s.y-0.51)+0.051*(m.z-0.5));
    var cool: f32 = sat(m.x*1.711-0.39+0.11*seed);
    var base: vec3f = mix(vec3f(0.211,0.059,0.021),vec3f(0.319,0.179,0.113),seed);
    base = mix(base,vec3f(0.039,0.031,0.029),sat(0.791*cool+age));
    base *= (0.531+0.73*s.z)*(0.41+0.89*s.y);
    base += vec3f(0.31,0.31,0.241)*smoothstep(0.71,0.83,m.y+0.13*s.z);
    var tangent: vec3f = normalize(cross(n,vec3f(0.211,0.619,0.781)));
    var b: vec3f = cross(n,tangent);
    var g: vec3f = normalize(n+(s.y-0.5)*tangent*0.73+(s.x-0.5)*b*0.79+(0.91-erosion)*tangent*0.41);
    var wet: f32 = sat(m.x+0.31*s.y-0.411);
    return flameLight(p,g,ray,base,wet)*(0.211+0.79*erosion);
}
fn paving(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    var down: f32 = 0.117*ray.z-ray.y;
    if (down<=0.0) { return hit; }
    var start: f32 = eye.y-gradeY(eye.z);
    var d: f32 = (start-0.071)/down;
    if (d>=hit.w) { return hit; }
    // Traverse the individual raised bricks in downhill order. The mortar bed
    // catches rays passing between their bevelled, rain-polished edges.
    var freq: vec2f = vec2f(3.071,5.311);
    var grid: vec2f = vec2f(0.0);
    var tile: vec2f = vec2f(0.0);
    var vel: vec2f = ray.xz*freq;
    var stepDir: vec2f = step(vec2f(0.0),vel);
    var h: f32 = 0.011;
    var bed: f32 = (start-h)/down;
    for (var i: i32 = 0; i<9; i++) {
        var xy: vec2f = (eye.xz+d*ray.xz)*freq;
        xy.x += 0.491*floor(xy.y);
        var cell: vec2f = floor(xy);
        var delta: vec2f = (cell+stepDir-xy)/(vel+vec2f(0.0000001));
        var stopT: f32 = min(bed,d+min(delta.x,delta.y));
        var height: f32 = 0.031+0.027*hashCell(cell);
        var top: f32 = max(d,(start-height)/down);
        if (top<=stopT) {
            var edge: vec2f = abs(xy+(top-d)*vel-cell-vec2f(0.5));
            var roundoff: f32 = 0.013*smoothstep(0.391,0.499,max(edge.x,edge.y));
            d = min(stopT,max(top,(start-height+roundoff)/down));
            h = height;
            break;
        }
        d = min(bed,stopT+0.000031);
        if (d>=min(hit.w,bed)) { break; }
    }
    if (d>=hit.w) { return hit; }
    var p: vec3f = eye+ray*d;
    grid = p.xz*freq;
    tile = grid;
    tile.x += 0.491*floor(tile.y);
    var f: vec2f = fract(tile)-vec2f(0.5);
    var wall: vec2f = smoothstep(vec2f(0.427),vec2f(0.498),abs(f))*sign(f);
    var n: vec3f = normalize(vec3f(wall.x*0.817,1.0,wall.y*0.817-0.117));
    var s: vec4f = clayAt(p.xz*1.71);
    var m: vec4f = clayAt(p.xz*0.591);
    var c: vec3f = brick(p,n,ray,p.xz,grid,-0.311);
    var puddle: f32 = smoothstep(0.379,0.667,m.y-3.11*h+0.091*s.y-0.21*length(wall));
    var r: vec3f = reflect(ray,normalize(vec3f(0.11*(s.y-0.5),1.0,0.077*(m.y-0.5)-0.117)));
    var dir: vec3f = normalize(mouth(kilnID(p.z))-p);
    var light: f32 = 0.171+0.73*sq(sat(r.z));
    var wet: vec3f = vec3f(0.317,0.381,0.419)*light;
    var attenuation: f32 = fireSpread(p.z,kilnID(p.z));
    wet += flameTint()*attenuation*6.71*pow(sat(dot(r,dir)),19.0)*glow(kilnID(p.z));
    c = mix(c,wet,0.811*puddle);
    c *= 0.37+0.61*smoothstep(0.017,0.43,1.139-p.x);
    var stack: f32 = abs(fract((p.z-5.597)/3.371+0.5)-0.5);
    c *= 1.0-0.771*smoothstep(4.61,5.2,p.z)*(1.0-smoothstep(0.06,0.19,stack))*(1.0-smoothstep(-1.41,-0.71,p.x));
    c *= 1.0-0.77*bell(length(p.xz-vec2f(-1.191,6.317))*3.717);
    return vec4f(c,d);
}
fn firebox(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    if (ray.x> -0.001) { return hit; }
    var depth: f32 = (-1.861-eye.x)/ray.x;
    if (depth>hit.w) { return hit; }
    var p: vec3f = eye+depth*ray;
    if (p.z>18.1) { return hit; }
    var rise: f32 = p.y-gradeY(p.z);
    if (rise>1.31) {
        var o: vec2f = vec2f(eye.x+3.711,eye.y-gradeY(eye.z)-1.31);
        var v: vec2f = vec2f(ray.x,ray.y-0.117*ray.z);
        var a: f32 = dot(v,v);
        var b: f32 = dot(o,v);
        var h: f32 = b*b-a*(dot(o,o)-1.85*1.85);
        if (h<0.0) { return hit; }
        depth = (-b-sqrt(h))/a;
        p = eye+depth*ray;
        if (p.z>18.1 || depth>=hit.w) { return hit; }
    }
    var k: f32 = kilnID(p.z);
    var q: vec3f = p-mouth(k);
    var radial: vec2f = vec2f(q.z,max(0.0,q.y));
    var r: f32 = length(radial);
    if (r>1.289 || q.y< -0.881) {
        var u: f32 = max(p.y-gradeY(p.z)-1.31,0.0);
        var n: vec3f = normalize(vec3f(p.x+3.711,u,-0.117*u));
        var uv: vec2f = vec2f(p.z,q.y-q.x);
        var c: vec3f = brick(p,n,ray,uv,uv*vec2f(2.75,5.71),0.111);
        c *= 0.81+0.191*noise2(uv*11.1);
        c += vec3f(0.071,0.091,0.004)*smoothstep(0.53,0.691,clayAt(uv).x);
        return vec4f(c,depth);
    }
    var start: vec3f = mouth(k);
    var ro: vec3f = eye-start;
    var n: vec3f = vec3f(1.0,0.0,0.0);
    var reach: f32 = depth;
    var enter: f32 = depth;
    for (var j: i32 = 0; j<5; j++) {
        var layer: f32 = f32(j);
        var rad: f32 = 1.091-0.131*min(layer,3.0);
        var t: f32 = (-0.097*layer-ro.x)/ray.x;
        var here: vec3f = ro+ray*t;
        if (length(vec2f(max(here.y,0.0),here.z))>=rad) {
            reach = t;
            n = vec3f(1.0,0.0,0.0);
            break;
        }
        var endX: f32 = 0.097*(layer+1.0);
        if (j==4) { endX = 1.913; enter = t; }
        reach = (-endX-ro.x)/ray.x;
        var farP: vec3f = ro+ray*reach;
        if (farP.y< -0.813 || length(vec2f(max(farP.y,0.0),farP.z))>rad) {
            var a: f32 = dot(ray.yz,ray.yz);
            var b: f32 = dot(ro.yz,ray.yz);
            var disc: f32 = b*b-a*(dot(ro.yz,ro.yz)-rad*rad);
            var top: f32 = (-b+sqrt(max(0.0,disc)))/max(a,0.0000001);
            var side: f32 = (sign(ray.z)*rad-ro.z)/(ray.z+0.0000001);
            var floorT: f32 = (-0.813-ro.y)/(ray.y+0.0000001);
            if (ray.y<0.0 && floorT>t && floorT<reach) { reach = floorT; n = vec3f(0.0,1.0,0.0); }
            if (ro.y+side*ray.y<=0.0 && side>t && side<reach) { reach=side; n=vec3f(0.0,0.0,-1.0); }
            if (ro.y+top*ray.y>0.0 && top>t && top<reach) { reach=top; n=normalize(vec3f(0.0,-ro.yz-top*ray.yz)); }
            break;
        }
    }
    if (reach>hit.w) { return hit; }
    var wall: vec3f = ro+reach*ray;
    var wp: vec3f = eye+ray*reach;
    var axis: vec2f = vec2f(wall.z,max(0.0,wall.y));
    var angle: f32 = atan2(axis.y,axis.x);
    var radius: f32 = length(axis);
    var pattern: vec2f = vec2f(angle*6.37,(radius-0.697)*7.633);
    if (wall.y<0.0) { pattern.x = wall.y*5.631; }
    if (n.x<0.71) { pattern.y = wall.x*5.171; }
    var c: vec3f = brick(wp,n,ray,vec2f(wall.z+wall.x,wall.y),pattern,0.09);
    c *= 0.49+0.51*sat(1.131+wall.x);
    c += flameTint()*(0.09+0.19*sat(-wall.x))*glow(k)*sat(1.19-0.71*radius);
    if (wall.x< -0.381) {
        c = hearth(ro,ray,max(enter,depth-0.31/ray.x),reach,c,k);
    }
    return vec4f(c,reach);
}

// Integrate tilted plumes in the lee of each stack before the forward particles.
fn ash(eye: vec3f, ray: vec3f, bg: vec3f, stopT: f32) -> vec3f {
    if (ray.y<0.109 || ray.x>0.211) { return bg; }
    var color: vec3f = bg;
    var t: f32 = turnTime();
    for (var i: i32 = 1; i >= 0; i--) {
        var k: f32 = f32(i);
        var z: f32 = 9.761+5.971*k;
        var x: f32 = -3.711-0.417*k;
        var h: f32 = 4.951+0.117*z+0.811*k;
        var dist: f32 = (z-eye.z)/max(0.01,ray.z);
        var p: vec3f = eye+ray*dist-vec3f(x,h,z);
        if (p.y< -0.611 || dist>stopT+1.931) { continue; }
        var sigma: f32 = 0.317+max(0.0,p.y)*0.517;
        var center: f32 = p.x-0.917*p.y;
        if (abs(center)>sigma*2.731) { continue; }
        var flow: f32 = p.y*0.611-9.0*fract(uniforms.time);
        var puff: vec4f = clayAt(vec2f(center*0.61+0.127*k,flow));
        var curl: vec4f = clayAt(vec2f(center*1.171+puff.y,flow+0.171*puff.x));
        var shear: f32 = 0.17*sin(2.0*t+1.71*p.y+k)*p.y;
        var density: f32 = bell((center+shear+(puff.x-0.5)*1.371*sigma)/sigma);
        density *= smoothstep(-0.19,0.281,p.y)*smoothstep(-0.611,0.47,stopT-dist);
        density *= sat(0.131+1.311*puff.x+0.931*(curl.y-0.511))*exp(-0.411*max(0.0,p.y));
        color = mix(color,vec3f(1.071,1.139,1.161)*(0.671+0.711*curl.x),sat(density));
    }
    return color;
}
fn buildings(eye: vec3f, ray: vec3f) -> vec4f {
    var hit: vec3f = trace(eye,ray,47.0);
    if (hit.y<0.0) {
        var st: vec2f = (ray.xy/max(0.001,ray.z)+vec2f(1.313,0.0))/vec2f(2.19,0.911);
        return vec4f(textureLoad(hillsTex,vec2i(clamp(st,vec2f(0.0),vec2f(0.99991))*vec2f(1280.0,384.0)),0).rgb,hit.x);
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

    var tex: vec2f = q.xy;
    if (edge.x<min(edge.y,edge.z)) { tex = q.zy; }
    if (edge.y<min(edge.z,edge.x)) { tex = q.xz; }
    if (key==3.0) {
        var stone: vec3f = brick(p,normal,ray,tex,tex*vec2f(3.911,7.91),0.0);
        return vec4f(stone,hit.x);
    }
    var m: vec4f = clayAt(tex*vec2f(1.631,0.31));
    var c: vec3f = vec3f(0.111,0.041,0.019)*(0.31+1.91*m.x)*(0.41+0.71*m.y);
    if (key==4.0) {
        var local: vec2f = vec2f(q.x+q.z,q.y);
        var cell: vec2f = fract(local*vec2f(0.581,0.811)+vec2f(0.5));
        var panel: vec2f = abs(cell-vec2f(0.5));
        var beam: f32 = smoothstep(0.419,0.477,max(panel.x,panel.y));
        var windowBox: f32 = 1.0-smoothstep(0.29,0.319,max(panel.x,panel.y));
        var bars: vec2f = abs(fract(local*vec2f(9.31,4.51))-vec2f(0.5));
        var glass: f32 = windowBox*(1.0-smoothstep(0.281,0.411,max(bars.x,bars.y)));
        var plaster: vec3f = vec3f(0.617,0.51,0.39)*(0.571+0.531*m.x);
        c = mix(plaster,vec3f(0.079,0.041,0.037),max(beam,windowBox));
        c += vec3f(0.415,0.51,0.61)*glass;
    }
    if (key==2.0) {
        var ridge: f32 = sin(51.117*tex.x);
        c = vec3f(0.091,0.081,0.071)*(0.51+0.41*ridge);
        normal = normalize(normal+u.xyz*ridge*0.619);
    }
    c = flameLight(p,normal,ray,c,0.13);
    return vec4f(c,hit.x);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var scene: vec4f = buildings(eye,ray);
    scene = paving(eye,ray,scene);
    scene = firebox(eye,ray,scene);
    var haze: f32 = 0.0131*(0.731+0.611*clayAt((ray.xy+vec2f(0.071*sin(turnTime()),0.081*cos(turnTime())))*vec2f(2.171,5.171)).y);
    var mist: f32 = 1.0-exp(-haze*max(scene.w-7.137,0.0));
    var veil: vec3f = mix(scene.rgb,vec3f(0.591,0.661,0.731),mist);
    return vec4f(ash(eye,ray,veil,scene.w),scene.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
