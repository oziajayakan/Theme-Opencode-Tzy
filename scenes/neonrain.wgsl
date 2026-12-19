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

// Neon Rain: a neon city skyline under steady cyber rain.
fn lt_back_pal(i: f32) -> vec3<f32> {
  if (i < 0.5) { return lt_c(193, 59, 154); }
  if (i < 1.5) { return lt_c(59, 158, 193); }
  return lt_c(122, 75, 216);
}
fn lt_front_pal(i: f32) -> vec3<f32> {
  if (i < 0.5) { return lt_c(255, 210, 74); }
  if (i < 1.5) { return lt_c(255, 62, 165); }
  return lt_c(45, 226, 230);
}

fn lt_scene(p: vec2<f32>, R: vec2<f32>, t: f32) -> vec3<f32> {
  let W = R.x;
  let H = R.y;
  let px = lt_px();
  let ground = H * 0.86;
  var col = lt_grad3(p.y / H, 0.7, lt_c(8, 4, 24), lt_c(27, 11, 62), lt_c(58, 16, 82));

  // Pink haze rising off the street.
  col = mix(col, lt_c(255, 60, 160), lt_glow(p, vec2<f32>(W * 0.5, ground), W * 0.6) * 0.16);

  // Back skyline: tall dim towers with faint coloured windows.
  let nb = 16.0;
  let sbw = W / nb;
  let bi = floor(p.x / sbw);
  let bbx = bi * sbw;
  let bbh = H * (0.2 + lt_rng(bi, 190.0) * 0.3);
  if (p.y < ground && p.y >= ground - bbh) {
    col = lt_c(21, 10, 54);
    let ww = 16.0 * px;
    let wh = 17.0 * px;
    let gx = (p.x - bbx) / ww;
    let gy = (p.y - (ground - bbh)) / wh;
    let fx = fract(gx) - 0.5;
    let fy = fract(gy) - 0.5;
    let wx = floor(gx);
    let wy = floor(gy);
    if (abs(fx) < 0.24 && abs(fy) < 0.26) {
      let h1 = lt_rng(wx + bi * 41.0, wy + 3.0);
      if (h1 > 0.62) {
        let ph = lt_rng(wy + 1.0, wx + bi * 13.0) * 6.2832;
        let a = 0.25 + 0.2 * sin(t * 0.5 + ph) * sin(t * 0.5 + ph);
        col = mix(col, lt_back_pal(floor(lt_rng(wy + 5.0, wx + bi * 19.0) * 2.999)), a);
      }
    }
  }

  // Front skyline: dark towers with bright flickering windows and neon signs.
  let nf = 12.0;
  let sfw = W / nf;
  let fi = floor(p.x / sfw);
  let fbx = fi * sfw;
  let fbh = H * (0.1 + lt_rng(fi, 191.0) * 0.24);
  let top = ground - fbh;
  if (p.y < ground && p.y >= top) {
    col = lt_c(10, 4, 32);
    let ww = 15.0 * px;
    let wh = 16.0 * px;
    let gx = (p.x - fbx) / ww;
    let gy = (p.y - top) / wh;
    let fx = fract(gx) - 0.5;
    let fy = fract(gy) - 0.5;
    let wx = floor(gx);
    let wy = floor(gy);
    if (abs(fx) < 0.24 && abs(fy) < 0.26) {
      let h1 = lt_rng(wx + fi * 53.0, wy + 11.0);
      if (h1 > 0.62) {
        let ph = lt_rng(wy + 7.0, wx + fi * 23.0) * 6.2832;
        let a = select(0.1, 0.85, sin(t * 0.9 + ph) > -0.75);
        col = mix(col, lt_front_pal(floor(lt_rng(wy + 9.0, wx + fi * 29.0) * 2.999)), a);
      }
    }
  }

  // Neon roof sign + glow on some front towers.
  if (lt_rng(fi, 192.0) > 0.8) {
    let sidx = floor(lt_rng(fi, 193.0) * 2.999);
    let scol = lt_front_pal(sidx);
    let gcol = select(lt_c(255, 62, 165), lt_c(45, 226, 230), sidx > 1.5);
    let sp = lt_rng(fi, 196.0) * 6.2832;
    let f = select(0.25, 1.0, sin(t * 7.0 + sp) > -0.9);
    let scentre = vec2<f32>(fbx + sfw * 0.5, top - 2.0 * px);
    col = mix(col, gcol, lt_glow(p, scentre, 72.0 * px) * 0.35 * f);
    if (p.y < top && abs(p.y - scentre.y) < 5.5 * px && p.x >= fbx + px && p.x <= fbx + sfw - px) {
      col = mix(col, scol, f);
    }
  }

  // Street: dark asphalt, neon reflections and pink dashes.
  if (p.y >= ground) {
    col = lt_c(11, 4, 32);
    let sgn = lt_rng(fi, 192.0) > 0.8;
    let sidx = floor(lt_rng(fi, 193.0) * 2.999);
    let rcol = select(lt_front_pal(floor(lt_rng(fi, 197.0) * 2.999)), lt_front_pal(sidx), sgn);
    if (abs(p.x - (fbx + sfw * 0.5)) < 10.0 * px) {
      col = mix(col, rcol, 0.20 + 0.08 * sin(t + (p.y - ground) * 0.09 + fi));
    }
    let dt = floor(p.x / (30.0 * px));
    let dr = floor((p.y - ground) / (11.0 * px));
    let dfx = fract(p.x / (30.0 * px)) - 0.5;
    let dfy = fract((p.y - ground) / (11.0 * px)) - 0.5;
    if (abs(dfx) < 0.28 && abs(dfy) < 0.22 && lt_rng(dt + floor(t * 3.0) * 0.37, dr + 5.0) > 0.55) {
      col = mix(col, lt_c(255, 62, 165), 0.24);
    }
  }

  // Slanted neon rain streaks.
  for (var i = 0; i < 70; i = i + 1) {
    let r = f32(i);
    let rx = lt_rng(r, 200.0) * W;
    let o = lt_rng(r, 201.0);
    let rv = 40.0 + lt_rng(r, 202.0) * 40.0;
    let rl = 2.0 + floor(lt_rng(r, 203.0) * 4.0);
    let rcol = select(lt_c(159, 208, 255), lt_c(255, 154, 208), lt_rng(r, 204.0) > 0.85);
    let len = rl * 9.0 * px;
    let hy = lt_mod(o * H + t * rv, H + len + 8.0) - len - 4.0;
    let hx = rx - hy * 0.12;
    let ty = hy - len;
    if (p.y <= hy + 6.0 * px && p.y >= ty - 6.0 * px && abs(p.x - hx) < 30.0 * px) {
      let tx = rx - ty * 0.12;
      if (lt_seg(p, vec2<f32>(hx, hy), vec2<f32>(tx, ty)) < 5.0 * px) {
        let along = clamp((hy - p.y) / len, 0.0, 1.0);
        col = mix(col, rcol, 0.5 * (1.0 - along));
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
