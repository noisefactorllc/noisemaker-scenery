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
    ascend: f32,
    bankAngle: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var worldTex: texture_2d<f32>;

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

fn expose(c: vec3f) -> vec3f {
    var light: vec3f = max(c,vec3f(0.0));
    var peak: f32 = max(light.r,max(light.g,light.b));
    var y: f32 = dot(light,vec3f(0.24,0.68,0.08));
    var hot: f32 = smoothstep(1.2,6.0,y);
    var x: vec3f = mix(light,vec3f(y),0.26*hot);
    var film: vec3f = x*(x+vec3f(0.046))/(x*(x+vec3f(0.25))+vec3f(0.32));
    var colorGain: vec3f = light*((peak+0.065)/(peak*(peak+0.29)+0.28));
    return sqrt(mix(film,colorGain,0.22-0.17*hot));
}



// The procession ascends on a rising curve. Keep the distant bends
// in the same frame as the nearest steps and the wind-carved valley.
fn procession(z: f32, t: f32) -> f32 {
    var a: f32 = 0.197*z+0.471*sin(t)+0.131*cos(2.0*t);
    return 0.061*z-(2.17+0.041*z)*sin(a)+0.37*sin(t*2.0+0.051*z);
}

fn camera() -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var z: f32 = 0.78*(uniforms.approach-0.5);
    return vec3f(0.53*procession(z,t)+0.197+0.82*(uniforms.travel-0.5),0.961+0.539*uniforms.altitude+0.023*sin(t*16.0),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.29);
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    film = turn(film,0.064*uniforms.bankAngle*sin(phase+0.37));
    var yz: vec2f = turn(vec2f(film.y,0.947),-(0.214+0.033*sin(phase*2.0)));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.021+0.019*cos(phase+0.71));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
// World-aligned sheets, each with its own wind phase and focus distance.
fn scatter(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var light: vec3f = vec3f(0.0);
    for (var k: i32 = 0; k < 7; k++) {
        var z: f32 = f32(k)*2.45+1.5;
        var dist: f32 = (z-eye.z)/max(0.05,ray.z);
        if (dist <= 0.25 || dist >= depth) { continue; }
        var p: vec2f = eye.xy+ray.xy*dist;
        var span: f32 = 0.56+0.04*z;
        var flow: vec2f = (p-(vec2f(1.3*sin(t+z),0.56*cos(t*2.0+z))))/span+vec2f(z*17.0);
        var cell: vec2f = floor(flow);
        var id: f32 = hashCell(cell);
        var shift: vec2f = vec2f(id,hashCell(cell+vec2f(3.0,27.0)));
        var delta: vec2f = fract(flow)-vec2f(0.5)-(shift-vec2f(0.5))*0.51;
        delta += vec2f(sin(t*2.0+id*42.0),cos(t+id*75.0))*0.078;
        var blur: f32 = 0.0024*abs(dist-6.0*uniforms.focus-1.2);
        var rad: f32 = (0.0027+0.004*id+blur+dist*0.00074)/span;
        var r: f32 = dot(delta,delta)/sq(rad);
        var shine: f32 = sq(sq(0.5+0.5*sin(3.0*t+id*73.0)));
        var fade: f32 = (1.0-smoothstep(0.101,0.159,length(delta)))*smoothstep(0.25,1.35,dist)*smoothstep(0.0,0.44,depth-dist);
        light += vec3f(0.347,0.491,1.931)*(exp(-r)+0.058*exp(-0.14*r))*fade*shine/(1.0+blur*82.0);
    }
    return light*uniforms.motes*0.51;
}


// A sheaf of inclined dust sheets flows along the falling arc. The
// horizontal transport happens before the bend, never across the plume.
fn stardust(eye: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var sum: vec3f = vec3f(0.0);
    for (var j: i32 = 0;j<7;j++) {
        var k: f32 = f32(j)-3.0;
        var d: f32 = (7.51+k*0.331-eye.z-0.429*eye.x)/max(0.01,ray.z+0.429*ray.x);
        if (d<0.51 || d>depth+0.11) { continue; }
        var p: vec3f = eye+ray*d;
        var y: f32 = 1.811-0.541*p.x+0.043*k+0.271*sin(p.x*1.117+t+0.441*k);
        var gap: f32 = p.y-y;
        if (abs(gap)>1.27) { continue; }
        var u: f32 = p.x*1.31+k*13.13;
        var ribbon: f32 = exp(-sq(gap*4.71));
        var wind: f32 = 0.57+0.43*sin(2.0*u-3.0*t);
        var fog: f32 = ribbon*(0.113+wind)*0.056;
        var scale: f32 = 9.1+0.89*k;
        var st: vec2f = vec2f(p.x*scale-t*6.366197724,gap*scale)+vec2f(59.0*k);
        var cell: vec2f = floor(st);
        var seed: vec2f = vec2f(cell.x-40.0*floor(cell.x/40.0),cell.y);
        var id: f32 = hashCell(seed);
        var local: vec2f = fract(st)-vec2f(0.5)-0.409*(vec2f(id,hashCell(seed+vec2f(17.0,31.0)))-vec2f(0.5));
        var blur: f32 = 0.008*abs(d-5.0-6.0*uniforms.focus);
        var rad: f32 = min(0.103,0.051+0.043*id+blur);
        var radius: f32 = dot(local,local)/sq(rad);
        var glint: f32 = (exp(-radius)+0.073*exp(-0.1*radius))/(1.0+7.1*blur);
        var pulse: f32 = sq(sq(0.51+0.49*sin(t*4.0+id*63.117)))*smoothstep(0.47,0.91,id);
        var flow: f32 = (0.421+1.69*wind)*pulse*exp(-sq(gap*2.19));
        var nova: f32 = smoothstep(0.917,0.99,id);
        glint += nova*(3.611*exp(-0.551*radius)+0.37*exp(-0.209*radius));
        // Compact support keeps the whole halo inside its jittered cell.
        glint *= 1.0-smoothstep(0.171,0.287,length(local));
        var visible: f32 = smoothstep(-0.107,0.29,depth-d)*smoothstep(0.251,1.37,p.y+0.71);
        sum += visible*(vec3f(0.007,0.137,0.911)*fog+vec3f(0.491,1.47,5.331)*flow*glint);
    }
    return sum*uniforms.motes;
}

fn draw(uv: vec2f) -> vec4f {
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(worldTex,0)));
    var sampleColor: vec4f = textureLoad(worldTex,pixel,0);
    var radiance: vec3f = sampleColor.rgb+scatter(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    radiance += stardust(camera(),viewRay(uv),sampleColor.a,6.28318530718*fract(uniforms.time));
    var halo: vec3f = vec3f(0.0);
    var hi: vec2i = vec2i(textureDimensions(worldTex,0))-vec2i(1);
    for (var i: i32 = 0; i < 8; i++) {
        var a: f32 = f32(i)*2.39996;
        var delta: vec2f = vec2f(cos(a),sin(a))*(0.96+0.14*f32(i*i))*uniforms.resolution.y/720.0;
        var spill: vec3f = textureLoad(worldTex,clamp(pixel+vec2i(round(delta)),vec2i(0),hi),0).rgb;
        halo += max(spill-vec3f(0.54),vec3f(0.0));
    }
    radiance += halo*0.041;
    var grain: f32 = (hashCell(vec2f(pixel))-0.5)*0.007;
    return vec4f(clamp(expose(radiance)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
