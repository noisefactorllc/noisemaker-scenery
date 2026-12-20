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

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}



fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn cycle(s: f32) -> f32 { return 24.0*fract(s/24.0+0.5)-12.0; }
fn cp(q: f32) -> f32 { return 6.28318530718*fract(q/24.0); }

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
fn coastline(z: f32) -> f32 {
    var a: f32 = cp(z);
    return 2.237+2.291*cos(2.0*a-4.189)+0.319*sin(7.0*a+1.73)+0.139*cos(a*19.0+0.71);
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(384.0,0.0))/40.0;
    var t: f32 = wave();
    var x: f32 = p.x;
    var z: f32 = p.y;
    var grit: f32 = weather(p,53.0);
    var buckle: f32 = weather(p,11.0);
    var rock: f32 = weather(p,27.0);
    var edge: f32 = coastline(z)-x+0.671*(buckle-0.511)+0.461*(rock-0.51);
    var shore: f32 = smoothstep(-0.43,0.161,edge);
    var drop: f32 = smoothstep(-0.711,0.07,edge);
    var tube: f32 = 0.0;
    var axis: f32 = 0.0;
    var inside: f32 = 100.0;
    for (var i: i32 = 0; i < 4; i++) {
        var side: f32 = f32(i);
        var cluster: f32 = floor(side*0.5);
        var alt: f32 = fract(side*0.5)*2.0;
        var base: f32 = 4.211+cluster*12.0+alt*4.211;
        var offset: f32 = 0.511*sin(x*1.331+side*3.21)+0.137*sin(x*2.971+1.3)+0.63*(rock-0.5)+0.241*(grit-0.5);
        var dz: f32 = cycle(z-base+x*(0.773-alt*0.211)+offset);
        var width: f32 = 0.263+0.317*buckle+0.151*cos(x*2.171+3.19*side)+0.071*sin(t*2.0+side);
        var across: f32 = abs(dz)/max(0.13,width);
        if (across < inside) {
            inside = across;
            axis = dz;
            tube = x+0.373*side;
        }
    }
    var u: f32 = sat(inside);
    var river: f32 = 1.0-smoothstep(0.84,1.03,inside+0.91*(grit-0.5));
    var path: f32 = tube+(1.0-drop)*1.77;
    var run: f32 = 2.0*fract(uniforms.time);
    var shear: f32 = 0.237*sin(1.731*path+3.71*axis-t*3.0);
    var advect: vec2f = vec2f(1.137*path-run+0.111*u+shear,axis*5.91+0.49*buckle+0.21*grit);
    var raft: f32 = tile(advect,vec2f(2.0,31.0));
    var streak: f32 = tile(advect*vec2f(3.0,3.7),vec2f(6.0,127.0));
    var flame: f32 = tile(advect*vec2f(7.0,11.7),vec2f(14.0,371.0));
    var swirl: f32 = tile(p*0.625+vec2f(0.731*buckle,0.131*rock),vec2f(15.0));
    var rope: f32 = 5.137*x+cp(z)*41.0+33.71*swirl+13.11*buckle+1.071*rock;
    var fold: f32 = sqrt(0.001+abs(sin(rope+0.371*sin(1.711*x+3.0*rock))));
    var fissure: f32 = sat(1.0-fold*1.711);
    var body: f32 = 1.571+0.071*max(0.0,-x)+0.79*(buckle-0.491)+0.37*(rock-0.439)+0.061*(grit-0.5);
    var y: f32 = body+0.141*(fold-0.51);
    var flow: f32 = 1.65+0.083*max(-x,0.0)+0.141*(buckle-0.5)+0.071*(raft+streak-0.89);
    var bank: f32 = 1.0-smoothstep(0.93,1.91,inside);
    y = mix(y,flow+0.127*u*u,bank);
    y = mix(-1.07,y,mix(shore,drop,river));
    var molten: f32 = smoothstep(0.211,0.69,0.39*raft+0.41*streak+0.29*flame+0.131*(1.0-u));
    var veins: f32 = fissure*(0.37+0.57*bank)*smoothstep(0.25,0.611,grit);
    var broken: f32 = smoothstep(0.331,0.591,raft*0.61+streak*0.39+0.089*(1.0-drop));
    var ribbon: f32 = bell((broken-0.63)*6.71);
    var heat: f32 = 0.011+(0.221+0.711*molten)*broken+0.317*ribbon+0.19*(1.0-shore);
    var crack: f32 = bell((inside-1.11+0.21*grit)*17.1)*0.461;
    var warmth: f32 = max(max(veins,crack),river*heat);
    return vec4f(y,warmth,edge,river);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
