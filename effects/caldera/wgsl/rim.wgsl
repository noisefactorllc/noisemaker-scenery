// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    eruption: f32,
    wind: f32,
    charge: f32,
    river: f32,
    shimmer: f32,
    embers: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var basinTex: texture_2d<f32>;
@group(0) @binding(2) var crestTex: texture_2d<f32>;
@group(0) @binding(3) var prefixTex: texture_2d<f32>;
@group(0) @binding(4) var silhouetteTex: texture_2d<f32>;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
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

fn sat(a: f32) -> f32 {
    return clamp(a,0.0,1.0);
}

fn sq(x: f32) -> f32 {
    return x*x;
}

fn unit(a: f32) -> vec2f {
    return vec2f(cos(a),sin(a));
}

fn spin(p: vec2f, a: f32) -> vec2f {
    var cs: vec2f = unit(a);
    return vec2f(dot(vec2f(cs.x,-cs.y),p),dot(cs.yx,p));
}

fn lineDist(p: vec2f, a: vec2f, b: vec2f) -> f32 {
    var v: vec2f = b-a;
    return length(p-a-v*sat(dot(p-a,v)/max(1e-9,dot(v,v))));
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

fn summit(pixel: vec2f) -> vec2f {
    return view(pixel)/(0.85+0.34*uniforms.approach)+vec2f(0.279*(uniforms.travel-0.5),0.091*(uniforms.altitude-0.5)+0.076);
}
fn blast(t: f32) -> f32 {
    return 0.31+0.39*uniforms.eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

fn rimEye() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.178*(uniforms.travel-0.5)+0.026*sin(phase),0.244+0.057*(uniforms.altitude-0.5),0.147*(uniforms.approach-0.5));
}
// Crack moving lava rafts along their Voronoi boundaries. Wrapping
// cell identities downstream keeps the flow continuous on every cycle.
fn rafts(q: vec2f) -> f32 {
    var cell: vec2f = floor(q);
    var st: vec2f = fract(q);
    var first: f32 = 9.0;
    var second: f32 = 9.0;
    for (var i: i32 = 0; i<9; i++) {
        var o: vec2f = vec2f(f32(i%3),f32(i/3))-vec2f(1.0);
        var id: vec2f = cell+o;
        id.y = 4.0*fract(id.y*0.25);
        var jitter: vec2f = vec2f(hashCell(id),hashCell(id+vec2f(0.0,239.0)));
        var u: vec2f = o+vec2f(0.07)+0.86*jitter-st;
        var d: f32 = dot(u,u);
        second = min(second,max(first,d));
        first = min(first,d);
    }
    return sqrt(second)-sqrt(first);
}
fn clinker(point: vec3f, n: vec3f, data: vec4f, t: f32, power: f32) -> vec3f {
    var q: vec2f = point.xz+vec2f(0.21,0.77)*point.y;
    var z: f32 = point.z;
    var radius: f32 = length(point.xz-vec2f(0.0,1.0));
    var cooled: f32 = noise2(q*137.0);
    var rock: f32 = fbm(q*241.0+vec2f(1.23*cooled));
    var grit: f32 = noise2(q*711.0);
    var fleck: f32 = noise2(q*vec2f(1231.0,941.0));
    var eye: vec3f = rimEye();
    var px: f32 = (z-eye.z)*scaleView()/((1.0-eye.z)*(0.85+0.34*uniforms.approach));
    var footprint: f32 = px/max(0.24,abs(dot(n,normalize(eye-point))));
    grit = mix(grit,0.5,smoothstep(0.37,1.47,711.0*footprint));
    fleck = mix(fleck,0.5,smoothstep(0.31,1.27,1231.0*footprint));
    rock = mix(rock,0.51,0.71*smoothstep(0.43,1.36,241.0*footprint));
    var crust: f32 = 0.521*rock+0.264*grit+0.215*fleck;
    var normal: vec3f = normalize(n+vec3f(crust-0.61,0.196*(fleck-0.41),grit-0.57)*0.891);
    var key: f32 = sat(dot(normal,vec3f(0.461,0.774,-0.421)));
    var rim: f32 = sat(dot(normal,vec3f(0.271,0.519,0.81)));
    var flake: f32 = sq(sat(1.0-abs(2.0*rock-1.0)));
    var albedo: f32 = (0.039+0.961*sq(data.z))*(0.37+1.46*crust);
    var shade: vec3f = vec3f(0.019,0.023,0.041)*albedo*(0.142+key+0.71*rim);
    shade += vec3f(0.041,0.056,0.081)*sq(sq(key))*sq(crust)*flake;
    if (point.z<0.521) {
        var view: f32 = 1.0-smoothstep(0.31,0.496,z);
        var edge: f32 = sat(0.091+2.191*(crust-0.37));
        var hard: f32 = sq(sq(sat(dot(normal,vec3f(0.473,0.781,0.402)))));
        // The folded glassy faces pick up the vent at grazing angles.
        var toEye: vec3f = normalize(eye-point);
        var source: vec3f = normalize(vec3f(0.0,0.141,1.0)-point);
        var halfRay: vec3f = normalize(source+toEye);
        var incidence: f32 = sat(dot(normal,source));
        var fresnel: f32 = sq(1.0-sat(dot(normal,toEye)));
        var facet: f32 = sq(sq(sq(sat(dot(normal,halfRay)))));
        var gloss: f32 = mix(facet*facet,sq(facet*facet),sat(0.37+flake-0.73*grit));
        var basalt: vec3f = vec3f(0.031,0.042,0.069)*(0.39+0.79*key)*sq(data.z)*edge;
        basalt += vec3f(0.217,0.291,0.427)*sq(hard)*sq(edge)*sq(grit);
        basalt += vec3f(0.411,0.093,0.017)*power*incidence*gloss*(0.31+fresnel)*edge;
        shade = mix(shade,basalt,view);
    }
    var lava: f32 = data.y;
    var hot: f32 = glow(data.w,0.039);
    var spray: f32 = 1.0-smoothstep(0.029,0.141,radius);
    shade += vec3f(0.311,0.029,0.014)*pow(sat(1.0-radius*3.1),2.0)*power*sq(rock);
    shade += vec3f(0.031,0.006,0.001)*hot*sq(crust)*uniforms.river*smoothstep(0.0,0.091,1.0-z);
    if (lava>0.002) {
        var progression: f32 = 4.0*fract(uniforms.time);
        var bed: vec2f = vec2f(data.w*63.7,point.z*21.0+progression);
        var fold: f32 = sin(bed.y*3.14159265+2.47*cooled+bed.x*4.16);
        var face: f32 = rafts(bed+vec2f(0.43*fold+0.83*cooled,0.417*cooled+0.29*crust));
        var fissure: f32 = glow(face,0.023+0.041*uniforms.river)+0.67*glow(lava-0.43,0.147);
        var skin: f32 = 1.0-smoothstep(0.081,0.201,face-0.174*cooled+0.071*fold);
        var pulse: f32 = 0.561+0.439*sin(39.0*z+3.0*t+3.71*cooled);
        var heat: f32 = lava*(0.37+0.719*uniforms.river)*(0.061+0.18*skin+1.351*fissure)*(0.641+0.491*pulse);
        shade += vec3f(2.89,0.213,0.009)*heat+vec3f(1.297,0.91,0.133)*sq(heat);
    }
    var haze: f32 = smoothstep(0.36,1.93,z);
    shade = mix(shade,vec3f(0.008,0.011,0.024)*(0.86+0.341*cooled),0.91*haze);
    shade += vec3f(0.754,0.073,0.027)*spray*power*(0.269+crust);
    return shade;
}
fn rangeAt(row: f32) -> f32 {
    var u: f32 = row/447.0;
    return 0.131+0.45*u+1.284*u*u;
}
fn skyColor(screen: vec2f, t: f32) -> vec3f {
    var p: vec2f = screen+vec2f(-0.121*(uniforms.travel-0.5),0.0);
    var chop: f32 = fbm(p*vec2f(3.39,9.74)+unit(t)*0.263);
    // The ash veil shears up over the distant ridges.
    var loft: f32 = fbm(p*vec2f(6.19,7.41)+0.211*unit(t));
    var driftY: f32 = 0.029*(loft-0.5)+0.017*sin(3.07*p.x+1.3*chop);
    var streak: vec2f = vec2f(4.31*p.x,26.71*(p.y+driftY))+vec2f(1.13*chop,1.31*chop);
    var cirrus: f32 = fbm(streak+unit(t)*0.13);
    var h: f32 = p.y-0.117+0.69*driftY+0.031*(chop-0.5)+0.0027*sin(9.0*p.x);
    var sky: vec3f = mix(vec3f(0.091,0.141,0.279),vec3f(0.016,0.032,0.079),smoothstep(0.01,0.437,h));
    var mist: f32 = 0.43+0.69*smoothstep(0.341,0.749,cirrus+0.16*chop);
    sky = sky*mist+vec3f(0.186,0.221,0.313)*glow(h,0.071)*sq(cirrus);
    sky += vec3f(0.342,0.247,0.143)*glow(h-0.017,0.043)*sq(cirrus);
    for (var j: i32 = 0; j<3; j++) {
        var k: f32 = f32(j);
        var x: f32 = clamp(screen.x*493.0+703.5,0.0,1406.99);
        var horizon: vec2f = mix(textureLoad(silhouetteTex,vec2i(i32(x),j),0).xy,textureLoad(silhouetteTex,vec2i(i32(x)+1,j),0).xy,fract(x));
        var peak: f32 = horizon.x;
        var jag: f32 = horizon.y;
        var rock: vec3f = vec3f(0.033,0.049,0.097)*(1.36-0.48*k)*(0.76+0.47*jag);
        sky = mix(sky,rock,ink(p.y-peak,0.0039));
    }
    return sky;
}
// Height is stored in vent-centred projection. Recover the local
// world-space tangent using a pair of adjacent profile samples.
fn terrainPoint(eye: vec3f, i: f32, j: f32, elevation: f32) -> vec3f {
    var z: f32 = rangeAt(j);
    var blend: f32 = (z-eye.z)/(1.0-eye.z);
    return vec3f(mix(eye.xy,vec2f((i-703.5)/493.0,elevation),blend),z);
}
fn terrain(p: vec2f, t: f32, power: f32) -> vec4f {
    var eye: vec3f = rimEye();
    var x: f32 = clamp(p.x*493.0+703.5,1.0,1405.99);
    var col: i32 = i32(x);
    var f: f32 = fract(x);
    if (p.y<0.371) {
        var start: i32 = 0;
        var stop: i32 = 28;
        for (var i: i32 = 0; i<5; i++) {
            if (start>=stop) { break; }
            var mid: i32 = (start+stop)/2;
            var l: vec4f = textureLoad(prefixTex,vec2i(col,mid/4),0);
            var r: vec4f = textureLoad(prefixTex,vec2i(col+1,mid/4),0);
            if (mix(l[mid%4],r[mid%4],f)<p.y) { start = mid+1; }
            else { stop = mid; }
        }
        for (var j: i32 = start; j<28; j++) {
            var a: vec4f = textureLoad(crestTex,vec2i(col,j),0);
            var b: vec4f = textureLoad(crestTex,vec2i(col+1,j),0);
            var line: vec4f = mix(a,b,f)-vec4f(p.y);
            if (max(max(line.x,line.y),max(line.z,line.w))<0.0) { continue; }
            for (var k: i32 = 0; k<16; k++) {
                if (line[k/4]<0.0) { continue; }
                var row: i32 = j*16+k;
                var ij: vec2i = vec2i(col,row);
                var lo: vec4f = textureLoad(basinTex,ij,0);
                var hi: vec4f = textureLoad(basinTex,ij+vec2i(1,0),0);
                var data: vec4f = mix(lo,hi,f);
                if (data.x<p.y) { continue; }
                var prev: i32 = max(row-1,0);
                var l: vec4f = textureLoad(basinTex,vec2i(col,prev),0);
                var r: vec4f = textureLoad(basinTex,vec2i(col+1,prev),0);
                var old: vec4f = mix(l,r,f);
                var u: f32 = sat((p.y-old.x)/max(data.x-old.x,0.0000001));
                var surface: vec4f = mix(old,data,u);
                var y: f32 = f32(row)-1.0+u;
                var point: vec3f = terrainPoint(eye,x,y,p.y);
                var side: vec3f = terrainPoint(eye,x,f32(row),data.x)-terrainPoint(eye,x,f32(prev),old.x);
                var east: vec3f = vec3f((point.z-eye.z)/((1.0-eye.z)*493.0),mix(r.x-l.x,hi.x-lo.x,u)*(point.z-eye.z)/(1.0-eye.z),0.0);
                var n: vec3f = normalize(cross(side,east)+vec3f(0.0,0.000000001,0.0));
                var shade: vec3f = clinker(point,n,surface,t,power);
                return vec4f(shade,point.z);
            }
        }
    }
    return vec4f(skyColor(p,t),2.3);
}

// The alpha channel carries the first rock hit to the ash integrator.
fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = summit(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var power: f32 = blast(t);
    var nearHit: vec4f = terrain(p,t,power);
    var x: f32 = clamp(p.x*493.0+703.5,1.0,1405.99);
    var l: f32 = textureLoad(prefixTex,vec2i(i32(x),6),0).w;
    var r: f32 = textureLoad(prefixTex,vec2i(i32(x)+1,6),0).w;
    var dist: f32 = p.y-mix(l,r,fract(x));
    var aa: f32 = scaleView()/(0.85+0.34*uniforms.approach);
    if (abs(dist)<aa+abs(r-l)) {
        var a: vec4f = terrain(p+aa*vec2f(0.227,0.394),t,power);
        var b: vec4f = terrain(p-aa*vec2f(0.227,0.394),t,power);
        nearHit = vec4f((a.rgb+b.rgb+nearHit.rgb)*0.33333333,nearHit.a);
    }
    return nearHit;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
