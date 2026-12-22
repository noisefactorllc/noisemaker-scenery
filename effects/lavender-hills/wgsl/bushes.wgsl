// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    lavender: f32,
    sunlight: f32,
    breeze: f32,
    haze: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var windowTex: texture_2d<f32>;
@group(0) @binding(2) var stemsTex: texture_2d<f32>;
@group(0) @binding(3) var depthTex: texture_2d<f32>;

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

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn tile(p: vec2f, count: vec2f) -> f32 {
    var l: vec2f = floor(p);
    var f: vec2f = fract(p);
    f *= f*(vec2f(3.0)-2.0*f);
    var a: vec2f = l-count*floor(l/count);
    var b: vec2f = a+vec2f(1.0);
    b -= count*floor(b/count);
    return mix(mix(hashCell(a),hashCell(vec2f(b.x,a.y)),f.x),
               mix(hashCell(vec2f(a.x,b.y)),hashCell(b),f.x),f.y);
}

fn ribbon(z: f32) -> f32 {
    var a: f32 = cp(z);
    return 1.301*sin(a-0.719)+0.173*sin(2.0*a+0.811);
}

fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = fract(uniforms.travel)*24.0;
    var x: f32 = ribbon(z)+0.473+2.791*(uniforms.drift-0.5)+0.161*sin(2.0*t);
    var y: f32 = 1.577+0.976*(uniforms.altitude-0.48)+0.119*cos(cp(z)*2.0)+0.073*sin(t);
    return vec3f(x,y,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.62,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.21*uniforms.resolution.x);
    p = turn(p,0.0057*sin(t*2.0));
    var yz: vec2f = turn(vec2f(p.y,1.046-0.179*tall),0.071+0.071*(uniforms.altitude-0.48)+0.011*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.126-0.151*tall+0.036*sin(t+0.691)+0.113*(uniforms.drift-0.5));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

fn mas() -> vec3f {
    var a: f32 = cp(camera().z);
    return vec3f(6.37,1.285,15.81-1.413*sin(a));
}
fn anchor() -> f32 { return floor(camera().z*32.0); }
// Sweep world-space stem planes. Use ray depth to reject occluded
// florets, and integrate subpixel leaves front to back.
fn pollen(eye: vec3f, ray: vec3f, floorT: f32) -> vec4f {
    if (ray.y>0.031 || ray.z<0.051 || floorT>=10.63) { return vec4f(0.0); }
    var inv: f32 = 1.0/ray.z;
    var slope: vec2f = ray.xy*inv;
    var start: f32 = max(0.27*ray.z,floorT*ray.z-0.911);
    var base: f32 = anchor();
    var gust: f32 = uniforms.breeze*sin(2.0*wave());
    var gustY: f32 = uniforms.breeze*cos(wave());
    // The paired shoots of each tuft straddle a fixed world plane.
    // Phase the lattice with travel so new rows enter only at the horizon.
    var first: f32 = 2.0*ceil(16.0*(eye.z+start)-0.25)-base;
    var sum: vec3f = vec3f(0.0);
    var through: f32 = 1.0;
    var aa: f32 = 0.731/min(uniforms.resolution.y,uniforms.resolution.x*1.21);
    // Pad for the blade tilt, stagger and filter radius. Project the
    // longitudinal offset onto the scan plane at grazing angles.
    var reach: vec2f = vec2f(0.109,0.123)+0.027*abs(slope);
    for (var j: i32 = 0; j<16; j++) {
        var iz: f32 = first+2.0*f32(j);
        var rz: f32 = (iz+base+0.5)/32.0-eye.z;
        var dist: f32 = rz*inv;
        if (dist>floorT+0.017 || through<0.027) { break; }
        if (iz<0.0 || iz>=384.0) { continue; }
        var hit: vec2f = eye.xy+rz*slope;
        hit.x += (fract((iz+base)*0.25)-0.25)*0.029;
        var x0: f32 = hit.x*32.0+383.5;
        var left: i32 = max(0,i32(ceil(x0-32.0*reach.x)));
        var right: i32 = min(767,i32(floor(x0+32.0*reach.x)));
        if (left>right) { continue; }
        var blur: f32 = clamp(dist*aa,0.00091,0.0093);
        // Each bit selects a stalk within reach of the ray. The wider
        // fallback also covers unusual projection aspect ratios.
        for (var groupX: i32 = left; groupX<=right; groupX+=8) {
            var low: vec4f = textureLoad(windowTex,vec2i(groupX,i32(iz*0.5)),0);
            var high: vec4f = textureLoad(windowTex,vec2i(min(groupX+4,767),i32(iz*0.5)),0);
            var lower: vec4f = step(abs(vec4f(hit.y)-low),vec4f(reach.y));
            var upper: vec4f = step(abs(vec4f(hit.y)-high),vec4f(reach.y));
            var bits: u32 = u32(dot(lower+16.0*upper,vec4f(1.0,2.0,4.0,8.0)));
            for (var pick: i32 = 0; pick<8; pick++) {
                if (bits==0u) { break; }
                var flag: u32 = bits & (~bits+1u);
                bits = bits & (bits-1u);
                var ix: i32 = groupX+i32(bitcast<u32>(f32(flag))>>23u)-127;
                if (ix>right) { break; }
                var stem: vec4f = textureLoad(stemsTex,vec2i(ix,i32(iz*0.5)),0);
                var y: f32 = hit.y-stem.x;
                var x: f32 = hit.x-(f32(ix)-383.5)/32.0;
                var skirt: f32 = 1.0-smoothstep(0.23,0.67,stem.w);
                for (var b: i32 = 0; b<2; b++) {
                    var blade: f32 = f32(b);
                    var random: f32 = fract(stem.z*23.717+0.711*blade);
                    var h: f32 = fract(random*7.67);
                    var dz: f32 = (0.933*blade-0.4665+0.787*(h-0.5))/32.0;
                    var p: vec2f = vec2f(x+(0.5-blade)*0.015+0.009*(random-0.5),y+0.021*(h-0.49))+slope*dz;
                    var lean: f32 = clamp(stem.y+0.631*(h-0.5),-0.933,0.933);
                    var invLen: f32 = inverseSqrt(1.0+lean*lean);
                    var along: f32 = (p.y+lean*p.x)*invLen;
                    var side: f32 = (p.x-lean*p.y)*invLen;
                    var len: f32 = 0.097+0.071*random+(0.029*h-0.019)*skirt;
                    var u: f32 = 0.5+along/len;
                    if (abs(side)>0.022+blur || u< -0.053 || u>1.071) { continue; }
                    var vitality: f32 = sat(0.29*stem.w+0.51*random+0.33*stem.z+0.193*uniforms.lavender+0.23*h);
                    var bloom: f32 = smoothstep(0.687,0.808,vitality);
                    bloom *= smoothstep(0.418,0.802,stem.w+0.157*h);
                    var flower: f32 = smoothstep(0.408,0.528,u)*bloom;
                    var whorl: f32 = (u-0.451)*(13.0+3.191*h);
                    var bead: f32 = fract(whorl)-0.5;
                    var turnLeaf: f32 = fract(floor(whorl)*0.618+random);
                    var floret: f32 = 0.52+0.433*sqrt(max(0.0,1.0-4.0*bead*bead));
                    var spike: f32 = (0.00391+0.00269*stem.z)*floret*(1.0-0.593*smoothstep(0.791,1.009,u));
                    var bladeT: f32 = sat((u-0.13)/0.87);
                    var bend: f32 = (2.0*turnLeaf-1.0)*0.0043*flower;
                    var lance: f32 = sin(3.14159*bladeT);
                    var leaf: f32 = 0.00169+0.00237*bell((u-0.23)*6.0);
                    leaf = mix(0.00114+0.00449*lance,leaf,bloom);
                    bend += (1.0-bloom)*0.0151*(h-0.5)*bladeT*bladeT;
                    leaf *= 1.0-0.32*skirt;
                    bend += skirt*0.0141*(0.5-random)*lance;
                    var radial: f32 = mix(leaf,spike,flower);
                    var local: f32 = side+bend;
                    radial *= 1.0-0.89*skirt*smoothstep(0.811,1.0,u);
                    // A shorter leaf branches from the same tuft. Resolve
                    // its taper and light independently of the flowering stem.
                    var branch: f32 = fract(random*17.83+stem.z*0.577);
                    var sideT: f32 = sat((u-0.027-0.201*branch)/(0.603+0.137*h+0.117*(1.0-branch)));
                    var sweep: f32 = 0.0091+0.0052*stem.z+0.0021*gust*(random-0.5)+0.0019*gustY*(branch-0.5);
                    var offshoot: f32 = side+(2.0*step(0.5,random)-1.0)*sweep*sideT*(1.0+(1.49*branch-0.23)*(1.0-sideT));
                    var bud: f32 = flower*smoothstep(0.549,0.767,sideT);
                    var width: f32 = (0.0067+0.0087*skirt)*sideT*(1.0-sideT);
                    width += bud*(0.0039+0.0017*bead)*(1.0-smoothstep(0.809,0.987,sideT));
                    width *= smoothstep(0.063,0.156,branch);
                    if (abs(offshoot)-width<abs(local)-radial && width>0.00001) {
                        local = offshoot;
                        radial = width;
                        flower = bud;
                    }
                    var gap: f32 = max(max(-u,u-1.0)*len,abs(local)-radial);
                    if (gap>blur) { continue; }
                    var cover: f32 = (1.0-smoothstep(-blur,blur,gap))*min(1.0,1.51*radial/blur);
                    var facet: f32 = sat(0.493-0.53*local/max(0.001,radial));
                    var key: f32 = sat(0.66-0.53*lean+0.179*h+0.19*stem.w);
                    var rim: f32 = sat(0.5+turnLeaf*0.37+0.191*bead+0.243*facet);
                    var light: f32 = (0.233+0.913*key)*(0.261+0.781*max(0.0,stem.w))*(0.427+0.723*uniforms.sunlight);
                    var sage: vec3f = mix(vec3f(0.013,0.027,0.016),vec3f(0.231,0.299,0.101),sat(0.781*h+0.437*facet));
                    sage *= (0.899+0.67*facet+0.207*bell(local*1807.0))*(0.717+0.51*h);
                    var lilac: vec3f = mix(vec3f(0.046,0.017,0.081),vec3f(0.386,0.199,0.413),rim*rim);
                    lilac *= (0.413+0.797*uniforms.lavender)*(0.43+0.583*floret);
                    lilac += vec3f(1.257,0.737,0.467)*smoothstep(0.667,0.973,u)*key*facet*rim;
                    sage += vec3f(0.287,0.187,0.057)*smoothstep(0.871,0.993,h)*key*smoothstep(0.5,0.981,u);
                    // The folded leaf catches grazing sunlight along its
                    // pale margin even in the shadow of the flower heads.
                    var edge: f32 = smoothstep(0.51,0.979,facet);
                    var fill: f32 = (0.21+0.57*edge+0.21*key)*(0.43+0.57*random);
                    sage += vec3f(0.177,0.207,0.113)*skirt*fill*(0.21+0.79*h);
                    light += skirt*(0.139+0.247*fill);
                    var rgb: vec3f = mix(sage,lilac,flower)*light*(0.293+0.777*sat(u+0.09));
                    cover *= smoothstep(0.0,0.137,rz-start)*(1.0-smoothstep(floorT-0.003,floorT+0.017,dist));
                    cover *= sat(1.0+stem.w);
                    sum += rgb*cover*through;
                    through *= 1.0-cover;
                }
            }
        }
    }
    var sunward: f32 = sat(0.391-0.711*ray.x);
    var light: vec3f = sum;
    light += vec3f(0.067,0.041,0.029)*sunward*(1.0-through)*uniforms.sunlight;
    return vec4f(light,1.0-through);
}

// Keep each column of the original camera. Near the eye every scan
// line is sampled. Above this point the same stalks occupy less area,
// so advance along their long axis and reconstruct between samples.
fn draw(pixel: vec2f) -> vec4f {
    var size: vec2f = vec2f(textureDimensions(depthTex,0));
    var hinge: f32 = floor(size.y*0.129)+0.5;
    var row: f32 = pixel.y+max(0.0,pixel.y-hinge);
    // Interlace adjacent columns past the transition. Every missing
    // sample then has a measured neighbour on all four sides.
    if (pixel.y>hinge) { row -= fract(floor(pixel.x)*0.5)*2.0; }
    if (row>=size.y) { return vec4f(0.0); }
    var d: f32 = textureLoad(depthTex,vec2i(vec2f(pixel.x,row)),0).x;
    return pollen(camera(),viewRay(vec2f(pixel.x,row)/size),d);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
