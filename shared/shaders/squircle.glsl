// The outline of a box with squircle corners, shared by squircle.frag and puffyglass.frag. Both have
// what it reads in their uniforms: size, radii, power, edge, flare, hollow.

// How far a point in a corner is from its curve, px (negative inside): `q` is where it lies from the
// curve's centre, `r` the corner's size. A superellipse: power 2 is a circle's arc, more is squarer
float corner(vec2 q, float r) {
    vec2 a = q / r;
    float m = max(a.x, a.y);
    vec2 b = a / m, e = pow(b, vec2(power - 1.0));
    float s = dot(e, b), k = pow(s, 1.0 / power);
    return (m * k - 1.0) * r / length(e * k / s);
}

// `p` (px from the box's top left) from the corner nearest to it: how far in from that corner's two
// sides, and the corner's size, px
vec3 nearest(vec2 p) {
    // a side on the screen's edge runs on past it: the shape goes off the screen, it doesn't end there
    vec2 lo = min(edge, 0.0) * 4096.0, hi = size + max(edge, 0.0) * 4096.0;
    vec2 c = p - (lo + hi) * 0.5;
    float r = c.x < 0.0 ? (c.y < 0.0 ? radii.x : radii.w) : (c.y < 0.0 ? radii.y : radii.z);
    return vec3((hi - lo) * 0.5 - abs(c), clamp(r, 0.0, min(size.x, size.y) * 0.5));
}

// how far in `p` is from the screen's edge the box sits on, px
float fromEdge(vec2 p) { return dot(max(edge, 0.0), size - p) + dot(max(-edge, 0.0), p); }

// How far `p` is from the outline, px (negative inside)
float outline(vec2 p) {
    vec3 n = nearest(p);
    vec2 q = n.z - n.xy;
    float d = min(q.x, q.y) <= 0.0 || n.z <= 0.0 ? -min(n.x, n.y) : corner(q, n.z);

    // on the screen's edge its two sides curve out along it: `a` px in from the edge, `b` px out from
    // the nearer side
    float a = fromEdge(p);
    if (flare > 0.5 && a < flare) {
        vec2 along = abs(edge.yx);
        float u = dot(p, along), b = max(-u, u - dot(size, along));
        d = max(b < flare ? -corner(flare - vec2(a, b), flare) : a, a - dot(size, abs(edge)));
    }
    return hollow > 0.5 ? -d : d;
}
