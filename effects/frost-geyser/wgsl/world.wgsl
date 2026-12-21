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
@group(0) @binding(2) var peaksTex: texture_2d<f32>;
@group(0) @binding(3) var cornersTex: texture_2d<f32>;
@group(0) @binding(4) var blockTex: texture_2d<f32>;
@group(0) @binding(5) var mistTex: texture_2d<f32>;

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
    return vec3f(3.16*(uniforms.travel-0.5)+0.34*sin(2.0*t),1.285+0.721*uniforms.altitude,1.49*(uniforms.approach-0.5)+0.066);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = tau();
    var tall: f32 = 1.0-smoothstep(0.67,1.56,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.36);
    p = turn(p,0.023*sin(t)-0.008*sin(t*3.0));
    var yz: vec2f = turn(vec2f(p.y,0.974-0.19*tall),0.097+0.113*uniforms.altitude+0.021*cos(2.0*t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.193*(uniforms.travel-0.5)+0.044*sin(t)-0.261*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}



fn terrainUV(p: vec2f) -> vec2f {
    var x: f32 = p.x-(5.0/6.0)*(min(p.x+9.152,0.0)+max(p.x-10.816,0.0));
    var z: f32 = p.y-(4.6/5.6)*max(p.y-13.312,0.0);
    return clamp(vec2f(x,z)/0.026+vec2f(608.0,64.0),vec2f(0.0),vec2f(1278.999,1022.999));
}
fn field(p: vec2f) -> vec4f {
    var q: vec2f = terrainUV(p);
    var b: vec2i = vec2i(floor(q));
    var f: vec2f = fract(q);
    var lo: vec4f = mix(textureLoad(basinTex,b,0),textureLoad(basinTex,b+vec2i(1,0),0),f.x);
    var hi: vec4f = mix(textureLoad(basinTex,b+vec2i(0,1),0),textureLoad(basinTex,b+vec2i(1),0),f.x);
    return mix(lo,hi,f.y);
}

fn surfaceHeight(p: vec2f) -> f32 {
    var t: vec2f = terrainUV(p);
    var h: vec4f = textureLoad(cornersTex,vec2i(t),0);
    var f: vec2f = fract(t);
    return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

// Use the upper envelope for air and the bare mineral floor for refracted rays.
fn trace(eye: vec3f, rd: vec3f, start: f32, maxD: f32, liquid: bool) -> f32 {
    var d: f32 = start;
    var dx: f32 = 1.0/max(abs(rd.x),0.000001);
    var dz: f32 = 1.0/max(rd.z,0.000001);
    var nearEdge: f32 = step(0.0,rd.x);
    var invXZ: f32 = 1.0/max(0.1,max(abs(rd.x),rd.z));
    var slope: f32 = min(0.0,rd.y)*invXZ;
    for (var i: i32 = 0; i < 384; i++) {
        var p: vec3f = eye+rd*d;
        if (d > maxD || p.y > 11.0 || p.z > 78.0 || p.x < -48.8 || p.x > 50.45) { break; }
        var texel: vec2f = terrainUV(p.xz);
        var cell: vec2i = vec2i(texel*0.125);
        var high: f32 = 0.0;
        if (liquid) {
            var cap: vec4f = textureLoad(peaksTex,cell,0);
            var advance: f32 = 0.0;
            if (p.y+0.832*slope > cap.w) { advance = 0.832; }
            else if (p.y+0.416*slope > cap.z) { advance = 0.416; }
            else if (p.y+0.208*slope > cap.y) { advance = 0.208; }
            if (advance > 0.0) {
                d += advance*invXZ;
                continue;
            }
            high = cap.x;
        } else { high = textureLoad(blockTex,cell,0).y; }
        var mulX: f32 = 1.0+5.0*(step(p.x,-9.152)+step(10.816,p.x));
        var mulZ: f32 = 1.0+4.6*step(13.312,p.z);
        var edgeF: vec2f = fract(texel*0.125);
        var skip: f32 = 0.208*min(abs(nearEdge-edgeF.x)*dx*mulX,(1.0-edgeF.y)*dz*mulZ);
        if (p.y+skip*min(0.0,rd.y) > high) {
            d += skip+0.000008;
            continue;
        }
        var a: vec2f = fract(texel);
        var span: f32 = 0.026*min(abs(nearEdge-a.x)*dx*mulX,(1.0-a.y)*dz*mulZ);
        var v: vec2f = vec2f(rd.x/mulX,rd.z/mulZ)/0.026;
        var h: vec4f = textureLoad(cornersTex,vec2i(texel),0);
        if (!liquid) {
            var vtx: vec2i = vec2i(texel);
            h = vec4f(textureLoad(basinTex,vtx,0).x,textureLoad(basinTex,vtx+vec2i(1,0),0).x,
                     textureLoad(basinTex,vtx+vec2i(0,1),0).x,textureLoad(basinTex,vtx+vec2i(1),0).x);
        }
        var twist: f32 = h.w-h.z-h.y+h.x;
        var delta: vec2f = vec2f(h.y-h.x,h.z-h.x);
        var c: f32 = p.y-h.x-dot(a,delta)-twist*a.x*a.y;
        if (c <= 0.0) { return d; }
        var b: f32 = rd.y-dot(v,delta)-twist*(v.x*a.y+v.y*a.x);
        var discr: f32 = b*b+4.0*twist*v.x*v.y*c;
        if (discr >= 0.0) {
            var denom: f32 = sqrt(discr)-b;
            if (denom*span >= 2.0*c) { return d+2.0*c/max(0.0000001,denom); }
        }
        d += span+0.000008;
    }
    return 160.0;
}



fn sunDir() -> vec3f { return normalize(vec3f(-0.566,0.019+0.071*uniforms.sunrise,1.0)); }

fn sky(d: vec3f, t: f32) -> vec3f {
    var sun: vec3f = sunDir();
    var p: vec2f = d.xy/max(0.15,d.z);
    var q: vec2f = p-sun.xy/sun.z;
    var radius: f32 = length(q);
    var h: f32 = max(0.0,d.y);
    var skyHigh: vec3f = vec3f(0.029,0.043,0.113);
    var skyLow: vec3f = vec3f(0.99,0.247,0.349)+vec3f(1.44,0.34,0.063)*bell(2.21*q.x);
    var col: vec3f = mix(skyHigh,skyLow,exp(-12.4*h));
    var scatter: f32 = exp(-4.1*radius);
    var flow: vec2f = vec2f(cos(t),sin(t));
    var night: f32 = sat(0.67*smoothstep(-0.62,0.1,p.x)+0.84*smoothstep(0.133,0.29,h));
    for (var i: i32 = 0; i < 3; i++) {
        var k: f32 = f32(i);
        var stretch: f32 = 3.9-0.79*k;
        var s: vec2f = vec2f(p.x*stretch,0.89/(h+0.091)+0.26*sq(p.x+0.17));
        s += vec2f(13.7*k,8.6*k)+flow*(0.21+0.06*k);
        var curl: f32 = noise2(s*vec2f(0.93,0.71)+0.19*flow);
        s.y += 0.69*curl;
        var ash: f32 = fbm(s*vec2f(2.53,4.17)+vec2f(0.69*curl));
        var shape: f32 = 0.31*curl+0.77*ash+0.12*noise2(s*vec2f(3.4,17.71));
        var cover: f32 = smoothstep(0.473+0.031*k,0.661,shape);
        var limb: f32 = (1.0-smoothstep(0.51,0.79,shape))*smoothstep(0.29,0.44,shape);
        var light: f32 = (0.033+0.91*scatter)*(1.06-0.61*night);
        var shade: vec3f = mix(vec3f(0.129,0.063,0.117),vec3f(0.044,0.071,0.154),night);
        shade += vec3f(1.91,0.243,0.132)*light*(0.71+0.55*ash);
        shade += vec3f(5.31,0.94,0.14)*light*limb*exp(-6.19*abs(h-0.083));
        col = mix(col,shade,cover*0.77);
    }
    col += vec3f(1.16,0.265,0.114)*exp(-17.9*radius);
    col += vec3f(1.98,0.914,0.293)*bell(45.0*radius);
    col += vec3f(91.0,74.0,31.0)*(1.0-smoothstep(0.0081,0.0108,radius));
    if (p.y > 0.12) { return col; }
    // Overlapping ridgelines have their own snow apron and sun exposure.
    for (var i: i32 = 0; i < 3; i++) {
        var k: f32 = f32(i);
        var x: f32 = p.x*(16.4-1.51*k)+0.003*camera().x*k;
        var peak: f32 = fbm(vec2f(x,0.621+5.41*k));
        var edge: f32 = 0.004+0.051*peak+0.027*bell(21.0*(p.x+0.711))-0.016*k;
        edge -= 0.021*bell(22.0*q.x);
        if (p.y > edge) { continue; }
        var windward: f32 = fbm(vec2f(x*1.74,0.341+3.27*k))-0.41;
        var coord: vec2f = vec2f(174.31*p.x+186.3*p.y*windward*2.7,77.71*p.y);
        coord.x += 1.81*noise2(p*63.9+vec2f(4.0*k));
        var crag: f32 = fbm(coord+vec2f(0.0,k));
        var snowLine: f32 = smoothstep(0.247,0.57,crag-1.51*(edge-p.y)+0.41*windward);
        var snow: vec3f = mix(vec3f(0.036,0.025,0.072),vec3f(0.349,0.282,0.592),snowLine);
        snow += vec3f(0.92,0.263,0.147)*bell(179.0*(p.y-edge))*sat(0.26-1.4*windward);
        col = snow+vec3f(0.72,0.21,0.127)*scatter*(1.0-0.33*k);
    }
    return col;
}

fn surge(t: f32) -> f32 {
    return 0.64+(0.317+0.149*sin(2.0*t+0.11))*uniforms.eruption+0.117*sin(t*7.0)+0.046*cos(t*13.0);
}



fn stones(p: vec3f, ray: vec3f, prop: vec4f, t: f32, depth: f32) -> vec3f {
    var q: vec2f = p.xz+vec2f(0.396,-0.721)*p.y;
    var e: f32 = 0.018+0.003*depth;
    var off: vec2f = vec2f(e,0.0);
    var slopes: vec2f = vec2f(surfaceHeight(p.xz-off)-surfaceHeight(p.xz+off),surfaceHeight(p.xz-off.yx)-surfaceHeight(p.xz+off.yx));
    var grit: f32 = noise2(q*279.7);
    var flecks: f32 = noise2(q*68.71);
    var folds: f32 = fbm(q*9.34);
    var mineral: f32 = fbm(q*2.631);
    var lump: vec2f = vec2f(grit+flecks-1.0,folds+0.571*grit-0.81);
    var macroN: vec3f = normalize(vec3f(slopes.x,2.0*e,slopes.y));
    var n: vec3f = normalize(macroN+vec3f(0.36*lump.x,0.47*(flecks-0.46),0.47*lump.y));
    var sun: vec3f = sunDir();
    var gold: f32 = sat(0.69*mineral+0.431*folds+0.27*flecks);
    var salt: f32 = smoothstep(0.397,0.573,0.671*folds+0.319*mineral+0.261*bell(3.0*prop.z)+0.086);
    var lava: f32 = smoothstep(0.13, 0.711, prop.w);
    if (prop.w > 1.041) {
        lava = 1.0 - smoothstep(0.62, 0.84, n.y + 0.22 * (mineral - 0.5));
    }
    salt *= min(1.0, 1.32 * uniforms.frost) * (1.0 - lava);

    var bed: vec3f = mix(vec3f(0.28, 0.14, 0.065), vec3f(1.42, 0.72, 0.24), sq(gold) * 0.78);
    bed = mix(bed, vec3f(1.52, 1.62, 1.82), salt);
    bed = mix(bed, vec3f(0.055, 0.052, 0.082), lava);
    var rim: f32 = bell(prop.z * 4.21);

    if (prop.w > 1.041) {

        var face: vec2f = vec2f(p.z * 0.85 + 0.14 * p.x, p.y * 0.92 + 0.08 * p.z);
        var s: f32 = fbm(face * vec2f(1.45, 2.15));
        var horizJoint: f32 = 1.0 - smoothstep(0.03, 0.14, abs(fract(p.y * 0.85 + 0.35 * prop.w) - 0.5));
        var colSeam: f32 = sat(prop.z);
        var snowCap: f32 = smoothstep(0.66, 0.86, n.y + 0.18 * (s - 0.5)) * uniforms.frost;
        var snowTalus: f32 = (1.0 - smoothstep(0.85, 2.95, p.y + 0.75 * s)) * smoothstep(0.32, 0.74, n.y + 0.25 * s) * uniforms.frost;
        var basaltDark: vec3f = vec3f(0.032, 0.036, 0.056) * (0.48 + 0.72 * s) * (1.0 - 0.62 * colSeam) * (1.0 - 0.32 * horizJoint);
        var cliffSnow: vec3f = vec3f(1.38, 1.54, 1.88);
        bed = mix(basaltDark, cliffSnow, clamp(snowCap + snowTalus * 0.88, 0.0, 1.0));
        n = normalize(n + vec3f(0.32 * (s - 0.5) - 0.28 * colSeam, 0.18 * horizJoint, 0.0));
    }
    if (prop.w < -0.061) {

        var h: f32 = noise2(p.xz * 61.51 + vec2f(0.613 * mineral));
        var flute: f32 = 0.5 + 0.5 * sin((p.x * 11.0 + p.z * 7.0) + 4.2 * mineral);
        var wet: f32 = 1.0 - smoothstep(0.091, 0.81, prop.z);
        bed = mix(bed, vec3f(1.62, 1.48, 1.24) * (0.52 + 0.72 * h + 0.28 * flute), wet * 0.86);
    }
    if (prop.w < 1.04) {
        bed = mix(bed, vec3f(1.78, 1.66, 1.42), rim * 0.90);
    }

    if (prop.w < 0.96 && prop.z > -0.143 && prop.z < 0.45) {
        var cell: vec2f = turn(q * 63.71, 0.671);
        var bump: vec2f = fract(cell + vec2f(1.316 * flecks, 0.891 * folds)) - vec2f(0.5);
        var bead: f32 = bell(2.91 * length(bump));
        n = normalize(n + 1.85 * rim * bead * vec3f(bump.x, 0.381, bump.y));
        bed += vec3f(0.42, 0.48, 0.56) * bead * rim;
    }

    if (prop.w >= 0.09 && prop.w <= 1.0) {
        var needle: f32 = noise2(q * 118.0 + vec2f(4.2 * folds));
        var cap: f32 = smoothstep(0.56, 0.88, 0.52 * n.y + 0.36 * folds + 0.42 * needle - 0.08 * prop.w);
        bed = mix(bed, vec3f(1.48, 1.72, 2.08), cap * uniforms.frost);
    }

    var shadow: f32 = 1.0;
    var m: f32 = 0.047;
    for (var i: i32 = 0; i < 8; i++) {
        var v: vec3f = p + sun * m;
        shadow = min(shadow, smoothstep(-0.061, 0.094, (v.y - surfaceHeight(v.xz) + 0.026) / m));
        m *= 1.961;
    }

    if (prop.w < 1.041 && prop.z > -0.101 && prop.z < 0.62) {
        var band: f32 = smoothstep(0.62, 0.86, mineral * 1.08 + 0.14 * folds) * (1.0 - smoothstep(0.18, 0.60, prop.z));
        bed = mix(bed, vec3f(1.52, 0.62, 0.09), band * (1.0 - lava) * (1.0 - rim) * 0.72);
    }

    var mineralRim: f32 = 1.0-smoothstep(0.17,0.713,abs(prop.z));
    var chimney: f32 = 0.5+0.5*cos(56.7*p.x+1.71*sin(p.x*33.7)+0.96*p.z+1.17*folds);
    if (prop.w < -0.1) {
        var ribs: f32 = smoothstep(0.24,0.73,chimney);
        n = normalize(n+vec3f(0.39*sin(p.x*56.7+1.71*sin(p.x*33.7)),0.14*grit,-0.09));
        bed *= mix(vec3f(0.68,0.491,0.264),vec3f(1.23,1.16,0.94),ribs);
    }
    if (prop.w >= 0.0 && prop.w < 1.02) {
        var wet: f32 = smoothstep(0.087,0.26,0.19-p.y+0.08*mineral);
        var iron: f32 = smoothstep(0.34,0.67,0.66*mineral+0.22*folds+0.18*grit);
        bed = mix(bed,vec3f(0.861,0.391,0.097)*(0.37+grit),wet*iron*(1.0-lava)*0.68);
        var crown: f32 = sat(0.69*macroN.y+0.63*folds+0.31*grit-0.42);
        bed += vec3f(0.74,0.92,1.01)*lava*uniforms.frost*sq(crown);
    }
    if (prop.w < 1.0) {
        var bloom: f32 = smoothstep(0.15,0.74,0.71*mineral+0.51*grit+0.37*flecks);
        var rind: f32 = sat(1.0-abs(prop.z)*0.84);
        bed += vec3f(0.89,0.85,0.78)*bloom*uniforms.frost*(0.15+0.69*sq(rind))*(1.0-lava);
    }
    var r: vec3f = reflect(ray,n);
    var direct: f32 = sat(dot(n, sun)) * shadow;
    var wipe: f32 = (1.0 - salt) * (1.0 - smoothstep(0.017, 0.103, p.y));
    var amb: vec3f = vec3f(0.24, 0.20, 0.31) * (0.29 + 0.63 * max(0.0,n.y));
    var albedo: vec3f = bed * (0.55 + 0.27 * folds + 0.44 * grit + 0.18 * flecks);
    var col: vec3f = (amb + vec3f(2.55, 0.86, 0.32) * direct) * albedo;
    var spec: f32 = pow(sat(dot(r,sun)),83.0)*shadow*(1.0-0.986*step(1.041,prop.w));
    col += vec3f(5.6, 2.45, 0.78) * spec * (0.16 + 0.92 * wipe + 0.28 * lava + 0.19 * grit);
    var fres: f32 = pow(1.0 - sat(dot(-ray, n)), 3.2);
    col += vec3f(0.32, 0.28, 0.48) * fres * (0.20 + 0.85 * lava + wipe);
    var ice: f32 = smoothstep(0.76, 1.08, 0.52 * grit + 0.38 * flecks + 0.32 * folds);
    col += vec3f(0.54, 0.60, 0.82) * ice * salt * sat(n.y) * sq(sq(0.72 + 0.30 * grit));
    if (prop.w < -0.1) {
        var filament: f32 = noise2(vec2f(p.x*42.7,p.y*9.31+0.71*p.z)+vec2f(0.071*sin(t),0.74*cos(t)));
        col *= 0.63+0.41*chimney;
        col += vec3f(0.18,0.37,0.43)*mineralRim*sq(filament)*(1.0-chimney);
    } else if (prop.w < 1.041) {
        var channel: f32 = p.x+0.561*p.z+0.31*sin(p.z*1.47+0.59*folds);
        var wet: f32 = bell(channel*1.81)*sat(1.61-7.31*p.y)*(1.0-lava);
        col += vec3f(1.23,0.43,0.091)*wet*smoothstep(2.11,4.17,p.z)*(0.37+1.23*grit)*sq(sat(1.16-abs(n.x)));
    }
    if (prop.w > 1.041) {
        var joint: f32 = fract(0.71*p.y+0.074*folds+0.37*prop.w);
        var fractured: f32 = 1.0-smoothstep(0.014,0.061,abs(joint-0.39));
        var crack: f32 = noise2(vec2f(3.71*p.z+1.73*p.x,p.y*1.07));
        col *= (0.57+0.86*crack)*(1.0-0.59*fractured);
        col *= 0.39+0.41*sat(n.y)+0.25*grit;
        col += vec3f(0.216,0.149,0.094)*sq(sat(-macroN.x))*(0.31+flecks)*fract(prop.w);
        col += vec3f(0.74,0.81,0.94)*smoothstep(0.59,0.84,n.y+0.13*folds)*uniforms.frost;
        col += vec3f(0.31,0.34,0.44)*uniforms.frost*fractured*sq(crack)*smoothstep(0.04,0.31,n.y);
    }
    return col;
}

// The displacement, slope and curvature share the same wave vectors.
// Curvature compresses the footprint of refracted sunlight on the bed.
fn ripple(p: vec2f, t: f32) -> vec2f {
    var a: vec2f = vec2f(5.614,15.611);
    var b: vec2f = vec2f(-15.41,20.316);
    var c: vec2f = vec2f(8.16,39.13);
    var u: f32 = dot(p,a)-2.0*t;
    var v: f32 = dot(p,b)+3.0*t;
    var w: f32 = dot(p,c)-5.0*t;
    return (0.00183*cos(u)*a+0.00123*cos(v)*b+0.00077*cos(w)*c)*uniforms.ripples;
}
fn curvature(p: vec2f, t: f32) -> vec3f {
    var a: vec2f = vec2f(5.614,15.611);
    var b: vec2f = vec2f(-15.41,20.316);
    var c: vec2f = vec2f(8.16,39.13);
    var h: vec3f = -0.00183*sin(dot(p,a)-2.0*t)*vec3f(a.x*a.x,a.y*a.y,a.x*a.y);
    h -= 0.00123*sin(dot(p,b)+3.0*t)*vec3f(b.x*b.x,b.y*b.y,b.x*b.y);
    h -= 0.00077*sin(dot(p,c)-5.0*t)*vec3f(c.x*c.x,c.y*c.y,c.x*c.y);
    return h*uniforms.ripples;
}
fn caustic(q: vec2f, depth: f32, t: f32) -> f32 {
    var st: vec2f = q+sunDir().xz*depth*1.08;
    var spread: f32 = depth*0.57;
    var uv: vec2f = st-spread*ripple(st,t);
    var jac: vec3f = curvature(uv,t)*spread;
    var area: f32 = abs((1.0+jac.x)*(1.0+jac.y)-jac.z*jac.z);
    return min(4.71,1.0/(0.129+area))*exp(-0.34*depth);
}
fn thermal(p: vec3f, ray: vec3f, prop: vec4f, t: f32, d: f32) -> vec3f {
    var st: vec2f = p.xz*vec2f(3.491,5.93);
    var shift: vec2f = vec2f(0.91*cos(t),0.713*sin(t));
    var k: f32 = noise2(st+shift);
    var b: f32 = noise2(st*1.71-shift);
    var f: f32 = noise2(st*4.93+shift*1.791);
    var a: f32 = noise2(st+vec2f(3.71*k)+shift*1.361);
    var intensity: f32 = 0.018+0.054*uniforms.ripples;
    var gradient: vec2f = ripple(p.xz,t);
    var n: vec3f = normalize(vec3f((k+0.71*f-0.837)*intensity-gradient.x,1.0,(a+0.39*b-0.717)*intensity-gradient.y));
    var r: vec3f = reflect(ray,n);
    var bent: vec3f = refract(ray,n,0.75);
    var z: f32 = min(4.61,trace(p,bent,0.01,4.631,false));
    var floorP: vec3f = p+bent*z;
    var raw: vec4f = field(floorP.xz);
    var q: vec2f = floorP.xz;
    var rock: f32 = noise2(q*13.715);
    var cracks: f32 = noise2(q*53.107);
    var slope: f32 = (raw.x-field(q+vec2f(0.056,-0.06)).x)*11.71;
    var sub: vec3f = mix(vec3f(0.639,0.237,0.061),vec3f(0.191,0.176,0.086),rock);
    sub *= (0.41+0.891*cracks)*clamp(0.81-slope,0.143,1.31);
    sub *= 0.371+0.711*rock+0.34*noise2(q*131.73);

    var sunlight: f32 = caustic(floorP.xz,max(0.0,p.y-floorP.y),t);
    sub *= vec3f(1.68,2.06,1.67)*(0.38+1.11*sunlight);

    var shallowPool: vec3f = vec3f(0.004,0.56,0.744) * (0.42 + uniforms.clarity);
    var deepPool: vec3f = vec3f(0.001,0.23,0.421) * (0.38 + uniforms.clarity);
    var pool: vec3f = mix(shallowPool, deepPool, smoothstep(0.45, 2.35, z));
    var color: vec3f = mix(pool, sub, exp(-z * vec3f(1.92,0.79,0.72)));
    color *= exp(-z * 0.34);
    color += vec3f(0.002,0.027,0.056);
    var fres: f32 = 0.14+0.66 * pow(1.0 - sat(-dot(ray, n)), 3.2);

    var bounced: vec3f = mix(vec3f(0.18, 0.24, 0.44), vec3f(4.11,0.841,0.27), bell(4.4*(r.x+0.21)));
    bounced += vec3f(1.34,0.53,0.24) * bell(6.0 * length(r.xy - sunDir().xy));
    var wall: f32 = smoothstep(0.18, 0.54, r.x);
    bounced *= (1.0 - 0.64 * wall);
    var vent: vec3f = vec3f(9.071, 0.441, 16.411);
    var jet: vec2f = p.xy + (vent.z - p.z) * r.xy / max(0.141, r.z) - vent.xy;
    var shine: f32 = bell(jet.x * 1.48) * (1.0 - smoothstep(0.1, 1.0, jet.y / ((1.64 + 3.71 * uniforms.eruption) * surge(t))));
    bounced += vec3f(1.21,0.82,0.69) * shine;
    var sunGlint: f32 = pow(sat(dot(r, sunDir())), 120.0);
    var flash: f32 = bell((r.x + 0.54) * 5.8) * bell(5.2 * (r.y - 0.14));
    bounced += vec3f(0.67,0.24,0.11) * flash;
    var haze: f32 = exp(-1.171 * abs(p.x - 9.3)) * bell((p.z - 12.1) * 0.21);
    bounced *= 0.49+0.51*smoothstep(0.71,3.21,-prop.z);
    return mix(color,bounced,fres) + vec3f(3.17,0.81,0.219) * sunGlint + vec3f(0.62, 0.48, 0.52) * haze;
}


// Ballistic arcs are evaluated at the current loop phase. For each
// stream, invert height to locate nearby drops on both sides of its apex.
fn drops(eye: vec3f, ray: vec3f, depth: f32, height: f32, t: f32) -> vec3f {
    var root: vec3f = vec3f(9.071,0.487,16.411);
    var w: vec3f = root-eye;
    var along: f32 = w.z/ray.z;
    var delta: vec2f = eye.xy+ray.xy*along-root.xy;
    if (along > depth+2.86 || abs(delta.x) > 3.05 || delta.y < -0.37 || delta.y > 1.27*height+0.62) { return vec3f(0.0); }
    var glow: vec3f = vec3f(0.0);
    var px: f32 = max(0.0081,along/uniforms.resolution.y);
    for (var i: i32 = 0; i < 27; i++) {
        var k: f32 = f32(i);
        var u: f32 = hashCell(vec2f(k,23.0));
        var seed: f32 = hashCell(vec2f(k,133.0));
        var angle: f32 = k*2.39996+0.18*sin(t*2.0+k);
        var axis: vec2f = vec2f(cos(angle),sin(angle));
        var h: f32 = height*(0.16+0.97*sq(u));
        var spread: f32 = (0.52+0.8*seed)*(1.51-0.51*u);
        var reach: vec2f = spread*axis+vec2f(0.61*uniforms.wind,0.12);
        var y: f32 = delta.y+0.49*reach.y*ray.y/ray.z;
        var edge: f32 = 1.0-y/max(0.12,h);
        if (edge < -0.119 || edge > 1.18) { continue; }
        var f: f32 = 2.0*fract(uniforms.time)+seed;
        for (var j: i32 = 0; j < 2; j++) {
            var v: f32 = 0.5+(f32(j)-0.5)*sqrt(max(0.0,edge));
            var index: f32 = round((v-f)*57.0);
            var a: f32 = f+index/57.0;
            if (a < 0.0 || a > 1.0) { continue; }
            var id: f32 = index-57.0*floor(index/57.0);
            var r: vec2f = vec2f(hashCell(vec2f(id,k)),hashCell(vec2f(k,id+75.0)))-vec2f(0.5);
            var horizontal: vec2f = reach*a+vec2f(0.086*uniforms.wind*a*a,0.0)+r*(0.053+0.39*a);
            var center: vec3f = w+vec3f(horizontal.x,4.0*h*a*(1.0-a),horizontal.y);
            var d: f32 = dot(ray,center);
            if (d > depth) { continue; }
            var perp: vec3f = center-d*ray;
            var radius: f32 = 0.007+0.008*(r.x+0.5);
            var weight: f32 = exp(-dot(perp,perp)/(sq(radius)+0.44*sq(px)));
            weight *= smoothstep(0.0,0.12,a)*(1.0-smoothstep(0.74,1.0,a));
            glow += vec3f(3.51,2.71,1.91)*weight*sat(radius/px);
        }
    }
    return glow;
}
fn fountain(eye: vec3f, ray: vec3f, hit: vec4f, t: f32) -> vec3f {
    var c: vec3f = hit.rgb;
    var dist: f32 = (16.411-eye.z)/ray.z;
    if (dist > hit.a+1.431) { return c; }
    var p: vec2f = eye.xy+dist*ray.xy-vec2f(9.071,0.431);
    var h: f32 = (1.64+3.71*uniforms.eruption)*surge(t);
    c += drops(eye,ray,hit.a,h,t);
    if (p.y < -0.11 || p.y > h+1.91 || abs(p.x) > 2.531) { return c; }
    for (var i: i32 = 0; i < 5; i++) {
        var f: f32 = f32(i);
        var seed: f32 = hashCell(vec2f(f,11.0));
        var z: f32 = dist+(0.617-0.271*f)/ray.z;
        if (z > hit.a) { continue; }
        var q: vec2f = eye.xy+z*ray.xy-vec2f(9.071,0.431);
        var u: f32 = q.y/max(h,0.27);
        var jet: f32 = 1.0-0.037*sq(f-2.0)-0.157*seed;
        var center: f32 = 0.196*(f-2.0)*(1.47-u)+0.193*uniforms.wind*u*u;
        center += 0.103*sin(q.y*3.177-4.0*t+f);
        var width: f32 = 0.16+0.264*exp(-q.y*1.117);
        var uv: vec2f = vec2f((q.x-center)*5.641+f*47.11,q.y);
        var a: f32 = fbm(uv*2.711+vec2f(0.47*cos(t*5.0+f),1.317*sin(t*3.0)));
        var b: f32 = noise2(q*69.741+vec2f(7.89*f+3.01*sin(t),3.611*cos(4.0*t)));
        var edge: f32 = u-jet;
        var spray: f32 = 1.0-smoothstep(-0.96,0.34,(abs(q.x-center)-width)/width+edge*0.337+(a-0.5)*1.93);
        spray *= 1.0-smoothstep(-0.117,0.147,edge+0.269*(a-0.5));
        var sparkle: f32 = smoothstep(0.711,0.941,b)*bell((q.x-center)*1.891)*bell(edge*2.831);
        var lit: vec3f = mix(vec3f(0.201,0.241,0.441),vec3f(1.83,1.36,1.31),sat(0.34+1.34*(center-q.x)));
        c = mix(c,lit*(0.22+0.93*a+0.61*b),sat(spray*0.911));
        c += vec3f(1.39,0.91,0.67)*sparkle*(1.0-smoothstep(h+1.23,h+1.81,p.y));
    }
    var top: f32 = max(0.09,h);
    var u: f32 = p.y/top;
    var center: f32 = 0.217*uniforms.wind*u*u+0.057*sin(7.41*p.y-5.0*t);
    var grains: f32 = fbm(p*vec2f(17.31,3.41)+vec2f(0.314*sin(4.0*t),1.83*cos(t*5.0)));
    var envelope: f32 = abs(p.x-center)+(grains-0.53)*0.23;
    var mass: f32 = (1.0-smoothstep(0.081,0.31+0.24*exp(-2.47*max(0.0,p.y)),envelope))*(1.0-smoothstep(0.56,1.02,u));
    var light: vec3f = mix(vec3f(0.31,0.36,0.59),vec3f(1.82,1.81,2.04),sat(0.97*grains+0.241-1.7*p.x));
    return mix(c,light*(0.58+0.91*grains),mass*smoothstep(0.0,0.28,hit.a-dist+0.22));
}


fn vapor(p: vec3f) -> vec2f {
    var q: vec3f = (p-vec3f(-12.0,-0.58,7.0))/vec3f(0.2,0.145,0.5);
    if (q.x <= 0.0 || q.x >= 159.0 || q.y <= 0.0 || q.y >= 63.0 || q.z <= 0.0 || q.z >= 47.0) { return vec2f(0.0); }
    var z: i32 = i32(q.z);
    var base: vec2i = vec2i(q.xy)+vec2i(160*(z%8),64*(z/8));
    var f: vec3f = fract(q);
    var a: vec4f = mix(textureLoad(mistTex,base,0),textureLoad(mistTex,base+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(mistTex,base+vec2i(0,1),0),textureLoad(mistTex,base+vec2i(1,1),0),f.x);
    var c: vec4f = mix(a,b,f.y);
    return mix(c.xy,c.zw,f.z);
}
fn vents(eye: vec3f, ray: vec3f, hit: vec4f, t: f32, jitter: f32) -> vec3f {
    var begin: f32 = (7.0-eye.z)/ray.z;
    var stop: f32 = min(hit.a,(30.5-eye.z)/ray.z);
    if (stop <= begin || ray.y < -0.453) { return hit.rgb; }
    var stride: f32 = (stop-begin)/24.0;
    var throughput: f32 = 1.0;
    var col: vec3f = vec3f(0.0);
    var cold: vec3f = vec3f(0.181,0.137,0.291);
    var warm: vec3f = vec3f(3.24,1.03,0.63);
    for (var i: i32 = 0; i < 24; i++) {
        var p: vec3f = eye+(begin+(f32(i)+0.28+0.44*jitter)*stride)*ray;
        var density: vec2f = vapor(p);
        if (density.x <= 0.001) { continue; }
        var alpha: f32 = 1.0-exp(-1.49*uniforms.steam*density.x*stride);
        var lit: f32 = sat(density.y/density.x);
        var edge: f32 = noise2(p.xy*5.21+p.zy*0.83+vec2f(0.56*cos(t),0.41*sin(t)));
        col += mix(cold,warm,sq(lit)*mix(1.0,0.51,smoothstep(5.71,11.49,p.x)))*(0.69+0.58*edge)*alpha*throughput;
        throughput *= 1.0-alpha;
    }
    return col+throughput*hit.rgb;
}

// Once the bed is known, intersect a small neighborhood of anchored
// rime sprays. The film footprint widens the finest tips continuously.
fn crystals(eye: vec3f, ray: vec3f, hit: vec4f) -> vec4f {
    if (hit.a > 7.4 || uniforms.frost < 0.001) { return hit; }
    var p: vec3f = eye+ray*hit.a;
    var rock: vec4f = field(p.xz);
    if (rock.y > rock.x+0.047 || (rock.w < 0.031 && abs(rock.z) > 0.57)) { return hit; }
    var pitch: f32 = 0.068;
    var center: vec2f = floor(p.xz/pitch);
    var closest: f32 = hit.a;
    var color: vec3f = hit.rgb;
    var pixel: f32 = max(0.00041,hit.a/uniforms.resolution.y);
    var reach: f32 = (1.0-smoothstep(5.0,7.4,hit.a))*uniforms.frost;
    for (var i: i32 = 0; i < 9; i++) {
        var id: vec2f = center+vec2f(f32(i%3),f32(i/3))-vec2f(1.0);
        var seed: f32 = hashCell(id);
        var form: f32 = hashCell(id+vec2f(93.0,11.0));
        var a: vec2f = (id+vec2f(0.21)+vec2f(seed,form)*0.58)*pitch;
        var base: vec4f = field(a);
        if (base.y > base.x || (base.w < 0.097 && abs(base.z) > 0.253)) { continue; }
        var size: f32 = (0.039+0.051*seed)*uniforms.frost*(0.52+0.48*smoothstep(0.08,0.67,base.w));
        var origin: vec3f = vec3f(a.x,base.x-0.012,a.y);
        var w: vec3f = origin-eye;
        var to: vec3f = w-ray*dot(w,ray);
        if (dot(to,to) > sq(size+0.014)) { continue; }
        var radial: vec2f = vec2f(cos(form*6.283),sin(form*6.283));
        var fade: f32 = 1.0-smoothstep(0.058,0.089,length(a-p.xz));
        for (var j: i32 = 0; j < 7; j++) {
            var k: f32 = f32(j);
            radial = vec2f(-0.73737*radial.x+0.67549*radial.y,-0.67549*radial.x-0.73737*radial.y);
            var spread: f32 = 0.27+0.117*k;
            var axis: vec3f = normalize(vec3f(radial.x*spread,1.0-0.064*k,radial.y*spread));
            var len: f32 = size*(1.0-0.073*k);
            var dir: vec3f = axis-ray*dot(ray,axis);
            var s: f32 = clamp(-dot(to,dir)/max(dot(dir,dir),0.00001),0.0,len);
            var z: f32 = dot(w+axis*s,ray);
            if (z >= closest || z <= 0.01) { continue; }
            var width: f32 = (0.0014+0.0044*sq(1.0-s/len))*uniforms.frost;
            var d: f32 = length(to+s*dir);
            var cover: f32 = sat(0.5+(width-d)/pixel)*sat(2.0*width/pixel);
            if (cover < 0.015) { continue; }
            var needle: vec3f = mix(vec3f(0.21,0.183,0.32),vec3f(1.32,1.66,2.37),sat(s/len));
            needle += vec3f(2.31,1.06,0.362)*sq(sat(0.27+dot(axis,sunDir())));
            var alpha: f32 = cover*reach*fade*(0.44+0.553*form);
            if (alpha > 0.5) { closest = z; }
            color = mix(color,needle,alpha);
        }
    }
    return vec4f(color,closest);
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
        c = mix(c,fog,smoothstep(3.0,69.0,d)*0.417);
    } else { c = sky(ray,t); }
    var rime: vec4f = crystals(eye,ray,vec4f(c,d));
    d = rime.a;
    c = rime.rgb;
    c = fountain(eye,ray,vec4f(c,d),t);
    c = vents(eye,ray,vec4f(c,d),t,hashCell(floor(uv*uniforms.resolution)));
    c += vec3f(0.74,0.123,0.043)*bell(length(ray-sunDir())*11.31);
    var q: vec2f = ray.xy-sunDir().xy;
    var beams: f32 = 0.0;
    var axis: vec2f = turn(q,-0.044);
    for (var i: i32 = 0; i < 6; i++) {
        beams += bell(axis.y/(0.00071+0.013*abs(axis.x)))*exp(-36.0*abs(axis.x));
        axis = vec2f(0.8660254*axis.x-0.5*axis.y,0.5*axis.x+0.8660254*axis.y);
    }
    c += vec3f(1.83,0.67,0.123)*beams;
    return vec4f(c,d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
