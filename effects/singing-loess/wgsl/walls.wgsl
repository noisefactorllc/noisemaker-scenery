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
    suspension: f32,
    striation: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn sq(a: f32) -> f32 { return a*a; }

fn passage(z: f32) -> f32 {
    var a: f32 = 0.25*z+6.28318530718*fract(uniforms.time);
    return 0.611*sin(2.0*a)+0.321*sin(3.0*a+0.713)+0.157*sin(5.0*a-0.617);
}

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var z: f32 = 0.571+0.397*(uniforms.approach-0.5);
    var x: f32 = mix(passage(z),passage(5.37),0.433)+0.25*(uniforms.travel-0.5)+0.109*sin(3.0*phase);
    return vec3f(x,1.041+0.56*uniforms.altitude+0.079*cos(3.0*phase),z);
}

fn shaftBase() -> vec2f {
    return vec2f(passage(5.37)+0.923,5.37);
}

// Paired ledges. The strata are anchored to the same periodic rock
// as the particles. Vertical offsets move the undercuts and their rims.
fn jamb(y: f32, a: f32, s: f32) -> f32 {
    var p: f32 = y+0.51*sin(5.0*a+1.31*s+0.51*y)+0.19*sin(7.0*a+0.83*y*s);
    var layer: f32 = p+0.163*sin(1.61*y+3.0*a)+0.23*s;
    var undercut: f32 = sin(2.73*layer+0.417*sin(3.81*layer));
    var flute: f32 = 0.519*sin(3.0*a+1.33*s+1.11*y)+0.317*sin(6.0*a+0.971*p);
    var rib: f32 = 0.5+0.5*sin(layer*8.71+0.39*sin(9.0*a));
    var fold: f32 = 0.353*undercut+0.111*sq(rib)+0.113*flute;
    return flute+fold+uniforms.striation*0.043*sin(26.7*layer+0.87*sin(19.0*a));
}

fn draw(pixel: vec2f) -> vec4f {
    var z: f32 = floor(pixel.x)*0.05;
    var y: f32 = floor(pixel.y)*0.05;
    var a: f32 = 0.25*z+6.28318530718*fract(uniforms.time);
    var run: f32 = passage(z);
    var upper: f32 = smoothstep(2.29,6.17,y);
    var drift: f32 = 0.261*sin(0.81*y+5.0*a)+0.13*(uniforms.suspension-0.5);
    var span: f32 = 1.711+0.317*cos(4.0*a+0.71*y)+0.237*sin(1.71*y+3.0*a);
    var foot: f32 = 0.179*exp(-sq(1.97*y));
    var neckZ: f32 = smoothstep(4.1,14.7,z);
    var width: f32 = span-0.23*upper-foot-0.691*neckZ;
    var left: f32 = max(1.171-0.47*upper,width+0.817*jamb(y,a,-1.0));
    var right: f32 = max(1.171-0.47*upper,width+0.817*jamb(y,a,1.0));
    var roll: f32 = 0.39*sin(2.0*a+0.391*y+0.83*sin(4.0*a-0.97*y));
    var neck: f32 = smoothstep(4.0,5.7,y+0.719*sin(3.0*a-0.317*y));
    var center: f32 = mix(run,0.37*run+0.63*passage(5.37),0.69*(1.0-smoothstep(2.11,7.1,z)))+drift+roll*smoothstep(0.83,4.31,z)+neckZ*1.089*sin(0.893*z+1.51+0.29*sin(a));
    var screenL: f32 = 0.493*exp(-sq((z-3.97+0.69*y+0.637*sin(2.0*a))*0.911));
    var screenR: f32 = 0.297*exp(-sq((z-3.13-0.39*y-0.713*sin(3.0*a))*1.131));
    var direct: f32 = 1.0-smoothstep(5.7,14.3,z);
    var prop: f32 = 0.26*sin(0.95*z+0.89*y+0.27*sin(6.0*a));
    var course: f32 = mix(center,passage(5.37)+prop,0.631*smoothstep(1.13,4.7,z)*direct);
    var lip: vec2f = vec2f(course-left+neck+screenL,course+right-neck-screenR);
    var eyeRelief: f32 = exp(-sq(0.639*(z-1.69)))*sq(0.5-0.5*cos(6.28318530718*fract(uniforms.time)));
    lip.x -= eyeRelief*(0.719+0.317*sin(y*2.73+z*0.581)+0.109*sin(y*6.19+z*1.51));
    var beam: vec2f = shaftBase()+y*vec2f(0.197,-0.137);
    var openSlot: f32 = 1.0-smoothstep(0.473,1.731,abs(z-beam.y));
    var aperture: vec2f = vec2f(min(lip.x,beam.x-0.737),max(lip.y,beam.x+0.53));
    lip = mix(lip,aperture,openSlot);
    // Open the sightline into the well while keeping the foreground
    // shelves out of the moving column of sediment.
    var rel: f32 = clamp((z-0.57)/4.8,0.0,1.0);
    var arch: f32 = mix(camera().x,beam.x,rel);
    var influence: f32 = smoothstep(0.89,2.391,z)*(1.0-smoothstep(4.91,6.11,z));
    var limit: f32 = arch+0.311+0.071*sin(2.97*y+3.0*a)+0.097*cos(7.73*y+5.0*a);
    var ceiling: f32 = smoothstep(0.0,0.493,limit-lip.y);
    lip.y += influence*ceiling*(limit-lip.y);
    var roof: f32 = smoothstep(2.97,4.13,y+0.41*sin(2.0*a));
    var gap: f32 = smoothstep(6.7,9.81,z)*(1.0-smoothstep(10.17,13.31,z));
    var well: f32 = passage(5.37)-0.29+0.13*sin(2.79*y+0.61*z);
    lip.x = mix(lip.x,min(lip.x,well-0.51),gap);
    lip.y = mix(lip.y,max(lip.y,well+0.47),gap);
    var frame: f32 = mix(center,beam.x,openSlot);
    lip = mix(lip,vec2f(frame)+vec2f(1.0,-1.0)*(0.371-0.693*openSlot),roof);
    return vec4f(lip,0.0,0.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
