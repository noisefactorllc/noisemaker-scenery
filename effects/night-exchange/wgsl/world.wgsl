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
    energy: f32,
    transit: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;
@group(0) @binding(3) var solarTex: texture_2d<f32>;
@group(0) @binding(4) var landTex: texture_2d<f32>;
@group(0) @binding(5) var binsTex: texture_2d<f32>;
@group(0) @binding(6) var cloudTex: texture_2d<f32>;
@group(0) @binding(7) var mirrorTex: texture_2d<f32>;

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
    return vec3f(-0.437+0.73*(uniforms.travel-0.5),1.219+0.581*(uniforms.altitude-0.5),-1.39+2.31*(uniforms.approach-0.5));
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var tall: f32 = 1.0-smoothstep(0.641,1.47,uniforms.resolution.x/uniforms.resolution.y);
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.327);
    film = turn(film,0.013*sin(t));
    var yz: vec2f = turn(vec2f(film.y,0.973-0.127*tall),-0.149+0.061*(uniforms.altitude-0.5)+0.013*sin(t));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.079*(uniforms.travel-0.5)-0.071+0.27*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn reciprocal(d: vec3f) -> vec3f {
    return (2.0*step(vec3f(0.0),d)-vec3f(1.0))/max(abs(d),vec3f(0.000001));
}
fn clipSlabs(o: vec3f, d: vec3f, ext: vec3f, span: vec2f) -> vec2f {
    var inv: vec3f = reciprocal(d);
    var a: vec3f = (-ext-o)*inv;
    var b: vec3f = (ext-o)*inv;
    var enter: vec3f = min(a,b);
    var leave: vec3f = max(a,b);
    return vec2f(max(max(enter.x,enter.y),max(enter.z,span.x)),min(min(leave.x,leave.y),min(leave.z,span.y)));
}

fn trace(eye: vec3f, ray: vec3f, row: i32, start: f32, limit: f32, sunCell: vec2i) -> vec3f {
    var best: vec3f = vec3f(limit,-1.0,0.0);
    var dir: vec3f = ray;
    var slope: vec2f = dir.xy/max(vec2f(0.000001),abs(dir.xy)+vec2f(max(dir.z,0.0)));
    var cell: vec2i = clamp(vec2i((slope+vec2f(1.0))*vec2f(48.0,32.0)),vec2i(0),vec2i(95,63));
    if (row == 128) { cell = sunCell; }
    for (var g: i32 = 0; g<9; g++) {
        var bits: vec4f = textureLoad(binsTex,cell+vec2i(96*g,row),0);
        if (dir.z<=0.0 && row<128) { bits = vec4f(16777215.0); }
        if (dot(bits,vec4f(1.0))<0.5) { continue; }
        for (var lane: i32 = 0; lane<4; lane++) {
            var mask: u32 = u32(bits[lane]);
            for (var j: i32 = 0; j<24; j++) {
                if (mask==0u) { break; }
                var first: u32 = mask & (~mask+1u);
                mask = mask & (mask-1u);
                var i: i32 = 96*g+24*lane+i32(bitcast<u32>(f32(first))>>23u)-127;
                var center: vec4f = textureLoad(boundsTex,vec2i(0,i),0);
                var rel: vec3f = eye-center.xyz;
                var box: vec3f = textureLoad(boundsTex,vec2i(1,i),0).xyz;
                var test: vec2f = clipSlabs(rel,ray,box,vec2f(start,best.x));
                if (test.y<=test.x) { continue; }
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var o: vec3f = vec3f(dot(rel,u.xyz),dot(rel,v.xyz),dot(rel,w.xyz));
                var d: vec3f = vec3f(dot(ray,u.xyz),dot(ray,v.xyz),dot(ray,w.xyz));
                var slab: vec2f = clipSlabs(o,d,vec3f(u.w,v.w,w.w),vec2f(-1000.0,1000.0));
                if (center.w==18.0) {
                    // Plate and hot-driven rivets share the same local frame.
                    slab = clipSlabs(o,d,vec3f(u.w,v.w,0.414),vec2f(-1000.0,1000.0));
                    if (d.z>0.00001) {
                        var atPlate: f32 = (-0.411-o.z)/d.z;
                        var face: vec2f = o.xy+d.xy*atPlate;
                        var base: f32 = floor(face.y/0.237+0.5)*0.237;
                        var col: f32 = 2.0*step(0.0,face.x)-1.0;
                        for (var j0: i32 = 0; j0<2; j0++) {
                            var x: f32 = col*(0.392-f32(j0)*0.113);
                            var delta: vec3f = o-vec3f(x,base,-0.411);
                            var mid: f32 = -dot(delta,d)/dot(d,d);
                            var radial: vec3f = delta+d*mid;
                            var gap: f32 = 0.001936-dot(radial,radial);
                            if (gap<0.0 || abs(base)>3.13) { continue; }
                            var dt: f32 = sqrt(gap/dot(d,d));
                            if (mid-dt>start && mid-dt<slab.x) { slab = vec2f(mid-dt,mid+dt); }
                        }
                    }
                }
                if (center.w==16.0) {
                    var aa: f32 = dot(d.xz,d.xz);
                    var mid: f32 = -dot(o.xz,d.xz)/max(0.0000001,aa);
                    var radial: vec2f = o.xz+mid*d.xz;
                    var gap: f32 = u.w*u.w-dot(radial,radial);
                    if (gap<=0.0) { continue; }
                    var dt: f32 = sqrt(gap/max(0.0000001,aa));
                    slab = vec2f(max(mid-dt,slab.x),min(mid+dt,slab.y));
                }
                if (center.w==15.0 && slab.x<slab.y && slab.x<best.x) {
                    // Cut away the deep channels on both sides of the web.
                    var web: vec2f = clipSlabs(o,d,vec3f(u.w*0.29,v.w,w.w),vec2f(-1000.0,1000.0));
                    var flange: vec2f = clipSlabs(o-vec3f(0.0,0.0,w.w*0.879),d,vec3f(u.w,v.w,w.w*0.121),vec2f(-1000.0,1000.0));
                    var rear: vec2f = clipSlabs(o+vec3f(0.0,0.0,w.w*0.879),d,vec3f(u.w,v.w,w.w*0.121),vec2f(-1000.0,1000.0));
                    slab = vec2f(1000.0);
                    if (web.x>start && web.x<web.y) { slab = web; }
                    if (flange.x>start && flange.x<min(flange.y,slab.x)) { slab = flange; }
                    if (rear.x>start && rear.x<min(rear.y,slab.x)) { slab = rear; }
                }
                if (slab.x>start && slab.x<min(slab.y,best.x)) {
                    best = vec3f(slab.x,f32(i),slab.y-slab.x);
                }
            }
        }
    }
    return best;
}
fn sun() -> vec3f { return normalize(vec3f(-0.42,0.28,1.0)); }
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
fn horizon(eye: vec3f, ray: vec3f, t: f32) -> vec3f {
    var slope: vec2f = ray.xy/max(ray.z,0.15);
    var sky: f32 = fbm(slope*vec2f(5.0,8.0)+vec2f(0.12*cos(t),0.12*sin(t)));
    var col: vec3f = vec3f(0.076,0.239,0.36)*sq(0.6+sky);
    for (var j: i32 = 0; j < 5; j++) {
        var k: f32 = f32(j);
        var p: vec2f = eye.xy+slope*(155.0-24.0*k-eye.z);
        var u: f32 = p.x*0.104+k*5.17;
        var id: f32 = hashCell(vec2f(floor(u),k));
        var flank: f32 = abs(fract(u)-0.5);
        var top: f32 = (14.0+66.0*sq(id))*(1.09-0.183*k);
        var roof: f32 = top-p.y;
        var w: f32 = 0.28+0.18*id;
        var edge: f32 = w-flank;
        if (edge > 0.0 && roof > 0.0) {
            var floorUV: vec2f = p*vec2f(1.46,1.73);
            var arch: f32 = abs(fract(p.y*0.236)-0.51);
            var lamp: f32 = hashCell(floor(floorUV));
            var cell: vec2f = abs(fract(floorUV)-vec2f(0.5));
            var lit: f32 = step(max(cell.x,cell.y),0.213)*smoothstep(0.53,0.96,lamp);
            var wall: vec3f = vec3f(0.007,0.048,0.071)*(0.27+0.69*flank+0.34*fract(p.x));
            wall += vec3f(0.08,0.29,0.56)*exp(-edge*58.0);
            wall += mix(vec3f(0.31,0.87,1.0),vec3f(1.2,0.49,0.12),id)*lit;
            wall += vec3f(1.31,0.009,0.04)*exp(-abs(roof-0.67)*6.9)*step(0.61,id);
            wall *= 0.64+0.36*smoothstep(0.039,0.09,arch);
            wall += vec3f(0.014,0.34,0.58)*exp(-46.0*abs(edge-0.17))*smoothstep(0.58,0.72,id);
            wall += vec3f(0.62,0.088,0.021)*exp(-24.0*arch)*step(0.73,id);
            col = mix(wall,vec3f(0.067,0.27,0.44),0.69-0.152*k);
        }
        var mast: f32 = abs(flank-0.12);
        if (id < 0.24) { continue; }
        if (mast < 0.009 && abs(roof) < 5.1) { col *= 0.24; }
        col += vec3f(1.02,0.003,0.008)*exp(-12.0*mast-3.7*abs(roof+5.1));
    }
    // Trace the tank farm and stacks at the end of the tracks.
    if (slope.x>0.096 && slope.x<1.37) {
        var best: f32 = 197.0;
        for (var j: i32 = 0; j < 11; j++) {
            var f: f32 = f32(j);
            var seed: f32 = hashCell(vec2f(f,591.0));
            var r: f32 = 1.411+3.389*seed;
            var z: f32 = 97.0-17.9*hashCell(vec2f(f,371.0));
            var xx: f32 = 19.61+6.91*f;
            var center: vec2f = vec2f(xx,z)-eye.xz;
            var aa: f32 = dot(ray.xz,ray.xz);
            var mid: f32 = dot(center,ray.xz)/max(0.0001,aa);
            var dt: vec2f = ray.xz*mid-center;
            var gap: f32 = r*r-dot(dt,dt);
            if (gap<0.0) { continue; }
            var dist: f32 = mid-sqrt(gap/max(0.0001,aa));
            if (dist>=best || dist<0.0) { continue; }
            var surface: vec3f = ray*dist+eye;
            var top: f32 = 17.11+39.11*seed;
            if (j==4 || j==7) { top += 14.71; }
            var h: f32 = top-surface.y;
            if (h<0.0) { continue; }
            var radial: vec2f = normalize(surface.xz-vec2f(xx,z));
            var angle: f32 = atan2(radial.x,radial.y+0.000001);
            var rib: f32 = abs(fract(angle*19.09859)-0.51);
            var ring: f32 = abs(fract(h*0.1391)-0.5);
            var stain: f32 = noise2(vec2f(33.7*angle,0.37*h));
            var rim: f32 = pow(abs(dot(radial,vec2f(ray.z,-ray.x))),3.71);
            var rungs: f32 = exp(-24.41*rib);
            var balcony: f32 = exp(-32.91*ring);
            var hot: f32 = exp(-3.17*abs(h-3.01));
            var tank: vec3f = vec3f(0.011,0.043,0.061)*(0.41+0.53*stain+0.89*rungs);
            tank += vec3f(0.076,0.376,0.56)*(0.53+0.671*stain)*(rim+0.316*balcony);
            tank += vec3f(1.391,0.013,0.093)*hot*step(0.221,seed);
            tank += vec3f(0.19,1.47,2.61)*rungs*step(0.74,stain)*smoothstep(0.03,0.07,ring);
            var windows: f32 = exp(-5.3*abs(fract(0.61*h)-0.5))*step(0.593,stain);
            tank += vec3f(0.109,0.537,0.791)*rungs*windows;
            col = mix(tank,vec3f(0.053,0.171,0.249),0.291+0.31*sky);
            best = dist;
        }
    }
    return col*(0.62+0.58*sky);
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
    var st: vec3f = q / size;
    var key: f32 = origin.w;

    var edge: vec3f = size - abs(q);
    var normal: vec3f = u.xyz * mix(-1.0, 1.0, step(0.0, q.x));
    if (edge.y < edge.x) { normal = v.xyz * mix(-1.0, 1.0, step(0.0, q.y)); }
    if (edge.z < min(edge.x, edge.y)) { normal = w.xyz * mix(-1.0, 1.0, step(0.0, q.z)); }

    if (key==15.0 && abs(q.x)<size.x*0.317 && abs(q.z)<size.z*0.763) {
        normal = u.xyz*(2.0*step(0.0,q.x)-1.0);
        edge.x = 0.0;
    }
    var face: vec2f = vec2f(q.x,q.y);
    if (edge.x<edge.z) { face = vec2f(q.z,q.y); }
    if (edge.y < min(edge.x,edge.z)) { face = q.xz; }
    // Low/mid-frequency weathered steel patina & vertical rain-runoff streaks
    var patina: f32 = noise2(face*2.8)*0.61+noise2(face*6.11)*0.39;
    var rustPatch: f32 = noise2(face * 6.4 + vec2f(patina * 1.3, -patina * 0.9));
    var rainRun: f32 = noise2(vec2f(face.x * 26.0, face.y * 2.4));
    var fineBrush: f32 = noise2(face * 48.0);
    var n: vec3f = normalize(normal + vec3f((rainRun - 0.5) * 0.14, (fineBrush - 0.5) * 0.08, (patina - 0.5) * 0.14));

    var refl: vec3f = reflect(ray, n);
    var fres: f32 = 0.08 + 0.92 * pow(1.0 - sat(-dot(n, ray)), 3.2);
    var skySheen: f32 = pow(sat(refl.y * 0.65 + 0.35), 2.2) * fres;

    var gunmetal: vec3f = vec3f(0.016, 0.025, 0.036);
    var oxideRust: vec3f = vec3f(0.165, 0.052, 0.018);
    var cyanTube: vec3f = vec3f(0.035, 0.96, 1.78);
    var amberLamp: vec3f = vec3f(2.95, 1.32, 0.32);

    var rivetRow: f32 = length(vec2f(abs(q.x)-size.x+0.055,fract(q.y * 5.4)-0.5));
    var rivetDot: f32 = 1.0-smoothstep(0.027,0.061,rivetRow);
    var flangeRim: f32 = 1.0-smoothstep(0.001,0.017,max(min(edge.x,edge.y),max(min(edge.y,edge.z),min(edge.x,edge.z))));

    var color: vec3f = mix(gunmetal, oxideRust, smoothstep(0.46, 0.78, rustPatch) * 0.68);
    color *= (0.68 + 0.42 * rainRun) * (0.58 + 0.48 * abs(n.z));
    // Glossy rain-slicked specular sheen catching midnight cyan sky & under-bridge fluorescent tubes
    color += vec3f(0.06, 0.22, 0.34) * skySheen * (0.55 + 0.65 * rainRun);
    color += cyanTube * uniforms.energy * (0.045 + 0.24 * skySheen + 0.14 * rainRun) * exp(-1.15 * abs(4.12 - p.y));
    color += oxideRust * (flangeRim * 0.28 + rivetDot * 0.55) + vec3f(0.18, 0.36, 0.48) * rivetDot * skySheen * 0.65;

    // Warm caged industrial bulkhead lantern spill on left foreground steel girder
    var lampDist: f32 = distance(p,vec3f(-3.361,2.51,4.266));
    var lampFall: f32 = exp(-3.51*lampDist);
    color += amberLamp * lampFall * (0.047 + 0.21 * fres + 0.061 * rainRun);

    if (key==15.0) {
        var slot: f32 = abs(q.z)/size.z;
        var gap: f32 = abs(q.x)/size.x;
        var nearEdge: f32 = exp(-18.0*abs(gap-0.917));
        var hole: f32 = length(vec2f(31.0*q.x,6.1*(fract(q.y*5.31)-0.5)));
        var head: f32 = 1.0-smoothstep(0.87,1.19,hole);
        var edgeDot: f32 = exp(-4.61*sq(hole-0.91))*rainRun;
        color = mix(vec3f(0.014,0.019,0.022),oxideRust*1.91,sq(rustPatch));
        color *= (0.19+1.11*slot)*(0.381+0.91*fineBrush)*(1.0-0.91*head);
        color += (0.091+0.391*rustPatch)*vec3f(0.341,0.521,0.671)*(nearEdge+edgeDot);
        color += cyanTube*uniforms.energy*exp(-3.51*abs(p.y-4.011))*0.27*sq(patina);
    }
    if (key < 0.2) {
        // Heavy riveted bridge deck plate & steel truss beams
        var plateSeam: f32 = abs(fract((p.z+p.x)*1.41)-0.5);
        var lip: f32 = exp(-123.0*abs(edge.y-0.023))+exp(-127.0*abs(edge.x-0.024));
        color *= 0.41+0.77*rustPatch;
        color += vec3f(0.481,0.147,0.043)*lip*patina;
        color += vec3f(0.21,0.49,0.671)*flangeRim*sq(fineBrush);
        color += cyanTube * uniforms.energy * (0.073 + 0.41 * skySheen) * exp(-28.0 * edge.y) * 0.32;
        color += vec3f(0.28,0.13,0.042)*exp(-83.0*plateSeam)*0.21;
    }
    if (key > 3.9 && key < 5.1) {
        // Motion-streaked speeding commuter train with luminous warm golden cabin windows
        var pane: vec2f = vec2f(fract(0.81 * q.x + 0.5) - 0.5, q.y - 0.14);
        var frame: f32 = max(abs(pane.x) * 2.52, abs(pane.y) * 1.88);
        var coachLit: f32 = 0.42 + 0.88 * noise2(vec2f(floor(q.x * 0.81 + 0.5), floor(43.0 * key)));
        // Horizontal speed-blur streaks across illuminated train glass
        var streak: f32 = 0.57+0.43*noise2(vec2f(q.x*0.73,q.y*21.0));
        var mullion: f32 = smoothstep(0.015, 0.042, abs(pane.x - 0.16));
        var ceilingBar: f32 = exp(-51.0 * abs(q.y - 0.44));
        var winMask: f32 = 1.0-smoothstep(0.819,1.031,frame);
        var trainSteel: vec3f = vec3f(0.026, 0.038, 0.054) * (0.65 + 0.45 * streak) + vec3f(0.12, 0.34, 0.48) * skySheen;
        var winGlow: vec3f = vec3f(2.85, 1.38, 0.32) * (0.24 + 0.59 * streak + 2.6 * ceilingBar) * mullion * coachLit;
        var inset: f32 = q.x+0.417*dot(ray,u.xyz);
        var corner: f32 = abs(fract(inset*0.89)-0.5);
        var post: f32 = 1.0-0.93*exp(-43.18*corner);
        var grip: f32 = 1.0-0.89*exp(-137.0*abs(q.y-0.347));
        var sill: f32 = smoothstep(-0.113,-0.061,q.y);
        var transom: f32 = 1.0-0.79*exp(-93.0*abs(q.y+0.011));
        var seat: f32 = smoothstep(-0.34,0.091,q.y+0.176*noise2(vec2f(inset*3.08,38.0)));
        var travelBand: f32 = exp(-9.77*abs(q.y-0.29));
        var longSeat: f32 = noise2(vec2f(inset*2.63,q.y*2.91));
        var blade: f32 = abs(fract(0.821*inset+0.071)-0.47);
        var strut: f32 = 0.91*smoothstep(0.007,0.039,blade)+0.09;
        var strap: f32 = length(vec2f(fract(inset*1.41)-0.5,q.y-0.283));
        var handle: f32 = 1.0-0.63*exp(-79.1*abs(strap-0.091));
        var tint: f32 = 0.21+0.87*longSeat+0.26*rainRun;
        color = mix(trainSteel,winGlow*post*strut*grip*transom*handle*(0.17+0.93*seat)*(0.69+0.39*sill)*tint,winMask);
        color += vec3f(0.083,0.36,0.47)*exp(-17.17*abs(q.y+0.131))*patina;
        color += vec3f(1.471,0.931,0.37)*exp(-57.7*abs(q.y-0.413))*streak;
        color += vec3f(1.12,0.481,0.091)*travelBand*(0.43+1.37*streak);
        color += vec3f(0.13,0.16,0.21)*sq(sin(q.y*56.3))*smoothstep(0.41,0.73,-q.y);
        // Subtle warm crimson livery stripe beneath windows
        color += vec3f(0.42, 0.065, 0.022) * exp(-14.0 * abs(q.y + 0.66));
        color *= 0.28 + 0.72 * smoothstep(0.013, 0.042, abs(abs(q.x) - 2.86));
        color *= 0.32 + 0.68 * smoothstep(0.01, 0.18, size.x - abs(q.x));
    }
    if (key == 12.0) {
        // Dark rain-slicked weathered concrete viaduct support piers
        var waterStain: f32 = noise2(vec2f(p.x*6.31+p.z*5.14,p.y*1.11));
        var collar: f32 = abs(fract(0.58 * p.z + origin.x * 0.91) - 0.5);
        color = mix(vec3f(0.028, 0.038, 0.042), vec3f(0.095, 0.088, 0.078), patina * 0.65) * (0.19+0.91*waterStain)*(0.33+0.91*fineBrush);
        color += cyanTube * uniforms.energy * 0.28 * exp(-1.1 * abs(4.2 - p.y)) * (0.45 + 0.55 * rainRun);
        color += amberLamp*lampFall*0.177;
        color += vec3f(0.029,0.073,0.013)*waterStain*exp(-1.39*abs(p.y-0.211))*patina;
        color += vec3f(0.134,0.31,0.317)*(0.071+0.731*sq(rainRun))*flangeRim;
        color += vec3f(0.161,0.111,0.073)*sq(waterStain)*sq(fineBrush);
        color *= 0.72 + 0.38 * smoothstep(0.025, 0.055, collar);
    }
    if (key == 8.0) {
        color = vec3f(0.022, 0.028, 0.036) * (0.55 + 0.45 * sq(sin(42.0 * q.x))) + vec3f(0.08, 0.22, 0.32) * skySheen;
    }
    if (key == 8.5) {
        color = vec3f(0.032, 0.058, 0.082) * (0.65 + 0.35 * rainRun) + vec3f(0.14, 0.38, 0.54) * skySheen;
    }
    if (key == 9.0) {
        var tyre: f32 = length(vec2f(abs(q.x) - 0.461, q.y));
        color *= 0.25 + 0.45 * step(0.28, tyre);
        color += vec3f(0.45, 0.24, 0.06) * exp(-46.0 * abs(tyre - 0.24));
    }
    if (key == 11.0) { color = vec3f(11.5, 5.8, 0.85); }
    if (key > 2.0 && key < 3.1) {
        // Heavy riveted foreground I-beam column & safety railing with glossy wet rivets & warm amber lantern catchlight
        var seam: f32 = min(abs(edge.x - 0.084) + step(edge.x, 0.002), abs(edge.z - 0.076) + step(edge.z, 0.002));
        var nut: vec2f = vec2f(seam * 4.61, fract(3.49 * q.y) - 0.5);
        var d: f32 = length(nut);
        var domed: vec2f = vec2f((abs(face.x)-size.x+0.063)/0.043,(fract(q.y*4.03)-0.5)*5.91);
        var cap: f32 = 1.0-smoothstep(0.87,1.09,length(domed));
        var flash: f32 = exp(-5.3*dot(domed-vec2f(0.367,0.461),domed-vec2f(0.367,0.461)));
        var streak: f32 = noise2(vec2f((q.x + q.z) * 28.0, q.y * 1.4));
        var moss: f32 = noise2(vec2f((q.x + q.z) * 4.2, q.y * 0.65));
        color = mix(vec3f(0.015, 0.020, 0.026), oxideRust * 0.92, smoothstep(0.42, 0.80, rustPatch) * 0.65);
        color *= 0.58 + 0.52 * streak;
        color += vec3f(0.065, 0.095, 0.032) * smoothstep(0.55, 0.88, moss) * (1.0 - smoothstep(0.0, 1.2, p.y)) * 0.45;
        color *= 0.52 + 0.48 * smoothstep(0.003, 0.015, abs(seam - 0.026));
        color = mix(color,vec3f(0.009,0.011,0.014)+vec3f(0.13,0.191,0.231)*flash,cap);
        color += (1.0-smoothstep(0.057,0.093,d))*vec3f(0.079,0.047,0.02)*sat(0.35+2.8*nut.y-1.4*nut.x);
        color *= 0.77+0.273*fineBrush;
        color += vec3f(0.171,0.273,0.391)*sq(patina)*(0.391+0.311*fineBrush)*pow(sat(n.z*-0.81),3.0);
        var hot: f32 = exp(-3.78*lampDist);
        color += amberLamp*(0.191+0.69*fres+0.749*sq(fineBrush))*hot;
        var plate: vec3f = p-vec3f(-3.191,1.74,4.44);
        color += vec3f(0.931,0.023,0.014)*exp(-4.19*abs(plate.x)-1.71*abs(plate.y)-3.31*abs(plate.z))*(0.217+0.71*streak);
        color += vec3f(0.039,0.211,0.271)*uniforms.energy*(0.121+0.19*sq(fineBrush))*exp(-0.81*abs(p.y-3.97));
        color += vec3f(1.95, 0.06, 0.08) * (0.28 + 0.72 * fres) * exp(-1.8 * distance(p, vec3f(-2.24,1.92,10.31)));
    }
    if (key==18.0) {
        var row: f32 = floor(q.y/0.237+0.5)*0.237;
        var col: f32 = 0.279+0.113*step(0.3355,abs(q.x));
        var dome: vec3f = vec3f(abs(q.x)-col,q.y-row,q.z+0.411);
        var occlusion: f32 = 1.0-0.86*exp(-42.7*abs(length(dome.xy)-0.041));
        var seam: f32 = abs(abs(q.x)-0.219);
        var drip: f32 = noise2(face*vec2f(103.71,3.491));
        var gleam: f32 = noise2(face*149.17);
        var oxide: f32 = smoothstep(0.391,0.731,0.317*patina+0.433*rustPatch+0.24*drip);
        var metal: vec3f = mix(vec3f(0.017,0.033,0.049),vec3f(0.153,0.051,0.018),oxide);
        metal *= (0.37+0.731*drip+0.36*gleam)*smoothstep(0.0,0.011,seam);
        var wash: vec3f = vec3f(0.087,0.337,0.509)*uniforms.energy*exp(-1.14*abs(q.y-1.91));
        var ruby: vec3f = vec3f(1.71,0.023,0.026)*exp(-5.17*abs(q.x-0.303)-3.37*abs(q.y+0.831));
        var light: vec3f = amberLamp*exp(-3.63*lampDist);
        color = metal+(wash+ruby+light)*(0.117+0.361*drip+0.63*sq(gleam));
        color *= occlusion*(0.83+0.17*sq(fineBrush));
        color += (wash+vec3f(0.071,0.17,0.27))*exp(-239.0*abs(seam-0.017));
        if (q.z< -0.4141) {
            var normalBolt: vec3f = normalize(dome);
            var rim: f32 = pow(sat(1.0+normalBolt.z),2.0);
            var spec: f32 = pow(sat(dot(normalBolt,normalize(vec3f(0.49,0.71,-0.631)))),16.0);
            color = vec3f(0.007,0.009,0.013)+(vec3f(0.163,0.237,0.297)+wash+light+ruby)*(0.057+0.319*rim+1.31*spec);
        }
    }
    if (key==0.21 || key==0.31) {
        var rim: f32 = exp(-286.0*abs(edge.x-0.004));
        color = vec3f(0.009,0.017,0.027)*(0.381+0.917*patina);
        color += vec3f(0.111,0.343,0.481)*(0.071+1.17*rim)*(0.21+1.431*rainRun)*abs(normal.y);
        color += vec3f(0.493,0.043,0.017)*(0.071+rim)*sq(fineBrush);
    }
    if (key<0.201 && p.y>8.9) {
        color += vec3f(0.073,0.237,0.293)*sq(patina)*flangeRim*(0.47+0.531*normal.y);
    }
    if (key>2.0 && key<3.1 && origin.z>9.0) {
        var damp: f32 = noise2(face*vec2f(13.0,1.136));
        var cement: vec3f = mix(vec3f(0.033,0.051,0.053),vec3f(0.116,0.121,0.107),patina);
        var wash: f32 = exp(-0.517*abs(3.93-p.y))*(0.441+0.461*abs(normal.x)-0.331*normal.x);
        var joint: f32 = exp(-87.0*abs(fract(1.069*p.y)-0.491));
        color = (cement*(0.29+0.61*damp)+cyanTube*wash*uniforms.energy*0.617)*(0.791+0.361*fineBrush)*(1.0-0.79*joint);
        var run: f32 = noise2(vec2f(face.x*26.31,face.y*2.431));
        color *= (0.31+0.69*smoothstep(0.031,0.991,p.y))*(0.31+0.84*damp+0.37*run);
        color += vec3f(0.037,0.149,0.162)*sq(patina)*wash;
        color += vec3f(0.083,0.069,0.026)*sq(run)*exp(-2.73*abs(p.y-0.191));
    }
    if (key==6.0) { color = vec3f(0.071,1.61,1.89)*(2.71+4.81*uniforms.energy); }
    if (key == 7.0) {
        var r: f32 = length(q.xy - vec2f(0.0, 0.16));
        color = vec3f(0.011,0.013,0.016)*(0.171+0.931*patina)+vec3f(31.0,0.26,0.103)*exp(-721.0*r*r);
    }
    if (key == 14.0) {
        var cell: vec2f = abs(fract(face*vec2f(0.81,0.691))-vec2f(0.5));
        var lit: f32 = (1.0-smoothstep(0.31,0.34,max(cell.x,cell.y)))*step(0.519,hashCell(floor(face*vec2f(0.81,0.691))));
        var bars: f32 = smoothstep(0.027,0.081,abs(fract(face.x*4.05)-0.491));
        color += amberLamp*lit*bars*(0.103+0.371*patina)*mix(vec3f(1.0),vec3f(0.291,0.657,1.417),step(0.637,hashCell(floor(face))));
    }
    if (key==16.0) {
        var tube: f32 = sq(1.0-abs(dot(normalize(q.xz),normalize(ray.xz))));
        var cap: f32 = exp(-16.0*abs(fract(0.641*p.y)-0.5));
        color = vec3f(0.021,0.034,0.039)*(0.481+rainRun)+vec3f(0.131,0.591,0.811)*(tube+0.371*cap)*patina;
    }
    if (key == 13.0) { color = vec3f(0.031,0.019,0.013)*(0.55+0.71*patina); }
    return color*(0.61+0.39*sunlit);
}

fn floorAt(p: vec2f) -> f32 {
    var pixel: vec2f = clamp(p/0.084+vec2f(319.5,85.5),vec2f(0.0),vec2f(638.999,510.999));
    var i: vec2i = vec2i(floor(pixel));
    var f: vec2f = fract(pixel);
    return mix(mix(textureLoad(landTex,i,0).r,textureLoad(landTex,i+vec2i(1,0),0).r,f.x),
               mix(textureLoad(landTex,i+vec2i(0,1),0).r,textureLoad(landTex,i+vec2i(1,1),0).r,f.x),f.y);
}
// Each bend is a pair of tangent parabolas. A segment stores
// vertex height in X, curvature, vertex Z and its far boundary.
fn ribbon(segment: i32) -> vec4f {
    if (segment == 0) { return vec4f(2.939,-0.026875,0.0,6.0); }
    if (segment == 1) { return vec4f(1.004,0.026875,12.0,12.0); }
    if (segment == 2) { return vec4f(1.004,0.019,12.0,20.0); }
    if (segment == 3) { return vec4f(3.436,-0.019,28.0,28.0); }
    if (segment == 4) { return vec4f(3.436,-0.009,28.0,38.0); }
    if (segment == 5) { return vec4f(1.636,0.009,48.0,48.0); }
    return vec4f(1.636,0.000123,48.0,181.0);
}

fn trackAxis(z: f32) -> f32 {
    var k: i32 = i32(step(6.0,z)+step(12.0,z)+step(20.0,z)+step(28.0,z)+step(38.0,z)+step(48.0,z));
    var s: vec4f = ribbon(k);
    return s.x+s.y*sq(z-s.z);
}
fn trackGap(x: f32) -> f32 {
    return abs(abs(x-1.647)-1.647)-0.926;
}

// Solve each web against the ray, including the turning point
// when the ray enters and leaves the same side between sleepers.
fn railHit(eye: vec3f, ray: vec3f, groundT: f32) -> vec3f {
    var topT: f32 = (eye.y-0.203)/max(0.0001,-ray.y);
    var result: vec3f = vec3f(groundT,0.0,0.0);
    if (topT>=groundT || topT>118.0 || ray.z<0.001) { return result; }
    var top: vec3f = eye+topT*ray;
    var dist: f32 = abs(trackGap(top.x-trackAxis(top.z)));
    if (dist<0.061) { return vec3f(topT,1.0,dist); }
    var last: f32 = -10.0;
    for (var k: i32 = 0;  k<7; k++) {
        var curve: vec4f = ribbon(k);
        var entry: f32 = max(topT,(last-eye.z)/ray.z);
        var leave: f32 = min(result.x,(curve.w-eye.z)/ray.z);
        last = curve.w;
        if (leave<=entry) { continue; }
        var p: vec3f = eye+ray*entry;
        var a: f32 = -curve.y*ray.z*ray.z;
        var b: f32 = ray.x-2.0*curve.y*ray.z*(p.z-curve.z);
        var c: f32 = p.x-curve.x-curve.y*sq(p.z-curve.z);
        var width: f32 = (leave-entry)*(abs(b)+abs(a)*(leave-entry))+0.063;
        if (abs(trackGap(c))>width) { continue; }
        for (var j: i32 = 0;  j<4; j++) {
            var offset: f32 = 3.294*floor(f32(j)*0.5)+0.926*(4.0*fract(f32(j)*0.5)-1.0);
            var diff: f32 = c-offset;
            if (abs(diff)>width) { continue; }
            var rel: f32 = diff-0.046*(2.0*step(0.0,diff)-1.0);
            var discr: f32 = b*b-4.0*a*rel;
            if (discr<0.0) { continue; }
            var q: f32 = -0.5*(b+(2.0*step(0.0,b)-1.0)*sqrt(discr));
            var dt: f32 = q/a;
            if (abs(q)>0.0000001 && rel/q>0.0 && (dt<0.0 || rel/q<dt)) { dt = rel/q; }
            if (dt>=0.0 && dt+entry<=leave && dt+entry<result.x) {
                var h: f32 = (eye.y+ray.y*(dt+entry)-0.031)/0.172;
                result = vec3f(dt+entry,2.0,h);
            }
        }
    }
    return result;
}
fn mirror(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(mirrorTex,0));
    var pos: vec2f = clamp(uv*vec2f(size)-vec2f(0.5),vec2f(0.0),vec2f(size)-vec2f(1.0));
    var i: vec2i = vec2i(pos);
    var j: vec2i = min(i+vec2i(1),size-vec2i(1));
    var f: vec2f = fract(pos);
    var a: vec4f = mix(textureLoad(mirrorTex,i,0),textureLoad(mirrorTex,vec2i(j.x,i.y),0),f.x);
    var b: vec4f = mix(textureLoad(mirrorTex,vec2i(i.x,j.y),0),textureLoad(mirrorTex,j,0),f.x);
    return mix(a,b,f.y);
}

// The rain rings perturb the reflected ray only inside puddles.
fn rings(p: vec2f, speed: f32) -> vec2f {
    var id: vec2f = floor(p);
    var seed: f32 = hashCell(id);
    var local: vec2f = fract(p)-vec2f(0.5)-0.347*(vec2f(seed,hashCell(id+vec2f(33.0,5.0)))-vec2f(0.5));
    var r: f32 = length(local);
    var age: f32 = fract(speed*fract(uniforms.time)+seed);
    var dr: f32 = r-0.319*age;
    var a: f32 = sq(sin(3.14159265*age))*(1.0-smoothstep(0.273,0.321,r));
    return local*(a*exp(-137.1*dr*dr)*sin(123.7*dr)/max(0.001,r));
}

fn ballast(p: vec3f, ray: vec3f, dist: f32, rail: vec3f, uv: vec2f) -> vec3f {
    var x: f32 = p.x-trackAxis(p.z);
    var gap: f32 = abs(trackGap(x));
    var offset: f32 = min(abs(x),abs(x-3.294));
    var rough: f32 = floorAt(p.xz);
    var grit: f32 = noise2(p.xz*43.11);
    var stain: f32 = noise2(p.xz*2.73);
    var ground: f32 = smoothstep(0.931,1.213,offset);
    var flood: f32 = smoothstep(0.247,0.471,0.531-1.37*rough+0.317*(stain-0.5)+0.104*(grit-0.5));
    var wave: f32 = noise2(p.xz*vec2f(11.83,24.81));
    var slope: vec2f = (vec2f(grit,wave)-vec2f(0.5))*(0.041+1.931*(1.0-flood));
    slope += (rings(p.xz*1.573,4.0)+0.443*rings(p.zx*2.317,5.0).yx)*flood*uniforms.motes;
    var off: vec2f = vec2f(slope.x*0.010,slope.y*0.032);
    if (rail.y>0.0) { off *= 0.21; }
    var reflected: vec4f = mirror(uv+off);
    var refl: vec3f = reflected.rgb;
    var side: vec3f = mirror(uv+off*0.38+vec2f(0.0,0.001)).rgb;
    refl = mix(refl,side,0.28);
    // Distant glints spread vertically through the wave slopes.
    var reach: f32 = smoothstep(14.0,39.0,reflected.w-dist)*flood;
    if (reach>0.011) {
        var dv: vec2f = vec2f(0.0007,0.0031+wave*0.005);
        var spread: vec3f = mirror(uv+off+dv).rgb+mirror(uv+off-dv).rgb;
        spread += mirror(uv+off+dv*2.37).rgb+mirror(uv+off-dv*2.37).rgb;
        refl = mix(refl,spread*0.223,0.737*reach);
    }
    var fresnel: f32 = 0.377+0.831*sq(1.0+ray.y);
    var grain: f32 = noise2(p.xz*92.71);
    var dirt: vec3f = mix(vec3f(0.023,0.039,0.057),vec3f(0.131,0.073,0.038),stain)*sq(0.247+grain);
    var cracks: f32 = abs(fract(p.x*0.97+0.024*wave)-0.5);
    var trough: f32 = exp(-51.0*cracks)*ground;
    dirt *= 1.0-0.91*trough;
    var seam: f32 = abs(fract(p.z*1.316)-0.5);
    var ties: f32 = (1.0-smoothstep(0.121,0.164,seam))*(1.0-smoothstep(1.187,1.33,offset));
    var wood: f32 = noise2(p.xz*vec2f(3.51,91.0));
    var timber: vec3f = vec3f(0.069,0.031,0.014)*(wood+0.31*grain)+refl*0.063;
    var color: vec3f = mix(dirt,refl*fresnel,flood*0.77+0.11)*(0.823+0.43*grit);
    if (offset<1.341 && rail.y==0.0) {
        // Damp angular stones around the fastening plates.
        var cell: vec2f = 21.7*vec2f(x,p.z)+vec2f(0.63*stain,0.41*wave);
        var uvRock: vec2f = fract(cell)-vec2f(0.5);
        var id: f32 = hashCell(floor(cell));
        var edge: f32 = max(abs(uvRock.x)+0.53*abs(uvRock.y),abs(uvRock.y)-0.31*uvRock.x);
        var facet: f32 = smoothstep(0.531,0.89,id+0.53*uvRock.y+0.11*grain);
        var close: f32 = 1.0-smoothstep(9.0,20.0,dist);
        var rock: f32 = (1.0-smoothstep(0.329,0.51,edge))*close;
        color = mix(color,vec3f(0.071,0.116,0.149)*(0.119+0.671*facet)*grit+refl*0.31,rock*0.87);
    }
    color = mix(color,timber,ties*0.93);
    color *= 0.26+0.74*smoothstep(0.041,0.173,gap);
    var lamp: f32 = exp(-0.841*abs(p.z-1.63)-4.23*abs(p.x+0.129));
    color += vec3f(2.391,1.103,0.237)*lamp*sq(wave)*(0.12+0.731*flood);
    var foot: f32 = max(abs(gap-0.099),0.91*seam);
    var plate: f32 = (1.0-smoothstep(0.092,0.111,foot))*ties;
    color = mix(color,vec3f(0.043,0.051,0.063)*(0.471+grain)+refl*(0.097+0.171*wave),plate);
    var stud: f32 = length(vec2f(abs(gap-0.121),0.76*seam));
    color += vec3f(0.431,0.513,0.591)*ties*(1.0-smoothstep(0.021,0.037,stud))*(0.08+grain);
    var sideLamp: f32 = min(abs(p.x+2.24),abs(p.x-8.51));
    color += vec3f(0.39,0.006,0.009)*sq(wave)*exp(-4.9*sideLamp)*(0.29+flood);
    color += vec3f(1.68,0.57,0.059)*exp(-1.91*abs(p.x+3.21)-0.69*abs(p.z-2.61))*wave*grain;
    var joint: f32 = min(abs(fract(p.x*0.861)-0.5),abs(fract(p.z*0.719)-0.5));
    color *= 1.0-0.931*(1.0-smoothstep(0.003,0.016,joint))*ground*(1.0-0.64*flood);
    if (rail.y == 1.0) {
        var bevel: f32 = smoothstep(0.029,0.061,rail.z);
        color = vec3f(0.019,0.028,0.031)*(0.46+grain)+refl*(0.61+0.349*bevel);
        color += vec3f(0.291,0.631,0.751)*(0.12+1.16*grain*bevel);
    } else if (rail.y>1.0) {
        var rust: f32 = smoothstep(0.22,0.731,stain+0.291*(grain-0.5));
        color = mix(vec3f(0.006,0.009,0.014),vec3f(0.102,0.039,0.014),rust);
        color *= 0.11+0.64*grain+0.48*step(0.83,rail.z);
        color += refl*0.071;
    }
    var left: f32 = exp(-7.11*abs(p.x+1.291));
    var right: f32 = exp(-3.41*abs(p.x-8.51));
    color += vec3f(3.13,0.023,0.037)*left*exp(-0.41*abs(p.z-4.31))*(0.011+sq(wave))*flood;
    var cyan: f32 = exp(-7.67*abs(p.x-0.183))*exp(-0.961*abs(p.z-3.031));
    color += vec3f(0.06,1.31,1.61)*cyan*sq(grit)*flood;
    var chip: f32 = noise2(p.xz*21.7);
    color += vec3f(0.111,0.211,0.231)*sq(chip)*sq(grain)*ground;
    color += vec3f(0.116,0.317,0.417)*sq(grain)*pow(sat(abs(slope.y)),3.0)*flood;
    color += vec3f(0.031,0.89,1.31)*uniforms.energy*right*grain*sq(wave);
    if (rail.y==1.0) {
        var glint: f32 = exp(-118.0*abs(rail.z-0.041));
        var warmth: vec3f = mix(vec3f(1.71,0.391,0.041),vec3f(0.074,0.791,1.331),smoothstep(-0.81,0.719,sin(0.931*p.z)));
        color += warmth*glint*(0.241+0.791*wave)*uniforms.energy;
        color += vec3f(1.61,0.031,0.041)*glint*exp(-3.19*abs(p.z-6.3));
    }
    var puddleEdge: f32 = 4.0*flood*(1.0-flood);
    color += vec3f(0.151,0.31,0.411)*sq(grit)*puddleEdge*ground*grain;
    var border: f32 = min(p.x+3.641,9.14-p.x);
    return mix(dirt*0.417,color,smoothstep(-0.068,0.061,border));
}
fn column(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(cloudTex,0));
    var pos: vec2f = clamp(uv*vec2f(size)-vec2f(0.5),vec2f(0.0),vec2f(size)-vec2f(1.0));
    var i: vec2i = vec2i(pos);
    var j: vec2i = min(i+vec2i(1),size-vec2i(1));
    var f: vec2f = fract(pos);
    var a: vec4f = mix(textureLoad(cloudTex,i,0),textureLoad(cloudTex,vec2i(j.x,i.y),0),f.x);
    var b: vec4f = mix(textureLoad(cloudTex,vec2i(i.x,j.y),0),textureLoad(cloudTex,j,0),f.x);
    return mix(a,b,f.y);
}
fn air(eye: vec3f, ray: vec3f, col: vec3f, depth: f32, uv: vec2f) -> vec3f {
    var weights: vec4f = clamp((vec4f(depth)-vec4f(2.0,9.0,23.0,51.0))/vec4f(7.0,14.0,28.0,56.0),vec4f(0.0),vec4f(1.0));
    var density: f32 = dot(column(uv),weights*vec4f(0.79,1.13,1.73,0.0));
    var extinction: f32 = min(90.0,depth)*(0.0014+0.0067*uniforms.veil)+density*(0.293+1.271*uniforms.veil);
    var beam: f32 = exp(-6.91*abs(ray.y-0.046));
    var mist: vec3f = vec3f(0.053,0.324,0.486)*(0.207+0.237*beam+0.439*density);
    var color: vec3f = mix(col,mist,1.0-exp(-extinction));
    for (var j: i32 = 0; j<10;j++) {
        var f: f32 = f32(j);
        var z: f32 = 3.61+6.7*floor(f*0.5);
        if (j==0) { continue; }
        var pos: vec3f = vec3f(-2.24+10.75*step(0.25,fract(f*0.5)),1.92,z)-eye;
        var d: f32 = length(pos);
        var r: f32 = length(pos-ray*d);
        color += vec3f(1.03,0.004,0.011)*(exp(-r*15.6)+0.073*exp(-1.91*r))*smoothstep(d-0.591,d-0.014,depth);
    }
    var amber: vec3f = vec3f(-3.361,2.51,4.266)-eye;
    var r: f32 = length(amber-ray*length(amber));
    color += vec3f(1.33,0.591,0.103)*exp(-7.1*r)*smoothstep(length(amber)-0.36,length(amber)-0.089,depth);
    // Pools of directed light beneath the rain-wet trusses.
    if (ray.y > -0.23) {
        var along: f32 = max(0.031,ray.z-1.12461*ray.x);
        var approachT: f32 = (12.89-eye.z+1.12461*eye.x)/along;
        var p: vec3f = eye+ray*approachT;
        var idx: f32 = floor((p.x-1.099)/5.316+0.5);
        var edge: f32 = max(0.0,abs((p.x-1.099)-idx*5.316)-0.911);
        var lit: f32 = smoothstep(approachT-1.3,approachT-0.3,depth)*smoothstep(-1.0,0.0,idx)*(1.0-smoothstep(7.0,9.0,idx));
        var pool: f32 = exp(-1.391*edge-0.39*abs(p.y-3.4))*smoothstep(0.0,0.76,4.51-p.y);
        var glow: f32 = exp(-6.13*length(vec2f(edge,p.y-4.02)));
        color += vec3f(0.017,1.39,1.79)*lit*uniforms.energy*(glow*0.671+pool*(0.043+0.281*density));
    }
    var plume: f32 = column(uv).w*smoothstep(11.91,14.61,depth);
    if (ray.x>0.101 && ray.y>0.106) { plume *= smoothstep(41.0,83.0,depth); }
    color = mix(color,vec3f(0.313,0.491,0.591)*(0.71+0.38*plume),1.0-exp(-1.37*uniforms.veil*plume));
    return color;
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var flood: f32 = min(180.0,(eye.y-0.031)/max(0.0001,-ray.y));
    var rail: vec3f = railHit(eye,ray,flood);
    var hit: vec3f = trace(eye,ray,0,0.0,rail.x,vec2i(0));
    var depth: f32 = hit.x;
    var p: vec3f = eye+ray*depth;
    var color: vec3f = vec3f(0.0);
    if (hit.y>=0.0) {
        color = objectLight(p,ray,hit,t,transmission(p));
    } else if (depth<180.0) {
        color = ballast(p,ray,depth,rail,uv);
    } else {
        color = horizon(eye,ray,t);
    }
    return vec4f(air(eye,ray,color,depth,uv),depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
