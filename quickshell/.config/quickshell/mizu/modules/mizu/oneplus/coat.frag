// Glass by its reflection alone: a mirror as faint as glass is from straight ahead and stronger at a glance. The room's
// picture is too even to make it look wet, so the lamps a camera would catch are added: on a lens a small white one and
// its wide coloured ghost on the other side, on the flat pane a strip that sweeps across as the phone turns.
void MAIN()
{
    vec3 n = normalize(NORMAL);
    vec3 v = normalize(VIEW_VECTOR);
    vec3 r = reflect(-v, n);
    float glance = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 4.0);
    float back = min(0.55, mix(face, 1.0, glance));
    vec3 colour = mix(tint.rgb, rim.rgb, smoothstep(0.0, 0.30, glance));
    vec3 shine = vec3(0.0);
    if (flat_ > 0.5) {
        float across = fract((r.x + 0.55 * r.y) * 6.0);
        float strip = smoothstep(0.18, 0.30, across) * (1.0 - smoothstep(0.48, 0.52, across));
        back += 0.035 * strip;
        shine = vec3(0.018) * strip;
    } else {
        float lampAt = dot(r, normalize(vec3(-0.34, 0.52, 0.78 * sign(v.z))));
        float ghostAt = dot(r, normalize(vec3(0.30, -0.42, 0.86 * sign(v.z))));
        float lamp = smoothstep(0.990, 0.996, lampAt);
        float ghost = smoothstep(0.90, 0.995, ghostAt);
        shine = vec3(0.95, 1.0, 0.97) * lamp + tint.rgb * ghost * 0.24;
        back = max(back, max(0.85 * lamp, 0.34 * ghost));
    }
    METALNESS = 1.0;
    ROUGHNESS = 0.04;
    EMISSIVE_COLOR = shine;
    BASE_COLOR = solid > 0.5 ? vec4(colour * back, 1.0) : vec4(colour, back);
}
