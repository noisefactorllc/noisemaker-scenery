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
@group(0) @binding(1) var sceneTex: texture_2d<f32>;
@group(0) @binding(2) var fountainTex: texture_2d<f32>;
@group(0) @binding(3) var sparkTex: texture_2d<f32>;
@group(0) @binding(4) var rimTex: texture_2d<f32>;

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

fn sampleScene(pixel: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(sceneTex,0));
    var q: vec2f = pixel*vec2f(size)/uniforms.resolution-vec2f(0.5);
    var f: vec2f = fract(q);
    var i: vec2i = clamp(vec2i(floor(q)),vec2i(0),size-vec2i(1));
    var j: vec2i = clamp(vec2i(floor(q))+vec2i(1),vec2i(0),size-vec2i(1));
    return mix(mix(textureLoad(sceneTex,i,0),textureLoad(sceneTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(sceneTex,vec2i(i.x,j.y),0),textureLoad(sceneTex,j,0),f.x),f.y);
}

fn summit(pixel: vec2f) -> vec2f {
    return view(pixel)/(0.85+0.34*uniforms.approach)+vec2f(0.279*(uniforms.travel-0.5),0.091*(uniforms.altitude-0.5)+0.076);
}
fn blast(t: f32) -> f32 {
    return 0.31+0.39*uniforms.eruption+0.45*sq(sq(0.5+0.5*cos(3.0*t-0.24)));
}

// Each pressure front travels from the throat into the ash. Trailing
// fronts refract the cloud through a thinning shell of condensate.
fn eruptionFront(p: vec2f, t: f32) -> f32 {
    var age: f32 = fract(3.0*fract(uniforms.time)+0.059);
    var radius: f32 = 0.049+0.78*age;
    var local: vec2f = vec2f(p.x-p.y*uniforms.wind*0.21,p.y*0.94);
    var radiusWarp: f32 = 0.021*noise2(p*13.0+unit(t*3.0));
    var arc: f32 = length(local)-radius+radiusWarp;
    var gate: f32 = smoothstep(0.0,0.067,age)*(1.0-smoothstep(0.27,0.74,age));
    return gate*smoothstep(-0.05,0.12,p.y)*glow(arc,0.008+age*0.044);
}

fn fountain(base: vec3f, p: vec2f, t: f32, power: f32, rim: f32) -> vec3f {
    if (abs(p.x)>0.216 || p.y< -0.047 || p.y>0.353) { return base; }
    var height: f32 = max(0.0,p.y);
    var stretch: f32 = 0.053+0.111*power;
    var spread: f32 = 0.026+0.269*height;
    var rolling: vec2f = p*vec2f(39.0,32.0)+0.61*unit(5.0*t);
    var clod: f32 = noise2(rolling);
    var mafic: f32 = noise2(rolling*2.41+vec2f(1.71*clod));
    var undulate: f32 = (clod-0.5)*0.23+(mafic-0.5)*0.086;
    var slope: f32 = (p.x-0.081*height*sin(3.0*t)-uniforms.wind*height*height)/spread+undulate;
    var v: f32 = height/stretch;
    var twist: f32 = slope+0.063*sin(12.0*slope-5.0*t+4.7*v);
    var lift: f32 = noise2(vec2f(6.0*twist,2.71*v)+unit(t*4.0));
    var jet: f32 = (0.52+0.49*power)*0.88*lift+0.177*sin(t*6.0+3.7*twist)+0.21;
    var edge: f32 = v+0.41*abs(slope)-jet;
    var knot: f32 = 0.51+0.49*sin(v*24.0+lift*9.0-14.0*t);
    var curls: f32 = noise2(vec2f(twist*22.0+1.7*lift,12.0*v+2.7*knot));
    var fire: f32 = ink(edge-0.216*curls,0.11)*ink(abs(slope)-1.18,0.26);
    var mask: f32 = smoothstep(-0.041,-0.016,p.y-rim)*ink(height-0.265,0.075)*ink(abs(p.x)-0.162,0.046);
    var spray: f32 = smoothstep(0.021,0.295,height);
    var gaps: f32 = smoothstep(0.16,0.69,curls+0.37*knot+0.21*lift-0.29*spray);
    var falls: f32 = fire*gaps*(0.28+0.92*mafic)*(0.104+0.31*sq(knot)+0.96*sq(curls)+0.41*glow(edge,0.06));
    var lava: vec3f = vec3f(2.4,0.179,0.006)*falls+vec3f(2.5,1.23,0.19)*sq(falls)*power;
    lava += vec3f(0.84,0.118,0.006)*glow(slope,0.51)*exp(-4.1*v);
    return base*(1.0-0.52*fire*mask*clod)+lava*mask;
}

// Ground-hugging ash spills over the lip after the incandescent jet.
fn avalanche(base: vec3f, p: vec2f, rim: f32, t: f32, power: f32) -> vec3f {
    var flank: f32 = abs(p.x);
    var height: f32 = p.y-rim;
    if (flank>0.81 || abs(height)>0.187) { return base; }
    var bank: f32 = step(0.0,p.x);
    var age: f32 = fract(3.0*fract(uniforms.time)+0.07*bank-0.043);
    var run: f32 = 0.031+0.244*age*age+0.129*age;
    var wake: f32 = flank-run;
    var falloff: f32 = 1.0-smoothstep(0.61,0.79,flank);
    var gate: f32 = smoothstep(0.01,0.23,age)*(1.0-smoothstep(0.62,0.993,age))*falloff;
    if (gate<0.003) { return base; }
    var q: vec2f = vec2f(wake*9.0+1.81*bank,(height+0.032)*10.1);
    var turbulence: f32 = noise2(q*3.2+unit(t*6.0));
    var eddy: vec2f = q*2.84+0.63*unit(t*6.0+q.x*4.0)+vec2f(turbulence*1.53);
    var h: f32 = fbm(eddy);
    var n: f32 = noise2(eddy+vec2f(-0.21,0.19))-noise2(eddy);
    var d: f32 = length(q*vec2f(0.63,1.26))-0.14-0.79*h;
    var density: f32 = ink(d,0.34)*smoothstep(0.017,0.094,flank)*ink(abs(height)-0.113,0.058);
    var gas: vec3f = vec3f(0.087,0.081,0.119)*(0.63+1.29*h+1.56*n);
    gas += vec3f(0.219,0.061,0.021)*glow(height+0.047,0.051)*sat(0.36+1.72*n)*power;
    gas += vec3f(0.192,0.119,0.104)*glow(d,0.13)*sat(h+0.3*n);
    return mix(base,gas,density*gate*0.91);
}


fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = summit(pixel);
    var t: f32 = 6.2831853*fract(uniforms.time);
    var power: f32 = blast(t);
    var a: f32 = scaleView();
    var n: f32 = 0.71*fbm(vec2f(p.x*16.0,0.0))+0.29*fbm(vec2f(p.x*83.0,22.0));
    var rim: f32 = -0.24*max(0.0,abs(p.x)-0.089)+0.031*(n-0.47)-0.017*glow(p.x,0.034);
    var warp: vec2f = vec2f(2.0*noise2(p*vec2f(38.0,92.0)+unit(4.0*t))-1.0,0.0);
    var shock: f32 = eruptionFront(p,t);
    var displacement: vec2f = warp*uniforms.shimmer*glow(length(p),0.22)*4.2;
    displacement += 0.021*p*shock*power/a;
    var terrainHit: vec4f = textureLoad(rimTex,vec2i(pixel),0);
    var gas: vec4f = sampleScene(pixel+displacement);
    var plumeMask: f32 = smoothstep(0.679,0.708,terrainHit.a);
    var c: vec3f = mix(terrainHit.rgb,terrainHit.rgb*gas.a+gas.rgb,plumeMask);
    c += vec3f(0.131,0.091,0.079)*shock*power*(0.49+0.51*n);
    var rimHeight: f32 = 0.006-0.017*glow(p.x,0.033);
    var front: f32 = smoothstep(0.831,0.979,terrainHit.a);
    var w: f32 = 0.017+0.031*smoothstep(-0.014,0.091,p.y);
    var throat: f32 = (1.0-smoothstep(0.014,0.036,abs(p.y-0.008)))*glow(p.x,w);
    c = mix(c,fountain(c,p,t,power,rimHeight),front*smoothstep(-0.011,0.024,p.y));
    c += vec3f(2.49,0.601,0.037)*throat*(0.369+0.71*power)*front;
    c += vec3f(1.39,0.165,0.001)*power*glow(p.y-rimHeight,0.008)*glow(p.x,0.11)*front*exp(-17.41*abs(p.x));
    c = avalanche(c,p,rim,t,power);
    // Each incandescent fragment follows a ballistic arc. Its tangent sets
    // the direction of the short exposure and the head stays white-hot.
    if (abs(p.x)<0.53 && p.y> -0.228 && p.y<0.558) {
        var tile: vec2i = clamp(vec2i(floor(p*54.0))+vec2i(32,28),vec2i(0),vec2i(63));
        var mask: vec4f = textureLoad(sparkTex,tile,0);
        for (var j: i32 = 0; j<3; j++) {
          var bits: u32 = u32(mask[j]);
          for (var k: i32 = 0; k<24; k++) {
            if (bits==0u) { break; }
            var low: u32 = bits&(0u-bits);
            var i: i32 = 24*j+i32(bitcast<u32>(f32(low))>>23u)-127;
            bits = bits&(bits-1u);
            var arc: vec4f = textureLoad(fountainTex,vec2i(i,0),0);
            var u: vec2f = p-arc.xy;
            if (dot(u,u)>0.0049) { continue; }
            var light: vec4f = textureLoad(fountainTex,vec2i(i,1),0);
            var s: f32 = sat(dot(u,arc.zw)/max(0.000001,dot(arc.zw,arc.zw)));
            var behind: vec2f = u-arc.zw*s;
            var d: f32 = length(behind);
            var radius: f32 = light.w*(1.29-0.91*s);
            var tail: f32 = (1.0-0.81*s)*glow(d,radius);
            var energy: f32 = (tail+0.042*glow(d,0.009))*ink(length(u)-0.057,0.012);
            energy *= 0.27+0.54*uniforms.eruption;
            c += vec3f(1.76,0.726,0.22)*glow(length(u),1.12*light.w)*light.g;
            c += light.rgb*energy;
          }
        }
    }
    return vec4f(c,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
