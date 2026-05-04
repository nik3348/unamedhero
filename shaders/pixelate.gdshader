shader_type canvas_item;

// ── Core pixelation ─────────────────────────────────────────────────────────
uniform float pixel_size : hint_range(1.0, 32.0, 0.5) = 4.0;

// ── Color quantization (reduces palette to N bits per channel) ───────────────
uniform bool  quantize_colors = false;
uniform int   color_bits      : hint_range(1, 8) = 3;

// ── Scanlines ────────────────────────────────────────────────────────────────
uniform bool  scanlines         = false;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.20;
uniform float scanline_density  : hint_range(1.0, 8.0) = 2.0;

// ── Vignette ─────────────────────────────────────────────────────────────────
uniform bool  vignette          = true;
uniform float vignette_strength : hint_range(0.0, 1.5) = 0.35;

// ── Subtle CRT barrel distortion ─────────────────────────────────────────────
uniform bool  crt_curve    = false;
uniform float curve_amount : hint_range(0.0, 0.5) = 0.06;

// ── Chromatic aberration ──────────────────────────────────────────────────────
uniform bool  chromatic_aberration = false;
uniform float aberration_strength  : hint_range(0.0, 8.0) = 1.5;

// ── Palette dithering (ordered / Bayer) ──────────────────────────────────────
uniform bool  dithering        = false;
uniform float dither_strength  : hint_range(0.0, 1.0) = 0.08;

// ── Overall brightness / contrast ────────────────────────────────────────────
uniform float brightness : hint_range(-1.0, 1.0) = 0.0;
uniform float contrast   : hint_range(0.0,  3.0) = 1.0;

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

// 4×4 Bayer ordered dither matrix, values in [0,1)
float bayer4(vec2 pos) {
    int x = int(mod(pos.x, 4.0));
    int y = int(mod(pos.y, 4.0));
    int idx = y * 4 + x;
    // Standard 4×4 Bayer threshold matrix (0-15) / 16
    float m[16];
    m[0]  =  0.0 / 16.0;  m[1]  =  8.0 / 16.0;
    m[2]  =  2.0 / 16.0;  m[3]  = 10.0 / 16.0;
    m[4]  = 12.0 / 16.0;  m[5]  =  4.0 / 16.0;
    m[6]  = 14.0 / 16.0;  m[7]  =  6.0 / 16.0;
    m[8]  =  3.0 / 16.0;  m[9]  = 11.0 / 16.0;
    m[10] =  1.0 / 16.0;  m[11] =  9.0 / 16.0;
    m[12] = 15.0 / 16.0;  m[13] =  7.0 / 16.0;
    m[14] = 13.0 / 16.0;  m[15] =  5.0 / 16.0;
    return m[idx];
}

void fragment() {
    vec2 uv = UV;

    // ── 1. Optional CRT barrel distortion ────────────────────────────────────
    if (crt_curve) {
        vec2 c = uv * 2.0 - 1.0;
        float r2 = dot(c, c);
        c *= 1.0 + curve_amount * r2;
        uv = c * 0.5 + 0.5;
        // Hard black outside the curved screen
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
            COLOR = vec4(0.0, 0.0, 0.0, 1.0);
            return;
        }
    }

    // ── 2. Pixel-snap UV to grid ──────────────────────────────────────────────
    vec2 tex_size        = vec2(textureSize(TEXTURE, 0));
    vec2 pixels_per_unit = tex_size / pixel_size;
    // +0.5 → sample from center of each pixel cell
    vec2 snapped_uv = (floor(uv * pixels_per_unit) + 0.5) / pixels_per_unit;

    // ── 3. Sample colour (with optional chromatic aberration) ─────────────────
    vec4 col;
    if (chromatic_aberration) {
        // Shift R/G/B channels slightly in opposite radial directions
        vec2 center      = vec2(0.5);
        vec2 dir         = (snapped_uv - center);
        float strength   = aberration_strength / tex_size.x;

        vec2 uv_r = (floor((snapped_uv + dir * strength) * pixels_per_unit) + 0.5) / pixels_per_unit;
        vec2 uv_b = (floor((snapped_uv - dir * strength) * pixels_per_unit) + 0.5) / pixels_per_unit;

        col.r = texture(TEXTURE, uv_r).r;
        col.g = texture(TEXTURE, snapped_uv).g;
        col.b = texture(TEXTURE, uv_b).b;
        col.a = texture(TEXTURE, snapped_uv).a;
    } else {
        col = texture(TEXTURE, snapped_uv);
    }

    // ── 4. Ordered dither (applied before quantisation) ───────────────────────
    if (dithering) {
        // Pixel coordinate in the *output* pixel grid
        vec2 pix_coord = floor(uv * pixels_per_unit);
        float threshold = bayer4(pix_coord) - 0.5;   // centre around 0
        col.rgb += threshold * dither_strength;
    }

    // ── 5. Colour quantisation (bit-depth reduction) ──────────────────────────
    if (quantize_colors) {
        float levels = pow(2.0, float(color_bits)) - 1.0;
        col.rgb = floor(col.rgb * levels + 0.5) / levels;
    }

    // ── 6. Brightness / contrast ──────────────────────────────────────────────
    col.rgb = (col.rgb - 0.5) * contrast + 0.5 + brightness;

    // ── 7. Scanlines ──────────────────────────────────────────────────────────
    if (scanlines) {
        // Use raw (pre-snap) screen position so lines follow pixels exactly
        float line_y   = floor(uv.y * tex_size.y / scanline_density);
        float scanline  = mod(line_y, 2.0) < 1.0 ? 1.0 : (1.0 - scanline_strength);
        col.rgb        *= scanline;
    }

    // ── 8. Vignette ───────────────────────────────────────────────────────────
    if (vignette) {
        vec2  c   = uv * 2.0 - 1.0;
        float vig = 1.0 - dot(c, c) * vignette_strength;
        vig       = clamp(vig, 0.0, 1.0);
        col.rgb  *= vig;
    }

    COLOR = clamp(col, 0.0, 1.0);
}
