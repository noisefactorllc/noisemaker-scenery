// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    bloom: f32,
    sunset: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;
@group(0) @binding(2) var standTex: texture_2d<f32>;
@group(0) @binding(3) var windrowTex: texture_2d<f32>;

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

fn flank(v: f32) -> f32 { return step(0.0,v)*2.0-1.0; }
fn pathX(z: f32) -> f32 {
    var k: f32 = 0.628318531*z;
    return 0.274*sin(k)+0.084*sin(2.0*k-0.79);
}
fn soilAt(x: f32) -> f32 { return 0.061*x+0.041*abs(x); }
fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = 10.0*fract(uniforms.time)+0.327*(uniforms.approach-0.5);
    return vec3f(0.831*pathX(z)+0.203*(uniforms.travel-0.5)+0.051*sin(t*2.0),0.978+0.267*(uniforms.altitude-0.59)+0.037*sin(t*3.0),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    film = turn(film,0.013*cos(2.0*t+0.5));
    var yz: vec2f = turn(vec2f(film.y,0.954),0.081+0.019*sin(t+0.86));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.103*(uniforms.travel-0.5)-0.021*cos(t)+0.023*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.497,0.119+0.061*uniforms.sunset,1.0)); }
fn draw(uv: vec2f) -> vec4f {
    var ray: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var back: vec4f = textureLoad(worldTex,vec2i(uv*vec2f(textureDimensions(worldTex,0))),0);
    var t: f32 = wave();
    var inv: f32 = 1.0/ray.z;
    var solar: f32 = length(ray-sun());
    var glow: f32 = exp(-5.73*solar);
    var first: f32 = floor(eye.z*6.0);
    var trans: f32 = 1.0;
    var depth: f32 = back.a;
    var color: vec3f = vec3f(0.0);
    var unit: f32 = 0.717/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    var ySlope: f32 = ray.y-soilAt(ray.x);
    // The ground is convex. Its two slopes give a lower bound on
    // clearance along the ray, even when it crosses the path.
    var gap: f32 = eye.y-soilAt(eye.x)-0.91;
    var start: i32 = 0;
    if (gap>0.0) {
        start = 56;
        if (ySlope<0.0) {
            var entry: f32 = min(10.0,gap*ray.z/max(0.00001,-ySlope));
            start = max(0,i32(floor(6.0*entry))-1);
        }
    }
    if (start<56) {
        for (var j: i32 = start; j<56; j++) {
            var index: f32 = first+f32(j);
            var row: f32 = index-60.0*floor(index/60.0);
            var gusts: vec4f = textureLoad(windrowTex,vec2i(j,0),0);
            var z: f32 = gusts.x;
            var d: f32 = (z-eye.z)*inv;
            if (d>=back.a || trans<0.019) { break; }
            if (d<0.109) { continue; }
            var p: vec2f = eye.xy+d*ray.xy;
            var y: f32 = p.y-soilAt(p.x);
            if (y>0.917 || y< -0.039) { continue; }
            var phase: f32 = t*2.0+row*0.314159265+0.691*p.x;
            var gust: f32 = uniforms.wind*sin(phase)+gusts.z;
            var lane: f32 = gusts.y;
            var x: f32 = p.x-sq(y)*(0.391*gust+0.771*(lane-0.41))-0.189*y*gusts.w;
            var ax: f32 = x*32.0+512.0;
            var i: i32 = i32(floor(ax));
            var blur: f32 = min(0.009,d*unit);
            if (i< -1 || i>1024) { continue; }
            for (var k: i32 = -1; k<=1; k++) {
                if (i+k<0 || i+k>=1024) { continue; }
                var plant: vec4f = textureLoad(standTex,vec2i(i+k,i32(row)),0);
                if (plant.x<0.029 || y>plant.x+blur) { continue; }
                var a: f32 = plant.w;
                var fy: f32 = y/plant.x;
                var u: f32 = sat(fy);
                var offset: f32 = (ax-f32(i+k)-0.5)/32.0+(a-0.5)*0.0121-y*plant.y*0.329;
                var w: f32 = 0.00047+(0.0017+0.0021*a)*(1.0-u);
                if (abs(offset)>0.032+blur) { continue; }
                var r: f32 = abs(offset)-w;
                var fan: f32 = abs(offset+(a-0.5)*0.0093*(1.0-u));
                var curl: f32 = (0.0211-0.01*u)*sin(fy*5.37+a*5.911);
                var leaf: f32 = abs(fan-abs(curl))-0.00497*(1.0-u);
                leaf = max(leaf,y-plant.x*(0.47+0.291*a));
                var ear: f32 = smoothstep(0.883,0.961,u)*step(0.867,a);
                var hull: f32 = fract(71.13*fy+71.13*offset+a*7.31);
                r -= ear*sqrt(sat(10.0*(1.0-u)))*(0.0017+0.0021*hull);
                r = min(r,leaf);
                if (r>blur) { continue; }
                var flame: f32 = sat((a-0.31)*1.61);
                var face: f32 = sat(0.53+0.41*gust+0.29*a-offset*53.1);
                var green: vec3f = mix(vec3f(0.037,0.061,0.009),vec3f(0.369,0.339,0.041),sq(face));
                var straw: vec3f = mix(vec3f(0.293,0.107,0.009),vec3f(1.491,0.683,0.141),face);
                var blade: vec3f = mix(green,straw,sq(flame)*smoothstep(0.357,0.821,u));
                blade *= (0.43+1.931*sq(u))*plant.z*(0.751+0.791*lane);
                blade += vec3f(1.911,1.071,0.271)*(0.197+3.731*glow)*sq(ear*hull+0.271*face);
                var speckle: f32 = hashCell(floor(vec2f(y*371.0,ax*13.71+3.73*y)));
                var awn: f32 = sq(sq(sat(r*93.11+0.911)));
                blade *= 0.491+0.861*speckle;
                blade += vec3f(2.871,1.173,0.193)*sq(plant.z)*awn*sq(u)*sq(speckle);
                var cover: f32 = (1.0-smoothstep(-blur,blur,r))*smoothstep(0.113,0.531,d);
                cover *= (1.0-smoothstep(7.13,9.071,z-eye.z))*smoothstep(-0.033,0.019,y);
                color += trans*cover*blade;
                trans *= 1.0-cover;
                if (trans<0.53) { depth = min(d,depth); }
            }
        }
    }
    color += trans*back.rgb;
    var delta: vec3f = ray-sun();
    var angle: f32 = atan2(delta.y,delta.x+0.000001);
    var beams: f32 = pow(abs(cos(5.0*angle)),21.0)*exp(-12.0*solar);
    var light: f32 = 0.063+0.771*smoothstep(0.591,6.37,depth);
    var air: vec3f = vec3f(2.89,1.13,0.141)*(0.111*glow*light+1.311*beams*light);
    air += vec3f(4.11,1.717,0.491)*exp(-27.0*solar);
    return vec4f(color+air,depth);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
