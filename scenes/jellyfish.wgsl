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

// Jellyfish: glowing dotted jellyfish pulsing in the deep blue.
fn lt_scene(p: vec2<f32>, R: vec2<f32>, t: f32) -> vec3<f32> {
  let W = R.x;
  let H = R.y;
  let px = lt_px();
  let cell = max(4.0, u_rune.params[1].y);
  var col = lt_grad2(p.y / H, lt_c(4, 10, 40), lt_c(11, 34, 96));

  // Drifting plankton motes.
  let plank = lt_c(159, 196, 255);
  for (var i = 0; i < 40; i = i + 1) {
    let fi = f32(i);
    let pv = 0.1 + lt_rng(fi, 121.0) * 0.5;
    let pp = lt_rng(fi, 122.0) * 6.2832;
    let sx = lt_rng(fi, 120.0) * W + sin(t * 0.5 + pp) * 2.0 * px;
    let sy = lt_mod(lt_rng(fi, 123.0) * H - t * pv * 12.0 * px, H);
    let sn = sin(t + pp);
    let a = 0.15 + 0.25 * sn * sn;
    let d = abs(p - vec2<f32>(sx, sy));
    if (max(d.x, d.y) < 5.5 * px) {
      col = mix(col, plank, a);
    }
  }

  // Checkerboard parity for the dotted bell dither.
  let par = (i32(floor(p.x / cell)) + i32(floor(p.y / cell))) & 1;

  // Four jellyfish (x, y, radius units, colour, bob speed, phase).
  let sc = 12.0 * px;
  for (var k = 0; k < 4; k = k + 1) {
    var jx = 0.8;
    var jy = 0.55;
    var jr = 9.0;
    var jv = 0.6;
    var jp = 0.0;
    var jc = lt_c(224, 138, 107);
    if (k == 1) {
      jx = 0.12; jy = 0.85; jr = 6.0; jv = 0.9; jp = 2.0;
      jc = lt_c(150, 170, 255);
    } else if (k == 2) {
      jx = 0.5; jy = 0.3; jr = 5.0; jv = 0.7; jp = 4.0;
      jc = lt_c(120, 230, 230);
    } else if (k == 3) {
      jx = 0.3; jy = 0.6; jr = 4.0; jv = 1.0; jp = 1.0;
      jc = lt_c(210, 150, 255);
    }
    let pulse = sin(t * 1.5 * jv + jp);
    let jrad = jr * sc * (1.0 + 0.13 * pulse);
    let cx = W * jx + sin(t * 0.3 + jp) * 4.0 * sc;
    let cy = lt_mod(H * jy - t * 1.6 * jv * sc - pulse * 2.0 * sc + H * 0.2, H * 1.5) - H * 0.25;

    // Soft glow around the bell.
    col = mix(col, jc, lt_glow(p, vec2<f32>(cx, cy), jrad * 2.8) * 0.22);

    let dx = p.x - cx;
    let dy = p.y - cy;

    // Dotted dome (upper half of the ellipse).
    if (dy <= 0.0 && dx * dx + dy * dy * 1.4 <= jrad * jrad) {
      let a = select(select(0.75, 0.95, dy > -2.0 * px), 0.35, par == 1);
      col = mix(col, jc, a);
    }

    // Tentacles: pick the nearest strand instead of looping over all of them.
    let span = jrad * 1.6;
    let q = (p.x - (cx - jrad * 0.8)) / max(span, 0.001);
    if (q >= 0.0 && q <= 1.0 && dy > 0.0) {
      let nt = max(2.0, floor(jrad / 1.6 + 0.5));
      let kk = floor(q * (nt - 1.0) + 0.5);
      let tx = cx - jrad * 0.8 + (kk / (nt - 1.0)) * span;
      let len = max(8.0, floor(jrad * 1.8 + lt_mod(kk, 3.0) * 2.0));
      if (dy <= len) {
        let wave = tx + sin(t * 2.0 * jv + dy * 0.45 + kk) * (2.0 + dy * 0.16) * px;
        if (abs(p.x - wave) < 6.0 * px) {
          col = mix(col, jc, (1.0 - dy / len) * 0.7);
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
