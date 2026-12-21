// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    canopy: f32,
    ripples: f32,
    mist: f32,
    tannin: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;
fn wrapMod(x: f32, m: f32) -> f32 { return x-m*floor(x/m); }
fn hash21(p: vec2f) -> f32 {
    var q: vec3f = fract(p.xyx*0.1031);
    q += vec3f(dot(q,q.yzx+vec3f(33.33)));
    return fract((q.x+q.y)*q.z);
}

fn lagoonCenterX(z: f32) -> f32 {
    var a: f32 = z*TAU/PERIOD_Z;
    return 1.13*sin(a)-0.38*cos(2.0*a+0.5)+0.086*cos(3.0*a-0.71);
}

fn boat() -> vec3f {
    var t: f32 = fract(uniforms.time)*TAU;
    var z: f32 = fract(uniforms.travel)*PERIOD_Z;
    var x: f32 = lagoonCenterX(z)+(uniforms.drift-0.5)*0.86+0.065*sin(t);
    var h: f32 = 1.24+(uniforms.altitude-0.5)*0.62+0.022*cos(2.0*t);
    return vec3f(x,h,z);
}

fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(pixel.x)+1728*(i32(pixel.y)/2);
    var endK: f32 = f32(i32(pixel.y)%2);
    var limb: i32 = id % 32;
    var tree: i32 = (id / 192) * 2 + (id / 32) % 2;
    var layer: i32 = (id / 64) % 3;
    var side: f32 = 2.0 * f32(tree % 2) - 1.0;
    var iz: f32 = floor(boat().z * 0.5) + f32(tree / 2 - 2);
    var key: vec2f = vec2f(wrapMod(iz, 12.0), side * 3.81);
    var a: f32 = hash21(key + vec2f(11.3, 7.9));
    var b: f32 = hash21(key + vec2f(25.63, 3.87));
    var c: f32 = hash21(key + vec2f(0.63, 18.97));
    var z: f32 = (iz + 0.08 + a * 0.82) * 2.0;
    var x: f32 = lagoonCenterX(z) + side * (4.12 + 1.24 * b + 0.28 * cos(z * TAU / 12.0));
    var girth: f32 = 0.125 + 0.095 * c;
    var thick: f32 = 0.46 + 0.14 * c;
    var foot: vec3f = vec3f(x, 0.69 + 1.15 * b + 0.38 * c, z);
    var elbow: vec3f = foot + vec3f(-side * (0.28 + 0.52 * c), 0.96 + 0.44 * b, 0.48 * (a - 0.42));
    var forkP: vec3f = elbow + vec3f(-side * (0.42 + 0.58 * a), 1.08 + 0.42 * a, 0.56 * (b - 0.50));
    var top: vec3f = forkP + vec3f(-side * (0.35 + 0.65 * c), 2.15 + 0.52 * a, 0.85 - 1.70 * a);

    if (layer == 2) {
        var rootId: f32 = f32(limb / 2);
        var ri: vec2f = key + vec2f(27.41, rootId * 2.43);
        var f: f32 = hash21(ri + vec2f(16.2, 43.1));
        var u: f32 = (f32(limb % 2) + endK) * 0.5;
        var k: f32 = hash21(ri + vec2f(153.2, 14.1));
        var g: f32 = hash21(ri + vec2f(7.63, 17.34));
        var j: f32 = hash21(ri + vec2f(99.2, 79.81));
        var start: vec3f = mix(foot, elbow, 0.05 + g * 0.83);
        start += vec3f(side * 0.06, 0.0, 0.08 * (j - 0.5));
        var tipX: f32 = x - side * (0.45 + f * 1.45);
        var tipZ: f32 = z + (k - 0.5) * 3.45;
        var cMid: f32 = lagoonCenterX(tipZ);
        tipX = cMid + side * max(2.28 + 0.72 * j, (tipX - cMid) * side);
        var tip: vec3f = vec3f(tipX, -0.24, tipZ);
        if (rootId > 12.5) {
            start = vec3f(x + side * (0.85 + 1.55 * g), -0.26, z + (k - 0.5) * 2.10);
            tip = start + vec3f(-side * (0.55 + 0.75 * k), 4.95 + 2.10 * g, 1.85 * (j - 0.5));
            var ptB: vec3f = mix(start, tip, u) + vec3f((g - 0.5) * 0.42, 0.18 * (f - 0.4), (j - 0.5) * 0.42) * sin(u * (TAU*0.5));
            return vec4f(ptB, (0.072 + 0.088 * g) * (1.0 - u * 0.34));
        }
        var qXZ: vec2f = mix(start.xz, tip.xz, pow(u, 0.78));
        qXZ += vec2f(-side * 0.24 * f, (j - 0.5) * 0.48) * sin(u * (TAU*0.5));
        var y: f32 = mix(start.y, tip.y, pow(u, 1.62)) + 0.24 * sin(u * (TAU*0.5)) * (0.5 + 0.5 * f);
        var rad: f32 = (0.018 + 0.020 * f) * (1.05 - u * 0.35);
        return vec4f(qXZ.x, y, qXZ.y, rad);
    }

    if (limb < 21) {
        var root: f32 = f32(limb / 3);
        var u: f32 = (f32(limb % 3) + endK) / 3.0;
        var ri: vec2f = key + vec2f(7.16, root * 1.23);
        var h: f32 = hash21(ri);
        var k: f32 = hash21(ri + vec2f(9.72));
        var j: f32 = hash21(ri + vec2f(1.78, 12.9));
        var f: f32 = hash21(ri + vec2f(5.43, 29.2));
        var theta: f32 = root * 2.404 + 3.87 * b + 1.45 * h;
        var lengthXZ: f32 = 1.15 + 1.88 * f;
        var startP: vec3f = mix(foot, elbow, 0.027 + 0.77 * k);
        var span: vec2f = vec2f(cos(theta), sin(theta)) * lengthXZ;
        var tx: f32 = x + span.x - 0.55 * side;
        var tz: f32 = z + span.y;
        var mid: f32 = lagoonCenterX(tz);
        tx = mid + side * max(2.26 + 0.78 * j, (tx - mid) * side);

        var endY: f32 = -0.34;
        if (layer == 1) {
            tx += (k-0.5)*1.12+side*(0.85*j-0.52);
            tz = clamp(tz+(h-0.5)*2.45,z-3.68,z+3.68);
            var center: f32 = lagoonCenterX(tz);
            tx = center + side * max(2.22 + 0.54*h,(tx-center)*side);
            endY -= 0.18+0.32*h;
        }

        // Compute the tangent from the constrained foothold. Short roots
        // lose their arch gradually, so the crown cannot double back.
        var reach: vec2f = vec2f(tx,tz)-startP.xz;
        var curl: vec2f = vec2f(-reach.y,reach.x)*(0.49-j)*0.203;
        var arc: f32 = smoothstep(0.411,2.47,length(reach));
        var wave: f32 = sin(u*(TAU*0.5));
        var horizEase: f32 = mix(u,pow(u,0.74),0.65+0.35*arc);
        var q: vec2f = startP.xz+reach*horizEase+curl*wave;
        var dropEase: f32 = pow(u,1.37+0.29*k+0.23*arc);
        var y: f32 = mix(startP.y,endY,dropEase)+wave*(0.163+0.151*j)*arc*(1.0-0.49*u);
        var radius: f32 = thick * (0.095 + 0.072 * h) * (1.06 - u * 0.56 - 0.14 * wave);
        if (layer == 1) { radius *= 0.42+0.24*k; }
        q.y = clamp(q.y, z - 3.68, z + 3.68);
        return vec4f(q.x, y, q.y, radius);
    }

    if (limb < 24) {
        var j: i32 = limb - 21;
        var lo: vec3f = foot;
        var hi: vec3f = elbow;
        if (j == 1) { lo = elbow; hi = forkP; }
        if (j == 2) { lo = forkP; hi = top; }
        var u: f32 = (f32(j) + endK) / 3.0;
        var rad: f32 = girth * (1.12 - 0.20 * (f32(j) + endK));
        var p: vec3f = mix(lo, hi, endK);
        if (layer == 1) {
            p += vec3f(side * (1.75 * b - 1.65), 0.14, 1.55 * (0.5 - c)) * u;
            rad *= 0.64;
        }
        return vec4f(p, rad);
    }

    var stem: i32 = (limb - 24) / 2;
    var ri: vec2f = key + vec2f(34.23, f32(stem) * 7.79);
    var h: f32 = hash21(ri);
    var k: f32 = hash21(ri + vec2f(9.12));
    var j: f32 = hash21(ri + vec2f(8.82, 12.07));
    var stemBase: vec3f = mix(elbow, forkP, k);
    if (stem >= 2) { stemBase = mix(forkP, top, 0.25 + h * 0.55); }
    var reach: f32 = 2.75 + 2.05 * h;
    if (stem == 2) { reach = -1.85; }
    var distal: vec3f = stemBase + vec3f(-side * reach, 0.65 + 1.85 * j, (0.48 - k) * 4.65);
    var ctrl: vec3f = mix(stemBase, distal, 0.50) + vec3f(-side * 0.22, 0.92 + 0.68 * h, (k - 0.52) * 0.72);
    var u: f32 = (f32(limb % 2) + endK) * 0.5;
    var omt: f32 = 1.0 - u;
    var pos: vec3f = omt * omt * stemBase + 2.0 * omt * u * ctrl + u * u * distal;
    var r: f32 = (0.068 + 0.058 * j) * (1.0 - u * 0.72);
    if (layer == 1) {
        var offB: vec3f = vec3f(0.75 - 1.55 * h, 0.78 * (j - 0.22), 2.45 * (0.46 - j));
        pos += u * offB + vec3f(0.0, 0.28 * sin(u * (TAU*0.5)), 0.0);
        r *= 0.45;
    }
    pos.z = clamp(pos.z, z - 3.68, z + 3.68);
    return vec4f(pos, r);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
