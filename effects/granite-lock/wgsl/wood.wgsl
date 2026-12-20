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



fn sq(a: f32) -> f32 { return a*a; }

fn tide() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn level() -> f32 { return -0.291+0.761*uniforms.fill+0.037*sin(2.0*tide()); }
fn camera() -> vec3f {
    var t: f32 = tide();
    return vec3f(-2.041+0.981*(uniforms.travel-0.5)+0.171*cos(t),2.061+0.571*(uniforms.altitude-0.5),0.19+1.919*(uniforms.approach-0.5));
}
fn lantern(k: f32) -> vec3f {
    return vec3f(-3.913,3.921-0.337*k,4.421+2.69*k);
}

fn mooring() -> vec3f { return vec3f(-3.079,0.819,3.243); }

// Catenary links, braided turns, wall brackets and plants, all in the camera frame.

// Solve the projected free fall from each leaking lintel.
// The velocity and release altitude also locate the foam source below.
fn outlet(k: i32) -> vec4f {
    var wing: f32 = 1.0;
    if (k%2==0) { wing = -1.0; }
    var along: f32 = 1.211-0.151*wing;
    var y: f32 = 4.277;
    if (k>=2) { along = 2.371+0.237*wing; y = 2.971; }
    if (k>=4) { along = 0.691+0.237*wing; y = 1.66; }
    if (k>=6) { along = 3.091; y = 4.23; }
    if (k==8) { along = 0.0; y = 2.411; }
    var angle: f32 = 0.213+0.011*uniforms.pressure+0.0017*sin(2.0*tide());
    var z: f32 = 11.97-sin(angle)*along-0.39;
    var v: f32 = 0.311+uniforms.pressure*(0.531+0.271*sin(17.91*f32(k)));
    return vec4f(1.041+wing*along*cos(angle),y,z,v);
}
fn draw(pixel: vec2f) -> vec4f {
    var groupId: i32 = i32(pixel.y)/2;
    var i: i32 = i32(pixel.x);
    var k: f32 = f32(i);
    var g: f32 = f32(groupId);
    var v: f32 = floor(pixel.y)-2.0*g;
    var t: f32 = tide();
    var a: f32 = hashCell(vec2f(k,g));
    var b: f32 = hashCell(vec2f(k,g+43.0));
    var c: f32 = hashCell(vec2f(k,g+91.0));
    var r: f32 = 0.0;
    var p: vec3f = vec3f(0.0);
    if (groupId>=18) {
        var head: vec4f = outlet(groupId-18);
        var duration: f32 = sqrt(max(0.0,2.0*(head.y-level())/9.81));
        var deflect: f32 = step(3.319,head.y)+step(2.117,head.y);
        var z: f32 = head.z-head.w*duration-0.219*deflect;
        head.x += 0.11*deflect*sin(f32(groupId-18)*7.11);
        var f: f32 = fract((7.0+floor(b*5.0))*fract(uniforms.time)+a);
        var angle: f32 = b*6.283185;
        var reach: f32 = 0.091+0.69*c;
        var height: f32 = (0.071+0.741*sq(c))*(0.71+0.517*uniforms.pressure);
        var y: f32 = level()+4.0*height*f*(1.0-f)-0.027;
        p = vec3f(head.x+cos(angle)*(0.13+reach*f),y,z+sin(angle)*reach*f-0.217*f);
        r = (0.009+0.017*b)*smoothstep(0.0,0.19,f)*(1.0-smoothstep(0.67,1.0,f));
        return vec4f(p-camera(),r);
    }
    if (groupId<3) {
        var u: f32 = (k+v)/80.0;
        var coil: f32 = u*14.191+1.719;
        var twist: f32 = u*163.11+g*2.094395;
        var rad: f32 = 0.249+0.017*cos(twist);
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
        var x: f32 = -4.181+0.149*sin(17.11*tuft)+0.131*c;
        if (i32(tuft)%5==1) { x = -2.317-0.091*b; }
        if (tuft<6.0) { x = -3.631+0.137*sin(3.17*tuft); }
        var stairZ: f32 = z-1.791*step(8.235,z);
        var y: f32 = 0.819+0.111*min(4.0,floor(max(0.0,stairZ-4.371)/0.519+step(4.371,stairZ)));
        if (z>8.235) { y += 0.111*floor((z-8.235)/0.519+1.0); }
        var wind: f32 = 0.061*sin(3.0*t+z*1.91);
        var offset: vec3f = vec3f(0.43*(a-0.5)+wind,0.113+0.291*b,0.39*(c-0.5));
        p = vec3f(x,y-0.011,z)+v*offset;
        r = mix(0.009,0.002,v);
        if (i%3==0) { r += 0.019*sin(b*1.1); }
    } else {
        var z: f32 = 11.71+2.411*sin(g*7.31);
        var x: f32 = 6.311+1.211*(g-13.0);
        var ht: f32 = 3.171+0.891*sin(g*2.39);
        if (groupId==17) { x = -5.417; ht = 4.19; z = 14.91; }
        var root: vec3f = vec3f(x,2.591,z);
        if (i<8) {
            var u: f32 = (k+v)/8.0;
            p = root+vec3f(0.19*u*sin(g*18.71),u*ht,0.0);
            r = 0.131-0.111*u;
        } else {
            var id: f32 = f32((i-8)/4);
            var az: f32 = 2.399*id+g;
            var u: f32 = 0.29+0.039*id;
            var len: f32 = (1.31+0.291*sin(id*7.11))*sqrt(1.1-u);
            var foot: vec3f = root+vec3f(0.19*u*sin(g*18.71),u*ht,0.0);
            var axis: vec3f = vec3f(cos(az),0.171+0.291*b,sin(az));
            var h: f32 = 0.173+0.117*hashCell(vec2f(id,g+13.0));
            var limb: vec3f = vec3f(cos(az),h,sin(az))*len;
            if (i%4==0) {
                p = foot+v*limb;
                r = 0.049-0.031*v;
            } else {
                var twig: vec3f = vec3f(0.47*(a-0.5),0.21*b,0.41*(c-0.5))+axis*(0.29+0.171*c);
                p = foot+limb*(0.57+0.411*a)+v*twig;
                r = (0.071+0.029*sqrt(1.0-u))*mix(0.611,1.0,v);
            }
        }
    }
    return vec4f(p-camera(),r);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
