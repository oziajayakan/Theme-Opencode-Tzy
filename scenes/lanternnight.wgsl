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

// Lantern Night: paper lanterns drifting down a river at night.
// Returns rgb with a = 1 where a lantern pixel is hit, a = 0 elsewhere.
fn lt_lantern_px(p: vec2<f32>, lx: f32, ly: f32, su: f32) -> vec4<f32> {
  if (lt_rect(p, lx + su, ly + 1.5 * su, su, 2.0 * su)) {
    return vec4<f32>(lt_c(255, 228, 154), 1.0);
  }
  if (lt_rect(p, lx, ly, 3.0 * su, su) || lt_rect(p, lx, ly + 4.0 * su, 3.0 * su, su)) {
    return vec4<f32>(lt_c(110, 47, 16), 1.0);
  }
  if (lt_rect(p, lx, ly + su, 3.0 * su, 3.0 * su)) {
    return vec4<f32>(lt_c(255, 168, 58), 1.0);
  }
  return vec4<f32>(0.0, 0.0, 0.0, 0.0);
}

fn lt_scene(p: vec2<f32>, R: vec2<f32>, t: f32) -> vec3<f32> {
  let W = R.x;
  let H = R.y;
  let px = lt_px();
  let cell = max(4.0, u_rune.params[1].y);
  let horizon = H * 0.62;
  var col = lt_c(11, 23, 56);

  // Night sky gradient and twinkling stars above the horizon.
  if (p.y < horizon) {
    col = lt_grad3(p.y / horizon, 0.7, lt_c(5, 8, 34), lt_c(26, 39, 96), lt_c(52, 69, 127));
    for (var i = 0; i < 30; i = i + 1) {
      let fi = f32(i);
      let sx = lt_rng(fi, 130.0) * W;
      let sy = lt_rng(fi, 131.0) * horizon * 0.8;
      let ph = lt_rng(fi, 132.0) * 6.2832;
      let tw = sin(t * 1.2 + ph);
      let a = max(0.0, 0.2 + 0.6 * tw * tw);
      let d = abs(p - vec2<f32>(sx, sy));
      if (max(d.x, d.y) < 6.0 * px) {
        col = mix(col, lt_c(223, 230, 255), a);
      }
    }
  }

  // River: shimmering horizontal bands below the horizon.
  if (p.y >= horizon) {
    col = lt_c(11, 23, 56);
    if (lt_mod(floor(p.y / cell), 2.0) < 0.5) {
      col = mix(col, lt_c(22, 41, 94), max(0.0, 0.14 + 0.1 * sin(t + p.y * 0.2)));
    }
  }

  // Blocky skyline with warm lit windows.
  if (p.y < horizon) {
    let N = 10.0;
    let bi = floor(p.x / (W / N));
    let bx = bi * (W / N);
    let bh = H * (0.07 + lt_rng(bi, 140.0) * 0.15);
    if (p.y >= horizon - bh) {
      col = lt_c(7, 11, 36);
      let ww = 17.0 * px;
      let wh = 19.0 * px;
      let tx = (p.x - bx) / ww;
      let ty = (p.y - (horizon - bh)) / wh;
      let fx = fract(tx) - 0.5;
      let fy = fract(ty) - 0.5;
      let wx = floor(tx);
      let wy = floor(ty);
      if (abs(fx) < 0.24 && abs(fy) < 0.26 && lt_rng(wx + bi * 31.0, wy + 7.0) > 0.42) {
        let ph = lt_rng(wx + bi * 17.0, wy + 3.0) * 6.2832;
        let a = 0.35 + 0.45 * max(0.0, sin(t * 0.6 + ph));
        col = mix(col, lt_c(255, 200, 102), a);
      }
    }
  }

  let su = 11.0 * px;
  let lc = lt_c(255, 170, 60);

  // River lanterns drifting along the water with soft reflections.
  for (var i = 0; i < 6; i = i + 1) {
    let fi = f32(i);
    let ly0 = horizon + (H - horizon) * (0.2 + lt_rng(fi, 151.0) * 0.7);
    let sp = 1.5 + lt_rng(fi, 152.0) * 1.5;
    let ph = lt_rng(fi, 153.0) * 6.2832;
    let lx = lt_mod(lt_rng(fi, 150.0) * W + t * sp, W + 12.0) - 6.0;
    let ly = ly0 + sin(t * 0.8 + ph) * su;
    let f = 0.8 + 0.2 * sin(t * 3.0 + ph);
    let along = (p.y - ly - 5.0 * su) / (6.0 * su);
    if (along > 0.0 && along < 1.0) {
      let tx = lx + su + sin(t * 2.0 + (p.y - ly) + ph) * 0.8 * px;
      if (abs(p.x - tx) < 5.5 * px) {
        col = mix(col, lc, 0.3 * (1.0 - along));
      }
    }
    col = mix(col, lc, lt_glow(p, vec2<f32>(lx + 1.5 * su, ly + 2.0 * su), 7.0 * su) * 0.38 * f);
    let lp = lt_lantern_px(p, lx, ly, su);
    if (lp.a > 0.5) {
      col = lp.rgb;
    }
  }

  // Sky lanterns rising slowly until they leave the sky.
  for (var i = 0; i < 5; i = i + 1) {
    let fi = f32(i);
    let sp = 0.7 + lt_rng(fi, 162.0) * 0.5;
    let ph = lt_rng(fi, 163.0) * 6.2832;
    let ly = lt_mod(lt_rng(fi, 161.0) * H - t * sp * 1.2, H * 1.2) - H * 0.1;
    let lx = lt_rng(fi, 160.0) * W + sin(t * 0.5 + ph) * 5.0 * su;
    if (ly < horizon - 6.0 * px) {
      let f = 0.8 + 0.2 * sin(t * 3.0 + ph);
      col = mix(col, lc, lt_glow(p, vec2<f32>(lx + 1.5 * su, ly + 2.0 * su), 7.0 * su) * 0.38 * f);
      let lp = lt_lantern_px(p, lx, ly, su);
      if (lp.a > 0.5) {
        col = lp.rgb;
      }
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
