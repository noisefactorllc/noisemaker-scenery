// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    palette: f32,
    light: f32,
    inclination: f32,
    precession: f32,
    corona: f32,
    incense: f32,
    polish: f32,
    dust: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var sceneTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn rnd(j: f32) -> f32 {
    return hashCell(vec2f(j,87.0));
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(p: vec2f) -> f32 {
    var q: vec2f = p;
    var a: f32 = 0.52;
    var h: f32 = 0.0;
    for (var i: i32 = 0; i<5; i++) {
        h += a*noise2(q);
        q = vec2f(1.72*q.x-1.13*q.y,1.13*q.x+1.72*q.y)+vec2f(3.75);
        a *= 0.5;
    }
    return h;
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn box(p: vec2f, h: vec2f) -> f32 {
    var q: vec2f = abs(p)-h;
    return min(max(q.x,q.y),0.0)+length(max(q,vec2f(0.0)));
}

fn ink(d: f32, aa: f32) -> f32 {
    return 1.0-smoothstep(-aa,aa,d);
}

fn glow(r: f32, s: f32) -> f32 {
    return 1.0/(1.0+sq(r/s));
}

fn scaleView() -> f32 {
    return max(1.0/uniforms.resolution.y,1.12/uniforms.resolution.x);
}

fn view(pixel: vec2f) -> vec2f {
    return (pixel-0.5*uniforms.resolution)*scaleView();
}

fn film(c: vec3f) -> vec3f {
    var x: vec3f = max(c,vec3f(0.0));
    var mapped: vec3f = x*(x*2.51+vec3f(0.03))/(x*(2.43*x+vec3f(0.59))+vec3f(0.14));
    return sqrt(clamp(mapped,vec3f(0.0),vec3f(1.0)));
}

fn sampleScene(pixel: vec2f) -> vec3f {
    var size: vec2i = vec2i(textureDimensions(sceneTex,0));
    var q: vec2f = pixel*vec2f(size)/uniforms.resolution-vec2f(0.5);
    var f: vec2f = fract(q);
    var i: vec2i = clamp(vec2i(floor(q)),vec2i(0),size-vec2i(1));
    var j: vec2i = clamp(vec2i(floor(q))+vec2i(1),vec2i(0),size-vec2i(1));
    return mix(mix(textureLoad(sceneTex,i,0).rgb,textureLoad(sceneTex,vec2i(j.x,i.y),0).rgb,f.x),
               mix(textureLoad(sceneTex,vec2i(i.x,j.y),0).rgb,textureLoad(sceneTex,j,0).rgb,f.x),f.y);
}

// The rose window is on the far wall. Turn the camera up slightly
// so the verticals converge as the eye moves down the aisle.
fn eyePoint() -> vec3f {
    return vec3f(0.35*(uniforms.travel-0.5),-0.087+0.134*(uniforms.altitude-0.5),1.0-0.96/(0.82+0.31*uniforms.approach));
}

fn pitch() -> vec2f {
    return unit(0.096+0.014*(uniforms.altitude-0.5));
}

fn nave(pixel: vec2f) -> vec2f {
    var s: vec2f = view(pixel);
    var cs: vec2f = pitch();
    var eye: vec3f = eyePoint();
    var ray: vec2f = vec2f(s.x,cs.x*s.y+0.96*cs.y)/max(0.08,0.96*cs.x-cs.y*s.y);
    return eye.xy+ray*(1.0-eye.z);
}
// Project a reflected world point back into the lit nave buffer.
fn project(pt: vec3f, eye: vec3f) -> vec2f {
    var v: vec3f = pt-eye;
    var cs: vec2f = pitch();
    var s: vec2f = vec2f(v.x,cs.x*v.y-cs.y*v.z)/max(0.001,dot(v.yz,cs.yx));
    return 0.5*uniforms.resolution+0.96*s/scaleView();
}

// A hit carries world depth, section radius, face orientation and coverage.
// Fold heights below the pavement across it. The reflected ray can then
// meet the very same stone as the direct ray, including the plinth.
fn drum(hit: vec4f, chord: vec3f, rise: vec2f, band: vec2f, radius: f32, aa: f32) -> vec4f {
    if (chord.y>radius+aa) { return hit; }
    var halfSpan: f32 = sqrt(max(0.0,sq(radius)-sq(chord.y)))*chord.z;
    var front: f32 = chord.x-halfSpan;
    if (front>=hit.x) { return hit; }
    var y: f32 = rise.x+rise.y*front;
    var h: f32 = abs(y);
    var dy: f32 = sign(y)*rise.y;
    var cap: f32 = 0.0;
    if (h<band.x || h>band.y) {
        // The ray can still strike the annular ledge from above or below.
        if (abs(dy)<0.000001) { return hit; }
        var shift: f32 = (clamp(h,band.x,band.y)-h)/dy;
        if (shift<0.0 || shift>2.0*halfSpan || front+shift>=hit.x) { return hit; }
        front += shift;
        cap = -sign(dy);
    }
    return vec4f(front,radius,cap,ink(chord.y-radius,aa));
}

// A transverse arch is a pointed annulus extruded along the aisle.
// If the front is open, intersect its circular soffit or outer curve.
fn vault(hit: vec4f, eye: vec3f, ray: vec3f, bayZ: f32, aa: f32) -> vec4f {
    var nearZ: f32 = bayZ-0.039;
    if (nearZ>=hit.x) { return hit; }
    var wall: vec2f = eye.xy+ray.xy*(nearZ-eye.z);
    // The two inside curves meet at a cusp. Solve each half when the
    // ray crosses the centre line within the thickness of the arch.
    var v: vec2f = vec2f(abs(wall.x)+0.11,wall.y-0.226);
    if (v.y+max(0.0,0.078*ray.y)< -aa) { return hit; }
    var d: f32 = length(v)-0.494;
    if (abs(d)<0.042 && v.y>=0.0) {
        return vec4f(nearZ,-0.494,0.0,1.0);
    }
    var outer: f32 = sign(d);
    var radius: f32 = 0.494+0.042*outer;
    var k: f32 = dot(ray.xy,ray.xy);
    if (k<1e-7) { return hit; }
    var endX: f32 = wall.x+ray.x*0.078;
    var side: f32 = 2.0*step(0.0,wall.x)-1.0;
    for (var i: i32 = 0; i<2; i++) {
        var center: vec2f = vec2f(side*wall.x+0.11,v.y);
        var b: f32 = center.x*side*ray.x+center.y*ray.y;
        var delta: f32 = b*b-k*(dot(center,center)-radius*radius);
        if (delta>0.0) {
            var dz: f32 = (-b-outer*sqrt(delta))/k;
            if (dz>=0.0 && dz<=0.078 && nearZ+dz<hit.x && v.y+ray.y*dz>=0.0 && side*(wall.x+ray.x*dz)>=0.0) {
                return vec4f(nearZ+dz,-radius,outer,ink(dz-0.078,aa));
            }
        }
        if (side*endX>=0.0) { break; }
        side = -side;
    }
    return hit;
}

fn bayHit(eye: vec3f, ray: vec3f, bayZ: f32, aa: f32) -> vec4f {
    var hit: vec4f = vec4f(2.0,0.0,0.0,0.0);
    var atBay: vec2f = eye.xy+ray.xy*(bayZ-eye.z);
    var x: f32 = abs(atBay.x)-0.384;
    var inv: f32 = inverseSqrt(1.0+ray.x*ray.x);
    var across: f32 = abs(x)*inv;
    if (across<0.067+aa) {
        var mid: f32 = bayZ-x*sign(atBay.x)*ray.x*inv*inv;
        var chord: vec3f = vec3f(mid,across,inv);
        var rise: vec2f = vec2f(eye.y+0.209-eye.z*ray.y,ray.y);
        hit = drum(hit,chord,rise,vec2f(0.0,0.017),0.067,aa);
        hit = drum(hit,chord,rise,vec2f(0.017,0.031),0.057,aa);
        hit = drum(hit,chord,rise,vec2f(0.031,0.044),0.049,aa);
        hit = drum(hit,chord,rise,vec2f(0.044,0.376),0.042,aa);
        hit = drum(hit,chord,rise,vec2f(0.376,0.389),0.048,aa);
        hit = drum(hit,chord,rise,vec2f(0.389,0.423),0.058,aa);
        hit = drum(hit,chord,rise,vec2f(0.423,0.438),0.066,aa);
    }
    if (abs(atBay.y+0.209)>0.394 && x<0.13) {
        var halfSpace: f32 = sign(atBay.y+0.209);
        var origin: vec3f = vec3f(eye.x,halfSpace*(eye.y+0.209)-0.209,eye.z);
        hit = vault(hit,origin,vec3f(ray.x,halfSpace*ray.y,1.0),bayZ,aa);
    }
    return hit;
}

fn chainAngle(t: f32, side: f32) -> f32 {
    return 0.074*sin(2.0*t+0.45*side)+0.016*sin(4.0*t-0.32*side);
}

fn suspensionPoint(t: f32, side: f32) -> vec2f {
    var swing: f32 = chainAngle(t,side);
    return 0.58*(vec2f(0.484*side,0.781)+0.806*vec2f(sin(swing),-cos(swing)));
}

// Cut the flutes, stone courses and gilt bands in local surface
// coordinates. Their silhouettes and highlights move at different rates.
fn masonry(hit: vec4f, at: vec3f, ray: vec3f, bayZ: f32, t: f32, aa: f32) -> vec3f {
    var side: f32 = sign(at.x);
    var h: f32 = abs(at.y+0.209);
    var radial: vec2f = vec2f(abs(at.x)-0.384,at.z-bayZ);
    var phi: f32 = atan2(radial.x,-radial.y+1e-7);
    var normal: vec3f = vec3f(0.0);
    var flute: f32 = 0.0;
    var joint: f32 = 0.0;
    var trim: f32 = 0.0;
    var occ: f32 = 1.0;
    var uv: vec2f = vec2f(0.042*phi,h);
    if (hit.y>0.0) {
        var top: f32 = hit.z;
        var f: f32 = phi*24.0;
        var facing: f32 = abs(cos(phi)-side*ray.x*sin(phi))*inverseSqrt(1.0+sq(ray.x));
        var resolved: f32 = smoothstep(1.5*aa,6.0*aa,0.011*facing);
        flute = (0.5+0.5*cos(f))*resolved;
        var bend: f32 = 0.34*sin(f)*resolved;
        joint = abs(fract(0.5+(h-0.044)*24.0964)-0.5)/24.0964;
        if (h<0.044 || h>0.376) {
            var band: f32 = min(abs(h-0.017),abs(h-0.031));
            band = min(band,min(abs(h-0.388),abs(h-0.423)));
            var lip: f32 = min(abs(h-0.436),abs(h-0.378));
            var fillet: f32 = min(abs(band-0.0023),lip);
            var arc: f32 = abs(fract(phi*5.092958)-0.5);
            var leaf: f32 = length(vec2f(arc*0.014,h-0.406))-0.0062;
            var bead: f32 = length(vec2f(0.009*arc,h-0.398))-0.0025;
            trim = glow(fillet,0.00124)+0.65*glow(leaf,0.00108)+0.63*glow(bead,0.001);
            flute *= 0.32;
            joint = band;
            bend = 0.18*sin(32.0*phi)*glow(h-0.406,0.016);
            var tip: f32 = length(vec2f(0.019*arc,0.43*(h-0.406)))-0.006;
            trim += 0.43*glow(tip,0.00074)+0.23*glow(bead-0.007,0.00071);
            occ *= 1.0-0.42*glow(leaf+0.0018,0.0011);
        }
        if (top==0.0) {
            normal = vec3f(side*sin(phi+bend),0.0,-cos(phi+bend));
        } else {
            normal = vec3f(0.0,top,0.0);
            uv = radial;
            joint = abs(hit.y-length(radial));
            flute = 0.0;
            trim = 0.53*glow(joint-0.0019,0.0011);
        }
        occ *= (0.43+0.57*smoothstep(0.0,0.048,h))*(1.0-0.52*glow(h-0.372,0.014));
    } else {
        var v: vec2f = vec2f(abs(at.x)+0.11,h-0.435);
        var theta: f32 = atan2(v.y,v.x);
        var offset: f32 = length(v)-0.494;
        if (hit.z==0.0) {
            var roll: f32 = offset*474.0;
            var slope: f32 = 0.38*sin(roll);
            normal = normalize(vec3f(side*cos(theta)*slope,sin(theta)*slope,-1.0));
            flute = 0.5+0.5*cos(roll);
        } else {
            normal = vec3f(side*cos(theta),sin(theta),0.0)*hit.z;
            offset = at.z-bayZ;
            flute = 0.5+0.5*cos(469.0*offset);
            occ = 0.61;
        }
        joint = abs(fract(theta*13.0+0.5)-0.5)*0.038;
        trim = 0.64*glow(abs(offset)-0.033,0.0013)+0.15*glow(offset,0.001);
        uv = vec2f(0.49*theta,offset);
    }
    var eyeDir: vec3f = normalize(vec3f(-ray.x,-ray.y*sign(at.y+0.209),-1.0));
    var towardRose: vec3f = normalize(vec3f(-at.x,0.312-h,1.0-at.z));
    var edge: f32 = sq(1.0-clamp(dot(eyeDir,normal),0.0,1.0));
    var moon: f32 = max(0.0,dot(towardRose,normal));
    var flame: f32 = max(0.0,dot(normal,normalize(vec3f(-0.154*side,0.094-h,-0.097))));
    var gilding: f32 = pow(max(0.0,dot(normal,normalize(eyeDir+towardRose))),18.0);
    var vein: f32 = noise2(uv*vec2f(135.0,68.0)+vec2f(73.0*bayZ));
    var marble: f32 = 0.68+0.21*vein+0.19*noise2(uv*449.0+vec2f(vein));
    var wash: f32 = 0.5+0.5*cos(23.0*h-7.0*bayZ+side*2.0*t+sin(36.0*uv.x));
    var sky: vec3f = mix(vec3f(0.109,0.037,0.054),vec3f(0.033,0.102,0.223),0.38+0.62*wash);
    var flameColor: vec3f = vec3f(0.176,0.067,0.018)*glow(h-0.083,0.119);
    var c: vec3f = vec3f(0.008,0.012,0.024)*(1.18-0.51*flute);
    c += sky*(0.13+0.87*uniforms.light)*(0.86*moon+0.16*edge+0.21*gilding);
    c += flameColor*sq(flame)*(0.35+0.36*wash);
    c *= marble*(1.0-0.28*flute)*(0.52+0.48*smoothstep(0.0,0.0015,joint));
    // A hanging lamp throws a warm, moving reflection across the fluting.
    var bob: vec2f = suspensionPoint(t,side);
    var delta: vec3f = vec3f(bob.x-at.x,bob.y+0.209-h,0.573-at.z);
    var lamp: vec3f = normalize(delta);
    var lit: f32 = max(0.0,dot(normal,lamp));
    var spec: f32 = max(0.0,dot(reflect(-lamp,normal),eyeDir));
    var heat: f32 = (0.7+0.24*sin(6.0*t-1.3*side)+0.09*sin(17.0*t+side))/(1.0+66.0*dot(delta,delta));
    c += vec3f(0.249,0.083,0.021)*heat*lit*(0.43*marble+1.13*pow(spec,14.0));
    c += vec3f(0.42,0.199,0.043)*trim*(0.31+0.33*flame+0.78*moon+1.82*gilding);
    c += vec3f(0.31,0.413,0.591)*gilding*(0.1+0.19*uniforms.light);
    return c*occ+vec3f(0.009,0.014,0.029)*uniforms.incense*bayZ;
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn brass(s: f32) -> vec3f {
    var f: f32 = clamp(s,0.0,1.0);
    return vec3f(0.013,0.007,0.004)+vec3f(0.41,0.198,0.061)*sq(f)+vec3f(1.75,1.1,0.49)*sq(sq(sq(f)));
}
// Suspended censers in the side aisles. Sweep the smoke away from
// the brass as the bowls slow and reverse at the top of each swing.
fn thurible(base: vec3f, p: vec2f, t: f32, a: f32, side: f32) -> vec3f {
    var phase: f32 = 2.0*t+0.45*side;
    var swing: f32 = chainAngle(t,side);
    var center: vec2f = suspensionPoint(t,side)/0.58;
    var q: vec2f = p-center;
    if (abs(q.x)>0.192 || q.y< -0.116) { return base; }
    var c: vec3f = base;
    var heat: f32 = 0.61+0.34*sin(6.0*t-1.3*side)+0.11*sin(17.0*t+side);
    if (q.y>0.021 && q.y<0.511) {
        var height: f32 = q.y-0.025;
        var v: vec2f = vec2f(q.x+0.11*sin(swing)-0.11*sin(0.084*sin(phase-4.0*height)),q.y);
        var plume: f32 = v.x+height*(0.19*cos(phase-3.0*height)+0.088*sin(22.0*height-4.0*t));
        var z: f32 = plume/(0.024+0.29*height);
        var fog: f32 = noise2(vec2f(2.14*z+side,15.0*height)+0.62*unit(t*3.0));
        var trail: f32 = glow(z+0.74*(fog-0.5),0.286)*fog;
        trail *= smoothstep(0.0,0.021,height)*(1.0-smoothstep(0.11,0.436,height));
        c += vec3f(0.159,0.208,0.362)*trail*uniforms.incense*ink(abs(q.x)-0.126,0.05);
    }
    var v: vec2f = spin(q,-swing);
    var x: f32 = abs(v.x);
    var h: f32 = v.y;
    var chain: f32 = abs(x-0.002*sin(564.0*h+2.0*t));
    var sling: f32 = abs(x-0.031+0.31*h);
    var thread: f32 = min(max(chain-0.00158,abs(h-0.451)-0.359),max(sling-0.0012,abs(h-0.051)-0.049));
    var finial: f32 = length(v-vec2f(0.0,0.099))-0.0064;
    var shine: f32 = 0.57+0.28*cos(508.0*h+2.0*t+side);
    c = mix(c,brass(shine),ink(min(thread,finial),a));
    var bowl: f32 = length(v*vec2f(0.91,0.84))-0.028;
    var lip: f32 = max(x-0.039,abs(h)-0.004);
    var spire: f32 = max(x+0.54*h-0.024,-h);
    var point: f32 = length(v+vec2f(0.0,0.034))-0.007;
    var shell: f32 = min(min(min(bowl,lip),spire),point);
    var flutes: f32 = sq(sin(351.0*v.x+1.91*sin(126.0*h)));
    var lit: f32 = 0.236+0.324*flutes+0.27*glow(v.x+0.008,0.004)+0.35*glow(shell+0.002,0.002);
    var alloy: vec3f = brass(lit);
    var lattice: f32 = abs(sin(312.0*v.x)-cos(297.0*h));
    var wick: f32 = ink(lattice-0.33,0.168)*ink(abs(h-0.012)-0.009,a);
    alloy += vec3f(3.67,1.27,0.177)*wick*heat;
    c = mix(c,alloy,ink(shell,a));
    var halo: f32 = glow(length(q-vec2f(0.0,0.014)),0.031)*ink(length(q)-0.074,0.036);
    return c+vec3f(0.59,0.19,0.017)*halo*heat;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = nave(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var a: f32 = scaleView();
    var c: vec3f = textureLoad(sceneTex,vec2i(pixel),0).rgb;
    var eye: vec3f = eyePoint();
    var ray: vec3f = vec3f((p-eye.xy)/(1.0-eye.z),1.0);
    var wallZ: f32 = 1.0;
    if (abs(p.x)>0.547) { wallZ = eye.z+(sign(p.x)*0.547-eye.x)/ray.x; }
    var z: f32 = eye.z+(eye.y+0.209)/max(0.0001,-ray.y);
    var floorPoint: vec2f = vec2f(eye.x+ray.x*(z-eye.z),z);
    var bayZ: f32 = 0.0;
    var filterWidth: f32 = 0.0;
    var hit: vec4f = vec4f(2.0,0.0,0.0,0.0);
    // Piers never overlap along the nave axis. Stop at the first bay
    // that occludes the stained glass or its reflection.
    for (var i: i32 = 0; i<5; i++) {
        var row: f32 = 0.211+0.181*f32(i);
        if (row-0.067>wallZ) { break; }
        var aa: f32 = max(0.00004,a*(row-eye.z));
        var test: vec4f = bayHit(eye,ray,row,aa);
        if (test.x>eye.z && test.x<wallZ && test.w>0.0) {
            hit = test;
            bayZ = row;
            filterWidth = aa;
            break;
        }
    }
    var solidZ: f32 = min(hit.x,wallZ);
    var at: vec3f = eye+ray*(solidZ-eye.z);
    var stone: vec3f = vec3f(0.0);
    if (hit.w>0.0) { stone = masonry(hit,at,ray,bayZ,t,filterWidth); }
    if (z<solidZ) {
        var y: f32 = -at.y-0.209;
        var slab: vec2f = floorPoint*vec2f(7.0,11.0);
        var uv: vec2f = fract(slab)-vec2f(0.5);
        var joint: f32 = 0.5-max(abs(uv.x),abs(uv.y));
        var n: f32 = fbm(slab*vec2f(2.0,3.2));
        var marble: f32 = sq(sq(sin(n*13.0+slab.y)));
        var check: f32 = hashCell(floor(slab));
        var blur: f32 = (0.73+0.55*marble)*(1.19-uniforms.polish)*(0.39+0.87*smoothstep(0.0,0.25,y));
        var virtualPoint: vec3f = vec3f(at.x,-0.209+y,at.z);
        var q: vec2f = project(virtualPoint,eye);
        var smear: vec2f = vec2f(3.7*(n-0.5),23.0*(marble-0.29))*blur;
        var mirror: vec3f = 0.56*sampleScene(q+smear);
        mirror += 0.22*sampleScene(q+smear+vec2f(0.0,14.0*blur));
        mirror += 0.22*sampleScene(q+smear-vec2f(0.0,14.0*blur));
        mirror = mix(mirror,stone,hit.w);
        c = vec3f(0.019,0.024,0.036)*(0.23+check)*(0.38+0.71*n+0.19*marble)+mirror*(0.139+0.33*uniforms.polish);
        // Project broken pools of ruby and cobalt through the marble
        // joints in perspective. The glass and sun move at separate rates.
        var sun: vec2f = vec2f(0.243*sin(t+0.87),0.14*cos(t));
        var floorUV: vec2f = vec2f(floorPoint.x*0.91,(z-0.52)*0.591)-sun;
        floorUV.x -= 0.31*floorUV.y;
        var rho: f32 = length(floorUV);
        var az: f32 = atan2(floorUV.y,floorUV.x+1e-7);
        var rose: f32 = sin(8.0*az-2.0*t+0.39*sin(4.0*t));
        var pane: f32 = smoothstep(0.19,0.6,abs(rose))*glow(rho-0.193-0.048*sq(rose),0.058);
        var bevel: f32 = glow(rho-0.342,0.012)*sq(cos(24.0*az-3.0*t));
        var glass: vec3f = mix(vec3f(0.279,0.027,0.011),vec3f(0.011,0.093,0.364),smoothstep(-0.47,0.47,rose));
        c += glass*(0.19+0.76*uniforms.light)*smoothstep(0.0,0.059,y)*(0.17+0.92*n)*(pane+bevel);
        c *= 0.22+0.78*smoothstep(0.003,0.024,joint);
        c += vec3f(0.036,0.031,0.026)*glow(joint-0.021,0.004);
        // The cylindrical foot meets the marble at its own distance.
        var row: f32 = clamp(floor((z-0.211)/0.181+0.5),0.0,4.0);
        var foot: vec2f = vec2f(abs(floorPoint.x)-0.384,z-0.211-0.181*row);
        var contact: f32 = max(0.0,length(foot)-0.067);
        var spill: vec2f = normalize(vec2f(0.384,-1.0+0.181*row));
        var shadow: vec2f = foot-spill*clamp(dot(foot,spill),0.0,0.207);
        var umbra: f32 = ink(length(shadow)-0.058,0.045)*glow(length(foot),0.143);
        c *= 1.0-0.77*glow(contact,0.023)-0.21*umbra;
    } else {
        c = mix(c,stone,hit.w);
    }
    // Project each votive stand from its position on the marble. Fold its
    // light across that same contact point and respect foreground stone.
    for (var j: i32 = 0; j<9; j++) {
        var k: f32 = f32(j);
        var r: f32 = rnd(k);
        // The censers hang from the middle arch, between rows of candles.
        if (j==5 && solidZ>0.573) {
            var suspension: vec2f = eye.xy+ray.xy*(0.573-eye.z);
            var bowlPos: vec2f = vec2f(suspension.x,abs(suspension.y+0.209)-0.209);
            var brasswork: vec3f = thurible(c,bowlPos/0.58,t,a*(0.573-eye.z)/0.58,sign(suspension.x));
            var amount: f32 = mix(0.071+0.23*uniforms.polish,1.0,step(-0.209,suspension.y));
            c = mix(c,brasswork,amount);
        }
        var standZ: f32 = 0.963-0.091*k;
        if (standZ>=solidZ || standZ<eye.z) { continue; }
        var depth: f32 = standZ-eye.z;
        var pos: vec2f = eye.xy+ray.xy*depth;
        var q: vec2f = vec2f(abs(pos.x)-0.259-0.023*r,pos.y+0.209);
        if (abs(q.x)>0.085) { continue; }
        var aa: f32 = a*depth;
        var under: vec3f = c;
        var reflected: f32 = step(q.y,0.0);
        q.y = abs(q.y);
        var h: f32 = 0.052+0.048*r;
        var phase: f32 = 13.0*t+17.4*r+2.3*sign(pos.x);
        var stir: f32 = sin(phase)+0.49*sin(19.0*t-6.7*r);
        var flame: f32 = h+0.006+0.0027*stir;
        var bowl: f32 = h-0.017;
        var width: f32 = 0.00158+0.0109*glow(q.y,0.0038)+0.0078*glow(q.y-bowl,0.0036)+0.0038*glow(q.y-0.018,0.004);
        var stand: f32 = max(abs(q.x)-width,max(q.y-bowl,-q.y));
        var wick: f32 = box(q-vec2f(0.0,h-0.009),vec2f(0.0025,0.009));
        var polishLine: f32 = glow(q.x-0.42*width,width*0.23);
        var candlestick: vec3f = vec3f(0.012,0.009,0.006)+vec3f(0.337,0.141,0.051)*polishLine*(0.43+0.36*sin(q.y*673.0));
        c = mix(c,candlestick,ink(stand,aa));
        c = mix(c,vec3f(0.41,0.214,0.094)*(0.42+0.38*glow(q.x,0.002)),ink(wick,aa));
        var height: f32 = q.y-flame;
        var flick: f32 = 0.0023*stir+0.002*sin(t*4.0+1.6*k)+0.001*sin(356.0*height-16.0*t);
        var bend: f32 = smoothstep(-0.006,0.019,height)*flick;
        var widthF: f32 = 0.41+0.55*smoothstep(0.0,0.022,height);
        var d: f32 = length(vec2f(q.x-bend,height*widthF));
        var core: f32 = ink(d-0.0026,0.00184);
        c += vec3f(1.53,0.361,0.046)*core;
        c += vec3f(0.082,0.197,0.46)*glow(length(vec2f(q.x,height+0.005)),0.00146);
        var flicker: f32 = 0.74+0.17*stir+0.079*sin(18.0*t+123.0*r);
        c += vec3f(2.96,1.33,0.31)*flicker*(glow(d,0.00198)+0.0031*glow(d,0.013))*ink(d-0.06,0.027);
        c += vec3f(0.113,0.044,0.008)*glow(length(vec2f(q.x+0.58*flick,0.103*(q.y+h))),0.003)*flicker;
        c = mix(c,under,reflected*(0.94-0.19*uniforms.polish));
    }
    for (var i: i32 = 0; i<6; i++) {
        var l: f32 = f32(i);
        var u: vec2f = (p+vec2f(0.11*l*uniforms.travel,0.0))*(6.0+2.0*l)+vec2f(0.0,-5.0*fract(uniforms.time))+0.61*unit(t*2.0+l);
        u.x += 0.33*sin(6.7*p.y+3.0*t+l);
        var id: vec2f = floor(u);
        var r: f32 = hashCell(vec2f(id.x+15.0*l,5.0*fract(id.y/5.0)+0.1));
        var d: f32 = length(fract(u)-vec2f(0.5+0.29*sin(r*17.0),0.5+0.28*cos(71.0*r)));
        var sparkle: f32 = sq(0.5+0.49*cos(5.0*t+39.0*r));
        var bokeh: f32 = 0.005+0.018*sq(l*0.2);
        var fleck: vec3f = mix(vec3f(0.18,0.64,0.91),vec3f(1.56,1.02,0.53),smoothstep(0.09,0.79,r));
        c += fleck*sq(r)*uniforms.dust*glow(d,bokeh)*ink(d-0.14,0.05)*(0.38+1.38*sparkle);
    }
    return vec4f(film(c*1.12),1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
