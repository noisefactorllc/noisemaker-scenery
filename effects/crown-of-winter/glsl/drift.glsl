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
    return mix(0.92,1.16,approach);
}

vec2 projectView(vec2 pixel) {
    float span = max(1.0,1.03*resolution.y/resolution.x);
    return (pixel-vec2(0.5,0.277+0.055*altitude)*resolution)*span/resolution.y;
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
        float side = abs(p.x+(travel-0.5)*(0.44+0.21*k));
        float ground = -0.41-0.09*k+0.55*smoothstep(0.26+0.10*k,0.93,side);
        float stepX = 0.108+0.062*k;
        float pan = (travel-0.5)*(0.44+0.21*k);
        float x = (p.x+pan)/stepX+1.65+0.9*k;
        float idx = floor(x);
        float seed = hashCell(vec2(idx+75.0,k+9.0));
        if (side<0.22 && p.y>-0.33) { continue; }
        float rough = field(vec2(side*1.12,0.6+k*0.32)).r;
        float bank = ground+0.024*sin(13.0*side+3.0*k)+0.056*(rough-0.5);
        float baseX = (idx+0.5-1.65-0.9*k)*stepX-pan;
        float width = abs(baseX+pan);
        float height = (0.21+0.40*seed+0.17*k)*smoothstep(0.40+0.034*k,0.88,width);
        float rootLine = -0.41-0.09*k+0.55*smoothstep(0.26+0.10*k,0.93,width);
        rootLine += 0.024*sin(13.0*width+3.0*k);
        rootLine += 0.056*(field(vec2(width*1.12,0.6+k*0.32)).r-0.5);
        float ny = (p.y-rootLine)/max(0.002,height);
        // Skip stunted crowns whose stacked branches collapse into horizontal dashes.
        if ((ny>1.0 || ny<0.0 || height<0.6*stepX) && p.y>bank) { continue; }
        // Work in bending branch coordinates. The bark, spray and cornices
        // ride with their bough, rather than scrolling with the camera.
        float nx = fract(x)-0.5;
        nx += 0.042*wind*sin(13.0*seed+ph)*clamp(ny,0.0,1.0);
        float cover = 1.0;
        vec3 tree = vec3(0.001,0.005,0.016);
        vec3 frostTint = mix(vec3(0.055,0.146,0.257),vec3(0.099,0.317,0.343),0.38*power);
        if (p.y<bank) {
            vec2 surface = vec2(side*1.5,p.y*2.8)+vec2(k);
            vec3 hummock = field(surface).rgb;
            vec3 powder = field(surface*4.2).rgb;
            float edge = bank-p.y;
            float shelf = 0.47+0.75*powder.x;
            float white = shelf*exp(-23.0*edge)*(0.27+hummock.r);
            white += 0.49*smoothstep(0.42,0.62,hummock.r+0.13*(powder.r-0.50));
            float rim = exp(-205.0*edge);
            tree += frostTint*(white+0.59*rim)/(1.1+k);
            tree += vec3(0.023,0.047,0.059)*powder.b*white;
        } else {
            vec2 limb = vec2(nx,ny);
            vec3 twig = field(limb*vec2(1.41,3.24)+vec2(seed,k)).rgb;
            vec3 spray = field(limb*vec2(3.16,6.87)+vec2(k,seed)).rgb;
            float lateral = abs(nx);
            float taper = max(0.008,1.0-ny);
            float outwards = lateral/(0.111+taper);
            float heightPx = aa/max(height,aa);
            float filterWidth = aa/stepX;
            // Offset the left and right whorls. Each branch bends under its
            // snow load, then lifts at the slender, unladen tip.
            float sidePhase = smoothstep(-0.032,0.032,nx);
            float order = 12.1+4.62*seed;
            float bend = (2.76-2.30*outwards)*outwards;
            float along = ny*order+0.24*sidePhase+1.02*(twig.r-0.5)+bend*(0.69+0.43*seed);
            along += 0.64*(spray.r-0.5)+0.077*wind*sin(ph*2.0+ny*12.0)*outwards;
            float row = floor(along);
            float tuft = hashCell(vec2(row+1.0,idx+91.0+28.0*k));
            float angle = fract(along)-0.48;
            float plume = 1.0-smoothstep(0.04,0.51,abs(angle));
            float fringe = 0.206*(spray.r-0.48)+0.094*(twig.r-0.46);
            float reach = 0.107+0.094*tuft+0.159*plume+fringe;
            float outer = (reach+0.061*spray.b)*taper;
            // Make the spray irregular without clipping it to the cell.
            outer = min(outer,0.47-abs(nx-(fract(x)-0.5)));
            float crown = smoothstep(-filterWidth,filterWidth,outer-lateral);
            float lower = smoothstep(0.034,0.079,ny+0.023*twig.r);
            float spine = 1.0-smoothstep(-filterWidth,filterWidth,lateral-0.022*taper-0.003);
            cover = max(crown*lower,spine)*(1.0-smoothstep(1.0-heightPx*1.4,1.0,ny));
            float frost = smoothstep(0.014,0.214,angle)*(1.0-smoothstep(0.31,0.48,angle));
            float powder = frost*smoothstep(0.30,0.64,0.5*spray.r+0.5*twig.r);
            float towards = smoothstep(-0.12,0.11,-nx*sign(baseX+pan));
            float rim = exp(-34.0*abs(lateral-outer))*towards*lower;
            float white = (0.37+0.93*towards)*powder+rim*(0.18+0.49*plume);
            tree += frostTint*(0.035+white)*(0.67+0.84*twig.r)/(1.0+0.61*k);
        }
        col = mix(col,tree,cover);
        if (cover>0.5) { dist=3.67-1.02*k; }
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
            float size = 0.0016*(0.3+2.8*jitter.y)/z;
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
            col += vec3(1.14,2.24,2.82)*energy;
        }
    }
    return vec4(col,dist);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
