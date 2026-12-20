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
    breath: f32,
    curl: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var strataSampler: sampler;
@group(0) @binding(2) var strataTex: texture_2d<f32>;
@group(0) @binding(3) var topsSampler: sampler;
@group(0) @binding(4) var topsTex: texture_2d<f32>;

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

fn spine(z: f32) -> f32 {
    return 1.831*sin(0.291*z)+0.093*z+8.691*smoothstep(13.0,29.0,z);
}
fn scaleAt(z: f32) -> f32 {
    return 1.0-0.842*smoothstep(11.0,27.0,z);
}
fn crest(z: f32) -> f32 {
    return 0.251*sin(z*0.631)+0.049*z+1.137*smoothstep(16.0,22.0,z)-1.31*smoothstep(22.0,26.3,z);
}
fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(spine(6.3*uniforms.approach-0.27)+0.113+0.591*(uniforms.travel-0.5),1.539+0.846*uniforms.altitude+crest(6.3*uniforms.approach-0.27),6.3*uniforms.approach-0.27);

}

fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.24);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.053*cos(phase));
    var yz: vec2f = turn(vec2f(film.y,0.679),0.228+0.021*sin(phase));
    var xz: vec2f = turn(vec2f(film.x,yz.y),-(0.386*cos(0.291*(6.3*uniforms.approach+2.97))+0.263));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}


fn sun() -> vec3f { return normalize(vec3f(1.213,0.396,1.0)); }

fn layer(uv: vec2f) -> vec4f {
    return textureSampleLevel(strataTex,strataSampler,abs(fract(uv*0.5)*2.0-vec2f(1.0)),0.0);
}

// Low cloud cells have broad convex tops. Shear the turbulent
// boundary with height and carry the wind around a closed orbit.

fn puff(p: vec2f) -> vec4f {
    var uv: vec2f = abs(fract(p*0.5)*2.0-vec2f(1.0));
    return textureSampleLevel(topsTex,topsSampler,(uv*510.999+vec2f(0.5))/512.0,0.0);
}
// Coarser optical-depth probes omit the finest erosion lobe.
fn bulk(p: vec3f) -> f32 {
    var q: vec2f = turn(p.xz,0.367)*0.0243+vec2f(0.23,0.811)+vec2f(0.001,-0.001)*p.y;
    var a: vec4f = puff(q);
    return -5.53+6.71*(a.x-0.48)+2.38*(a.y-0.641)+1.159*(a.z-0.611)+0.53*(a.a-0.633)-p.y;
}
fn liquid(p: vec3f) -> f32 {
    var q: vec2f = turn(p.xz,0.367)*0.0243+vec2f(0.23,0.811)+vec2f(0.001,-0.001)*p.y;
    var a: vec4f = puff(q);
    var b: vec4f = layer(3.81*q+vec2f(-0.016*p.y,0.017*p.y));
    var h: f32 = -5.49+6.71*(a.x-0.48)+2.38*(a.y-0.641)+1.159*(a.z-0.611)+0.772*(b.x-0.5)+0.53*(a.a-0.633);
    return h-p.y;
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*6.28318530718;
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var dir: vec2f = ray.xy/max(0.093,ray.z);
    var wind: vec2f = vec2f(cos(t),sin(t));
    var phase: f32 = sat(dot(ray,sun()));
    var forward: f32 = 0.031/pow(1.5929-1.54*phase,1.5);
    var gold: vec3f = vec3f(1.107,0.579,0.267);
    var high: f32 = fbm(dir*vec2f(4.69,24.3)+0.21*wind);
    high = 0.83*high+0.29*fbm(vec2f(11.3,83.1)*dir+0.13*wind+vec2f(0.36*high));
    var veilLight: f32 = 0.439+1.317*high*high;
    var sky: vec3f = mix(vec3f(0.116,0.164,0.233),gold,exp(-4.69*max(0.0,ray.y)))*veilLight;
    sky += vec3f(1.186,0.804,0.489)*(0.021+0.223*forward+0.174*pow(phase,9.0));
    var barrier: f32 = 165.0;
    for (var k: i32 = 0; k<4; k++) {
        var f: f32 = f32(k);
        var z: f32 = 124.0-21.0*f;
        var q: vec2f = (eye.xy+dir*(z-eye.z))/z;
        var x: f32 = q.x*(3.87-f*0.331)+f*21.13;
        var peak: f32 = fbm(vec2f(x,11.0*f));
        var ridge: f32 = (peak*peak*0.243-0.096)*(1.0-0.103*f);
        var y: f32 = ridge-q.y;
        if (y>0.0) {
            var spire: f32 = fbm(vec2f(9.0*x+11.0*y,17.0*y+6.91*peak));
            var outcrop: vec3f = vec3f(0.296,0.253,0.226)*(0.213+2.14*spire*spire);
            sky = mix(outcrop,gold,(0.176+0.137*(3.0-f))*(0.579+phase*0.391));
            barrier = (z-eye.z)/max(0.093,ray.z);
        }
    }
    var light: vec3f = vec3f(0.0);
    var trans: f32 = 1.0;
    sky = mix(sky,vec3f(0.631,0.347,0.211),1.0-smoothstep(-0.157,-0.049,ray.y));
    // Rock needles punch through the cloud deck. The cloud march ends
    // at each spire, leaving visible vapor between the ridge and the eye.
    if (ray.y<0.143 && ray.y> -0.37) {
        for (var i: i32 = 0; i<3; i++) {
            var k: f32 = f32(i);
            var z: f32 = 64.0-18.3*k;
            var x: f32 = eye.x+dir.x*(z-eye.z);
            var y: f32 = eye.y+dir.y*(z-eye.z);
            var dx: f32 = x-(49.7-4.09*k);
            if (i==2) { dx -= 7.7; }
            var tooth: f32 = 0.619+0.381*cos(dx*2.49+2.91*k);
            var flutes: f32 = 1.0-abs(2.0*fbm(vec2f(x*0.81,k+7.0))-1.0);
            var peak: f32 = -8.84+(9.37+5.89*tooth+2.73*flutes)*exp(-abs(dx)*(0.149+0.029*k));
            peak += 3.1*fbm(vec2f(0.61*x,2.73*k));
            peak -= 2.63*k;
            if (y<peak && ray.z>0.097 && z>eye.z) {
                var fold: f32 = fbm(vec2f((x+0.56*y)*1.4,y*0.313));
                var strata: f32 = fbm(vec2f(2.61*x-1.17*y,1.39*y));
                var air: f32 = 0.13+0.061*(2.0-k)+0.21*phase;
                var rim: f32 = smoothstep(0.0,0.093,peak-y);
                var stone: vec3f = vec3f(0.473,0.418,0.396)*(0.091+0.59*sq(fold)+1.17*sq(strata)*sq(fold));
                sky = mix(sky,mix(stone,gold,air),rim);
                barrier = (z-eye.z)/ray.z;
            }
        }
    }
    var layerDepth: f32 = 0.0;
    if (ray.y<0.057) {
        var nearD: f32 = max(0.43,(eye.y+1.013)/max(0.001,-ray.y));
        var farD: f32 = min(barrier,(eye.y+10.11)/max(0.01,-ray.y));
        var drift: vec3f = vec3f(wind.x*1.61,0.13*sin(2.0*t),wind.y*1.21);
        var d: f32 = nearD;
        var last: f32 = nearD;
        var prev: f32 = -0.09;
        for (var i: i32 = 0; i<34; i++) {
            if (d>farD || trans<0.014) { break; }
            var p: vec3f = eye+d*ray+drift;
            var height: f32 = liquid(p);
            if (height<0.0) {
                last = d;
                prev = height;
                d += max(0.073,0.0047*d-0.351*height);
                continue;
            }
            if (prev<0.0) {
                d = mix(last,d,-prev/(height-prev));
                p = eye+d*ray+drift;
                height = max(0.061,liquid(p));
            }
            prev = height;
            var rho: f32 = sat(1.371*height+0.111);
            var stepLength: f32 = 0.087+0.0037*d+0.212*rho;
            var density: f32 = 2.411*sat(liquid(p+sun()*0.271))+2.029*sat(bulk(p+sun()*0.913))+1.169*sat(bulk(p+sun()*3.17));
            var vis: f32 = exp(-density);
            var absorb: f32 = 1.0-exp(-rho*stepLength*(3.531+2.371*uniforms.veil));
            var rim: f32 = 1.0-exp(-2.31*rho);
            var powder: f32 = 2.0*vis*(1.0-vis*vis);
            var skyFill: vec3f = vec3f(0.071,0.062,0.076)*(0.589+0.921*sat(p.y*0.211+1.91));
            var scatter: vec3f = gold*(0.019+0.343*powder+vis*(1.106+forward))*(0.931+0.371*rim);
            var volume: vec3f = mix(skyFill+scatter,gold,1.0-exp(-0.0036*d));
            d += stepLength;
            light += volume*(trans*absorb);
            layerDepth += d*trans*absorb;
            trans *= 1.0-absorb;
        }
    }
    return vec4f(light+trans*sky,layerDepth+trans*barrier);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
