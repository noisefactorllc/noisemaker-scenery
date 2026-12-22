// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    bloom: f32,
    sunset: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var fieldSampler: sampler;
@group(0) @binding(2) var mistTex: texture_2d<f32>;
@group(0) @binding(3) var vaporTex: texture_2d<f32>;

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

fn flank(v: f32) -> f32 { return step(0.0,v)*2.0-1.0; }
fn pathX(z: f32) -> f32 {
    var k: f32 = 0.628318531*z;
    return 0.274*sin(k)+0.084*sin(2.0*k-0.79);
}
fn soilAt(x: f32) -> f32 { return 0.061*x+0.041*abs(x); }
fn camera() -> vec3f {
    var t: f32 = wave();
    var z: f32 = 10.0*fract(uniforms.time)+0.327*(uniforms.approach-0.5);
    return vec3f(0.831*pathX(z)+0.203*(uniforms.travel-0.5)+0.051*sin(t*2.0),0.978+0.267*(uniforms.altitude-0.59)+0.037*sin(t*3.0),z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = wave();
    var film: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.23);
    film = turn(film,0.013*cos(2.0*t+0.5));
    var yz: vec2f = turn(vec2f(film.y,0.954),0.081+0.019*sin(t+0.86));
    var xz: vec2f = turn(vec2f(film.x,yz.y),0.103*(uniforms.travel-0.5)-0.021*cos(t)+0.023*sin(2.0*t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.497,0.119+0.061*uniforms.sunset,1.0)); }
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

fn volumeAt(p: vec3f) -> vec2f {
    var q: vec3f = min(fract(p)*64.0,vec3f(63.99991));
    var z: f32 = floor(q.z);
    var tile: vec2f = vec2f(z-8.0*floor(z/8.0),floor(z/8.0));
    var coord: vec2f = q.xy+tile*65.0;
    let f = textureSampleLevel(vaporTex,fieldSampler,(coord+vec2f(0.5))/520.0,0.0);
    return mix(f.xz,f.yw,fract(q.z));
}
// A shallow bank of billowing cloud above the glowing air layer.
// Integrate the lit faces and cooler shadow separately from the solar disk.
fn skyColor(rd: vec3f) -> vec3f {
    var light: vec3f = sun();
    var solar: f32 = length(rd-light);
    var h: f32 = rd.y/max(length(rd.xz),0.31);
    var x: f32 = atan2(rd.x,rd.z);
    var t: f32 = wave();
    var warmth: f32 = 0.69+0.63*uniforms.sunset;
    var halo: f32 = 1.0/(1.0+38.0*solar*solar);
    var gold: vec3f = vec3f(2.63,1.097,0.451)*warmth;
    var sky: vec3f = mix(vec3f(1.411,0.583,0.277),vec3f(0.071,0.187,0.393),smoothstep(0.129,0.343,h));
    sky += gold*(0.471*halo+0.089*exp(-2.3*solar));
    if (h>0.109) {
        var flow: vec2f = vec2f(0.049*sin(t),0.022*cos(t))*uniforms.wind;
        var coord: vec2f = vec2f(x,h)*vec2f(0.61,1.181)+flow;
        var high: vec4f = clouds(coord);
        var upper: f32 = high.z+0.37*high.w;
        sky += vec3f(0.217,0.153,0.131)*smoothstep(0.689,0.921,upper);
        var streak: f32 = h-0.247-0.067*x+0.011*sin(x*8.1-0.131)+0.041*(high.w-0.5);
        var altitudeBias: f32 = 0.049*bell((x+0.213)*8.31)+0.039*bell((x+0.591)*13.31);
        altitudeBias += 0.043*bell((x+0.087)*33.31)+0.028*bell((x+0.261)*39.131);
        altitudeBias += 0.061*(high.w-0.5)+0.043*(high.z-0.5);
        var tail: f32 = max(0.011,0.051+altitudeBias+0.017*(high.z-0.51));
        var bank: f32 = bell((streak-0.211*altitudeBias)/tail)*smoothstep(0.263,0.637,high.x+0.337*high.z);
        bank *= 0.281+0.819*bell((x+0.171)*5.671)+0.993*bell((x+0.553)*10.711)+0.61*bell((x-0.107)*11.431);
        bank = max(bank,0.651*bell((streak+0.063)*51.0)*smoothstep(0.191,0.561,high.z));
        bank = max(bank,0.509*bell((h-0.367-0.079*x+0.037*high.w)*52.0)*bell((x-0.481)*6.137));
        bank = sat(bank*smoothstep(0.157,0.207,h));
        if (bank>0.034) {
            var trans: f32 = 1.0;
            var color: vec3f = vec3f(0.0);
            for (var j: i32 = 0; j<13; j++) {
                var u: f32 = f32(j)*0.083333;
                var p: vec3f = vec3f(coord+vec2f(0.029*high.w,0.041*high.z)+0.067*u*vec2f(x,h),0.193*u+0.019*cos(t));
                var n: vec2f = volumeAt(p);
                var fine: vec2f = volumeAt(p*4.91+vec3f(0.217*n.x,0.163*high.z,0.037*sin(t)));
                var dens: f32 = n.x+0.637*(fine.x-0.5)+0.233*(high.w-0.5);
                var tau: f32 = 0.659*sat(smoothstep(0.673,0.937,dens+0.491*bank)*bank);
                if (tau>0.001) {
                    var direct: f32 = sat(0.491-0.343*n.y-0.171*fine.y-2.89*(dens-0.52)+0.337*(1.0-bank));
                    var shade: vec3f = mix(vec3f(0.189,0.129,0.229),vec3f(0.673,0.191,0.083),sat(halo*1.77));
                    var lit: vec3f = mix(shade,gold*(0.381+0.619*halo),sq(direct));
                    lit += halo*gold*0.17;
                    color += lit*tau*trans;
                    trans *= 1.0-tau;
                }
                if (trans<0.011) { break; }
            }
            sky = color+trans*sky+gold*(0.333+1.037*halo)*4.11*trans*sq(1.0-trans);
        }
    }
    return sky+vec3f(9.71,8.03,5.173)*(1.0-smoothstep(0.015,0.019,solar));
}
fn slab(span: vec2f, norm: f32, d: f32) -> vec2f {
    if (abs(d)<0.000001) {
        if (norm<0.0) { return vec2f(301.0,0.0); }
        return span;
    }
    if (d<0.0) { return vec2f(max(span.x,norm/d),span.y); }
    return vec2f(span.x,min(span.y,norm/d));
}

fn boxSpan(ro: vec3f, rd: vec3f, ext: vec3f) -> vec2f {
    var inv: vec3f = vec3f(1.0)/max(abs(rd),vec3f(0.000001));
    var center: vec3f = -ro*mix(vec3f(-1.0),vec3f(1.0),step(vec3f(0.0),rd))*inv;
    var size: vec3f = ext*inv;
    var nearT: vec3f = center-size;
    var farT: vec3f = center+size;
    return vec2f(max(max(nearT.x,nearT.y),nearT.z),min(min(farT.x,farT.y),farT.z));
}

fn attic(ro: vec3f, rd: vec3f, ext: vec3f, k: f32) -> vec2f {
    var span: vec2f = boxSpan(ro,rd,ext);
    span = slab(span,ext.y-ro.y-k*ro.z,rd.y+k*rd.z);
    return slab(span,ext.y-ro.y+k*ro.z,rd.y-k*rd.z);
}
fn stone(p: vec3f, ext: vec3f, slope: f32, wing: f32) -> vec3f {
    var west: bool = (abs(abs(p.x)-ext.x)<abs(abs(p.z)-ext.z));
    var u: f32 = p.x;
    var width: f32 = ext.x;
    var exposure: f32 = 0.079;
    var top: f32 = ext.y-slope*abs(p.z)-p.y;
    if (west) { u = p.z; width = ext.z; exposure = 0.966; }
    var h: f32 = p.y+ext.y;
    var pt: vec2f = vec2f(u,h);
    var grit: f32 = noise2(pt*139.0+vec2f(wing));
    var row: f32 = h*19.713+0.157*grit;
    var seed: f32 = hashCell(vec2f(floor(row),wing));
    var q: vec2f = vec2f(u*(7.091+5.71*seed)+0.177*grit+seed*4.83,row);
    var joint: vec2f = abs(fract(q)-vec2f(0.5));
    var mortar: f32 = smoothstep(0.377,0.5,max(joint.x,joint.y));
    var masonry: f32 = 0.68+0.43*hashCell(floor(q))+0.33*grit-0.27*mortar;
    var brick: vec3f = vec3f(0.646,0.477,0.321)*masonry;
    brick *= 0.59+0.59*noise2(pt*4.37);
    brick *= (1.0-0.379*bell((width-abs(u))*23.0))*(0.61+0.39*smoothstep(0.11,0.47,h));
    var bay: f32 = 0.677;
    if (wing>0.5) { bay = 0.821; }
    var paneX: f32 = (fract(u/bay+0.5)-0.5)*bay;
    var paneY: f32 = h-0.709;
    if (wing<0.5 && h>1.091) { paneY = h-1.581; }
    if (west && wing<0.5) { paneY = h-1.641; }
    if (wing<3.5 && abs(u)<width-0.193 && top>0.071) {
        if (abs(paneX)<0.173 && abs(paneY)<0.18) {
            brick *= 1.28;
            if (abs(paneX)<0.139 && abs(paneY)<0.147) {
                brick = vec3f(0.123,0.136,0.123)*(0.793+0.227*cos(189.0*h));
                if (abs(paneX)<0.081) {
                    brick = vec3f(0.427,0.319,0.213)*(0.147+0.437*smoothstep(0.021,0.069,paneX));
                    var returnX: f32 = paneX-0.021;
                    if (abs(returnX)<0.067 && abs(paneY)<0.133) {
                        brick = vec3f(0.02,0.023,0.029);
                        if (abs(returnX)>0.009 && abs(paneY)>0.011) {
                            brick += vec3f(0.179,0.163,0.171)*smoothstep(0.27,0.916,grit+0.7*paneY);
                        }
                    }
                }
            }
        }
    }
    if (wing>3.5) { return brick*vec3f(0.86,0.719,0.651)*(exposure+0.37); }
    var shade: f32 = smoothstep(0.043,0.181+0.061*grit,top);
    var sun: vec3f = vec3f(1.293,0.841,0.397)*(0.58+0.65*uniforms.sunset);
    var col: vec3f = brick*(vec3f(0.207,0.249,0.334)+sun*exposure*shade);
    return col*(0.63+0.37*shade);
}

fn roof(p: vec3f, e: vec3f, k: f32) -> vec3f {
    var uv: vec2f = vec2f(p.x*26.191,abs(p.z)*11.317);
    var grid: vec2f = fract(uv);
    var grain: f32 = hashCell(floor(uv));
    var roundTile: f32 = pow(sat(1.0-abs(2.0*grid.x-1.0)),0.661);
    var seam: f32 = smoothstep(0.0,0.143,grid.y);
    var ridge: f32 = bell(p.z*21.0)+bell((abs(p.x)-e.x)*34.0);
    var tone: f32 = 0.207+0.493*roundTile+0.109*ridge+0.253*seam;
    if (p.y<e.y-k*abs(p.z)-0.003) { tone *= 0.291; }
    var clay: vec3f = mix(vec3f(0.131,0.081,0.071),vec3f(0.367,0.211,0.149),grain);
    return clay*tone*vec3f(1.13,1.02,1.041)+vec3f(0.077,0.066,0.067)*ridge;
}

// The tile cap and the masonry underneath share pitch and ridge,
// but the cap projects beyond the walls and has its own underside.
fn lodge(origin: vec3f, rd: vec3f, hit: vec4f, center: vec3f, extent: vec3f, pitch: f32, wing: f32) -> vec4f {
    var ro: vec3f = origin-center;
    var w: vec2f = attic(ro,rd,extent,pitch);
    var best: vec4f = hit;
    if (w.x<w.y && w.x<best.a) {
        best = vec4f(stone(ro+rd*w.x,extent,pitch,wing),w.x);
    }
    var e: vec3f = extent+vec3f(0.083,0.063,0.081);
    if (wing>3.5) { e = extent+vec3f(0.019,0.033,0.019); }
    var r: vec2f = attic(ro,rd,e,pitch);
    if (r.x<r.y && r.x<best.a) {
        var p: vec3f = ro+rd*r.x;
        if (p.y>e.y-pitch*abs(p.z)-0.077) {
            best = vec4f(roof(p,e,pitch),r.x);
        }
    }
    return best;
}

fn joinery(ro: vec3f, rd: vec3f, old: vec4f, center: vec3f, ext: vec3f, color: vec3f) -> vec4f {
    var span: vec2f = boxSpan(ro-center,rd,ext);
    if (span.x>span.y || span.x>old.a) { return old; }
    var p: vec3f = ro+span.x*rd-center;
    var side: f32 = smoothstep(ext.x-0.009,ext.x,abs(p.x));
    var dirt: f32 = noise2(p.xy*139.11+vec2f(center.x));
    return vec4f(color*(0.611+0.409*dirt+0.561*side+0.149*cos(p.y*193.31)),span.x);
}

fn villa(eye: vec3f, ray: vec3f, back: vec4f) -> vec4f {
    var p: vec3f = eye-vec3f(16.107,5.477,29.61);
    var loc: vec2f = turn(p.xz,-0.193);
    var aim: vec2f = turn(ray.xz,-0.193);
    var origin: vec3f = vec3f(loc.x,p.y,loc.y);
    var rd: vec3f = vec3f(aim.x,ray.y,aim.y);
    var result: vec4f = lodge(origin,rd,back,vec3f(0.0,0.821,0.0),vec3f(1.687,1.121,0.983),0.411,0.0);
    result = lodge(origin,rd,result,vec3f(1.583,0.384,-0.831),vec3f(0.983,0.821,0.971),0.337,1.0);
    result = lodge(origin,rd,result,vec3f(-0.813,1.893,0.139),vec3f(0.073,0.31,0.067),0.0,4.0);
    result = lodge(origin,rd,result,vec3f(0.211,0.081,-1.261),vec3f(1.033,0.479,0.173),0.319,4.0);
    for (var j: i32 = -2; j<=2; j++) {
        var c: vec3f = vec3f(f32(j)*0.433,0.211,-1.671);
        result = joinery(origin,rd,result,c,vec3f(0.043,0.449,0.051),vec3f(0.423,0.319,0.23));
    }
    result = joinery(origin,rd,result,vec3f(0.0,0.711,-1.321),vec3f(1.057,0.067,0.567),vec3f(0.219,0.063,0.051));
    return result;
}
fn groundLine(x: f32) -> f32 {
    return 0.051+0.141*sin(2.31*x-0.17)+0.013*sin(5.1*x+0.3);
}

fn valley(eye: vec3f, ray: vec3f) -> vec3f {
    var s: vec2f = ray.xy/ray.z;
    var uv: vec2f = s+eye.xy/29.61;
    var below: f32 = groundLine(uv.x)-uv.y;
    var solar: f32 = length(ray-sun());
    var gold: vec3f = vec3f(2.83,1.211,0.31);
    var sky: vec3f = vec3f(0.0);
    if (below<=0.0) {
        var covered: bool = false;
        if (s.y<0.177) {
            for (var j: i32 = 0; j<4; j++) {
                var k: f32 = 3.0-f32(j);
                var x: f32 = 3.1*(s.x+eye.x/(337.0-68.0*k))+11.71*k;
                var top: f32 = 0.031+0.139*fbm(vec2f(x,1.71))-0.043*k;
                var drop: f32 = top-s.y;
                if (drop>0.0) {
                    var q: vec2f = vec2f(7.14*x,drop*89.0+3.2*x);
                    var crop: f32 = fbm(q+vec2f(noise2(q*0.41)));
                    var lite: f32 = 0.227+0.77*crop;
                    var terraces: f32 = 0.53+0.39*sin(24.1*crop+q.x+1.73*drop);
                    var ridge: vec3f = mix(vec3f(0.119,0.117,0.169),vec3f(0.204,0.193,0.051)*lite,0.289*k);
                    ridge *= (0.83+0.337*lite)*(0.991-0.201*k*terraces);
                    sky = ridge+vec3f(0.517,0.297,0.181)*(0.48+drop*4.73)*exp(-0.59*k);
                    sky += gold*exp(-5.83*solar)*0.237;
                    covered = true;
                    break;
                }
            }
        }
        if (!covered) { sky = skyColor(ray); }
    } else {
        var q: vec2f = vec2f(uv.x*7.8,below*34.0);
        var furrow: f32 = fbm(q+vec2f(0.45*sin(3.14*uv.x)));
        var swath: f32 = fbm(uv*vec2f(11.0,36.0)+0.211*q);
        var fine: f32 = noise2(uv*vec2f(431.0,537.0));
        var stems: f32 = noise2(uv*vec2f(271.0,133.1));
        var red: f32 = smoothstep(0.491,0.779,swath+0.473*fine-0.137*furrow);
        var islands: f32 = noise2(vec2f(4.73*q.x+1.69*furrow,1.17*q.y+0.871*swath));
        red *= smoothstep(0.019,0.091,below+0.053*(islands-0.51));
        red *= smoothstep(0.21,0.69,islands+0.33*fine);
        var lit: f32 = (0.037+1.33*sq(stems)+0.531*fine)*(0.511+0.733*swath);
        sky = mix(vec3f(0.619,0.291,0.047),vec3f(0.067,0.097,0.007),smoothstep(0.3,0.759,furrow));
        sky = mix(sky,vec3f(1.97,0.021,0.003)*(0.163+1.176*stems),red);
        sky *= lit;
        sky += vec3f(0.119,0.079,0.019)*sq(fine);
        sky *= 1.0-0.679*bell((uv.y-0.101-0.131*uv.x-0.016*furrow)*51.0);
        var white: f32 = smoothstep(0.84,0.931,fine)*smoothstep(0.49,0.717,furrow);
        sky += vec3f(1.793,1.163,0.6)*white;
        var lane: f32 = below-0.047-0.008*sin(uv.x*7.1)+0.005*furrow;
        sky *= 1.0-0.779*bell(lane*81.0)-0.176*bell(below*43.0);
        sky += gold*exp(-6.61*solar)*0.17;
    }
    if (uv.x>0.377 && uv.x<0.727 && uv.y>0.091 && uv.y<0.34) {
        var estate: vec4f = villa(eye,ray,vec4f(sky,150.0));
        if (estate.a<149.0 && below<0.011+0.021*noise2(uv*231.1)) {
            sky = estate.rgb*vec3f(1.311,1.013,0.81)+vec3f(0.011,0.009,0.007);
        }
    }
    for (var i: i32 = 0; i < 12; i++) {
        var k: f32 = f32(i);
        var a: f32 = hashCell(vec2f(k, 61.0));
        var x: f32 = 0.101 + 0.024 * k + 0.00191 * k * k + 0.021 * a;
        if (i > 8) { x += 0.203; }
        var h: f32 = 0.043 + 0.139 * x + 0.021 * a;
        var tree: vec2f = (uv - vec2f(x, groundLine(x) - 0.007)) / h;
        if (abs(tree.x) > 0.17 || tree.y < -0.051 || tree.y > 1.16) { continue; }
        var leaf: f32 = fbm(tree * vec2f(39.0, 31.0));
        var r: f32 = length(vec2f(10.33 * tree.x + 0.18 * (tree.y - 0.61), 2.21 * (tree.y - 0.58)));
        if (abs(tree.x) < 0.017 && tree.y < 0.32) { sky = vec3f(0.037, 0.019, 0.004); }
        if (r + 0.31 * tree.y < 0.91 + 0.61 * leaf) {
            sky = vec3f(0.026, 0.036, 0.005) * (0.34 + leaf) + vec3f(0.38, 0.24, 0.015) * sq(leaf) * sat(-9.0 * tree.x);
        }
    }
    if (below > -0.071 && below < 0.14) {
        var grove: f32 = uv.x * 13.71;
        var a: f32 = hashCell(vec2f(floor(grove), 6.1));
        var b: f32 = hashCell(vec2f(floor(grove),71.1));
        var h: f32 = 0.013 + 0.016 * b;
        var x: f32 = (floor(grove) + 0.5) / 13.71;
        var q: vec2f = vec2f(uv.x - x, uv.y - groundLine(x) + 0.087 * (1.0 - a)) / h;
        var foliage: f32 = fbm(q * 7.1);
        var d: f32 = length(q * vec2f(0.93, 1.26));
        if (a > 0.17 && abs(q.x) < 0.071 && q.y < -0.29 && q.y > -1.17) { sky *= 0.47; }
        if (d < 0.43 + 1.033 * foliage && a > 0.17) {
            sky = vec3f(0.143, 0.177, 0.079) * (0.24 + foliage) * sat(0.46 + q.y - q.x);
            sky += vec3f(0.639, 0.419, 0.179) * sq(foliage) * sat(-q.x + 0.63);
        }
    }
    return sky;
}

fn draw(uv: vec2f) -> vec4f {
    var eye: vec3f = camera();
    var ray: vec3f = viewRay(uv);
    var offset: f32 = (eye.y-soilAt(eye.x))/max(0.001,0.061*ray.x-ray.y);
    var slope: f32 = 0.061+0.041*flank(eye.x+ray.x*offset);
    var d: f32 = min(91.0,(eye.y-slope*eye.x)/max(0.001,slope*ray.x-ray.y));
    var color: vec3f = vec3f(0.0);
    if (d>5.731) {
        var local: vec3f = vec3f(eye.x,eye.y+0.03*cos(wave()),0.0);
        color = valley(local,ray);
    }
    if (d<13.37) {
        var p: vec3f = eye+ray*d;
        var cut: f32 = p.x-pathX(p.z);
        var coord: vec2f = vec2f(p.x,p.z)*0.1;
        var bed: vec4f = clouds(2.0*coord);
        var moss: vec4f = clouds(5.0*coord);
        var grit: vec4f = clouds(17.0*coord);
        var width: f32 = abs(cut)+0.093*(bed.z-0.5)+0.123*(moss.x-0.5);
        var rut: f32 = smoothstep(0.09,0.253,width);
        var rub: f32 = sat(0.49+1.51*(grit.w-0.53)+1.13*(moss.w-0.51)+0.93*(bed.z-0.5));
        var swale: f32 = smoothstep(0.433,0.713,bed.y+0.391*(moss.z-0.33));
        var earth: vec3f = vec3f(0.133,0.057,0.019)*(0.327+0.97*rub+0.991*sq(grit.x));
        earth += vec3f(0.371,0.171,0.073)*bell((grit.z-0.73)*19.1);
        var grass: vec3f = mix(vec3f(0.023,0.041,0.004),vec3f(0.211,0.173,0.029),swale);
        grass *= (0.13+0.641*rub+0.831*sq(grit.w))*(0.431+0.813*bed.w);
        var path: vec3f = mix(earth,grass,sat(rut+0.253*rub));
        var dapple: f32 = smoothstep(0.367,0.647,bed.x+0.24*(moss.z-0.43));
        path *= 0.231+dapple*(0.34+1.341*rub);
        color = mix(path,color,smoothstep(5.731,13.37,d));
    }
    return vec4f(color,d);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
