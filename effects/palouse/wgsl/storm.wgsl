// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    twist: f32,
    lightning: f32,
    sunbreak: f32,
    wind: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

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
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.41*(uniforms.travel-0.5)+0.073*sin(2.0*t),1.61+0.4*(uniforms.altitude-0.5)+0.04*sin(3.0*t),0.86*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var plane: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.42);
    plane = turn(plane,0.019*sin(t)+0.007*cos(3.0*t));
    var yz: vec2f = turn(vec2f(plane.y,0.986),-0.107+0.039*(uniforms.altitude-0.5)+0.014*sin(2.0*t));
    var xz: vec2f = turn(vec2f(plane.x,yz.y),0.081*(uniforms.travel-0.5)-0.028*cos(t)+0.254*(1.0-smoothstep(0.637,1.32,uniforms.resolution.x/uniforms.resolution.y)));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn pulse(phase: f32) -> f32 {
    var p: f32 = abs(fract(phase+0.5)-0.5);
    return exp(-187.0*p)+0.57*exp(-371.0*abs(p-0.021));
}
fn strike() -> f32 {
    return uniforms.lightning*(pulse(fract(uniforms.time)-0.002)+0.81*pulse(fract(uniforms.time)-0.639));
}

// Roll a ridged octave field along each ring in a frame that revolves about the vortex.
fn cumulus(q: vec2f) -> f32 {
    var p: vec2f = q;
    var v: f32 = 0.0;
    var amp: f32 = 0.51;
    for (var i: i32 = 0; i < 6; i++) {
        var density: f32 = noise2(p);
        v += amp*(1.0-abs(density*1.61-0.72));
        p = turn(p,0.71)*2.16+vec2f(14.0,31.0);
        amp *= 0.5;
    }
    return v;
}
fn cloudNoise(p: vec2f, t: f32) -> f32 {
    var large: f32 = fbm(p*0.41+vec2f(cos(t),sin(t))*0.34);
    var shape: f32 = cumulus(p+vec2f(1.91*large));
    var towers: f32 = cumulus(p*2.83+vec2f(0.61*large,shape*1.51));
    return shape*0.74+0.38*towers-0.713;
}

// Project nested, tilted volumes. The toroidal leading edge curls under the shelf.
fn anvil(s: vec2f, t: f32, level: f32, bg: vec4f) -> vec4f {
    var mid: vec2f = vec2f(-0.289+0.087*level,0.329+0.118*level);
    var extent: vec2f = vec2f(0.21+0.153*level,0.091+0.035*level);
    var u: vec2f = turn(s-mid,-0.104-0.041*level)/extent;
    var d: f32 = length(u);
    if (d > 1.69) { return bg; }
    var r: f32 = length(u*vec2f(1.0,0.89));
    var roll: f32 = t+0.47*level;
    var local: vec2f = turn(u,roll+0.62*r);
    var p: f32 = fbm(local*3.7+vec2f(13.8*level));
    var wrinkled: f32 = r+0.46*(p-0.52);
    var v: vec2f = local*5.21+vec2f(wrinkled*2.61+1.21*level,13.1*level);
    var gas: f32 = cloudNoise(v,roll);
    var puff: f32 = cumulus(v*3.43+vec2f(1.67*gas,0.31*wrinkled));
    gas += 0.69*(puff-0.679);
    var ring: f32 = wrinkled-0.866+0.18*gas;
    var a: f32 = 1.0-smoothstep(0.064,0.31,ring-0.38*gas);
    var curl: f32 = sqrt(sat(1.0-sq(ring*4.12)));
    var rim: f32 = smoothstep(-0.71,0.79,u.x+0.21*level);
    var billow: f32 = noise2(11.0*v+vec2f(3.0*gas));
    var glow: f32 = sat(0.49+gas*1.42+0.37*p-0.16*billow);
    var teal: vec3f = mix(vec3f(0.18,0.213,0.176),vec3f(0.083,0.186,0.216),level*0.48);
    var lobe: f32 = sat(0.34-ring*2.69+gas*1.17)*curl;
    var light: vec3f = vec3f(0.012,0.023,0.029)*(0.83+gas*1.6+0.51*p);
    light += teal*(0.13+0.96*rim)*(0.074+2.01*lobe)*sq(glow);
    light += vec3f(0.018,0.126,0.128)*(0.26+0.73*rim)*exp(-11.0*abs(ring+0.37))*(0.61+gas);
    light *= 0.72+0.29*level+0.36*billow;
    var underside: f32 = smoothstep(0.006,0.31,ring+0.11-0.36*gas);
    var occlusion: f32 = 0.87-0.38*underside+0.19*sq(sat(0.47+0.39*u.x+1.81*gas));
    light *= 0.56+0.73*puff;
    var silver: vec3f = vec3f(0.046,0.074,0.064)*sat(1.0+2.1*gas);
    light += silver*sqrt(sat(1.0-abs(ring)*4.9))*sq(sat(0.43+1.26*u.x));
    return vec4f(mix(bg.rgb,light*occlusion,a),max(bg.a,a));
}

fn funnel(s: vec2f, bg: vec3f, t: f32) -> vec3f {
    var h: f32 = s.y+0.043;
    var drift: f32 = (uniforms.twist-0.5)*0.074;
    var center: f32 = -0.447+drift+0.14*h+0.823*h*h;
    center += (0.003+0.021*h)*sin(24.0*h+2.0*t)+0.01*sin(9.0*h-3.0*t);
    var radius: f32 = max(0.012,0.012+0.176*h+1.68*h*h*h);
    radius *= 0.69+0.62*uniforms.twist;
    var x: f32 = (s.x-center)/radius;
    if (abs(x) > 1.89 || h < -0.018 || h > 0.468) { return bg; }
    var optical: f32 = 0.0;
    var sum: vec3f = vec3f(0.0);
    // Tangential advection and rising turbulent core, integrated front to back.
    var wave: f32 = log(max(0.047,h+0.068))*4.21;
    var striation: f32 = wave*6.3-3.0*t-1.9*x+0.89*noise2(s*71.0);
    var rib: f32 = sat(0.5+0.49*sin(striation));
    for (var i: i32 = 0; i < 17; i++) {
        var z: f32 = -1.39+0.16*f32(i);
        var r: f32 = length(vec2f(x,z));
        if (r > 1.61) { continue; }
        var a: f32 = atan2(z,x)+0.56*wave-2.0*t;
        var q: vec2f = vec2f(cos(a),sin(a))*r;
        var p: vec2f = q*2.43+vec2f(0.174*wave,1.21*wave);
        var mass: f32 = noise2(p);
        var cloud: f32 = cumulus(p*2.23+vec2f(mass*1.46));
        var spiral: f32 = 0.104*sin(striation+q.x*0.81+cloud*1.27);
        var depth: f32 = 0.89-r+0.48*(mass-0.47)+0.59*(cloud-0.69)+spiral;
        var density: f32 = smoothstep(-0.141,0.24,depth);
        if (density < 0.001) { continue; }
        var side: f32 = sat(0.44+0.56*x+0.91*(mass-0.48)+0.39*(cloud-0.68)-0.29*z);
        var weight: f32 = density*(1.0-optical);
        var visibility: f32 = exp(-2.9*max(depth,0.0));
        var shade: f32 = 0.133+sq(side)*visibility*(0.22+1.47*cloud*cloud);
        shade *= 0.74+0.55*rib+0.21*noise2(19.0*p);
        var smoke: vec3f = mix(vec3f(0.291,0.21,0.146),vec3f(0.117,0.139,0.138),smoothstep(0.01,0.27,h));
        smoke += vec3f(0.194,0.137,0.084)*sq(sat(x));
        sum += weight*smoke*shade;
        optical += weight;
        if (optical > 0.996) { break; }
    }
    var fade: f32 = smoothstep(-0.012,0.041,h)*(1.0-smoothstep(0.276,0.438,h));
    return mix(bg,bg*(1.0-optical)+sum,fade);
}

fn draw(uv: vec2f) -> vec4f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    var ray: vec3f = viewRay(uv);
    var s: vec2f = ray.xy/max(0.24,ray.z);
    if (s.y < -0.153) { return vec4f(0.12,0.154,0.16,1.0); }
    var q: vec2f = turn(s,0.16)*vec2f(2.43,5.61);
    var v: vec2f = q+vec2f(cos(t)*0.21,0.17*sin(t));
    var billow: f32 = cloudNoise(v*1.29,t);
    var rain: f32 = fbm(vec2f(29.0*(s.x-s.y*0.31),s.y*3.1)+vec2f(sin(t)*0.57,cos(t)));
    var light: f32 = sat(0.26+0.79*s.x+0.41*rain+billow);
    var gold: vec3f = vec3f(2.7,1.37,0.391)*(0.36+uniforms.sunbreak);
    var col: vec3f = mix(vec3f(0.068,0.109,0.139),vec3f(0.21,0.23,0.21),sq(light));
    var solar: f32 = length((s-vec2f(0.89,0.071))*vec2f(0.741,1.41));
    col += gold*(1.16+rain)*exp(-6.7*solar);
    var curtain: f32 = smoothstep(-0.46,0.239,s.x)*(1.0-smoothstep(0.53,0.74,s.x));
    var ceiling: f32 = 0.097+0.21*(1.0-sq(s.x-0.16))+0.27*billow;
    var line: f32 = s.y-ceiling+0.1;
    var solid: f32 = smoothstep(-0.191,0.034,line+0.061*rain);
    var anvilColor: vec3f = vec3f(0.023,0.038,0.048)*(1.0+1.73*billow);
    anvilColor += vec3f(0.029,0.161,0.161)*sq(sat(0.51+1.78*billow))*exp(-6.1*abs(line));
    anvilColor += vec3f(0.053,0.065,0.069)*sq(sat(0.44+billow+0.43*rain))*smoothstep(0.161,0.74,s.x);
    col = mix(col,anvilColor,solid);
    col = mix(col,vec3f(0.083,0.099,0.103)*(0.16+1.51*rain*rain),curtain*(1.0-solid)*rain);
    var cloudBase: f32 = 0.129+0.126*billow+0.079*sin(s.x*4.61)+0.23*sq(s.x);
    var bill: f32 = cloudNoise(4.17*v+vec2f(16.4),t);
    var front: f32 = s.y-cloudBase+0.054*bill+0.039*rain;
    var shelf: f32 = smoothstep(-0.053,0.044,front);
    var bank: vec3f = vec3f(0.018,0.029,0.036)*(1.29+2.81*bill+0.39*rain);
    bank += vec3f(0.051,0.114,0.123)*(1.21+1.91*bill)*exp(-11.0*abs(front-0.099))*sq(sat(0.46+billow+0.57*rain));
    bank += vec3f(0.096,0.063,0.041)*smoothstep(0.52,0.91,s.x);
    col = mix(col,bank,shelf*(1.0-smoothstep(0.061,0.246,front)));
    var veil: f32 = noise2(vec2f(223.0*(s.x-0.29*s.y)+sin(t),14.0*s.y+cos(t)));
    col += vec3f(0.047,0.062,0.074)*curtain*(1.0-shelf)*rain*sq(veil);
    var storm: vec4f = vec4f(col,0.0);
    for (var k: i32 = 0; k < 3; k++) {
        storm = anvil(s,t,2.0-f32(k),storm);
    }
    col = funnel(s,storm.rgb,t);
    var hills: f32 = fbm(vec2f(s.x*17.0,56.0));
    var haze: f32 = 1.0-smoothstep(-0.002,0.001,s.y+0.044-0.023*hills);
    col = mix(col,vec3f(0.094,0.119,0.143)*(0.76+0.43*hills),haze);
    var foot: vec2f = (s-vec2f(-0.447+0.074*(uniforms.twist-0.5),-0.039))*vec2f(5.0,14.0);
    var grit: f32 = fbm(foot*vec2f(4.11,1.76)+vec2f(sin(t*2.0),cos(t)));
    var roll: f32 = fbm(vec2f(foot.x*11.6,foot.y*4.51+0.51*sin(t))+vec2f(grit*2.84));
    var dust: f32 = exp(-1.46*dot(foot,foot))*smoothstep(0.09,0.58,grit+0.33*roll);
    col = mix(col,vec3f(0.89,0.509,0.234)*(0.074+0.33*sq(grit)+1.04*sq(roll)),dust);
    var flash: f32 = exp(-3.7*length(s-vec2f(0.51,0.174)));
    col += vec3f(0.21,0.31,0.53)*strike()*flash;
    return vec4f(col,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
