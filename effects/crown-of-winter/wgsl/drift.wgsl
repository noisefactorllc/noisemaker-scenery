// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curtain: f32,
    braid: f32,
    power: f32,
    beacon: f32,
    ripples: f32,
    wind: f32,
    snow: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var weatherTex: texture_2d<f32>;
@group(0) @binding(2) var lakeTex: texture_2d<f32>;

fn phaseAngle() -> f32 {
    return 6.28318530718*fract(uniforms.time);
}

fn zoom() -> f32 {
    return mix(1.083,1.346,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.211+0.052*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
}
fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}


fn field(p: vec2f) -> vec4f {
    var g: vec2f = fract(p)*512.0;
    var i: vec2i = vec2i(floor(g));
    var j: vec2i = (i+vec2i(1)) & vec2i(511);
    var f: vec2f = fract(g);
    return mix(mix(textureLoad(weatherTex,i,0),textureLoad(weatherTex,vec2i(j.x,i.y),0),f.x),
               mix(textureLoad(weatherTex,vec2i(i.x,j.y),0),textureLoad(weatherTex,j,0),f.x),f.y);
}

// Intersect a rounded granite core with oblique fracture planes. The
// snow line follows their inclination and recedes at the wet undercut.
fn graniteBlock(p: vec2f, seed: f32, aa: f32) -> vec4f {
    var v: vec2f = vec2f(p.x+(0.44*seed-0.2)*p.y,p.y+(0.59*seed-0.25)*p.x);
    if (max(abs(v.x),abs(v.y))>1.16) { return vec4f(0.0); }
    var sc: vec2f = v+vec2f(seed*9.7,seed);
    var vent: vec3f = field(sc*vec2f(0.29,0.26)).rgb;
    var seam: vec3f = field(sc*vec2f(0.64,0.49)).rgb;
    var a: vec2f = v+0.21*(vent.rg-vec2f(0.5))+0.106*(seam.rg-vec2f(0.5));
    var core: f32 = 1.0-dot(a*a,a*a);
    var edge: f32 = max(-core*0.28,dot(abs(a),vec2f(0.81,0.66))-1.08);
    if (edge>=aa) { return vec4f(0.0); }
    var depth: f32 = sqrt(max(0.0,core));
    var n: vec3f = vec3f(2.0*a*a*a,depth);
    var front: vec3f = vec3f(0.97-1.91*seed,0.47-0.86*seed,1.0);
    var z: f32 = 0.72-dot(front.xy,a);
    if (z<depth) { depth = z; n = front; }
    var top: vec3f = vec3f(0.98*seed-0.48,1.0,0.52);
    z = (0.9-dot(top.xy,a))/top.z;
    if (z<depth) { depth = z; n = top; }
    var cut: vec3f = vec3f(sign(a.x),0.44*(seed-0.8),0.46);
    z = (0.95-dot(cut.xy,a))/cut.z;
    if (z<depth) { depth = z; n = cut; }
    edge = max(edge,-0.63*depth);
    n = normalize(n+vec3f(0.49*(vent.rg-vec2f(0.5)),0.001));
    var sunlight: f32 = smoothstep(-0.38,0.73,dot(n,vec3f(0.77,0.56,0.27)));
    var fracture: vec2f = field(sc*vec2f(1.26,0.95)+vec2f(0.047*depth)).rg;
    var mica: f32 = 0.058+0.56*seam.r+0.75*fracture.x+0.26*vent.g;
    var fissure: f32 = smoothstep(0.0,0.13,abs(fracture.y-0.5));
    var flake: f32 = smoothstep(0.64,0.83,0.74*fracture.x+0.31*seam.r);
    var shelf: f32 = smoothstep(0.298,0.56,n.y+0.9*a.y+0.62*(seam.g-0.5)+0.64*(fracture.x-0.5));
    shelf = max(shelf,smoothstep(0.53,0.79,a.y+0.18*(vent.g-0.5)));
    var rock: vec3f = mix(vec3f(0.009,0.016,0.026),vec3f(0.096,0.117,0.147),sunlight)*mica*(0.49+0.51*fissure);
    var coat: vec3f = mix(vec3f(0.084,0.149,0.237),vec3f(0.45,0.58,0.72),sunlight)*(0.67+0.34*vent.r+0.2*seam.r);
    var color: vec3f = mix(rock,coat,max(shelf,flake*0.6));
    color *= (0.44+0.56*smoothstep(-0.94,-0.38,a.y))*(0.62+0.38*smoothstep(0.0,0.42,depth));
    var snowLap: f32 = 1.0-smoothstep(-0.83,-0.29,a.y+0.36*(seam.r-0.5));
    color = mix(color,coat*0.82,snowLap);
    return vec4f(color,1.0-smoothstep(-aa,aa,edge));
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = projectView(pixel);
    var scene: vec4f = textureLoad(lakeTex,vec2i(pixel),0);
    var col: vec3f = scene.rgb;
    var dist: f32 = scene.a;
    var ph: f32 = phaseAngle();
    var aa: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x)/uniforms.resolution.y;
    // Track the near banks independently of the palace and the far ridges.
    for (var j: i32 = 0; j<3; j++) {
        var k: f32 = f32(j);
        var side: f32 = abs(p.x+(uniforms.travel-0.5)*(0.31+0.19*k));
        var ground: f32 = -0.29-0.092*k+0.426*smoothstep(0.218+0.11*k,0.962,side);
        var stepX: f32 = 0.104+0.09*k;
        var pan: f32 = (uniforms.travel-0.5)*(0.31+0.19*k);
        var x: f32 = (p.x+pan)/stepX+1.65+0.9*k;
        var idx: f32 = floor(x);
        var seed: f32 = hashCell(vec2f(idx+75.0,k+9.0));
        if (side<0.15 && p.y>-0.20) { continue; }
        var rough: f32 = field(vec2f((p.x+pan)*1.12,0.6+k*0.32)).r;
        var bank: f32 = ground+0.024*sin(13.0*sqrt(side*side+0.0004)+3.0*k)+0.056*(rough-0.5);
        var baseX: f32 = (idx+0.5-1.65-0.9*k)*stepX-pan;
        var width: f32 = abs(baseX+pan);
        var height: f32 = (0.21+0.333*seed+0.087*k)*smoothstep(0.359+0.088*k,0.94,width);
        var rootLine: f32 = -0.29-0.092*k+0.426*smoothstep(0.218+0.11*k,0.962,width);
        rootLine += 0.024*sin(13.0*sqrt(width*width+0.0004)+3.0*k);
        rootLine += 0.056*(field(vec2f((baseX+pan)*1.12,0.6+k*0.32)).r-0.5);
        if (width<0.48+0.11*k || rootLine< -0.32) { height = 0.0; }
        var ny: f32 = (p.y-rootLine)/max(0.002,height);
        // Skip stunted crowns whose stacked branches collapse into horizontal dashes.
        if ((ny>1.0 || ny<0.0 || height<0.6*stepX) && p.y>bank) { continue; }
        // Work in bending branch coordinates. The bark, spray and cornices
        // ride with their bough, rather than scrolling with the camera.
        var nx: f32 = fract(x)-0.5;
        nx += 0.042*uniforms.wind*sin(13.0*seed+ph)*clamp(ny,0.0,1.0);
        var cover: f32 = 1.0;
        var tree: vec3f = vec3f(0.001,0.005,0.016);

        var frostTint: vec3f = mix(vec3f(0.115, 0.22, 0.34), vec3f(0.18, 0.44, 0.48), 0.32 * uniforms.power);
        var moonSnow: vec3f = vec3f(0.56, 0.76, 0.92);
        if (p.y < bank) {
            // Craggy Arctic granite boulders blanketed in crisp moonlit snowdrifts with icy ledge rims
            var surface: vec2f = vec2f((p.x + pan) * 1.65, p.y * 3.1) + vec2f(k * 0.43, 0.17);
            var hummock: vec3f = field(surface).rgb;
            var powder: vec3f = field(surface * 4.5).rgb;
            var crag: f32 = field(surface * 9.2 + vec2f(0.31, 0.71)).r;
            var edge: f32 = bank - p.y;
            var rockFace: f32 = smoothstep(0.015, 0.092, edge) * smoothstep(0.23, 0.56, hummock.g + 0.68 * (crag - 0.5));
            var snowDrift: f32 = exp(-21.0 * edge) * (0.34 + 0.87 * powder.x) + (1.0 - rockFace) * smoothstep(0.32, 0.64, hummock.r + 0.18 * powder.r);
            snowDrift = clamp(snowDrift, 0.0, 1.0);
            var rim: f32 = exp(-140.0 * edge);
            // Subtle vertical icicle teeth clinging beneath rocky bank overhangs
            var icicleTooth: f32 = smoothstep(0.58, 0.88, field(vec2f((p.x + pan) * 34.0 + k * 5.0, 0.19)).r);
            var icicle: f32 = exp(-42.0 * abs(edge - 0.022)) * icicleTooth * smoothstep(0.45, 0.78, hummock.g);
            var granite: vec3f = vec3f(0.016, 0.032, 0.056) * (0.55 + 0.85 * crag);
            var lit: f32 = smoothstep(0.05,0.96,0.56+0.36*clamp((-p.x-pan)*3.2,-1.0,1.0)+0.46*(hummock.g-0.5)-3.7*edge);
            var snowCol: vec3f = mix(vec3f(0.045,0.11,0.21),moonSnow,0.09+0.8*lit+0.15*powder.r);
            tree = mix(granite, snowCol, snowDrift) / (1.0 + 0.24 * k);
            var stripes: f32 = field(vec2f((p.x+pan)*2.39+0.6*hummock.r,p.y*10.2+0.52*hummock.g)).r;
            tree *= 0.68+0.62*stripes;
            tree += moonSnow * (0.48 * rim + 0.38 * icicle) / (1.0 + 0.28 * k);
        } else {
            var limb: vec2f = vec2f(nx, ny);
            var twig: vec3f = field(limb * vec2f(1.41, 3.24) + vec2f(seed, k)).rgb;
            var spray: vec3f = field(limb * vec2f(3.16, 6.87) + vec2f(k, seed)).rgb;
            var lateral: f32 = abs(nx);
            var taper: f32 = max(0.008, 1.0 - ny);
            var outwards: f32 = lateral / (0.111 + taper);
            var heightPx: f32 = aa / max(height, aa);
            var filterWidth: f32 = aa / stepX;
            var sidePhase: f32 = smoothstep(-0.032, 0.032, nx);
            var order: f32 = 11.4 + 4.4 * seed;
            var bend: f32 = (3.85 - 2.56 * outwards) * outwards;
            var along: f32 = ny * order + 0.24 * sidePhase + 1.02 * (twig.r - 0.5) + bend * (0.72 + 0.42 * seed);
            along += 0.9 * (spray.r - 0.5) + 0.077 * uniforms.wind * sin(ph * 2.0 + ny * 12.0) * outwards;
            var row: f32 = floor(along);
            var tuft: f32 = hashCell(vec2f(row + 1.0, idx + 91.0 + 28.0 * k));
            var angle: f32 = fract(along) - 0.48;
            var plume: f32 = 1.0 - smoothstep(0.04, 0.51, abs(angle));
            var fringe: f32 = 0.33 * (spray.r - 0.48) + 0.094 * (twig.r - 0.46);
            var reach: f32 = 0.114 + 0.098 * tuft + 0.214 * plume + fringe;
            var outer: f32 = (reach + 0.064 * spray.b) * taper;
            outer = min(outer, 0.47 - abs(nx - (fract(x) - 0.5)));
            var crown: f32 = smoothstep(-filterWidth, filterWidth, outer - lateral);
            var lower: f32 = smoothstep(0.034, 0.079, ny + 0.023 * twig.r);
            var spine: f32 = 1.0 - smoothstep(-filterWidth, filterWidth, lateral - 0.022 * taper - 0.003);
            cover = max(crown * lower, spine) * (1.0 - smoothstep(1.0 - heightPx * 1.4, 1.0, ny));

            // Lush dark pine-needle base + thick tufted moonlit snow pillow resting on upper face of each drooping bough
            var boughTop: f32 = smoothstep(-0.04, 0.24, angle) * (1.0 - smoothstep(0.28, 0.47, angle));
            var snowPillow: f32 = boughTop * smoothstep(0.22, 0.58, 0.52 * spray.r + 0.48 * twig.r + 0.12 * ny);
            var towards: f32 = smoothstep(-0.18, 0.14, -nx * sign(baseX + pan));
            var rim: f32 = exp(-28.0 * abs(lateral - outer)) * (0.45 + 0.55 * towards) * lower;
            var pineCol: vec3f = vec3f(0.008, 0.028, 0.034) * (0.65 + 0.65 * spray.g);
            var snowBough: vec3f = mix(frostTint * 1.15, moonSnow, 0.35 + 0.55 * towards);
            var snowAmt: f32 = clamp(snowPillow * (0.72 + 0.48 * towards) + rim * (0.28 + 0.42 * plume), 0.0, 1.0);
            tree = mix(pineCol, snowBough, snowAmt * (0.45 + 0.35 * twig.r) / (1.0 + 0.22 * k));
        }
        col = mix(col, tree, cover);
        if (cover > 0.5) { dist = 3.67 - 1.02 * k; }
    }
    if (p.y<0.046) {
        for (var i: i32 = 0; i<3; i++) {
            var k: f32 = f32(i);
            var pitch: f32 = 0.214-0.077*k;
            var bankX: f32 = p.x+(uniforms.travel-0.5)*0.31;
            var x: f32 = bankX+(uniforms.travel-0.5)*(0.016+0.009*k);
            var u: f32 = x/pitch+0.26+0.39*k;
            var id: f32 = floor(u);
            var center: f32 = (id+0.24-0.39*k)*pitch;
            var salt: f32 = hashCell(vec2f(94.0+id,57.0+k));
            var r: f32 = abs(center);
            var shore: f32 = smoothstep(0.37,0.56,abs(bankX));
            if (shore<=0.0 || r>0.932+0.033*k) { continue; }
            var base: f32 = -0.179-0.043*k+0.148*smoothstep(0.42,1.0,r)+0.056*(salt-0.5);
            var radius: f32 = (0.083-0.029*k)*(0.58+0.65*salt);
            var v: vec2f = vec2f((fract(u)-0.5)*2.61,(p.y-base)/radius);
            if (abs(v.y)>1.16) { continue; }
            var stone: vec4f = graniteBlock(v,salt,aa/radius);
            var blend: f32 = smoothstep(-0.86,-0.38,v.y)*(1.0-smoothstep(0.59,0.98,v.y));
            var cover: f32 = stone.a*shore*blend*smoothstep(0.03,0.14,base+0.15-p.y);
            col = mix(col,stone.rgb,cover);
            if (cover>0.5) { dist = 3.72-0.96*k; }
        }
    }
    // Independent snow planes. Wrap stable identities by one storm period.
    if (uniforms.snow>0.0) {
        for (var j: i32 = 0; j<13; j++) {
            var k: f32 = f32(j);
            var z: f32 = 0.41+0.089*k*k;
            if (z>=dist) { continue; }
            var pitch: f32 = 0.109+0.067*sin(k*2.41)*0.65+0.015*k;
            var sweep: f32 = 8.0*fract(uniforms.time);
            var q: vec2f = (p*z+vec2f(0.56*uniforms.travel,uniforms.altitude*0.08))/pitch;
            q += vec2f(-sweep-0.86*uniforms.wind+0.26*sin(4.1*p.y+ph+k),2.0*sweep+0.25*cos(ph-1.7*k));
            var id: vec2f = floor(q);
            var cycle: f32 = floor(id.y/16.0);
            id.x += 8.0*cycle;
            id.y -= 16.0*cycle;
            id.y += 99.0*k;
            var seed: f32 = hashCell(id);
            if (seed>0.164*uniforms.snow) { continue; }
            var jitter: vec2f = vec2f(hashCell(id+vec2f(14.0)),hashCell(id+vec2f(83.0)));
            var delta: vec2f = (fract(q)-vec2f(0.18)-0.64*jitter)*pitch/z;
            var size: f32 = 0.0012*(0.3+2.7*jitter.y)/z;
            var blur: f32 = 0.005*abs(1.0/z-1.0/(0.63+uniforms.focus*8.0));
            var r2: f32 = size*size+blur*blur+aa*aa*0.48;
            var energy: f32 = exp(-dot(delta,delta)/r2)*size*size/r2;
            // Resolve a faceted ice crystal only when it spans several pixels
            // near the focus plane. Out-of-focus flakes keep their soft halo.
            if (z<1.24 && size>2.1*aa && energy>0.0002) {
                var angle: f32 = ph*(1.0+floor(2.9*jitter.x))+42.0*seed;
                var axis: vec2f = vec2f(cos(angle),sin(angle));
                var local: vec2f = abs(vec2f(dot(delta,axis),dot(delta,vec2f(-axis.y,axis.x))));
                var spoke: f32 = min(local.y,abs(0.8660254*local.x-0.5*local.y));
                var line: f32 = 1.0-smoothstep(0.0,aa+0.45*blur+0.12*size,spoke);
                var weight: f32 = smoothstep(2.1,3.8,size/aa)*(1.0-smoothstep(0.31,1.13,blur/size));
                energy *= 1.0+weight*(1.91*line-0.54);
            }
            energy *= 0.75+0.24*sin(3.0*ph+seed*400.0);
            energy *= smoothstep(0.0,0.02,0.164*uniforms.snow-seed)*smoothstep(0.0,0.7,dist-z);
            col += vec3f(0.81,1.15,1.41)*energy;
        }
    }
    return vec4f(col,dist);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
