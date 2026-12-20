// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunrise: f32,
    eruption: f32,
    wind: f32,
    steam: f32,
    frost: f32,
    clarity: f32,
    ripples: f32,
    flurries: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var basinTex: texture_2d<f32>;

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
    for (var i: i32 = 0; i < 4; i++) {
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

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(a: f32) -> f32 { return exp(-a*a); }
fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(3.16*(uniforms.travel-0.5)+0.34*sin(2.0*t),1.301+0.899*uniforms.altitude,2.341*(uniforms.approach-0.5)+0.291);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.67,1.56,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.36);
    p = turn(p,0.023*sin(t)-0.008*sin(t*3.0));
    var yz: vec2f = turn(vec2f(p.y,0.974-0.19*tall),0.117+0.114*uniforms.altitude+0.021*cos(2.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.193*(uniforms.travel-0.5)+0.044*sin(t)-0.261*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn field(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(479.5+p.x/((p.y+7.0)*0.002931),log((p.y+7.0)/3.03)/0.0042-0.5);
    q = clamp(q,vec2f(0.0),vec2f(958.99,798.99));
    var b: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var lo: vec4f = mix(textureLoad(basinTex,b,0),textureLoad(basinTex,b+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(basinTex,b+vec2i(0,1),0),textureLoad(basinTex,b+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}
fn trace(eye: vec3f, ray: vec3f, start: f32, maxD: f32, liquid: bool) -> f32 {
    var d: f32 = start;
    if (liquid && ray.y < -0.079) { d = max(start,min(5.41,(eye.y-0.551)/(-ray.y))); }
    var last: f32 = start;
    for (var i: i32 = 0; i < 87; i++) {
        var p: vec3f = eye+ray*d;
        if (d > maxD || p.y > 12.0 || p.z > 79.0) { break; }
        var a: vec4f = field(p.xz);
        var y: f32 = a.x;
        if (liquid) { y = max(a.x,a.y); }
        var diff: f32 = p.y-y;
        if (diff < 0.0) {
            for (var j: i32 = 0; j < 6; j++) {
                var m: f32 = (d+last)*0.5;
                var v: vec3f = eye+ray*m;
                var r: vec4f = field(v.xz);
                var ht: f32 = r.x;
                if (liquid) { ht = max(ht,r.y); }
                if (v.y > ht) { last = m; } else { d = m; }
            }
            return d;
        }
        last = d;
        var factor: f32 = 0.711;
        if (p.x+0.201*p.z > 15.0) { factor = 0.19; }
        d += max(0.007+0.0126*d,diff*factor);
    }
    return 160.0;
}

fn sunDir() -> vec3f { return normalize(vec3f(-0.539,0.018+0.111*uniforms.sunrise,1.0)); }
fn sky(d: vec3f, t: f32) -> vec3f {
    var sun: vec3f = sunDir();
    var p: vec2f = d.xy/max(0.15,d.z);
    var q: vec2f = p-sun.xy/sun.z;
    var r: f32 = length(q);
    var h: f32 = max(0.0,d.y);
    var zenith: vec3f = vec3f(0.021,0.019,0.061);
    var pink: vec3f = vec3f(2.211,0.167,0.097);
    var c: vec3f = mix(zenith,pink,exp(-h*11.13));
    c += vec3f(2.011,0.527,0.113)*bell((h-0.079)*21.6)*bell(q.x*1.7);
    var st: vec2f = vec2f(p.x*2.413+0.071*sin(t),p.y*10.126+0.119*cos(t));
    var f: f32 = fbm(st);
    var a: f32 = fbm(st*2.73+vec2f(0.941*f));
    var plumes: f32 = smoothstep(0.34,0.731,f*0.67+a*0.57);
    var storm: vec3f = vec3f(0.039,0.027,0.059)+vec3f(1.03,0.111,0.097)*bell(5.671*h)*a;
    storm += vec3f(0.261,0.046,0.073)*sq(a)*bell(1.831*q.x);
    c = mix(c,storm,plumes*0.87);
    c = mix(c,vec3f(0.041,0.046,0.107)*(0.371+a),0.831*smoothstep(0.091,0.316,h+0.069*f));
    c += vec3f(1.817,0.41,0.061)*exp(-10.731*r);
    c += vec3f(5.73,2.911,1.071)*bell(27.0*r);
    c += vec3f(91.0,74.0,31.0)*(1.0-smoothstep(0.012,0.016,r));
    var cirrus: f32 = fbm(vec2f(p.x*4.731+0.231*sin(t),p.y*33.13+0.86*f));
    c *= 1.0-0.41*smoothstep(0.37,0.67,cirrus)*bell((q.y-0.031)*13.71);
    c += vec3f(0.311,0.079,0.051)*bell(18.1*(cirrus-0.43))*bell((q.y-0.063)*9.37);
    var mountain: f32 = fbm(vec2f((p.x+0.081)*14.11,0.621));
    var edge: f32 = 0.007+0.071*mountain+0.027*bell(21.0*(p.x+0.711));
    if (p.y < edge) {
        var windward: f32 = fbm(vec2f(p.x*22.4,0.341))-0.411;
        var coord: vec2f = vec2f(161.31*p.x+186.3*p.y*windward*2.7,131.71*p.y);
        coord.x += 1.81*noise2(p*63.9);
        var crag: f32 = fbm(coord);
        var snowLine: f32 = smoothstep(0.183,0.536,crag-0.931*(edge-p.y));
        var snow: vec3f = mix(vec3f(0.046,0.024,0.061),vec3f(0.236,0.176,0.347),snowLine);
        c = snow+vec3f(0.161,0.041,0.031)*exp(-r*2.941);
    }
    return c;
}

fn surge(t: f32) -> f32 {
    return 0.64+(0.317+0.149*sin(2.0*t+0.11))*uniforms.eruption+0.117*sin(t*7.0)+0.046*cos(t*13.0);
}

fn stones(p: vec3f, ray: vec3f, prop: vec4f, t: f32, depth: f32) -> vec3f {
    var q: vec2f = p.xz+vec2f(0.396,-0.721)*p.y;
    var e: f32 = 0.00291*(p.z+7.0);
    var off: vec2f = vec2f(e,0.0);
    var slopes: vec2f = vec2f(field(p.xz-off).x-field(p.xz+off).x,field(p.xz-off.yx).x-field(p.xz+off.yx).x);
    var grit: f32 = noise2(q*279.7);
    var flecks: f32 = noise2(q*68.71);
    var folds: f32 = fbm(q*9.34);
    var mineral: f32 = fbm(q*2.631);
    var lump: vec2f = vec2f(grit+flecks-1.0,folds+0.571*grit-0.81);
    var n: vec3f = normalize(vec3f(slopes.x+e*lump.x,2.0*e,slopes.y+e*lump.y));
    var sun: vec3f = sunDir();
    var r: vec3f = reflect(ray,n);
    var gold: f32 = sat(0.69*mineral+0.431*folds+0.27*flecks);
    var salt: f32 = smoothstep(0.397,0.573,0.671*folds+0.319*mineral+0.261*bell(3.0*prop.z)+0.086);
    var lava: f32 = smoothstep(0.13,0.711,prop.w);
    if (prop.w > 1.041) {
        lava = 1.0-smoothstep(0.64,0.877,n.y+0.37*(mineral-0.5));
    }
    salt *= min(1.0,1.27*uniforms.frost)*(1.0-lava);
    var bed: vec3f = mix(vec3f(0.161,0.054,0.021),vec3f(1.711,0.517,0.071),sq(gold));
    bed = mix(bed,vec3f(1.861,1.941,2.091),salt);
    bed = mix(bed,vec3f(0.093,0.079,0.131),lava);
    var rim: f32 = bell(prop.z*4.21);
    if (prop.w > 1.041) {
        var face: vec2f = vec2f(p.z+0.13*p.x,p.y+0.13*p.z);
        var s: f32 = fbm(face*vec2f(1.77,2.39));
        var veins: f32 = noise2(face*vec2f(3.17,19.71));
        var frostLine: f32 = smoothstep(0.601,0.769,0.731*s+0.23*veins+0.351*n.y);
        var talus: f32 = 1.0-smoothstep(0.917,3.917,p.y+0.641*s);
        bed = mix(vec3f(0.071,0.054,0.104)*(0.316+0.87*s),vec3f(1.717,1.861,2.31),sat(frostLine+talus*0.791)*uniforms.frost);
        n = normalize(n+vec3f(0.531*s-0.217,0.341*veins-0.163,0.0));
    }
    if (prop.w < -0.061) {
        var h: f32 = noise2(p.xz*61.51+vec2f(0.613*mineral));
        var wet: f32 = 1.0-smoothstep(0.091,0.81,prop.z);
        bed = mix(bed,vec3f(1.91,1.69,1.431)*(0.431+1.411*h),wet*0.831);
    }
    if (prop.w < 1.04) {
        bed = mix(bed,vec3f(1.991,1.811,1.493),rim*0.931);
    }
    if (prop.w < 0.96 && prop.z > -0.143 && prop.z < 0.401) {
        var cell: vec2f = turn(q*63.71,0.671);
        var bump: vec2f = fract(cell+vec2f(1.316*flecks,0.891*folds))-vec2f(0.5);
        var bead: f32 = bell(2.91*length(bump));
        n = normalize(n+1.93*rim*bead*vec3f(bump.x,0.381,bump.y));
        bed += vec3f(0.351,0.391,0.427)*bead*rim;
    }
    if (prop.w >= 0.09 && prop.w <= 1.0) {
        var cap: f32 = smoothstep(0.731,0.971,0.59*n.y+0.461*folds+0.216*grit-0.079*prop.w);
        bed = mix(bed,vec3f(1.417,1.717,2.06),cap*uniforms.frost);
    }
    var shadow: f32 = 1.0;
    var m: f32 = 0.047;
    for (var i: i32 = 0; i < 8; i++) {
        var v: vec3f = p+sun*m;
        shadow = min(shadow,smoothstep(-0.061,0.094,(v.y-field(v.xz).x+0.026)/m));
        m *= 1.961;
    }
    if (prop.w < 1.041 && prop.z > -0.101) {
        var band: f32 = smoothstep(0.58,0.83,mineral*1.11+0.129*folds);
        bed = mix(bed,vec3f(1.781,0.567,0.017),band*(1.0-lava)*(1.0-rim));
    }
    var direct: f32 = sat(dot(n,sun))*shadow;
    var wipe: f32 = (1.0-salt)*(1.0-smoothstep(0.017,0.103,p.y));
    var amb: vec3f = vec3f(0.247,0.176,0.269)*(0.33+0.79*n.y);
    var albedo: vec3f = bed*(0.53+0.291*folds+0.517*grit+0.191*flecks);
    var col: vec3f = (amb+vec3f(2.736,0.741,0.241)*direct)*albedo;
    var spec: f32 = pow(sat(dot(r,sun)),61.0)*shadow;
    col += vec3f(6.11,2.391,0.679)*spec*(0.171+0.891*wipe+0.277*grit);
    var fres: f32 = pow(1.0-sat(dot(-ray,n)),3.41);
    col += vec3f(0.311,0.259,0.441)*fres*(0.21+0.941*lava+wipe);
    var rimLight: f32 = sat(n.y+0.21)*sat(0.39-n.x)*lava;
    col += vec3f(0.061,0.091,0.161)*rimLight;
    var ice: f32 = smoothstep(0.811,1.11,0.531*grit+0.391*flecks+0.325*folds);
    col += vec3f(0.441,0.441,0.621)*ice*salt*sat(n.y)*sq(sq(0.71+0.31*grit));
    if (prop.w > 1.041) { col = min(col,vec3f(0.681,0.419,0.531)); }
    return col;
}
fn thermal(p: vec3f, ray: vec3f, prop: vec4f, t: f32, d: f32) -> vec3f {
    var st: vec2f = p.xz*vec2f(3.491,5.93);
    var shift: vec2f = vec2f(0.91*cos(t),0.713*sin(t));
    var k: f32 = noise2(st+shift);
    var b: f32 = noise2(st*1.71-shift);
    var f: f32 = noise2(st*4.93+shift*1.791);
    var a: f32 = noise2(st+vec2f(3.71*k)+shift*1.361);
    var intensity: f32 = 0.057+0.087*uniforms.ripples;
    var n: vec3f = normalize(vec3f((k+0.71*f-0.837)*intensity,1.0,(a+0.39*b-0.717)*intensity));
    var r: vec3f = reflect(ray,n);
    var bent: vec3f = refract(ray,n,0.75);
    var z: f32 = min(4.61,trace(p,bent,0.01,4.631,false));
    var floorP: vec3f = p+bent*z;
    var raw: vec4f = field(floorP.xz);
    var q: vec2f = floorP.xz;
    var rock: f32 = noise2(q*13.715);
    var cracks: f32 = noise2(q*53.107);
    var slope: f32 = (raw.x-field(q+vec2f(0.041,-0.04)).x)*9.01;
    var sub: vec3f = mix(vec3f(0.741,0.313,0.063),vec3f(0.191,0.176,0.086),rock);
    sub *= (0.41+0.891*cracks)*clamp(0.81-slope,0.143,1.31);
    sub *= 0.371+0.711*rock+0.34*noise2(q*131.73);
    var web: f32 = fbm(floorP.xz*6.93+shift*0.53);
    var net: f32 = bell((web+0.183*b-0.584)*34.71);
    sub *= vec3f(1.411,1.841,1.171)*(0.331+web+1.936*net);
    var pool: vec3f = vec3f(0.002,0.581,0.917)*(0.361+uniforms.clarity);
    var color: vec3f = mix(pool,sub,exp(-z*vec3f(1.921,1.097,0.881)));
    color *= exp(-z*0.57);
    color += vec3f(0.001,0.061,0.119);
    var fres: f32 = 0.087+0.811*pow(1.0-sat(-dot(ray,n)),3.37);

    var bounced: vec3f = mix(vec3f(0.184,0.211,0.396),vec3f(3.781,0.811,0.217),bell(3.71*(r.x+0.391)));
    bounced += vec3f(3.217,0.931,0.431)*bell(7.0*length(r.xy-sunDir().xy));
    var shore: f32 = sat((prop.z+1.471)*0.671);
    var wall: f32 = smoothstep(0.127,0.487,r.x);
    bounced *= (1.0-0.67*wall)*(1.0-0.76*shore);
    var vent: vec3f = vec3f(9.071,0.441,16.411);
    var jet: vec2f = p.xy+(vent.z-p.z)*r.xy/max(0.141,r.z)-vent.xy;
    var shine: f32 = bell(jet.x*1.571)*(1.0-smoothstep(0.1,1.0,jet.y/((1.16+3.31*uniforms.eruption)*surge(t))));
    bounced += vec3f(1.841,1.161,0.979)*shine;
    var sun: f32 = pow(sat(dot(r,sunDir())),141.0);
    var flash: f32 = bell((r.x+0.56)*6.71)*bell(5.7*(r.y-0.15));
    bounced += vec3f(1.361,0.371,0.113)*flash;
    var haze: f32 = exp(-1.171*abs(p.x-9.3))*bell((p.z-12.1)*0.21);
    return mix(color,bounced,fres)+vec3f(8.31,1.317,0.281)*sun+vec3f(0.517,0.391,0.391)*haze;
}
fn fountain(eye: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var c: vec3f = hit.rgb;
    var dist: f32 = (16.411-eye.z)/ray.z;
    if (dist > hit.a+1.431) { return c; }
    var p: vec2f = eye.xy+dist*ray.xy-vec2f(9.071,0.431);
    var h: f32 = (1.16+3.31*uniforms.eruption)*surge(t);
    if (p.y < -0.11 || p.y > h+1.91 || abs(p.x) > 2.531) { return c; }
    for (var i: i32 = 0; i < 5; i++) {
        var f: f32 = f32(i);
        var seed: f32 = hashCell(vec2f(f,11.0));
        var z: f32 = dist+(0.617-0.271*f)/ray.z;
        if (z > hit.a) { continue; }
        var q: vec2f = eye.xy+z*ray.xy-vec2f(9.071,0.431);
        var u: f32 = q.y/max(h,0.27);
        var jet: f32 = 1.0-0.037*sq(f-2.0)-0.157*seed;
        var center: f32 = 0.157*(f-2.0)*(1.47-u)+0.193*uniforms.wind*u*u;
        center += 0.103*sin(q.y*3.177-4.0*t+f);
        var width: f32 = 0.16+0.264*exp(-q.y*1.117);
        var uv: vec2f = vec2f((q.x-center)*5.641+f*47.11,q.y);
        var a: f32 = fbm(uv*2.711+vec2f(0.47*cos(t*5.0+f),1.317*sin(t*3.0)));
        var b: f32 = noise2(q*69.741+vec2f(7.89*f+3.01*sin(t),3.611*cos(4.0*t)));
        var edge: f32 = u-jet;
        var spray: f32 = 1.0-smoothstep(-0.96,0.34,(abs(q.x-center)-width)/width+edge*0.337+(a-0.5)*1.93);
        spray *= 1.0-smoothstep(-0.117,0.147,edge+0.269*(a-0.5));
        var sparkle: f32 = smoothstep(0.711,0.941,b)*bell((q.x-center)*1.891)*bell(edge*2.831);
        var lit: vec3f = mix(vec3f(0.546,0.441,0.711),vec3f(3.271,1.613,1.071),sat(0.59+1.231*(center-q.x)));
        c = mix(c,lit*(0.31+0.961*a+0.69*b),sat(spray*0.911));
        c += vec3f(4.311,2.631,1.611)*sparkle*(1.0-smoothstep(h+1.23,h+1.81,p.y));
    }
    return c;
}
// Integrate successive curtains of steam behind and around the vent.
fn vents(eye: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var c: vec3f = hit.rgb;
    if (ray.y < -0.381 || hit.a < 5.731) { return c; }
    for (var i: i32 = 8; i >= 0; i--) {
        var f: f32 = f32(i);
        var dist: f32 = (7.711+3.071*f-eye.z)/ray.z;
        if (dist > hit.a) { continue; }
        var p: vec3f = eye+ray*dist;
        var y: f32 = p.y-0.151*f-0.071;
        if (y < -0.13) { continue; }
        var x: f32 = p.x-y*uniforms.wind*(1.31+0.37*sin(f));
        var key: f32 = 0.719*cos(3.11*f);
        var cloud: f32 = bell((x-9.34-key)/(1.631+0.36*y))*bell((f-3.0)*0.861)*exp(-0.273*y);
        cloud += bell((x+3.61-key)/(1.137+0.331*y))*bell((f-5.76)*0.911)*exp(-0.179*y);
        cloud += 0.871*bell((x-2.731-key*2.1)/(1.331+0.231*y))*bell((f-4.137)*1.21)*exp(-0.541*y);
        cloud += 0.106*exp(-2.731*y);
        if (cloud < 0.001) { continue; }
        var q: vec2f = vec2f(x*0.63+31.71*f,y*0.51);
        var shift: vec2f = vec2f(0.41*sin(t+f),0.317*cos(t+f));
        var swirl: f32 = noise2(q+shift*0.631);
        q.x += 0.739*(swirl-0.561);
        var g: f32 = fbm(q+shift);
        var h: f32 = fbm(q*2.311+vec2f(1.13*g)-shift*2.06);
        var a: f32 = smoothstep(0.434,0.951,g+0.63*h);
        var strength: f32 = smoothstep(0.0,0.391,y)*smoothstep(0.0,0.81,hit.a-dist);
        var alpha: f32 = sat(1.611*uniforms.steam*cloud*a)*strength*smoothstep(0.001,0.029,cloud);
        var fog: vec3f = mix(vec3f(0.441,0.339,0.491),vec3f(2.916,0.874,0.451),sat(0.871-x*0.061-0.391*g));
        c = mix(c,fog*(0.437+0.831*h),alpha);
    }
    return c;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var t: f32 = tau();
    var d: f32 = trace(eye,ray,0.41,93.0,true);
    var c: vec3f = vec3f(0.0);
    if (d < 97.0) {
        var p: vec3f = eye+d*ray;
        var a: vec4f = field(p.xz);
        if (a.y > a.x) { c = thermal(p,ray,a,t,d); }
        else { c = stones(p,ray,a,t,d); }
        var fog: vec3f = vec3f(0.271,0.167,0.236)+vec3f(0.721,0.139,0.063)*bell((ray.x+0.51)*2.71);
        c = mix(c,fog,smoothstep(3.0,69.0,d)*0.671);
    } else { c = sky(ray,t); }
    c = fountain(eye,ray,vec4f(c,d),t);
    c = vents(eye,ray,vec4f(c,d),t);
    c += vec3f(0.916,0.111,0.019)*bell(length(ray-sunDir())*11.31);
    var q: vec2f = ray.xy-sunDir().xy;
    var beams: f32 = bell((q.x-q.y*0.481)*197.61)+bell((q.x+q.y*0.343)*217.19);
    beams += 0.71*bell(q.x*179.71);
    c += vec3f(0.941,0.179,0.047)*beams*exp(-33.1*length(q));
    return vec4f(c,d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
