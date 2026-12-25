// Glass kept readable, shared by dropglass.frag and puffyglass.frag

float light(vec3 c) { return dot(pow(c, vec3(2.2)), vec3(0.2126, 0.7152, 0.0722)); }

// what is seen through the glass, in one of its colours, kept light or dark enough for its words
// (`range`: the least and the most light they can be read on, Shared.glassLight)
vec3 tinted(vec3 c, vec4 tint, vec2 range) {
    c = mix(c, tint.rgb, tint.a);
    float l = light(c);
    if (l > range.y) c *= pow(range.y / l, 1.0 / 2.2);
    float g = pow(l, 1.0 / 2.2), least = pow(range.x, 1.0 / 2.2);
    if (g < least) c = mix(c, vec3(1.0), (least - g) / (1.0 - g));
    return c;
}
