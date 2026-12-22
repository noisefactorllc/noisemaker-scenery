// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    mist: f32,
    foliage: f32,
    water: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var groveTex: texture_2d<f32>;
@group(0) @binding(2) var frondsTex: texture_2d<f32>;
@group(0) @binding(3) var bowerTex: texture_2d<f32>;
@group(0) @binding(4) var visibilityTex: texture_2d<f32>;
@group(0) @binding(5) var airTex: texture_2d<f32>;
@group(0) @binding(6) var bounceTex: texture_2d<f32>;
@group(0) @binding(7) var landTex: texture_2d<f32>;
@group(0) @binding(8) var peakTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), u.x),
        mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), u.x),
        u.y
    );
}

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), u.x),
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

// Gently meandering coastal redwood ravine creek centerline.
fn creekCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

fn channelAt(p: vec2f) -> vec4f {
    var grid: vec2f = vec2f(clamp(p.x*32.0+255.5,0.001,510.999),wrapMod(p.y*32.0-0.5,768.0));
    var i: vec2i = vec2i(grid);
    var j: vec2i = vec2i(i.x,(i.y+1)%768);
    var f: vec2f = fract(grid);
    var a: vec4f = mix(textureLoad(landTex,i,0),textureLoad(landTex,i+vec2i(1,0),0),f.x);
    var b: vec4f = mix(textureLoad(landTex,j,0),textureLoad(landTex,j+vec2i(1,0),0),f.x);
    return mix(a,b,f.y);
}

// Skip empty tiles. Within a cell the height along the ray is quadratic
// because the same bilinear floor is used for contact and shading.
fn terrain(eye: vec3f, ray: vec3f, limit: f32, layer: i32) -> f32 {
    var gridOrigin: vec2f = eye.xz*32.0+vec2f(255.5,-0.5);
    var velocity: vec2f = ray.xz*32.0;
    var dir: vec2f = step(vec2f(0.0),velocity);
    var inv: vec2f = (dir*2.0-vec2f(1.0))/max(abs(velocity),vec2f(0.0000001));
    if (gridOrigin.x<0.001 || gridOrigin.x>510.999) { return 180.0; }
    var span: f32 = min(limit,(mix(0.001,510.999,dir.x)-gridOrigin.x)*inv.x);
    var a: f32 = 0.0;
    if (layer==1 && eye.y>0.014) {
        if (ray.y>=0.0) { return 180.0; }
        a = (0.014-eye.y)/ray.y;
    }
    var coarseTo: f32 = 0.0;
    var checkTo: f32 = 0.0;
    for (var k: i32 = 0; k<1650; k++) {
        if (a>=span) { break; }
        var h: f32 = eye.y+ray.y*a;
        if (ray.y>0.0 && h>7.71) { break; }
        var g: vec2f = gridOrigin+velocity*(a+0.000026);
        if (a>=checkTo-0.000001) {
            if (a>=coarseTo-0.000001) {
                var block: vec2f = floor(g*0.03125);
                var edge: vec2f = ((block+dir)*32.0-gridOrigin)*inv;
                coarseTo = min(span,min(edge.x,edge.y));
                var upper: f32 = textureLoad(peakTex,vec2i(i32(block.x)*4,(i32(block.y)+96)%24*4),0)[layer+2];
                if (min(h,eye.y+ray.y*coarseTo)>upper) {
                    a = max(a+0.00001,coarseTo);
                    continue;
                }
            }
            var tile: vec2f = floor(g*0.125);
            var boundary: vec2f = ((tile+dir)*8.0-gridOrigin)*inv;
            checkTo = min(span,min(boundary.x,boundary.y));
            var ceiling: f32 = textureLoad(peakTex,vec2i(i32(tile.x),(i32(tile.y)+384)%96),0)[layer];
            if (min(h,eye.y+ray.y*checkTo)>ceiling) {
                a = max(a+0.00001,checkTo);
                continue;
            }
        }
        var cell: vec2f = floor(g);
        var next: vec2f = (cell+dir-gridOrigin)*inv;
        var b: f32 = min(span,min(next.x,next.y));
        var i: vec2i = vec2i(i32(cell.x),(i32(cell.y)+3072)%768);
        var j: vec2i = vec2i(i.x+1,(i.y+1)%768);
        var h00: f32 = textureLoad(landTex,i,0)[layer];
        var h10: f32 = textureLoad(landTex,vec2i(j.x,i.y),0)[layer];
        var h01: f32 = textureLoad(landTex,vec2i(i.x,j.y),0)[layer];
        var h11: f32 = textureLoad(landTex,j,0)[layer];
        if (min(h,eye.y+ray.y*b)<=max(max(h00,h10),max(h01,h11))) {
            var uv: vec2f = gridOrigin+velocity*a-cell;
            var sl: vec2f = vec2f(h10-h00,h01-h00);
            var twist: f32 = h00-h10-h01+h11;
            var c: f32 = h-h00-dot(uv,sl)-twist*uv.x*uv.y;
            if (c<=0.0) { return a; }
            var m: f32 = ray.y-dot(velocity,sl)-twist*dot(uv,velocity.yx);
            var q: f32 = -twist*velocity.x*velocity.y;
            var disc: f32 = m*m-4.0*q*c;
            if (disc>=0.0) {
                var denom: f32 = sqrt(disc)-m;
                if (denom>0.0000001) {
                    var root: f32 = a+2.0*c/denom;
                    if (root<=b) { return root; }
                }
            }
        }
        a = max(a+0.00001,b);
    }
    return 180.0;
}

// Project the same crown openings onto the understory and onto the
// suspended droplets. Follow the light path rather than the view plane.
fn dapple(p: vec3f, sunDir: vec3f) -> f32 {
    var a: vec2f = p.xz-sunDir.xz*(p.y/sunDir.y);
    var clear: f32 = noise2Z(a*0.625,15.0);
    var gaps: f32 = noise2Z(a*2.0,48.0);
    var leaf: f32 = noise2Z(a*8.75,210.0);
    return smoothstep(0.48,0.78,clear*0.58+0.25*gaps+0.17*leaf);
}

// Fixed tree lines beyond the ravine. Reproject the same canopy from
// the water hit so its reflected crowns track the moving viewpoint.

fn applyForestAtmosphere(uv: vec2f, eye: vec3f, ray: vec3f, col: vec3f, depth: f32, t: f32, sunDir: vec3f) -> vec3f {
    var dist: f32 = min(depth,34.0);
    var fog: f32 = 1.0-exp(-dist*(0.003+0.008*sat(uniforms.mist)));
    var fogColor: vec3f = mix(vec3f(0.067,0.084,0.093),vec3f(0.248,0.214,0.181),pow(sat(dot(ray,sunDir)),6.0));
    var color: vec3f = mix(col,fogColor,fog);
    var sz: vec2i = vec2i(textureDimensions(airTex,0));
    var adr: vec2f = uv*vec2f(sz)-vec2f(0.5);
    var px: vec2i = vec2i(floor(adr));
    var top: vec2i = sz-vec2i(1);
    var f: vec2f = fract(adr);
    var a: vec4f = textureLoad(airTex,clamp(px,vec2i(0),top),0);
    var b: vec4f = textureLoad(airTex,clamp(px+vec2i(1,0),vec2i(0),top),0);
    var c: vec4f = textureLoad(airTex,clamp(px+vec2i(0,1),vec2i(0),top),0);
    var d: vec4f = textureLoad(airTex,clamp(px+vec2i(1),vec2i(0),top),0);
    var prefix: vec4f = mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    var ramp: vec4f = clamp(vec4f(dist/5.73)-vec4f(0.0,1.0,2.0,3.0),vec4f(0.0),vec4f(1.0));
    var scatter: f32 = dot(prefix-vec4f(0.0,prefix.xyz),ramp);
    return color+vec3f(1.0,0.794,0.52)*scatter*uniforms.sunbeams*(0.039+0.049*uniforms.mist)*(0.55+0.65*uniforms.warmth);
}

// Square timbers, through-bolted sway braces and low stone footings.

// A single stem position for bark and crown, including the deck clearing.

// Trace towering furrowed coastal redwood trunks flanking the ravine.

// Sample both layers on the same footprint for the wet contact line.
fn slopeAt(p: vec2f, layer: i32) -> vec3f {
    var e: vec2f = vec2f(0.017,0.0);
    var x: f32 = channelAt(p-e.xy)[layer]-channelAt(p+e.xy)[layer];
    var z: f32 = channelAt(p-e.yx)[layer]-channelAt(p+e.yx)[layer];
    return normalize(vec3f(x,2.0*e.x,z));
}

fn shadeRavine(p: vec3f, ray: vec3f, sunDir: vec3f) -> vec3f {
    var bed: vec4f = channelAt(p.xz);
    var n: vec3f = slopeAt(p.xz,0);
    var side: f32 = abs(p.x-creekCenterX(p.z));
    var q: vec2f = p.xz+vec2f(0.36,0.82)*p.y;
    var patches: f32 = fbm3Z(q*2.0,48.0);
    var ridges: f32 = noise2Z(q*17.0,408.0);
    var flecks: f32 = noise2Z(q*95.0,2280.0);
    var wet: f32 = 1.0-smoothstep(0.0,0.11,p.y-bed.y);
    var rock: f32 = smoothstep(0.016,0.067,bed.w);
    var moss: f32 = smoothstep(0.38,0.73,patches*0.65+0.19*ridges+0.19*flecks);
    moss *= smoothstep(0.12,0.83,n.y)*(1.0-wet)*smoothstep(1.4,2.33,side);
    var duff: f32 = (1.0-rock)*smoothstep(1.64,2.7,side);
    var stone: vec3f = mix(vec3f(0.044,0.053,0.063),vec3f(0.247,0.213,0.17),sq(bed.z));
    stone *= (0.53+0.72*patches+0.47*flecks);
    var base: vec3f = mix(stone,vec3f(0.106,0.065,0.032)*(0.28+1.32*flecks),duff);
    base = mix(base,vec3f(0.112,0.149,0.047)*(0.56+0.76*uniforms.foliage)*(0.28+1.18*flecks),moss);
    var gn: vec3f = normalize(n+0.37*vec3f(ridges-0.5,0.0,flecks-0.5));
    var lit: f32 = dapple(p,sunDir);
    var ao: f32 = (0.37+0.63*sat(n.y))*(0.56+0.44*smoothstep(0.0,0.081,bed.w));
    var diffuse: vec3f = vec3f(0.52,0.56,0.55)*ao+vec3f(2.52,1.91,1.05)*sat(dot(gn,sunDir))*(0.075+lit)*(0.46+uniforms.warmth);
    var refl: vec3f = reflect(ray,gn);
    var spec: f32 = pow(sat(dot(refl,sunDir)),27.0);
    var sky: f32 = sq(1.0-sat(dot(gn,-ray)))*sat(refl.y);
    return base*diffuse*(1.0-0.45*wet)+vec3f(0.49,0.62,0.81)*sky*wet+vec3f(0.98,0.77,0.51)*spec*(0.066+lit)*(wet+0.11);
}

fn shadeCreekWater(p: vec3f, ray: vec3f, reflected: vec3f, sunDir: vec3f) -> vec3f {
    var wn: vec3f = slopeAt(p.xz,1);
    var bent: vec3f = refract(ray,wn,0.751);
    var deep: f32 = terrain(p,bent,1.35,0);
    var bed: vec3f = p+bent*min(1.35,deep);
    var floorColor: vec3f = shadeRavine(bed,bent,sunDir);
    var caustic: f32 = abs(noise2Z(bed.xz*6.0+wn.xz*3.81,144.0)-0.48);
    floorColor *= vec3f(0.92,0.776,0.51)*(1.0+0.85*exp(-caustic*22.0));
    floorColor = mix(vec3f(0.022,0.032,0.019),floorColor,exp(-min(deep,1.35)*(4.75-3.33*sat(uniforms.water))));
    var bounce: vec3f = reflect(ray,wn);
    bounce.y = max(0.02,bounce.y);
    bounce = normalize(bounce);
    var glint: f32 = pow(sat(dot(bounce,sunDir)),161.0)*(0.22+0.78*dapple(p,sunDir));
    var fres: f32 = 0.069+0.826*pow(1.0-sat(dot(wn,-ray)),4.28);
    return mix(floorColor,reflected,fres)+vec3f(2.5,2.1,1.56)*glint;
}

// Solve the rib curvature in the local frond frame. Invert the oblique
// leaflet pitch so the mask and venation track the very same pinna.
fn pinnae(pos: vec2f, kind: f32, width: f32) -> vec4f {
    var s: f32 = pos.x;
    var id: f32 = fract(kind);
    var y: f32 = pos.y;
    var side: f32 = 2.0*step(0.0,y)-1.0;
    var across: f32 = abs(y);
    var aa: f32 = clamp(width,0.00035,0.009);
    var midrib: f32 = 1.0-smoothstep(0.0011,0.0026+aa,across*(0.56+0.81*s));
    var count: f32 = 17.0+floor(id*11.0);
    var span: f32 = 0.113*pow(max(0.001,sin(3.14159*s)),0.57)*(1.09-0.56*s);
    var k: f32 = 0.48;
    if (kind > 1.0) { count = 13.0+floor(id*8.0); span *= 0.73; k = 0.71; }
    if (kind>2.0) {
        count = 44.0;
        span = (0.094+0.027*sin(25.0*s+id*11.0))*(1.0-s*s);
        k = 0.84;
    }
    if (across > span*1.25+aa && midrib <= 0.0) { return vec4f(0.0); }
    var u: f32 = (s-k*across-0.93*sq(across))*count+0.21*side+0.053*sin(s*94.0+id*47.0);
    var seed: f32 = hash21(vec2f(floor(u),floor(kind*317.0)+side));
    var reach: f32 = across/max(0.001,span*(0.68+0.41*seed));
    var rib: f32 = fract(u)-0.5;
    var halfWidth: f32 = (0.202+0.086*seed)*sqrt(sat(4.0*reach*(1.0-reach)));
    if (kind > 1.0 && kind < 2.0) { halfWidth *= 1.01; }
    var fall: f32 = 1.0-smoothstep(0.71,1.02,reach);
    var cut: f32 = max((abs(rib)-halfWidth)/count,(reach-1.0)*span);
    var blade: f32 = (1.0-smoothstep(-aa,aa,cut))*step(0.046,s)*fall;
    var vein: f32 = exp(-32.0*abs(rib))+0.44*sq(sin(46.0*reach+8.1*abs(rib)));
    if (kind>2.0) {
        var projected: f32 = smoothstep(0.137,0.691,width*count);
        blade = mix(blade,1.81*halfWidth*fall*smoothstep(0.0,0.051,s),projected);
        vein = mix(vein,0.317,projected);
        midrib = max(midrib,1.0-smoothstep(0.003,0.0043+aa,across*(0.55+0.73*s)));
    }
    var coverage: f32 = max(midrib,blade)*smoothstep(0.0,0.066,1.0-s);
    return vec4f(coverage,rib*side,seed,vein+midrib);
}

fn overlayBankFerns(eye: vec3f, ray: vec3f, scene: vec4f, t: f32, sunDir: vec3f) -> vec4f {
    var hit: vec4f = scene;
    var inv: vec3f = (2.0*step(vec3f(0.0),ray)-vec3f(1.0))/max(abs(ray),vec3f(0.0000001));
    var coord: vec2f = ray.xy/max(ray.z,0.001)/vec2f(0.04,0.05)+vec2f(64.0,32.0);
    var mask: vec4f = vec4f(4194303.0);
    if (coord.x>=0.0 && coord.x<128.0 && coord.y>=0.0 && coord.y<64.0 && ray.z>0.001) {
        mask = textureLoad(visibilityTex,vec2i(coord),0);
    }
    for (var blockId: i32 = 0; blockId < 4; blockId++) {
        var bits: u32 = u32(mask[blockId]);
        for (var member: i32 = 0; member < 22; member++) {
            if (bits==0u) { break; }
            var g: i32 = blockId*22+i32(bitcast<u32>(f32(bits & (~bits+1u)))>>23u)-127;
            bits = bits & (bits-1u);
            var leaves: u32 = 32767u;
            if (coord.x>=0.0 && coord.x<128.0 && coord.y>=0.0 && coord.y<64.0 && ray.z>0.001) {
                leaves = u32(textureLoad(visibilityTex,vec2i(coord)+vec2i(0,64*(1+g/4)),0)[g%4]);
            }
            if (leaves==0u) { continue; }
            var lo: vec4f = textureLoad(bowerTex,vec2i(0,g),0);
            var hi: vec4f = textureLoad(bowerTex,vec2i(1,g),0);
            var a: vec3f = (lo.xyz-eye)*inv;
            var b: vec3f = (hi.xyz-eye)*inv;
            var nearD: vec3f = min(a,b);
            var farD: vec3f = max(a,b);
            var start: f32 = max(0.0,max(nearD.x,max(nearD.y,nearD.z)));
            if (start >= hit.a || start > min(farD.x,min(farD.y,farD.z))) { continue; }
            for (var j: i32 = 0; j<15; j++) {
                if (leaves==0u) { break; }
                var i: i32 = i32(lo.w)+i32(bitcast<u32>(f32(leaves & (~leaves+1u)))>>23u)-127;
                leaves = leaves & (leaves-1u);
                var root: vec4f = textureLoad(frondsTex,vec2i(0,i),0);
                var bend: vec4f = textureLoad(frondsTex,vec2i(3,i),0);
                var normal: vec3f = bend.xyz;
                var spine: vec4f = textureLoad(frondsTex,vec2i(1,i),0);
                var across: vec4f = textureLoad(frondsTex,vec2i(2,i),0);
                var scale: f32 = 2.0*spine.w;
                var along: vec3f = spine.xyz;
                // Exact intersection with a drooping parabolic ribbon.
                // Anchor both ends and tilt the normal with its tangent.
                var offset: vec3f = (eye-root.xyz)/scale;
                var arch: f32 = bend.w;
                // A ray outside the projected width and bend cannot hit
                // either root of the arch.
                var lateral: vec3f = cross(ray,along);
                var sideSpan: f32 = 0.14*abs(dot(lateral,across.xyz));
                var extent: f32 = arch*dot(lateral,normal);
                if (abs(dot(lateral,offset)-0.5*extent)>sideSpan+0.5*abs(extent)+0.0001) { continue; }
                var z: f32 = dot(ray,normal);
                var b0: f32 = dot(ray,along);
                var x0: f32 = dot(offset,along);
                var qa: f32 = 4.0*arch*b0*b0;
                var qb: f32 = z+8.0*arch*x0*b0;
                var qc: f32 = dot(offset,normal)-arch*(1.0-4.0*x0*x0);
                var disc: f32 = qb*qb-4.0*qa*qc;
                if (disc<0.0) { continue; }
                var rootQ: f32 = -0.5*(qb+(2.0*step(0.0,qb)-1.0)*sqrt(disc));
                for (var side: i32 = 0; side<2; side++) {
                    var depth: f32 = 0.0;
                    if (side==0) {
                        if (abs(rootQ)<0.0000001) { continue; }
                        depth = scale*qc/rootQ;
                    } else {
                        if (abs(qa)<0.0000001) { continue; }
                        depth = scale*rootQ/qa;
                    }
                    if (depth<=0.16 || depth>=hit.a) { continue; }
                    var point: vec3f = eye+ray*depth;
                    var rel: vec3f = point-root.xyz;
                    var pos: vec2f = vec2f(dot(rel,spine.xyz),dot(rel,across.xyz))/scale+vec2f(0.5,0.0);
                    if (pos.x < 0.0 || pos.x > 1.0 || abs(pos.y) > 0.14) { continue; }
                    var leaf: vec4f = pinnae(pos,root.w,0.64*depth/(min(uniforms.resolution.y,uniforms.resolution.x*1.24)*scale*max(0.37,abs(dot(normal,ray)))));
                    if (leaf.x < 0.028) { continue; }
                    var n: vec3f = normalize(normal+across.xyz*leaf.y*1.17+spine.xyz*(pos.x-0.5)*(8.0*arch));
                    var lit: f32 = dapple(point,sunDir);
                    var glint: f32 = abs(dot(n,sunDir));
                    var spec: f32 = pow(max(0.0,dot(reflect(ray,n),sunDir)),28.0);
                    var base: f32 = 0.15+0.61*leaf.z+0.18*leaf.w;
                    var blade: vec3f = mix(vec3f(0.014,0.042,0.006),vec3f(0.121,0.314,0.036),sq(base));
                    var opening: f32 = smoothstep(0.0,0.72,pos.x);
                    var mottling: f32 = noise2(pos*vec2f(187.0,91.0)+vec2f(root.w*31.0));
                    var green: vec3f = blade*(0.32+0.58*glint)*(0.43+0.57*opening);
                    green += vec3f(0.542,0.435,0.088)*lit*glint*base*opening;
                    green += vec3f(0.14,0.17,0.22)*spec*(0.36+1.12*lit);
                    green *= 0.54+0.64*mottling+0.23*leaf.w;
                    green *= vec3f(0.85,0.731,0.86)*(0.52+0.74*sat(uniforms.foliage));
                    if (root.w>2.0) {
                        green *= vec3f(0.59,0.52,0.61);
                        green += vec3f(0.042,0.073,0.007)*lit*glint;
                    }
                    leaf.x *= 1.0-smoothstep(12.5,18.5,depth);
                    hit = vec4f(mix(hit.rgb,green,leaf.x),mix(hit.a,depth,smoothstep(0.0,0.77,leaf.x)));
                }
            }
        }
    }
    return hit;
}

fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.travel)*PERIOD_Z;
    var swayX: f32 = (sat(uniforms.drift)-0.5)*1.45+0.14*sin(t);
    var altY: f32 = 1.27+(sat(uniforms.altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3f(creekCenterX(zScroll)+swayX,altY,zScroll);
}
fn draw(uv: vec2f) -> vec4f {
    var res: vec2f = max(uniforms.resolution, vec2f(1.0));
    var film: vec2f = (uv - vec2f(0.5)) * res / min(res.y, res.x * 1.24);
    var t: f32 = fract(uniforms.time) * TAU;
    var zScroll: f32 = fract(uniforms.travel) * PERIOD_Z;

    var swayX: f32 = (sat(uniforms.drift) - 0.5) * 1.45 + 0.14 * sin(t);
    var eye: vec3f = camera();
    var lookAt: vec3f = vec3f(creekCenterX(zScroll + 14.0) + swayX * 0.25, 2.77 + (sat(uniforms.altitude) - 0.5) * 0.35, 16.0+zScroll);
    var fwd: vec3f = normalize(lookAt - eye);
    var right: vec3f = normalize(cross(vec3f(0.0, 1.0, 0.0), fwd));
    var up: vec3f = cross(fwd, right);
    var ray: vec3f = normalize(fwd * 1.084 + right * film.x + up * film.y);

    var sunDir: vec3f = normalize(vec3f(-0.34, 0.558, 0.79));

    var px: vec2i = vec2i(uv*vec2f(textureDimensions(groveTex,0)));
    var hit: vec4f = textureLoad(groveTex,px,0);
    if (hit.w<0.0 || hit.w>23.0) {
        var size: vec2i = vec2i(textureDimensions(bounceTex,0));
        var pos: vec2f = uv*vec2f(size)-vec2f(0.5);
        var f: vec2f = fract(pos);
        var ij: vec2i = vec2i(floor(pos));
        var acc: vec3f = vec3f(0.0);
        var total: f32 = 0.0;
        for (var i: i32 = 0; i<4; i++) {
            var cell: vec2i = vec2i(i%2,i/2);
            var sampleRay: vec4f = textureLoad(bounceTex,clamp(ij+cell,vec2i(0),size-vec2i(1)),0);
            if (sampleRay.w<0.0 || (sampleRay.w>0.0)!=(hit.w<0.0)) { continue; }
            var d: vec2f = abs(f-vec2f(cell));
            var slope: f32 = (sampleRay.w+min(hit.w,0.0))/(0.035+0.016*abs(hit.w));
            var weight: f32 = (1.0-d.x)*(1.0-d.y)/(1.0+slope*slope);
            acc += sampleRay.rgb*weight;
            total += weight;
        }
        var radiance: vec3f = (acc+0.0001*vec3f(0.062,0.081,0.071))/(total+0.0001);
        if (hit.w<0.0) {
            hit = vec4f(shadeCreekWater(eye-ray*hit.w,ray,radiance,sunDir),-hit.w);
        } else {
            hit = vec4f(mix(hit.rgb,radiance,smoothstep(23.0,33.4,hit.w)),min(hit.w,34.0));
        }
    }
    hit = overlayBankFerns(eye,ray,hit,t,sunDir);
    var col: vec3f = applyForestAtmosphere(uv,eye,ray,hit.rgb,hit.a,t,sunDir);
    return vec4f(max(col,vec3f(0.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
