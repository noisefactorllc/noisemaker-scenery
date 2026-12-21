// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    aurora: f32,
    biolum: f32,
    snow: f32,
    ripples: f32,
    stars: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var rangeTex: texture_2d<f32>;
@group(0) @binding(2) var wallTex: texture_2d<f32>;
@group(0) @binding(3) var seaTex: texture_2d<f32>;
@group(0) @binding(4) var patchTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}

fn axisX(z: f32) -> f32 {
    var a: f32 = TAU*z/24.0;
    return 0.49*sin(a-0.74)-0.24*cos(2.0*a+0.29);
}
fn kayak() -> vec3f {
    var z: f32 = PERIOD_Z*fract(uniforms.travel);
    var t: f32 = TAU*fract(uniforms.time);
    return vec3f(0.57*axisX(z)+1.44*(uniforms.drift-0.5)+0.12*sin(t),1.584+0.61*(uniforms.altitude-0.5)+0.041*cos(2.0*t),z);
}
fn mappedNoise(p: vec2f, period: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f*f*(vec2f(3.0)-2.0*f);
    var y0: f32 = wrapMod(i.y,period);
    var y1: f32 = wrapMod(i.y+1.0,period);
    return mix(mix(hash21(vec2f(i.x,y0)),hash21(vec2f(i.x+1.0,y0)),u.x),
               mix(hash21(vec2f(i.x,y1)),hash21(vec2f(i.x+1.0,y1)),u.x),u.y);
}

fn mineralAt(p: vec3f, cycles: f32) -> f32 {
    var v: vec3f = p*(cycles*64.0/PERIOD_Z);
    var y: f32 = floor(v.y);
    var f: f32 = fract(v.y);
    var q: vec2f = vec2f(v.x+113.0*y,v.z);
    return mix(mappedNoise(q,cycles*64.0),mappedNoise(q+vec2f(113.0,0.0),cycles*64.0),f*f*(3.0-2.0*f));
}

fn mountain(d: vec3f) -> vec4f {
    var az: f32 = atan2(d.x,max(0.001,d.z));
    var grade: f32 = d.y/max(0.01,length(d.xz));
    var q: vec2f = vec2f(az/1.92+0.5,(grade+0.081)/1.001)*vec2f(992.0,496.0)-vec2f(0.5);
    q = clamp(q,vec2f(0.0),vec2f(990.999,494.999));
    var i: vec2i = vec2i(q);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(rangeTex,i,0),textureLoad(rangeTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(rangeTex,i+vec2i(0,1),0),textureLoad(rangeTex,i+vec2i(1),0),f.x),f.y);
}

fn farColor(d: vec3f) -> vec3f { return mountain(d).rgb; }

fn wall(p: vec2f) -> vec4f {
    var xy: vec2f = vec2f(clamp(319.5+p.x*16.0,0.0,638.999),clamp(wrapMod(p.y*40.0-0.5,960.0),0.0,959.9999));
    var i: vec2i = vec2i(xy);
    var j: vec2i = vec2i(i.x,(i.y+1)%960);
    var f: vec2f = fract(xy);
    return mix(mix(textureLoad(wallTex,i,0),textureLoad(wallTex,i+vec2i(1,0),0),f.x),
               mix(textureLoad(wallTex,j,0),textureLoad(wallTex,j+vec2i(1,0),0),f.x),f.y);
}
fn bankX(p: vec2f) -> f32 {
    var xy: vec2f = vec2f(clamp(319.5+p.x*16.0,0.0,638.999),clamp(wrapMod(p.y*40.0-0.5,960.0),0.0,959.9999));
    var f: vec2f = fract(xy);
    var c: vec4f = textureLoad(patchTex,vec2i(xy),0);
    return mix(mix(c.x,c.y,f.x),mix(c.z,c.w,f.x),f.y);
}
fn cliffSpace(p: vec3f) -> vec2f {
    return vec2f((2.0*step(0.0,p.x)-1.0)*max(0.032,p.y),p.z);
}
fn gap(p: vec3f) -> f32 {
    var q: vec2f = cliffSpace(p);
    var reach: f32 = max(0.0,p.z-PERIOD_Z*fract(uniforms.travel)-12.7);
    var openBay: f32 = sq(reach)*(0.006+0.036*smoothstep(2.0,9.0,p.y));
    return sign(q.x)*(bankX(q)-p.x)+openBay;
}
fn trace(eye: vec3f, ray: vec3f, limit: f32) -> f32 {
    var d: f32 = 0.0;
    var a: f32 = 0.0;
    for (var i: i32 = 0; i<340; i++) {
        var p: vec3f = eye+ray*d;
        if (d>=limit || d>=34.5 || p.y>19.91) { break; }
        var h: f32 = gap(p);
        if (h<0.0) {
            for (var k: i32 = 0; k<7; k++) {
                var mid: f32 = 0.5*(d+a);
                if (gap(eye+ray*mid)<0.0) { d = mid; } else { a = mid; }
            }
            return d;
        }
        a = d;
        var stride: f32 = (2.37-abs(p.x))/max(0.045,abs(ray.x));
        d += max(max(stride,0.005+0.0012*d),h*0.224);
    }
    return limit;
}
fn cliffLight(p: vec3f, ray: vec3f, depth: f32) -> vec3f {
    var q: vec2f = cliffSpace(p);
    var survey: vec4f = wall(q);
    var side: f32 = sign(q.x);
    var e: vec2f = vec2f(0.018+0.0011*depth,0.0);
    var section: vec2f = vec2f(side*max(abs(q.x),0.032+e.x),q.y);
    var dx: f32 = (bankX(section+e)-bankX(section-e))/(2.0*e.x);
    var dz: f32 = (bankX(q+e.yx)-bankX(q-e.yx))/(2.0*e.x);
    var reach: f32 = max(0.0,p.z-PERIOD_Z*fract(uniforms.travel)-12.7);
    var u: f32 = sat((p.y-2.0)/7.0);
    var slope: f32 = reach*reach*0.036*6.0*u*(1.0-u)/7.0;
    var spread: f32 = 2.0*reach*(0.006+0.036*u*u*(3.0-2.0*u));
    var n: vec3f = normalize(vec3f(-side,dx+slope,dz*side+spread));
    var shadow: f32 = 0.0;
    var moon: vec3f = normalize(vec3f(0.167,0.61,-0.697));
    for (var j: i32 = 0; j<5; j++) {
        var dist: f32 = 0.21*exp2(f32(j));
        shadow = max(shadow,1.0-smoothstep(-0.099,0.13,gap(p+moon*dist)));
    }
    var ore: f32 = mineralAt(p*vec3f(0.71,1.68,1.0),1.0);
    var grain: f32 = mineralAt(p,6.0);
    var fines: f32 = mineralAt(p,11.0);
    var grit: f32 = mineralAt(p,23.0);
    grit = mix(grit,0.5,smoothstep(6.3,17.3,depth));
    var micro: vec3f = normalize(n+vec3f(grain-0.5,fines-0.5,ore-0.5)*0.304);
    var stripe: f32 = abs(sin(2.11*q.x+0.59*p.x+1.18*sin(p.z*TAU/6.0)+0.31*ore+0.29*grain));
    var crack: f32 = smoothstep(0.02,0.19,stripe);
    var mask: f32 = smoothstep(0.533,0.886,0.59*micro.y+0.327*grain+0.16*grit+0.21*ore+uniforms.snow*0.31-0.293+0.17*smoothstep(1.2,8.6,p.y));
    var light: f32 = (0.47+0.53*sat(dot(micro,moon)))*(1.0-0.66*shadow);
    var rim: f32 = pow(1.0-sat(dot(-ray,micro)),3.0);
    var gneiss: vec3f = mix(vec3f(0.005,0.006,0.008),vec3f(0.039,0.031,0.034),survey.y);
    gneiss *= (0.13+1.03*ore+0.67*grain)*sq(0.22+0.71*fines+0.89*grit)*(0.34+0.66*crack);
    var dust: vec3f = vec3f(0.129,0.15,0.178)*(0.469+0.65*grain+0.37*grit);
    var col: vec3f = mix(gneiss,dust,mask)*(vec3f(0.125,0.164,0.233)+vec3f(0.676,0.741,0.795)*light);
    col += vec3f(0.003,0.009,0.012)*uniforms.aurora*rim*sat(micro.y);
    var height: f32 = smoothstep(0.0,0.86,p.y);
    var gulch: f32 = mappedNoise(vec2f(p.y*0.286+0.19*sin(p.z*TAU/3.0),p.z*2.0+0.15*p.y),48.0);
    var seam: f32 = 1.0-smoothstep(0.009,0.121,abs(gulch-0.46));
    col *= (0.57+0.43*height)*(1.0-0.58*seam);
    col += vec3f(0.015,0.013,0.012)*sat(dot(micro,vec3f(0.62,0.58,-0.311)))*smoothstep(0.29,0.78,ore);
    var haze: f32 = 0.48*smoothstep(6.0,37.0,depth);
    return mix(col,vec3f(0.019,0.029,0.047),haze);
}

// Follow the free-fall trajectory under gravity. The tributary is
// narrower than the main chute, and the two join in a plume at the toe.
fn plunge(eye: vec3f, ray: vec3f, limit: f32, bg: vec3f) -> vec3f {
    if (limit>=34.5 || abs(ray.x)<0.071) { return bg; }
    var side: f32 = sign(ray.x);
    var t: f32 = TAU*fract(uniforms.time);
    var a2: f32 = 0.033*sq(ray.y);
    var b2: f32 = abs(ray.x)-(0.061+0.066*eye.y)*ray.y;
    var c2: f32 = 4.82+0.061*eye.y+0.033*sq(eye.y)-side*eye.x;
    var disc: f32 = b2*b2-4.0*a2*c2;
    if (b2<0.001 || disc<=0.0 || c2<0.0) { return bg; }
    var depth: f32 = 2.0*c2/(b2+sqrt(disc));
    if (depth<=0.0 || depth>=limit) { return bg; }
    var p: vec3f = eye+ray*depth;
    var dist: f32 = p.z-kayak().z;
    if (dist>21.64 || p.y>7.1 || p.y< -0.056) { return bg; }
    var y: f32 = max(p.y,0.0);
    var fan: f32 = 1.0-smoothstep(0.0,2.13,y);
    var dx: f32 = wrapMod(p.z+2.16*side*24.0/TAU+6.0,12.0)-6.0;
    if (abs(dx)>1.49) { return bg; }
    // A plume belongs to a chute in the near wall. Fade the sheet as
    // it separates from its backing, before looking through to the sky.
    var separation: f32 = gap(p);
    var backing: f32 = 1.0-smoothstep(0.71,1.46,separation);
    var overlap: f32 = 1.0-smoothstep(0.86,3.08,limit-depth);
    var cling: f32 = backing*mix(overlap,1.0,fan);
    if (cling<=0.0) { return bg; }
    var height: f32 = -sqrt(max(0.013,7.28-y));
    var wind: f32 = fract(uniforms.time);
    var plume: f32 = mappedNoise(vec2f(7.81*dx+1.2*side,height*6.82+8.0*wind),8.0);
    dx += 0.068*sin(1.06*y+1.07*side)+0.039*cos(t+y*1.46)+(0.089+0.199*fan)*(plume-0.5);
    var a: f32 = mappedNoise(vec2f(24.63*dx,height*4.57+8.0*wind),8.0);
    var b: f32 = mappedNoise(vec2f(52.44*dx+0.58*a,height*8.84+17.0*wind),17.0);
    var stream: f32 = exp(-sq(dx/(0.096+fan*0.274+0.059*plume)));
    var fork: f32 = exp(-sq((dx-side*(0.207-0.094*fan+0.049*a))/(0.046+0.093*fan)));
    var foam: f32 = (stream+0.72*fork)*(0.11+0.64*a+0.34*b+0.43*plume);
    var mist: f32 = exp(-sq(dx*1.51))*(0.24+0.95*fan)*(0.35+0.65*plume);
    var fade: f32 = smoothstep(0.0,0.0032,disc)*smoothstep(0.0,0.14,limit-depth);
    fade *= (1.0-smoothstep(12.8,19.41,dist))*(1.0-smoothstep(5.94,6.91,y));
    fade *= (1.0-smoothstep(0.82,1.19,abs(dx)))*(1.0-smoothstep(30.0,34.5,limit));
    return bg+vec3f(0.16,0.22,0.29)*(0.61*foam+0.64*mist)*fade*cling;
}
fn swellAt(p: vec2f) -> vec3f {
    var q: vec2f = vec2f(clamp(p.x/0.046875+255.5,0.0,510.999),clamp(wrapMod(p.y*32.0-0.5,768.0),0.0,767.9999));
    var i: vec2i = vec2i(q);
    var j: vec2i = vec2i(i.x,(i.y+1)%768);
    var f: vec2f = fract(q);
    return mix(mix(textureLoad(seaTex,i,0).xyz,textureLoad(seaTex,i+vec2i(1,0),0).xyz,f.x),
               mix(textureLoad(seaTex,j,0).xyz,textureLoad(seaTex,j+vec2i(1,0),0).xyz,f.x),f.y);
}

fn oceanDepth(eye: vec3f, ray: vec3f) -> f32 {
    if (ray.y>=-0.007) { return 360.0; }
    var a: f32 = (eye.y-0.026)/(-ray.y);
    var b: f32 = (eye.y+0.026)/(-ray.y);
    if (a>42.0) { return -eye.y/ray.y; }
    for (var i: i32 = 0; i<8; i++) {
        var mid: f32 = 0.5*(a+b);
        var p: vec3f = eye+mid*ray;
        if (p.y>swellAt(p.xz).x*(1.0-smoothstep(24.0,42.0,mid))) { a = mid; } else { b = mid; }
    }
    return 0.5*(a+b);
}

fn panorama(eye: vec3f, d: vec3f, depth: f32) -> vec3f {
    var radiance: vec3f = farColor(d);
    if (depth<34.5) {
        var p: vec3f = eye+d*depth;
        var stone: vec3f = cliffLight(p,d,depth);
        radiance = mix(stone,radiance,smoothstep(30.0,34.5,depth));
    }
    return plunge(eye,d,depth,radiance);
}

fn fjord(p: vec3f, ray: vec3f, depth: f32, t: f32) -> vec3f {
    var sea: vec3f = swellAt(p.xz);
    var q: vec2f = p.xz+vec2f(0.14*sin(t),0.24*cos(t));
    var fine: f32 = mappedNoise(q*vec2f(4.4,19.0),456.0);
    var glint: f32 = mappedNoise(q*vec2f(17.4,37.0),888.0);
    var fade: f32 = (1.0-smoothstep(7.97,27.0,depth))*(0.36+0.65*uniforms.ripples);
    var span: f32 = depth/(1.028*min(uniforms.resolution.y,1.24*uniforms.resolution.x)*max(0.019,-ray.y));
    var resolved: f32 = inverseSqrt(1.0+sq(2.31*span));
    var gravel: f32 = inverseSqrt(1.0+sq(24.0*span));
    var n: vec3f = normalize(vec3f(-sea.y*resolved+0.014*(fine-0.5)*fade*gravel,1.0,-sea.z*resolved+0.031*(glint-0.5)*fade*gravel));
    var bounce: vec3f = reflect(ray,n);
    bounce.y = max(0.001,bounce.y);
    bounce = normalize(bounce);
    var o: vec3f = p+vec3f(0.0,0.011,0.0);
    var d: f32 = trace(o,bounce,34.5);
    var reflected: vec3f = panorama(o,bounce,d);
    var fres: f32 = 0.165+0.677*pow(1.0-sat(dot(-ray,n)),3.5);
    var col: vec3f = mix(vec3f(0.0025,0.0046,0.0071),(0.79-0.298*smoothstep(1.62,4.9,abs(p.x)))*reflected,fres);
    var phase: f32 = TAU*p.z/PERIOD_Z;
    var x: f32 = p.x-axisX(p.z)-1.17*sin(phase*2.0+0.029)-0.21*cos(phase*3.0-0.7);
    var vortex: f32 = mappedNoise(vec2f(x*1.93+0.18*cos(t),p.z*0.75+0.12*sin(t)),18.0);
    var twist: f32 = mappedNoise(vec2f(6.05*x+2.43*vortex+0.109*sin(2.0*t),p.z*3.25),78.0);
    var u: f32 = x+(vortex-0.5)*0.54+(twist-0.5)*0.208+sea.z*1.19;
    var wisp: f32 = mappedNoise(vec2f(u*13.71,p.z*5.0+0.22*twist),120.0);
    var path: f32 = exp(-sq(u/(0.098+depth*0.0109)));
    var lace: f32 = exp(-sq((wisp+0.33*twist-0.552)*6.18));
    var vein: f32 = exp(-sq(u*13.97));
    var plankton: f32 = smoothstep(0.68,0.91,glint+0.17*twist);
    var spark: f32 = pow(sat((fine+glint)*0.64),8.0);
    var pocket: f32 = 0.25*exp(-sq(gap(p)*2.33))*(spark+0.16*plankton);
    var energy: f32 = (0.055*vein+path*(0.006+0.131*lace+0.244*plankton+0.71*spark*lace)+pocket)*uniforms.biolum;
    var ease: f32 = sq(1.0-abs(2.0*twist-1.0));
    var wispFlow: f32 = abs(u)+0.19*smoothstep(0.1,0.86,wisp)-0.21-0.341*ease;
    var branch: f32 = exp(-sq(32.0*wispFlow))*(0.076+0.351*plankton+0.044*lace);
    energy += branch*uniforms.biolum*sq(vortex);
    var shoreZ: f32 = wrapMod(p.z+2.16*sign(p.x)*24.0/TAU+6.0,12.0)-6.0;
    var source: f32 = length(vec2f(abs(p.x)-4.82,shoreZ));
    var spray: f32 = exp(-sq(source*1.91))*(spark+0.33*plankton+0.97*fine);
    var wave: f32 = sin(43.2*source+1.31*glint-TAU*fract(uniforms.time)*6.0);
    col += vec3f(0.071,0.133,0.191)*spray*(0.69+0.31*wave);
    col += vec3f(0.009,0.741,1.013)*energy*exp(-depth*0.037);
    return mix(col,vec3f(0.009,0.017,0.029),0.36*smoothstep(21.0,59.0,depth));
}
fn draw(uv: vec2f) -> vec4f {
    var t: f32 = TAU*fract(uniforms.time);
    var eye: vec3f = kayak();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/max(1.0,min(uniforms.resolution.y,1.24*uniforms.resolution.x));
    var f: vec3f = normalize(vec3f(-0.84*eye.x,2.19+(uniforms.altitude-0.5)*0.128,18.56));
    var r: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),f));
    var ray: vec3f = normalize(f*1.028+r*film.x+cross(f,r)*film.y);
    var w: f32 = oceanDepth(eye,ray);
    var d: f32 = trace(eye,ray,w);
    var col: vec3f = vec3f(0.0);
    // The profile gives horizontal distance to the mountains. Use it
    // for the waterline instead of stretching a single row of rock.
    if (w<=d && w<156.0) {
        var coast: vec4f = mountain(ray);
        var shore: f32 = smoothstep(-0.69,0.71,w*length(ray.xz)-coast.w);
        col = coast.rgb;
        if (shore<1.0) { col = mix(fjord(eye+ray*w,ray,w,t),col,shore); }
        col = plunge(eye,ray,w,col);
    }
    else { col = panorama(eye,ray,d); }
    return vec4f(col,1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
