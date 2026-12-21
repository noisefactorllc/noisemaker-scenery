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
@group(0) @binding(1) var alloySampler: sampler;
@group(0) @binding(2) var alloyTex: texture_2d<f32>;
@group(0) @binding(3) var poseTex: texture_2d<f32>;
@group(0) @binding(4) var boundsTex: texture_2d<f32>;
@group(0) @binding(5) var rigTex: texture_2d<f32>;
@group(0) @binding(6) var binsTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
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
    return vec3f(0.351+0.537*(uniforms.travel-0.5),0.871+0.319*(uniforms.altitude-0.5)+0.027*sin(4.0*t),2.117*(uniforms.approach-0.5)+0.231*sin(2.0*t));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var portrait: f32 = 1.0-smoothstep(0.67,1.511,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var yz: vec2f = turn(vec2f(film.y,0.979-0.213*portrait),-0.173+0.013*cos(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.051+0.027*sin(t+0.13));
    return normalize(vec3f(xz.x,yz.x,max(0.001,xz.y)));
}
// The inboard ends of the shores and the shell use this same quadratic section.
fn skin(y: f32, z: f32) -> f32 { return 0.657+0.041*sq(y-7.919)+0.00141*sq(z-22.51); }
fn spacing(i: f32) -> f32 { return 7.117+4.611*i; }
fn lamp(i: f32) -> vec3f { return vec3f(-3.611,4.731,spacing(i*2.0)+0.411); }
fn sodium() -> vec3f { return vec3f(1.0,0.363,0.101)*(0.137+1.61*uniforms.lamps); }


// Use a continuous footprint for broad stains, painted plates,
// and the moving boundary between rough concrete and standing water.
fn wash(p: vec2f) -> vec4f {
    let q = abs(fract(p/8.0)*2.0-vec2f(1.0))*894.999;
    return textureSampleLevel(alloyTex,alloySampler,(q+vec2f(0.5))/896.0,0.0);
}

// Evaluate the storm on an oblique deck above the dock. Sample
// the lit edges toward the break in the overcast at the far gate.
fn cloudColumn(p: vec2f) -> f32 {
    var a: vec4f = wash(p);
    var b: vec4f = wash(p*2.311+vec2f(0.17*a.x));
    return 0.591*a.x+0.213*b.x+0.153*wash(p*6.731).x+0.043*b.z;
}
fn storm(ray: vec3f) -> vec3f {
    var t: f32 = cycle();
    var uv: vec2f = ray.xy/max(0.011,ray.z);
    var sky: vec2f = vec2f(uv.x,uv.y*1.63)/(0.73+abs(uv.y))+vec2f(0.133*cos(t),0.113*sin(t));
    var cloud: f32 = cloudColumn(sky*3.97+vec2f(1.381,0.717));
    var edge: f32 = cloudColumn(sky*3.97+vec2f(1.361,0.683));
    var castLight: f32 = sat(0.51+2.531*(cloud-edge));
    var lid: f32 = smoothstep(0.213,0.731,cloud);
    var amber: f32 = exp(-7.331*abs(uv.y));
    var clearSky: vec3f = mix(vec3f(0.089,0.171,0.393),vec3f(0.879,0.397,0.219),amber);
    var cloudLight: vec3f = vec3f(0.021,0.061,0.157)*(1.67-1.33*lid)*castLight+vec3f(0.311,0.099,0.051)*amber;
    var c: vec3f = mix(clearSky,cloudLight,lid*smoothstep(-0.003,0.097,uv.y));
    c += vec3f(0.103,0.259,0.631)*castLight*(1.0-lid)*smoothstep(0.051,0.417,uv.y);
    var veil: f32 = smoothstep(0.013,0.127,uv.y);
    c *= 1.0-0.34*(1.0-veil);
    c += vec3f(0.217,0.071,0.019)*exp(-27.1*abs(uv.y-0.031))*edge;
    return c+vec3f(0.971,0.269,0.071)*bell(length((uv-vec2f(0.019,0.027))*vec2f(12.7,34.11)));
}

fn haze(c: vec3f, ray: vec3f, d: f32) -> vec3f {
    var dusk: vec3f = mix(vec3f(0.111,0.179,0.317),vec3f(0.277,0.226,0.277),pow(sat(ray.z),13.11));
    return mix(c,dusk,1.0-exp(-0.0141*max(0.0,d-6.31)*(0.37+0.71*uniforms.rain)));
}

fn lightAt(p: vec3f, n: vec3f, ray: vec3f, base: vec3f, gloss: f32, tight: f32) -> vec3f {
    var k: f32 = clamp(floor((p.z-7.528)/9.222+0.5),0.0,6.0);
    var r: vec3f = reflect(ray,n);
    var diffuse: vec3f = base*vec3f(0.149,0.227,0.389)*(0.447+0.61*sat(n.y+0.27));
    var fresnel: f32 = 0.119+0.881*pow(1.0-sat(-dot(ray,n)),5.0);
    var ambient: vec3f = vec3f(0.261,0.331,0.617)*smoothstep(0.311,0.817,r.y)+vec3f(0.479,0.239,0.107)*pow(sat(r.z),28.31);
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
        c += sodium()*strength*(base*(0.153+light)+vec3f(gloss*spec*(0.391+3.71*fresnel)));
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
    var s: vec4f = wash(uv*1.71);
    var m: vec4f = wash(uv*0.531);
    var red: f32 = 1.0 - smoothstep(2.617, 2.671, p.y + 0.065 * m.z - 0.42 * m.w);
    var paint: vec3f = mix(vec3f(0.013, 0.093, 0.293), vec3f(0.557, 0.046, 0.013), red);
    paint *= (0.70 + 0.44 * hashCell(floor(plates))) * (0.36 + 0.72 * m.y + 0.46 * s.z);
    var streak: vec2f = vec2f(uv.x * 17.11, uv.y * 0.731 + 8.0 * fract(uniforms.time));
    var rivulet: vec4f = wash(streak);
    var bead: f32 = smoothstep(0.71, 0.839, rivulet.x) * smoothstep(0.417, 0.591, s.y) * uniforms.rain;
    var stains: vec4f = wash(vec2f(uv.x * 3.671, uv.y * 0.171));
    // Runoff bleeds from fastener rows onto the paint below.
    var flake: f32 = smoothstep(0.52, 0.78, stains.y + 0.25 * m.w) * (0.45 + 0.75 * uniforms.weathering);
    var jointRust: f32 = (1.0 - smoothstep(0.010, 0.115, joint)) * (0.27 + 0.38 * uniforms.weathering);
    var decay: f32 = sat(m.w * (0.173 + 0.617 * s.y) + 0.19 * s.w + 0.29 * flake + jointRust);
    var rustCol: vec3f = mix(vec3f(0.145, 0.048, 0.024), vec3f(0.365, 0.115, 0.032), smoothstep(0.28, 0.78, s.z * 0.6 + m.y * 0.4));
    var steel: vec3f = mix(paint, rustCol, decay);
    steel *= 0.18 + 0.82 * smoothstep(0.001, 0.020, joint);
    steel = mix(steel, vec3f(0.165, 0.095, 0.058), head);
    steel *= 1.0 - 0.58 * bead;
    steel *= 0.74 + 0.48 * stains.y;
    steel += vec3f(0.016, 0.038, 0.118) * (1.0 - red) * (1.0 - decay);
    var pit: f32 = smoothstep(0.419,0.713,0.69*s.z+0.31*stains.y);
    var lap: f32 = smoothstep(0.003,0.039,wall.y)*(1.0-smoothstep(0.039,0.079,wall.y));
    var seam: f32 = bell((joint-0.021)*179.0);
    var relief: vec2f = vec2f(0.079*(s.y-0.5)+bead*0.069+0.139*(m.y-0.5),0.081*(s.x-0.5)+lap*0.047)+head*bolt*3.91;
    if (wall.x<wall.y) { relief.x += 0.41*seam*sign(edge.x); }
    else { relief.y += 0.53*seam*sign(edge.y); }
    relief += vec2f(pit-0.5,m.z-0.5)*(0.017+0.077*decay);
    var retain: f32 = 1.0/(1.0+0.179*max(0.0,length(p-camera())-4.91));
    var normal: vec3f = normalize(n+(tangent*relief.x+up*relief.y)*retain);
    var shiny: f32 = 0.431+0.817*uniforms.rain-0.39*decay;
    var light: vec3f = lightAt(p,normal,ray,steel,shiny,89.0);
    // Rain deposits iron along the lower edge. Scoring runs in
    // the direction of gravity and exposes cool bare metal.
    var score: f32 = smoothstep(0.547,0.831,0.719*stains.y+0.417*s.z);
    var line: f32 = bell((wall.y-0.031)*87.61);
    var stripe: f32 = bell((fract((p.z-7.117)/4.611+0.5)-0.5)*19.1);
    var stiffener: f32 = stripe*(1.0-smoothstep(1.11,3.39,p.y));
    light *= 1.0-0.71*stiffener;
    light += vec3f(0.093,0.159,0.293)*(0.471+0.611*score)*line*retain;
    var r: vec3f = reflect(ray,normal);
    var reflection: vec3f = vec3f(0.119,0.197,0.321)*smoothstep(-0.119,0.511,r.y);
    var lampZ: f32 = p.z+(-3.611-p.x)*r.z/min(-0.01,r.x);
    var glint: f32 = bell((fract((lampZ-7.528)/9.222+0.5)-0.5)*15.91);
    glint *= smoothstep(-1.711,7.528,lampZ)*(1.0-smoothstep(62.86,72.082,lampZ));
    var footprint: f32 = length(p-camera())/max(320.0,uniforms.resolution.y);
    var rough: f32 = sat(0.041+0.097*m.w+1.311*footprint);
    glint = mix(glint,0.1,smoothstep(0.043,0.211,rough));
    reflection += sodium()*1.611*glint*bell((r.y-0.061)*4.671);
    var occlusion: f32 = smoothstep(0.41,2.113,p.y);
    var scab: f32 = smoothstep(0.61,0.84,0.79*s.z+0.377*stains.w);
    light += mix(vec3f(0.009,0.047,0.157),vec3f(0.159,0.014,0.003),red)*(1.0-0.811*decay)*(0.39+0.891*m.x);
    light += vec3f(0.237,0.113,0.043)*decay*scab*retain;
    light *= 0.641+0.231*pit+0.17*stains.z;
    light += vec3f(0.671,0.817,1.169)*bead*retain*sat(stains.z)*smoothstep(0.611,0.841,stains.y);
    light += vec3f(0.317,0.49,0.771)*head*sat(bolt.y*7.117)*retain;
    var cradle: f32 = abs(fract((p.z-7.117)/4.611+0.5)-0.5);
    light *= 1.0-0.69*bell((p.y-4.897)*1.371)*bell(cradle*11.311);
    return (light+reflection*shiny*pow(1.0-sat(dot(-n,ray)),3.1))*(0.21+0.79*occlusion);
}

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 27; g++) {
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
    var s: vec4f = wash(point.zy*7.17+point.xy);
    var base: vec3f = vec3f(0.051,0.069,0.091)+vec3f(0.111,0.043,0.009)*s.w;
    var c: vec3f = lightAt(point,normal,ray,base,1.51,87.0);
    if (kind<4) {
        var rim: f32 = pow(1.0-sat(dot(normal,-ray)),2.41);
        var bulb: f32 = bell(length(point-lamp(0.0))*0.397);
        var patina: vec3f = vec3f(0.061,0.029,0.011)*uniforms.weathering*(0.21+0.79*s.z);
        c += (patina+vec3f(0.021,0.053,0.107)*rim)*(0.79+0.71*s.x);
        c += sodium()*(0.039+0.373*rim)*bulb*(0.27+0.87*s.z);
    }
    if (kind>=10) {
        var r: vec3f = reflect(ray,normal);
        var edge: f32 = bell((r.y-0.519)*6.31);
        c += vec3f(0.059,0.071,0.113)*s.z*sat(r.z);
        c += mix(vec3f(0.39,0.511,0.719),sodium(),sat(0.5-r.x))*(0.691+seed*0.471)*edge;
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
    var s: vec4f = wash(coord*vec2f(1.713,0.631));
    var m: vec4f = wash(coord*4.731);
    var albedo: vec3f = vec3f(0.381,0.211,0.099);
    var gloss: f32 = 0.471;
    if (key==1.0) {
        var wet: vec4f = wash(coord*vec2f(4.91,0.117));
        var knot: vec4f = wash(coord*vec2f(2.117,0.559));
        var grain: f32 = coord.x+0.011*(wet.y-0.5)+0.037*(knot.x-0.5);
        var tip: f32 = 1.0-smoothstep(7.0,22.0,hit.x);
        var check: vec4f = wash(vec2f(grain*12.11,coord.y*0.49));
        var groove: f32 = sat(0.731*check.y+0.519*wet.z-0.171*check.x);
        var plank: f32 = smoothstep(0.591,0.749,0.71*wet.y+0.29*knot.x);
        var fibre: f32 = mix(0.531,groove,tip);
        albedo = mix(vec3f(0.097,0.067,0.051),vec3f(0.461,0.283,0.159),sat(0.591*wet.x+0.539*s.y));
        albedo *= (0.61+0.97*fibre)*(1.0-0.737*plank);
        albedo *= (0.613+0.61*m.z)*(0.471+0.53*smoothstep(0.0,0.817,p.y));
        normal = normalize(normal+u.xyz*0.167*(fibre-0.49)+w.xyz*0.109*(m.y-0.53));
        gloss = 0.19+0.571*wet.x*uniforms.rain;
    }
    if (key==2.0) {
        albedo = mix(vec3f(0.073,0.081,0.111),vec3f(0.317,0.081,0.031),s.w);
        gloss = 1.37;
    }
    if (key==3.0) {
        // The stepped face has a high water line and fractured mortar.
        var stoneUV: vec2f = coord*vec2f(0.631,0.917);
        stoneUV.x += floor(stoneUV.y)*0.479+0.043*(m.x-0.5);
        var lip: vec2f = fract(stoneUV)-vec2f(0.5);
        var cut: vec2f = abs(lip)-vec2f(0.451);
        var grout: f32 = smoothstep(-0.021,0.046,max(cut.x,cut.y)+0.097*(m.z-0.5));
        var wet: vec4f = wash(vec2f(p.z*3.47,p.y*0.213));
        var stone: vec4f = wash(vec2f(p.z,p.y)*5.791);
        var tideColor: vec3f = mix(vec3f(0.086,0.091,0.103),vec3f(0.167,0.169,0.181),hashCell(floor(stoneUV)));
        var seep: f32 = sat(wet.y*1.871-0.561+0.263*m.y);
        var tidal: f32 = 1.0-smoothstep(0.81,2.671,p.y+0.59*(wet.x-0.5));
        var algae: f32 = tidal*smoothstep(0.27,0.691,wet.w+0.33*s.y);
        var mica: f32 = smoothstep(0.531,0.891,0.63*stone.z+0.37*m.z);
        albedo = tideColor*(0.471+0.83*s.z+0.37*stone.z)*(1.0-grout*0.73);
        albedo *= 1.13-0.41*seep-0.291*tidal;
        albedo = mix(albedo,vec3f(0.063,0.103,0.043)*(0.37+0.891*m.z),algae*0.79);
        albedo += vec3f(0.091,0.047,0.023)*smoothstep(0.651,0.879,wet.x)*seep*uniforms.weathering;
        var bump: vec2f = sign(lip)*exp(-vec2f(719.0)*cut*cut)*(0.121+0.13*stone.z);
        var chisel: vec3f = vec3f(0.0,bump.y+0.247*(stone.z-0.5),bump.x+0.21*(m.y-0.5));
        normal = normalize(normal+chisel*abs(normal.x));
        gloss = 0.273+0.617*seep+0.717*mica;
    }
    if (key==5.0) {
        // Water darkens the checks in the end grain and between tiers.
        var grain: vec2f = coord*vec2f(1.17,9.31);
        var wood: vec4f = wash(grain+vec2f(0.29*s.x,0.413*s.y));
        var crack: f32 = smoothstep(0.531,0.791,wood.x+0.139*m.y);
        var chip: f32 = smoothstep(0.73,1.03,abs(st.y)+0.131*(s.x-0.5));
        albedo = mix(vec3f(0.071,0.051,0.039),vec3f(0.419,0.239,0.103),sat(0.31*s.x+0.79*wood.z));
        albedo *= (1.0-0.71*crack)*(1.0-0.47*chip)*(0.39+0.731*m.z);
        gloss = 0.47+uniforms.rain*0.61;
    }
    if (key==4.0) {
        var glass: f32 = sat(0.671+0.931*s.x-0.211*abs(st.x));
        var intensity: f32 = 9.71;
        if (p.y>7.0) { intensity = 4.611; }
        return sodium()*vec3f(1.0,0.817,0.39)*intensity*glass;
    }
    var tang: vec3f = normalize(cross(normal,vec3f(0.371,0.271,0.871)));
    var b: vec3f = cross(normal,tang);
    var n: vec3f = normalize(normal+0.231*(s.z-0.5)*tang+0.211*(m.x-0.5)*b);
    var chamfer: vec3f = smoothstep(vec3f(0.941),vec3f(1.0),abs(st))*sign(st);
    n = normalize(n+0.531*(chamfer.x*u.xyz+chamfer.y*v.xyz+chamfer.z*w.xyz));
    var c: vec3f = lightAt(p,n,ray,albedo*(0.311+0.311*m.z+0.711*s.x),gloss,47.0);
    if (key==1.0 || key==2.0) {
        var grazed: f32 = max(max(abs(st.x)*abs(st.y),abs(st.x)*abs(st.z)),abs(st.z)*abs(st.y));
        var rim: f32 = smoothstep(0.931,0.999,grazed+0.053*(s.y-0.5));
        var worn: f32 = rim*(0.119+0.81*m.z);
        c += (sodium()*0.711+vec3f(0.079,0.131,0.251))*worn*sat(n.y+0.371);
        if (key==1.0) {
            var fastener: f32 = length(vec2f(q.x,abs(q.y)-size.y+0.217));
            c *= 0.311+0.71*smoothstep(0.039,0.077,fastener);
            c += vec3f(0.411,0.29,0.171)*bell((fastener-0.041)*173.1);
            c += vec3f(0.129,0.089,0.069)*smoothstep(0.39,0.731,s.y);
            c += sodium()*0.547*smoothstep(0.61,0.99,abs(st.x))*(0.219+0.771*m.z)*sat(-st.x);
            c *= 0.471+0.581*sat(0.89*m.y+0.39*s.y);
        } else if (p.y<0.711 && p.x< -0.471 && normal.z< -0.531) {
            var face: vec2f = vec2f(q.x,abs(q.y)-0.117);
            var rivet: f32 = length(vec2f(abs(face.x)-0.139,face.y));
            c += vec3f(0.217,0.171,0.131)*bell((rivet-0.037)*219.0)*sat(0.471+face.y*11.13);
            c += vec3f(0.151,0.063,0.019)*m.w*s.y;
        }
    } else if (key==3.0) {
        var line: f32 = smoothstep(0.943,1.0,st.y+0.061*(s.z-0.531));
        c += vec3f(0.049,0.071,0.099)*line*(0.179+0.811*m.z)*sat(0.279+0.731*s.y);
        // Vertical runoff breaks up the courses below the metal cap.
        var leach: vec4f = wash(vec2f(p.z*2.117,p.y*0.137));
        var track: f32 = smoothstep(0.381,0.691,0.79*leach.y+0.273*s.y);
        var chalk: f32 = smoothstep(0.39,0.73,m.y+0.19*m.w);
        var shoulder: f32 = bell((fract((p.z-7.528)/9.222+0.5)-0.5)*3.711);
        var drain: f32 = 0.21+0.73*smoothstep(0.17,0.713,track+0.131*s.w);
        c *= (0.339+0.551*shoulder)*(1.19-0.591*drain);
        c += (vec3f(0.031,0.049,0.097)*chalk+vec3f(0.019,0.043,0.011)*leach.w)*(0.131+0.869*track);
        c += vec3f(0.093,0.081,0.063)*line*chalk*(0.21+0.711*s.z);
        var mist: f32 = smoothstep(0.611,0.87,0.611*s.z+0.39*m.z+0.079*leach.x);
        c += (vec3f(0.109,0.141,0.209)+sodium()*0.43*shoulder)*mist*drain;
        var salt: f32 = smoothstep(0.479,0.827,s.z*0.57+m.z*0.43);
        c += vec3f(0.061,0.089,0.131)*salt*(0.131+0.617*uniforms.rain)*sat(1.27-0.33*p.y);
    }
    if (key==5.0) {
        var edgeLight: f32 = smoothstep(0.73,0.997,st.y+0.173*(m.y-0.5));
        c += (sodium()*0.187+vec3f(0.031,0.073,0.119))*edgeLight*(0.311+0.791*m.z);
        c += (vec3f(0.393,0.227,0.132)+0.371*sodium())*albedo*(0.431+0.531*s.z);
        var growth: f32 = smoothstep(0.311,0.713,m.x+s.w*0.17)*(1.0-smoothstep(0.091,0.781,p.y));
        c *= mix(vec3f(0.777),vec3f(0.417,0.591,0.319),growth)*(0.191+0.809*smoothstep(-1.0,-0.57,st.y));
    }
    if (key==2.0 && p.y<0.11 && size.z>33.0 && p.x>0.0) {
        var strip: f32 = smoothstep(0.03,0.071,p.y);
        var score: f32 = 0.24+0.751*wash(p.xz*vec2f(7.119,0.073)).y;
        var railGlint: vec3f = mix(vec3f(0.261,0.379,0.597),sodium(),sat(0.19+0.71*s.x));
        var flash: f32 = bell((fract((p.z-3.6)/7.113+0.5)-0.5)*6.417);
        c += railGlint*strip*score*sat(n.y+0.531)*(0.131+0.497*flash+0.617*m.z);
        c += vec3f(0.327,0.477,0.721)*score*smoothstep(0.71,0.99,abs(st.x))*strip*sat(n.y);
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
        var amount: f32 = 0.471*exp(-ds/(cone*cone))+4.417*exp(-ds*36.7);
        var skirt: f32 = bell((r.x-0.23*r.y)/(0.17+0.29*abs(r.y)));
        amount += 0.197*skirt*bell((r.y+0.689)*0.637)*uniforms.rain;
        sum += sodium()*amount*(12.37/(7.311+d));
    }
    return sum;
}
fn bitt(p: vec3f) -> f32 {
    var r: f32 = length(p.xz);
    var body: f32 = max(r-0.191+0.029*sin(5.411*p.y),abs(p.y-0.279)-0.271);
    var crown: f32 = length(vec2f(max(0.0,r-0.123),p.y-0.517))-0.137;
    var footing: f32 = max(r-0.29,abs(p.y-0.097)-0.071);
    var fillet: f32 = length(vec2f(r-0.173,p.y-0.171))-0.057;
    footing = min(footing,fillet);
    var q: vec3f = abs(p)-vec3f(0.391,0.071,0.371);
    var base: f32 = length(max(q+vec3f(0.013),vec3f(0.0)))+min(0.0,max(max(q.x,q.y),q.z)+0.013)-0.013;
    var bolt: vec2f = abs(p.xz)-vec2f(0.291,0.279);
    var pin: f32 = max(length(bolt)-0.041,p.y-0.151);
    return min(min(body,crown),min(footing,min(base,pin)));
}
fn mooring(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    var origin: vec3f = vec3f(-1.911,0.0,3.811);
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
            var m: vec4f = wash(p.xy+p.zy*vec2f(0.471,0.331));
            var s: vec4f = wash((p.xy+p.zy*vec2f(0.471,0.331))*4.619);
            var normal: vec3f = normalize(n+0.317*(s.xyz-vec3f(0.5))+0.123*(m.xyz-vec3f(0.5)));
            var r: vec3f = reflect(ray,normal);
            var rust: vec3f = mix(vec3f(0.041,0.049,0.067),vec3f(0.247,0.083,0.029),m.w);
            var c: vec3f = lightAt(world,normal,ray,rust*(0.49+0.731*s.z),1.17,101.0);
            c += vec3f(0.171,0.241,0.319)*smoothstep(0.37,0.731,r.y)*(0.211+0.49*s.x+0.471*s.z);
            var scuff: f32 = bell((length(p.xz)-0.211)*29.17);
            c += vec3f(0.19,0.113,0.069)*s.w*scuff*(0.31+s.z);
            c += vec3f(0.121,0.093,0.081)*s.z*sat(r.z)*(0.291+m.z);
            c += sodium()*(0.171+1.11*m.z)*bell((r.x+0.731)*6.1)*sat(r.y+0.29);
            c += sodium()*2.171*bell((r.y-0.29)*11.1)*smoothstep(0.21,0.91,-r.x);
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
    if (hit.w >= depth && depth < 91.0) {
        var p: vec3f = eye + depth * ray;
        var s: vec4f = wash(p.xz * 0.54);
        var m: vec4f = wash(p.xz * 3.85);
        var grit: vec4f = wash(p.xz * (vec2f(6.3, 3.7)));
        grit.z = mix(grit.z, 0.5, smoothstep(5.0, 25.0, depth));
        // Concrete slab expansion joints + drainage channel pooling puddles near the rail tracks & bollard apron.
        var slabUV: vec2f = p.xz * vec2f(0.55, 0.36);
        var slabEdge: vec2f = abs(fract(slabUV) - vec2f(0.5));
        var joint: f32 = smoothstep(0.472, 0.498, max(slabEdge.x, slabEdge.y));
        var railChannel: f32 = exp(-sq((p.x - 0.211) * 1.15)) * 0.123 + exp(-sq((p.x - 1.508) * 1.45)) * 0.073;
        var runoff: f32 = wash(p.xz*vec2f(1.419,0.411)+vec2f(m.x*0.33)).x;
        var puddleField: f32 = s.x * 0.527 + m.y * 0.117 + runoff * 0.296 + railChannel + 0.267 * (uniforms.rain - 0.511) - joint * 0.127 + 0.039 * (grit.z-0.5);
        var puddleMask: f32 = smoothstep(0.469, 0.512, puddleField);
        var dampRim: f32 = smoothstep(0.36, 0.52, puddleField) * (1.0 - puddleMask);

        var concreteN: vec3f = normalize(vec3f(0.11 * (m.x - 0.5) + 0.06 * (grit.x - 0.5), 1.0, 0.09 * (m.y - 0.5) + 0.06 * (grit.y - 0.5)));
        var n: vec3f = normalize(mix(concreteN, vec3f(0.0, 1.0, 0.0), puddleMask));
        var ripple: vec2f = rings(p.xz);
        n = normalize(n + (0.227 * puddleMask + 0.018 * dampRim) * uniforms.rain * vec3f(ripple.x, 0.0, ripple.y));

        // Keep the waterline and the mirrored cable bins on the same ray.
        var virtualEye: vec3f = vec3f(eye.x, -eye.y, eye.z);
        var ideal: vec3f = vec3f(ray.x, -ray.y, ray.z);
        var delta: vec3f = reflect(ray, n) - ideal;
        var fade: f32 = (1.0 - smoothstep(11.0, 67.0, depth)) * min(1.0, depth * 0.231);
        delta.y = max(-0.531 * ideal.y, delta.y);
        var r: vec3f = normalize(ideal + fade * delta);
        var cut: f32 = eye.y / r.y;
        var source: vec3f = virtualEye + r * cut + vec3f(0.0, 0.0001, 0.0);
        var reflected: vec4f = dock(source, r, 91.0);
        reflected = mooring(source, r, reflected);
        reflected = rigging(r, reflected, 1, cut);
        var reflection: vec3f = reflected.rgb + lampsAt(source, r, reflected.w);

        var concCol: vec3f = vec3f(0.077, 0.081, 0.087) * (0.28 + 0.86 * s.y + 0.34 * m.z + 0.22 * grit.z);
        concCol *= (1.0 - 0.42 * joint) * (1.0 - 0.36 * dampRim);
        var stone: vec3f = lightAt(p, concreteN, ray, concCol, 0.37 + 0.57 * dampRim, 26.0);
        var fresnel: f32 = 0.251 + 0.749 * pow(sat(1.0 + ray.y), 2.93);
        var reflAmt: f32 = mix(0.089 + 0.217 * dampRim, 0.97, puddleMask) * fresnel;
        c = mix(stone, reflection, sat(reflAmt));

        var gravel: f32 = smoothstep(0.49, 0.713, grit.z * 0.55 + m.z * 0.30 + s.y * 0.15);
        c += sodium() * (0.04 + 0.48 * gravel * gravel) * bell((p.x + 1.317) * 1.911) * bell((p.z - 4.11) * 0.431) * (1.0 - puddleMask);
        var anchor: f32 = 1.0 - 0.841 * bell(length(p.xz - vec2f(-1.911, 3.811)) * 2.171);
        var spill: f32 = sat(1.0 - smoothstep(1.83, 3.719, p.x));
        var damp: f32 = (0.41+0.517*uniforms.rain)*bell((p.z-4.571)*0.73);
        var gleam: f32 = smoothstep(0.49,0.831,0.79*grit.z+0.491*m.z);
        c += damp*(vec3f(0.093,0.141,0.247)+sodium()*bell((p.x+1.411)*1.611))*gleam*(0.73-0.491*puddleMask);
        var scatter: f32 = smoothstep(0.279,0.821,0.331*m.z+0.637*grit.z+0.191*s.y);
        // The wet dock stretches each floodlamp along the sightline.
        // Rough aggregate throws off small sharp glints beside the pools.
        var flare: f32 = 0.0;
        var cool: f32 = 0.0;
        var splinter: f32 = (grit.z-0.5)*0.013+(m.z-0.5)*0.037;
        for (var k: i32 = 0; k<5; k++) {
            var incident: vec3f = normalize(lamp(f32(k))-p);
            var mirrored: vec3f = reflect(ray,vec3f(0.0,1.0,0.0));
            var err: vec3f = mirrored-incident;
            var crossFall: f32 = bell((err.x+splinter*0.83)*(47.0+39.0*puddleMask));
            var spread: f32 = bell(err.y*(7.311+6.71*puddleMask));
            flare += crossFall*spread/(1.0+0.43*f32(k));
            cool += bell((err.x+splinter)*7.1)*bell(err.y*2.31);
        }
        var fracture: f32 = 0.173+0.827*smoothstep(0.361,0.637,0.413*grit.z+0.531*m.y+0.121*s.x);
        var glint: f32 = fracture*mix(0.011+0.297*gravel,0.231+1.53*scatter,puddleMask);
        c += vec3f(0.053,0.107,0.199)*scatter*(0.13+0.531*puddleMask)*(0.37+cool);
        c += sodium()*(1.71+2.41*uniforms.rain)*flare*glint;
        var warped: f32 = 0.671*m.z+0.39*grit.y;
        var steel: f32 = bell((p.x-0.21)*13.7)+bell((p.x-1.509)*13.7);
        var rim: f32 = smoothstep(0.281,0.491,puddleField)*(1.0-puddleMask);
        var fleck: f32 = smoothstep(0.61,0.93,warped)*sat(1.17-depth*0.047);
        c += mix(vec3f(0.079,0.169,0.313),sodium(),sat(0.31+0.69*cool))*fleck*(0.11+0.71*rim);
        c *= 1.0-0.61*steel;
        c = haze(c * anchor * spill, ray, depth);
    }
    return vec4f(c+lampsAt(eye,ray,hit.w),hit.w);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
