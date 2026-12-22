// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    surf: f32,
    sheen: f32,
    twilight: f32,
    incandescence: f32,
    steam: f32,
    ejecta: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var benchTex: texture_2d<f32>;
@group(0) @binding(3) var seaTex: texture_2d<f32>;
@group(0) @binding(4) var mistTex: texture_2d<f32>;
@group(0) @binding(5) var depthTex: texture_2d<f32>;
@group(0) @binding(6) var vaporTex: texture_2d<f32>;

fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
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
fn cycle(s: f32) -> f32 { return 24.0*fract(s/24.0+0.5)-12.0; }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }
fn camera() -> vec3f {
    var t: f32 = wave();
    var coast: f32 = fract(uniforms.travel);
    return vec3f(3.173+2.471*(uniforms.approach-0.5)+0.237*cos(2.0*t),3.321+1.421*uniforms.altitude,24.0*fract(coast+0.6041666667));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var tall: f32 = 1.0-smoothstep(0.61,1.51,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.217*uniforms.resolution.x);
    p = turn(p,0.0071*sin(t*2.0+1.61));
    var yz: vec2f = turn(vec2f(p.y,1.031-0.207*tall),0.217+0.071*tall+0.073*(uniforms.altitude-0.5)+0.019*sin(t));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.137+0.071*tall+0.271*(uniforms.approach-0.5)+0.071*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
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
fn weather(p: vec2f, size: f32) -> f32 {
    var k: vec2f = vec2f(size);
    var u: vec2f = p*(size/24.0);
    return tile(u,k)*0.549+tile(u*2.0,k*2.0)*0.271+tile(u*4.0,k*4.0)*0.131+tile(u*8.0,k*8.0)*0.049;
}
fn terrain(p: vec2f) -> vec4f {
    var xx: f32 = p.x;
    if (xx< -9.5875) { xx = min(-1.9875,-19.175-xx); }
    var q: vec2f = vec2f(clamp(xx*40.0+383.5,0.0,766.99),fract(p.y/24.0)*960.0-0.5);
    var w: vec2f = fract(q);
    if (q.y>=0.0 && q.y<959.0) { return textureSampleLevel(benchTex,fieldSampler,(q+vec2f(0.5))/vec2f(768.0,960.0),0.0); }
    var i: i32 = (i32(floor(q.x))+768)%768;
    var j: i32 = (i+1)%768;
    var a: i32 = (i32(floor(q.y))+960)%960;
    var b: i32 = (a+1)%960;
    var u: vec4f = mix(textureLoad(benchTex,vec2i(i,a),0),textureLoad(benchTex,vec2i(j,a),0),w.x);
    var v: vec4f = mix(textureLoad(benchTex,vec2i(i,b),0),textureLoad(benchTex,vec2i(j,b),0),w.x);
    return mix(u,v,w.y);
}

fn ocean(p: vec2f) -> vec4f {
    var q: vec2f = vec2f(fract(p.x/24.0)*640.0-0.5,fract(p.y/24.0)*640.0-0.5);
    var w: vec2f = fract(q);
    if (min(q.x,q.y)>=0.0 && max(q.x,q.y)<639.0) { return textureSampleLevel(seaTex,fieldSampler,(q+vec2f(0.5))/640.0,0.0); }
    var i: i32 = (i32(floor(q.x))+640)%640;
    var j: i32 = (i+1)%640;
    var a: i32 = (i32(floor(q.y))+640)%640;
    var b: i32 = (a+1)%640;
    var u: vec4f = mix(textureLoad(seaTex,vec2i(i,a),0),textureLoad(seaTex,vec2i(j,a),0),w.x);
    var v: vec4f = mix(textureLoad(seaTex,vec2i(i,b),0),textureLoad(seaTex,vec2i(j,b),0),w.x);
    return mix(u,v,w.y);
}
fn clouds(p: vec2f) -> vec4f {
    var uv: vec2f = fract(p)*640.0-vec2f(0.5);
    if (min(uv.x,uv.y)>=0.0 && max(uv.x,uv.y)<639.0) { return textureSampleLevel(mistTex,fieldSampler,fract(p),0.0); }
    var a: vec2i = (vec2i(floor(uv))+vec2i(640))%vec2i(640);
    var b: vec2i = (a+vec2i(1))%vec2i(640);
    var x: vec4f = textureLoad(mistTex,a,0);
    var y: vec4f = textureLoad(mistTex,vec2i(b.x,a.y),0);
    var z: vec4f = textureLoad(mistTex,vec2i(a.x,b.y),0);
    var w: vec4f = textureLoad(mistTex,b,0);
    var f: vec2f = fract(uv);
    return mix(mix(x,y,f.x),mix(z,w,f.x),f.y);
}

fn evening(ray: vec3f) -> vec3f {
    var p: vec2f = ray.xy / max(ray.z, 0.23);
    var t: f32 = wave();
    var c: vec2f = vec2f(p.x * 0.411, p.y) * 4.11 + vec2f(0.14 * cos(t), 0.11 * sin(t));
    var cloud: f32 = fbm(c * 1.391 + vec2f(17.0, 7.0));
    var veil: f32 = fbm(c * 5.71 + vec2f(9.0 * cloud));
    var skyField: vec4f = clouds(vec2f(p.x*0.393,p.y*1.511)+0.127*vec2f(cloud,veil)+vec2f(0.017*sin(t),0.023*cos(t)));
    var cover: f32 = smoothstep(0.351,0.591,cloud*0.371+veil*0.271+skyField.z*0.329+0.133*skyField.w);
    cover *= 1.0-0.877*bell(length(p-vec2f(0.282,0.143))*7.73);
    var gap: f32 = 0.011+0.013*skyField.w+0.017*smoothstep(0.19,0.77,cloud);
    var ribbon: f32 = bell((ray.y - 0.010) * 61.0);
    var west: vec3f = vec3f(2.47,0.147,0.021) * ribbon * (0.38 + 0.92 * uniforms.twilight);
    west += vec3f(0.721,0.167,0.019)*bell((ray.y-0.004)*213.0)*uniforms.twilight;
    var sky: vec3f = vec3f(0.026, 0.117, 0.337) * (0.62 + 1.05 * uniforms.twilight);
    var cloudDark: vec3f = vec3f(0.008, 0.018, 0.068);
    var cloudRim: vec3f = vec3f(0.093, 0.087, 0.173) + vec3f(0.68, 0.18, 0.04) * ribbon * uniforms.twilight;
    var vapor: vec3f = mix(cloudRim, cloudDark, smoothstep(0.30, 0.62, cloud));
    vapor += vec3f(0.035, 0.11, 0.32) * sq(veil)*(0.39+1.13*skyField.z);
    var underside: f32 = bell(21.0*(p.y-0.037))*skyField.y;
    var notch: f32 = skyField.w+0.43*skyField.x;
    vapor += vec3f(0.191,0.101,0.079)*underside*(1.0-smoothstep(0.33,0.57,veil));
    vapor *= 0.577+0.539*notch;
    var bank: vec4f = clouds(vec2f(p.x*0.913,p.y*6.317)+0.073*skyField.xy+vec2f(0.013*sin(t),0.117));
    var puff: f32 = smoothstep(0.419,0.641,bank.z*0.61+skyField.x*0.51+0.193*(bank.w-0.513));
    gap = mix(gap,0.009+0.009*bank.w,puff);
    cover = max(cover,puff*bell((p.y-0.051)*21.0));
    vapor *= 0.59+0.631*bank.x;
    var col: vec3f = mix(sky*(1.0-0.91*ribbon)+west,vapor,cover*smoothstep(gap-0.009,gap+0.007,ray.y));
    // The cloud base recedes toward the horizon. March through
    // wind-sheared lobes and light them from the sunset below.
    if (p.y>0.004) {
        var view: vec2f = vec2f(p.x,log(1.0+max(0.0,p.y)*9.0));
        var breeze: vec2f = vec2f(0.027*cos(t),0.013*sin(t));
        var window: vec2f = view*vec2f(0.291,0.177)+breeze;
        var shadow: f32 = 0.0;
        var moonGap: f32 = smoothstep(0.029,0.131,length(p-vec2f(0.282,0.143)));
        var cloudBase: f32 = smoothstep(0.009,0.034,p.y);
        var scatter: vec3f = vec3f(0.0);
        var trans: f32 = 1.0;
        for (var j: i32 = 0; j<7; j++) {
            var level: f32 = f32(j)/6.0;
            var spot: vec2f = window+vec2f(0.031,0.061)*level+vec2f(0.051,0.033)*skyField.xy;
            var cell: vec4f = clouds(spot);
            var textureBed: vec4f = clouds(spot*3.71+0.069*cell.xy-vec2f(0.131,0.217)*level);
            var d: f32 = 0.613*cell.z+0.431*cell.y+0.411*textureBed.z+0.233*textureBed.w;
            var alpha: f32 = smoothstep(0.771,1.079,d-0.23*sq(2.0*level-1.0))*cloudBase*moonGap;
            var lit: f32 = exp(-shadow*1.31-1.93*alpha);
            var dusk: vec3f = vec3f(0.013,0.027,0.069)*(0.19+0.87*textureBed.w);
            dusk += vec3f(0.109,0.239,0.593)*lit*cell.x;
            dusk += vec3f(0.371,0.091,0.023)*lit*bell((p.y-0.011)*22.0)*uniforms.twilight;
            scatter += trans*alpha*dusk;
            trans *= 1.0-alpha;
            shadow += alpha;
        }
        col = scatter+trans*col;
    }

    var q: vec2f = p - vec2f(0.282, 0.143);
    var disc: f32 = 1.0 - smoothstep(0.011, 0.013, length(q));
    var moon: f32 = disc * smoothstep(0.011, 0.0127, length(q + vec2f(0.002, -0.0023)));
    col += (vec3f(2.4, 2.9, 4.1) * moon + vec3f(0.065, 0.095, 0.22) * bell(length(q) * 36.0)) * (1.0 - 0.84 * cover);
    return col;
}
// A receding sea cliff with separate incandescent channels.
fn distantShore(src: vec3f, ray: vec3f, d: f32) -> vec3f {
    var s: vec2f = ray.xy/max(ray.z,0.213);
    if (d<11.0 || s.x>0.21 || s.y>0.29 || s.y< -0.21) { return src; }
    var t: f32 = wave();
    var offset: vec2f = vec2f(0.017*sin(t),0.007*cos(t));
    var g: vec4f = clouds(vec2f(0.29*s.x,0.41*s.y)+vec2f(0.013,0.39)+offset*0.347);
    var k: vec4f = clouds(vec2f(1.91*s.x,7.11*s.y)+0.091*g.xy);
    var slope: f32 = max(-s.x-0.079,0.0);
    var h: f32 = 0.183*slope*(0.59+0.717*g.y)+0.031*g.x;
    var yy: f32 = s.y+0.0081*g.w+0.0071*(k.x-0.5)+0.017*(g.z-0.5);
    var end: f32 = -0.143+0.139*g.y-0.671*abs(s.y+0.021)+0.091*(k.z-0.571)+0.119*smoothstep(0.31,0.713,g.z);
    var mask: f32 = smoothstep(0.0,0.0047,h-yy)*smoothstep(0.0,0.051,end-s.x);
    var shore: f32 = smoothstep(0.0,0.031,yy+0.079+0.051*g.x+0.021*g.w);
    var coast: vec3f = vec3f(0.017,0.021,0.049)+vec3f(0.061,0.079,0.113)*sq(g.z);
    coast *= 0.41+0.973*k.w;
    var glow: vec3f = vec3f(0.0);
    var jag: f32 = clouds(vec2f(s.x*2.391,0.713)).y;
    coast *= 0.471+1.13*k.y;
    coast += vec3f(0.084,0.087,0.133)*k.w*sq(g.y);
    var stepY: f32 = h*0.419-0.057+0.023*(g.z-0.5)+0.011*g.x+0.013*(jag-0.5);
    var cliff: f32 = smoothstep(0.0,0.004,stepY-yy);
    var line: f32 = yy-stepY+0.003*k.y;
    var lobe: f32 = s.x-0.517*yy+0.0041*g.z+0.009*k.w;
    var creek: f32 = bell((lobe+0.539)*18.0)+bell((lobe+0.719)*17.3)+0.673*bell((lobe+0.271)*19.7);
    var channel: f32 = bell((lobe+0.533)*151.0)+0.893*bell((lobe+0.73)*91.0);
    channel += 0.761*bell((lobe+0.711)*181.0)+0.891*bell((lobe+0.273)*147.0);
    var fall: f32 = channel*cliff*(1.0-smoothstep(0.007,0.031,-line));
    var ribbon: f32 = bell(line*633.0)*smoothstep(0.433,0.811,g.w+k.z*0.371);
    var power: f32 = 0.237+0.873*k.x;
    var plume: f32 = bell((line-0.019)*21.0)*smoothstep(0.341,0.671,k.x+0.493*(g.w-0.5));
    var vapor: f32 = (bell(line*41.31)+1.611*plume)*(0.33+g.y)*uniforms.steam*creek;
    coast *= 1.0-0.81*cliff*(0.831-0.617*k.x);
    glow += vec3f(0.117,0.131,0.161)*vapor+vec3f(6.83,0.963,0.047)*(0.971*ribbon*creek+1.131*fall)*uniforms.incandescence*power;
    var farFog: vec3f = vec3f(0.127,0.137,0.217)*(0.27+0.937*g.w);
    var ridge: vec3f = mix(coast+glow,farFog,(0.161+0.571*sq(g.z))*uniforms.steam);
    return mix(src,ridge,smoothstep(11.0,33.0,d)*mask*shore);
}
fn impact(id: f32) -> vec2f {
    if (id < 0.5) { return vec2f(0.77,3.19); }
    if (id < 1.5) { return vec2f(3.671,5.89); }
    if (id < 2.5) { return vec2f(0.411,15.51); }
    return vec2f(3.511,18.11);
}
fn lava(heat: f32) -> vec3f {
    var h: f32 = heat * (0.52 + 0.90 * uniforms.incandescence);
    return vec3f(5.8 * sq(h) + 1.55 * h, 0.481 * h * h * h + 0.217 * sq(h), 0.041 * sq(sq(h)));
}

fn microGrain(s: vec2f) -> f32 { return tile(s*47.0,vec2f(1128.0)); }
fn basalt(p: vec3f, ray: vec3f, field: vec4f, d: f32) -> vec3f {
    var s: vec2f = p.xz;
    var e: f32 = 0.019 + 0.0012 * d;
    var shift: vec2f = vec2f(e, 0.0);
    var a: vec4f = terrain(s + shift);
    var b: vec4f = terrain(s - shift);
    var c: vec4f = terrain(s + shift.yx);
    var g: vec4f = terrain(s - shift.yx);
    var n: vec3f = normalize(vec3f(b.x - a.x, 2.0 * e, g.x - c.x));
    var aug: f32 = cp(s.y);
    var grain: f32 = tile(s * 71.0, vec2f(1704.0));
    var rough: f32 = weather(s, 191.0);
    var solid: f32 = smoothstep(0.041, 0.27, field.y);
    var grainBed: vec4f = clouds(vec2f(s.x*0.471+p.y*0.211,s.y*(11.0/24.0)+p.y*0.379));
    var wear: f32 = smoothstep(0.113,0.87,grainBed.y);
    var hammer: f32 = (grainBed.w-0.49);
    var scale: f32 = (0.41+0.91*wear)*(1.0-0.811*solid)/(1.0+0.031*d);
    n = normalize(n+scale*vec3f(0.573*hammer+0.237*(microGrain(s)-0.5),0.011,0.43*(grainBed.z-0.5)));
    var r: vec3f = reflect(ray,n);
    var fres: f32 = 0.097 + 0.89 * pow(1.0 - sat(dot(n, -ray)), 3.2);
    var anis: f32 = bell((r.x - 0.18) * 1.55) * bell((r.y - 0.31) * 5.4);
    var moon: f32 = pow(sat(dot(r,normalize(vec3f(0.41,0.391,1.0)))),mix(87.0,31.0,smoothstep(4.0,15.0,d)));
    var pin: f32 = pow(sat(dot(r, normalize(vec3f(-0.51, 0.671, 1.0)))), 44.0);
    var aa: f32 = smoothstep(4.91,13.7,d);
    var ao: f32 = smoothstep(-0.093, 0.027, field.x - 0.25 * (a.x + b.x + c.x + g.x));
    var cool: vec3f = vec3f(0.181, 0.247, 0.357);
    var rock: vec3f = vec3f(0.004, 0.007, 0.012) * (0.42 + 0.46 * rough + 0.48 * grain);
    rock += cool * (0.095 + fres * 1.15) * smoothstep(-0.16, 0.48, r.y) * uniforms.sheen;
    rock += uniforms.sheen * (vec3f(0.053, 0.081, 0.131) * anis + vec3f(1.531,1.811,2.211)*(moon+0.213*pin)*(1.0-0.89*aa)) * (0.38 + 0.68 * grain);
    var fire: f32 = 0.25 * (a.y + b.y + c.y + g.y);
    var bounce: vec3f = lava(fire) * 0.084 + vec3f(0.38, 0.034, 0.007) * (0.42 + 0.72 * n.y) * terrain(s + vec2f(0.117, 0.161)).y;
    var h: f32 = field.y * (0.691+0.24*grain+0.23*rough);
    var q: vec2f = vec2f(p.x + p.y * 0.37, abs(cycle(p.z)) + p.y * 0.81);
    var pebble: f32 = fbm(q * 29.71);
    var steep: f32 = 1.0 - smoothstep(0.021, 0.711, n.y);
    var exposed: f32 = 1.0 - smoothstep(0.21, 0.791, field.y);
    var micro: f32 = tile(s * (1145.0 / 24.0), vec2f(1145.0));
    var crack: f32 = bell(11.0 * (pebble - 0.49));
    var grainy: f32 = sat(0.27 + 0.83 * pebble + 0.219 * micro);
    rock *= (0.11+1.117*grainy)*(0.263+0.63*wear+1.113*grainBed.w);
    rock += vec3f(0.09, 0.115, 0.17) * crack * sq(rough) * uniforms.sheen;
    rock += vec3f(0.04, 0.055, 0.105) * steep * pebble * pebble;
    var crust: f32 = sat(1.0 - 1.62 * smoothstep(0.59, 0.91, pebble + 0.191 * exposed));
    h *= mix(0.21,1.0,crust);
    var strand: f32 = smoothstep(0.417,0.76,grainBed.w*0.43+pebble*0.817);
    var liquid: f32 = smoothstep(0.19,0.791,field.w);
    var moltenUV: vec2f = vec2f(0.269*p.x+p.z/24.0-fract(uniforms.time),p.z*0.5+0.227*p.x+0.061*rough);
    var flow: vec4f = clouds(moltenUV);
    var filament: f32 = sat(1.0-6.17*abs(flow.x-0.57+0.211*(flow.w-0.49)));
    var raft: f32 = smoothstep(0.41,0.671,0.819*flow.z+0.371*flow.y+0.197*(grainBed.z-0.51));
    var cooling: f32 = (1.0-steep)*liquid;
    h *= (0.691+0.391*strand)*mix(1.0,0.283+0.891*raft,cooling);
    h += cooling*0.217*filament;
    h += field.w*0.197*strand*smoothstep(0.13,0.413,field.y);
    // Horizontal cooling joints cut across the vertical fissures,
    // even where the bed drops nearly vertically into the surf.
    if (steep>0.013) {
        var wall: vec2f = vec2f(p.x*0.311+p.z*(7.0/24.0),p.y*0.831);
        var gully: vec4f = clouds(vec2f(p.x*0.227+p.z*(2.0/24.0)+0.017*rough,p.y*0.164));
        var joints: vec4f = clouds(wall+0.039*(gully.xy-vec2f(0.5)));
        var stone: f32 = sq(sat(0.49*joints.w+0.41*gully.z+0.33*joints.z));
        var split: f32 = bell((joints.x-0.511)*26.0)+bell((gully.y-0.57)*31.0);
        var shade: f32 = (0.47+1.91*stone)*(1.0-0.411*split);
        rock = mix(rock,(rock+vec3f(0.073,0.067,0.091)*stone)*shade,steep);
        h *= 1.0-0.853*steep*(1.0-field.w)*smoothstep(0.13,0.531,split+joints.y);
        bounce += vec3f(0.121,0.019,0.003)*stone*steep*sat(1.0-p.y)*uniforms.incandescence;
    }
    var face: vec2f = vec2f(p.x * 7.71 + sin(aug) * 13.71, p.y + 2.0 * fract(uniforms.time));
    var thread: f32 = tile(face * vec2f(3.0, 2.0), vec2f(91.0, 4.0));
    var rim: f32 = smoothstep(0.07, 0.51, field.w) * steep;
    h += (0.611*thread-0.073)*rim;
    var drops: f32 = bell((thread-0.671)*11.73)*smoothstep(0.21,0.89,grainBed.y);
    h += 0.391*drops*rim;
    bounce += vec3f(0.62, 0.095, 0.008) * rim * sq(rough);
    rock += vec3f(0.173, 0.181, 0.213) * uniforms.sheen * sq(rough) * bell(r.y * 5.2);
    h = max(0.0, h);
    h += 0.19 * bell((field.y - 0.511) * 10.3) * pow(grainy, 3.5);
    return rock * ao * (1.0 - 0.86 * solid) + lava(h) + bounce;
}
fn water(p: vec3f, ray: vec3f, field: vec4f, depth: f32) -> vec3f {
    var s: vec2f = p.xz;
    var h: vec4f = ocean(s);
    var e: f32 = 0.015 + 0.0016 * depth;
    var v: vec2f = vec2f(e, 0.0);
    var x: f32 = ocean(s - v).x - ocean(s + v).x;
    var y: f32 = ocean(s - v.yx).x - ocean(s + v.yx).x;
    var n: vec3f = normalize(vec3f(x, 2.0 * e, y));
    var r: vec3f = reflect(ray, n);
    var fres: f32 = 0.022 + 0.90 * pow(1.0 - sat(dot(n, -ray)), 3.1);
    var crest: f32 = smoothstep(0.0, 0.29, p.y);
    var body: vec3f = mix(vec3f(0.002, 0.014, 0.044), vec3f(0.011, 0.213, 0.29), crest);
    var light: f32 = bell((r.y - 0.147) * 7.0);
    var sky: vec3f = vec3f(0.016, 0.048, 0.125) + vec3f(0.36, 0.46, 0.68) * light;
    sky += vec3f(0.54, 0.13, 0.05) * bell(21.0 * r.y) * uniforms.twilight;
    var col: vec3f = mix(body, sky, fres);

    var dist: f32 = max(-field.z, 0.0);
    var wake: f32 = bell(0.74 * dist);
    var lace: f32 = tile(s * 73.0, vec2f(1752.0));
    var eddy: vec4f = clouds(vec2f(s.x*0.117,s.y*0.125)+vec2f(0.073*sin(wave()+h.z),-0.053*h.y));
    var foamBed: vec4f = clouds(vec2f(s.x*0.731,s.y*0.75)+0.113*eddy.xy);
    var skin: f32 = 0.331*h.z+0.379*foamBed.w+0.571*eddy.z+0.317*lace;
    var scale: f32 = 0.457*h.w+0.619*wake;
    var foam: f32 = smoothstep(0.881,1.263,skin+scale);
    foam *= 0.371+0.881*smoothstep(0.27,0.71,eddy.y+0.59*(foamBed.y-0.5));
    var surfWhite: vec3f = vec3f(0.56, 0.72, 0.94) * (0.197+0.541*h.z+0.43*foamBed.x);
    col = mix(col, surfWhite, foam);

    var reflection: f32 = smoothstep(0.08, 0.72, -r.x) * bell(dist * 0.36);
    var contact: f32 = sq(sat(1.0 - dist * 0.30));
    var shore: f32 = min(abs(cycle(p.z - 3.19)), abs(cycle(p.z - 15.51)));
    shore = min(shore, min(abs(cycle(p.z - 5.89)), abs(cycle(p.z - 18.11))));
    var ripple: f32 = tile(11.0 * s + vec2f(0.71 * sin(wave()), 0.511 * cos(wave())), vec2f(264.0));
    var fire: f32 = bell(0.62 * shore) * contact;
    col += vec3f(3.731, 0.841, 0.177) * fire * sat(0.24 + 1.15 * foam + 0.68 * reflection) * uniforms.incandescence;
    col += vec3f(0.09, 0.15, 0.26) * sq(ripple) * sq(h.z);
    col += vec3f(0.141, 0.233, 0.39) * smoothstep(0.34, 0.76, h.z) * foam;
    var froth: f32 = smoothstep(0.53, 0.761, ripple) * smoothstep(0.48, 0.70, h.z + 0.24 * h.w);
    var crestRim: f32 = bell((0.251*h.w+0.47*h.z+0.31*eddy.x+0.427*wake-0.711)*27.0);
    col += vec3f(0.433,0.617,0.823)*(froth+crestRim*0.831)*(0.173+0.713*wake);
    col += vec3f(0.211,0.319,0.473)*sq(foamBed.z)*sq(crest);
    col += vec3f(1.25, 0.24, 0.05) * (reflection + 0.26 * wake) * field.w;
    return col;
}
// Integrate steam back to front. The column bends inland, then fans
// out in the crosswind. Small eddies ride up its sunken centre.
fn plumes(eye: vec3f, ray: vec3f, src: vec4f, jitter: f32) -> vec3f {
    var light: vec3f = src.rgb;
    if (uniforms.steam<0.001 || ray.z<0.01) { return light; }
    var t: f32 = wave();
    var clock: f32 = fract(uniforms.time);
    var wrapped: i32 = 4;
    for (var k: i32 = 0; k<4; k++) {
        wrapped -= i32(floor((impact(f32(k)).y-eye.z+6.0)/24.0));
    }
    for (var i: i32 = 0; i<8; i++) {
        var order: i32 = wrapped+7-i;
        var id: f32 = f32(order-4*i32(floor(f32(order)*0.25)));
        var origin: vec2f = impact(id);
        var z: f32 = 24.0*fract((origin.y-eye.z+6.0)/24.0)-6.0+24.0*(1.0-floor(f32(i)*0.25));
        var center: f32 = z/ray.z;
        if (center<=4.31 || center>=31.0 || center-2.892>src.a) { continue; }
        var start: vec3f = vec3f(eye.x-origin.x-0.317,eye.y,-z);
        var ht: f32 = 5.557+1.419*fract(0.713+id*0.431)+0.327*sin(id*3.31+2.0*t);
        var mid: vec3f = start+ray*center;
        if (mid.y>ht+3.73 || mid.y< -3.97 || abs(mid.x+0.337*mid.y)>6.371) { continue; }
        var opacity: f32 = (1.0-smoothstep(16.0,31.0,center))*smoothstep(4.311,7.91,center)*uniforms.steam;
        var w: f32 = min(2.891,2.177/ray.z);
        var a: f32 = max(0.111,center-w);
        var b: f32 = min(center+w,src.a);
        if (b<=a) { continue; }
        var pitch: f32 = (b-a)/20.0;
        for (var j: i32 = 0; j<20; j++) {
            var d: f32 = b-(f32(j)+jitter)*pitch;
            var p: vec3f = start+ray*d;
            if (p.y< -0.473 || p.y>=ht) { continue; }
            var lift: f32 = sat(p.y/ht);
            var wind: f32 = -0.361*p.y+0.281*sin(p.y*1.731-2.0*t+id)*lift;
            var x: f32 = p.x-wind+0.197*sin(p.y*1.617+id*2.13-2.0*t);
            var swell: f32 = 0.51+0.47*cos(p.y*3.317-3.0*t+1.31*id);
            var radius: f32 = 0.464+1.17*lift+0.393*bell((lift-0.063)*11.7)+0.19*swell;
            var r2: f32 = (x*x+sq(p.z*1.21))/sq(radius);
            if (r2>3.17) { continue; }
            var rise: vec3f = vec3f(x*0.139+id*0.371,p.y*0.131-clock,p.z*0.147+id*0.171);
            var draft: vec2f = volumeAt(rise);
            var bend: vec2f = vec2f(draft.x-0.5,draft.y*0.029);
            var finer: vec2f = volumeAt(rise*2.0+vec3f(bend*0.167,0.153));
            var fine: vec4f = clouds(rise.xy*3.0+bend*0.271+vec2f(0.711,-0.423)*rise.z);
            var bulk: f32 = draft.x*1.131+finer.x*0.771+fine.z*0.187+fine.w*0.113-0.431;
            var profile: f32 = (1.0-smoothstep(0.571,1.0,lift))*smoothstep(-0.477,0.281,p.y);
            var density: f32 = smoothstep(0.461,0.769,bulk-0.263*r2+0.157*profile-0.039*lift);
            var spray: f32 = bell(2.11*(p.y-0.491))*smoothstep(0.37,0.71,fine.w)*bell(0.891*r2);
            var foot: f32 = smoothstep(0.841,2.17,p.y);
            var extinction: f32 = 1.0-exp(-pitch*((1.513+3.171*foot)*density+3.71*spray)*opacity*profile);
            var gradient: f32 = draft.y*0.13+finer.y*0.111;
            var facing: f32 = sat(0.461+0.731*gradient+0.491*(fine.y-0.5));
            var ao: f32 = exp(-0.731*density-0.271*fine.y);
            var silver: f32 = sat(0.511-0.937*gradient+0.731*(fine.w-0.5));
            var ash: vec3f = vec3f(0.047,0.067,0.121)*(0.47+0.731*fine.w);
            ash += vec3f(0.307,0.39,0.51)*(0.217+0.681*ao)*(0.147+0.791*silver+0.171*fine.z);
            var hot: f32 = max(0.0,0.771*density+0.511*(2.0-swell)*draft.x-0.971*facing);
            var energy: f32 = exp(-0.617*max(0.0,p.y-0.817)-0.617*r2+0.941*(finer.x-0.43)+0.771*(fine.z-0.49)-1.271*hot);
            energy *= 1.0-smoothstep(0.53,0.971,lift);
            var fire: vec3f = vec3f(10.71,2.223,0.247)*energy*uniforms.incandescence*(0.291+0.53*facing+0.391*ao);
            light = mix(light,ash+fire+vec3f(0.617,0.577,0.553)*spray,extinction);
        }
    }
    return light;
}
fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var pixel: vec2i = vec2i(uv*vec2f(textureDimensions(depthTex,0)));
    var surface: vec2f = textureLoad(depthTex,pixel,0).xy;
    var d: f32 = surface.x;
    var col: vec3f = vec3f(0.0);
    if (d > 99.0) {
        col = evening(ray);
        if (ray.y < 0.001) {
            var seaColor: vec3f = mix(vec3f(0.007,0.021,0.071),vec3f(0.019,0.019,0.063),0.61*sat(-ray.x));
            col = mix(seaColor,col,smoothstep(-0.001,0.001,ray.y));
        }
    } else {
        var p: vec3f = eye+d*ray;
        var a: vec4f = terrain(p.xz);
        if (surface.y<0.5) {
            col = basalt(p,ray,a,d);
        } else {
            col = water(p,ray,a,d);
        }
        var fog: vec3f = vec3f(0.023,0.033,0.063);
        col = mix(col,fog,1.0-exp(-0.013*max(0.0,d-4.73)));

    }
    if (ray.y < -0.0001 && d > 12.0) {
        var dist: f32 = eye.y/max(0.007,-ray.y);
        var point: vec2f = eye.xz+ray.xz*dist;
        var t: f32 = wave();
        var wind: vec2f = vec2f(0.019*sin(t),0.027*cos(t));
        var uvSea: vec2f = vec2f(point.x*0.021,point.y/24.0);
        var spray: vec4f = clouds(uvSea+wind);
        var crossSea: vec4f = clouds(uvSea*vec2f(1.77,3.0)+0.061*spray.xy+wind.yx);
        var fleck: vec4f = clouds(uvSea*vec2f(5.731,7.0)+0.19*crossSea.xy+wind);
        var ripple: f32 = smoothstep(0.37,0.733,0.571*crossSea.z+0.341*spray.y+0.27*fleck.x);
        var light: f32 = sq(ripple)*sq(crossSea.y+0.171*fleck.z)*(0.411+0.791*fleck.w);
        light *= 1.0-0.831*smoothstep(26.0,83.0,dist);
        var waterline: vec3f = vec3f(0.011,0.039,0.099)+vec3f(0.131,0.211,0.39)*light;
        waterline += vec3f(0.231,0.043,0.007)*bell(0.711*max(point.x-3.17,0.0))*sq(light);
        waterline += vec3f(0.193,0.271,0.371)*smoothstep(0.331,0.671,light*spray.z);
        var sunline: f32 = bell((ray.y+0.003)*133.0);
        waterline = mix(waterline,vec3f(0.019,0.057,0.121)+vec3f(0.23,0.043,0.017)*uniforms.twilight*sunline,smoothstep(53.0,173.0,dist));
        var mainland: f32 = 1.0-smoothstep(-0.341,1.91,point.x);
        waterline = mix(waterline,vec3f(0.041,0.037,0.093),mainland*0.817);
        var a: f32 = smoothstep(14.0,34.0,d)*smoothstep(0.0,0.003,-ray.y);
        col = mix(col,waterline,a);
    }
    col = distantShore(col,ray,d);
    var visible: f32 = mix(d,211.0,smoothstep(32.0,37.0,d));
    var jitter: f32 = 0.193+0.617*hashCell(vec2f(pixel));
    return vec4f(plumes(eye,ray,vec4f(col,visible),jitter),visible);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
