// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    bloom: f32,
    fracture: f32,
    fissure: f32,
    power: f32,
    current: f32,
    spores: f32,
    focus: f32,
    hue: f32,
    gloss: f32,
    halo: f32,
    trailIntensity: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var shapeTex: texture_2d<f32>;
@group(0) @binding(2) var bedTex: texture_2d<f32>;
@group(0) @binding(3) var boundsTex: texture_2d<f32>;
@group(0) @binding(4) var orbitTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

fn spin(p: vec2f, a: f32) -> vec2f {
    return vec2f(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn spectrum(t: f32) -> vec3f {
    var a: f32 = 6.2831853*(t+uniforms.hue-0.5);
    var blue: f32 = 0.5+0.5*cos(a);
    var rose: f32 = pow(max(0.0,sin(a)),5.0);
    return mix(vec3f(0.32,0.018,1.0),vec3f(0.005,0.83,1.0),blue*blue)+rose*vec3f(0.93,0.008,0.07);
}

fn camera(phase: f32) -> vec3f {
    return vec3f(44.0*(uniforms.travel-0.5),2.1+4.8*uniforms.altitude,8.0*(uniforms.approach-0.5));
}

fn sight(uv: vec2f, phase: f32) -> vec3f {
    return normalize(vec3f(uv.x+0.105*sin(phase),uv.y+0.062-0.11*uniforms.altitude,1.08));
}
// The eddies control where sparks appear. Only their centres move with the
// current. Measure the light in an orthonormal plane so every head stays round.
fn streamField(p: vec2f, k: f32, period: f32, phase: f32) -> vec4f {
    var offsetX: f32 = 9.3*k+2.0*sin(phase+1.8*k)+2.5*uniforms.current;
    var offsetY: f32 = 4.2+1.9*sin(k*2.7+phase);
    var eddy: vec2f = vec2f(period*(fract((p.x-offsetX)/period+0.5)-0.5),p.y-offsetY);
    var twist: f32 = 1.0-smoothstep(0.0,0.46*period,length(eddy));
    var turn: f32 = (2.8+2.1*uniforms.current+1.1*sin(phase+2.0*k))*cos(3.14*k);
    var q: vec2f = p+spin(eddy,turn*twist*twist)-eddy;
    var u: f32 = 6.28318530718*(q.x-1.7*uniforms.current)/period-phase+2.4*k;
    var path: f32 = q.y-4.1-1.8*sin(u)-0.76*sin(2.0*u+0.9*k+phase)-1.35*cos(2.9*k);
    var filament: f32 = path+0.16*sin(6.0*u+phase)+0.08*sin(11.0*u-phase);
    return vec4f(exp(-1.9*path*path),exp(-49.0*filament*filament),
                0.19*k+0.23*sin(u)+0.13*cos(phase+k)+0.08*path,u);
}

fn flowAngle(k: f32, phase: f32) -> f32 {
    return 0.26*sin(phase+1.9*k)+0.11*sin(2.0*phase+k);
}

fn transport(k: f32, phase: f32) -> vec2f {
    return vec2f(phase*10.18591635788,3.1*sin(2.0*phase+k)+1.6*cos(phase+2.7*k));
}


// A row can slide past its neighbours. Its constant offset breaks vertical
// alignment even at the turning points of the current.
fn drift(row: f32, k: f32, phase: f32) -> f32 {
    var r: f32 = hashCell(vec2f(row,113.0+k));
    return 17.0*r+1.55*sin(2.0*phase+6.2831853*r);
}

fn orbitAt(id: vec2f, age: f32) -> vec2f {
    var sampleTime: f32 = age*62.5;
    var row: f32 = id.y-128.0*floor(id.y/128.0);
    var band: f32 = floor(sampleTime);
    var bandRow: f32 = floor(band*0.5);
    var ij: vec2i = vec2i(vec2f(id.x+64.0*(band-2.0*bandRow),row+128.0*bandRow));
    var pair: vec4f = textureLoad(orbitTex,ij,0);
    return mix(pair.xy,pair.zw,fract(sampleTime));
}

fn sparkId(column: f32, row: f32, k: f32) -> vec2f {
    return vec2f(column-64.0*floor(column/64.0),row+193.0*k);
}

fn plankton(color: vec3f, eye: vec3f, ray: vec3f, dist: f32, phase: f32, px: f32) -> vec3f {
    var result: vec3f = color;
    if (uniforms.spores <= 0.0 || ray.z <= 0.001) { return result; }
    var focal: f32 = 0.72+23.0*uniforms.focus*uniforms.focus;
    for (var i: i32 = 0; i < 5; i++) {
        var k: f32 = f32(i);
        if (i > 0) { k = 2.0*k-1.0; }
        var z: f32 = 6.0-1.73*(k-3.0)+0.77*max(3.0-k,0.0)*max(3.0-k,0.0);
        var depth: f32 = z-eye.z;
        var t: f32 = depth/ray.z;
        if (depth < 0.22 || t >= dist) { continue; }
        var p: vec2f = eye.xy+t*ray.xy;
        var fade: f32 = smoothstep(0.22,0.95,depth)*smoothstep(0.0,0.44,dist-t);
        fade *= smoothstep(0.0,0.68,p.y)*(1.0-smoothstep(10.0,17.0,p.y));
        if (fade < 0.001) { continue; }
        var pitch: f32 = 0.29+0.08*sin(k*4.7);
        var period: f32 = pitch*64.0;
        var mist: vec4f = streamField(p,k,period,phase);
        var pulse: f32 = 0.52+0.48*sin(3.0*mist.w-phase+0.7*k);
        result += spectrum(mist.z)*(0.002*mist.x+0.012*mist.y)*pulse*uniforms.spores*fade*smoothstep(1.0,6.0,depth);

        // Search the neighbouring orbits in the moving current.
        var pivot: vec2f = vec2f(0.0,4.1);
        var angle: f32 = flowAngle(k,phase);
        var shift: vec2f = transport(k,phase);
        var grid: vec2f = spin(p-pivot,-angle)/pitch-shift;
        for (var y: i32 = 0; y < 2; y++) {
            var row: f32 = floor(grid.y)+f32(y);
            var slide: f32 = drift(row,k,phase);
            for (var x: i32 = 0; x < 2; x++) {
                var column: f32 = floor(grid.x-slide)+f32(x);
                var id: vec2f = sparkId(column,row,k);
                var seed: f32 = hashCell(id);
                if (seed > uniforms.spores*1.085+0.055) { continue; }
                var center: vec2f = vec2f(column+slide,row)+orbitAt(id,0.0);
                var head: vec2f = center+shift;
                var delta: vec2f = grid-center;
                var rr: f32 = dot(delta,delta);
                if (rr > 0.105) { continue; }
                var field: vec4f = streamField(pivot+pitch*spin(head,angle),k,period,phase);
                var density: f32 = uniforms.spores*(0.045+0.65*field.x+0.39*field.y);
                var visibility: f32 = fade*smoothstep(-0.055,0.055,density-seed);
                if (visibility < 0.001) { continue; }

                // Circular Gaussian core and a softer concentric halo. Defocus spreads
                // the same light over a larger disc, with a pixel footprint for distant sparks.
                var a: f32 = hashCell(id+vec2f(7.0,39.0));
                var b: f32 = hashCell(id+vec2f(61.0,11.0));
                var c: f32 = hashCell(id+vec2f(19.0,83.0));
                var beat: f32 = 3.0*phase+6.28318530718*a+1.6*k;
                var size: f32 = 0.012+0.014*c+0.023*pow(c,9.0);
                var blur: f32 = min(0.052,0.040*abs(1.0-depth/focal));
                var aa: f32 = min(0.055,0.82*px*depth/pitch);
                var width2: f32 = size*size+blur*blur+aa*aa;
                var radius2: f32 = rr/width2;
                var core: f32 = exp(-1.65*radius2);
                var haloLight: f32 = exp(-0.24*radius2)*(1.0-smoothstep(0.035,0.095,rr));

                var flicker: f32 = 0.5+0.5*cos(beat+2.0*sin(field.w));
                var pigment: vec3f = spectrum(field.z+0.24*(b-0.5));
                var energy: f32 = visibility*size*size/width2*(3.2+7.0*flicker*flicker);
                var spark: vec3f = (pigment+vec3f(0.76))*core+pigment*0.21*haloLight;
                result = result*(1.0-0.52*visibility*core)+spark*energy;
            }
        }
    }
    return result;
}
// A black crystal is the intersection of four pairs of diagonal planes.
// Defer the optical work until the nearest facet is known.
struct Hit { t: f32, index: i32, }

fn diagonals(p: vec3f) -> vec4f {
    return vec4f(p.x+p.y,p.x-p.y,-p.x+p.y,-p.x-p.y)+vec4f(p.z);
}

fn crystal(best: Hit, eye: vec3f, ray: vec3f, index: i32) -> Hit {
    var sphere: vec4f = textureLoad(shapeTex,vec2i(0,index),0);
    var delta: vec3f = eye-sphere.xyz;
    var along: f32 = clamp(-dot(delta,ray),0.0,best.t);
    var gap: vec3f = delta+ray*along;
    if (dot(gap,gap)>sphere.w) { return best; }
    var U: vec4f = textureLoad(shapeTex,vec2i(1,index),0);
    var V: vec4f = textureLoad(shapeTex,vec2i(2,index),0);
    var W: vec4f = textureLoad(shapeTex,vec2i(3,index),0);
    var o: vec3f = vec3f(dot(delta,U.xyz),dot(delta,V.xyz),dot(delta,W.xyz));
    var d: vec3f = vec3f(dot(ray,U.xyz),dot(ray,V.xyz),dot(ray,W.xyz));
    var a: vec4f = diagonals(o);
    var b: vec4f = diagonals(d);
    var ib: vec4f = vec4f(1.0)/(b+vec4f(0.00000001));
    var nearT: vec4f = (-sign(b)-a)*ib;
    var farT: vec4f = (sign(b)-a)*ib;
    var t: f32 = max(max(nearT.x,nearT.y),max(nearT.z,nearT.w));
    if (t<0.001 || t>=best.t || t>min(min(farT.x,farT.y),min(farT.z,farT.w))) { return best; }
    return Hit(t,index);
}

fn intersectsBranch(eye: vec3f, inv: vec3f, limit: f32, row: i32) -> bool {
    var a: vec3f = (textureLoad(boundsTex,vec2i(0,row),0).xyz-eye)*inv;
    var b: vec3f = (textureLoad(boundsTex,vec2i(1,row),0).xyz-eye)*inv;
    var lo: vec3f = min(a,b);
    var hi: vec3f = max(a,b);
    return max(0.0,max(lo.x,max(lo.y,lo.z))) <= min(limit,min(hi.x,min(hi.y,hi.z)));
}

fn garden(eye: vec3f, ray: vec3f, limit: f32) -> Hit {
    var best: Hit = Hit(limit,-1);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(0.00000001));
    for (var i: i32 = 0; i < 5; i++) {
        if (!intersectsBranch(eye,inv,best.t,172+i)) { continue; }
        for (var j: i32 = 0; j < 30; j++) {
            var row: i32 = i*30+j;
            if (!intersectsBranch(eye,inv,best.t,row)) { continue; }
            for (var m: i32 = 0; m < 8; m++) { best = crystal(best,eye,ray,row*8+m); }
        }
    }
    for (var group: i32 = 0; group < 6; group++) {
        if (!intersectsBranch(eye,inv,best.t,177+group)) { continue; }
        var last: i32 = min(group*4+4,22);
        for (var i: i32 = group*4; i < last; i++) {
            if (!intersectsBranch(eye,inv,best.t,150+i)) { continue; }
            for (var j: i32 = 0; j < 13; j++) { best = crystal(best,eye,ray,1200+i*13+j); }
        }
    }
    return best;
}

// Convolve each strip with the reflected pixel cone. A polished bevel
// can turn through an entire light source inside a single pixel.
fn stripLight(distanceToStrip: f32, width: f32, spread: f32) -> f32 {
    var filtered: f32 = width+spread;
    return exp(-abs(distanceToStrip)/filtered)*width/filtered;
}

fn studio(r: vec3f, phase: f32, spread: f32) -> vec3f {
    var az: f32 = r.x+0.43*r.z+0.28*sin(phase);
    var band: f32 = r.y+0.21*r.x-0.16*r.z;
    var soft: f32 = exp(-9.0*abs(band-0.54));
    var strip: f32 = stripLight(band-0.54,0.00465,spread)+0.62*stripLight(band-0.59,0.00313,spread);
    var blade: f32 = stripLight(az+0.21,0.0082,spread)*smoothstep(-0.3,0.5,r.y);
    return vec3f(0.61,0.76,1.0)*(0.047*soft+4.6*strip+5.8*blade)
        +spectrum(0.36+0.19*r.x)*(0.11*stripLight(r.y+0.32,0.0256,spread)+2.1*stripLight(az-0.53,0.00658,spread));
}

// Project the reflected ray onto the moving fracture field. The same
// height and radiance atlas lights the floor, its mist and its reflection.
fn reflectedBed(p: vec3f, r: vec3f, origin: vec2f, phase: f32) -> vec3f {
    if (r.y >= -0.015 || p.y < 0.0) { return vec3f(0.0); }
    var t: f32 = -p.y/r.y;
    var position: vec2f = p.xz+t*r.xz;
    var xy: vec2f = (position-origin)*12.0+vec2f(255.5,-0.5);
    var border: f32 = max(abs(xy.x-255.5),abs(xy.y-255.5));
    if (border >= 254.0) { return vec3f(0.0); }
    var i: vec2i = vec2i(floor(xy));
    var f: vec2f = fract(xy);
    var a: f32 = mix(textureLoad(bedTex,i,0).g,textureLoad(bedTex,i+vec2i(1,0),0).g,f.x);
    var b: f32 = mix(textureLoad(bedTex,i+vec2i(0,1),0).g,textureLoad(bedTex,i+vec2i(1,1),0).g,f.x);
    var light: f32 = mix(a,b,f.y);
    var fade: f32 = (1.0-smoothstep(211.0,254.0,border))*smoothstep(0.015,0.21,-r.y);
    var tint: vec3f = spectrum(0.48+0.29*sin(position.x*0.21+phase));
    return tint*uniforms.power*fade*(0.14+0.92*uniforms.fissure)*light*(0.32+2.1*light);
}

// Follow the refracted ray to its first exit plane in the same octahedron.
// Its optical thickness sets absorption. The back facet returns a second,
// colour-separated image of the light strips when it reaches the critical angle.
fn glass(hit: Hit, ray: vec3f, p: vec3f, phase: f32, footprint: f32) -> vec3f {
    var delta: vec3f = p-textureLoad(shapeTex,vec2i(0,hit.index),0).xyz;
    var U: vec4f = textureLoad(shapeTex,vec2i(1,hit.index),0);
    var V: vec4f = textureLoad(shapeTex,vec2i(2,hit.index),0);
    var W: vec4f = textureLoad(shapeTex,vec2i(3,hit.index),0);
    var q: vec3f = vec3f(dot(delta,U.xyz),dot(delta,V.xyz),dot(delta,W.xyz));
    var f: vec3f = abs(q)*vec3f(W.w,V.w,W.w*0.71);
    var bevel: f32 = max(0.026*W.w,0.48*footprint);
    var facets: vec3f = sign(q)*smoothstep(vec3f(0.0),vec3f(bevel),f);
    var n: vec3f = normalize(U.xyz*facets.x+V.xyz*facets.y+W.xyz*facets.z);
    var cosine: f32 = clamp(-dot(ray,n),0.0,1.0);
    var fresnel: f32 = 0.048+0.952*pow(1.0-cosine,5.0);
    var edge: f32 = min(f.x,min(f.y,f.z))*max(0.16,cosine);
    var width: f32 = max(0.005,footprint*0.57);
    var line: f32 = exp(-edge/width)*min(1.0,0.016/width);
    var tint: vec3f = spectrum(0.35+0.31*sin(p.x*0.22+phase)+0.15*U.w);
    var pulse: f32 = 0.5+0.5*cos(phase*2.0-p.y*0.91+U.w*6.28);
    var r: vec3f = normalize(reflect(ray,n)+0.046*vec3f(3.1*sin(0.31*p.x),p.y-4.0,sin(p.z)));
    var origin: vec2f = floor(camera(phase).xz*12.0)/12.0;
    var facetDistance: f32 = min(f.x,min(f.y,f.z));
    var shoulder: f32 = 1.0-smoothstep(0.0,bevel+footprint,facetDistance);
    var spread: f32 = 0.105*shoulder*footprint/bevel+0.015*min(1.0,footprint/W.w);
    var environment: vec3f = studio(r,phase,spread)+reflectedBed(p,r,origin,phase);
    var col: vec3f = vec3f(0.001,0.001,0.003)+environment*(0.22+uniforms.gloss*(0.72+2.1*fresnel));
    col += tint*(0.062*fresnel+uniforms.power*(0.164+3.09*pulse*pulse)*line);
    var lobe: f32 = 1.0+145.0*spread*spread;
    col += vec3f(0.37,0.72,1.0)*pow(max(0.0,dot(r,normalize(vec3f(-0.3,0.72,-0.6)))),145.0/lobe)*6.0*uniforms.gloss/lobe;

    var inside: vec3f = refract(ray,n,0.641);
    var d: vec3f = vec3f(dot(inside,U.xyz),dot(inside,V.xyz),dot(inside,W.xyz));
    var planes: vec4f = diagonals(d);
    var exitT: vec4f = (vec4f(1.0)-diagonals(q)*sign(planes))/max(abs(planes),vec4f(0.000001));
    var lengthInGlass: f32 = max(0.0,min(min(exitT.x,exitT.y),min(exitT.z,exitT.w)));
    var exitPoint: vec3f = q+lengthInGlass*d;
    var back: vec3f = normalize(U.xyz*sign(exitPoint.x)+V.xyz*sign(exitPoint.y)+W.xyz*sign(exitPoint.z));
    var bounce: vec3f = reflect(inside,back);
    var critical: f32 = 1.0-smoothstep(0.735,0.80,dot(inside,back));
    var distanceInRadii: f32 = lengthInGlass/max(W.w,0.001);
    var throughput: vec3f = exp(-(vec3f(3.08)-1.68*tint)*distanceInRadii);
    var band: f32 = bounce.y+0.21*bounce.x-0.16*bounce.z-0.54;
    var split: vec3f = vec3f(band)+vec3f(-0.018,0.0,0.023)*(1.0-cosine);
    var innerLobe: f32 = 1.0+52.0*spread;
    var glint: vec3f = exp((-52.0/innerLobe)*abs(split))/innerLobe;
    var returnBand: f32 = bounce.x+0.43*bounce.z+0.28*sin(phase);
    glint += vec3f(0.22,0.71,1.0)*stripLight(returnBand+0.21,0.0256,spread);
    var internalEdge: f32 = min(abs(exitPoint.x),min(abs(exitPoint.y),abs(exitPoint.z)));
    var innerWidth: f32 = max(0.019,width/W.w);
    var filament: f32 = exp(-internalEdge/innerWidth)*min(1.0,0.034/innerWidth);
    var light: vec3f = uniforms.gloss*glint*(1.05+1.8*critical)+uniforms.power*tint*(0.018+1.59*filament);
    var continuation: vec3f = mix(inside,bounce,critical);
    light += 1.56*reflectedBed(p+inside*lengthInGlass,continuation,origin,phase);
    col += (1.0-fresnel)*throughput*light;
    return col;
}

// The two nearest nuclei define a bisector. Each plate has its own tilted
// mirror normal, with a bevel and a pulsing light source below the gap.
fn floorCell(p: vec2f, phase: f32) -> vec4f {
    var q: vec2f = p*0.43;
    var cell: vec2f = floor(q);
    var first: f32 = 100.0;
    var second: f32 = 100.0;
    var a: vec2f = vec2f(0.0);
    var b: vec2f = vec2f(0.0);
    var id: f32 = 0.0;
    for (var j: i32 = -1; j <= 1; j++) {
        for (var i: i32 = -1; i <= 1; i++) {
            var key: vec2f = cell+vec2f(f32(i),f32(j));
            var seed: f32 = hashCell(key);
            var d: vec2f = key+vec2f(0.5)+0.34*vec2f(cos(seed*6.28+0.23*sin(phase)),sin(seed*6.28+0.23*sin(phase)))-q;
            var ds: f32 = dot(d,d);
            if (ds < first) { second = first; b = a; first = ds; a = d; id = seed; }
            else if (ds < second) { second = ds; b = d; }
        }
    }
    var edge: f32 = (second-first)/max(0.01,2.0*length(a-b));
    return vec4f(normalize(b-a),edge,id);
}

fn bedHeight(p: vec2f, origin: vec2f) -> f32 {
    var xy: vec2f = (p-origin)*12.0+vec2f(255.5,-0.5);
    var i: vec2i = clamp(vec2i(floor(xy)),vec2i(0),vec2i(510));
    var f: vec2f = fract(xy);
    var a: f32 = textureLoad(bedTex,i,0).r;
    var b: f32 = textureLoad(bedTex,i+vec2i(1,0),0).r;
    var c: f32 = textureLoad(bedTex,i+vec2i(0,1),0).r;
    var d: f32 = textureLoad(bedTex,i+vec2i(1,1),0).r;
    var fade: f32 = 1.0-smoothstep(210.0,254.0,max(abs(xy.x-256.0),abs(xy.y-256.0)));
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y)*fade;
}

fn terrain(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    if (ray.y >= -0.001) { return limit; }
    var origin: vec2f = floor(eye.xz*12.0)/12.0;
    var t: f32 = (eye.y-0.83)/(-ray.y);
    for (var i: i32 = 0; i < 48; i++) {
        if (t >= limit) { return limit; }
        var p: vec3f = eye+t*ray;
        var gap: f32 = p.y-bedHeight(p.xz,origin);
        if (gap < 0.006) { return t; }
        t += max(0.012,gap*0.64);
    }
    return min(limit,-eye.y/ray.y);
}

// Integrate a shallow layer of light above the active fractures. The upper
// limit is the first surface so the light disappears behind passing shards.
fn underglow(eye: vec3f, ray: vec3f, dist: f32, phase: f32) -> vec3f {
    var origin: vec2f = floor(eye.xz*12.0)/12.0;
    var start: f32 = max(0.0,dist-4.2);
    var energy: f32 = 0.0;
    if (eye.y+dist*ray.y > 3.6 || dist > 40.0) { return vec3f(0.0); }
    for (var j: i32 = 0; j < 9; j++) {
        var f: f32 = (f32(j)+0.5)/9.0;
        var p: vec3f = eye+mix(start,dist,1.0-f*f)*ray;
        var xy: vec2f = (p.xz-origin)*12.0+vec2f(255.5,-0.5);
        var i: vec2i = clamp(vec2i(floor(xy)),vec2i(0),vec2i(510));
        var q: vec2f = fract(xy);
        var a: vec2f = mix(textureLoad(bedTex,i,0).rg,textureLoad(bedTex,i+vec2i(1,0),0).rg,q.x);
        var b: vec2f = mix(textureLoad(bedTex,i+vec2i(0,1),0).rg,textureLoad(bedTex,i+vec2i(1,1),0).rg,q.x);
        var field: vec2f = mix(a,b,q.y);
        energy += f*field.y*exp(-2.4*max(0.0,p.y-field.x))*(1.0-smoothstep(215.0,253.0,abs(xy.x-256.0)));
    }
    var endPoint: vec3f = eye+ray*dist;
    return spectrum(0.48+0.29*sin(endPoint.x*0.21+phase))*energy*uniforms.power*0.52*(1.0-smoothstep(26.0,40.0,dist));
}

// Linear knots keep the distant slopes cut like the foreground glass.
fn ridge(x: f32, seed: f32) -> f32 {
    var i: f32 = floor(x);
    return mix(hashCell(vec2f(i,seed)),hashCell(vec2f(i+1.0,seed)),fract(x));
}

// Each range occupies a fixed world plane. Project from the moving eye
// so the nearer crest can slide across the distant citadels.
fn skyline(rgb: vec3f, depth: f32, eye: vec3f, ray: vec3f, phase: f32, px: f32) -> vec4f {
    var result: vec4f = vec4f(rgb,depth);
    if (depth < 39.0 || ray.y > 0.36) { return result; }
    for (var i: i32 = 2; i >= 0; i--) {
        var k: f32 = f32(i);
        var z: f32 = 44.0+25.0*k+6.0*k*k;
        var t: f32 = (z-eye.z)/ray.z;
        if (t >= depth && depth < 159.99) { continue; }
        var q: vec2f = (eye.xy+t*ray.xy)/z;
        var x: f32 = q.x+2.73*k;
        var aa: f32 = px*t*ray.z/z;
        var mass: f32 = ridge(x*4.7,17.0);
        var crag: f32 = ridge(x*18.0,21.0);
        var crest: f32 = 0.027+0.019*k+0.143*mass*mass+0.046*crag+0.014*ridge(x*73.0,32.0);
        var h: f32 = q.y-crest;
        if (h > 0.16) { continue; }
        var tint: vec3f = spectrum(0.44+0.19*sin(4.1*x+phase)+0.12*k);
        // Broken crowns grow in families along the summit.
        var u: f32 = (x-h*(crag-0.5)*0.44)*104.0;
        var id: f32 = floor(u);
        var r: f32 = hashCell(vec2f(id,73.0));
        var family: f32 = ridge(x*12.0,41.0);
        var height: f32 = (0.009+0.13*family*family*family)*(0.12+0.88*r*r);
        var v: f32 = h/height;
        var side: f32 = fract(u)-0.5;
        var blade: f32 = max((abs(side)-0.35+0.25*max(v,0.0))/104.0,h-height+0.009*abs(side));
        // Broad split obelisks interrupt the smaller needles.
        var tower: f32 = x*5.3;
        var lot: f32 = floor(tower);
        var mark: f32 = hashCell(vec2f(lot,121.0));
        var axis: f32 = fract(tower)-0.5+(mark-0.5)*h*2.8;
        var rise: f32 = 0.105*smoothstep(0.46,0.96,mark);
        var split: f32 = abs(axis-0.022);
        var crown: f32 = max((abs(axis)-0.064+0.41*h)/5.3,h-rise+0.22*abs(axis+0.031));
        crown = max(crown,min((0.007-split)/5.3,h-0.36*rise));
        var edge: f32 = min(h,min(blade,crown));
        var cover: f32 = 1.0-smoothstep(-aa,aa,edge);
        var mist: f32 = exp(-19.0*max(0.0,h));
        var fold: f32 = ridge((x+0.56*h)*39.0,54.0);
        var face: f32 = smoothstep(0.44,0.48,fold+0.19*crag);
        var veil: f32 = 0.004+0.017*k+0.042*exp(-32.0*abs(q.y-0.042));
        var rock: vec3f = tint*(veil+0.026*face*mass+0.025*step(side,0.0)*step(0.0,h));
        if (crown < blade && h > 0.0) {
            rock = tint*(veil+0.038*step(axis,-0.028)+0.32*uniforms.power*exp(-abs(axis+0.029)*190.0));
        }
        var seam: f32 = exp(-abs(h)*290.0)*smoothstep(0.51,0.81,fold);
        var beacon: f32 = exp(-abs(v-0.76)*16.0-abs(side)*6.0)*smoothstep(0.016,0.05,height);
        rock += tint*uniforms.power*(0.20*seam+1.8*beacon*(0.65+0.35*sin(2.0*phase+id)));
        var back: vec3f = result.rgb+tint*0.095*mist*(1.0-smoothstep(0.10,0.16,h));
        var base: f32 = smoothstep(0.0,0.035,q.y);
        result = vec4f(mix(result.rgb,mix(back,rock,cover),base),mix(result.a,min(t,depth),step(0.5,cover*base)));
    }
    return result;
}

// A pulse lights each receiving star, including where branches reconnect.
// Distances accumulate along branches so a fork splits the pulse in time.
fn starLink(p: vec2f, a: vec2f, b: vec2f, path: f32, arrival: f32, beat: f32, aa: f32, tint: vec3f, weight: f32) -> vec3f {
    var ab: vec2f = b-a;
    var u: f32 = clamp(dot(p-a,ab)/max(dot(ab,ab),0.000001),0.0,1.0);
    var d: vec2f = p-a-u*ab;
    var rr: f32 = dot(d,d);
    if (rr > 0.095) { return vec3f(0.0); }
    var along: f32 = mix(path,arrival,u);
    var wave: f32 = 0.5+0.5*cos(beat-1.34*along);
    var flash: f32 = pow(wave,26.0);
    var width: f32 = max(0.009,0.56*aa);
    var wire: f32 = exp(-rr/(width*width))*0.014/width;
    return tint*weight*((0.29+0.91*flash)*wire+0.021*wave*exp(-rr*108.0));
}

fn starNode(d: vec2f, path: f32, beat: f32, aa: f32, tint: vec3f, size: f32) -> vec3f {
    var rr: f32 = dot(d,d);
    if (rr > 0.18) { return vec3f(0.0); }
    var pulse: f32 = pow(0.5+0.5*cos(beat-1.34*path),12.0);
    var radius: f32 = 0.021*size;
    var w: f32 = radius*radius+0.38*aa*aa;
    var core: f32 = exp(-rr/w)*radius*radius/w;
    var glow: f32 = exp(-rr*100.0/(size*size));
    return (0.78+2.2*pulse)*((tint+vec3f(0.75))*3.6*core+tint*0.19*glow);
}

fn starGraph(q: vec2f, layer: f32, phase: f32, px: f32) -> vec3f {
    var span: f32 = 0.44-0.12*layer;
    var cell: f32 = floor(q.x/span+0.37*layer);
    var seed: f32 = hashCell(vec2f(cell,231.0+layer));
    var r: f32 = hashCell(vec2f(cell,321.0+layer));
    var origin: vec2f = vec2f((cell+0.5-0.37*layer)*span,0.229+0.155*r);
    var scale: f32 = span*(0.066+0.051*seed);
    var delta: vec2f = (q-origin)/scale;
    if (dot(delta,delta) > 17.5) { return vec3f(0.0); }
    var angle: f32 = 4.7*seed+2.4*r+0.14*sin(phase+cell);
    var p: vec2f = spin(delta,-angle);
    var aa: f32 = px/scale;
    var beat: f32 = 3.0*phase+17.0*r;
    var tint: vec3f = spectrum(0.12+0.39*seed+0.065*sin(phase+cell))+vec3f(0.09,0.12,0.19);
    var prev: vec2f = vec2f(-2.21,0.65*(r-0.5));
    var path: f32 = 0.0;
    var light: vec3f = starNode(p-prev,path,beat,aa,tint,1.1);
    for (var j: i32 = 1; j <= 5; j++) {
        var i: f32 = f32(j);
        var a: f32 = hashCell(vec2f(cell,411.0+13.0*layer+i));
        var b: f32 = hashCell(vec2f(cell,531.0+13.0*layer+i));
        var node: vec2f = vec2f(-2.24+0.87*i+0.37*(b-0.5),1.43*(a-0.5));
        node += 0.12*vec2f(cos(phase+7.0*b),sin(phase+9.0*a));
        var lastPath: f32 = path;
        path += length(node-prev);
        // Reject whole branches before shading individual wires and stars.
        if (p.x < node.x-2.0 || p.x > node.x+2.4) { prev = node; continue; }
        if (abs(p.y) < 1.27) {
            light += starLink(p,prev,node,lastPath,path,beat,aa,tint,1.0);
            light += starNode(p-node,path,beat,aa,tint,0.78+1.18*b*b);
        }
        if (j < 5 && (j == 2 || b > 0.56)) {
            var side: f32 = 2.0*step(0.5,a)-1.0;
            var leaf: vec2f = node+vec2f(0.91*(r-b),side*(0.54+0.83*b));
            var branch: f32 = path+length(leaf-node);
            light += starLink(p,node,leaf,path,branch,beat,aa,tint,0.78);
            light += starNode(p-leaf,branch,beat,aa,tint,0.85+0.42*a);
            if (b > 0.68) {
                light += starLink(p,prev,leaf,lastPath,branch,beat,aa,tint,0.45);
            } else {
                var tip: vec2f = leaf+vec2f(0.48+0.45*a,side*(r-0.28));
                tip *= min(1.0,3.48/max(0.01,length(tip)));
                light += starLink(p,leaf,tip,branch,branch+length(tip-leaf),beat,aa,tint,0.71);
                light += starNode(p-tip,branch+length(tip-leaf),beat,aa,tint,0.78);
            }
        }
        prev = node;
    }
    return light*(1.0-0.48*layer)*(0.48+0.66*uniforms.power);
}

fn scene(uv: vec2f, px: f32) -> vec4f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec3f = camera(phase);
    var ray: vec3f = sight(uv,phase);
    var hit: Hit = garden(eye,ray,160.0);
    var plane: f32 = terrain(eye,ray,hit.t);
    var dist: f32 = min(plane,hit.t);
    var sky: vec2f = ray.xy/ray.z;
    var haze: f32 = exp(-5.8*abs(sky.y-0.027));
    var curtains: f32 = noise2(vec2f(14.0*sky.x+0.63*sky.y+sin(phase),sky.y*0.6+cos(phase)));
    var air: vec3f = spectrum(0.48+0.26*sin(3.1*sky.x+phase))*(0.021+0.11*curtains*curtains);
    var col: vec3f = air*haze+vec3f(0.001,0.001,0.004);
    // Place the charts beyond the last ridge. The skyline, glass and ground
    // occlude them before the foreground sparks are composited.
    if (dist >= 160.0 && sky.y > 0.045) {
        var offset: vec2f = eye.xy-eye.z*sky;
        col += starGraph(sky+offset/174.0,0.0,phase,px/1.08);
        col += starGraph(sky+offset/315.0,1.0,phase,px/1.08);
    }
    if (hit.t < 160.0 && hit.t <= plane) {
        col = glass(hit,ray,eye+dist*ray,phase,px*dist);
        col = mix(col,air*(0.39+haze),1.0-exp(-0.00013*dist*dist));
    } else if (plane < 160.0) {
        var p: vec3f = eye+plane*ray;
        var tile: vec4f = floorCell(p.xz,phase);
        var wave: f32 = 0.5+0.5*sin(0.82*p.x+0.41*p.z-3.0*phase+1.3*sin(p.z*0.45+phase));
        var width: f32 = 0.003+0.026*uniforms.fissure*(0.25+wave);
        var aa: f32 = max(0.001,plane*px*0.42/max(0.24,-ray.y));
        var core: f32 = (1.0-smoothstep(width,width+aa,tile.z))*width/(width+aa*0.42);
        var light: f32 = (core*6.2+0.15*exp(-tile.z*25.0))*(0.09+2.0*wave*wave);
        var lift: f32 = 0.5+0.5*sin(phase*2.0+tile.w*19.0);
        // A narrow polished lip catches a second reflection outside the hot seam.
        var rim: f32 = exp(-abs(tile.z-width-0.012)*49.0);
        var slope: f32 = 0.12+0.37*lift+0.41*rim;
        var tilt: vec2f = tile.xy*slope+0.09*vec2f(sin(tile.w*91.0+phase),cos(tile.w*67.0-phase));
        var n: vec3f = normalize(vec3f(tilt.x,1.0,tilt.y));
        var r: vec3f = reflect(ray,n);
        var fresnel: f32 = pow(1.0-clamp(-dot(n,ray),0.0,1.0),5.0);
        var reflectance: f32 = uniforms.gloss*(0.14+0.46*fresnel);
        var tint: vec3f = spectrum(0.42+0.29*sin(p.x*0.21+phase)+0.12*tile.w);
        var reflected: vec3f = studio(r,phase,min(0.08,0.23*aa));
        if (r.y > 0.02 && plane < 34.0) {
            var origin: vec3f = p+0.04*r;
            var mirror: Hit = garden(origin,r,48.0);
            if (mirror.index >= 0) {
                var footprint: f32 = (plane+mirror.t)*px;
                var reflection: vec3f = glass(mirror,r,origin+r*mirror.t,phase,footprint);
                reflected = mix(reflected,reflection,1.0-smoothstep(23.0,34.0,plane));
            }
        }
        // Attenuate the light leaking through the ground beneath each rooted cluster.
        var contact: f32 = 0.0;
        for (var row: i32 = 0; row < 3; row++) {
            var j: f32 = f32(row);
            var column: f32 = clamp(floor((p.x-4.1*j)/11.0+4.0),0.0,7.0);
            var k: f32 = column+8.0*j;
            var base: vec2f = vec2f((column-3.5)*11.0+4.1*j,10.0+15.0*j+5.2*sin(k*4.7));
            var h: f32 = (1.0+2.3*hashCell(vec2f(k,11.0)))*(1.0+0.72*j);
            var offset: vec2f = (p.xz-base)/h;
            if (k < 22.0) { contact += exp(-6.0*dot(offset,offset)); }
        }
        var opening: f32 = 1.0-0.85*min(1.0,contact);
        col = reflected*reflectance+tint*(light+0.12*rim*wave)*uniforms.power*opening;
        col += air*0.32*pow(1.0+ray.y,4.0);
        col = mix(col,air,1.0-exp(-0.00071*plane*plane));
    }
    col += underglow(eye,ray,dist,phase);
    var ranges: vec4f = skyline(col,dist,eye,ray,phase,px);
    col = ranges.rgb;
    dist = ranges.a;
    return vec4f(plankton(col,eye,ray,dist,phase,px),dist);
}

fn draw(pixel: vec2f) -> vec4f {
    var dims: vec2f = max(vec2f(1.0),floor(uniforms.resolution*1.0));
    var px: f32 = max(1.0,1.28*uniforms.resolution.y/uniforms.resolution.x)/dims.y;
    return scene((pixel-0.5*dims)*px,px);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
