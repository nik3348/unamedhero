shader_type spatial;

// Base color
uniform vec4 albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D texture_albedo : source_color, filter_nearest, hint_default_white;
uniform bool use_texture = false;

// Cel shading bands
uniform float shade_levels : hint_range(2.0, 8.0, 1.0) = 3.0;
uniform float shade_smoothness : hint_range(0.0, 0.2, 0.01) = 0.02;

// Shadow tint (applied in dark areas)
uniform vec4 shadow_color : source_color = vec4(0.15, 0.10, 0.25, 1.0);
uniform float shadow_mix : hint_range(0.0, 1.0) = 0.6;

// Rim light (edge glow effect)
uniform bool use_rim = true;
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rim_width : hint_range(0.0, 1.0) = 0.25;
uniform float rim_smoothness : hint_range(0.0, 0.3) = 0.05;

// Specular highlight
uniform bool use_specular = true;
uniform vec4 specular_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float specular_size : hint_range(0.0, 1.0) = 0.12;
uniform float specular_smoothness : hint_range(0.0, 0.2) = 0.02;

// Outline thickness (world-space normals offset trick — applied in vertex)
uniform float outline_thickness : hint_range(0.0, 0.05) = 0.0;

varying vec3 v_world_normal;
varying vec3 v_view_dir;

void vertex() {
    v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

    // Soft outline via normal-offset expansion (visible when thickness > 0)
    if (outline_thickness > 0.0) {
        VERTEX += NORMAL * outline_thickness;
    }
}

void fragment() {
    vec4 base_color = albedo;
    if (use_texture) {
        base_color *= texture(texture_albedo, UV);
    }

    ALBEDO = base_color.rgb;
    ALPHA  = base_color.a;

    // Disable built-in PBR — we handle lighting in light()
    ROUGHNESS = 1.0;
    METALLIC  = 0.0;
    SPECULAR  = 0.0;
}

void light() {
    // ── Diffuse cel bands ─────────────────────────────────────────────────
    float NdotL = dot(NORMAL, LIGHT);

    // Remap [-1, 1] → [0, 1]
    float light01 = NdotL * 0.5 + 0.5;

    // Quantise into hard steps with a tiny smooth edge to avoid aliasing
    float stepped = floor(light01 * shade_levels + shade_smoothness) / shade_levels;
    stepped = clamp(stepped, 0.0, 1.0);

    // Mix between shadow tint and full albedo based on light step
    vec3 diffuse = mix(
        ALBEDO * shadow_color.rgb * shadow_mix,
        ALBEDO,
        stepped
    );

    DIFFUSE_LIGHT += diffuse * LIGHT_COLOR * ATTENUATION;

    // ── Specular highlight ────────────────────────────────────────────────
    if (use_specular) {
        vec3 H     = normalize(VIEW + LIGHT);
        float NdotH = dot(NORMAL, H);

        float spec_raw  = smoothstep(
            1.0 - specular_size - specular_smoothness,
            1.0 - specular_size + specular_smoothness,
            NdotH
        );
        // Only show specular in lit regions
        float spec = spec_raw * step(0.0, NdotL);

        SPECULAR_LIGHT += specular_color.rgb * spec * LIGHT_COLOR * ATTENUATION;
    }

    // ── Rim light ─────────────────────────────────────────────────────────
    if (use_rim) {
        float rim_raw = 1.0 - dot(NORMAL, VIEW);
        float rim = smoothstep(
            1.0 - rim_width - rim_smoothness,
            1.0 - rim_width + rim_smoothness,
            rim_raw
        );
        // Only on lit side
        rim *= step(0.0, NdotL);

        SPECULAR_LIGHT += rim_color.rgb * rim * LIGHT_COLOR * ATTENUATION * 0.5;
    }
}
