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
uniform float veil;
uniform float motes;
uniform float focus;
uniform float arc;
uniform float drift;
uniform highp sampler2D landTex;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x))*1597334677u) ^ (uint(int(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// A tube of ice opening to the right. The elevation of the cornice
// and the points of attachment of the pendants use the same curve.
float ceilingRadius() { return 3.73+0.991*arc; }
float endOfIce(float x) {
    return 8.97-0.479*(x+2.37)+0.249*cos(x*1.31)+0.107*sin(3.09*x);
}
float bulge(vec3 p) {
    float u = 0.73*p.y+0.491*p.x;
    float broad = p.z+0.317*u+0.291*sin(u*1.31+p.z*0.331);
    float roll = 0.211*cos(3.11*broad)+0.127*sin(1.27*u-1.391*p.z);
    float fold = 0.091*sin(6.17*broad-1.781*u+1.11*cos(p.z+u*2.17));
    return roll+fold;
}

// The land texture carries both the snow bed and a second chart
// unrolled along the glacier. Pendants and eye rays meet the same lip.
vec2 chart(vec3 p) {
    return vec2(0.749*p.y+0.619*p.x,p.z);
}
vec3 hollow(vec2 q) {
    vec2 pos = clamp((q+vec2(6.0,4.0))*32.0-vec2(0.5),vec2(0.0),vec2(638.999,510.999));
    vec2 f = fract(pos);
    ivec2 a = ivec2(floor(pos));
    vec3 r = mix(texelFetch(landTex,a,0).yzw,texelFetch(landTex,a+ivec2(1,0),0).yzw,f.x);
    vec3 s = mix(texelFetch(landTex,a+ivec2(0,1),0).yzw,texelFetch(landTex,a+ivec2(1),0).yzw,f.x);
    return mix(r,s,f.y);
}
float vault(vec3 p) {
    float height = ceilingRadius();
    float left = max(0.0,4.61-p.x-0.049*p.z);
    vec2 q = vec2(left/8.23,(p.y-0.531)/height);
    float roof = height*(1.0-length(q));
    float face = p.z-endOfIce(p.x);
    float ripple = bulge(p);
    roof += ripple;
    if (abs(roof)<0.347) { roof += hollow(chart(p)).x*(1.0-smoothstep(0.211,0.347,abs(roof))); }
    face += 0.341*ripple;
    float h = max(0.0,0.317-abs(face-roof));
    return max(face,roof)+0.789*h*h;
}

// The roof crossing is evaluated in the pose pass. Even the fine fringe
// is set into the displaced ice, and follows the rise of the whole arch.
vec4 draw(vec2 pixel) {
    float i = floor(pixel.y);
    float g = floor(i*0.1);
    float j = i-g*10.0;
    float a = hashCell(vec2(i,21.0));
    float b = hashCell(vec2(i,13.0));
    float c = hashCell(vec2(i,47.0));
    float x = -3.871+0.941*g+0.084*j+0.141*(a-0.5);
    float z = 0.0;
    float span = 0.317+1.231*b*b;
    float r = 0.027+0.061*a*b;
    float yaw = 0.0;
    float tilt = (a-0.5)*0.039;
    vec3 center = vec3(0.0);
    vec3 axis = vec3(0.0,1.0,0.0);
    vec3 right = vec3(1.0,0.0,0.0);
    vec3 front = vec3(0.0,0.0,1.0);
    vec3 extent = vec3(0.0);
    if (i<110.0) {
        if (i==85.0) { x = 3.911; span = 2.191; r = 0.14; }
        if (i==92.0) { x = 4.517; span = 2.421; r = 0.159; }
        if (i==81.0) { x = 3.431; span = 1.617; r = 0.071; }
        if (i==22.0) { x = -1.631; span = 1.791; r = 0.077; }
        z = endOfIce(x)-0.637-0.491*c*c-0.731*r;
        float lo = 0.531;
        float hi = 6.63;
        for (int k = 0; k < 11; k++) {
            float y = (lo+hi)*0.5;
            if (vault(vec3(x,y,z))>0.0) { lo=y; } else { hi=y; }
        }
        span = min(span+0.597,lo+0.137);
        float top = hi+0.671+0.397*(1.0-smoothstep(-3.37,-1.83,x));
        span += top-hi-0.671;
        center = vec3(x,top-0.5*span,z);
        extent = vec3(r,span*0.5,r);
        axis = normalize(vec3(tilt,1.0,0.017*(b-0.5)));
        right = normalize(cross(axis,front));
        front = cross(right,axis);
    } else {
        float index = i-110.0;
        float row = floor(index*0.2);
        float lane = index-row*5.0;
        x = (lane-2.0)*2.49+0.771*(a-0.5)+0.471;
        z = 4.317+2.847*row+1.317*(b-0.5);
        float y = 0.171+0.241*c;
        float pitch = -0.17-0.311*b;
        float roll = (a-0.5)*1.73;
        yaw = 0.317+1.87*(c-0.5);
        extent = vec3(0.641+1.241*a,0.261+0.217*b,0.397+0.51*c);
        if (index==0.0) { x=-2.73; z=5.91; yaw=0.71; roll=0.93; pitch=-0.471; }
        if (index==1.0) { x=-2.67; z=3.93; y=0.071; yaw=-0.311; roll=-0.24; pitch=-0.211; extent=vec3(1.791,0.437,0.731); }
        if (index==2.0) { x=0.917; z=3.641; y=0.091; yaw=0.311; roll=0.331; pitch=-0.237; extent=vec3(1.521,0.371,0.631); }
        if (index==3.0) { x=3.117; z=5.261; y=0.157; yaw=-0.53; roll=0.91; pitch=-0.241; extent=vec3(1.97,0.61,0.649); }
        if (index==6.0) { x=-2.931; z=9.314; y=0.171; yaw=0.061; roll=0.51; pitch=-0.437; }
        if (index==7.0) { x=0.137; z=6.91; y=0.217; yaw=0.171; roll=0.139; pitch=-0.197; extent=vec3(2.13,0.481,0.783); }
        if (index==8.0) { x=2.17; z=9.337; yaw=0.157; pitch=-0.291; roll=0.71; }
        if (index>=30.0) {
            float l = index-30.0;
            float band = floor(l*0.1);
            x = (l-10.0*band-4.5)*0.831+0.79*(a-0.41);
            z = 2.739+band*1.111+0.791*c;
            y = 0.141+0.187*b;
            extent = vec3(0.081+0.317*c,0.051+0.17*b,0.107+0.171*a);
            yaw = 4.139*b;
            if (z<4.941 && x< -0.91) { z += 3.191; }
            if (z<4.471 && x>0.31 && x<2.31) { z += 2.671; }
            roll += 0.67;
        }
        center = vec3(x,y,z);
        right = normalize(vec3(cos(yaw),pitch,sin(yaw)));
        front = normalize(cross(right,vec3(-sin(yaw)*roll,1.0,cos(yaw)*roll)));
        axis = cross(front,right);
    }
    if (pixel.x<1.0) { return vec4(center,a); }
    if (pixel.x<2.0) { return vec4(right,extent.x); }
    if (pixel.x<3.0) { return vec4(axis,extent.y); }
    return vec4(front,extent.z);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
