#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float sunbeams;
uniform float caustics;
uniform float coral;
uniform float clarity;
uniform float surface;
uniform highp sampler2D rootTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float sat(float a) { return clamp(a,0.0,1.0); }

// Radially competing leaders bifurcate into upward-seeking branchlets.
// Cache rod centers and radii in world space. Adjacent forks share joints.
vec4 draw(vec2 pixel) {
    int i = int(floor(pixel.y));
    vec4 base = texelFetch(rootTex,ivec2(0,i),0);
    vec4 gene = texelFetch(rootTex,ivec2(1,i),0);
    float j = floor(pixel.x/2.0);
    float stem = floor(j/8.0);
    float shoot = j-8.0*stem;
    vec2 id = vec2(float(i),stem);
    float a = stem*2.39996+6.28*gene.x;
    float b = hashCell(id+vec2(55.0));
    vec3 spoke = vec3(cos(a),0.0,sin(a));
    vec3 fork = vec3(-spoke.z,0.0,spoke.x);
    vec3 up = vec3(-0.29*gene.w,0.86,0.0);
    float spread = sqrt((stem+0.63)/12.0);
    float h = (1.0-0.43*spread*spread)*(0.803+0.352*b);
    float brush = smoothstep(0.36,0.79,gene.z);
    float k = 1.08-0.32*brush;
    vec3 p0 = up*0.013;
    vec3 axis = spoke*spread*(0.76+0.26*b)*k;
    vec3 p1 = up*(h*0.47)+axis*0.516+fork*((b-0.5)*0.291);
    p1.y *= 0.58+0.48*b;
    vec3 p2 = up*(h*0.726)+axis*0.895+fork*(b-0.5)*0.17;
    vec3 p3 = up*h+axis+vec3(0.0,0.062+0.158*b,0.0);
    float radius = (0.043+0.023*brush)*(0.83+0.33*b);
    vec3 pointA = p0;
    vec3 pointB = p1;
    if (shoot>0.5) {
        pointA = p1;
        pointB = p2;
        radius *= 0.69;
    }
    if (shoot>1.5) {
        pointA = p2;
        pointB = p3;
        radius *= 0.72;
    }
    if (shoot>2.5) {
        float f = hashCell(vec2(j,float(i)+33.0));
        float u = 1.0-4.0*fract(shoot*0.5);
        pointA = mix(p1,p2,sat((shoot-2.68)*0.25));
        if (shoot<3.5) { pointA = mix(p0,p1,0.653); }
        if (shoot>6.5) { pointA = mix(p2,p3,0.37); }
        pointB = pointA+fork*(0.067+0.181*f)*u*k+spoke*((b-0.31)*0.222)+up*(0.111+0.174*f)+vec3(0.0,0.101+0.134*b,0.0);
        radius *= 0.72+0.27*f;
    }
    if (gene.z<0.235) {
        // Laminar colonies rest on a fluted peduncle. The scaled radii
        // below denote oblate lobes instead of branches.
        float q = 0.92+0.079*b+0.113*cos(a+gene.x*6.28);
        pointA = mix(vec3(0.0),up*0.735,q);
        pointB = pointA+spoke*(0.295+0.215*b)*q;
        pointB.y += 0.042*b;
        radius = 0.365+0.089*b;
        if (stem<0.5) {
            pointA = vec3(0.0);
            pointB = up*0.63;
            radius = 0.129;
        }
    }
    if (int(pixel.x)%2==0) { return vec4(base.xyz+pointA*base.w,radius*base.w); }
    return vec4(base.xyz+pointB*base.w,(1.0+shoot)/8.0);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
