// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    revolve: f32,
    tide: f32,
    basalt: f32,
    rain: f32,
    patina: f32,
    ember: f32,
    storm: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var duskTex: texture_2d<f32>;
@group(0) @binding(2) var bedTex: texture_2d<f32>;
@group(0) @binding(3) var frameTex: texture_2d<f32>;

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

fn tauTime() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tauTime();
    return vec3f(1.671*(uniforms.travel-0.5)+0.091*cos(2.0*t),0.461+0.417*uniforms.altitude+0.037*sin(2.0*t),1.191*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tauTime();
    var narrow: f32 = 1.0-smoothstep(0.69,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.231);
    var yz: vec2f = turn(vec2f(film.y,1.091-0.041*narrow),-0.059-0.011*cos(2.0*t)-0.11*narrow);
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.181*(uniforms.travel-0.5)-0.133*narrow);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn center() -> vec3f { return vec3f(1.391,2.493,7.931); }
fn solar() -> vec3f { return normalize(vec3f(-0.649,0.057,1.0)); }
fn seaLevel() -> f32 { return 0.079*(uniforms.tide-0.5)+0.013*sin(tauTime()*2.0); }

fn sky(d: vec3f) -> vec3f {
    if (d.y< -0.011) { return vec3f(0.019,0.031,0.057); }
    var a: f32 = 0.0;
    if (dot(d.xz,d.xz)>1e-9) { a=atan2(d.x,d.z); }
    var w: f32 = sign(a)*(sqrt(1.217*1.217+7.6983706*abs(a))-1.217)/3.8491853;
    var v: f32 = (sqrt(0.371*0.371+2.516*abs(d.y))-0.371)/1.258;
    var q: vec2f = vec2f(960.0*(1.0+w)-0.5,clamp(v*576.0-0.5,0.0,574.99));
    var f: vec2f = fract(q);
    var u: i32 = (i32(floor(q.x))+1920)%1920;
    var j: i32 = (u+1)%1920;
    var y: i32 = i32(q.y);
    var b: vec3f = mix(textureLoad(duskTex,vec2i(u,y),0).rgb,textureLoad(duskTex,vec2i(j,y),0).rgb,f.x);
    var c: vec3f = mix(textureLoad(duskTex,vec2i(u,y+1),0).rgb,textureLoad(duskTex,vec2i(j,y+1),0).rgb,f.x);
    return mix(b,c,f.y);
}

fn sphereAt(p: vec3f, ray: vec3f, r: f32) -> f32 {
    var m: f32 = -dot(ray,p);
    var h: vec3f = p+m*ray;
    var d: f32 = r*r-dot(h,h);
    if (d<0.0) { return 1000.0; }
    return m-sqrt(d);
}
fn oxide(p: vec3f, n: vec3f, ray: vec3f, marks: f32) -> vec3f {
    var uv: vec2f = vec2f(p.x+0.73*p.z,p.y-0.611*p.z);
    var grain: f32 = noise2(uv*109.0);
    var mottled: f32 = fbm(uv*17.3+vec2f(0.217*grain));
    var green: f32 = smoothstep(0.57,0.77,mottled+0.17*(uniforms.patina-0.5));
    var normal: vec3f = normalize(n+0.079*vec3f(grain-0.5,mottled-0.5,grain-0.5));
    var r: vec3f = reflect(ray,normal);
    var key: vec3f = center()-p;
    var d: f32 = length(key);
    var g: vec3f = key/max(d,0.001);
    var warm: vec3f = vec3f(1.0,0.417,0.091);
    var lamp: f32 = 0.317+1.311*uniforms.ember;
    var diffuse: f32 = sat(dot(normal,g));
    var sheen: f32 = pow(sat(dot(r,g)),27.1);
    var halo: f32 = 0.61*bell((r.y-0.11)*7.31)+0.57*bell((r.x+0.71)*11.7);
    var env: vec3f = sky(r);
    var c: vec3f = env*vec3f(1.0,0.671,0.331);
    c += warm*lamp*(0.49*diffuse+7.71*sheen)/(0.711+sq(d));
    var glint: f32 = bell((r.y+0.31)*7.11)+halo;
    c += warm*(0.079+0.711*sq(grain))*glint;
    c += vec3f(0.231,0.317,0.491)*bell((r.y-0.571)*5.31)*sq(grain);
    c *= 0.419+0.951*sq(mottled+0.217);
    c += vec3f(0.171,0.117,0.079)*sq(0.23+mottled);
    c += vec3f(0.057,0.079,0.141)*sat(normal.y);
    c += vec3f(1.871,0.971,0.311)*bell(dot(ray,normal)*11.31)*grain;
    c = mix(c,vec3f(0.031,0.103,0.093)*sq(grain+0.39),green);
    return c+warm*marks*(0.591+0.41*lamp);
}
fn jewel(p: vec3f, n: vec3f, ray: vec3f, id: f32) -> vec3f {
    var inside: vec3f = refract(ray,n,0.691);
    var w: vec3f = reflect(ray,n);
    var q: vec3f = p-center();
    var t: f32 = tauTime();
    var a: f32 = fbm(vec2f(6.711*q.x+inside.x*1.771,3.671*q.y+inside.y)+vec2f(0.311*sin(t),0.471*cos(t)));
    var amber: f32 = fbm(q.xy*21.17+vec2f(3.711*a));
    var caustic: f32 = bell((a+0.217*amber-0.671)*41.19);
    var light: f32 = 0.43+1.371*uniforms.ember;
    var spark: vec3f = vec3f(1.0,0.331,0.013);
    var fresnel: f32 = pow(sat(1.0+dot(ray,n)),3.171);
    var c: vec3f = spark*light*(0.041+0.911*caustic+sq(a)*0.97+3.11*sq(sat(-n.y)));
    c += vec3f(3.31,1.47,0.171)*pow(sat(dot(n,normalize(vec3f(-0.371,-0.57,-0.611)))),9.71);
    c *= 0.271+1.171*sq(amber+0.271);
    c += sky(w)*(0.711+fresnel);
    c += vec3f(1.131,0.571,0.19)*bell((n.y-0.19)*47.31)*sq(amber);
    c += vec3f(2.19,2.39,3.71)*pow(sat(dot(w,normalize(vec3f(-0.391,0.791,-0.41)))),37.1);
    return c;
}
// Annular bronze ribs. The outer cylinder is clipped by the end faces
// before cutting the inner cylinder, preserving both sides of each band.
fn instrument(eye: vec3f, ray: vec3f, scene: vec4f) -> vec4f {
    var origin: vec3f = eye-center();
    var nearT: f32 = sphereAt(origin,ray,1.91);
    if (nearT>scene.a || nearT<0.0) { return scene; }
    var depth: f32 = scene.a;
    var id: i32 = -1;
    var normal: vec3f = vec3f(0.0);
    var mark: f32 = 0.0;
    var gem: vec3f = vec3f(0.0);
    var radius: f32 = 0.331;
    var glass: f32 = sphereAt(origin,ray,radius);
    if (glass<depth) { id=9; depth=glass; }
    for (var k: i32 = 0; k<6; k++) {
        var az: vec4f = textureLoad(frameTex,vec2i(0,k),0);
        var up: vec4f = textureLoad(frameTex,vec2i(1,k),0);
        var axis: vec4f = textureLoad(frameTex,vec2i(2,k),0);
        var n: vec3f = axis.xyz;
        var z: f32 = dot(origin,n);
        var dz: f32 = dot(ray,n);
        var p: vec3f = origin-z*n;
        var d: vec3f = ray-dz*n;
        var f: f32 = max(0.0000001,dot(d,d));
        var mid: f32 = -dot(p,d)/f;
        var foot: vec3f = p+mid*d;
        var r2: f32 = dot(foot,foot);
        var ro: f32 = az.w+up.w;
        var ri: f32 = az.w-up.w;
        var os: f32 = ro*ro-r2;
        var hole: f32 = ri*ri-r2;
        if (os>0.0) {
            var span: f32 = sqrt(os/f);
            var gap: f32 = sqrt(max(0.0,hole)/f);
            var inv: f32 = 1.0/(dz+1e-8);
            var start: f32 = -z*inv-axis.w*abs(inv);
            var endT: f32 = -z*inv+axis.w*abs(inv);
            var t: f32 = max(mid-span,start);
            if (t>mid-gap && t<mid+gap) { t=mid+gap; }
            if (t<min(depth,min(endT,mid+span)) && t>0.0) {
                id=k;
                depth=t;
                var q: vec3f = origin+ray*t;
                var v: f32 = dot(q,n);
                var u: vec3f = q-v*n;
                var r: f32 = length(u);
                var a: vec3f = normalize(u)*sign(r-az.w);
                var bevel: f32 = smoothstep(-0.0061,0.0061,abs(v)-axis.w-abs(r-az.w)+up.w);
                normal = normalize(mix(a,n*sign(v),bevel)+vec3f(0.000001));
                var phi: f32 = atan2(dot(u,up.xyz),dot(u,az.xyz));
                var angle: f32 = phi/6.283185307+0.5;
                var divisions: f32 = angle*180.0;
                var tick: f32 = abs(fract(divisions+0.5)-0.5);
                var quarter: f32 = 1.0-smoothstep(0.041,0.091,abs(fract(divisions/5.0+0.5)-0.5));
                var coord: f32 = sat(abs(r-az.w)/up.w);
                var edge: f32 = mix(sat(abs(v)/axis.w),coord,bevel);
                var etch: f32 = (1.0-smoothstep(0.051,0.173,tick))*smoothstep(0.49-0.71*quarter,0.811-0.71*quarter,edge);
                mark = 0.813*etch+0.411*bell((edge-0.89)*57.3);
                if (k>=4) { mark=0.061; }
            }
        }
        if (k<4) {
            var a: f32 = tauTime()+1.217*f32(k)+2.11*uniforms.revolve;
            if (k==0) { a=0.321; }
            var pin: vec3f = (az.xyz*cos(a)+up.xyz*sin(a))*az.w;
            for (var j: i32 = 0; j<2; j++) {
                var bead: vec3f = pin*(2.0*f32(j)-1.0);
                var size: f32 = 0.067-0.004*f32(k);
                var t: f32 = sphereAt(origin-bead,ray,size);
                if (t<depth) { id=10+k; depth=t; gem=bead; radius=size; }
            }
        }
    }
    // Extend the pedestal through the globe. The rocking rings clear this axis.
    var axis: vec3f = vec3f(0.0,1.0,0.0);
    var finial: vec3f = axis*1.739;
    var capT: f32 = sphereAt(origin-finial,ray,0.059);
    if (capT<depth) {
        depth = capT;
        normal = normalize(origin+capT*ray-finial);
        id = 7;
        mark = 0.41;
    }
    var foot: vec3f = origin-axis*dot(origin,axis);
    var delta: vec3f = ray-axis*dot(ray,axis);
    var scale: f32 = max(1.0e-8,dot(delta,delta));
    var m: f32 = -dot(foot,delta)/scale;
    var radial: vec3f = foot+delta*m;
    var disc: f32 = sq(0.019)-dot(radial,radial);
    if (disc>0.0) {
        var t: f32 = m-sqrt(disc/scale);
        var y: f32 = dot(origin+t*ray,axis);
        if (t>0.0 && t<depth && y<1.739 && y> -0.571) {
            id=7;
            normal=normalize(foot+t*delta);
            mark=0.21;
            depth=t;
        }
    }
    if (id<0) { return scene; }
    var p: vec3f = eye+depth*ray;
    if (id>=9) {
        var n: vec3f = normalize(p-center()-gem);
        return vec4f(jewel(p,n,ray,f32(id)),depth);
    }
    return vec4f(oxide(p,normal,ray,mark),depth);
}
fn spindle(p: vec3f) -> f32 {
    var y: f32 = p.y;
    var radial: f32 = length(p.xz);
    var r: f32 = 0.291+0.571*exp(-7.19*max(0.0,y-0.37));
    r += 0.021*cos(33.1*y)+0.079*bell((y-0.873)*14.0);
    var angle: f32 = 0.0;
    if (radial>0.001) { angle=atan2(p.x,p.z); }
    r += 0.051*sq(cos(angle*6.0))*bell((y-0.671)*5.11);
    var scroll: f32 = abs(sin(angle*6.0));
    r += 0.037*bell((scroll-0.39-0.17*sin(y*17.71))*13.71)*bell((y-0.67)*4.71);
    var under: f32 = max(radial-r,max(y-1.13,0.33-y));
    var flange: f32 = max(radial-0.791,abs(y-0.319)-0.071);
    var shaft: f32 = max(radial-0.079,abs(y-1.631)-0.57);
    var crown: f32 = max(radial-(0.141+0.041*cos(y*33.0)),abs(y-2.111)-0.131);
    return min(min(flange,under),min(crown,shaft));
}
fn baseAt(eye: vec3f, ray: vec3f, scene: vec4f) -> vec4f {
    var origin: vec3f = eye-vec3f(center().x,0.0,center().z);
    var t: f32 = sphereAt(origin-vec3f(0.0,1.17,0.0),ray,1.39);
    if (t<0.0 || t>scene.a) { return scene; }
    for (var i: i32 = 0; i<59; i++) {
        var p: vec3f = origin+t*ray;
        var f: f32 = spindle(p);
        if (f<0.0019) {
            var h: vec3f = vec3f(0.0021,0.0,0.0);
            var n: vec3f = normalize(vec3f(spindle(p+h)-spindle(p-h),spindle(p+h.yxz)-spindle(p-h.yxz),spindle(p+h.zyx)-spindle(p-h.zyx))+vec3f(0.00001));
            var rib: f32 = sq(cos(p.y*37.71));
            var metal: vec3f = oxide(eye+t*ray,n,ray,0.039*rib);
            var bronze: vec3f = vec3f(0.417,0.231,0.071)*sq(sat(-n.x*0.71+n.y*0.711));
            var age: f32 = fbm(vec2f(p.x*17.71+p.y*4.311,p.z*11.311));
            metal *= vec3f(0.711,0.53,0.291)*(0.59+0.53*age);
            metal += bronze+vec3f(0.11,0.217,0.191)*smoothstep(0.57,0.83,age);
            return vec4f(metal,t);
        }
        t += max(0.0011,0.341*f);
        if (t>=scene.a || t>14.0) { break; }
    }
    return scene;
}

fn atlas(p: vec2f) -> vec4f {
    var cell: vec2f = ((p+vec2f(7.0,1.0))/vec2f(14.0,15.0))*768.0-vec2f(0.5);
    var q: vec2f = clamp(cell,vec2f(0.0),vec2f(766.991));
    var a: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    var x: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var y: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1,1),0),f.x);
    return mix(x,y,f.y);
}
fn lava(p: vec3f, n: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var d: f32 = length(p-center());
    var lamp: vec3f = (center()-p)/max(0.001,d);
    var q: vec2f = p.xz+vec2f(0.31*p.y,p.y*1.71);
    var rock: f32 = fbm(q*17.0);
    var grit: f32 = noise2(q*127.0);
    var normal: vec3f = normalize(n+vec3f(rock-0.49,grit-0.49,grit-0.49)*0.31);
    var fresnel: f32 = pow(sat(1.0+dot(ray,normal)),3.0);
    var r: vec3f = reflect(ray,normal);
    var wet: f32 = 1.0-smoothstep(0.019,0.417,p.y);
    var c: vec3f = vec3f(0.021,0.031,0.041)*sq(rock+0.319);
    c += sky(r)*(0.081+0.53*fresnel)*(0.39+0.61*wet);
    var glint: f32 = pow(sat(dot(r,lamp)),41.0);
    var edge: f32 = pow(sat(dot(r,solar())),21.0);
    c += vec3f(1.931,0.71,0.117)*(edge*0.19+glint*uniforms.ember/(0.79+0.091*d*d));
    c += vec3f(0.071,0.031,0.009)*sat(dot(normal,lamp))*uniforms.ember/(0.79+0.171*d*d);
    var low: f32 = 1.0-smoothstep(0.031,0.231,p.y);
    var lichen: f32 = fbm(p.xz*13.31);
    c += vec3f(0.031,0.051,0.093)*sq(rock+0.217)*sat(n.y);
    c += vec3f(0.047,0.059,0.021)*low*sq(lichen);
    return c*(0.681+0.631*grit);
}
fn headland(eye: vec3f, ray: vec3f, scene: vec4f) -> vec4f {
    var t: f32 = max(0.011,(eye.y-0.411)/max(0.001,-ray.y));
    if (ray.y>=0.0 || t>=scene.a) { return scene; }
    var lo: f32 = t;
    for (var i: i32 = 0; i<117; i++) {
        var p: vec3f = eye+t*ray;
        if (t>=scene.a || p.z>12.71 || abs(p.x)>6.37) { break; }
        var gap: f32 = p.y-atlas(p.xz).x;
        if (gap<0.0) {
            for (var j: i32 = 0; j<7; j++) {
                var m: f32 = (lo+t)*0.5;
                var q: vec3f = eye+m*ray;
                if (q.y<atlas(q.xz).x) { t=m; } else { lo=m; }
            }
            p = eye+ray*t;
            var e: vec2f = vec2f(0.011+0.0017*t,0.0);
            var dx: f32 = atlas(p.xz-e).x-atlas(p.xz+e).x;
            var dz: f32 = atlas(p.xz-e.yx).x-atlas(p.xz+e.yx).x;
            var n: vec3f = normalize(vec3f(dx,2.0*e.x,dz));
            var c: vec3f = lava(p,n,ray,t);
            var gapY: f32 = p.y-seaLevel();
            var wash: f32 = 1.0-smoothstep(0.001,0.019,gapY);
            c += vec3f(0.079,0.137,0.179)*wash*sq(noise2(p.xz*31.0));
            return vec4f(c,t);
        }
        lo=t;
        t += clamp(gap*0.411,0.013+0.00171*t*t,0.491);
    }
    return scene;
}
fn block(eye: vec3f, ray: vec3f, p: vec3f, extent: vec3f, scene: vec4f) -> vec4f {
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    var a: vec3f = (p-eye-extent)*inv;
    var b: vec3f = (p-eye+extent)*inv;
    var lo: vec3f = min(a,b);
    var hi: vec3f = max(a,b);
    var t: f32 = max(lo.x,max(lo.y,lo.z));
    if (t<=0.0 || t>=min(scene.a,min(hi.x,min(hi.y,hi.z)))) { return scene; }
    var hit: vec3f = eye+ray*t;
    var q: vec3f = hit-p;
    var n: vec3f = normalize(sign(q)*max(vec3f(0.037)-extent+abs(q),vec3f(0.0))+vec3f(0.00001));
    var c: vec3f = lava(hit,n,ray,t);
    var uv: vec2f = vec2f(hit.x+hit.z,hit.y+hit.z*abs(n.y))*vec2f(1.711,3.11);
    uv.x += floor(uv.y)*0.47;
    var joint: vec2f = abs(fract(uv)-vec2f(0.5));
    var seam: f32 = smoothstep(0.39,0.49,max(joint.x,joint.y));
    var lichen: f32 = fbm(uv*3.71+vec2f(0.17*seam));
    var spot: f32 = noise2(uv*43.71);
    c *= (1.0-0.79*seam)*sq(lichen+0.211)*0.57;
    c += vec3f(0.039,0.057,0.093)*sq(lichen)*(0.47+spot)*(1.0-seam);
    return vec4f(c,t);
}

fn ashlar(p: vec3f) -> f32 {
    var q: vec3f = abs(p-vec3f(4.191,1.071,9.191))-vec3f(0.571,0.891,5.71);
    var d: f32 = max(q.x,max(q.y,q.z));
    var z: f32 = (fract((p.z-3.481)/1.90333)-0.5)*1.90333;
    var arch: f32 = length(vec2f(z,max(0.0,p.y-1.117)))-0.571;
    var wall: f32 = max(d,-arch);
    var shelf: vec3f = abs(p-vec3f(4.191,1.997,9.191))-vec3f(0.671,0.093,5.771);
    var coping: f32 = max(shelf.x,max(shelf.y,shelf.z));

    return min(wall,coping);
}
fn pier(eye: vec3f, ray: vec3f, c: vec4f) -> vec4f {
    if (ray.x<0.07) { return c; }
    var t: f32 = max(0.01,(3.511-eye.x)/ray.x);
    for (var i: i32 = 0; i<45; i++) {
        if (t>=c.a) { break; }
        var p: vec3f = eye+t*ray;
        if (p.z>15.0 || p.x>4.91) { break; }
        var d: f32 = ashlar(p);
        if (d<0.0017) {
            var e: vec3f = vec3f(0.011,0.0,0.0);
            var normal: vec3f = normalize(vec3f(ashlar(p+e)-ashlar(p-e),ashlar(p+e.yxz)-ashlar(p-e.yxz),ashlar(p+e.zyx)-ashlar(p-e.zyx))+vec3f(0.00001));
            var z: f32 = (fract((p.z-3.481)/1.90333)-0.5)*1.90333;
            var border: f32 = length(vec2f(z,max(0.0,p.y-1.117)))-0.571;
            var stone: vec3f = lava(p,normal,ray,t);
            var weather: f32 = fbm(p.zy*11.71);
            var glaze: f32 = pow(sat(dot(reflect(ray,normal),normalize(center()-p))),41.0);
            var tile: vec2f = p.zy*vec2f(2.11,4.71);
            tile.x += floor(tile.y)*0.43;
            var seam: vec2f = abs(fract(tile+vec2f(0.171*weather))-vec2f(0.5));
            var blockEdge: f32 = max(seam.x,seam.y);
            var bounce: f32 = bell((p.x-3.61)*7.1);
            var edge: f32 = bell((border-0.091)*11.31);
            stone *= 0.071+0.19*sq(weather);
            stone += vec3f(0.411,0.191,0.057)*bounce*edge*sq(weather);
            stone *= 1.0-0.731*smoothstep(0.43,0.49,blockEdge);
            stone += vec3f(0.039,0.051,0.091)*sq(weather);
            stone += vec3f(0.391,0.171,0.031)*glaze*weather*uniforms.ember;
            return vec4f(stone,t);
        }
        t += max(0.001,0.91*d);
    }
    return c;
}
fn upper(eye: vec3f, ray: vec3f) -> vec4f {
    var c: vec4f = vec4f(sky(ray),151.0);
    c = block(eye,ray,vec3f(center().x,-0.139,center().z),vec3f(1.131,0.409,1.07),c);
    c = block(eye,ray,vec3f(3.381,-0.049,7.11),vec3f(0.917,0.691,4.71),c);
    c = pier(eye,ray,c);
    c = baseAt(eye,ray,c);
    return instrument(eye,ray,c);
}
fn tideWave(p: vec2f) -> f32 {
    var t: f32 = tauTime();
    var age: f32 = sin(1.7*p.x+4.3*p.y-t*3.0);
    var chop: f32 = sin(7.11*p.y+3.13*p.x+0.47*age+t*4.0);
    var swell: f32 = 0.031*age+0.017*chop;
    var grain: f32 = noise2(p*vec2f(3.71,19.31)+vec2f(sin(t),cos(t)));
    var q: vec2f = p*1.81;
    var a: vec2f = floor(q);
    var phase: f32 = fract(3.0*fract(uniforms.time)+hashCell(a));
    var r: f32 = length(fract(q)-vec2f(0.5));
    var shock: f32 = bell((0.411*phase-r)*21.0);
    var drop: f32 = cos(119.31*r-49.0*phase)*shock*sin(3.14159*phase);
    return (swell+0.041*grain)*(0.37+smoothstep(4.0,14.0,p.y))+uniforms.rain*drop*0.013;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var scene: vec4f = upper(eye,ray);
    var t: f32 = (eye.y-seaLevel())/max(0.00001,-ray.y);
    if (t>=scene.a) { return headland(eye,ray,scene); }
    var surface: vec4f = headland(eye,ray,vec4f(0.0,0.0,0.0,t));
    if (surface.a<t) { return surface; }
    var p: vec3f = eye+t*ray;
    var e: vec2f = vec2f(0.007+0.0017*t,0.0);
    var h: f32 = tideWave(p.xz);
    var dx: f32 = h-tideWave(p.xz+e);
    var dz: f32 = h-tideWave(p.xz+e.yx);
    var n: vec3f = normalize(vec3f(dx,0.147+0.013*t,dz));
    var r: vec3f = reflect(ray,n);
    r.y = max(0.001,r.y);
    r = normalize(r);
    var color: vec3f = upper(p,r).rgb;
    var rim: f32 = atlas(p.xz+0.123*r.xz).x;
    var occlusion: f32 = (1.0-smoothstep(7.31,10.31,t))*smoothstep(0.0,0.157,rim-seaLevel());
    color *= 1.0-0.611*occlusion;
    var f: f32 = sat(1.0+dot(ray,n));
    var fresnel: f32 = 0.19+0.81*sq(f);
    var water: vec3f = vec3f(0.017,0.047,0.071)*(0.71+0.39*sin(h*37.71));
    color = mix(water,color,fresnel);
    color += vec3f(0.717,0.211,0.031)*pow(sat(dot(r,solar())),71.0);
    var depthFog: f32 = smoothstep(17.0,111.0,t);
    var lighting: f32 = bell((p.x-center().x)*2.17)*bell((p.z-4.0)*0.317);
    color += vec3f(0.191,0.071,0.007)*lighting*uniforms.ember*sq(0.37+noise2(p.xz*vec2f(7.11,81.31)+vec2f(sin(tauTime()))));
    var gleam: f32 = bell((ray.x+0.53)*4.71);
    color = mix(color,vec3f(0.053,0.093,0.141)+vec3f(0.31,0.137,0.051)*gleam,depthFog*0.79);
    return vec4f(color,t);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
