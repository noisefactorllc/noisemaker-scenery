// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    weathering: f32,
    rain: f32,
    focus: f32,
    lamps: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var alloyTex: texture_2d<f32>;
@group(0) @binding(2) var poseTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;
@group(0) @binding(4) var rigTex: texture_2d<f32>;
@group(0) @binding(5) var binsTex: texture_2d<f32>;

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

fn cycle() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = cycle();
    return vec3f(0.631*(uniforms.travel-0.5),0.871+0.319*(uniforms.altitude-0.5)+0.027*sin(4.0*t),2.117*(uniforms.approach-0.5)+0.231*sin(2.0*t));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var portrait: f32 = 1.0-smoothstep(0.67,1.511,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var yz: vec2f = turn(vec2f(film.y,0.951-0.191*portrait),-0.187+0.013*cos(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.011+0.041*sin(t+0.13));
    return normalize(vec3f(xz.x,yz.x,max(0.001,xz.y)));
}
// The inboard ends of the shores and the shell use this same quadratic section.
fn skin(y: f32, z: f32) -> f32 { return 0.657+0.041*sq(y-7.919)+0.00141*sq(z-22.51); }
fn spacing(i: f32) -> f32 { return 7.117+4.611*i; }
fn lamp(i: f32) -> vec3f { return vec3f(-3.611,4.731,spacing(i*2.0)+0.411); }
fn sodium() -> vec3f { return vec3f(1.0,0.363,0.101)*(0.137+1.61*uniforms.lamps); }

fn ore(p: vec2f) -> vec4f {
    var q: vec2f = abs(fract(p/8.0)*2.0-vec2f(1.0));
    return textureLoad(alloyTex,vec2i(q*895.99),0);
}

fn storm(ray: vec3f) -> vec3f {
    var t: f32 = cycle();
    var uv: vec2f = ray.xy/max(0.011,ray.z);
    var sky: vec2f = uv*vec2f(2.39,4.17)+vec2f(0.191*cos(t),0.111*sin(t));
    var front: f32 = fbm(sky+vec2f(0.117,2.11));
    var swirl: f32 = fbm(2.11*sky+vec2f(0.617*front,0.411*front));
    var overcast: f32 = smoothstep(0.211,0.831,front+0.41*swirl);
    var amber: f32 = exp(-4.331*abs(uv.y)+min(0.0,uv.y));
    var clearSky: vec3f = mix(vec3f(0.211,0.317,0.751),vec3f(2.031,0.611,0.319),amber);
    var cloud: vec3f = vec3f(0.019,0.063,0.173)*(1.11-0.91*front)+vec3f(0.27,0.221,0.291)*amber;
    var c: vec3f = mix(clearSky,cloud,overcast*smoothstep(-0.019,0.211,uv.y));
    c += vec3f(0.091,0.177,0.357)*smoothstep(0.47,0.739,swirl+0.21*front)*smoothstep(0.091,0.41,uv.y);
    return c+vec3f(2.471,1.061,0.411)*bell(length((uv-vec2f(0.021,0.039))*vec2f(11.1,23.71)));
}

fn haze(c: vec3f, ray: vec3f, d: f32) -> vec3f {
    var dusk: vec3f = mix(vec3f(0.111,0.179,0.317),vec3f(0.319,0.231,0.239),pow(sat(ray.z),13.11));
    return mix(c,dusk,1.0-exp(-0.0171*max(0.0,d-5.71)*(0.37+0.71*uniforms.rain)));
}

fn lightAt(p: vec3f, n: vec3f, ray: vec3f, base: vec3f, gloss: f32, tight: f32) -> vec3f {
    var k: f32 = clamp(floor((p.z-7.528)/9.222+0.5),0.0,6.0);
    var r: vec3f = reflect(ray,n);
    var diffuse: vec3f = base*vec3f(0.133,0.219,0.419)*(0.411+0.591*sat(n.y+0.311));
    var fresnel: f32 = 0.119+0.881*pow(1.0-sat(-dot(ray,n)),5.0);
    var ambient: vec3f = vec3f(0.261,0.331,0.617)*smoothstep(0.311,0.817,r.y)+vec3f(1.371,0.411,0.137)*pow(sat(r.z),23.31);
    var c: vec3f = diffuse+ambient*gloss*fresnel;
    for (var j: i32 = -1; j<=1; j++) {
        var id: f32 = k+f32(j);
        if (id<0.0 || id>6.0) { continue; }
        var delta: vec3f = lamp(id)-p;
        var dist: f32 = dot(delta,delta);
        var l: vec3f = delta*inverseSqrt(max(0.00001,dist));
        var light: f32 = sat(dot(l,n));
        var spec: f32 = pow(sat(dot(r,l)),tight);
        var strength: f32 = 12.91*(1.0-smoothstep(8.171,13.71,abs(delta.z)))/(0.571+dist);
        c += sodium()*strength*(base*(0.111+light)+vec3f(gloss*spec*(0.391+3.71*fresnel)));
    }
    return c;
}

// Solve the convex hull section directly, then shade the rivet rows and lap joints.
fn shell(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var w: vec2f = vec2f(0.041,0.00141);
    var o: vec2f = eye.yz-vec2f(7.919,22.51);
    var a: f32 = dot(w*ray.yz,ray.yz);
    var b: f32 = 2.0*dot(w*ray.yz,o)-ray.x;
    var c: f32 = dot(w*o,o)+0.657-eye.x;
    var det: f32 = b*b-4.0*a*c;
    if (b>=0.0 || det<=0.0) { return limit; }
    var d: f32 = (2.0*c)/(-b+sqrt(det));
    var p: vec3f = eye+ray*d;
    if (p.y<0.619 || p.y>12.51 || p.z>65.31 || d<=0.0) { return limit; }
    return min(d,limit);
}

fn plating(p: vec3f, ray: vec3f) -> vec3f {
    var n: vec3f = normalize(vec3f(-1.0,0.082*(p.y-7.919),0.00282*(p.z-22.51)));
    var tangent: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),n));
    var up: vec3f = cross(n,tangent);
    var uv: vec2f = vec2f(p.z,p.y);
    var plates: vec2f = uv*vec2f(0.369,1.131);
    plates.x += floor(plates.y)*0.411;
    var edge: vec2f = fract(plates)-vec2f(0.5);
    var wall: vec2f = (vec2f(0.5)-abs(edge))/vec2f(0.369,1.131);
    var joint: f32 = min(wall.x,wall.y);
    var bolt: vec2f = vec2f(fract(uv.x*9.1)-0.5,(wall.y-0.057)*9.1);
    if (wall.x<wall.y) { bolt = vec2f((wall.x-0.051)*9.1,fract(uv.y*9.1)-0.5); }
    var head: f32 = 1.0-smoothstep(0.139,0.229,length(bolt));
    var s: vec4f = ore(uv*1.71);
    var m: vec4f = ore(uv*0.531);
    var red: f32 = 1.0-smoothstep(2.617,2.671,p.y+0.051*m.z-0.371*m.w);
    var paint: vec3f = mix(vec3f(0.017,0.113,0.347),vec3f(0.463,0.039,0.021),red);
    paint *= (0.731+0.411*hashCell(floor(plates)))*(0.37+0.719*m.y+0.471*s.z);
    // Beads follow the lap joints and descend through longer oxidized stains.
    var streak: vec2f = vec2f(uv.x*17.11,uv.y*0.731+8.0*fract(uniforms.time));
    var rivulet: vec4f = ore(streak);
    var bead: f32 = smoothstep(0.71,0.839,rivulet.x)*smoothstep(0.417,0.591,s.y)*uniforms.rain;
    var stains: vec4f = ore(vec2f(uv.x*2.17,uv.y*0.213));
    var decay: f32 = sat(m.w*(0.311+0.89*s.y)+0.311*s.w+0.591*smoothstep(0.59,0.791,stains.y)*uniforms.weathering+0.39*(1.0-smoothstep(0.011,0.091,joint)));
    var steel: vec3f = mix(paint,vec3f(0.197,0.071,0.041)*(0.411+s.z),decay);
    steel *= 0.191+0.811*smoothstep(0.001,0.019,joint);
    steel = mix(steel,vec3f(0.179,0.111,0.071),head);
    steel *= 1.0-0.591*bead;
    steel *= 0.77+0.471*stains.y;
    steel += vec3f(0.017,0.039,0.117)*(1.0-red)*(1.0-decay);
    var seam: f32 = bell((joint-0.021)*179.0);
    var relief: vec2f = vec2f(0.017*(s.x-0.5)+bead*0.043+0.047*(m.y-0.5),0.043*(s.x-0.5))+head*bolt*3.91;
    if (wall.x<wall.y) { relief.x += 0.51*seam*sign(edge.x); }
    else { relief.y += 0.53*seam*sign(edge.y); }
    var retain: f32 = 1.0/(1.0+0.179*max(0.0,length(p-camera())-4.91));
    var normal: vec3f = normalize(n+(tangent*relief.x+up*relief.y)*retain);
    var shiny: f32 = 0.53+0.931*uniforms.rain-0.39*decay;
    var light: vec3f = lightAt(p,normal,ray,steel,shiny,89.0);
    var r: vec3f = reflect(ray,normal);
    var reflection: vec3f = vec3f(0.219,0.413,0.831)*smoothstep(-0.119,0.511,r.y);
    var lampZ: f32 = p.z+(-3.611-p.x)*r.z/min(-0.01,r.x);
    var glint: f32 = bell((fract((lampZ-7.528)/9.222+0.5)-0.5)*15.91);
    glint *= smoothstep(-1.711,7.528,lampZ)*(1.0-smoothstep(62.86,72.082,lampZ));
    var footprint: f32 = length(p-camera())/max(320.0,uniforms.resolution.y);
    var rough: f32 = sat(0.039+0.071*m.w+1.311*footprint);
    glint = mix(glint,0.1,smoothstep(0.043,0.211,rough));
    reflection += sodium()*1.611*glint*bell((r.y-0.091)*5.331);
    var occlusion: f32 = smoothstep(0.47,2.311,p.y);
    light += vec3f(0.591,0.711,1.111)*bead*retain*sat(stains.z)*smoothstep(0.611,0.841,stains.y);
    light += vec3f(0.317,0.49,0.911)*head*sat(bolt.y*7.117)*retain;
    var cradle: f32 = abs(fract((p.z-7.117)/4.611+0.5)-0.5);
    light *= 1.0-0.69*bell((p.y-4.897)*1.371)*bell(cradle*11.311);
    return (light+reflection*shiny*pow(1.0-sat(dot(-n,ray)),3.1))*(0.13+0.871*occlusion);
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 25; g++) {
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

fn rigging(ray: vec3f, bg: vec4f, mirror: i32, clipT: f32) -> vec4f {
    if (ray.z <= 0.0) { return bg; }
    var q: vec2f = ray.xy/(abs(ray.xy)+vec2f(ray.z));
    var cell: vec2i = clamp(vec2i(floor((q+vec2f(1.0))*vec2f(28.0,23.0))),vec2i(0),vec2i(55,45));
    var nearest: f32 = bg.a+clipT;
    var eye: vec3f = camera();
    if (mirror>0) { eye.y = -eye.y; cell.y += 46; }
    var normal: vec3f = vec3f(0.0,1.0,0.0);
    var point: vec3f = vec3f(0.0);
    var seed: f32 = 0.0;
    var kind: i32 = -1;
    for (var i: i32 = 0; i < 16; i++) {
        var words: vec4f = textureLoad(binsTex,cell+vec2i(56*i,0),0);
        if (dot(vec4f(1.0),words)<0.5) { continue; }
        for (var lane: i32 = 0; lane < 4; lane++) {
            var bits: u32 = u32(words[lane]);
            for (var j: i32 = 0; j < 20; j++) {
                if (bits == 0u) { break; }
                var k: i32 = 20*lane+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
                bits = bits & (bits-1u);
                var a: vec4f = textureLoad(rigTex,vec2i(k,2*i),0);
                var b: vec4f = textureLoad(rigTex,vec2i(k,2*i+1),0);
                a -= vec4f(eye,0.0);
                b -= vec4f(eye,0.0);
                var tip: f32 = b.w;

                var axis: vec3f = b.xyz-a.xyz;
                var proj: vec3f = axis-ray*dot(ray,axis);
                var s: f32 = sat(-dot(proj,a.xyz)/max(0.000001,dot(proj,proj)));
                var c: vec3f = a.xyz+s*axis;
                var d: f32 = dot(ray,c);
                var w: f32 = mix(a.w,tip,s);
                var delta: vec3f = ray*d-c;
                var h: f32 = w*w-dot(delta,delta);
                if (h>0.0 && d-w < nearest && d > 0.1) {
                    var hit: f32 = d-sqrt(h);
                    if (hit < nearest && hit>clipT) {

                        nearest = hit;
                        normal = normalize(ray*hit-c);
                        point = eye+ray*hit;
                        seed = hashCell(vec2f(f32(i),f32(k)));
                        kind = i;
                    }
                }
            }
        }
    }
    if (kind<0) { return bg; }
    var s: vec4f = ore(point.zy*7.17+point.xy);
    var base: vec3f = vec3f(0.051,0.069,0.091)+vec3f(0.111,0.043,0.009)*s.w;
    var c: vec3f = lightAt(point,normal,ray,base,1.51,87.0);
    if (kind>=10) {
        var r: vec3f = reflect(ray,normal);
        var edge: f32 = bell((r.y-0.631)*11.91);
        c += mix(vec3f(0.231,0.371,0.519),sodium(),sat(0.5-r.x))*(0.691+seed*0.471)*edge;
    }
    return vec4f(haze(c,ray,nearest),nearest-clipT);
}

fn shadeMember(hit: vec3f, eye: vec3f, ray: vec3f) -> vec3f {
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

    var coord: vec2f = q.xy;
    if (edge.x<min(edge.y,edge.z)) { coord = q.zy; }
    if (edge.y<min(edge.x,edge.z)) { coord = q.xz; }
    var s: vec4f = ore(coord*vec2f(1.713,0.631));
    var m: vec4f = ore(coord*4.731);
    var albedo: vec3f = vec3f(0.381,0.211,0.099);
    var gloss: f32 = 0.471;
    if (key==1.0) {
        var fibre: f32 = sin(coord.x*491.711+s.y*7.91);
        albedo *= 1.571*(0.411+0.931*s.y)*(0.771+0.117*fibre+0.291*m.y);
        var checkLine: f32 = smoothstep(0.617,0.731,ore(coord*vec2f(5.711,0.191)).y);
        albedo *= 1.0-checkLine*0.631;
    }
    if (key==2.0) {
        albedo = mix(vec3f(0.073,0.081,0.111),vec3f(0.317,0.081,0.031),s.w);
        gloss = 1.37;
    }
    if (key==3.0) {
        var uv: vec2f = coord*vec2f(0.931,1.31);
        uv.x += floor(uv.y)*0.439;
        var seam: vec2f = abs(fract(uv)-vec2f(0.5));
        var grout: f32 = smoothstep(0.443,0.489,max(seam.x,seam.y)+0.077*(m.z-0.5));
        albedo = vec3f(0.147,0.119,0.093)*(0.81+0.39*hashCell(floor(uv)))*(0.61+s.z)*(1.0-grout*0.73);
        var streak: vec4f = ore(vec2f(p.z*3.119,p.y*0.271));
        var wet: f32 = sat(streak.y*1.7-0.53+0.31*m.y);
        albedo *= (0.411+0.671*smoothstep(0.0,1.139,p.y))*(0.79+0.31*m.y-0.591*wet);
        albedo += vec3f(0.043,0.061,0.027)*streak.w*wet;
        gloss = 0.271+0.81*wet;
    }
    if (key==4.0) {
        var glass: f32 = sat(0.671+0.931*s.x-0.211*abs(st.x));
        var intensity: f32 = 5.711;
        if (p.y>7.0) { intensity = 3.911; }
        return sodium()*vec3f(1.0,0.817,0.39)*intensity*glass;
    }
    var tang: vec3f = normalize(cross(normal,vec3f(0.371,0.271,0.871)));
    var b: vec3f = cross(normal,tang);
    var n: vec3f = normalize(normal+0.231*(s.z-0.5)*tang+0.171*(m.x-0.5)*b);
    var chamfer: vec3f = smoothstep(vec3f(0.941),vec3f(1.0),abs(st))*sign(st);
    n = normalize(n+0.531*(chamfer.x*u.xyz+chamfer.y*v.xyz+chamfer.z*w.xyz));
    var c: vec3f = lightAt(p,n,ray,albedo*(0.311+0.311*m.z+0.711*s.x),gloss,47.0);
    if (key==1.0 || key==2.0) {
        var grazed: f32 = max(max(abs(st.x)*abs(st.y),abs(st.x)*abs(st.z)),abs(st.z)*abs(st.y));
        var rim: f32 = smoothstep(0.931,0.999,grazed+0.053*(s.y-0.5));
        var worn: f32 = rim*(0.271+0.71*m.z);
        c += (sodium()*0.711+vec3f(0.079,0.131,0.251))*worn*sat(n.y+0.371);
        if (key==1.0) {
            var fastener: f32 = length(vec2f(q.x,abs(q.y)-size.y+0.217));
            c *= 0.311+0.71*smoothstep(0.039,0.077,fastener);
            c += vec3f(0.411,0.29,0.171)*bell((fastener-0.041)*173.1);
            c += vec3f(0.091,0.051,0.039)*smoothstep(0.39,0.731,s.y);
            c += sodium()*0.411*smoothstep(0.61,0.99,abs(st.x))*(0.219+0.771*m.z)*sat(-st.x);
            c *= 0.471+0.581*sat(0.89*m.y+0.39*s.y);
        } else if (p.y<0.711 && p.x< -0.471 && normal.z< -0.531) {
            var face: vec2f = vec2f(q.x,abs(q.y)-0.117);
            var rivet: f32 = length(vec2f(abs(face.x)-0.139,face.y));
            c += vec3f(0.217,0.171,0.131)*bell((rivet-0.037)*219.0)*sat(0.471+face.y*11.13);
            c += vec3f(0.151,0.063,0.019)*m.w*s.y;
        }
    } else if (key==3.0) {
        var line: f32 = smoothstep(0.89,1.0,st.y);
        c += vec3f(0.081,0.139,0.219)*line*(0.511+s.z);
        if (p.x>0.0) {
            c += vec3f(0.141,0.091,0.059)*(0.137+0.479*s.y)*smoothstep(0.113,0.711,p.y);
            c *= 0.561+0.631*m.z+0.079*sin(36.7*p.y+m.x);

        }
    }
    return c*(0.37+0.71*smoothstep(0.0,0.341,p.y));
}
fn dock(eye: vec3f, ray: vec3f, limit: f32) -> vec4f {
    var stopT: f32 = limit;
    if (ray.y>0.001 && eye.y<0.619) {
        var t: f32 = (0.619-eye.y)/ray.y;
        var p: vec3f = eye+ray*t;
        if (p.z<65.31 && p.x>=skin(0.619,p.z)) { stopT = min(stopT,t); }
    }
    var wall: f32 = shell(eye,ray,stopT);
    var hit: vec3f = trace(eye,ray,wall);
    if (hit.y>=0.0) { return vec4f(haze(shadeMember(hit,eye,ray),ray,hit.x),hit.x); }
    if (stopT==wall && stopT<limit) { return vec4f(0.009,0.005,0.003,stopT); }
    if (wall<limit) { return vec4f(haze(plating(eye+ray*wall,ray),ray,wall),wall); }
    return vec4f(storm(ray),limit);
}
fn lampsAt(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var sum: vec3f = vec3f(0.0);
    for (var j: i32 = 0; j<7; j++) {
        var p: vec3f = lamp(f32(j))-eye;
        var d: f32 = dot(ray,p);
        if (d>limit+0.47 || d<0.1) { continue; }
        var r: vec3f = p-d*ray;
        var ds: f32 = dot(r,r);
        var cone: f32 = 0.47+0.019*d;
        var amount: f32 = 0.431*exp(-ds/(cone*cone))+1.711*exp(-ds*29.3);
        sum += sodium()*amount*(12.37/(7.311+d));
    }
    return sum;
}
fn bitt(p: vec3f) -> f32 {
    var r: f32 = length(p.xz);
    var body: f32 = max(r-0.191+0.029*sin(5.411*p.y),abs(p.y-0.279)-0.271);
    var crown: f32 = length(vec2f(max(0.0,r-0.153),p.y-0.537))-0.093;
    var footing: f32 = max(r-0.277,abs(p.y-0.067)-0.053);
    var q: vec3f = abs(p)-vec3f(0.391,0.071,0.371);
    var base: f32 = max(max(q.x,q.y),q.z);
    var bolt: vec2f = abs(p.xz)-vec2f(0.291,0.279);
    var pin: f32 = max(length(bolt)-0.041,p.y-0.151);
    return min(min(body,crown),min(footing,min(base,pin)));
}
fn mooring(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    var origin: vec3f = vec3f(-1.571,0.0,3.811);
    var o: vec3f = eye-origin;
    var mid: vec3f = o-vec3f(0.0,0.261,0.0);
    var d: f32 = -dot(mid,ray);
    var miss: vec3f = mid+ray*d;
    if (dot(miss,miss)>0.531 || d>hit.w+0.79) { return hit; }
    d = max(0.0,d-0.739);
    for (var i: i32 = 0; i<26; i++) {
        if (d>=hit.w) { break; }
        var p: vec3f = o+ray*d;
        var h: f32 = bitt(p);
        if (h<0.001) {
            var world: vec3f = p+origin;
            var e: vec2f = vec2f(0.0021,0.0);
            var n: vec3f = normalize(vec3f(bitt(p+e.xyy),bitt(p+e.yxy),bitt(p+e.yyx))-vec3f(h)+vec3f(0.0000001));
            var m: vec4f = ore(p.xy+p.zy*vec2f(0.471,0.331));
            var s: vec4f = ore((p.xy+p.zy*vec2f(0.471,0.331))*4.619);
            var normal: vec3f = normalize(n+0.111*(s.xyz-vec3f(0.5)));
            var r: vec3f = reflect(ray,normal);
            var rust: vec3f = mix(vec3f(0.039,0.051,0.073),vec3f(0.291,0.079,0.021),m.w);
            var c: vec3f = lightAt(world,normal,ray,rust*(0.49+0.731*s.z),1.79,131.0);
            c += vec3f(0.271,0.379,0.62)*smoothstep(0.37,0.731,r.y)*(0.211+0.49*s.x+0.471*s.z);
            c += sodium()*1.91*bell((r.y-0.29)*17.1)*smoothstep(0.21,0.91,-r.x);
            return vec4f(c,d);
        }
        d += 0.831*h;
    }
    return hit;
}

fn rings(p: vec2f) -> vec2f {
    var grid: vec2f = p*2.391;
    var cell: vec2f = floor(grid);
    var f: vec2f = fract(grid)-vec2f(0.5);
    var id: f32 = hashCell(cell);
    var v: vec2f = f-vec2f(0.131*sin(27.3*id),0.131*cos(51.1*id));
    var d: f32 = length(v);
    var u: f32 = fract(7.0*fract(uniforms.time)+id);
    var wave: f32 = (d-u*0.337)*91.7;
    var swell: f32 = sin(wave)*bell(wave*0.27)*u*sat(1.0-u);
    return v/max(0.001,d)*swell;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var depth: f32 = min(91.0,eye.y/max(-ray.y,0.0001));
    var hit: vec4f = dock(eye,ray,depth);
    hit = mooring(eye,ray,hit);
    hit = rigging(ray,hit,0,0.0);
    var c: vec3f = hit.rgb;
    if (hit.w>=depth && depth<91.0) {
        var p: vec3f = eye+depth*ray;
        var s: vec4f = ore(p.xz*0.671);
        var m: vec4f = ore(p.xz*3.91);
        var wet: f32 = smoothstep(0.467,0.571,s.x+0.09*m.y+0.311*(uniforms.rain-0.5));
        var n: vec3f = normalize(vec3f(0.039*(m.x-0.5),1.0,0.029*(m.y-0.5))*(1.0-wet*0.91)+vec3f(0.0,wet,0.0));
        var ripple: vec2f = rings(p.xz);
        n = normalize(n+0.119*uniforms.rain*vec3f(ripple.x,0.0,ripple.y));
        // Reproject each wave into the mirror view. Every reflected surface,
        // including the cable bins, then uses the same ray and waterline.
        var virtualEye: vec3f = vec3f(eye.x,-eye.y,eye.z);
        var ideal: vec3f = vec3f(ray.x,-ray.y,ray.z);
        var delta: vec3f = reflect(ray,n)-ideal;
        var fade: f32 = (1.0-smoothstep(11.0,67.0,depth))*min(1.0,depth*0.231);
        delta.y = max(-0.531*ideal.y,delta.y);
        var r: vec3f = normalize(ideal+fade*delta);
        var cut: f32 = eye.y/r.y;
        var source: vec3f = virtualEye+r*cut+vec3f(0.0,0.0001,0.0);
        var reflected: vec4f = dock(source,r,91.0);
        reflected = mooring(source,r,reflected);
        reflected = rigging(r,reflected,1,cut);
        var reflection: vec3f = reflected.rgb+lampsAt(source,r,reflected.w);
        var stone: vec3f = lightAt(p,n,ray,vec3f(0.111,0.109,0.139)*(0.19+1.131*s.y+0.31*m.z),0.311,37.0);
        var fresnel: f32 = 0.17+0.83*pow(sat(1.0+ray.y),3.0);
        c = mix(stone,reflection,sat((0.11+wet)*fresnel));
        var gravel: f32 = smoothstep(0.519,0.711,m.z+0.311*s.y-0.091*s.x);
        c += sodium()*(0.03+0.411*gravel*gravel)*bell((p.x+1.317)*1.911)*bell((p.z-4.11)*0.431)*(1.0-wet);
        var anchor: f32 = 1.0-0.841*bell(length(p.xz-vec2f(-1.571,3.811))*2.171);
        var spill: f32 = sat(1.0-smoothstep(1.711,3.117,p.x));
        var puddle: f32 = bell((p.x+0.39)*2.211)*bell((p.z-3.117)*0.319);
        var scatter: f32 = smoothstep(0.319,0.791,0.35*m.z+0.65*m.x+0.17*s.y);
        var shine: f32 = bell((p.x+0.491+0.21*(s.y-0.5))*7.11);
        c += vec3f(0.049,0.071,0.137)*scatter*(1.0-wet)*sq(sat(r.z));
        c += sodium()*(0.019+0.79*shine)*puddle*(0.094+0.731*scatter);
        c = haze(c*anchor*spill,ray,depth);
    }
    return vec4f(c+lampsAt(eye,ray,hit.w),hit.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
