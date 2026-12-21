// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    fill: f32,
    pressure: f32,
    lamps: f32,
    weather: f32,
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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn level() -> f32 { return -0.291+0.761*uniforms.fill+0.037*sin(2.0*tide()); }

fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.465+0.876*(uniforms.travel-0.5)+0.171*cos(t),1.916+0.487*(uniforms.altitude-0.5),0.43+1.549*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var narrow: f32 = 1.0-smoothstep(0.69,1.31,uniforms.resolution.x/uniforms.resolution.y);
    var screen: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.271);
    var yz: vec2f = turn(vec2f(screen.y,1.024-0.031*narrow),-0.004+0.031*sin(tide()));
    var xz: vec2f = turn(vec2f(screen.x,yz.y),-0.216-0.059*narrow+0.091*(uniforms.travel-0.5));
    return normalize(vec3f(xz.x,yz.x,max(0.01,xz.y)));
}

fn lantern(k: f32) -> vec3f {
    return vec3f(-3.913,4.105-0.387*k,5.918+2.177*k);
}
fn swing(k: f32) -> f32 { return 0.071*sin(tide()*3.0+k*2.73)+0.039*sin(5.0*tide()+k); }
fn flame(k: f32) -> f32 { return (0.961+0.041*sin(tide()*7.0+2.19*k)+0.037*sin(tide()*11.0+1.31*k))*(0.17+1.611*uniforms.lamps); }

fn mooring() -> vec3f { return vec3f(-3.428,0.819,3.965); }

// Each lintel has its own lip. The lowest outlets feed the wave
// surface and the ballistic particles with the same launch conditions.
fn spill(k: i32, tier: i32) -> vec4f {
    var wing: f32 = 1.0;
    if (k%2==0) { wing = -1.0; }
    var along: f32 = 0.834-0.097*wing+0.057*f32(tier);
    if (k>=2) { along = 2.42+0.118*wing; }
    if (k>=4) { along = 1.418+0.137*wing; }
    if (k>=6) { along = 2.891+0.051*wing; }
    var lip: f32 = 0.703-0.134*f32(tier);
    var angle: f32 = 0.213+0.011*uniforms.pressure+0.0017*sin(2.0*tide());
    var y: f32 = 1.645+1.311*f32(tier);
    var x: f32 = 1.041+wing*(0.009+0.021*uniforms.pressure+cos(angle)*along-sin(angle)*lip);
    var z: f32 = 11.97-sin(angle)*along-cos(angle)*lip;
    var v: f32 = 0.094+uniforms.pressure*(0.097+0.063*sin(17.91*f32(k)));
    if (tier==0) { v = 0.428+uniforms.pressure*(0.514+0.257*sin(17.91*f32(k))); }
    if (k==8) { x = 1.041; z = 11.281; y = 2.471; }
    return vec4f(x,y,z,v);
}
fn outlet(k: i32) -> vec4f { return spill(k,0); }

fn draw(pixel: vec2f) -> vec4f {
    var groupId: i32 = i32(pixel.y)/2;
    var i: i32 = i32(pixel.x);
    var k: f32 = f32(i);
    var g: f32 = f32(groupId);
    var v: f32 = floor(pixel.y)-2.0*g;
    var t: f32 = tide();
    var detail: bool = groupId >= 27;
    if (detail) { groupId -= 22; }
    var a: f32 = hashCell(vec2f(k,g));
    var b: f32 = hashCell(vec2f(k,g+43.0));
    var c: f32 = hashCell(vec2f(k,g+91.0));
    if (detail) { g -= 22.0; }
    var r: f32 = 0.0;
    var p: vec3f = vec3f(0.0);
    if (groupId>=18) {
        var head: vec4f = outlet(groupId-18);
        var duration: f32 = sqrt(max(0.0,2.0*(head.y-level())/9.81));
        var z: f32 = head.z-head.w*duration;
        var f: f32 = fract((7.0+floor(b*5.0))*fract(uniforms.time)+a);
        var angle: f32 = b*6.283185;
        var reach: f32 = 0.118+0.677*c;
        var height: f32 = (0.071+0.741*sq(c))*(0.71+0.517*uniforms.pressure);
        var y: f32 = level()+4.0*height*f*(1.0-f)-0.027;
        p = vec3f(head.x+cos(angle)*(0.13+reach*f),y,z+sin(angle)*reach*f-0.217*f);
        r = (0.006+0.014*b)*smoothstep(0.0,0.19,f)*(1.0-smoothstep(0.67,1.0,f));
        return vec4f(p-camera(),r);
    }
    if (groupId<3) {
        var u: f32 = (k+v)/80.0;
        var coil: f32 = u*14.191+1.719;
        var twist: f32 = u*163.11+g*2.094395;
        var rad: f32 = 0.238+0.015*cos(twist);
        p = mooring()+vec3f(rad*sin(coil),0.197+0.197*u+0.017*sin(twist),rad*cos(coil));
        r = 0.021;
    } else if (groupId==3) {
        var j: f32 = floor(k*0.1);
        var phi: f32 = (f32(i%10)+v)*0.6283185;
        var l: f32 = 0.111*j+0.073*cos(phi);
        var w: f32 = 0.037*sin(phi);
        var ang: f32 = j*1.571;
        var y: f32 = 0.051+0.261*sq(max(0.0,1.0-l*2.11));
        p = mooring()+vec3f(0.221+0.711*l+0.7*w*cos(ang),y+w*sin(ang),-0.113-0.701*l+0.71*w*cos(ang));
        r = 0.014;
    } else if (groupId==4) {
        var ring: f32 = floor(k/20.0);
        var u: f32 = (f32(i%20)+v)/20.0;
        var h: f32 = 0.113*(1.0-0.741*u);
        var phi: f32 = -1.571+8.1*u;
        var z: f32 = 0.0;
        var q: vec2f = vec2f(-0.419+h*cos(phi),0.117+h*sin(phi));
        var lamp: f32 = floor(ring/2.0);
        if ((i/20)%2==1) {
            q = vec2f(-0.541,0.0)+0.491*vec2f(1.0-cos(1.571*u),-1.0+sin(1.571*u));
        }
        p = lantern(lamp)+vec3f(q,z);
        r = 0.017;
    } else if (groupId<13) {
        var tuft: f32 = floor(k*0.125)+(g-5.0)*10.0;
        var z: f32 = 1.409+0.107*tuft+0.11*sin(1.171*tuft);
        var x: f32 = -4.147+0.231*sin(17.11*tuft)+0.146*cos(tuft);
        if (tuft<21.0) { z = 2.84+0.081*tuft; x = -3.829+0.166*sin(2.64*tuft); }
        if (detail) {
            var blade: f32 = floor(k*0.5);
            a = hashCell(vec2f(blade,g+115.0));
            b = hashCell(vec2f(blade,g+125.0));
            c = hashCell(vec2f(blade,g+133.0));
            x += 0.416*(a-0.348);
            z += 0.351*(c-0.427);
        }
        var y: f32 = 0.819+0.111*min(4.0,floor(max(0.0,z-4.371)/0.519+step(4.371,z)));
        if (z>=8.235) { y = 1.263+0.111*floor((z-8.235)/0.519+1.0); }
        var wind: f32 = 0.057*sin(3.0*t+z*1.91);
        var origin: vec3f = vec3f(x,y-0.073,z);
        if (detail) {
            var f: f32 = 0.5*(f32(i%2)+v);
            var tall: f32 = 0.347+0.447*b;
            var arc: vec3f = vec3f(0.63*(a-0.467)+wind,tall*(1.36-0.719*f),0.414*(c-0.5));
            p = origin+arc*f;
            r = mix(0.0063,0.0014,f);
        } else {
            var offset: vec3f = vec3f(0.444*(a-0.5)+wind,0.134+0.346*b,0.461*(c-0.5));
            p = origin+v*offset;
            r = mix(0.006,0.002,v);
            if (i%3==0) { r += v*(0.006+0.021*b); }
        }
    } else {
        var z: f32 = 11.71+2.411*sin(g*7.31);
        var x: f32 = 7.311+1.41*(g-13.0);
        var ht: f32 = 4.104+0.857*sin(g*2.39);
        if (groupId==17) { x = -5.84; ht = 5.714; z = 13.913; }
        var root: vec3f = vec3f(x,2.591,z);
        if (i<8 && !detail) {
            var u: f32 = (k+v)/8.0;
            p = root+vec3f(0.19*u*sin(g*18.71),u*ht,0.0);
            r = 0.083-0.072*u;
        } else {
            var id: f32 = f32(max(i-8,0)/4);
            if (detail) { id = f32(i/4)*0.916; }
            var az: f32 = 2.399*id+g;
            var u: f32 = 0.29+0.039*id;
            var len: f32 = (1.781+0.367*sin(id*7.11))*sqrt(1.071-u);
            var foot: vec3f = root+vec3f(0.19*u*sin(g*18.71),u*ht,0.0);
            var axis: vec3f = vec3f(cos(az),0.103+0.237*b,sin(az));
            var h: f32 = 0.017+0.071*hashCell(vec2f(id,g+13.0));
            var limb: vec3f = vec3f(cos(az),h,sin(az))*len;
            if (i%4==0) {
                p = foot+v*limb;
                r = 0.023-0.016*v;
            } else {
                var twig: vec3f = vec3f(0.437*(a-0.5),0.054*b,0.519*(c-0.5))+axis*(0.176+0.267*c);
                p = foot+limb*(0.57+0.411*a)+v*twig;
                r = (0.049+0.053*sqrt(1.0-u))*mix(0.611,1.0,v);
            }
        }
    }
    return vec4f(p-camera(),r);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
