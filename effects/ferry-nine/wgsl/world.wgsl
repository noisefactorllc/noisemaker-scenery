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
    var t: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.79*(uniforms.travel-0.5),1.32+0.32*uniforms.altitude+0.071*uniforms.wave*sin(5.0*t),0.71*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var t: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,uniforms.wave*(0.014*sin(3.0*t)+0.007*cos(7.0*t)));
    var yz: vec2f = turn(vec2f(film.y,0.879),-(0.109+0.012*uniforms.wave*cos(5.0*t)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.113*(uniforms.travel-0.5)-0.031);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn sun() -> vec3f { return normalize(vec3f(0.945,0.145,1.0)); }

fn trace(eye: vec3f, ray: vec3f, limit: f32) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(1e-8));
    for (var g: i32 = 0; g < 35; g++) {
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
                if (g >= 26 && g < 32) {
                    var part: i32 = (i-312)%24;
                    if (part <= 7) {
                        // Clip the four corners of the hull and passenger decks.
                        // The same planes cut primary, reflected and solar rays.
                        var run: f32 = 0.22;
                        var rake: f32 = 0.56;
                        if (part < 2) { run = 1.22; rake = 0.69; }
                        for (var j: i32 = 0; j < 4; j++) {
                            var signs: vec2f = vec2f(1.0-2.0*f32(j%2),1.0-2.0*f32(j/2));
                            var wall: vec2f = signs*vec2f(rake,1.0);
                            var depth: f32 = dot(wall,d.xz);
                            var gap: f32 = dot(vec2f(rake,1.0),extent.xz)-rake*run-dot(wall,o.xz);
                            if (depth < 0.0) { nearT = max(nearT,gap/min(-0.00000001,depth)); }
                            else { farT = min(farT,gap/max(0.00000001,depth)); }
                        }
                        if (nearT >= min(farT,best.x)) { continue; }
                    }
                }
                best = vec3f(nearT,f32(i),farT-nearT);
            }
        }
    }
    return best;
}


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




fn tap(p: vec2f) -> vec3f {
    var coord: vec2f = p-vec2f(0.0,(2.14/3.14)*max(p.y-18.0,0.0));
    var st: vec2f = clamp(coord/0.045+vec2f(447.5,47.5),vec2f(0.0),vec2f(894.999,766.999));
    var i: vec2i = vec2i(st);
    var f: vec2f = fract(st);
    var a: vec3f = textureLoad(landTex,i,0).xyz;
    var b: vec3f = textureLoad(landTex,i+vec2i(1,0),0).xyz;
    var c: vec3f = textureLoad(landTex,i+vec2i(0,1),0).xyz;
    var d: vec3f = textureLoad(landTex,i+vec2i(1,1),0).xyz;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

fn sea(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    if (ray.y > -0.0001) { return 180.0; }
    var head: f32 = (eye.y-0.367)/(-ray.y);
    var stop: f32 = min(limit,(eye.y+0.222)/(-ray.y));
    if (head >= stop) { return 180.0; }
    if (ray.z*head+eye.z > 61.0) {
        var dFar: f32 = (eye.y-0.049)/(-ray.y);
        if (dFar < limit) { return dFar; }
        return 180.0;
    }
    var last: f32 = head;
    var d: f32 = head;
    for (var i: i32 = 0; i < 41; i++) {
        var p: vec3f = eye+ray*d;
        var h: f32 = p.y-tap(p.xz).x;
        if (h <= 0.0) {
            for (var k: i32 = 0; k < 6; k++) {
                var mid: f32 = 0.5*(last+d);
                var q: vec3f = eye+ray*mid;
                if (q.y > tap(q.xz).x) { last = mid; } else { d = mid; }
            }
            return d;
        }
        if (d >= stop) { break; }
        last = d;
        d = min(stop,d+max((stop-head)/39.0,h*0.55));
    }
    return 180.0;
}

fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var dir: vec2f = ray.xy/max(0.15,ray.z);
    var py: f32 = max(0.0,dir.y);
    var flow: vec2f = vec2f(0.21*sin(t),0.12*cos(t));
    var uv: vec2f = dir*vec2f(3.1,7.1)+flow;
    var cloud: f32 = fbm(uv+vec2f(0.51*noise2(uv*2.17+flow)));
    var shade: f32 = fbm(uv*vec2f(1.91,3.6)+vec2f(2.31,0.7)*cloud);
    var wisps: f32 = noise2(vec2f(uv.x*6.9,uv.y*21.0+6.81*cloud));
    var glow: f32 = exp(-3.74*length(ray-sun()));
    var west: f32 = smoothstep(-0.87,1.09,dir.x);
    var sunset: f32 = exp(-3.26*py)*west;
    var sky: vec3f = mix(vec3f(0.32,0.31,0.39),vec3f(0.026,0.132,0.33),smoothstep(0.015,0.43,py));
    sky += vec3f(1.93,0.401,0.062)*sq(sunset)+vec3f(2.1,0.78,0.13)*glow;
    var mask: f32 = smoothstep(0.36,0.72,0.67*cloud+0.39*shade+0.12*wisps);
    var edge: f32 = smoothstep(0.17,0.72,shade+0.21*wisps-0.14*cloud);
    var cloudTint: vec3f = mix(vec3f(0.058,0.122,0.248),vec3f(0.33,0.115,0.152),sunset+0.26*west);
    cloudTint += vec3f(2.85,0.654,0.124)*(0.21*west+1.53*glow)*sq(edge);
    sky = mix(sky,cloudTint,mask*0.79);
    sky += vec3f(3.01,0.83,0.072)*glow*glow*glow*(0.29+0.54*(1.0-mask)+0.33*wisps);
    if (dir.y > 0.294 || ray.z < 0.09) { return sky; }
    // Several shorelines slide separately, including the reflected view.
    for (var j: i32 = 0; j < 3; j++) {
        var k: f32 = f32(j);
        var z: f32 = 113.0-23.0*k;
        var p: vec2f = eye.xy+dir*(z-eye.z);
        var x: f32 = 0.456*p.x+11.1*k;
        var id: f32 = floor(x);
        var f: f32 = fract(x)-0.5;
        var seed: f32 = hashCell(vec2f(id,k));
        var district: f32 = exp(-sq(0.043*p.x))+0.36*exp(-sq(0.035*p.x-1.03));
        var top: f32 = 1.65+(0.67+district*1.03)*sq(seed)*(14.0-4.24*k);
        var shoulder: f32 = smoothstep(0.16,0.49,abs(f));
        var roof: f32 = top-0.65*shoulder;
        var spire: f32 = (1.0-smoothstep(0.003,0.041,abs(f)))*step(0.71,seed);
        var base: f32 = 0.81+noise2(vec2f(x*0.22,k))*1.52;
        var facade: f32 = step(abs(f),0.321+0.164*hashCell(vec2f(id,6.7+k)));
        var h: f32 = mix(base,roof+2.47*spire,facade);
        if (p.y > h) { continue; }
        var w: vec2f = vec2f(6.0*x+0.5,2.87*p.y+10.0*k);
        var resident: f32 = hashCell(floor(w));
        var floorLit: f32 = hashCell(vec2f(id,floor(w.y)));
        var windowLight: f32 = smoothstep(0.51,0.83,resident+0.37*floorLit);
        var cut: vec2f = abs(fract(w)-vec2f(0.5));
        var pane: f32 = (1.0-smoothstep(0.083,0.49,cut.x))*(1.0-smoothstep(0.04,0.46,cut.y));
        var bulb: vec3f = mix(vec3f(2.51,1.42,0.57),vec3f(1.57,2.17,3.12),step(0.76,floorLit));
        var dark: vec3f = mix(vec3f(0.022,0.034,0.066),vec3f(0.153,0.149,0.182),0.76-0.31*k);
        dark *= 0.44+0.57*seed+0.29*step(-0.21,f);
        dark += vec3f(0.72,0.223,0.07)*glow*sq(sat(1.0+f))*0.43;
        var reflection: f32 = exp(-sq((p.y-0.71)*2.9));
        var shore: vec3f = vec3f(1.85,0.77,0.193)*reflection*sq(resident);
        sky = dark+bulb*windowLight*pane*(0.08+0.265*seed)*step(p.y,roof)+shore;
        sky += vec3f(2.9,0.33,0.037)*spire*exp(-sq(5.07*(p.y-h)));
    }
    // Shells are cut from a fan of curved roofs at different depths.
    if (dir.x < -0.14 && dir.x > -0.91 && dir.y < 0.18) {
        for (var i: i32 = 0; i < 5; i++) {
            var k: f32 = f32(i);
            var p: vec2f = eye.xy+dir*(52.0-1.77*k-eye.z);
            var x: f32 = p.x+28.5-2.58*k;
            var level: f32 = p.y-0.96;
            var size: f32 = 2.39+3.82*exp(-sq(0.48*(k-2.0)));
            var y: f32 = level/size;
            var turnSide: f32 = 1.0-2.0*step(2.5,k);
            var lobe: f32 = x*turnSide/size;
            var heel: f32 = -0.83+0.78*y-0.16*y*y;
            var lip: f32 = 0.68-0.91*y*y;
            var width: f32 = lip-heel;
            var span: f32 = (lobe-heel)/max(0.02,width);
            if (y >= 0.0 && y < 1.0 && span > 0.0 && span < 1.0) {
                var rib: f32 = sat(0.71+0.28*cos(41.0*span+2.8*y));
                var light: f32 = smoothstep(0.1,0.52,span)*(1.0-0.57*smoothstep(0.57,0.81,span));
                var glint: f32 = exp(-57.0*abs(1.0-span));
                var porcelain: vec3f = mix(vec3f(0.089,0.117,0.171),vec3f(0.96,0.864,0.77),light);
                sky = porcelain*(0.65+0.49*rib)+glint*vec3f(1.97,1.12,0.51);
                var cove: f32 = 0.75*sq(sat(1.0-2.64*(1.0-span)));
                var glass: f32 = (1.0-smoothstep(0.18+cove,0.23+cove,y))*smoothstep(0.06,0.32,span);
                sky = mix(sky,vec3f(0.023,0.027,0.046)+vec3f(0.37,0.14,0.041)*exp(-sq(23.0*(y-cove-0.177))),glass);
            }
            if (abs(x) < 3.62 && p.y <= 0.96 && p.y >= 0.0) {
                var windowLight: f32 = step(0.34,fract(p.x*2.37))*smoothstep(0.31,0.73,p.y);
                sky = vec3f(0.041,0.033,0.041)+vec3f(1.51,0.62,0.152)*windowLight;
            }
        }
    }
    return sky;
}

fn objectLight(p: vec3f, ray: vec3f, hit: vec3f, t: f32, sunlit: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var origin: vec4f = textureLoad(poseTex, vec2i(0, i), 0);
    var u: vec4f = textureLoad(poseTex, vec2i(1, i), 0);
    var v: vec4f = textureLoad(poseTex, vec2i(2, i), 0);
    var w: vec4f = textureLoad(poseTex, vec2i(3, i), 0);
    var rel: vec3f = p - origin.xyz;
    var q: vec3f = vec3f(dot(u.xyz, rel), dot(v.xyz, rel), dot(w.xyz, rel));
    var size: vec3f = vec3f(u.w, v.w, w.w);
    var st: vec3f = q / max(size, vec3f(0.001));
    var key: f32 = origin.w;

    var edge: vec3f = size - abs(q);
    var normal: vec3f = u.xyz * sign(q.x);
    if (edge.y < edge.x) { normal = v.xyz * sign(q.y); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * sign(q.z); }

    var rake: f32 = 0.56;
    var run: f32 = 0.22;
    if (i >= 312 && i < 384 && (i-312)%24 < 2) { run = 1.22; rake = 0.69; }
    if (i >= 312 && i < 384 && (i-312)%24 <= 7 && edge.x*rake+edge.z-rake*run < 0.00037) {
        normal = normalize(rake*sign(q.x)*u.xyz+sign(q.z)*w.xyz);
    }
    var face: vec2f = vec2f(q.x + q.z, q.y);
    var grit: f32 = fbm(face * 8.4);
    var ndl: f32 = sat(dot(normal, sun()));
    var rim: f32 = pow(1.0 - sat(dot(-ray, normal)), 3.0);
    var sunsetWarm: vec3f = vec3f(1.95, 0.72, 0.22);
    var bulb: vec3f = vec3f(3.15, 1.32, 0.34);

    if (key < 2.5) {
        var longAxis: f32 = q.y;
        var crossAxis: f32 = q.x+q.z;
        if (key == 0.0) { longAxis = p.x*0.851024+p.z*0.525126; crossAxis = q.z; }
        var plate: vec2f = vec2f(longAxis*3.2,12.0*crossAxis);
        var bolt: vec2f = fract(plate)-vec2f(0.5);
        var stud: f32 = exp(-31.0*dot(bolt,bolt));
        var web: f32 = abs(abs(st.x)-0.82);
        var seam: f32 = 1.0-smoothstep(0.025,0.09,web);
        var scuff: f32 = noise2(plate*vec2f(0.64,2.95));
        var steel: vec3f = mix(vec3f(0.013,0.022,0.043),vec3f(0.084,0.088,0.093),grit);
        steel *= (0.69+0.81*scuff)*(0.51+1.7*ndl*sunlit);
        steel += sunsetWarm*(0.18*ndl*sunlit+0.115*rim)*(0.39+0.76*grit);
        steel += (0.122*seam+0.087*stud)*(0.44+0.69*scuff)*vec3f(1.0,0.7,0.41);
        if (key == 0.0 || key == 0.5) {
            var uBridge: f32 = dot(p.xz-vec2f(0.0,15.94),vec2f(0.851024,0.525126));
            var panel: f32 = abs(fract(uBridge*1.4285714)-0.5);
            steel *= 0.41+0.59*smoothstep(0.01,0.088,panel);
            var xBrace: f32 = abs(fract(2.0*uBridge+0.62*q.z)-0.5);
            steel += vec3f(0.06,0.041,0.025)*smoothstep(0.42,0.49,xBrace);
            var span: f32 = abs(fract(uBridge/2.8+0.5)-0.5);
            var dr: f32 = sq(2.8*span)+sq((p.y-6.72)*1.6);
            if (key == 0.5) {
                var chase: f32 = sq(sq(sat(cos(0.72*uBridge-2.0*t+uniforms.traffic*3.0))));
                steel += bulb*(0.59+0.41*chase)*(11.1*exp(-126.0*dr)+0.42*exp(-6.1*dr));
            }
        }
        return steel;
    }
    if (key < 3.0) {
        var course: f32 = p.y*2.8;
        var tile: vec2f = vec2f(1.61*face.x+0.5*floor(course),course);
        var grout: vec2f = abs(fract(tile)-vec2f(0.5));
        var slab: f32 = 1.0-smoothstep(0.43,0.49,max(grout.x,grout.y));
        var lit: f32 = exp(-2.4*abs(6.2-p.y));
        return vec3f(0.176,0.145,0.124)*(0.4+0.52*slab+0.56*grit)*(0.47+1.31*ndl)+vec3f(0.81,0.34,0.091)*lit*sat(1.0-0.72*abs(st.z));
    }
    if (key == 7.5) { return vec3f(4.53,1.97,0.399)*(0.24+0.76*smoothstep(0.0,0.31,1.0-min(abs(st.x),abs(st.z)))); }
    if (key == 7.0) { return vec3f(12.0,6.5,3.76); }
    if (key == 8.0) { return vec3f(6.4,0.09,0.043); }
    if (key == 9.0) { return vec3f(0.044,4.9,1.23); }
    if (key == 6.0) { return vec3f(0.027,0.082,0.086)*(0.54+ndl+grit); }
    if (key == 6.5) { return mix(vec3f(0.019,0.031,0.049),vec3f(0.65,0.32,0.18),1.0-smoothstep(0.18,0.27,abs(st.y-0.3))); }
    // Heritage emerald-and-cream harbor ferries (keys 3.0, 4.0, 5.0)
    if (key == 3.0) {
        // Deep glossy heritage emerald hull with dark anti-fouling boot-top, cream rub-rail & brass portholes
        var bootTop: f32 = 1.0 - smoothstep(-0.62, -0.32, st.y);
        var creamStripe: f32 = smoothstep(0.56, 0.72, st.y);
        var porthole: f32 = (1.0 - smoothstep(0.11, 0.19, length(vec2f(fract(q.x * 1.15) - 0.5, (st.y - 0.12) * 1.6))));
        var hullCol: vec3f = mix(vec3f(0.012, 0.115, 0.088), vec3f(0.018, 0.022, 0.032), bootTop);
        hullCol = mix(hullCol, vec3f(0.68, 0.56, 0.34), creamStripe);
        hullCol *= (0.45 + 0.85 * ndl + 0.45 * grit);
        var glint: f32 = pow(sat(dot(reflect(ray,normal),sun())),12.0);
        hullCol += sunsetWarm*(0.087*rim+0.26*glint);
        var ring: f32 = abs(length(vec2f(fract(q.x*2.23)-0.5,(st.y-0.018)*0.93))-0.111);
        hullCol += vec3f(0.58,0.37,0.13)*exp(-sq(19.0*ring));
        return hullCol*(1.0-0.68*porthole);
    }
    if (key == 4.0 || key == 4.5) {
        // Warm cream passenger cabin with finely mullioned glowing golden saloon windows & cozy interior depth
        var winBand: f32 = (1.0 - smoothstep(0.54, 0.72, abs(st.y))) * smoothstep(0.06, 0.15, abs(fract(q.x * 2.42) - 0.5));
        var endWindow: f32 = (1.0 - smoothstep(0.52, 0.72, abs(st.y))) * smoothstep(0.08, 0.18, abs(fract(q.z * 1.45) - 0.5));
        var paneMask: f32 = mix(winBand, endWindow, step(edge.x, edge.z));
        var bayId: f32 = hashCell(vec2f(floor(q.x * 2.42) + f32(i) * 3.0, f32(i)));
        var interiorWarm: f32 = 0.046 + 0.67 * sq(bayId) + 0.083 * (1.0 - abs(st.y));
        var creamSiding: vec3f = vec3f(0.58, 0.50, 0.38) * (0.45 + 0.75 * ndl + 0.30 * grit);
        var saloonGlow: vec3f = vec3f(2.48, 1.24, 0.43) * interiorWarm * (0.72 + 0.38 * grit);
        var glazing: f32 = (q.x+q.z)*4.84;
        var mullion: f32 = smoothstep(0.009,0.069,abs(fract(glazing)-0.5));
        var silhouette: f32 = 1.0-smoothstep(0.35,0.74,abs(fract(glazing*0.32+0.17*bayId)-0.5)+0.69*abs(st.y+0.5));
        var room: vec3f = saloonGlow*mullion*(1.0-0.87*silhouette);
        if (key == 4.5) { room *= vec3f(0.082,0.12,0.18); }
        return mix(creamSiding*0.71,room,paneMask);
    }
    // White-painted upper deck overhangs, railings & wheelhouse trim catching golden sunset light
    var trimCol: vec3f = vec3f(0.68, 0.62, 0.50) * (0.31 + 0.46 * ndl + 0.26 * grit) + sunsetWarm * 0.12 * rim;
    return trimCol + bulb * 0.068 * smoothstep(0.6, 1.0, -normal.y);
}


fn mist(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, offset: f32) -> vec3f {

    var slope: vec2f = ray.xy/max(0.14,ray.z);
    var windUV: vec2f = vec2f(cos(t),sin(t));
    var vapor: f32 = noise2(slope*vec2f(9.1,17.0)+windUV*0.32);
    var path: f32 = 1.0-exp(-min(depth,52.0)*0.012*(0.22+uniforms.veil)*(0.56+0.84*vapor));
    var color: vec3f = mix(col,vec3f(0.14,0.13,0.16)*(0.5+vapor),path);

    return color;
}



// The quay and its hardware share a local vertical section. Coils sit
// on the flared foot of the casting and unwind along the stone coping.
fn mooring(p: vec3f) -> vec3f {
    var q: vec2f = p.xz-vec2f(-2.11,3.42);
    return vec3f(dot(q,vec2f(0.773643,0.633622)),p.y-0.555,dot(q,vec2f(-0.633622,0.773643)));
}
fn postProfile(p: vec3f) -> f32 {
    var x: f32 = length(p.xz);
    var hub: f32 = length(vec2f(max(0.0,x-0.226),p.y-0.513))-0.072;
    var foot: f32 = length(vec2f(max(0.0,x-0.267),p.y-0.036))-0.038;
    var throat: f32 = 0.178+0.064*smoothstep(0.32,0.53,p.y)+0.047*(1.0-smoothstep(0.03,0.21,p.y));
    var stem: f32 = max(x-throat,abs(p.y-0.272)-0.24);
    return min(min(hub,foot),stem);
}
fn hawser(z: f32) -> f32 {
    var s: f32 = max(0.0,-z);
    return 0.258-0.51*smoothstep(0.13,1.71,s)+0.093*sin(4.41*s)*smoothstep(0.0,0.57,s);
}
fn coil(p: vec3f) -> vec2f {
    var r: f32 = length(p.xz);
    var h: f32 = p.y-0.131;
    var lower: f32 = length(vec2f(r-0.258,h));
    var upper: f32 = length(vec2f(r-0.239,h-0.111));
    var phase: f32 = atan2(p.z,p.x+0.0000001);
    var angle: f32 = atan2(h,r-0.258+0.0000001);
    if (upper < lower) { angle = atan2(h-0.111,r-0.239+0.0000001); }
    var path: f32 = 16.0*phase;
    var uncoil: f32 = length(vec2f(p.x-hawser(p.z),p.y-0.057-0.074*exp(-sq(p.z*1.7))));
    var dist: f32 = min(lower,upper);
    if (p.z < 0.0 && uncoil < dist) {
        dist = uncoil;
        angle = atan2(p.y-0.057-0.074*exp(-sq(p.z*1.7)),p.x-hawser(p.z)+0.0000001);
        path = 62.0*p.z;
    }
    var strand: f32 = 3.0*angle-path;
    return vec2f(dist-0.052-0.0063*cos(strand),strand);
}
fn iron(p: vec3f) -> vec2f {
    var post: f32 = postProfile(p);
    var rope: vec2f = coil(p);
    if (rope.x < post) { return vec2f(rope.x,4.0); }
    return vec2f(post,3.0);
}
fn berth(eye: vec3f, ray: vec3f, limit: f32) -> vec2f {
    var hit: vec2f = vec2f(limit,0.0);
    var aim: vec3f = vec3f(0.773643,0.0,0.633622);
    var dist: f32 = dot(eye,aim)-1.25*aim.x;
    var v: f32 = dot(ray,aim);
    if (ray.y < -0.001) {
        var deck: f32 = (0.555-eye.y)/ray.y;
        if (deck > 0.0 && deck < limit && dist+v*deck < 0.0) { hit = vec2f(deck,1.0); }
    }
    if (v < -0.001 && dist >= 0.0) {
        var wall: f32 = -dist/v;
        if (wall < hit.x && eye.y+ray.y*wall < 0.555) { hit = vec2f(wall,2.0); }
    }
    if (ray.y > -0.0001) { return hit; }
    var o: vec3f = mooring(eye);
    var d: vec3f = vec3f(v,ray.y,dot(ray.xz,vec2f(-0.633622,0.773643)));
    if (abs(d.x) < 0.54 && d.z > 0.41) {
        // Intersect the barrel and cap before marching the close hardware.
        var inv: f32 = 1.0/max(0.001,dot(d.xz,d.xz));
        var top: f32 = (0.57-o.y)/d.y;
        for (var j: i32 = 1; j <= 15; j++) {
            var axis: vec2f = vec2f(0.17,2.09*f32(j));
            var w: vec2f = o.xz-axis;
            var mid: f32 = -dot(d.xz,w)*inv;
            var near: vec2f = w+d.xz*mid;
            var disc: f32 = 0.015625-dot(near,near);
            if (disc < 0.0) { continue; }
            var halfSpan: f32 = sqrt(disc*inv);
            var enter: f32 = max(top,mid-halfSpan);
            if (enter < hit.x && enter < mid+halfSpan) { hit = vec2f(enter,5.0); }
        }
    }
    var m: vec3f = (vec3f(0.0,0.29,-1.28)-o)/(d+vec3f(0.0000001));
    var s: vec3f = vec3f(0.41,0.308,1.64)/abs(d+vec3f(0.0000001));
    var nearT: vec3f = m-s;
    var farT: vec3f = m+s;
    var a: f32 = max(nearT.x,max(nearT.y,nearT.z));
    var end: f32 = min(hit.x,min(farT.x,min(farT.y,farT.z)));
    for (var i: i32 = 0; i < 54; i++) {
        if (a >= end) { break; }
        var k: vec2f = iron(o+d*a);
        if (k.x < 0.00044) { return vec2f(a,k.y); }
        a += 0.68*k.x;
    }
    return hit;
}
fn dock(p: vec3f, ray: vec3f, tag: f32, t: f32) -> vec3f {
    var q: vec3f = mooring(p);
    if (tag > 4.5) {
        var x: vec3f = vec3f(q.x-0.17,q.y,q.z-2.09*round(q.z/2.09));
        var cap: f32 = smoothstep(0.552,0.57,q.y);
        var lip: f32 = exp(-sq(62.0*(q.y-0.491)))+exp(-sq(44.0*(q.y-0.052)));
        var flash: f32 = pow(sat(0.97+6.4*x.x+2.9*x.z),5.0);
        return (vec3f(0.013,0.021,0.034)+vec3f(0.165,0.081,0.027)*flash+vec3f(0.177,0.124,0.095)*lip)*(0.61+noise2(x.xy*32.0))+cap*vec3f(0.27,0.34,0.46);
    }
    if (tag > 2.5) {
        var h: vec2f = vec2f(0.0014,0.0);
        var grad: vec3f = vec3f(iron(q+h.xyy).x-iron(q-h.xyy).x,iron(q+h.yxy).x-iron(q-h.yxy).x,iron(q+h.yyx).x-iron(q-h.yyx).x);
        var pits: f32 = fbm(q.xz*46.7+q.yy*41.0);
        var flake: f32 = noise2(q.xy*126.0+q.zy*108.0);
        var local: vec3f = normalize(grad+vec3f(pits-0.48,flake-0.47,pits-0.39)*0.0017);
        var n: vec3f = vec3f(0.773643*local.x-0.633622*local.z,local.y,0.633622*local.x+0.773643*local.z);
        var rim: f32 = sq(1.0-sat(-dot(n,ray)));
        var r: vec3f = reflect(ray,n);
        var lit: f32 = sat(0.047+dot(n,sun()));
        var ao: f32 = smoothstep(-0.091,0.25,q.y);
        var glint: f32 = exp(-4.6*abs(r.y-0.23))*sat(r.x+0.48);
        if (tag > 3.5) {
            var twist: f32 = coil(q).y;
            var fibre: f32 = 0.73+0.44*cos(twist)+0.096*cos(11.0*twist+2.4*flake);
            var hemp: vec3f = vec3f(0.43,0.239,0.105)*fibre*(0.5+0.73*flake);
            return hemp*(vec3f(0.56,0.59,0.72)*sat(0.61+n.y)+vec3f(2.42,1.34,0.42)*lit)+rim*vec3f(0.23,0.127,0.081);
        }
        var leak: f32 = noise2(q.xz*30.7+q.yy*2.73);
        var rust: f32 = smoothstep(0.48,0.69,0.48*pits+0.43*leak+0.14*flake);
        var base: vec3f = mix(vec3f(0.012,0.018,0.029),vec3f(0.215,0.06,0.021),rust*(0.41+0.6*flake));
        var env: vec3f = vec3f(0.063,0.113,0.21)*sat(0.35+r.y)*ao+vec3f(1.23,0.61,0.24)*glint*ao;
        var col: vec3f = base*(0.27+1.76*lit+0.43*ao)+env*(0.54-0.41*rust)*(0.41+0.74*rim);
        return col+vec3f(2.82,0.96,0.21)*sq(lit)*rim;
    }
    var uv: vec2f = q.xz;
    if (tag > 1.5) { uv.x = p.y; }
    var tile: vec2f = uv*vec2f(2.08,1.37);
    tile.y += floor(tile.x)*0.5;
    var f: vec2f = abs(fract(tile)-vec2f(0.5));
    var gap: f32 = smoothstep(0.468,0.496,max(f.x,f.y));
    var grain: f32 = fbm(uv*37.0);
    var wet: f32 = smoothstep(0.31,0.69,fbm(uv*2.1)+0.16*grain);
    var stone: vec3f = vec3f(0.091,0.056,0.036)*(0.32+0.77*grain+0.54*hashCell(floor(tile)));
    var n: vec3f = normalize(vec3f(0.069*(grain-0.46),1.0,0.082*(wet-0.55)));
    var r: vec3f = reflect(ray,n);
    var fade: f32 = smoothstep(0.253,0.53,length(q.xz));
    var contact: f32 = length(vec2f(q.x-hawser(q.z),max(q.z,0.0)));
    var lamp: f32 = noise2(vec2f(39.0*r.x+11.0*r.z,3.7*p.y));
    var sheen: vec3f = vec3f(0.093,0.153,0.27)+vec3f(2.67,0.96,0.27)*pow(lamp,9.0)*smoothstep(0.27,0.72,noise2(uv*3.1));
    var col: vec3f = stone+sheen*(0.16+1.084*wet)*sq(1.0-abs(ray.y))*step(tag,1.1);
    return col*(1.0-gap*0.89)*(0.22+0.78*fade)*smoothstep(0.0,0.118,contact);
}

// Foliage is integrated only within the rounded crown intervals.
// A stem fixed to the promenade carries each wind-swept cluster.
fn trees(eye: vec3f, ray: vec3f, depth: f32, t: f32, color: vec3f) -> vec3f {
    if (ray.x > -0.39 || depth < 11.0 || ray.y > 0.34 || ray.y < -0.136) { return color; }
    var col: vec3f = color;
    for (var i: i32 = 4; i >= 0; i--) {
        var k: f32 = f32(i);
        var foot: vec3f = vec3f(-10.54,0.555,12.49)+vec3f(-0.633622,0.0,0.773643)*(k*2.86);
        var rel: vec3f = eye-foot;
        var h: f32 = 2.42+0.52*sin(k*4.41);
        var l: f32 = -dot(rel.xz,ray.xz)/max(dot(ray.xz,ray.xz),0.01);
        var p: vec3f = rel+l*ray;
        if (l < depth && p.y > 0.0 && p.y < h && length(p.xz) < 0.115-0.023*p.y) { col = vec3f(0.015,0.019,0.021); }
        var center: vec3f = vec3f(0.14,h,0.01);
        var along: f32 = dot(center-rel,ray);
        var mid: vec3f = rel+along*ray-center;
        var chord: f32 = 2.79-dot(mid,mid);
        if (chord < 0.001 || along-sqrt(chord) > depth) { continue; }
        for (var j: i32 = 0; j < 7; j++) {
            var v: f32 = 0.88-0.295*f32(j);
            var off: f32 = sqrt(chord)*v;
            if (along+off > depth) { continue; }
            var q: vec3f = mid+off*ray;
            var leaves: vec2f = q.xy+q.z*vec2f(0.31,-0.49)+vec2f(17.1*k+0.043*sin(t+q.y),0.0);
            var branch: f32 = 0.76*noise2(leaves*2.39)+0.32*noise2(leaves*18.1);
            var density: f32 = 1.18-length(q*vec3f(0.87,1.14,1.0))+1.39*(branch-0.51);
            var tip: f32 = sat(0.14+0.44*(q.x+q.y)+0.23*v);
            var leaf: vec3f = mix(vec3f(0.006,0.017,0.022),vec3f(0.43,0.211,0.038),sq(tip)*branch);
            col = mix(col,leaf,smoothstep(0.041,0.214,density));
        }
    }
    return col;
}

// Place the diffraction lobes at the lamp locations so a crossing
// girder can occlude the entire source before it spreads on the lens.
fn sparks(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    if (ray.y < -0.055) { return vec3f(0.0); }
    var lamp: vec3f = vec3f(0.0);
    for (var i: i32 = 4; i < 16; i++) {
        var s: f32 = (f32(i)-8.0)*2.8;
        var delta: vec3f = vec3f(0.851024*s+1.195,6.718,15.94+0.525126*s-1.934)-eye;
        var d: f32 = length(delta);
        var spot: vec2f = ray.xy/ray.z-delta.xy/delta.z;
        var radius: f32 = length(spot);
        if (radius > 0.065 || d > depth+0.45) { continue; }
        var along: f32 = 0.0;
        var axis: vec2f = turn(spot,0.33);
        for (var j: i32 = 0; j < 3; j++) {
            along += exp(-sq(axis.y/0.00102)-abs(axis.x)*63.0);
            axis = vec2f(0.5*axis.x-0.8660254*axis.y,0.8660254*axis.x+0.5*axis.y);
        }
        var core: f32 = exp(-sq(radius/0.0031));
        var light: f32 = (2.86*core+0.81*along+0.47*exp(-79.0*radius))*sat(11.0/d);
        var see: f32 = smoothstep(-0.45,0.08,depth-d)*(1.0-smoothstep(0.043,0.065,radius));
        lamp += vec3f(2.94,1.41,0.344)*light*see;
    }
    if (ray.x < -0.39) {
        for (var i: i32 = 0; i < 3; i++) {
            var delta: vec3f = vec3f(-2.11,2.945,3.42)+vec3f(-0.633622,0.0,0.773643)*(9.12+5.23*f32(i))-eye;
            var d: f32 = length(delta);
            var r: f32 = length(ray-delta/d);
            var flare: f32 = (0.68*exp(-168.0*r)+0.087*exp(-52.0*r))*(1.0-smoothstep(0.041,0.081,r));
            lamp += vec3f(1.12,0.51,0.126)*flare*sat(11.0/d)*smoothstep(-0.47,-0.17,depth-d);
        }
    }
    return lamp;
}

fn wash(eye: vec3f, ray: vec3f, depth: f32, t: f32, color: vec3f) -> vec3f {
    if (ray.y > -0.035) { return color; }
    var direction: vec2f = vec2f(0.773643,0.633622);
    var v: f32 = dot(ray.xz,direction);
    var start: f32 = (1.25*direction.x-dot(eye.xz,direction))/max(v,0.001);
    if (v < 0.019 || start > depth+0.056 || start > 12.0) { return color; }
    var col: vec3f = color;
    for (var i: i32 = 0; i < 6; i++) {
        var k: f32 = f32(i);
        var lane: f32 = 0.91-0.153*k;
        var d: f32 = start+lane/v;
        if (d > depth) { continue; }
        var p: vec3f = eye+d*ray;
        if (p.y > 1.13 || p.y < 0.0) { continue; }
        var s: f32 = dot(p.xz,vec2f(-0.633622,0.773643));
        var wavelet: f32 = 3.1*s-3.0*t+0.62*sin(5.21*s+2.0*t);
        var pulse: f32 = sq(0.5+0.5*cos(wavelet-lane*1.22));
        var top: f32 = 0.215+(0.33+0.38*uniforms.wave)*pulse*(1.0-smoothstep(0.19,1.12,lane));
        var w: vec2f = vec2f(s-0.29*lane+0.11*cos(t),p.y+0.23*lane-0.29*pulse)+vec2f(k*7.6);
        var flakes: f32 = noise2(w*63.0);
        var body: f32 = noise2(w*vec2f(12.0,7.1))+0.33*(flakes-0.39);
        var foam: f32 = smoothstep(0.28,0.65,body)*(1.0-smoothstep(top-0.16,top+0.131,p.y+0.088*(0.47-body)));
        var alpha: f32 = (0.072+0.32*pulse)*foam*sat(3.71*p.y);
        var drop: f32 = smoothstep(0.77,0.96,flakes)*exp(-sq((p.y-top)/0.19))*pulse;
        var lace: vec3f = mix(vec3f(0.17,0.33,0.58),vec3f(1.21,1.22,1.23),sat(0.46*body+0.48*flakes));
        col = mix(col,lace,sat(alpha+drop)*smoothstep(0.0,0.146,depth-d)*(1.0-smoothstep(8.4,11.9,d)));
    }
    return col;
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var pier: vec2f = berth(eye,ray,180.0);
    var waterT: f32 = sea(eye,ray,pier.x);
    var hit: vec3f = trace(eye,ray,min(waterT,pier.x));
    var depth: f32 = hit.x;
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (hit.y >= 0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (pier.y > 0.0 && pier.x < waterT) {
        color = dock(p,ray,pier.y,t);
    } else if (waterT < 180.0) {
        var flow: vec2f = vec2f(sin(t*2.0),cos(t*2.0));
        var span: f32 = min(0.32,0.034+depth*0.002);
        var dx: vec2f = vec2f(span,0.0);
        var field: vec3f = tap(p.xz);
        var roll: f32 = field.z;
        var foam: f32 = field.y;
        var chop: f32 = noise2(p.xz*vec2f(5.2,19.5)-flow*1.2+vec2f(3.6*roll));
        var micro: f32 = noise2(p.xz*vec2f(18.0,54.0)+flow*1.8);
        var foamNoise: f32 = fbm(p.xz*vec2f(3.8,7.2)-flow*0.9);
        var gx: f32 = tap(p.xz-dx).x-tap(p.xz+dx).x;
        var gz: f32 = tap(p.xz-dx.yx).x-tap(p.xz+dx.yx).x;
        var normal: vec3f = normalize(vec3f(gx,2.0*span,gz));
        var up: vec3f = normalize(mix(vec3f(0.0,1.0,0.0),normal,mix(0.426,0.206,smoothstep(9.0,27.0,depth)))+vec3f(0.181*(chop-0.5),0.0,0.117*(micro-0.5)));
        var r: vec3f = reflect(ray,up);
        r.y = abs(r.y)+0.014;
        r = normalize(r);
        var rh: vec3f = trace(p+r*0.031,r,65.0);
        var reflected: vec3f = vec3f(0.0);
        if (rh.y > -0.5) { reflected = objectLight(p+r*(rh.x+0.031),r,rh,t,1.0); }
        else { reflected = horizon(p,r,t); }
        var fres: f32 = 0.059+0.79*pow(1.0-sat(dot(-ray,up)),3.6);
        fres *= 1.0-0.37*smoothstep(19.0,63.0,depth);
        var deepSea: vec3f = mix(vec3f(0.006,0.023,0.047),vec3f(0.037,0.139,0.241),sat(0.16+0.46*chop+0.12*roll));
        color = mix(deepSea,reflected,fres*0.84);
        var cell: f32 = sat(0.43*foamNoise+0.34*micro+0.23*chop);
        var crackle: f32 = 1.0-smoothstep(0.017,0.058,abs(foamNoise+0.21*micro-0.58));
        var lace: f32 = smoothstep(0.13,0.92,foam*(0.13+0.89*cell+0.31*crackle));
        lace *= (0.26+0.61*smoothstep(0.34,0.67,cell)+0.24*crackle);
        var bow: f32 = smoothstep(6.0,12.0,p.z)*smoothstep(0.18,1.54,foam);
        lace = mix(lace,1.0,bow*(0.28+0.65*cell));
        var cap: f32 = smoothstep(0.61,0.83,roll*0.46+chop*0.29+foamNoise*0.25)*(0.41+0.54*uniforms.wave);
        var froth: vec3f = mix(vec3f(0.51,0.64,0.83),vec3f(1.12,0.94,0.82),0.26+0.63*exp(-3.5*length(r-sun())));
        color = mix(color,froth,sat(lace*0.92+cap*0.43));
        color += vec3f(5.1,1.74,0.486)*exp(-11.1*length(r-sun()))*sq(chop)*(0.61+0.77*micro);
    } else {
        color = horizon(eye,ray,t);
    }
    color = trees(eye,ray,depth,t,color);
    color = wash(eye,ray,depth,t,color)+sparks(eye,ray,depth);
    return vec4f(mist(eye,ray,color,depth,t,hashCell(floor(uv*uniforms.resolution))),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
