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
    energy: f32,
    transit: f32,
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

// Store the local frame and the surface key once per solid.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var g: f32 = floor(pixel.y/22.0);
    var j: f32 = floor(pixel.y)-g*22.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;
    // Bays of the viaduct in track coordinates, including their far flange.
    // Each advancing vehicle keeps its own light pattern across bay boundaries.
    var advance: f32 = 11.0*fract(uniforms.time)+0.61*(uniforms.transit-0.5);
    var serial: f32 = floor(11.0*fract((g-floor(advance))/11.0)+0.1);
    var bay: f32 = (g-2.0)*8.0;
    var car: f32 = bay+8.0*(fract(advance)-0.5);
    var x: f32 = bay;
    var y: f32 = 4.21;
    var z: f32 = 0.0;
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var extent: vec3f = vec3f(4.01,0.14,1.73);
    var yaw: f32 = -0.844;
    key = 0.1;
    if (j == 1.0) {
        y = 5.54;
        extent = vec3f(4.01,0.17,1.52);
    } else if (j >= 2.0 && j < 10.0) {
        var localX: f32 = j-1.5;
        x += localX-4.0;
        y = 4.88;
        z = -1.58;
        direction = vec3f(0.571,0.89,0.642);
        if (fract(localX*0.5) > 0.49) { direction.y = -0.89; }
        extent = vec3f(0.074,0.92,0.099);
    } else if (j == 10.0) {
        x -= 3.83;
        if (g == 2.0) { x -= 1.84; }
        if (g == 3.0) { x += 4.96; }
        y = 1.93;
        extent = vec3f(0.55,2.42,1.34);
        key = 2.0+seed;
    } else if (j == 11.0) {
        y = 7.26;
        x = car;
        extent = vec3f(3.71,1.02,1.22);
        key = 4.0+hashCell(vec2f(serial,56.0));
    } else if (j == 12.0) {
        y = 4.02;
        z = -1.47;
        extent = vec3f(1.54,0.078,0.077);
        key = 6.0;
    } else if (j == 13.0) {
        y = 8.35;
        z = -1.48;
        x -= 3.8;
        extent = vec3f(0.049,2.84,0.061);
    } else if (j == 14.0) {
        y = 10.51;
        z = -1.44;
        extent = vec3f(4.02,0.023,0.021);
    } else if (j == 15.0) {
        y = 6.07;
        z = -1.47;
        extent = vec3f(4.02,0.029,0.048);
    } else if (j == 16.0) {
        // The bellows sit behind both car ends.
        x = car+4.0;
        y = 7.19;
        key = 8.0;
        extent = vec3f(0.34,0.79,0.77);
    } else if (j == 17.0 || j == 18.0) {
        x = car+(j-17.5)*4.93;
        y = 6.01;
        key = 9.0;
        extent = vec3f(0.79,0.29,1.02);
    } else if (j == 19.0) {
        x = car;
        y = 8.36;
        key = 8.5;
        extent = vec3f(3.55,0.11,1.02);
    } else if (j == 20.0) {
        x -= 3.8;
        y = 10.15;
        z = -0.81;
        extent = vec3f(0.052,0.061,1.18);
    } else if (j == 21.0) {
        x -= 3.8;
        y = 9.74;
        z = -0.94;
        direction = vec3f(-0.747,0.81,0.665);
        extent = vec3f(0.034,0.79,0.041);
    }

    var center: vec3f = vec3f(0.6645*x-0.7473*z,y,15.1+0.7473*x+0.6645*z);
    if (g >= 11.0) {
        // Platform handrail, crimson obstruction beacons and cable run.
        var d: f32 = 3.61+(g-11.0)*6.7;
        var rail: f32 = -1.73;
        if (g > 16.0) { d -= 40.2; rail = 4.6; }
        if (g >= 25.0) { d = -3.09; rail = -1.73+6.33*(g-25.0); }
        yaw = 0.0;
        key = 0.1;
        direction = vec3f(0.0,1.0,0.0);
        center = vec3f(rail,0.54,d+(j-3.0)*0.94);
        extent = vec3f(0.034,0.64,0.034);
        if (j >= 7.0) {
            center = vec3f(rail,0.19*(j-6.0),d);
            extent = vec3f(0.039,0.023,3.36);
        }
        if (j > 12.0) {
            center = vec3f(rail,1.09,d);
            extent = vec3f(0.057,1.09,0.052);
            if (j == 14.0) {
                center.y = 1.76;
                extent = vec3f(0.154,0.316,0.096);
                key = 7.0;
            }
            if (j == 15.0) {
                center.y = 0.065;
                extent = vec3f(0.16,0.13,3.36);
            }
        }
        if (j >= 16.0) {
            // Shield, side cheeks, and bundled cable along the edge.
            center = vec3f(rail,1.934,d-0.14);
            extent = vec3f(0.11,0.013,0.16);
            if (j == 16.0) { center.y = 2.035; }
            if (j == 17.0 || j == 18.0) {
                center.x += (j-17.5)*0.218;
                center.y = 1.908;
                extent = vec3f(0.011,0.113,0.139);
            }
            if (j >= 19.0) {
                center = vec3f(rail,0.19+0.063*(j-19.0),d);
                center.x += 0.14*sign(-rail);
                extent = vec3f(0.032,0.027,3.353);
            }
        }
    }
    if (g == 23.0) {
        // Near abutment, web plates, conduits and inspection light.
        var lane: f32 = j-5.5;
        center = vec3f(-2.78+0.087*lane,3.17,5.83);
        extent = vec3f(0.036,3.75,0.071);
        key = 2.5;
        if (j == 12.0) {
            center = vec3f(-2.78,3.21,6.37);
            extent = vec3f(0.61,3.79,0.46);
        } else if (j == 13.0) {
            center = vec3f(-2.78,0.081,6.31);
            extent = vec3f(0.757,0.63,0.827);
        } else if (j == 14.0 || j == 15.0) {
            center = vec3f(-2.78+1.11*(j-14.5),3.21,5.76);
            extent = vec3f(0.071,3.79,0.19);
        } else if (j == 16.0) {
            center = vec3f(-2.215,1.86,5.49);
            extent = vec3f(0.076,0.149,0.072);
            key = 11.0;
        } else if (j > 16.0) {
            center = vec3f(-2.215,1.86+0.066*(j-19.0),5.49);
            extent = vec3f(0.092,0.009,0.085);
            if (j == 17.0 || j == 21.0) { extent = vec3f(0.13,0.041,0.127); }
        }
    }

    if (g == 24.0) {
        var ox: f32 = 61.7;
        var oz: f32 = -1.98;
        var oy: f32 = 7.51;
        yaw = -0.844;
        direction = vec3f(0.0,1.0,0.0);
        key = 2.14;
        extent = vec3f(12.49,2.16,0.15);
        if (j == 1.0) {
            oy = 9.72;
            oz = 0.0;
            extent = vec3f(12.57,0.17,2.33);
        } else if (j > 1.0) {
            ox += 1.31*(j-11.5);
            oz = -2.19;
            extent = vec3f(0.069,2.24,0.073);
            key = 0.2;
            if (j == 2.0) {
                key = 6.0;
                oy = 9.36;
                extent = vec3f(0.068,0.061,2.2);
                oz = 0.0;
            }
        }
        center = vec3f(0.6645*ox-0.7473*oz,oy,15.1+0.7473*ox+0.6645*oz);
    }
    if (g == 27.0) {
        // Pipe rack outside the pedestrian railing.
        yaw = 0.0;
        key = 12.0;
        direction = vec3f(0.0,1.0,0.0);
        center = vec3f(-3.79-0.43*j,-0.16+0.31*sin(j*2.77),8.0);
        extent = vec3f(0.19,0.18,15.0);
        if (j >= 7.0 && j < 16.0) {
            center = vec3f(-3.56,-0.37+0.22*(j-7.0),8.0);
            extent = vec3f(0.113,0.11,15.0);
        }
        if (j >= 16.0) {
            center = vec3f(-3.56,0.57,(j-16.0)*4.4);
            extent = vec3f(0.165,1.57,0.096);
            key = 2.16;
        }
    }
    var axis: vec3f = normalize(direction);
    var right: vec3f = normalize(cross(axis,vec3f(sin(yaw),0.0,cos(yaw))));
    var front: vec3f = cross(right,axis);
    if (pixel.x < 1.0) { return vec4f(center,key); }
    if (pixel.x < 2.0) { return vec4f(right,extent.x); }
    if (pixel.x < 3.0) { return vec4f(axis,extent.y); }
    return vec4f(front,extent.z);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
