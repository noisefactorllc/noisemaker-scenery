#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float curtain;
uniform float braid;
uniform float power;
uniform float beacon;
uniform float ripples;
uniform float wind;
uniform float snow;
uniform float focus;
uniform highp sampler2D weatherTex;
uniform highp sampler2D lakeTex;
out vec4 fragColor;

float phaseAngle() {
    return 6.28318530718*fract(time);
}

float zoom() {
    return mix(1.083,1.346,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.211+0.052*altitude)*resolution)*span/resolution.y;
}
float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}


vec4 field(vec2 p) {
    vec2 g = fract(p)*512.0;
    ivec2 i = ivec2(floor(g));
    ivec2 j = (i+ivec2(1)) & ivec2(511);
    vec2 f = fract(g);
    return mix(mix(texelFetch(weatherTex,i,0),texelFetch(weatherTex,ivec2(j.x,i.y),0),f.x),
               mix(texelFetch(weatherTex,ivec2(i.x,j.y),0),texelFetch(weatherTex,j,0),f.x),f.y);
}

// Intersect a rounded granite core with oblique fracture planes. The
// snow line follows their inclination and recedes at the wet undercut.
vec4 graniteBlock(vec2 p, float seed, float aa) {
    vec2 v = vec2(p.x+(0.44*seed-0.2)*p.y,p.y+(0.59*seed-0.25)*p.x);
    if (max(abs(v.x),abs(v.y))>1.16) { return vec4(0.0); }
    vec2 sc = v+vec2(seed*9.7,seed);
    vec3 vent = field(sc*vec2(0.29,0.26)).rgb;
    vec3 seam = field(sc*vec2(0.64,0.49)).rgb;
    vec2 a = v+0.21*(vent.rg-vec2(0.5))+0.106*(seam.rg-vec2(0.5));
    float core = 1.0-dot(a*a,a*a);
    float edge = max(-core*0.28,dot(abs(a),vec2(0.81,0.66))-1.08);
    if (edge>=aa) { return vec4(0.0); }
    float depth = sqrt(max(0.0,core));
    vec3 n = vec3(2.0*a*a*a,depth);
    vec3 front = vec3(0.97-1.91*seed,0.47-0.86*seed,1.0);
    float z = 0.72-dot(front.xy,a);
    if (z<depth) { depth = z; n = front; }
    vec3 top = vec3(0.98*seed-0.48,1.0,0.52);
    z = (0.9-dot(top.xy,a))/top.z;
    if (z<depth) { depth = z; n = top; }
    vec3 cut = vec3(sign(a.x),0.44*(seed-0.8),0.46);
    z = (0.95-dot(cut.xy,a))/cut.z;
    if (z<depth) { depth = z; n = cut; }
    edge = max(edge,-0.63*depth);
    n = normalize(n+vec3(0.49*(vent.rg-vec2(0.5)),0.001));
    float sunlight = smoothstep(-0.38,0.73,dot(n,vec3(0.77,0.56,0.27)));
    vec2 fracture = field(sc*vec2(1.26,0.95)+vec2(0.047*depth)).rg;
    float mica = 0.058+0.56*seam.r+0.75*fracture.x+0.26*vent.g;
    float fissure = smoothstep(0.0,0.13,abs(fracture.y-0.5));
    float flake = smoothstep(0.64,0.83,0.74*fracture.x+0.31*seam.r);
    float shelf = smoothstep(0.298,0.56,n.y+0.9*a.y+0.62*(seam.g-0.5)+0.64*(fracture.x-0.5));
    shelf = max(shelf,smoothstep(0.53,0.79,a.y+0.18*(vent.g-0.5)));
    vec3 rock = mix(vec3(0.009,0.016,0.026),vec3(0.096,0.117,0.147),sunlight)*mica*(0.49+0.51*fissure);
    vec3 coat = mix(vec3(0.084,0.149,0.237),vec3(0.45,0.58,0.72),sunlight)*(0.67+0.34*vent.r+0.2*seam.r);
    vec3 color = mix(rock,coat,max(shelf,flake*0.6));
    color *= (0.44+0.56*smoothstep(-0.94,-0.38,a.y))*(0.62+0.38*smoothstep(0.0,0.42,depth));
    float snowLap = 1.0-smoothstep(-0.83,-0.29,a.y+0.36*(seam.r-0.5));
    color = mix(color,coat*0.82,snowLap);
    return vec4(color,1.0-smoothstep(-aa,aa,edge));
}

vec4 draw(vec2 pixel) {
    vec2 p = projectView(pixel);
    vec4 scene = texelFetch(lakeTex,ivec2(pixel),0);
    vec3 col = scene.rgb;
    float dist = scene.a;
    float ph = phaseAngle();
    float aa = max(1.0,1.03*resolution.y/resolution.x)/resolution.y;
    // Track the near banks independently of the palace and the far ridges.
    for (int j = 0; j<3; j++) {
        float k = float(j);
        float side = abs(p.x+(travel-0.5)*(0.31+0.19*k));
        float ground = -0.29-0.092*k+0.426*smoothstep(0.218+0.11*k,0.962,side);
        float stepX = 0.104+0.09*k;
        float pan = (travel-0.5)*(0.31+0.19*k);
        float x = (p.x+pan)/stepX+1.65+0.9*k;
        float idx = floor(x);
        float seed = hashCell(vec2(idx+75.0,k+9.0));
        if (side<0.15 && p.y>-0.20) { continue; }
        float rough = field(vec2((p.x+pan)*1.12,0.6+k*0.32)).r;
        float bank = ground+0.024*sin(13.0*sqrt(side*side+0.0004)+3.0*k)+0.056*(rough-0.5);
        float baseX = (idx+0.5-1.65-0.9*k)*stepX-pan;
        float width = abs(baseX+pan);
        float height = (0.21+0.333*seed+0.087*k)*smoothstep(0.359+0.088*k,0.94,width);
        float rootLine = -0.29-0.092*k+0.426*smoothstep(0.218+0.11*k,0.962,width);
        rootLine += 0.024*sin(13.0*sqrt(width*width+0.0004)+3.0*k);
        rootLine += 0.056*(field(vec2((baseX+pan)*1.12,0.6+k*0.32)).r-0.5);
        if (width<0.48+0.11*k || rootLine< -0.32) { height = 0.0; }
        float ny = (p.y-rootLine)/max(0.002,height);
        // Skip stunted crowns whose stacked branches collapse into horizontal dashes.
        if ((ny>1.0 || ny<0.0 || height<0.6*stepX) && p.y>bank) { continue; }
        // Work in bending branch coordinates. The bark, spray and cornices
        // ride with their bough, rather than scrolling with the camera.
        float nx = fract(x)-0.5;
        nx += 0.042*wind*sin(13.0*seed+ph)*clamp(ny,0.0,1.0);
        float cover = 1.0;
        vec3 tree = vec3(0.001,0.005,0.016);

        vec3 frostTint = mix(vec3(0.115, 0.22, 0.34), vec3(0.18, 0.44, 0.48), 0.32 * power);
        vec3 moonSnow = vec3(0.56, 0.76, 0.92);
        if (p.y < bank) {
            // Craggy Arctic granite boulders blanketed in crisp moonlit snowdrifts with icy ledge rims
            vec2 surface = vec2((p.x + pan) * 1.65, p.y * 3.1) + vec2(k * 0.43, 0.17);
            vec3 hummock = field(surface).rgb;
            vec3 powder = field(surface * 4.5).rgb;
            float crag = field(surface * 9.2 + vec2(0.31, 0.71)).r;
            float edge = bank - p.y;
            float rockFace = smoothstep(0.015, 0.092, edge) * smoothstep(0.23, 0.56, hummock.g + 0.68 * (crag - 0.5));
            float snowDrift = exp(-21.0 * edge) * (0.34 + 0.87 * powder.x) + (1.0 - rockFace) * smoothstep(0.32, 0.64, hummock.r + 0.18 * powder.r);
            snowDrift = clamp(snowDrift, 0.0, 1.0);
            float rim = exp(-140.0 * edge);
            // Subtle vertical icicle teeth clinging beneath rocky bank overhangs
            float icicleTooth = smoothstep(0.58, 0.88, field(vec2((p.x + pan) * 34.0 + k * 5.0, 0.19)).r);
            float icicle = exp(-42.0 * abs(edge - 0.022)) * icicleTooth * smoothstep(0.45, 0.78, hummock.g);
            vec3 granite = vec3(0.016, 0.032, 0.056) * (0.55 + 0.85 * crag);
            float lit = smoothstep(0.05,0.96,0.56+0.36*clamp((-p.x-pan)*3.2,-1.0,1.0)+0.46*(hummock.g-0.5)-3.7*edge);
            vec3 snowCol = mix(vec3(0.045,0.11,0.21),moonSnow,0.09+0.8*lit+0.15*powder.r);
            tree = mix(granite, snowCol, snowDrift) / (1.0 + 0.24 * k);
            float stripes = field(vec2((p.x+pan)*2.39+0.6*hummock.r,p.y*10.2+0.52*hummock.g)).r;
            tree *= 0.68+0.62*stripes;
            tree += moonSnow * (0.48 * rim + 0.38 * icicle) / (1.0 + 0.28 * k);
        } else {
            vec2 limb = vec2(nx, ny);
            vec3 twig = field(limb * vec2(1.41, 3.24) + vec2(seed, k)).rgb;
            vec3 spray = field(limb * vec2(3.16, 6.87) + vec2(k, seed)).rgb;
            float lateral = abs(nx);
            float taper = max(0.008, 1.0 - ny);
            float outwards = lateral / (0.111 + taper);
            float heightPx = aa / max(height, aa);
            float filterWidth = aa / stepX;
            float sidePhase = smoothstep(-0.032, 0.032, nx);
            float order = 11.4 + 4.4 * seed;
            float bend = (3.85 - 2.56 * outwards) * outwards;
            float along = ny * order + 0.24 * sidePhase + 1.02 * (twig.r - 0.5) + bend * (0.72 + 0.42 * seed);
            along += 0.9 * (spray.r - 0.5) + 0.077 * wind * sin(ph * 2.0 + ny * 12.0) * outwards;
            float row = floor(along);
            float tuft = hashCell(vec2(row + 1.0, idx + 91.0 + 28.0 * k));
            float angle = fract(along) - 0.48;
            float plume = 1.0 - smoothstep(0.04, 0.51, abs(angle));
            float fringe = 0.33 * (spray.r - 0.48) + 0.094 * (twig.r - 0.46);
            float reach = 0.114 + 0.098 * tuft + 0.214 * plume + fringe;
            float outer = (reach + 0.064 * spray.b) * taper;
            outer = min(outer, 0.47 - abs(nx - (fract(x) - 0.5)));
            float crown = smoothstep(-filterWidth, filterWidth, outer - lateral);
            float lower = smoothstep(0.034, 0.079, ny + 0.023 * twig.r);
            float spine = 1.0 - smoothstep(-filterWidth, filterWidth, lateral - 0.022 * taper - 0.003);
            cover = max(crown * lower, spine) * (1.0 - smoothstep(1.0 - heightPx * 1.4, 1.0, ny));

            // Lush dark pine-needle base + thick tufted moonlit snow pillow resting on upper face of each drooping bough
            float boughTop = smoothstep(-0.04, 0.24, angle) * (1.0 - smoothstep(0.28, 0.47, angle));
            float snowPillow = boughTop * smoothstep(0.22, 0.58, 0.52 * spray.r + 0.48 * twig.r + 0.12 * ny);
            float towards = smoothstep(-0.18, 0.14, -nx * sign(baseX + pan));
            float rim = exp(-28.0 * abs(lateral - outer)) * (0.45 + 0.55 * towards) * lower;
            vec3 pineCol = vec3(0.008, 0.028, 0.034) * (0.65 + 0.65 * spray.g);
            vec3 snowBough = mix(frostTint * 1.15, moonSnow, 0.35 + 0.55 * towards);
            float snowAmt = clamp(snowPillow * (0.72 + 0.48 * towards) + rim * (0.28 + 0.42 * plume), 0.0, 1.0);
            tree = mix(pineCol, snowBough, snowAmt * (0.45 + 0.35 * twig.r) / (1.0 + 0.22 * k));
        }
        col = mix(col, tree, cover);
        if (cover > 0.5) { dist = 3.67 - 1.02 * k; }
    }
    if (p.y<0.046) {
        for (int i = 0; i<3; i++) {
            float k = float(i);
            float pitch = 0.214-0.077*k;
            float bankX = p.x+(travel-0.5)*0.31;
            float x = bankX+(travel-0.5)*(0.016+0.009*k);
            float u = x/pitch+0.26+0.39*k;
            float id = floor(u);
            float center = (id+0.24-0.39*k)*pitch;
            float salt = hashCell(vec2(94.0+id,57.0+k));
            float r = abs(center);
            float shore = smoothstep(0.37,0.56,abs(bankX));
            if (shore<=0.0 || r>0.932+0.033*k) { continue; }
            float base = -0.179-0.043*k+0.148*smoothstep(0.42,1.0,r)+0.056*(salt-0.5);
            float radius = (0.083-0.029*k)*(0.58+0.65*salt);
            vec2 v = vec2((fract(u)-0.5)*2.61,(p.y-base)/radius);
            if (abs(v.y)>1.16) { continue; }
            vec4 stone = graniteBlock(v,salt,aa/radius);
            float blend = smoothstep(-0.86,-0.38,v.y)*(1.0-smoothstep(0.59,0.98,v.y));
            float cover = stone.a*shore*blend*smoothstep(0.03,0.14,base+0.15-p.y);
            col = mix(col,stone.rgb,cover);
            if (cover>0.5) { dist = 3.72-0.96*k; }
        }
    }
    // Independent snow planes. Wrap stable identities by one storm period.
    if (snow>0.0) {
        for (int j = 0; j<13; j++) {
            float k = float(j);
            float z = 0.41+0.089*k*k;
            if (z>=dist) { continue; }
            float pitch = 0.109+0.067*sin(k*2.41)*0.65+0.015*k;
            float sweep = 8.0*fract(time);
            vec2 q = (p*z+vec2(0.56*travel,altitude*0.08))/pitch;
            q += vec2(-sweep-0.86*wind+0.26*sin(4.1*p.y+ph+k),2.0*sweep+0.25*cos(ph-1.7*k));
            vec2 id = floor(q);
            float cycle = floor(id.y/16.0);
            id.x += 8.0*cycle;
            id.y -= 16.0*cycle;
            id.y += 99.0*k;
            float seed = hashCell(id);
            if (seed>0.164*snow) { continue; }
            vec2 jitter = vec2(hashCell(id+vec2(14.0)),hashCell(id+vec2(83.0)));
            vec2 delta = (fract(q)-vec2(0.18)-0.64*jitter)*pitch/z;
            float size = 0.0012*(0.3+2.7*jitter.y)/z;
            float blur = 0.005*abs(1.0/z-1.0/(0.63+focus*8.0));
            float r2 = size*size+blur*blur+aa*aa*0.48;
            float energy = exp(-dot(delta,delta)/r2)*size*size/r2;
            // Resolve a faceted ice crystal only when it spans several pixels
            // near the focus plane. Out-of-focus flakes keep their soft halo.
            if (z<1.24 && size>2.1*aa && energy>0.0002) {
                float angle = ph*(1.0+floor(2.9*jitter.x))+42.0*seed;
                vec2 axis = vec2(cos(angle),sin(angle));
                vec2 local = abs(vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x))));
                float spoke = min(local.y,abs(0.8660254*local.x-0.5*local.y));
                float line = 1.0-smoothstep(0.0,aa+0.45*blur+0.12*size,spoke);
                float weight = smoothstep(2.1,3.8,size/aa)*(1.0-smoothstep(0.31,1.13,blur/size));
                energy *= 1.0+weight*(1.91*line-0.54);
            }
            energy *= 0.75+0.24*sin(3.0*ph+seed*400.0);
            energy *= smoothstep(0.0,0.02,0.164*snow-seed)*smoothstep(0.0,0.7,dist-z);
            col += vec3(0.81,1.15,1.41)*energy;
        }
    }
    return vec4(col,dist);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
