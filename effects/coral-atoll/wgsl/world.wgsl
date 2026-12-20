// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    caustics: f32,
    coral: f32,
    clarity: f32,
    surface: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;
@group(0) @binding(2) var waveTex: texture_2d<f32>;
@group(0) @binding(3) var rootTex: texture_2d<f32>;
@group(0) @binding(4) var stemTex: texture_2d<f32>;
@group(0) @binding(5) var boxTex: texture_2d<f32>;
@group(0) @binding(6) var tileTex: texture_2d<f32>;
@group(0) @binding(7) var shadeTex: texture_2d<f32>;
@group(0) @binding(8) var schoolTex: texture_2d<f32>;
@group(0) @binding(9) var fluxTex: texture_2d<f32>;
@group(0) @binding(10) var raysTex: texture_2d<f32>;

fn waveLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(waveTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(waveTex,a,0),textureLoad(waveTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(waveTex,a+vec2i(0,1),0),textureLoad(waveTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn bedLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(bedTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(bedTex,a,0),textureLoad(bedTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(bedTex,a+vec2i(0,1),0),textureLoad(bedTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn fluxLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(fluxTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(fluxTex,a,0),textureLoad(fluxTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(fluxTex,a+vec2i(0,1),0),textureLoad(fluxTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn raysLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(raysTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(raysTex,a,0),textureLoad(raysTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(raysTex,a+vec2i(0,1),0),textureLoad(raysTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn shadeLinear(uv: vec2f) -> vec4f {
    var extent: vec2f = vec2f(textureDimensions(shadeTex,0));
    var p: vec2f = clamp(uv*extent-vec2f(0.5),vec2f(0.0),extent-vec2f(1.001));
    var a: vec2i = vec2i(floor(p));
    var f: vec2f = fract(p);
    var lo: vec4f = mix(textureLoad(shadeTex,a,0),textureLoad(shadeTex,a+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(shadeTex,a+vec2i(0,1),0),textureLoad(shadeTex,a+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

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

fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bend(z: f32) -> f32 {
    var p: f32 = z*0.3490658504;
    return 0.303*sin(p)+0.188*cos(2.0*p+1.34)+0.043*sin(5.0*p);
}
fn camera() -> vec3f {
    var z: f32 = 18.0*fract(uniforms.travel);
    return vec3f(bend(z)+(uniforms.drift-0.5)*0.93,1.837+1.13*(uniforms.altitude-0.5),z);
}
fn sight(uv: vec2f) -> vec3f {
    var aspect: f32 = uniforms.resolution.x/uniforms.resolution.y;
    var slope: vec2f = (uv-vec2f(0.5))*vec2f(aspect,1.0)*1.029*max(1.0,min(1.71,1.22/aspect));
    var eye: vec3f = camera();
    return normalize(vec3f(turn(slope,0.019*sin(phase()+0.84))+vec2f((bend(eye.z+5.8)-eye.x)*0.147,-0.086+0.187*(1.84-eye.y)),1.0));
}
fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hashCell(vec2f(i.x, y0)), hashCell(vec2f(i.x + 1.0, y0)), u.x),
        mix(hashCell(vec2f(i.x, y1)), hashCell(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn fbm3Z(p: vec2f, repY: f32) -> f32 {
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    var q: vec2f = p;
    var r: f32 = repY;
    for (var i: i32 = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

fn bedAt(p: vec2f) -> vec4f {
    return bedLinear(vec2f(clamp(0.5+p.x/9.6,0.001,0.999),(fract(p.y/18.0)*1080.0+1.0)/1082.0));
}

fn terrain(eye: vec3f, ray: vec3f) -> f32 {
    var d: f32 = 0.15;
    var h: f32 = 1.0;
    var ox: f32 = max(0.0,abs(ray.x));
    for (var j: i32 = 0; j<94; j++) {
        var p: vec3f = eye+d*ray;
        if (p.y>2.71 || abs(p.x)>4.79 || d>16.0) { break; }
        var y: f32 = p.y-bedAt(p.xz).x;
        if (y<0.0) {
            var a: f32 = d-h;
            var b: f32 = d;
            for (var k: i32 = 0; k<5; k++) {
                var m: f32 = 0.5*(a+b);
                var at: vec3f = eye+m*ray;
                if (at.y<bedAt(at.xz).x) { b = m; } else { a = m; }
            }
            return b;
        }
        h = 0.024+d*0.003+max(0.0,y-0.119)*0.338;
        if (abs(p.x)<0.71) { h = max(h,min((0.71-abs(p.x))/max(0.001,ox),max(0.0,p.y-0.53))); }
        d += h;
    }
    return 24.0;
}
// The closest visible joint or shaft is selected in physical depth.
// Test in the ray's normal plane before solving the cylinder entry.
fn garden(eye: vec3f, ray: vec3f, uv: vec2f, d: f32) -> vec4f {
    var best: vec4f = vec4f(d,-1.0,0.0,0.0);
    var q: vec2f = ray.xy/ray.z;
    var bits: vec4f = textureLoad(tileTex,vec2i(uv*vec2f(192.0,112.0)),0);
    for (var group: i32 = 0; group<4; group++) {
        var mask: u32 = u32(bits[group]);
        for (var n: i32 = 0; n<24; n++) {
            if (mask==0u) { break; }
            var first: u32 = mask&(~mask+1u);
            var i: i32 = group*24+i32(bitcast<u32>(f32(first))>>23u)-127;
            mask = mask&(mask-1u);
            var base: vec4f = textureLoad(rootTex,vec2i(0,i),0);
            if (base.z-eye.z>ray.z*best.x+1.5*base.w) { continue; }
            var kind: f32 = textureLoad(rootTex,vec2i(1,i),0).z;
            for (var arm: i32 = 0; arm<12; arm++) {
                var box: vec4f = textureLoad(boxTex,vec2i(arm,i),0);
                if (q.x<box.x || q.x>box.z || q.y<box.y || q.y>box.w) { continue; }
                for (var j: i32 = 0; j<8; j++) {
                    var ix: i32 = 16*arm+2*j;
                    var a: vec4f = textureLoad(stemTex,vec2i(ix,i),0);
                    var b: vec3f = textureLoad(stemTex,vec2i(ix+1,i),0).xyz;
                    if (kind<0.235 && arm>0) {
                        var aspect: vec3f = vec3f(1.0,7.56,1.0);
                        var local: vec3f = (eye-b)*aspect;
                        var r: vec3f = ray*aspect;
                        var dotR: f32 = dot(r,r);
                        var t: f32 = -dot(local,r)/dotR;
                        var closest: vec3f = local+r*t;
                        var delta: f32 = a.w*a.w-dot(closest,closest);
                        if (delta>0.0) {
                            var hit: f32 = t-sqrt(delta/dotR);
                            if (hit>0.0 && hit<best.x) { best = vec4f(hit,f32(i),f32(ix),1.0); }
                        }
                        break;
                    }
                    var v: vec3f = b-a.xyz;
                    var w: vec3f = a.xyz-eye;
                    var va: vec3f = v-dot(v,ray)*ray;
                    var wa: vec3f = w-dot(w,ray)*ray;
                    var side: f32 = max(0.0000000001,dot(va,va));
                    var extension: f32 = -dot(wa,va)/side;
                    var s: f32 = sat(extension);
                    var gap: vec3f = wa+va*s;
                    var disc: f32 = a.w*a.w-dot(gap,gap);
                    if (disc>0.0) {
                        var chord: f32 = disc+side*sq(extension-s);
                        var u: f32 = sat(extension-dot(ray,v)*sqrt(chord/(side*max(0.0000000001,dot(v,v)))));
                        var dx: vec3f = wa+va*u;
                        var h: f32 = dot(ray,w+v*u)-sqrt(max(0.0,a.w*a.w-dot(dx,dx)));
                        if (h>0.0 && h<best.x) { best = vec4f(h,f32(i),f32(ix),u); }
                    }
                    if (kind<0.235) { break; }
                }
            }
        }
    }
    return best;
}

// A single direction in air defines both Snell's window and the
// underwater beam axis. The horizontal wave train repeats in world space.
fn airSun() -> vec3f { return normalize(vec3f(0.527,0.807,1.0)); }
fn sunlight() -> vec3f { return -refract(-airSun(),vec3f(0.0,1.0,0.0),0.75); }
fn slopeSun() -> vec2f { return sunlight().xz/sunlight().y; }
fn seaUV(p: vec2f) -> vec2f {
    return (fract(p/vec2f(6.0,9.0))*vec2f(384.0,576.0)+vec2f(1.0))/vec2f(386.0,578.0);
}

fn waveAt(p: vec2f) -> vec4f { return waveLinear(seaUV(p)); }

fn causticAt(p: vec2f, depth: f32) -> f32 {
    var uv: vec2f = (fract(p/vec2f(6.0,9.0))*vec2f(192.0,288.0)+vec2f(1.0))/vec2f(194.0,290.0);
    var flux: vec2f = fluxLinear(uv).xy;
    return mix(flux.x,flux.y,smoothstep(1.29,3.227,depth));
}

// Search across the visible displacement interval before refining the
// first crossing. A nearer crest can hide the underside of the next one.
fn seaHit(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y<0.035) { return 25.0; }
    var nearD: f32 = (3.456-0.322-eye.y)/ray.y;
    var farD: f32 = min(14.1,(3.456+0.322-eye.y)/ray.y);
    if (nearD>farD) { return 25.0; }
    var a: f32 = nearD;
    var b: f32 = nearD;
    var found: bool = false;
    for (var j: i32 = 1; j<=18; j++) {
        b = mix(nearD,farD,f32(j)/18.0);
        var p: vec3f = eye+ray*b;
        if (p.y>3.456+waveAt(p.xz).x) { found = true; break; }
        a = b;
    }
    if (!found) { return 25.0; }
    for (var j: i32 = 0; j<6; j++) {
        var mid: f32 = (a+b)*0.5;
        var p: vec3f = eye+ray*mid;
        if (p.y>3.456+waveAt(p.xz).x) { b = mid; } else { a = mid; }
    }
    return 0.5*(a+b);
}

fn seaColor(ray: vec3f) -> vec3f {
    var sun: f32 = sat(dot(ray,sunlight()));
    return vec3f(0.00053,0.117,0.209)*(0.30+0.98*sat(2.6*ray.y+0.39))+vec3f(0.0041,0.12,0.168)*uniforms.sunbeams*pow(sun,5.0);
}

fn seaRoof(p: vec3f, ray: vec3f) -> vec3f {
    var g: vec4f = waveAt(p.xz);
    // Capillary normals modulate the short glints. The longer slopes
    // determine refraction, total internal reflection and the contact point.
    var cap: vec4f = waveAt(p.xz*4.0+vec2f(0.131,-0.074));
    var micro: vec4f = waveAt(p.xz*11.0+vec2f(1.18,0.057));
    var grazing: f32 = smoothstep(0.14,0.57,ray.y);
    var slope: vec2f = g.yz+0.279*cap.yz+(0.047+0.12*grazing)*micro.yz;
    var down: vec3f = normalize(vec3f(slope.x,-1.0,slope.y));
    var reflection: vec3f = reflect(ray,down);
    var back: f32 = sat(-dot(down,ray));
    var c2: f32 = 1.0-1.7777778*(1.0-back*back);
    var outRay: vec3f = refract(ray,down,1.3333333);
    var skyView: f32 = smoothstep(-0.013,0.047,c2);
    var ca: f32 = sqrt(max(0.0,c2));
    var fresnel: f32 = 0.0204+0.9796*pow(1.0-ca,5.0);
    var shine: f32 = sat(dot(outRay,airSun()));
    var zenith: f32 = sat(outRay.y);
    var incoming: vec3f = mix(vec3f(0.57,0.657,0.716),vec3f(0.157,0.352,0.58),zenith);
    incoming += vec3f(1.03,0.94,0.81)*(0.58*pow(shine,34.0)+3.6*pow(shine,580.0));
    var band: f32 = 0.076+0.89*sat(-reflection.y);
    var d: f32 = min(18.0,p.y/max(0.057,-reflection.y));
    var receiver: vec3f = p+d*reflection;
    var field: f32 = causticAt(receiver.xz+3.456*slopeSun(),3.456);
    var channel: f32 = 1.0-smoothstep(0.61,2.27,abs(receiver.x-bend(receiver.z)));
    var returns: vec3f = mix(vec3f(0.018,0.073,0.096),vec3f(0.173,0.256,0.257),channel*band)*(0.41+0.49*field);
    returns = mix(returns,seaColor(reflection),smoothstep(4.0,16.0,d));
    var sheen: f32 = pow(sat(dot(ray,sunlight())),8.0);
    returns += vec3f(0.39,0.79,0.84)*(0.039+0.253*sheen)*sq(1.0-back);
    var sparkle: f32 = bell((8.6+3.7*grazing)*(dot(slope,ray.xz)+0.298));
    var glint: f32 = sat(dot(ray,normalize(vec3f(0.447,0.542,1.0))));
    returns += vec3f(0.94,0.92,0.83)*uniforms.sunbeams*(0.048+0.78*pow(glint,12.0))*sparkle*(0.41+1.49*cap.w);
    return mix(returns,incoming*(0.28+0.86*uniforms.sunbeams),skyView*(1.0-fresnel));
}
fn waterPath(rgb: vec3f, uv: vec2f, ray: vec3f, depth: f32) -> vec3f {
    var dist: f32 = depth*smoothstep(0.74,7.3,depth)*(1.46-0.93*uniforms.clarity);
    dist *= 1.0-0.81*smoothstep(0.124,0.317,ray.y);
    var trans: vec3f = exp(-dist*vec3f(0.229,0.152,0.143))*(1.0-smoothstep(10.1,14.1,depth));
    var sun: vec3f = sunlight();
    var light: vec4f = raysLinear(uv);
    var segment: vec4f = (vec4f(depth)-vec4f(0.0,1.875,4.3125,7.3125))/vec4f(1.875,2.4375,3.0,3.5625);
    var scatter: f32 = dot(light,clamp(segment,vec4f(0.0),vec4f(1.0)))*uniforms.sunbeams*(0.009+0.439*pow(sat(dot(ray,sun)),4.0));
    return rgb*trans+seaColor(ray)*(vec3f(1.0)-trans)+vec3f(0.5,0.79,0.85)*scatter;
}

fn shoal(eye: vec3f, ray: vec3f, depth: f32) -> vec4f {
    var fish: vec4f = vec4f(0.0,0.0,0.0,depth);
    for (var i: i32 = 0; i<12; i++) {
        var group: vec3f = textureLoad(schoolTex,vec2i(0,i*11),0).xyz-eye;
        var t: f32 = dot(group,ray);
        var ab: vec3f = group-ray*t;
        if (t<0.0 || t>fish.w+1.53 || dot(ab,ab)>2.21) { continue; }
        for (var j: i32 = 1; j<11; j++) {
            var pp: vec4f = textureLoad(schoolTex,vec2i(0,i*11+j),0);
            var rel: vec3f = pp.xyz-eye;
            var d: f32 = dot(rel,ray);
            var delta: vec3f = (ray*d-rel)/pp.w;
            if (d<0.61 || d>fish.w || dot(delta,delta)>2.51) { continue; }
            var ff: vec4f = textureLoad(schoolTex,vec2i(1,i*11+j),0);
            var right: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),ff.xyz));
            var up: vec3f = cross(ff.xyz,right);
            var q: vec3f = vec3f(dot(ff.xyz,delta),dot(up,delta),dot(right,delta));
            var v: vec3f = vec3f(dot(ff.xyz,ray),dot(up,ray),dot(right,ray));
            var axis: vec3f = vec3f(1.0,2.58,4.84);
            var line: vec3f = v*axis;
            var loc: vec3f = q-v*(dot(q*axis,line)/dot(line,line));
            var x: f32 = loc.x;
            var y: f32 = loc.y;
            var z: f32 = loc.z;
            var r: f32 = dot(loc*axis,loc*axis);
            var tail: f32 = abs(y)-(-x-0.64)*0.56;
            var fin: bool = x< -0.64 && x> -1.29-abs(y)*0.74 && tail<0.02 && abs(z)<0.22;
            if (r<1.0 || fin) {
                var h: f32 = sqrt(max(0.0,1.0-r));
                var body: vec3f = vec3f(0.012,0.132,0.329);
                if (ff.w>0.812) { body = vec3f(0.281,0.136,0.049); }
                var tint: vec3f = body*(0.13+0.65*h)+vec3f(0.126,0.183,0.191)*bell((y+0.16)*12.0)*h;
                if (sq(x-0.64)+sq(y-0.069)<0.006) { tint = vec3f(0.005); }
                fish = vec4f(tint,d);
            }
        }
    }
    return fish;
}

// Individual silver bubbles rise through each shoal's depth interval.
// Their centers wander in world space, fading where they reach the roof.
fn bubbles(eye: vec3f, ray: vec3f, depth: f32) -> vec3f {
    if (ray.y< -0.26 || ray.y>0.75) { return vec3f(0.0); }
    var t: f32 = phase();
    var add: vec3f = vec3f(0.0);
    var start: f32 = floor(eye.z/1.5)-1.0;
    for (var k: i32 = 0; k<8; k++) {
        var layer: f32 = start+f32(k);
        var key: f32 = wrapMod(layer,12.0);
        var z: f32 = 1.5*layer+0.761;
        var d: f32 = (z-eye.z)/ray.z;
        if (d<0.48 || d>depth || d>9.0) { continue; }
        var at: vec2f = eye.xy+ray.xy*d;
        var g: f32 = 1.26*sin(2.49*key)+0.36*cos(t+key);
        var x: f32 = at.x-g+0.067*sin(at.y*4.65+t+key)+0.043*sin(7.17*at.y+key-2.0*t);
        var y: f32 = at.y-0.087*sin(key+3.0*t);
        if (abs(x)>0.392 || y<0.339 || y>3.493) { continue; }
        var fade: f32 = smoothstep(0.51,1.61,d)*(1.0-smoothstep(6.1,8.2,d))*smoothstep(0.61,1.42,y)*(1.0-smoothstep(3.0,3.44,y));
        var u: vec2f = vec2f(x,y)*9.0;
        var id: vec2f = floor(u);
        var seed: f32 = hashCell(vec2f(id.x,key));
        u.y -= 22.0*fract(uniforms.time+seed);
        id = floor(u);
        id.y = wrapMod(id.y,22.0)+22.0*key;
        var rnd: f32 = hashCell(id);
        var local: vec2f = (fract(u)-vec2f(0.5)-0.534*vec2f(fract(83.0*rnd)-0.5,fract(121.0*rnd)-0.5))/9.0;
        var uSlope: f32 = 0.31155*cos(at.y*4.65+t+key)+0.30831*cos(7.17*at.y+key-2.0*t);
        local.x -= uSlope*local.y;
        var size: f32 = 0.0009+0.0053*sq(rnd);
        var blur: f32 = 0.00083*d+0.00032;
        var l: f32 = length(local);
        var halo: f32 = bell((l-size)/blur);
        var gleam: f32 = bell(length(local-vec2f(0.21,0.61)*size)/(0.61*size+blur));
        var shine: f32 = 0.193*halo+0.867*gleam+0.052*bell(l/(0.012+blur));
        add += vec3f(0.61,0.84,0.98)*shine*fade*sat(size*0.58/blur)*bell(x*9.47)*smoothstep(0.16,0.68,rnd);
    }
    return add;
}

fn papilla(u: vec2f, count: f32) -> vec3f {
    var p: vec2f = u*count+vec2f(0.13*sin(26.0*u.y),0.19*cos(17.0*u.x));
    p.x += 0.5*floor(p.y);
    var q: vec2f = floor(p);
    var f: vec2f = fract(p)-vec2f(0.5);
    var rnd: f32 = hashCell(q);
    var xy: vec2f = f-vec2f(0.32*rnd-0.16,0.32*fract(37.0*rnd)-0.16);
    return vec3f(xy,sqrt(max(0.0,0.195-dot(xy,xy))));
}
fn lightSurface(p: vec3f, n: vec3f, ray: vec3f, color: vec3f, ao: f32, rough: f32) -> vec3f {
    var sun: vec3f = sunlight();
    var ground: vec2f = p.xz-sun.xz/sun.y*p.y;
    var at: vec2f = (vec2f(clamp(ground.x+5.0,0.0,10.0),fract(ground.y/18.0)*18.0)*20.0+vec2f(1.0))/vec2f(202.0,362.0);
    var oc: vec4f = shadeLinear(at);
    var cover: f32 = oc.w*smoothstep(0.013,0.26,oc.y-p.y);
    var diff: f32 = sat(dot(n,sun)*0.74+0.29);
    var f: f32 = causticAt(p.xz+(3.456-p.y)*slopeSun(),3.456-p.y);
    var spec: f32 = pow(sat(dot(n,normalize(sun-ray))),mix(68.0,7.0,rough));
    var caustic: f32 = uniforms.caustics*(0.091+0.46*f+0.411*min(f*f,13.0));
    var light: vec3f = (0.12+0.88*ao)*(0.132+0.993*diff)*(0.372+caustic)*vec3f(1.02,1.0,0.92);
    var ambient: vec3f = vec3f(0.018,0.042,0.064)*(0.45+0.55*n.y)*ao;
    return color*(ambient+(1.0-0.588*cover)*light)+vec3f(spec*ao*0.17*(1.0-rough)*(1.0-cover));
}
fn reefColor(p: vec3f, ray: vec3f, t: f32) -> vec3f {
    var data: vec4f = bedAt(p.xz);
    var eps: f32 = 0.008+0.0016*t;
    var off: vec2f = vec2f(eps,0.0);
    var n: vec3f = normalize(vec3f(bedAt(p.xz-off.xy).x-bedAt(p.xz+off.xy).x,2.0*eps,bedAt(p.xz-off.yx).x-bedAt(p.xz+off.yx).x));
    var q: vec2f = vec2f(p.x+0.46*p.y,p.z+0.72*p.y);
    var pores: f32 = noise2Z(q*98.0,1764.0);
    var grit: f32 = noise2Z(q*219.0,3942.0);
    var bio: f32 = fbm3Z(q*10.0,180.0);
    var cover: f32 = smoothstep(0.07,0.94,data.g);
    var sand: vec3f = vec3f(0.484,0.583,0.492)*(0.63+0.42*grit);
    var rock: vec3f = mix(vec3f(0.077,0.063,0.086),vec3f(0.469,0.394,0.251),sat(0.26+bio-0.45))*(0.44+1.1*pores);
    var tissue: vec3f = mix(vec3f(0.388,0.148,0.135),vec3f(0.537,0.387,0.173),smoothstep(0.378,0.58,bio));
    rock = mix(rock,tissue*(0.42+1.25*data.w)*(0.67+0.66*grit),data.b);
    var color: vec3f = mix(sand,rock,cover);
    n = normalize(n+vec3f(pores-0.49,0.0,grit-0.5)*(0.12+0.64*cover));
    var occlusion: f32 = mix(0.82,0.38+0.56*data.w,cover);
    return lightSurface(p,n,ray,color,occlusion,0.94-0.26*pores);
}
fn bloomColor(p: vec3f, ray: vec3f, hit: vec4f) -> vec3f {
    var i: i32 = i32(hit.y);
    var j: i32 = i32(hit.z);
    var a: vec4f = textureLoad(stemTex,vec2i(j,i),0);
    var b: vec4f = textureLoad(stemTex,vec2i(j+1,i),0);
    var root: vec4f = textureLoad(rootTex,vec2i(0,i),0);
    var gene: vec4f = textureLoad(rootTex,vec2i(1,i),0);
    var dp: vec3f = (p-root.xyz)/root.w;
    var n: vec3f = normalize(p-mix(a.xyz,b.xyz,hit.w));
    var color: vec3f = vec3f(0.96,0.485,0.182);
    if (gene.y>0.22) { color = vec3f(0.406,0.179,0.773); }
    if (gene.y>0.48) { color = vec3f(0.925,0.268,0.279); }
    if (gene.y>0.67) { color = vec3f(0.821,0.602,0.389); }
    if (gene.y>0.874) { color = vec3f(0.228,0.369,0.25); }
    var h: f32 = sat(dp.y*1.37);
    var cap: f32 = pow(hit.w,4.0)*step(0.34,b.w);
    var outer: f32 = sat(length(dp.xz)*0.95+dp.y*0.68);
    if (gene.z<0.235 && j>0) {
        n = normalize((p-b.xyz)*vec3f(1.0,57.1536,1.0));
        h = sat(0.41+n.y*0.62);
        var bump: vec3f = papilla(dp.xz-0.022*ray.xz*(1.0-n.y),36.0);
        n = normalize(n+vec3f(bump.x,0.0,bump.y)*bump.z*10.7);
        cap = bump.z*h;
        color = mix(color,vec3f(0.369,0.245,0.179),0.79)*(0.24+1.26*bump.z);
    }
    var s: vec2f = vec2f(dp.x+dp.z*0.67,dp.y+dp.z*0.59);
    var polyp: f32 = noise2(s*88.0+vec2f(0.3*noise2(dp.zy*24.0)));
    var ridge: f32 = noise2(dp.zy*77.0);
    polyp = mix(polyp,ridge,0.41);
    var toe: f32 = noise2(s*31.0);
    n = normalize(n+vec3f(polyp-0.5,toe-0.5,0.0)*0.55);
    var ao: f32 = (0.19+0.81*h)*(0.32+0.68*outer);
    color = mix(color,vec3f(1.0,0.846,0.736),0.51*cap+0.043*h);
    color *= (0.316+1.09*polyp)*(0.36+0.91*h);
    return lightSurface(p,n,ray,color,ao,0.63+0.22*toe);
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = sight(uv);
    var rock: f32 = terrain(eye,ray);
    var top: f32 = seaHit(eye,ray);
    var hit: vec4f = garden(eye,ray,uv,min(rock,top));
    var p: vec3f = eye+ray*hit.x;
    var color: vec3f = seaColor(ray);
    if (hit.y>=0.0) {
        color = bloomColor(p,ray,hit);
    } else if (top<rock) {
        color = seaRoof(p,ray);
    } else if (rock<17.0) {
        color = reefColor(p,ray,hit.x);
    }
    var fish: vec4f = shoal(eye,ray,hit.x);
    if (fish.w<hit.x) {
        var fade: f32 = smoothstep(0.65,1.49,fish.w)*(1.0-smoothstep(9.0,12.5,fish.w));
        color = mix(color,fish.rgb,fade);
        hit.x = mix(hit.x,fish.w,fade);
    }
    return vec4f(waterPath(color,uv,ray,hit.x)+bubbles(eye,ray,hit.x),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
