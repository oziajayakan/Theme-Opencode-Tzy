// ===== Live Themes shared helpers (RuneShaderIn / u_rune come from the host prelude) =====
fn lt_mod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }
fn lt_c(r: f32, g: f32, b: f32) -> vec3<f32> { return vec3<f32>(r / 255.0, g / 255.0, b / 255.0); }
fn lt_luma(c: vec3<f32>) -> f32 { return dot(c, vec3<f32>(0.2126, 0.7152, 0.0722)); }

// Size of one wallpaper cell relative to the default 8-point cell (1.0 small, 1.5 medium, 2.0 large).
fn lt_px() -> f32 { return clamp(u_rune.params[2].y, 0.5, 4.0); }

// Deterministic pseudo random in [0, 1) from two numbers.
fn lt_rng(a: f32, b: f32) -> f32 {
  var p = fract(vec3<f32>(
    a * 0.1031 + b * 0.0973 + 0.13,
    b * 0.1031 + a * 0.1933 + 0.71,
    a * 0.1713 + b * 0.0571 + 0.37));
  p += dot(p, p.yzx + vec3<f32>(33.33));
  return fract((p.x + p.y) * p.z);
}

fn lt_rect(p: vec2<f32>, x: f32, y: f32, w: f32, h: f32) -> bool {
  return p.x >= x && p.x < x + w && p.y >= y && p.y < y + h;
}
fn lt_disc(p: vec2<f32>, c: vec2<f32>, r: f32) -> bool {
  let d = p - c;
  return dot(d, d) <= r * r;
}
// Linear radial falloff: 1 at the centre, 0 at radius r.
fn lt_glow(p: vec2<f32>, c: vec2<f32>, r: f32) -> f32 {
  return clamp(1.0 - length(p - c) / max(r, 0.001), 0.0, 1.0);
}
fn lt_seg(p: vec2<f32>, a: vec2<f32>, b: vec2<f32>) -> f32 {
  let ab = b - a;
  let t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
  return length(p - (a + ab * t));
}
fn lt_grad2(q: f32, c0: vec3<f32>, c1: vec3<f32>) -> vec3<f32> {
  return mix(c0, c1, clamp(q, 0.0, 1.0));
}
fn lt_grad3(q: f32, m: f32, c0: vec3<f32>, c1: vec3<f32>, c2: vec3<f32>) -> vec3<f32> {
  if (q < m) { return mix(c0, c1, clamp(q / max(m, 0.0001), 0.0, 1.0)); }
  return mix(c1, c2, clamp((q - m) / max(1.0 - m, 0.0001), 0.0, 1.0));
}

// Pixel-cloud silhouette (Moonlit / Cloud Drift): rows overlap; sh picks shape 0, 1 or 2.
fn lt_cloud_hit(p: vec2<f32>, x: f32, y: f32, w: f32, sh: f32, rh: f32) -> bool {
  let fy = (p.y - y) / rh;
  if (fy < 0.0) { return false; }
  let i = i32(floor(fy));
  var s0 = 0.0;
  var s1 = 0.0;
  if (sh < 0.5) {
    if (i > 3) { return false; }
    s0 = select(select(select(0.0, 0.05, i == 2), 0.20, i == 1), 0.35, i == 0);
    s1 = select(select(select(1.0, 0.95, i == 2), 0.80, i == 1), 0.55, i == 0);
  } else if (sh < 1.5) {
    if (i > 3) { return false; }
    s0 = select(select(select(0.0, 0.05, i == 2), 0.55, i == 1), 0.10, i == 0);
    s1 = select(select(select(1.0, 0.95, i == 2), 0.80, i == 1), 0.30, i == 0);
  } else {
    if (i > 2) { return false; }
    s0 = select(select(0.0, 0.15, i == 1), 0.40, i == 0);
    s1 = select(select(1.0, 0.85, i == 1), 0.60, i == 0);
  }
  return p.x >= x + w * s0 && p.x <= x + w * s1;
}

// Moonlit: crescent moon, drifting pixel clouds, twinkling stars.
fn lt_scene(p: vec2<f32>, R: vec2<f32>, t: f32) -> vec3<f32> {
  let W = R.x;
  let H = R.y;
  let px = lt_px();
  var col = lt_grad3(p.y / H, 0.6, lt_c(5, 10, 34), lt_c(13, 26, 74), lt_c(24, 41, 108));

  // Twinkling stars across the upper sky.
  let star = lt_c(223, 232, 255);
  for (var i = 0; i < 44; i = i + 1) {
    let fi = f32(i);
    let sx = (lt_rng(fi, 1.0) * 0.96 + 0.02) * W;
    let sy = (lt_rng(fi, 2.0) * 0.86 + 0.02) * H;
    let ph = lt_rng(fi, 3.0) * 6.2832;
    let sp = 0.6 + lt_rng(fi, 4.0) * 1.8;
    let tw = max(0.0, sin(t * sp + ph));
    let a = 0.2 + 0.8 * tw * tw;
    let d = abs(p - vec2<f32>(sx, sy));
    if (max(d.x, d.y) < 6.5 * px) {
      col = mix(col, star, a * 0.9);
    }
  }

  // Crescent moon and its halo.
  let mc = vec2<f32>(W * 0.8, H * 0.22);
  let mr = max(8.0, H * 0.1);
  col = mix(col, lt_c(190, 205, 255), lt_glow(p, mc, mr * 3.6) * 0.30);
  let mp = p - mc;
  let inside = dot(mp, mp) <= mr * mr;
  let cut = (mp.x - mr * 0.5) * (mp.x - mr * 0.5) + (mp.y + mr * 0.2) * (mp.y + mr * 0.2) <= (mr * 0.88) * (mr * 0.88);
  if (inside && !cut) {
    col = lt_c(243, 232, 182);
  }

  // Drifting pixel clouds in front of the moon.
  let cc = lt_c(143, 164, 230);
  for (var i = 0; i < 6; i = i + 1) {
    let fi = f32(i);
    let cw = W * (0.09 + lt_rng(fi, 12.0) * 0.12);
    let cy = H * (0.08 + lt_rng(fi, 11.0) * 0.8);
    let sp = 1.2 + lt_rng(fi, 13.0) * 2.4;
    let ca = 0.16 + lt_rng(fi, 14.0) * 0.2;
    let cx = lt_mod(lt_rng(fi, 10.0) * W + t * sp, W + cw * 2.0) - cw;
    let rh = max(3.0, cw / 11.0);
    let sh = fi - 3.0 * floor(fi / 3.0);
    if (lt_cloud_hit(p, cx, cy, cw, sh, rh)) {
      col = mix(col, cc, ca);
    }
  }
  return col;
}

// ===== Live Themes window post-process =====
// u_rune.params layout:
//   [0] = (bg-base r, bg-base g, bg-base b, isDark)
//   [1] = (speed, cellSizePts, backdrop 0..1, clockSeconds fallback)
//   [2] = (smooth 0/1, cellScale, reserved, reserved)
@fragment
fn fs_main(in: RuneShaderIn) -> @location(0) vec4<f32> {
  let ui = rune_sample_srgb(in.uv).rgb;
  let R = u_rune.size;
  let cell = max(4.0, u_rune.params[1].y);
  let speed = u_rune.params[1].x;
  let bd = clamp(u_rune.params[1].z, 0.0, 1.0);
  let smooth = u_rune.params[2].x;
  let bg = vec3<f32>(u_rune.params[0].x, u_rune.params[0].y, u_rune.params[0].z);
  let dark = u_rune.params[0].w;

  // Snap the sample point to a cell centre (or leave it per-pixel in Smooth motion).
  var pos = in.uv * R;
  if (smooth < 0.5) {
    let cols = max(1.0, ceil(R.x / cell));
    let rows = max(1.0, ceil(R.y / cell));
    pos = vec2<f32>(
      (floor(in.uv.x * cols) + 0.5) * R.x / cols,
      (floor(in.uv.y * rows) + 0.5) * R.y / rows);
  }

  let t = u_rune.time * speed;
  var wall = lt_scene(pos, R, t);
  wall = clamp(wall, vec3<f32>(0.0), vec3<f32>(1.0));

  // Theme-aware grading so UI text stays readable over bright or dark scenes.
  if (dark > 0.5) {
    wall = wall / (vec3<f32>(1.0) + vec3<f32>(0.85 * lt_luma(wall)));
  } else {
    // Light themes: lift the scene into a soft pastel so dark UI text keeps its contrast.
    wall = mix(wall, vec3<f32>(1.0), 0.74);
    wall = mix(vec3<f32>(lt_luma(wall)), wall, 0.7);
  }

  // UI-aware compositing:
  //  - bg-base pixels show the wallpaper
  //  - surfaces (panels, cards, sidebar) become translucent per the Backdrop setting
  //  - text, icons, images and accents (any clear colour difference) stay untouched
  let d = max(max(abs(ui.r - bg.r), abs(ui.g - bg.g)), abs(ui.b - bg.b));
  let panelM = smoothstep(0.012, 0.032, d);
  let strongM = smoothstep(0.085, 0.17, d);
  let wallP = wall * (1.0 - 0.5 * bd);
  let under = mix(wall, wallP, panelM);
  let withPanel = mix(under, ui, bd * panelM);
  let outs = mix(withPanel, ui, strongM);
  return vec4<f32>(clamp(outs, vec3<f32>(0.0), vec3<f32>(1.0)), 1.0);
}
