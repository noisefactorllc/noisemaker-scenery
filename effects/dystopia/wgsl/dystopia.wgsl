// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rift: f32,
    sunHeight: f32,
    dust: f32,
    wind: f32,
    ash: f32,
    unfold: f32,
    upheaval: f32,
    particles: f32,
    focus: f32,
    aperture: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

@group(0) @binding(1) var fieldTex: texture_2d<f32>;
@group(0) @binding(2) var blockTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;
@group(0) @binding(4) var sunTex: texture_2d<f32>;

// Explicit interpolation keeps the world grid continuous on nearest-sampled surfaces.
fn fields(uv: vec2f) -> vec3f {
    var xy: vec2f = clamp(uv*768.0-vec2f(0.5),vec2f(0.0),vec2f(766.999));
    var i: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var a: vec3f = textureLoad(fieldTex,i,0).rgb;
    var b: vec3f = textureLoad(fieldTex,i+vec2i(1,0),0).rgb;
    var c: vec3f = textureLoad(fieldTex,i+vec2i(0,1),0).rgb;
    var d: vec3f = textureLoad(fieldTex,i+vec2i(1,1),0).rgb;
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

// Integer avalanche keeps the same masonry and rock field on both backends.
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

fn strata(origin: vec2f) -> f32 {
    var p: vec2f = origin;
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    for (var i: i32 = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn basin(p: vec2f) -> f32 {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var wave: f32 = sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase));
    var channel: f32 = abs(7.2*sin((p.x-1.85*sin(p.y*0.34)-0.055*p.y)*0.14));
    var heave: f32 = uniforms.upheaval*pow(0.5+0.5*wave,4.0);
    var bed: f32 = smoothstep(0.92,6.4,channel+1.9*noise2(p*0.65));
    var q: vec2f = p*vec2f(0.34,0.56);
    var ridge: f32 = strata(q+vec2f(noise2(q*1.7),0.0));
    return 0.035*ridge+bed*((1.42+2.0*heave)*ridge*ridge-0.085+0.47*heave);
}

// Intersect tight group bounds before projecting a ray into each solid.
// Return the entry distance and block index. A negative index means sky.
fn city(eye: vec3f, ray: vec3f, limit: f32) -> vec2f {
    var best: vec2f = vec2f(limit,-1.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(0.0000001));
    for (var g: i32 = 0; g < 16; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var a: vec3f = (lo.xyz-eye)*inv;
        var b: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(a,b);
        var leave: vec3f = max(a,b);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(leave.x,min(leave.y,leave.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
            var p: vec3f = eye-textureLoad(blockTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(blockTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(blockTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(blockTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,p),dot(v.xyz,p),dot(w.xyz,p));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var size: vec3f = vec3f(u.w,v.w,w.w);
            var reciprocal: vec3f = vec3f(1.0)/(d+vec3f(0.0000001));
            var front: vec3f = -o*reciprocal-size*abs(reciprocal);
            var back: vec3f = -o*reciprocal+size*abs(reciprocal);
            var t: f32 = max(front.x,max(front.y,front.z));
            if (t > 0.001 && t < best.x && t <= min(back.x,min(back.y,back.z))) {
                best = vec2f(t,f32(i));
            }
        }
    }
    return best;
}

// Project world positions onto the sun's orthographic depth grid. Compare
// depth before filtering so light leaks do not follow hard silhouettes.
fn visibility(p: vec3f, solar: vec2f, originX: f32) -> f32 {
    var plane: vec2f = p.xy-p.z*solar-vec2f(originX,0.0);
    var pos: vec2f = plane*8.0+vec2f(255.5,127.5);
    var i: vec2i = clamp(vec2i(floor(pos)),vec2i(0),vec2i(510,254));
    var f: vec2f = fract(pos);
    var z: vec4f = vec4f(textureLoad(sunTex,i,0).x,textureLoad(sunTex,i+vec2i(1,0),0).x,
                  textureLoad(sunTex,i+vec2i(0,1),0).x,textureLoad(sunTex,i+vec2i(1,1),0).x);
    var occluded: vec4f = smoothstep(vec4f(0.13),vec4f(0.54),z-vec4f(p.z));
    var shade: f32 = mix(mix(occluded.x,occluded.y,f.x),mix(occluded.z,occluded.w,f.x),f.y);
    return 1.0-shade*(1.0-smoothstep(14.0,15.8,max(abs(plane.x)*0.5,abs(plane.y))));
}

fn stone(hit: vec2f, world: vec3f, ray: vec3f, light: vec3f, sun: f32, px: f32) -> vec3f {
    var i: i32 = i32(hit.y);
    var center: vec4f = textureLoad(blockTex,vec2i(0,i),0);
    var u: vec4f = textureLoad(blockTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(blockTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(blockTex,vec2i(3,i),0);
    var point: vec3f = world-center.xyz;
    var local: vec3f = vec3f(dot(u.xyz,point),dot(v.xyz,point),dot(w.xyz,point));
    var edge: vec3f = vec3f(u.w,v.w,w.w)-abs(local);
    var bevel: f32 = min(0.042+0.4*px,0.38*min(u.w,min(v.w,w.w)));
    var weight: vec3f = sign(local)*(vec3f(1.0)-smoothstep(vec3f(0.0),vec3f(bevel),edge));
    var n: vec3f = normalize(weight.x*u.xyz+weight.y*v.xyz+weight.z*w.xyz);
    var p: vec2f = local.xy;
    var circuit: f32 = center.w;
    if (edge.x < min(edge.y,edge.z)) { p = local.zy; circuit = 0.0; }
    if (edge.y < min(edge.x,edge.z)) { p = local.xz; circuit = 0.0; }
    if (i < 50) { p.y += center.y; }
    if (circuit > 0.0) { p.y += v.w-circuit; }
    var patina: vec2f = p+vec2f(7.3,2.16)*f32(i);
    var streak: f32 = strata(patina*vec2f(10.0,0.39));
    var panel: vec2f = floor(patina*vec2f(6.0,1.9));
    var plate: f32 = hashCell(panel);
    var rib: f32 = smoothstep(0.38,0.49,abs(fract(patina.x*6.0)-0.5));
    var cut: f32 = smoothstep(0.43,0.49,abs(fract(patina.y*1.9)-0.5));
    // Suppress subpixel ribs and indicators along grazing faces.
    var width: f32 = px/max(0.18,abs(dot(ray,n)));
    var detail: f32 = 1.0-smoothstep(0.026,0.124,width);
    var material: f32 = (0.18+1.76*streak*streak)*max(0.05,1.0+detail*(0.73*plate-0.65*rib-0.45*cut));
    // Edge wear catches the low, hot light reflected by the salt basin.
    var wear: f32 = exp(-abs(fract(patina.x*1.8)-0.19-0.014*plate)*31.0)*detail;
    material += wear*(0.1+0.55*plate);
    // Look past the chipped lip into recessed metal bays. Project the
    // view into each block's tangent frame, including the rotating gates.
    var tangent: vec3f = u.xyz;
    var vertical: vec3f = v.xyz;
    if (edge.x < min(edge.y,edge.z)) { tangent = w.xyz; }
    if (edge.y < min(edge.x,edge.z)) { vertical = w.xyz; }
    var facing: f32 = max(0.16,-dot(ray,n));
    var parallax: vec2f = vec2f(dot(tangent,ray),dot(vertical,ray))/facing;
    var bay: vec2f = patina*vec2f(1.87,0.76);
    var inlay: vec2f = (fract(bay)-vec2f(0.5))*vec2f(0.535,1.316);
    var id: f32 = hashCell(floor(bay));
    var gutter: vec2f = vec2f(0.233,0.595)-abs(inlay);
    var reveal: f32 = min(gutter.x,gutter.y);
    var resolve: f32 = 1.0-smoothstep(0.047,0.174,width);
    var recess: f32 = smoothstep(0.29,0.7,id)*smoothstep(-width,width,reveal)*resolve;
    var well: vec2f = inlay+parallax*(0.019+0.034*id);
    var slat: f32 = abs(fract(9.4*well.y)-0.5);
    var louver: f32 = smoothstep(0.08,0.37,slat)*(1.0-smoothstep(0.014,0.064,width));
    var trim: f32 = exp(-abs(reveal+0.011)/max(0.005,width*0.55))*min(1.0,0.014/width);
    var abrasion: f32 = noise2(patina*vec2f(74.0,15.0));
    material *= 1.0-recess*(0.31+0.53*louver);
    material *= 1.0+detail*0.47*(abrasion-0.5);
    var diffuse: f32 = max(0.0,dot(n,light))*sun;
    var rim: f32 = pow(1.0-clamp(-dot(ray,n),0.0,1.0),4.0);
    var fill: f32 = max(0.0,dot(n,vec3f(0.965,0.15,0.19)));
    var bounce: f32 = fill*(0.57+0.43*smoothstep(0.05,2.1,world.y));
    if (i >= 50) { bounce *= 0.38; }
    var col: vec3f = (vec3f(0.012,0.006,0.009)+vec3f(0.95,0.237,0.039)*diffuse+vec3f(0.56,0.127,0.024)*bounce)*material;
    var flutes: f32 = smoothstep(0.36,0.5,abs(fract(patina.x*1.8)-0.5));
    col *= 1.0-0.65*mix(0.14,flutes,1.0-smoothstep(0.06,0.29,width));
    col += vec3f(1.3,0.39,0.10)*rim*(0.045+diffuse+0.23*bounce);
    // Broad reflected skylight separates oxidized plates even in full shade.
    var bounceRay: vec3f = reflect(ray,n);
    var skyBand: f32 = exp(-5.7*abs(bounceRay.y-0.11));
    var edgeSun: f32 = pow(max(0.0,dot(bounceRay,light)),42.0);
    var sheen: f32 = (0.25+0.75*plate)*(0.38+0.61*streak);
    var enamel: f32 = (0.048+0.19*skyBand)*sheen*(1.0-0.75*recess);
    col += vec3f(0.56,0.294,0.195)*enamel*(0.29+0.71*material);
    col += vec3f(1.41,0.67,0.22)*(0.025+0.15*bounce+0.41*diffuse)*trim*resolve*(0.39+id);
    col += vec3f(3.8,1.34,0.32)*edgeSun*sun*(0.16+0.9*sheen);
    // The stepped slabs throw red spill onto the darker undersides.
    if (i>100 && i<120) {
        var radial: f32 = max(abs(local.x)/u.w,abs(local.z)/w.w);
        var cavity: f32 = exp(-11.0*abs(radial-0.73))*max(0.0,-n.y);
        var strips: f32 = 0.49+0.51*cos(12.5663706*fract(uniforms.time)+f32(i)*0.74+13.0*radial);
        col += vec3f(0.78,0.081,0.01)*cavity*(0.04+0.49*strips)*(0.24+0.76*plate);
    }
    var shelf: f32 = abs(well.y-0.277+0.093*plate);
    var dial: f32 = exp(-shelf/max(0.007,width))*min(1.0,0.014/width);
    var slots: f32 = smoothstep(0.06,0.31,abs(fract(well.x*13.0)-0.5));
    var stream: f32 = 0.58+0.42*cos(18.84955592*fract(uniforms.time)+id*71.0+4.0*well.x);
    col += vec3f(3.87,0.89,0.102)*recess*stream*dial*slots*smoothstep(0.71,0.94,id)*detail;
    var beacon: f32 = 0.0;
    if (circuit < 0.0) {
        beacon = exp(-abs(p.x+0.19)/max(0.005,px*0.57))*smoothstep(4.0,4.1,p.y)*(1.0-smoothstep(8.8,8.81,p.y));
        beacon *= (0.34+0.66*smoothstep(0.05,0.10,fract(p.y*3.2)));
    }
    var lights: f32 = step(0.934,plate)*exp(-abs(fract(patina.y*1.9)-0.51)/max(0.018,width*0.67));
    if (circuit > 0.0) {
        var scan: f32 = 0.55+0.45*cos(12.5663706*fract(uniforms.time)+p.x*3.0);
        var line: f32 = exp(-abs(p.y)/max(0.009,px*0.6))*min(1.0,0.022/max(px,0.001));
        col += vec3f(5.3,0.46,0.022)*scan*(line+0.08*exp(-abs(p.y)*14.0));
    }
    return col+vec3f(4.3,0.14,0.009)*(beacon+lights*detail*min(1.0,0.028/max(width,0.001)));
}

fn scene(pixel: vec2f) -> vec4f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var orbit: vec2f = vec2f(cos(phase),sin(phase));
    var aspect: f32 = uniforms.resolution.x/uniforms.resolution.y;
    var scale: f32 = max(1.0,1.37/aspect);
    var uv: vec2f = (pixel-vec2f(0.5))*vec2f(aspect,1.0)*scale;
    var footprint: f32 = abs(dpdy(uv.y));
    var eye: vec3f = vec3f((uniforms.travel-0.5)*72.0,1.9+3.9*uniforms.altitude,(uniforms.approach-0.5)*10.0);
    var ray: vec3f = normalize(vec3f(uv.x-0.002*eye.x+0.09*orbit.y,uv.y+0.144,1.13));
    var view: vec2f = ray.xy/ray.z;
    var solar: vec2f = vec2f(0.201,0.113+0.30*uniforms.sunHeight);
    var light: vec3f = normalize(vec3f(solar,1.0));
    var radius: f32 = length(view-solar);
    var drift: vec2f = vec2f(0.62*uniforms.wind,0.09*orbit.y);
    var hit: vec2f = city(eye,ray,150.0);
    var originX: f32 = floor(eye.x*8.0)*0.125;
    var limit: f32 = min(50.0,hit.x);
    var t: f32 = 0.2;
    var last: vec2f = vec2f(0.0);
    var ground: bool = false;
    var origin: vec2f = floor(vec2f((uniforms.travel-0.5)*72.0,(uniforms.approach-0.5)*10.0)*16.0)/16.0;
    var ceiling: f32 = 1.46+2.51*uniforms.upheaval;
    if (ray.y < 0.09 && (ray.y < 0.0 || eye.y <= ceiling)) {
        if (ray.y < -0.001) { t = max(t,(ceiling-eye.y)/ray.y); }
        for (var i: i32 = 0; i < 92; i++) {
            if (t >= limit) { break; }
            var q: vec3f = eye+t*ray;
            if (ray.y >= 0.0 && q.y > ceiling) { break; }
            var atlas: vec2f = (q.xz-origin)/48.0+vec2f(0.5,0.0);
            var height: f32 = 0.0;
            if (min(atlas.x,atlas.y) > 0.001 && max(atlas.x,atlas.y) < 0.999) {
                height = fields(atlas).r;
            } else {
                height = basin(q.xz);
            }
            var clearance: f32 = q.y-height;
            if (clearance < 0.001+t*0.00017) {
                ground = true;
                // Refine the crossing inside its bracket. The coarse march
                // can overstep steep slopes and make the specular lobe crawl.
                if (last.y > 0.0 && clearance < 0.0 && min(atlas.x,atlas.y) > 0.01 && max(atlas.x,atlas.y) < 0.99) {
                    for (var j: i32 = 0; j < 3; j++) {
                        var k: f32 = clamp(last.y/(last.y-clearance),0.17,0.83);
                        var probe: f32 = mix(last.x,t,k);
                        var samplePoint: vec3f = eye+probe*ray;
                        var above: f32 = samplePoint.y-fields((samplePoint.xz-origin)/48.0+vec2f(0.5,0.0)).r;
                        if (above > 0.0) { last = vec2f(probe,above); }
                        else { t = probe; clearance = above; }
                    }
                    t = mix(last.x,t,last.y/(last.y-clearance));
                }
                break;
            }
            last = vec2f(t,clearance);
            t += max(0.014+t*0.004,clearance*0.59);
        }
    }
    var glow: f32 = exp(-4.7*radius);
    var haze: vec3f = vec3f(1.46,0.32,0.065)+vec3f(1.9,0.95,0.24)*glow;
    var col: vec3f = haze;
    if ((!ground && hit.y < 0.0) || (ground && t > 21.0 && hit.x > 28.0)) {
        var sky: vec2f = view*vec2f(2.8,6.4);
        var cloud: f32 = strata(sky-drift*0.25+vec2f(3.0,1.4));
        var veil: f32 = strata(sky*vec2f(1.6,3.8)+vec2f(cloud*1.3,cloud)-drift);
        col = mix(haze,vec3f(0.29,0.035,0.016),smoothstep(0.02,0.65,view.y+0.32*(cloud-0.5)));
        col *= exp((veil-0.5)*1.65+(cloud-0.5)*1.1);
        col += vec3f(2.4,1.06,0.25)*glow*glow;
        var disc: f32 = 1.0-smoothstep(0.074,0.076+footprint,radius);
        var cirrus: f32 = strata(view*vec2f(5.0,74.0)-drift+vec2f(0.0,cloud*1.7));
        disc *= 0.08+0.92*smoothstep(0.26,0.54,cirrus);
        col *= 0.72+0.47*cirrus;
        // Turbulent extinction across the sun and silver lining at the
        // edges of high cloud. Both move on the same orbit as the dust.
        var filaments: f32 = noise2(view*vec2f(52.0,274.0)+vec2f(4.7*veil,1.16*cloud)-drift*2.4);
        var obscurity: f32 = veil+0.39*(cirrus-0.5)+0.12*(filaments-0.5);
        var silver: f32 = exp(-8.0*abs(obscurity-0.48))*exp(-6.3*radius);
        col += vec3f(1.32,0.652,0.19)*silver;
        var limb: f32 = sqrt(max(0.0,1.0-177.78*radius*radius));
        var transmit: f32 = 0.19+0.81*smoothstep(0.24,0.64,obscurity+view.y*0.27);
        col += vec3f(11.7,8.6,4.65)*disc*transmit*(0.41+0.73*limb);
        col *= 0.87+0.22*filaments+0.062*silver;
        // Receding escarpments and the fine, irregular line of the buried city.
        for (var i: i32 = 0; i < 3; i++) {
            var k: f32 = f32(i);
            var x: f32 = view.x+eye.x/(165.0-32.0*k)+k*9.3;
            if (view.y > 0.17) { break; }
            var ridge: f32 = strata(vec2f(5.0*x,12.0+k));
            var ruins: f32 = hashCell(vec2f(floor(x*230.0),k));
            var edge: f32 = 0.18*ridge-0.051-0.023*k+0.028*pow(ruins,8.0);
            var h: f32 = edge-view.y;
            var ledge: f32 = noise2(vec2f(x*163.0+k,view.y*45.0));
            var tower: f32 = pow(ruins,8.0);
            var furrow: f32 = noise2(vec2f(89.0*x+11.0*h,17.0*h+k));
            var wall: f32 = (0.66-0.167*k)*(0.81+0.27*furrow+0.18*ledge);
            wall *= 1.0-0.47*tower*exp(-57.0*abs(h));
            var ridgeColor: vec3f = mix(haze*wall,haze*0.71,smoothstep(0.0,0.139,h)*0.52);
            col = mix(col,ridgeColor,smoothstep(-0.002,0.0,h+0.005*(ledge-0.5)));
        }
    }
    var background: vec3f = col;
    var dist: f32 = min(hit.x,150.0);
    if (!ground && hit.y >= 0.0) {
        var world: vec3f = eye+hit.x*ray;
        col = stone(hit,world,ray,light,visibility(world,solar,originX),hit.x*footprint);
    }
    if (ground) {
        dist = t;
        var q: vec3f = eye+t*ray;
        var p: vec2f = q.xz;
        var e: f32 = max(0.036,t*footprint);
        var dx: vec2f = vec2f(e,0.0);
        var dz: vec2f = dx.yx;
        var grit: f32 = strata(p*17.0);
        // Sample the height cache for both the shading normal and low-angle
        // horizon occlusion. Spread the taps as their projected footprint grows.
        var terrainUV: vec2f = (p-origin)/48.0+vec2f(0.5,0.0);
        var nx: f32 = fields(terrainUV-dx/48.0).r-fields(terrainUV+dx/48.0).r;
        var nz: f32 = fields(terrainUV-dz/48.0).r-fields(terrainUV+dz/48.0).r;
        var n: vec3f = normalize(vec3f(nx,2.0*e,nz)+e*0.83*(grit-0.5)*vec3f(1.0,0.0,-1.0));
        var shadow: f32 = visibility(q,solar,originX);
        var valley: f32 = 0.0;
        var relief: f32 = 0.0;
        var span: f32 = 0.17;
        for (var j: i32 = 0; j < 5; j++) {
            var offset: vec2f = span*light.xz/48.0;
            var rise: f32 = (fields(terrainUV+offset).r-q.y)/span;
            valley = max(valley,rise-light.y);
            relief += max(0.0,rise+(fields(terrainUV-offset).r-q.y)/span);
            span *= 2.15;
        }
        var inside: f32 = 1.0-smoothstep(0.38,0.49,max(abs(terrainUV.x-0.5),terrainUV.y-0.5));
        var ao: f32 = 1.0-inside*0.58*smoothstep(0.06,1.15,relief);
        shadow *= 1.0-inside*0.87*smoothstep(0.0,0.24,valley);
        // Wind ripples run obliquely across the dune faces. Fade the
        // high frequencies by their grazing-angle footprint.
        var spanPx: f32 = t*footprint/max(0.16,abs(dot(n,ray)));
        var resolve: f32 = 1.0-smoothstep(0.027,0.126,spanPx);
        var scarp: f32 = noise2(p*vec2f(3.2,1.3));
        var ripples: f32 = dot(p,vec2f(24.0,41.0))+5.1*scarp+0.78*sin(phase*2.0+4.0*p.x);
        var flute: f32 = 0.77*cos(ripples)+0.23*sin(2.0*ripples);
        var reliefMask: f32 = resolve*(0.34+0.66*smoothstep(0.038,0.22,q.y));
        n = normalize(n+vec3f(0.101,0.0,0.178)*flute*reliefMask);
        var diffuse: f32 = max(0.0,dot(n,light))*shadow;
        var sand: f32 = strata(p*vec2f(1.8,4.2)+vec2f(grit));
        var bright: f32 = smoothstep(0.31,0.69,sand+0.53*(grit-0.5));
        col = vec3f(0.009,0.006,0.008)+vec3f(1.14,0.24,0.042)*ao*(0.065+diffuse)*(0.09+bright*1.6);
        var salt: f32 = 1.0-smoothstep(0.023,0.048,fields(terrainUV).r+0.055*(grit-0.5));
        // A rough reflective film pools on the salt flats. Trace the
        // skyline only here, keeping reflected silhouettes in world space.
        var reflected: vec3f = reflect(ray,n);
        var highlight: f32 = pow(max(0.0,dot(reflected,light)),135.0);
        col += vec3f(0.61,0.23,0.065)*shadow*highlight*bright;
        if (salt > 0.01) {
            var surface: vec3f = normalize(vec3f(0.0,1.0,0.0)+n*0.17+vec3f(0.0,0.0,0.12)*(sand-0.5));
            var bounce: vec3f = reflect(ray,surface);
            var mirror: vec2f = city(q+0.05*bounce,bounce,56.0);
            var opening: f32 = 0.075+0.925*smoothstep(0.0,58.0,mirror.x);
            var glint: f32 = exp(-9.0*abs(bounce.x-solar.x));
            var gleam: f32 = smoothstep(0.988,0.999,dot(bounce,light));
            var sheen: vec3f = vec3f(1.9,0.65,0.14)*(0.27+glint*1.68)+vec3f(5.6,2.3,0.63)*gleam;
            col += salt*opening*sheen*bright*(0.29+0.71*shadow);
        }
        // Evaporation leaves a pale crust around the low basins and
        // catches airborne sand just above the advancing lip.
        var crust: f32 = exp(-abs(q.y-0.061-0.056*scarp)*42.0);
        var driftSand: f32 = noise2(p*vec2f(0.52,3.87)+vec2f(2.61*uniforms.wind,orbit.x*0.62+0.62*grit));
        var spume: f32 = smoothstep(0.46,0.86,driftSand)*exp(-3.3*max(q.y,0.0));
        col += vec3f(0.62,0.246,0.075)*(0.45*crust*bright+0.34*spume*uniforms.dust)*(0.17+0.83*shadow);
        var sharp: f32 = noise2(p*vec2f(84.0,97.0));
        var quartz: f32 = smoothstep(0.822,0.98,sharp)*resolve*shadow;
        var facets: f32 = pow(max(0.0,dot(reflected,light)),17.0);
        col += vec3f(3.19,1.45,0.48)*quartz*(0.17+1.56*facets);
        col *= 1.0+reliefMask*(0.23*flute+0.21*(sharp-0.5));
        var fault: f32 = abs(sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase))+0.34*(sand-0.5));
        col += vec3f(2.3,0.12,0.005)*uniforms.upheaval*exp(-fault*28.0)*smoothstep(0.37,0.67,grit);
    }
    // Integrate windblown sheets only up to the first visible surface.
    var optical: f32 = 0.0;
    var sunlit: f32 = 0.0;
    var mass: f32 = 0.0;
    // Limit integration to the dust volume covered by the cache.
    var path: f32 = min(dist,59.0);
    if (ray.y > 0.0) { path = min(path,(12.0-eye.y)/ray.y); }
    if (ray.y < 0.0) { path = min(path,(-0.2-eye.y)/ray.y); }
    for (var i: i32 = 0; i < 16; i++) {
        var f: f32 = (f32(i)+0.5)/16.0;
        var q: vec3f = eye+ray*path*f*f;
        var layer: f32 = exp(-max(q.y,0.0)*0.73);
        var p: vec2f = vec2f(q.x*0.084+q.z*0.033,q.y*0.69+q.z*0.047)-drift*1.7;
        var atlas: vec2f = (p+vec2f(10.0,3.0))/vec2f(24.0,16.0);
        var weather: vec3f = fields(atlas);
        var billow: f32 = weather.g;
        var gale: f32 = smoothstep(0.53,1.23,weather.b);
        var density: f32 = smoothstep(0.32,0.78,billow+0.24*(gale-0.29));
        layer *= 0.67+1.33*gale;
        var thickness: f32 = path*2.0*f/16.0;
        optical += thickness*layer*density;
        var scattering: f32 = thickness*(0.142+0.76*density)*exp(-max(0.0,q.y)*0.22);
        mass += scattering;
        sunlit += scattering*visibility(q,solar,originX);
    }
    var fog: f32 = dist*(0.0001+0.0006*uniforms.dust+0.009*smoothstep(23.0,85.0,dist))+optical*(0.021+0.115*uniforms.dust);
    if (ground) {
        col *= 0.43+0.57*smoothstep(3.0,17.0,dist);
        var farFade: f32 = smoothstep(21.0,49.0,dist);
        if (hit.x < 100.0) { farFade *= smoothstep(28.0,70.0,hit.x); }
        col = mix(col,background,farFade);
        fog = mix(fog,optical*0.13,farFade);
    }
    if (!ground && hit.y < 0.0) { fog = optical*0.13; }
    // A shallow bank of suspended sand obscures the far edge of the plain.
    var bank: f32 = exp(-abs(view.y+0.027)*27.0)*smoothstep(12.0,45.0,dist);
    var exposure: f32 = sunlit/max(0.001,mass);
    var extinction: f32 = fog+bank*(0.8+1.7*uniforms.dust);
    var suspended: vec3f = haze*(0.33+0.74*exposure);
    col = mix(col,suspended,1.0-exp(-extinction));
    // Dust is strongly forward scattering near the disc. Integrate only
    // illuminated segments, fading the beams into the far extinction.
    var forward: f32 = 1.0/(1.0+22.0*radius*radius);
    var shaft: f32 = (sunlit-0.38*mass)*exp(-0.49*extinction);
    col += vec3f(0.233,0.119,0.038)*max(0.0,shaft)*uniforms.dust*forward*forward;
    var source: f32 = uniforms.dust*forward*exp(-0.79*extinction);
    col += vec3f(1.34,0.55,0.14)*source*sunlit*0.129;
    col *= exp(-0.13*source*(mass-sunlit));
    col *= max(0.0,1.0-0.29*dot(uv,uv)/(scale*scale));
    return vec4f(col,dist);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return scene(vec2f(uv.x,1.0-uv.y));
}
