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
        float nx = fract(x)-0.5;
        nx += 0.042*wind*sin(13.0*seed+ph)*max(0.0,ny);
        vec3 needles = field(vec2(p.x+pan,p.y)*vec2(5.1,9.5)+vec2(k)).rgb;
        float twig = field(vec2(nx*1.3,ny*2.8)+vec2(k)).r;
        float tier = ny*(11.0+4.0*seed)+abs(nx)*(1.4+0.96*seed)+1.41*needles.r+0.42*twig;
        float fringe = fract(tier);
        float branch = (0.039+0.29*fringe+0.18*needles.r+0.076*needles.b+0.091*twig)*(1.0-ny);
        float cover = 1.0-smoothstep(branch-0.023,branch+0.023,abs(nx));
        cover *= smoothstep(0.0,0.06,ny);
        float bole = 0.028*(1.0-ny);
        cover = max(cover,1.0-smoothstep(bole-0.008,bole+0.008,abs(nx)));
        cover *= 1.0-smoothstep(0.943,1.0,ny);
        vec3 dark = vec3(0.001,0.005,0.016);
        float white = smoothstep(0.54,0.91,fringe)*smoothstep(0.31,0.59,needles.r);
        if (p.y<bank) {
            cover = 1.0;
            float hummock = field(vec2(side*1.5,p.y*2.8)+vec2(k)).r;
            white = (0.31+1.38*needles.x)*exp(-17.0*(bank-p.y))*(0.42+hummock);
            white += 0.52*smoothstep(0.42,0.62,hummock);
        }
        vec3 tree = dark+vec3(0.066,0.196,0.30)*white/(1.0+k);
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
            energy *= 0.75+0.24*sin(3.0*ph+seed*400.0);
            energy *= smoothstep(0.0,0.02,0.164*snow-seed)*smoothstep(0.0,0.7,dist-z);
            col += vec3(1.14,2.24,2.82)*energy;
        }
    }
    return vec4(col,dist);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
