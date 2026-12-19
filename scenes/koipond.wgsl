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

// Koi Pond: koi drifting between lily pads, rings on the water.
fn lt_koi_pos(tau: f32, cx: f32, cy: f32, ax: f32, ay: f32, w1: f32, w2: f32, ph: f32, R: vec2<f32>) -> vec2<f32> {
  return vec2<f32>(R.x * (cx + ax * sin(tau * w1 + ph)), R.y * (cy + ay * sin(tau * w2 + ph * 1.7)));
}

fn lt_scene(p: vec2<f32>, R: vec2<f32>, t: f32) -> vec3<f32> {
  let W = R.x;
  let H = R.y;
  let px = lt_px();
  var col = lt_grad2(p.y / H, lt_c(26, 138, 124), lt_c(15, 100, 96));

  // Glittering specks on the water.
  for (var i = 0; i < 40; i = i + 1) {
    let fi = f32(i);
    let gx = lt_rng(fi, 90.0) * W;
    let gy = lt_rng(fi, 91.0) * H;
    let a = 0.08 + 0.1 * max(0.0, sin(t * 1.3 + lt_rng(fi, 92.0) * 6.2832));
    let d = abs(p - vec2<f32>(gx, gy));
    if (max(d.x, d.y) < 6.0 * px) {
      col = mix(col, lt_c(143, 240, 220), a);
    }
  }

  // Three koi, each a 13-segment trail swimming a lazy Lissajous loop.
  let kc = 10.4 * px;
  for (var k = 0; k < 3; k = k + 1) {
    var cx = 0.35;
    var cy = 0.45;
    var ax = 0.30;
    var ay = 0.25;
    var w1 = 0.23;
    var w2 = 0.31;
    var ph = 0.0;
    var c1 = lt_c(242, 121, 46);
    var c2 = lt_c(255, 240, 216);
    if (k == 1) {
      cx = 0.65; cy = 0.55; ax = 0.28; ay = 0.30; w1 = 0.19; w2 = 0.27; ph = 2.0;
      c1 = lt_c(255, 255, 255); c2 = lt_c(232, 54, 47);
    } else if (k == 2) {
      cx = 0.50; cy = 0.50; ax = 0.40; ay = 0.20; w1 = 0.15; w2 = 0.36; ph = 4.0;
      c1 = lt_c(245, 192, 50); c2 = lt_c(242, 121, 46);
    }
    if (abs(p.x - W * cx) < W * ax + 60.0 * px && abs(p.y - H * cy) < H * ay + 60.0 * px) {
      for (var j = 0; j < 13; j = j + 1) {
        let i = 12 - j;
        let fi = f32(i);
        let tau = t * 1.1 - fi * 0.3;
        let pos = lt_koi_pos(tau, cx, cy, ax, ay, w1, w2, ph, R);
        var ru = 2.4;
        if (i > 0 && i < 5) {
          ru = 2.9 - fi * 0.1;
        } else if (i >= 5) {
          ru = 2.4 - (fi - 4.0) * 0.27;
        }
        let r = max(1.0, ru * kc + 3.0 * px);
        let ddx = p.x - pos.x;
        let ddy = p.y - pos.y;
        let dd = ddx * ddx + ddy * ddy;
        if (dd <= r * r) {
          col = select(c1, c2, (i % 3) == 1);
        } else {
          let sdy = ddy - 2.0 * px;
          if (ddx * ddx + sdy * sdy <= r * r) {
            col = mix(col, lt_c(4, 48, 44), 0.3);
          }
        }
        if (i == 12) {
          let prev = lt_koi_pos(tau - 0.05, cx, cy, ax, ay, w1, w2, ph, R);
          let nv = prev - pos;
          let nl = max(length(nv), 0.001);
          let nperp = vec2<f32>(-nv.y, nv.x) / nl;
          let fo = 1.6 * 10.4 * px;
          if (lt_disc(p, pos + nperp * fo, 5.5 * px) || lt_disc(p, pos - nperp * fo, 5.5 * px)) {
            col = c1;
          }
        }
      }
    }
  }

  // Expanding water rings.
  for (var i = 0; i < 4; i = i + 1) {
    let fi = f32(i);
    let q = lt_mod(t + fi * 2.1, 8.0) / 8.0;
    let rx = q * 126.0 * px;
    let ry = rx * 0.6;
    if (rx > 8.0 * px && q < 0.98) {
      let rcx = lt_rng(fi, 100.0) * W;
      let rcy = lt_rng(fi, 101.0) * H;
      let dx = (p.x - rcx) / rx;
      let dy = (p.y - rcy) / ry;
      let dn = sqrt(dx * dx + dy * dy);
      if (abs(dn - 1.0) * ry < 5.0 * px) {
        col = mix(col, lt_c(198, 255, 240), (1.0 - q) * 0.55);
      }
    }
  }

  // Lily pads, a few carrying pink blossoms.
  for (var i = 0; i < 7; i = i + 1) {
    let fi = f32(i);
    let pa = lt_rng(fi, 112.0) * 6.2832;
    let bx = lt_rng(fi, 110.0) * W + sin(t * 0.4 + pa) * 7.0 * px;
    let by = lt_rng(fi, 111.0) * H + cos(t * 0.35 + pa) * 5.0 * px;
    let pr = (2.5 + lt_rng(fi, 113.0) * 3.0) * 12.5 * px;
    let d = p - vec2<f32>(bx, by);
    let dd = dot(d, d);
    if (dd <= pr * pr) {
      col = lt_c(63, 160, 78);
      if (dd <= pr * pr * 0.36) {
        col = lt_c(88, 187, 98);
      }
      let edge = vec2<f32>(bx, by) + vec2<f32>(cos(pa), sin(pa)) * pr;
      if (lt_seg(p, vec2<f32>(bx, by), edge) <= 2.4 * px) {
        col = lt_c(18, 105, 95);
      }
      if (lt_rng(fi, 115.0) > 0.6 && lt_disc(p, vec2<f32>(bx, by), 1.2 * 12.5 * px)) {
        col = lt_c(255, 143, 184);
        let fd = abs(p - vec2<f32>(bx, by));
        if (max(fd.x, fd.y) < 5.0 * px) {
          col = lt_c(255, 243, 160);
        }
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
