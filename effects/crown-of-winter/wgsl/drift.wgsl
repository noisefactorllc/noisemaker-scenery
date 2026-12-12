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
    return mix(0.92,1.16,uniforms.approach);
}

fn projectView(pixel: vec2f) -> vec2f {
    var span: f32 = max(1.0,1.03*uniforms.resolution.y/uniforms.resolution.x);
    return (pixel-vec2f(0.5,0.277+0.055*uniforms.altitude)*uniforms.resolution)*span/uniforms.resolution.y;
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
        var side: f32 = abs(p.x+(uniforms.travel-0.5)*(0.44+0.21*k));
        var ground: f32 = -0.41-0.09*k+0.55*smoothstep(0.26+0.10*k,0.93,side);
        var stepX: f32 = 0.108+0.062*k;
        var pan: f32 = (uniforms.travel-0.5)*(0.44+0.21*k);
        var x: f32 = (p.x+pan)/stepX+1.65+0.9*k;
        var idx: f32 = floor(x);
        var seed: f32 = hashCell(vec2f(idx+75.0,k+9.0));
        if (side<0.22 && p.y>-0.33) { continue; }
        var rough: f32 = field(vec2f(side*1.12,0.6+k*0.32)).r;
        var bank: f32 = ground+0.024*sin(13.0*side+3.0*k)+0.056*(rough-0.5);
        var baseX: f32 = (idx+0.5-1.65-0.9*k)*stepX-pan;
        var width: f32 = abs(baseX+pan);
        var height: f32 = (0.21+0.40*seed+0.17*k)*smoothstep(0.40+0.034*k,0.88,width);
        var rootLine: f32 = -0.41-0.09*k+0.55*smoothstep(0.26+0.10*k,0.93,width);
        rootLine += 0.024*sin(13.0*width+3.0*k);
        rootLine += 0.056*(field(vec2f(width*1.12,0.6+k*0.32)).r-0.5);
        var ny: f32 = (p.y-rootLine)/max(0.002,height);
        // Skip stunted crowns whose stacked branches collapse into horizontal dashes.
        if ((ny>1.0 || ny<0.0 || height<0.6*stepX) && p.y>bank) { continue; }
        // Work in bending branch coordinates. The bark, spray and cornices
        // ride with their bough, rather than scrolling with the camera.
        var nx: f32 = fract(x)-0.5;
        nx += 0.042*uniforms.wind*sin(13.0*seed+ph)*clamp(ny,0.0,1.0);
        var cover: f32 = 1.0;
        var tree: vec3f = vec3f(0.001,0.005,0.016);
        var frostTint: vec3f = mix(vec3f(0.055,0.146,0.257),vec3f(0.099,0.317,0.343),0.38*uniforms.power);
        if (p.y<bank) {
            var surface: vec2f = vec2f(side*1.5,p.y*2.8)+vec2f(k);
            var hummock: vec3f = field(surface).rgb;
            var powder: vec3f = field(surface*4.2).rgb;
            var edge: f32 = bank-p.y;
            var shelf: f32 = 0.47+0.75*powder.x;
            var white: f32 = shelf*exp(-23.0*edge)*(0.27+hummock.r);
            white += 0.49*smoothstep(0.42,0.62,hummock.r+0.13*(powder.r-0.50));
            var rim: f32 = exp(-205.0*edge);
            tree += frostTint*(white+0.59*rim)/(1.1+k);
            tree += vec3f(0.023,0.047,0.059)*powder.b*white;
        } else {
            var limb: vec2f = vec2f(nx,ny);
            var twig: vec3f = field(limb*vec2f(1.41,3.24)+vec2f(seed,k)).rgb;
            var spray: vec3f = field(limb*vec2f(3.16,6.87)+vec2f(k,seed)).rgb;
            var lateral: f32 = abs(nx);
            var taper: f32 = max(0.008,1.0-ny);
            var outwards: f32 = lateral/(0.111+taper);
            var heightPx: f32 = aa/max(height,aa);
            var filterWidth: f32 = aa/stepX;
            // Offset the left and right whorls. Each branch bends under its
            // snow load, then lifts at the slender, unladen tip.
            var sidePhase: f32 = smoothstep(-0.032,0.032,nx);
            var order: f32 = 12.1+4.62*seed;
            var bend: f32 = (2.76-2.30*outwards)*outwards;
            var along: f32 = ny*order+0.24*sidePhase+1.02*(twig.r-0.5)+bend*(0.69+0.43*seed);
            along += 0.64*(spray.r-0.5)+0.077*uniforms.wind*sin(ph*2.0+ny*12.0)*outwards;
            var row: f32 = floor(along);
            var tuft: f32 = hashCell(vec2f(row+1.0,idx+91.0+28.0*k));
            var angle: f32 = fract(along)-0.48;
            var plume: f32 = 1.0-smoothstep(0.04,0.51,abs(angle));
            var fringe: f32 = 0.206*(spray.r-0.48)+0.094*(twig.r-0.46);
            var reach: f32 = 0.107+0.094*tuft+0.159*plume+fringe;
            var outer: f32 = (reach+0.061*spray.b)*taper;
            // Make the spray irregular without clipping it to the cell.
            outer = min(outer,0.47-abs(nx-(fract(x)-0.5)));
            var crown: f32 = smoothstep(-filterWidth,filterWidth,outer-lateral);
            var lower: f32 = smoothstep(0.034,0.079,ny+0.023*twig.r);
            var spine: f32 = 1.0-smoothstep(-filterWidth,filterWidth,lateral-0.022*taper-0.003);
            cover = max(crown*lower,spine)*(1.0-smoothstep(1.0-heightPx*1.4,1.0,ny));
            var frost: f32 = smoothstep(0.014,0.214,angle)*(1.0-smoothstep(0.31,0.48,angle));
            var powder: f32 = frost*smoothstep(0.30,0.64,0.5*spray.r+0.5*twig.r);
            var towards: f32 = smoothstep(-0.12,0.11,-nx*sign(baseX+pan));
            var rim: f32 = exp(-34.0*abs(lateral-outer))*towards*lower;
            var white: f32 = (0.37+0.93*towards)*powder+rim*(0.18+0.49*plume);
            tree += frostTint*(0.035+white)*(0.67+0.84*twig.r)/(1.0+0.61*k);
        }
        col = mix(col,tree,cover);
        if (cover>0.5) { dist=3.67-1.02*k; }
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
            var size: f32 = 0.0016*(0.3+2.8*jitter.y)/z;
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
            col += vec3f(1.14,2.24,2.82)*energy;
        }
    }
    return vec4f(col,dist);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
