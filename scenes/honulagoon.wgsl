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

// Honu Lagoon: a sea turtle swimming across a lagoon, light rays, fish and bubbles.
fn lt_scene(p: vec2<f32>, R: vec2<f32>, t: f32) -> vec3<f32> {
  let W = R.x;
  let H = R.y;
  let px = lt_px();
  var col = lt_grad3(p.y / H, 0.6, lt_c(10, 85, 192), lt_c(19, 142, 224), lt_c(23, 180, 234));

  // Slanted light rays fanning down through the water.
  for (var k = 0; k < 5; k = k + 1) {
    let fk = f32(k);
    let base = W * (fk / 4.2) - W * 0.1 + sin(t * 0.3 + fk) * 5.0;
    let wd = W * 0.05 + f32(k % 2) * 3.0;
    let rx = base + p.y * 0.45;
    if (p.y < H * 0.85 && p.x >= rx && p.x < rx + wd) {
      let a = (0.05 + 0.04 * sin(t * 0.7 + fk * 2.0)) * (1.0 - p.y / H);
      col = mix(col, lt_c(255, 255, 255), max(0.0, a));
    }
  }

  // Fish darting leftwards.
  for (var i = 0; i < 6; i = i + 1) {
    let fi = f32(i);
    let fy0 = H * (0.2 + lt_rng(fi, 41.0) * 0.45);
    let sp = 3.0 + lt_rng(fi, 42.0) * 3.0;
    let ph = lt_rng(fi, 43.0) * 6.2832;
    let fx = W - lt_mod(lt_rng(fi, 40.0) * W + t * sp, W + 10.0) + 4.0;
    let fy = fy0 + sin(t + ph) * 2.0;
    let fc = select(lt_c(243, 240, 106), lt_c(255, 178, 61), lt_rng(fi, 44.0) > 0.5);
    let hh = 6.0 * px;
    let dy = abs(p.y - fy);
    if (p.x >= fx && p.x < fx + 15.0 * px && dy <= hh) {
      col = fc;
    } else if (p.x >= fx + 15.0 * px && p.x < fx + 21.0 * px && dy >= hh * 0.4 && dy <= hh * 2.0) {
      col = fc;
    }
  }

  // Sandy floor with speckles.
  let sandY = H - H * 0.09;
  if (p.y >= sandY) {
    col = lt_c(217, 196, 138);
    if (lt_rng(floor(p.x / (13.0 * px)), floor(p.y / (5.0 * px))) > 0.72) {
      col = lt_c(185, 165, 109);
    }
  }

  // Seaweed swaying up from the sand.
  for (var i = 0; i < 9; i = i + 1) {
    let fi = f32(i);
    let wx = (fi + 0.25 + lt_rng(fi, 50.0) * 0.5) / 9.0 * W;
    let wh = H * (0.08 + lt_rng(fi, 51.0) * 0.12);
    let ph = lt_rng(fi, 52.0) * 6.2832;
    if (p.y < sandY && p.y > sandY - wh) {
      let hgt = sandY - p.y;
      let bx = wx + sin(t * 1.3 + hgt * 0.045 + ph) * 4.0 * px;
      if (abs(p.x - bx) < 3.5 * px) {
        let seg = i32(floor(hgt / (10.0 * px)));
        col = select(lt_c(31, 154, 85), lt_c(66, 199, 111), (seg % 4) == 3);
      }
    }
  }

  // Bubbles rising from the sand.
  for (var i = 0; i < 18; i = i + 1) {
    let fi = f32(i);
    let q = lt_mod(lt_rng(fi, 60.0) + t * (0.05 + lt_rng(fi, 61.0) * 0.08), 1.0);
    let bx = lt_rng(fi, 62.0) * W + sin(t + lt_rng(fi, 63.0) * 6.2832) * 2.0 * px;
    let by = sandY - q * sandY;
    let d = abs(p - vec2<f32>(bx, by));
    if (max(d.x, d.y) < 6.0 * px) {
      col = mix(col, lt_c(232, 251, 255), 0.8 * (1.0 - q * 0.6));
    }
  }

  // Honu the sea turtle crossing the lagoon.
  let s = 10.0 * px;
  let span = W + 40.0;
  let tx = lt_mod(t * 4.0, span) - 20.0;
  let ty = H * 0.42 + sin(t * 0.6) * 5.0 * px;
  let fl = sin(t * 2.4) * 2.0 * s;
  col = mix(col, lt_c(255, 255, 255), lt_glow(p, vec2<f32>(tx, ty), 14.0 * s) * 0.08);
  let dp = p - vec2<f32>(tx, ty);
  let dn = (dp.x / (7.0 * s)) * (dp.x / (7.0 * s)) + (dp.y / (4.0 * s)) * (dp.y / (4.0 * s));
  if (dn <= 1.0) {
    if (dn < 0.45) {
      let stripe = lt_mod(floor((dp.x + dp.y) / (1.6 * s)), 3.0) < 0.5;
      col = select(lt_c(111, 208, 138), lt_c(47, 138, 80), stripe);
    } else {
      col = lt_c(44, 125, 74);
    }
  }
  let hc = vec2<f32>(tx + 8.5 * s, ty - 0.5 * s);
  if (lt_disc(p, hc, 2.0 * s)) {
    col = lt_c(165, 222, 140);
    let ed = abs(p - vec2<f32>(tx + 9.5 * s, ty - 1.0 * s));
    if (max(ed.x, ed.y) < 5.0 * px) {
      col = lt_c(16, 51, 31);
    }
  }
  let fin = lt_c(143, 207, 134);
  let ft = 0.9 * s;
  if (lt_seg(p, vec2<f32>(tx + 2.0 * s, ty + 3.0 * s), vec2<f32>(tx + 6.0 * s, ty + 6.0 * s + fl)) <= ft) { col = fin; }
  if (lt_seg(p, vec2<f32>(tx + 3.0 * s, ty + 3.0 * s), vec2<f32>(tx + 7.0 * s, ty + 6.0 * s + fl)) <= ft) { col = fin; }
  if (lt_seg(p, vec2<f32>(tx - 5.0 * s, ty + 3.0 * s), vec2<f32>(tx - 8.0 * s, ty + 5.0 * s - fl * 0.5)) <= ft) { col = fin; }
  if (lt_seg(p, vec2<f32>(tx - 7.0 * s, ty), vec2<f32>(tx - 10.0 * s, ty + s)) <= ft) { col = fin; }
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
