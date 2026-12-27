#include <metal_stdlib>
using namespace metal;

// Match src/canvas.rs exactly. A float4 aligned to 16 bytes would pad the array.
struct Stroke {
    packed_float4 ends;
    float radius;
    float glow;
    uchar4 rgba;
};
static_assert(sizeof(Stroke) == 28, "Stroke ABI");

struct Vertex {
    float4 position [[position]];
    float2 local;
    float3 shape [[flat]];
    half3 rgb [[flat]];
};

vertex Vertex luminous(uint corner [[vertex_id]], uint index [[instance_id]],
                       const device Stroke *strokes [[buffer(0)]],
                       constant float4 &view [[buffer(1)]]) {
    Stroke stroke = strokes[index];
    float4 ends = stroke.ends;
    float2 delta = ends.zw - ends.xy;
    float len = length(delta);
    float2 tangent = len > .0001f ? delta / len : float2(1, 0);
    float2 normal(-tangent.y, tangent.x);
    float margin = max(abs(stroke.radius) + .7f, stroke.glow);
    float2 local((corner & 1) ? len + margin : -margin, (corner & 2) ? margin : -margin);
    float2 pixel = ends.xy + tangent * local.x + normal * local.y;
    Vertex v;
    v.position = float4(pixel * view.xy + float2(-1, 1), 0, 1);
    v.shape = float3(len, stroke.radius, 1.f / max(.01f, stroke.glow));
    v.local = local;
    v.rgb = half3(float3(stroke.rgba.rgb) * (view.z / 255.f));
    return v;
}

fragment half4 illuminate(Vertex v [[stage_in]]) {
    float2 d = v.local;
    d.x -= clamp(d.x, 0.f, v.shape.x);
    float dist = length(d);
    float radius = v.shape.y;
    float body = saturate(.5f + radius - dist) - saturate(.5f - radius - dist);
    float falloff = saturate(1.f - dist * v.shape.z);
    float halo = falloff * falloff;
    float light = radius < 0 ? halo : max(body, .26f * halo * halo);
    return half4(v.rgb * half(light), 1);
}
