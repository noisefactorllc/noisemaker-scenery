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
    var g: f32 = floor(pixel.y/24.0);
    var j: f32 = floor(pixel.y)-g*24.0;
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
    var extent: vec3f = vec3f(4.01,0.139,1.77);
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
        extent = vec3f(0.123,0.946,0.143);
        key = 15.0;
    } else if (j == 10.0) {
        x -= 3.83;
        if (g == 2.0) { x -= 2.731; }
        if (g == 3.0) { x += 4.96; }
        y = 1.93;
        extent = vec3f(0.46,2.42,1.21);
        key = 2.0+seed;
    } else if (j == 11.0) {
        y = 7.26;
        x = car;
        extent = vec3f(3.71,1.02,1.22);
        key = 4.0+hashCell(vec2f(serial,56.0));
    } else if (j == 12.0) {
        y = 4.02;
        z = -1.47;
        extent = vec3f(1.32,0.042,0.058);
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

    if (j==22.0) {
        x += 0.17;
        y = 6.29;
        z = -1.61;
        extent = vec3f(4.01,0.031,0.031);
    }
    if (j==23.0) {
        x += 0.13;
        y = 5.87;
        z = -1.61;
        extent = vec3f(4.01,0.027,0.031);
    }
    var center: vec3f = vec3f(0.6645*x-0.7473*z,y,15.1+0.7473*x+0.6645*z);
    if (g >= 11.0) {
        // Platform handrail, crimson obstruction beacons and cable run.
        var d: f32 = 3.61+(g-11.0)*6.7;
        var rail: f32 = -2.24;
        if (g > 16.0) { d -= 40.2; rail = 8.51; }
        if (g >= 25.0) { d = -3.09; rail = -2.24+10.75*(g-25.0); }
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
                center.x += 0.14*(2.0*step(0.0,-rail)-1.0);
                extent = vec3f(0.032,0.027,3.353);
            }
        }
    }
    if (g==11.0 || g==25.0) {
        // Low harness and grated drain in front of the inspection pier.
        center = vec3f(-2.541,0.11+0.084*j,3.31);
        extent = vec3f(0.042,0.033,3.34);
        key = 0.21;
        if (j>=4.0) {
            center = vec3f(-2.541,0.237,0.14+0.371*(j-4.0));
            extent = vec3f(0.043,0.183,0.023);
            key = 0.31;
        }
        if (g==25.0) {
            center = vec3f(-2.121+0.0351*j,0.053,1.74);
            extent = vec3f(0.011,0.014,0.216);
            if (j<2.0) {
                center = vec3f(-1.681,0.054,1.741+0.211*(2.0*j-1.0));
                extent = vec3f(0.389,0.017,0.019);
            }
            key = 0.21;
        }
    }
    if (g == 23.0) {
        // Web, stiffening ribs, stone plinth and caged amber lamp.
        yaw = 0.0;
        direction = vec3f(0.0,1.0,0.0);
        var anchor: vec3f = vec3f(-3.603,0.0,4.963);
        center = anchor+vec3f(0.0,2.71,0.0);
        extent = vec3f(0.573,3.19,0.486);
        key = 18.0;
        if (j>0.0) { key = 2.5; }
        if (j==1.0) {
            center = anchor+vec3f(0.0,0.221,0.0);
            extent = vec3f(0.811,0.381,0.693);
            key = 12.0;
        } else if (j>=2.0 && j<=5.0) {
            center = anchor+vec3f(0.557*(4.0*fract(j*0.5)-1.0),2.71,-0.447+0.873*floor((j-2.0)*0.5));
            extent = vec3f(0.083,2.31,0.097);
        } else if (j==6.0) {
            center = anchor+vec3f(0.0,0.63,0.0);
            extent = vec3f(0.741,0.059,0.681);
        } else if (j==7.0 || j==8.0) {
            center = anchor+vec3f(0.727,1.131,-0.27+0.54*(j-7.0));
            direction = vec3f(-0.39,1.0,0.0);
            extent = vec3f(0.09,0.497,0.163);
        } else if (j==9.0) {
            center = anchor+vec3f(0.0,1.06,-0.444);
            extent = vec3f(0.63,0.121,0.049);
        } else if (j>=10.0) {
            var lamp: vec3f = vec3f(-3.361,2.51,4.266);
            center = lamp;
            extent = vec3f(0.091,0.153,0.083);
            key = 11.0;
            if (j>10.0 && j<=15.0) {
                center.y += 0.083*(j-13.0);
                extent = vec3f(0.117,0.009,0.11);
                if (j==11.0 || j==15.0) { extent = vec3f(0.137,0.036,0.124); }
                key = 13.0;
            } else if (j>=16.0 && j<=19.0) {
                center += vec3f((j-17.5)*0.073,0.0,-0.101);
                extent = vec3f(0.006,0.166,0.008);
                key = 13.0;
            } else if (j>=20.0) {
                center += vec3f(0.113,0.0,(j-21.5)*0.071);
                extent = vec3f(0.006,0.171,0.007);
                key = 13.0;
            }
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
            center = vec3f(-3.32,-0.67+0.121*(j-7.0),8.0);
            extent = vec3f(0.113,0.11,15.0);
        }
        if (j >= 16.0) {
            center = vec3f(-3.32,0.021,(j-16.0)*4.4);
            extent = vec3f(0.161,0.539,0.096);
            key = 2.16;
        }
    }
    if (g == 28.0) {
        // Cast shoes beneath rail piers and a braced cap above each shoe.
        var id: f32 = 1.0+floor(j*0.5);
        var foot: f32 = (id-2.0)*8.0-3.83;
        if (id == 2.0) { foot -= 2.731; }
        if (id == 3.0) { foot += 4.96; }
        yaw = -0.844;
        direction = vec3f(0.0,1.0,0.0);
        key = 12.0;
        center = vec3f(0.6645*foot,0.163,15.1+0.7473*foot);
        extent = vec3f(0.82,0.287,1.611);
        if (fract(j*0.5)>0.25) {
            center.y = 3.767;
            extent = vec3f(1.091,0.311,1.587);
        }
    }
    if (g == 29.0) {
        // Distribution gantry and insulators.
        var id: f32 = floor(j*0.5);
        var bayX: f32 = (id-2.0)*8.0-3.8;
        var oz: f32 = -1.479;
        yaw = -0.844;
        key = 0.1;
        direction = vec3f(0.0,1.0,0.0);
        center = vec3f(0.6645*bayX-0.7473*oz,10.149,15.1+0.7473*bayX+0.6645*oz);
        extent = vec3f(0.686,0.054,0.073);
        if (fract(j*0.5)>0.25) {
            center += vec3f(0.304,0.151,0.342);
            extent = vec3f(0.093,0.198,0.087);
            key = 13.0;
        }
    }
    if (g == 30.0) {
        // Illuminated side of the power station.
        yaw = 0.0;
        direction = vec3f(0.0,1.0,0.0);
        center = vec3f(23.91,4.96,22.0);
        extent = vec3f(1.37,5.91,12.1);
        key = 14.0;
        if (j>=1.0 && j<13.0) {
            var stack: f32 = 5.06+0.37*a+0.917*step(0.79,b);
            center = vec3f(21.84,stack,12.891+1.901*(j-1.0));
            extent = vec3f(0.201,stack,0.211);
            key = 16.0;
        }
        if (j>=13.0) {
            center = vec3f(21.97,1.51+0.701*(j-13.0),22.0);
            extent = vec3f(0.107,0.096,12.1);
            key = 12.0;
        }
    }
    if (g == 31.0) {
        // Railing stanchions over the plate flanges.
        var railX: f32 = (j-5.0)*3.89;
        yaw = -0.844;
        center = vec3f(0.6645*railX+1.17,5.991,13.99+0.7473*railX);
        key = 0.14;
        direction = vec3f(0.0,1.0,0.0);
        extent = vec3f(0.037,0.351,0.053);
    }
    if (g==32.0) {
        var rung: f32 = floor(j*0.5);
        var lx: f32 = (rung-2.0)*8.0;
        var oz: f32 = 0.96;
        var hgt: f32 = 9.94;
        if (fract(j*0.5)>0.1) { hgt = 10.83; oz = -1.981; }
        center = vec3f(0.6645*lx-0.7473*oz,hgt,15.1+0.7473*lx+0.6645*oz);
        direction = vec3f(0.0,1.0,0.0);
        yaw = -0.844;
        extent = vec3f(4.021,0.016,0.016);
        key = 0.19;
    }
    if (g==33.0) {
        // Angle plates, struts, voltage box and heavy cable returns.
        key = 15.0;
        center = vec3f(-4.98,2.417,4.76);
        extent = vec3f(0.094,2.16,0.117);
        direction = vec3f(0.367,1.0,0.0);
        yaw = 0.0;
        if (j==1.0) { direction.x = -0.367; }
        if (j>=2.0 && j<6.0) {
            direction = vec3f(0.0,1.0,0.0);
            center = vec3f(-5.171,0.671+1.111*(j-2.0),4.591);
            extent = vec3f(0.667,0.081,0.103);
            key = 0.23;
        }
        if (j>=6.0 && j<12.0) {
            direction = vec3f(0.0,1.0,0.0);
            center = vec3f(-2.573,1.011,5.23);
            key = 12.0;
            extent = vec3f(0.189,0.269,0.194);
            if (j>6.0) {
                center += vec3f(0.0,0.071*(j-9.0),-0.206);
                extent = vec3f(0.14,0.013,0.023);
                key = 0.26;
            }
        }
        if (j>=12.0) {
            var slot: f32 = floor((j-12.0)*0.25);
            var a0: f32 = 1.571*fract(j*0.25);
            var rad: f32 = 0.491+slot*0.071;
            center = vec3f(-2.11-rad*cos(a0),0.71-rad*sin(a0),5.13+slot*0.084);
            direction = vec3f(sin(a0),-cos(a0),0.0);
            extent = vec3f(0.034,0.139,0.034);
            key = 0.18;
        }
    }
    if (g==34.0 || g==35.0) {
        // A second-level pipe overpass at the industrial skyline.
        yaw = -0.147;
        direction = vec3f(0.0,1.0,0.0);
        center = vec3f((j-8.271)*2.019,5.1,51.04+0.299*j);
        extent = vec3f(0.071,0.933,0.194);
        key = 0.12;
        if (g==34.0) {
            direction = normalize(vec3f(0.97,1.0-4.0*fract(0.5*j),0.143));
            extent = vec3f(0.056,1.411,0.093);
            center.x += 0.977;
            key = 15.0;
        }
        if (g==35.0 && j<5.0) {
            center = vec3f(6.11,4.173+0.47*j,54.291);
            extent = vec3f(24.19,0.063,0.431);
            if (j==1.0 || j==2.0 || j==3.0) { extent.y = 0.031; }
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
