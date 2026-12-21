// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sag: f32,
    sunrise: f32,
    overgrowth: f32,
    haze: f32,
    enamel: f32,
    swing: f32,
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
fn wrap(v: f32, per: f32) -> f32 { return per*fract(v/per+0.5)-0.5*per; }
fn bell(v: f32) -> f32 { return exp(-v*v); }
fn taper(y: f32) -> f32 { return 0.0171*(y+13.0); }
fn bedJoint(layer: f32) -> f32 {
    return max(0.0,0.107-0.671*abs(fract(layer)-0.5));
}
fn bedding(p: vec3f) -> f32 { return 0.431*p.y+0.079*p.x; }
fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn lineHeight(z: f32) -> f32 {
    var x: f32 = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*uniforms.sag);
}
fn camera() -> vec3f {
    var z: f32 = 48.0*fract(uniforms.travel);
    var t: f32 = cycle();
    return vec3f(-2.137+0.111*sin(3.0*t)+0.191*(uniforms.approach-0.5),lineHeight(z)-3.041+(uniforms.altitude-0.5)*1.1,z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var tall: f32 = 1.0-smoothstep(0.69,1.59,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.157*uniforms.resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.073-0.307*tall),0.103+0.031*sin(2.0*t+0.171)+0.031*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.057-0.121*(uniforms.approach-0.5)-0.071*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.311,0.049+0.043*uniforms.sunrise,1.0)); }
// The summits, cliff gardens and way stations share these coordinates.
fn summit(k: i32) -> vec4f {
    if (k==0) { return vec4f(-11.113,10.671,4.017,-1.937); }
    if (k==1) { return vec4f(-11.31,18.79,2.317,-12.791); }
    if (k==2) { return vec4f(-14.63,26.5,2.17,-13.7); }
    if (k==3) { return vec4f(-17.8,39.2,3.35,-16.2); }
    if (k==4) { return vec4f(12.731,17.2,2.57,-16.8); }
    if (k==5) { return vec4f(10.91,39.97,3.171,-7.291); }
    if (k==6) { return vec4f(9.8,43.2,2.55,-11.4); }
    if (k==7) { return vec4f(3.41,6.8,1.93,-22.9); }
    if (k==8) { return vec4f(-3.8,28.8,1.85,-18.2); }
    return vec4f(0.0,34.0,3.85,-13.631);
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

fn box(p: vec3f, b: vec3f) -> f32 {
    var v: vec3f = abs(p)-b;
    return length(max(v,vec3f(0.0)))+min(max(v.x,max(v.y,v.z)),0.0);
}
fn slab(p: vec3f, ray: vec3f, b: vec3f) -> vec2f {
    var inv: vec3f = (2.0*step(vec3f(0.0),ray)-vec3f(1.0))/max(abs(ray),vec3f(0.0000001));
    var h: vec3f = -p*inv;
    var e: vec3f = abs(inv)*b;
    var a: vec3f = h-e;
    var z: vec3f = h+e;
    return vec2f(max(max(a.x,a.y),a.z),min(min(z.x,z.y),z.z));
}
fn distant(c: vec3f, k: f32) -> vec3f {
    return mix(c,vec3f(0.281,0.377,0.417),1.0-exp(-max(k-4.0,0.0)*0.0131*uniforms.haze));
}
// Solve the closest approach to each tension span in the plane of the ray.
// Account for the kink in slope at the rail saddle by clamping each span.
fn cables(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.y < 0.001) { return bg; }
    var slope: vec2f = ray.xy/max(ray.z,0.011);
    // Reject rays outside both projected cable fans before solving a span.
    var h: f32 = -eye.y;
    var alt: f32 = h-1.171-0.511*uniforms.sag;
    var slopeX: f32 = slope.x/slope.y;
    var limit0: f32 = -2.611-eye.x;
    var limit1: f32 = 2.611-eye.x;
    if (slopeX < (limit0-0.13)/(alt-0.13) || slopeX > (limit1+0.287)/(alt-0.13)) { return bg; }
    if (slopeX > (limit0+0.27)/(h+0.171) && limit0+0.27<0.0 && slopeX < (limit1-0.13)/(h+0.171)) { return bg; }
    var result: vec4f = bg;
    var z0: f32 = 34.0+48.0*floor((eye.z-34.0)/48.0)-eye.z;
    for (var j: i32 = 0; j < 3; j++) {
        var start: f32 = z0+48.0*f32(j);
        if (start >= result.a*ray.z) { break; }
        for (var i: i32 = 0; i < 4; i++) {
            var x: f32 = -2.611+5.222*floor(f32(i)*0.5);
            var extra: f32 = 2.0*fract(f32(i)*0.5);
            var dx: f32 = x-eye.x+extra*0.157;
            if (dx*slope.x < -0.007) { continue; }
            var t: f32 = clamp(dot(vec2f(dx,-0.717-eye.y),slope)/max(dot(slope,slope),0.0001),max(0.0,start),start+48.0);
            for (var k: i32 = 0; k < 4; k++) {
                var u: f32 = (t-start-24.0)/24.0;
                var a: f32 = 1.171+0.511*uniforms.sag;
                var tangent: vec2f = slope-vec2f(0.0,a*u/12.0);
                var delta: vec2f = vec2f(dx,a*(u*u-1.0)+extra*0.031-eye.y)-t*slope;
                t = clamp(t+dot(delta,tangent)/max(dot(tangent,tangent),0.0001),max(0.0,start),start+48.0);
            }
            var d: f32 = t/max(0.01,ray.z);
            if (d >= result.a || d < 0.05) { continue; }
            var off: vec2f = vec2f(dx,lineHeight(eye.z+t)+extra*0.031-eye.y)-t*slope;
            var aa: f32 = clamp(d/max(200.0,uniforms.resolution.y),0.002,0.141);
            var width: f32 = 0.038-0.011*extra;
            var mask: f32 = sat((width+aa*0.5-length(off))/aa)*sat(2.0*width/aa);
            var sheen: f32 = bell((off.x+off.y+0.024)*107.0);
            var rope: f32 = 0.47+0.531*sin(119.380520836*(eye.z+t)+63.31*off.x);
            var c: vec3f = vec3f(0.011,0.013,0.017)+vec3f(0.431,0.293,0.121)*sheen*(0.27+0.711*rope);
            var coverage: f32 = mask*(1.0-smoothstep(63.0,93.0,d));
            var nearest: f32 = result.a;
            if (coverage > 0.51) { nearest = d; }
            result = vec4f(mix(result.rgb,distant(c,d),coverage),nearest);
        }
    }
    return result;
}
fn ironwork(p: vec3f) -> f32 {
    var h: f32 = clamp(-p.y,0.0,14.0);
    var span: f32 = 0.46+0.053*h;
    var q: vec3f = abs(p);
    var leg: f32 = box(vec3f(q.x-span,p.y+6.25,q.z-span),vec3f(0.073,7.061,0.073));
    var band: f32 = abs(wrap(p.y+0.41,1.61));
    var bar: f32 = max(abs(max(q.x,q.z)-span)-0.051,band-0.061);
    var stepY: f32 = 0.805-abs(wrap(p.y+0.41,1.61));
    var diag: vec2f = abs(vec2f(q.x,q.z)-vec2f(span*stepY/0.805));
    var brace: f32 = min(max(diag.x*0.63-0.043,abs(q.z-span)-0.043),max(diag.y*0.63-0.043,abs(q.x-span)-0.043));
    var pin: f32 = max(max(abs(q.x-span),abs(q.z-span))-0.093,band-0.151);
    var web: f32 = max(min(min(bar,pin),brace),abs(p.y+6.541)-6.31);
    // In the open span, advance to the closest truss member or the
    // boundary of the machine housing instead of evaluating both decks.
    if (p.y > -11.21 && p.y < -0.21) {
        return min(min(leg,web),min(-0.11-p.y,p.y+11.31));
    }
    var deck: f32 = box(p+vec3f(0.0,12.911,0.0),vec3f(2.99,0.14,2.231));
    var foot: f32 = box(p+vec3f(0.0,14.57,0.0),vec3f(2.13,1.611,1.611));
    var guard: f32 = max(abs(max(q.x-2.91,q.z-2.151))-0.024,min(abs(p.y+12.131)-0.031,max(abs(p.y+12.461)-0.321,abs(wrap(p.x+p.z,0.61))-0.031)));
    var beam: f32 = box(vec3f(p.x,p.y-0.511,q.z-0.531),vec3f(3.173,0.083,0.057));
    var cap: f32 = box(vec3f(p.x,p.y-1.31,q.z-0.531),vec3f(3.173,0.061,0.051));
    var crossBar: f32 = max(max(abs(abs(wrap(p.x,1.21))-0.621*abs(p.y-0.911)*2.39)-0.071,abs(q.z-0.531)-0.047),abs(p.y-0.911)-0.419);
    var axle: f32 = box(vec3f(q.x-2.611,p.y-0.187,p.z),vec3f(0.071,0.277,0.491));
    var bolt: f32 = max(length(vec2f(q.x-2.61,p.y-0.711))-0.291,q.z-0.51);
    var upright: f32 = box(vec3f(q.x-3.091,p.y-0.911,q.z-0.471),vec3f(0.061,0.391,0.071));
    var joint: f32 = box(vec3f(q.x-1.41,p.y-0.91,q.z-0.47),vec3f(0.061,0.391,0.071));
    var mount: f32 = min(min(axle,bolt),min(joint,upright));
    var roller: f32 = box(vec3f(q.x-2.611,p.y-0.291,p.z),vec3f(0.331,0.18,0.911));
    var booth: f32 = box(p+vec3f(0.211,12.13,0.39),vec3f(0.611,0.651,0.671));
    var hood: f32 = box(p+vec3f(0.211,11.48,0.39),vec3f(0.71,0.047,0.741));
    var frame: f32 = max(max(abs(p.z+1.13)-0.039,abs(p.y+12.171)-0.611),abs(p.x+0.191)-0.49);
    var inner: f32 = max(max(abs(p.z+1.13)-0.081,abs(p.y+12.171)-0.541),abs(p.x+0.191)-0.431);
    var panel: f32 = max(frame,-inner);
    var works: f32 = min(min(panel,min(hood,booth)),min(leg,web));
    return min(works,min(min(guard,min(deck,foot)),min(min(cap,beam),min(max(crossBar,q.x-3.091),min(mount,roller)))));
}
fn pylon(eye: vec3f, ray: vec3f, src: vec4f) -> vec4f {
    var col: vec4f = src;
    var base: f32 = 48.0*floor((eye.z+11.45)/48.0)+34.0;
    for (var i: i32 = 0; i < 2; i++) {
        var origin: vec3f = eye-vec3f(0.0,0.0,base+48.0*f32(i));
        var bounds: vec2f = slab(origin+vec3f(0.0,7.0,0.0),ray,vec3f(3.31,9.19,2.31));
        var d: f32 = max(0.09,bounds.x);
        var end: f32 = min(col.a,bounds.y);
        if (d > end) { continue; }
        for (var j: i32 = 0; j < 88; j++) {
            if (d > end) { break; }
            var p: vec3f = origin+d*ray;
            var h: f32 = ironwork(p);
            if (h < 0.002+0.0004*d) {
                var e: vec3f = vec3f(0.009,0.0,0.0);
                var n: vec3f = normalize(vec3f(ironwork(p+e),ironwork(p+e.yxy),ironwork(p+e.yyx))-vec3f(h-0.00001));
                var worn: f32 = fbm((p.xy+p.zy*0.41)*7.317);
                var glint: f32 = pow(sat(dot(reflect(ray,n),sun())),21.0);
                var oxide: vec3f = mix(vec3f(0.031,0.057,0.061),vec3f(0.331,0.139,0.051),smoothstep(0.411,0.639,worn));
                var l: f32 = sat(dot(n,sun()));
                var c: vec3f = oxide*(vec3f(0.311,0.417,0.491)*(0.611+0.311*n.y)+vec3f(3.17,1.57,0.691)*l);
                c += vec3f(3.711,1.731,0.571)*(glint+0.097*l*bell(h*67.11));
                var y: f32 = abs(wrap(p.y+0.41,1.61));
                var leg: f32 = 0.46+0.053*clamp(-p.y,0.0,14.0);
                var boss: f32 = abs(abs(p.x)-leg);
                var bolt: f32 = length(vec2f(boss,abs(y-0.083)));
                c += vec3f(0.39,0.19,0.061)*bell(43.0*bolt)*smoothstep(-11.7,-11.4,p.y);
                c *= 0.53+0.811*worn;
                if (p.y < -11.3) {
                    var slat: f32 = 0.071+0.539*smoothstep(0.001,0.017,abs(wrap(p.x,0.179)));
                    c *= slat;
                    if (abs(p.x+0.211) < 0.617 && p.z < -1.01 && p.z > -1.091 && p.y > -12.71) {
                        c = vec3f(0.031,0.081,0.087)*(0.711+worn);
                    }
                }
                var amount: f32 = 1.0-smoothstep(41.0,71.0,d);
                col = vec4f(mix(col.rgb,distant(c,d),amount),d);
                break;
            }
            d += max(0.0091,h*0.77);
        }
    }
    return col;
}

// A relay mast stands on the isolated eastern summit. Render the narrow
// truss and antennae at output density so the obstruction lamp stays visible.
fn relay(eye: vec3f, ray: vec3f, src: vec4f) -> vec4f {
    if (ray.x < 0.11) { return src; }
    var result: vec4f = src;
    var dz: f32 = 48.0*fract((summit(5).y+2.0-eye.z)/48.0)-2.0;
    for (var i: i32 = 0; i < 2; i++) {
        var z: f32 = dz+48.0*f32(i);
        var d: f32 = z/max(0.019,ray.z);
        if (d>result.a || d<1.0 || d>79.0) { continue; }
        var p: vec2f = eye.xy+ray.xy*d-summit(5).xw+vec2f(0.0,0.101);
        if (abs(p.x)>1.19 || p.y< -0.391 || p.y>5.891) { continue; }
        var u: f32 = sat(p.y/4.71);
        var w: f32 = 0.56-0.51*u;
        var post: f32 = abs(abs(p.x)-w)-0.071;
        var brace: f32 = abs(p.x-w*4.0*(abs(fract(p.y*0.73)-0.5)-0.25))*0.51-0.031;
        var beam: f32 = max(max(abs(p.x)-w,abs(wrap(p.y,0.711))-0.041),abs(p.y-2.21)-2.39);
        var iron: f32 = max(min(post,min(beam,brace)),abs(p.y-2.31)-2.511);
        var rim: f32 = min(length(p-vec2f(-0.27,2.71))-0.239,length(p-vec2f(0.23,3.67))-0.163);
        var strut: f32 = min(iron,min(rim,max(abs(p.x)-0.037,abs(p.y-4.91)-0.691)));
        var aa: f32 = d/max(uniforms.resolution.y,171.0);
        var f: f32 = 1.0-smoothstep(-aa*0.73,aa*0.73,strut);
        var base: vec3f = mix(vec3f(0.431,0.027,0.011),vec3f(0.531,0.631,0.731),step(0.5,fract(0.79*p.y)));
        if (rim < 0.011) { base = vec3f(0.73,0.697,0.617); }
        base *= 0.47+0.49*sat(0.39-p.x*2.11);
        var led: f32 = bell(length(p-vec2f(0.0,5.57))*11.71)*pow(sat(0.5+0.5*cos(4.0*cycle())),7.0);
        var c: vec3f = mix(result.rgb,distant(base,d),f)+vec3f(15.0,1.31,0.11)*led;
        result = vec4f(mix(result.rgb,c,1.0-smoothstep(53.0,79.0,d)),src.a);
    }
    return result;
}

fn girth(y: f32) -> f32 {
    return 0.093*sq(sat(-y))+0.047*sq(sat(y));
}
// The counterweight, bogie and sprung yoke meet at the saddle.
// Bound each assembly vertically before evaluating its small parts.
fn cabin(p: vec3f) -> f32 {
    var q: vec3f = abs(p);
    var d: f32 = 99.0;
    if (p.y > 1.13) {
        var loopX: f32 = length(vec2f(p.x+0.092,p.y-2.241));
        var beam: f32 = abs(loopX-0.867);
        var cheek: f32 = max(beam-0.084,q.z-0.067);
        var flange: f32 = max(abs(beam-0.087)-0.015,q.z-0.109);
        var arm: f32 = max(min(cheek,flange),-0.171-p.x);
        var grip: f32 = box(p-vec3f(0.041,3.125,0.0),vec3f(0.197,0.081,0.631))-0.031;
        var fork: f32 = box(vec3f(abs(p.x-0.049)-0.221,p.y-3.29,p.z),vec3f(0.021,0.118,0.477))-0.017;
        var axle: f32 = length(vec2f(q.z-0.371,p.y-3.393));
        var wheel: f32 = min(max(axle-0.167,abs(p.x-0.049)-0.189),max(axle-0.069,abs(p.x-0.049)-0.29));
        var rod: f32 = length(vec2f(p.x-0.581,p.z));
        var coil: f32 = length(vec2f(rod-0.091,wrap(p.y,0.057)))-0.016;
        var spring: f32 = max(min(coil,rod-0.061),abs(p.y-1.491)-0.219);
        var socket: f32 = box(p-vec3f(0.181,1.334,0.0),vec3f(0.531,0.047,0.131))-0.023;
        d = min(min(min(wheel,fork),min(arm,grip)),min(spring,socket));
    } else { d = 1.27-p.y; }
    if (p.y > 1.47) { return min(d,p.y-1.347); }
    var roll: f32 = girth(p.y);
    var body: f32 = box(p,vec3f(0.907-roll,1.019,1.126-roll))-0.211;
    var vent: f32 = box(p-vec3f(0.0,1.241,0.0),vec3f(0.617,0.057,0.811))-0.031;
    var roof: f32 = box(p-vec3f(0.0,1.071,0.0),vec3f(0.973,0.017,1.191))-0.119;
    var base: f32 = box(p+vec3f(0.0,1.23,0.0),vec3f(0.821,0.047,1.03))-0.027;
    var bumper: f32 = box(p+vec3f(0.0,1.141,0.0),vec3f(0.901,0.006,1.131))-0.083;
    var runner: f32 = box(vec3f(q.x-0.761,p.y+1.343,p.z),vec3f(0.049,0.071,0.891))-0.017;
    var rail: f32 = max(length(vec2f(p.y+1.371,q.z-0.737))-0.043,q.x-0.923);
    var lamp: f32 = max(length(p.xy+vec2f(0.0,0.551))-0.207,abs(p.z+1.331)-0.091);
    var dome: f32 = length(vec3f(p.xy+vec2f(0.0,0.551),1.49*(p.z+1.37)))-0.17;
    lamp = min(lamp,dome*0.67);
    var latch: f32 = box(vec3f(q.x-1.111,p.y+0.347,p.z-0.219),vec3f(0.037,0.009,0.067))-0.023;
    var floorwork: f32 = min(min(rail,runner),min(bumper,base));
    return min(d,min(min(latch,floorwork),min(min(lamp,roof),min(vent,body*0.84))));
}
// A curved pane samples both the sky and the darker, nearer line of trees.
fn mirrorSky(r: vec3f) -> vec3f {
    var v: vec3f = normalize(vec3f(0.433,0.029,-1.0));
    var dist: f32 = min(length(r-v),length(r+v)*1.031);
    var path: f32 = r.x+0.871*r.z;
    var f: f32 = fbm(vec2f(16.11*path,3.13*r.z));
    var h: f32 = fbm(vec2f(5.31*path,19.71*r.y));
    var sky: f32 = fbm(r.xy*vec2f(7.27,21.71)+vec2f(r.z*4.5));
    var horizon: f32 = -0.091+0.173*smoothstep(0.39,0.73,f)+0.053*(h-0.5);
    var wash: f32 = bell(dist*2.79);
    var c: vec3f = mix(vec3f(0.131,0.23,0.33),vec3f(1.39,0.491,0.171),wash);
    c *= 0.19+0.69*smoothstep(0.29,0.61,sky);
    c += vec3f(1.97,0.791,0.13)*bell(21.17*(sky-0.61))*wash;
    c += vec3f(3.17,1.079,0.179)*bell(27.0*dist);
    var farLine: f32 = smoothstep(horizon+0.009,horizon+0.089,r.y);
    var bank: vec3f = mix(vec3f(0.017,0.071,0.073),vec3f(0.311,0.161,0.071),wash);
    c = mix(bank*(0.417+0.71*h),c,farLine);
    var woods: vec3f = vec3f(0.011,0.031,0.043)*(0.31+1.131*h);
    return mix(woods,c,smoothstep(horizon-0.049,horizon+0.039,r.y));
}
fn lacquer(p: vec3f, ray: vec3f, n: vec3f) -> vec3f {
    var q: vec3f = abs(p);
    var front: bool = p.z < -1.313;
    var lamp: f32 = length(p.xy+vec2f(0.0,0.551));
    // The brass headlamp surrounds a ribbed lens and wire cage.
    if (front && lamp < 0.215) {
        var brassRim: vec3f = vec3f(0.72, 0.40, 0.11) * (0.65 + 0.35 * sat(dot(n, sun())));
        if (lamp < 0.168) {
            var lensR: f32 = lamp / 0.168;
            var cage: f32 = min(abs(p.x), abs(p.y + 0.551));
            var rings: f32 = 0.72 + 0.28 * cos(lensR * 26.0);
            var filament: vec3f = vec3f(5.8, 3.2, 0.95) * exp(-sq(lensR * 1.45)) * rings;
            filament += vec3f(1.1, 0.55, 0.14) * (1.0 - lensR);
            var wire: f32 = 1.0 - smoothstep(0.008, 0.014, cage);
            return mix(filament, vec3f(0.09, 0.06, 0.03), wire * 0.88);
        }
        return brassRim;
    }
    // Use a stable tangent on each face, including the curved corner posts.
    var end: f32 = step(q.x+0.219,q.z);
    var x: f32 = mix(p.z,p.x,end);
    var y: f32 = p.y-0.401;
    var pitch: f32 = mix(0.591,0.649,end);
    var across: f32 = wrap(x+0.5*pitch*(1.0-end),pitch);
    var uv: vec2f = vec2f(x,p.y);
    var grit: f32 = noise2(uv*95.0);
    var rough: f32 = fbm(uv*18.0);
    var patina: f32 = fbm(uv*7.5+vec2f(3.1,1.7));
    var seam: f32 = pitch*0.5-abs(across);
    var lip: f32 = mix(1.137,0.911,end)-abs(x);
    var corner: vec2f = max(vec2f(0.123-min(seam,lip),abs(y)-0.437),vec2f(0.0));
    var win: f32 = length(corner)-0.091;
    var mould: f32 = min(abs(abs(y)-0.579),abs(p.y+1.021));
    var weather: f32 = sat(0.17+0.681*rough+0.27*grit);
    var wear: f32 = smoothstep(0.67,0.86,patina+0.26*(rough-0.5)+0.13*(1.0-grit));
    var dirt: f32 = bell((p.y+0.93)*3.71);
    var scratch: f32 = bell((patina-0.393)*181.0)*smoothstep(0.45,0.83,grit);
    var base: vec3f = vec3f(0.781,0.018,0.007)*uniforms.enamel;
    base = mix(base,vec3f(0.091,0.027,0.013),wear*(0.17+0.81*dirt));
    var brass: vec3f = vec3f(0.671,0.319,0.087)*(0.57+0.79*patina);
    var metal: f32 = 0.0;
    var hardware: bool = p.y>1.207 || p.y< -1.073;
    if (hardware || abs(y)<0.553 || mould<0.029) {
        metal = 1.0;
        base = vec3f(0.067,0.063,0.057);
        if (!hardware && (mould<0.021 || (win>0.009 && win<0.026))) { base = brass; }
        if (win<0.009) { base *= 0.081; }
    }
    if (p.y>1.331 && p.y<3.047) {
        var band: f32 = abs(length(vec2f(p.x+0.092,p.y-2.241))-0.867);
        var rib: f32 = bell((band-0.089)*91.0);
        var spring: f32 = length(vec2f(p.x-0.581,p.z));
        base += brass*(0.37*rib+0.29*bell(119.0*(spring-0.091)));
        var boss: f32 = length(vec2f(wrap(atan2(p.y-2.241,p.x+0.092),0.271),band));
        base *= 1.0+2.131*bell(37.0*boss);
    }
    if (p.y>3.047 && abs(p.x-0.049)>0.151) {
        var axle: f32 = length(vec2f(q.z-0.371,p.y-3.393));
        if (abs(axle-0.131)<0.017 || axle<0.051) { base = brass; }
    }
    if (!hardware && p.y< -0.197 && p.y> -1.013) {
        if (end<0.5) {
            var door: f32 = abs(abs(x)-0.591);
            base *= 1.0-0.94*bell(door*57.7);
            if (door<0.031 && abs(abs(p.y+0.631)-0.247)<0.079) { base = brass*0.57; }
            if (q.x>1.113 && abs(x-0.219)<0.111 && abs(p.y+0.347)<0.051) { base = brass; }
            var vent: vec2f = abs(vec2f(x-0.891,p.y+0.741));
            if (max(vent.x-0.137,vent.y-0.109)<0.0) {
                base *= 0.11+0.53*bell(107.0*wrap(p.y,0.047));
            }
        }
        var bolt: f32 = length(vec2f(wrap(x,0.131),abs(p.y+0.619)-0.347));
        base = mix(base,brass,0.67*bell(bolt*83.0));
        base += vec3f(0.33,0.131,0.071)*scratch;
    }
    var glass: f32 = 1.0-smoothstep(-0.017,0.003,win);
    var axis: vec3f = vec3f(end,0.0,1.0-end);
    var ripple: f32 = 0.0047*(rough-0.5)+0.0017*(grit-0.5);
    var normal: vec3f = normalize(n+axis*(glass*(0.053*x+0.073*across)+ripple)+vec3f(0.0,0.067*y*glass,0.0));
    var r: vec3f = reflect(ray,normal);
    var key: f32 = sat(dot(normal,sun()));
    var lit: vec3f = vec3f(0.41,0.50,0.63)*sat(0.73+0.47*n.y)+vec3f(2.41,1.17,0.431)*key;
    var rim: f32 = pow(1.0-sat(dot(-ray,normal)),3.0);
    var glint: f32 = pow(sat(dot(r,sun())),121.0);
    var col: vec3f = base*lit*(0.21+1.13*weather);
    col += vec3f(3.1,1.49,0.57)*glint*(0.13+0.81*weather)*(0.13+0.87*metal);
    var reflected: vec3f = mirrorSky(r);
    col += vec3f(0.71,0.311,0.097)*(0.53+0.47*weather)*sat(-n.x)*bell((p.y-0.371)*1.31);
    col += reflected*(0.031+0.109*metal+0.21*rim);
    col += vec3f(1.31,0.67,0.17)*bell(179.0*(mould-0.013))*weather;
    if (glass>0.0) {
        var rear: vec2f = uv-0.43*vec2f(dot(axis,ray),ray.y)/max(0.27,-dot(ray,n));
        var frame: f32 = abs(wrap(rear.x,0.717));
        var trans: f32 = smoothstep(0.023,0.071,frame)*smoothstep(-0.031,0.11,rear.y);
        var gasket: f32 = smoothstep(0.0,0.071,-win);
        var trace: f32 = noise2(uv*vec2f(81.37,4.71));
        var inside: vec3f = vec3f(0.003,0.006,0.011)+vec3f(0.009,0.027,0.037)*trans;
        inside += vec3f(1.93,0.891,0.27)*bell(13.71*length(r+normalize(vec3f(0.481,-0.09,-1.0))))*gasket;
        inside += reflected*(0.27+0.37*rim)*(0.47+0.53*gasket)*(0.89+0.17*trace);
        col = mix(col,inside,glass);
    }
    return col;
}
fn gondolas(eye: vec3f, ray: vec3f, bg: vec4f) -> vec4f {
    if (ray.x < -0.11) { return bg; }
    var result: vec4f = bg;
    var u: f32 = 24.0*fract((11.171-2.0*eye.z)/24.0)-2.0;
    for (var i: i32 = 0; i < 4; i++) {
        var dz: f32 = u+24.0*f32(i);
        if (dz > 81.0) { break; }
        var z: f32 = eye.z+dz;
        var q: vec3f = eye-vec3f(2.611,lineHeight(z),z);
        var angle: f32 = 0.071*uniforms.swing*sin(0.26179939*z+cycle()*3.0);
        var origin: vec3f = vec3f(turn(q.xy,angle),q.z)+vec3f(0.0,3.211,0.0);
        var dir: vec3f = vec3f(turn(ray.xy,angle),ray.z);
        var bounds: vec2f = slab(origin-vec3f(0.0,1.011,0.0),dir,vec3f(1.203,2.613,1.53));
        var d: f32 = max(0.11,bounds.x);
        var stop: f32 = min(bounds.y,result.a);
        if (d>stop) { continue; }
        for (var j: i32 = 0; j < 256; j++) {
            if (d > stop) { break; }
            var p: vec3f = origin+d*dir;
            var h: f32 = cabin(p);
            if (h < 0.00063+0.00023*d) {
                var e: vec3f = vec3f(0.0071,0.0,0.0);
                var a: vec3f = vec3f(cabin(p+e),cabin(p+e.yxy),cabin(p+e.yyx));
                var b: vec3f = vec3f(cabin(p-e),cabin(p-e.yxy),cabin(p-e.yyx));
                var n: vec3f = normalize(a-b+vec3f(0.000001));
                var c: vec3f = lacquer(p,dir,n);
                var opacity: f32 = 1.0-smoothstep(57.0,79.0,d);
                result = vec4f(mix(result.rgb,distant(c,d),opacity),d);
                break;
            }
            d += max(h*0.981,0.00071);
        }
    }
    return result;
}

fn draw(uv: vec2f) -> vec4f {
    var size: vec2i = vec2i(textureDimensions(worldTex,0));
    var c: vec4f = textureLoad(worldTex,min(vec2i(uv*vec2f(size)),size-vec2i(1)),0);
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    c = pylon(eye,ray,relay(eye,ray,c));
    c = cables(eye,ray,c);
    c = gondolas(eye,ray,c);
    var grain: f32 = (hashCell(floor(uv*uniforms.resolution))-0.5)*0.009;
    return vec4f(clamp(expose(c.rgb)+vec3f(grain),vec3f(0.0),vec3f(1.0)),1.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
