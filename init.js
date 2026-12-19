// Live Themes — nine live "cell by cell" pixel wallpapers for OpenCode Desktop (Rune).
// Port of the opencode-live-themes scenes to a native window shader plugin.
const plugin = require("@opencode/plugin");
const ui = require("@opencode/ui");

const SCENES = [
  { id: "moonlit", name: "Moonlit", desc: "Crescent moon, drifting pixel clouds, twinkling stars", accent: "#9fb4ff", grad: ["#050a22", "#0d1a4a", "#18296c"] },
  { id: "clawd", name: "Clawd", desc: "A turning orange spark, drifting embers, Clawd on patrol", accent: "#ef7b45", grad: ["#0f0807", "#22100b"] },
  { id: "clouddrift", name: "Cloud Drift", desc: "White clouds over a bright sky, birds gliding by", accent: "#bfe3ff", grad: ["#3f8fe6", "#bfe2fc"] },
  { id: "honulagoon", name: "Honu Lagoon", desc: "A sea turtle swimming across a lagoon, light rays and bubbles", accent: "#6fd6ff", grad: ["#0a55c0", "#138ee0", "#17b4ea"] },
  { id: "koipond", name: "Koi Pond", desc: "Koi drifting in a pond between lily pads, rings on the water", accent: "#ffb86b", grad: ["#1a8a7c", "#0f6460"] },
  { id: "jellyfish", name: "Jellyfish", desc: "Glowing dotted jellyfish pulsing in the deep blue", accent: "#f09a78", grad: ["#040a28", "#0b2260"] },
  { id: "lanternnight", name: "Lantern Night", desc: "Paper lanterns drifting down a river at night", accent: "#ffb347", grad: ["#050822", "#1a2760", "#34457f", "#0b1738"] },
  { id: "fireflies", name: "Fireflies", desc: "Fireflies blinking over swaying grass at dusk", accent: "#d4ff5c", grad: ["#020a07", "#05221a", "#0a3a24"] },
  { id: "neonrain", name: "Neon Rain", desc: "A neon city skyline under steady cyber rain", accent: "#ff4fa8", grad: ["#080418", "#1b0b3e", "#3a1052", "#0b0420"] },
];
const BY_ID = {};
for (const sc of SCENES) BY_ID[sc.id] = sc;

const SIZES = { small: 8, medium: 12, large: 16 };
const DEFAULTS = { scene: "moonlit", speed: 2, size: "small", backdrop: 40, motion: "cell", on: true, pauseOnReducedMotion: false };
const SHADER_ORDER = 60;

function clampNum(v, lo, hi, fallback) {
  const n = Number(v);
  if (!isFinite(n)) return fallback;
  return Math.min(hi, Math.max(lo, n));
}

function normalize(raw) {
  const s = Object.assign({}, DEFAULTS, raw && typeof raw === "object" ? raw : {});
  if (!BY_ID[s.scene]) s.scene = DEFAULTS.scene;
  if (!SIZES[s.size]) s.size = DEFAULTS.size;
  s.speed = clampNum(s.speed, 0.25, 4, DEFAULTS.speed);
  s.backdrop = Math.round(clampNum(s.backdrop, 0, 90, DEFAULTS.backdrop));
  if (s.motion !== "smooth") s.motion = "cell";
  s.on = s.on !== false;
  // Off by default: Windows "Show animations" being off (a common performance tweak)
  // must not silently freeze the wallpapers. Opt in to pause when Reduce motion is on.
  s.pauseOnReducedMotion = s.pauseOnReducedMotion === true;
  return s;
}

function sceneOf(id) {
  return BY_ID[id] || SCENES[0];
}

function hexToRgb(hex) {
  const m = /^#?([0-9a-fA-F]{6})/.exec(String(hex || ""));
  if (!m) return null;
  const n = parseInt(m[1], 16);
  return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
}

module.exports = plugin.defineWindow((ctx) => {
  const Store = ctx.GetService("Store");
  const Shaders = ctx.GetService("Shaders");
  const Theme = ctx.GetService("Theme");
  const Toast = ctx.GetService("Toast");
  const Layout = ctx.GetService("Layout");
  const App = ctx.GetService("App");

  const settings = Store.Value("settings", DEFAULTS);
  const revision = ctx.CreateSignal();
  const shaderIds = {};
  const warned = {};
  let uniformId = null;
  let active = null; // { scene, clock, shaderId, contribution }
  let preview = null; // transient Backdrop value while dragging the slider (0..90)

  function read() {
    return normalize(settings.Get());
  }

  function themeInfo() {
    let dark = true;
    try {
      dark = !!Theme.IsDark();
    } catch (e) {}
    let rgb = dark ? [22 / 255, 22 / 255, 22 / 255] : [1, 1, 1];
    try {
      const parsed = hexToRgb(Theme.Resolve("bg-base"));
      if (parsed) rgb = parsed;
    } catch (e) {}
    return { rgb: rgb, dark: dark ? 1 : 0 };
  }

  // u_rune.params layout (see scenes/common_tail.wgsl):
  //   [0] bg r,g,b, isDark | [1] speed, cell, backdrop01, 0 | [2] smooth01, cellScale, 0, 0
  function uniformsFor(s, theme, backdropValue) {
    const cell = SIZES[s.size] || 8;
    const bd = clampNum(backdropValue, 0, 90, DEFAULTS.backdrop) / 100;
    return [
      theme.rgb[0], theme.rgb[1], theme.rgb[2], theme.dark,
      s.speed * 0.5, cell, bd, 0,
      s.motion === "smooth" ? 1 : 0, cell / 8, 0, 0,
    ];
  }

  function reducedMotion() {
    try {
      return !!App.ReducedMotion();
    } catch (e) {
      return false;
    }
  }

  function pushUniforms(values) {
    try {
      if (uniformId == null) {
        uniformId = Shaders.Uniforms(values);
        return uniformId != null;
      }
      return Shaders.SetUniforms(uniformId, values, 0) !== false;
    } catch (e) {
      return false;
    }
  }

  function shaderFor(sceneId) {
    if (!(sceneId in shaderIds)) {
      let id = null;
      try {
        id = Shaders.Load("scenes/" + sceneId + ".wgsl");
      } catch (e) {
        id = null;
      }
      shaderIds[sceneId] = id || null;
    }
    return shaderIds[sceneId];
  }

  function withdraw() {
    if (active && active.contribution) {
      try {
        active.contribution.Withdraw();
      } catch (e) {}
    }
    active = null;
  }

  function failToast(sceneId, detail) {
    if (warned[sceneId]) return;
    warned[sceneId] = true;
    try {
      Toast.Error("Live Themes: " + sceneOf(sceneId).name + " could not start", detail);
    } catch (e) {}
  }

  function watchStatus(sceneId, shaderId) {
    let tries = 0;
    function check() {
      if (!active || active.scene !== sceneId || active.shaderId !== shaderId) return;
      let st = "missing";
      try {
        st = Shaders.Status(shaderId);
      } catch (e) {}
      if (st === "pending" && tries < 16) {
        tries += 1;
        task.delay(0.25, check);
        return;
      }
      if (st === "failed") {
        failToast(sceneId, "The wallpaper shader failed to compile on this GPU.");
      }
      revision.Fire();
    }
    task.delay(0.3, check);
  }

  function apply() {
    const s = read();
    const values = uniformsFor(s, themeInfo(), preview == null ? s.backdrop : preview);
    if (!s.on) {
      withdraw();
      return;
    }
    const clock = !(s.pauseOnReducedMotion && reducedMotion());
    if (active && active.scene === s.scene && active.clock === clock && shaderIds[s.scene]) {
      pushUniforms(values);
      return;
    }
    withdraw();
    const sid = shaderFor(s.scene);
    if (!sid) {
      failToast(s.scene, "The wallpaper shader file is missing.");
      return;
    }
    if (!pushUniforms(values)) return;
    let contribution = null;
    try {
      contribution = Shaders.SetWindowShader("window", {
        shader: sid,
        uniformId: uniformId,
        clock: clock,
        order: SHADER_ORDER,
      });
    } catch (e) {
      failToast(s.scene, String(e && e.message ? e.message : e));
      return;
    }
    active = { scene: s.scene, clock: clock, shaderId: sid, contribution: contribution };
    watchStatus(s.scene, sid);
  }

  function previewBackdrop(value) {
    preview = value;
    const s = read();
    if (!s.on || !active) return;
    pushUniforms(uniformsFor(s, themeInfo(), value));
  }

  function commit(patch) {
    const next = Object.assign({}, read(), patch);
    preview = null;
    settings.Set(next);
    apply();
    revision.Fire();
  }

  function announce(title, description) {
    try {
      Toast.Info(title, description);
    } catch (e) {}
  }

  function turnOn(on) {
    const s = read();
    commit({ on: !!on });
    if (on) announce("Live Themes on", sceneOf(s.scene).name);
    else announce("Live Themes off");
  }

  function chooseScene(id) {
    if (!BY_ID[id]) return;
    const sc = BY_ID[id];
    const wasOn = read().on;
    commit({ scene: id, on: true });
    announce("Live Themes: " + sc.name, wasOn ? sc.desc : "Wallpaper on — " + sc.desc);
  }

  function cycleScene(dir) {
    const s = read();
    let i = 0;
    for (let k = 0; k < SCENES.length; k++) {
      if (SCENES[k].id === s.scene) i = k;
    }
    const next = SCENES[(i + dir + SCENES.length) % SCENES.length];
    commit({ scene: next.id });
    announce("Live Themes: " + next.name, next.desc);
  }

  function resetAll() {
    preview = null;
    settings.Set(Object.assign({}, DEFAULTS));
    apply();
    revision.Fire();
    announce("Live Themes reset to defaults");
  }

  function openSettings() {
    try {
      Layout.OpenSettings("themes");
    } catch (e) {}
  }

  // ---- UI: quick Themes popover, Settings page, titlebar pill, commands -------------
  const Popover = ctx.GetService("Popover");
  const TITLEBAR_ANCHOR = "plugin-titlebar-" + ctx.id + ".themes";

  const SEG_MOTION = [
    { id: "cell", label: "Cell by cell" },
    { id: "smooth", label: "Smooth" },
  ];
  const SEG_SPEED = [
    { id: "1", label: "1×" },
    { id: "2", label: "2×" },
    { id: "4", label: "4×" },
  ];
  const SEG_SIZE = [
    { id: "small", label: "Small" },
    { id: "medium", label: "Medium" },
    { id: "large", label: "Large" },
  ];

  function speedId(v) {
    return v >= 4 ? "4" : v >= 2 ? "2" : "1";
  }

  function statusInfo(s) {
    if (!s.on) return { text: "Off", variant: "neutral" };
    if (!active) return { text: "Starting…", variant: "neutral" };
    let st = "missing";
    try {
      st = Shaders.Status(active.shaderId);
    } catch (e) {}
    if (st === "pending") return { text: "Compiling…", variant: "neutral" };
    if (st === "failed") return { text: "Shader failed", variant: "danger" };
    if (st === "missing") return { text: "Unavailable", variant: "neutral" };
    return { text: "Running", variant: "accent" };
  }

  // Everything a render depends on besides the store: signal fires, live slider drags,
  // the light/dark scheme and the shader compile state.
  function version(view) {
    const st = statusInfo(read());
    return [
      String(settings.Version()),
      String(revision.Version()),
      preview == null ? "-" : String(preview),
      view && view.dark ? "d" : "l",
      st.text,
    ].join(":");
  }

  function onBackdropSlide(e) {
    const raw = e && typeof e.numberValue === "number" ? e.numberValue : Number(e && e.value);
    if (!isFinite(raw)) return;
    const val = Math.round(clampNum(raw, 0, 90, DEFAULTS.backdrop));
    if (e && e.committed === false) previewBackdrop(val);
    else commit({ backdrop: val });
  }

  function motionControl(view, s) {
    return ui.segmented({
      key: "lt-motion",
      items: SEG_MOTION,
      value: s.motion,
      showLabels: true,
      onChange: view.Handler((e) => {
        if (e.value === "cell" || e.value === "smooth") commit({ motion: e.value });
      }),
    });
  }
  function speedControl(view, s) {
    return ui.segmented({
      key: "lt-speed",
      items: SEG_SPEED,
      value: speedId(s.speed),
      showLabels: true,
      onChange: view.Handler((e) => {
        const v = Number(e.value);
        if (v > 0) commit({ speed: v });
      }),
    });
  }
  function sizeControl(view, s) {
    return ui.segmented({
      key: "lt-size",
      items: SEG_SIZE,
      value: s.size,
      showLabels: true,
      onChange: view.Handler((e) => {
        if (SIZES[e.value]) commit({ size: e.value });
      }),
    });
  }
  function backdropValue(s) {
    return preview == null ? s.backdrop : preview;
  }

  function sceneCard(view, s, sc, big) {
    const selected = s.on && s.scene === sc.id;
    const swatch = ui.box(
      {
        key: "sw",
        w: "full",
        h: big ? 66 : 50,
        radius: big ? 7 : 6,
        angle: 180,
        gradient: sc.grad,
        border: selected ? sc.accent : "border-weak",
        borderWidth: selected ? 2 : 1,
      },
      selected
        ? [
            ui.box({
              key: "dot",
              pin: { right: 5, top: 5 },
              w: 9,
              h: 9,
              radius: 5,
              fill: sc.accent,
              border: "bg-base",
              borderWidth: 1,
            }),
          ]
        : undefined
    );
    const kids = [swatch];
    if (big) {
      kids.push(
        ui.row({ key: "lb", w: "full", gap: 6, align: "center", minW: 0 }, [
          ui.text(sc.name, {
            size: 12,
            weight: "semibold",
            color: selected ? "text-strong" : "text-base",
            truncate: true,
            grow: 1,
            minW: 0,
          }),
          selected
            ? ui.badge({ key: "b", text: "Active", variant: "accent" })
            : ui.spacer({ key: "sp" }),
        ])
      );
      kids.push(
        ui.text(sc.desc, {
          key: "ds",
          w: "full",
          size: 11,
          color: "text-weak",
          wrap: true,
          maxLines: 2,
        })
      );
    } else {
      kids.push(
        ui.text(sc.name, {
          key: "lb",
          w: "full",
          size: 11,
          weight: selected ? "semibold" : "regular",
          color: selected ? "text-strong" : "text-base",
          truncate: true,
          textAlign: "center",
        })
      );
    }
    return ui.col(
      {
        key: "sc-" + (big ? "b-" : "s-") + sc.id,
        gap: 4,
        pad: big ? 6 : 5,
        radius: big ? 10 : 8,
        grow: 1,
        minW: 0,
        fill: selected || !big ? undefined : "surface-1",
        selected: selected,
        hover: selected ? undefined : "surface-hover",
        role: "button",
        label: sc.name + ": " + sc.desc,
        focusable: true,
        onPress: view.Handler(() => chooseScene(sc.id)),
      },
      kids
    );
  }

  function togglePopover() {
    try {
      Popover.Toggle({
        id: "themes",
        anchorKey: TITLEBAR_ANCHOR,
        side: "bottom",
        align: "end",
        gap: 6,
      });
    } catch (e) {}
  }

  // Quick picker popover (the original "Themes" panel).
  ctx.AddPopover({
    id: "themes",
    title: "Themes",
    width: 360,
    render: (view) =>
      view.Memo("lt-popover", version(view), () => {
        const s = read();
        const cur = sceneOf(s.scene);
        const bd = backdropValue(s);
        return ui.col(
          {
            key: "lt-pop",
            w: "full",
            pad: 12,
            gap: 10,
            fill: "surface-1",
            radius: 12,
            border: "border-weak",
            borderWidth: 1,
          },
          [
          ui.col({ key: "lt-pop-head", w: "full", gap: 2 }, [
            ui.text(s.on ? cur.name : "Wallpaper off", {
              size: 13,
              weight: "semibold",
              color: "text-strong",
            }),
            ui.text(s.on ? cur.desc : "Turn Live wallpaper on below, or pick a scene to start it.", {
              size: 12,
              color: "text-weak",
            }),
          ]),
          ui.box(
            { key: "lt-pop-grid", cols: 3, gap: 6, w: "full" },
            SCENES.map((sc) => sceneCard(view, s, sc, false))
          ),
          ui.divider({ key: "lt-pop-div" }),
          ui.row({ key: "lt-pop-motion", w: "full", gap: 8, align: "center" }, [
            ui.text("Motion", { size: 12, color: "text-weak", w: 58 }),
            motionControl(view, s),
          ]),
          ui.row({ key: "lt-pop-speed", w: "full", gap: 8, align: "center" }, [
            ui.text("Speed", { size: 12, color: "text-weak", w: 58 }),
            speedControl(view, s),
          ]),
          ui.row({ key: "lt-pop-size", w: "full", gap: 8, align: "center" }, [
            ui.text("Size", { size: 12, color: "text-weak", w: 58 }),
            sizeControl(view, s),
          ]),
          ui.row({ key: "lt-pop-bd", w: "full", gap: 8, align: "center" }, [
            ui.text("Backdrop", { size: 12, color: "text-weak", w: 58 }),
            ui.slider({
              key: "lt-pop-slider",
              value: bd,
              min: 0,
              max: 90,
              step: 1,
              grow: 1,
              onChange: view.Handler(onBackdropSlide),
            }),
            ui.text(bd + "%", {
              key: "lt-pop-bdval",
              size: 12,
              color: "text-weak",
              tabular: true,
              w: 34,
              textAlign: "end",
            }),
          ]),
          ui.divider({ key: "lt-pop-div2" }),
          ui.row({ key: "lt-pop-actions", w: "full", gap: 8, align: "center" }, [
            ui.switch({
              key: "lt-pop-on",
              label: "Live wallpaper",
              checked: s.on,
              onChange: view.Handler((e) => turnOn(e.checked === true)),
            }),
            ui.text(s.on ? "On" : "Off", { size: 12, color: "text-weak" }),
            ui.spacer(),
            ui.button({
              key: "lt-pop-settings",
              text: "All settings",
              variant: "ghost",
              size: "small",
              onPress: view.Handler(() => {
                try {
                  Popover.Close();
                } catch (e) {}
                openSettings();
              }),
            }),
            ui.button({
              key: "lt-pop-reset",
              text: "Reset",
              variant: "ghost",
              size: "small",
              onPress: view.Handler(resetAll),
            }),
          ]),
        ]);
      }),
  });

  // Full Settings page (also in Settings search).
  ctx.AddSettingsPage({
    id: "themes",
    title: "Live Themes",
    description: "Live pixel-art wallpapers drawn behind the app",
    icon: "sparkle",
    entries: [
      {
        id: "themes-scenes",
        title: "Live Themes scene",
        description: "Pick one of nine live pixel wallpapers",
        keywords:
          "live themes wallpaper scene moonlit clawd cloud drift honu lagoon koi pond jellyfish lantern night fireflies neon rain wallpaper background",
      },
      {
        id: "themes-on",
        title: "Live wallpaper",
        description: "Show the live wallpaper behind the window",
        keywords: "live themes enable disable toggle on off wallpaper background",
      },
      {
        id: "themes-motion",
        title: "Live Themes motion",
        description: "Cell by cell pixel grid or smooth motion",
        keywords: "live themes motion cell smooth pixel grid blur animation",
      },
      {
        id: "themes-calm",
        title: "Live Themes pause with Reduce motion",
        description: "Pause the wallpaper animation while the system asks apps to reduce motion",
        keywords: "live themes pause reduce motion animation accessibility still stop static",
      },
      {
        id: "themes-speed",
        title: "Live Themes speed",
        description: "How fast the scene plays",
        keywords: "live themes speed animation rate slow fast",
      },
      {
        id: "themes-size",
        title: "Live Themes pixel size",
        description: "Cell size of the wallpaper grid",
        keywords: "live themes size cell pixel small medium large",
      },
      {
        id: "themes-backdrop",
        title: "Live Themes backdrop",
        description: "Tint strength behind panels so text stays readable",
        keywords: "live themes backdrop tint opacity panel readability dim",
      },
    ],
    render: (view) =>
      view.Memo("lt-settings-page", version(view), () => {
        const s = read();
        const cur = sceneOf(s.scene);
        const st = statusInfo(s);
        const bd = backdropValue(s);
        return ui.col({ key: "lt-page", w: "full", gap: 14 }, [
          ui.settingsList({ key: "lt-play-card", title: "Wallpaper" }, [
            ui.settingsRow(
              {
                id: "themes-scenes",
                title: cur.name,
                description: s.on ? cur.desc : "Wallpaper is off — " + cur.desc,
              },
              ui.badge({ key: "lt-state", text: st.text, variant: st.variant })
            ),
            ui.settingsRow(
              {
                id: "themes-on",
                title: "Live wallpaper",
                description: "Draw the selected scene behind the window, with panels tinted by the backdrop",
              },
              ui.switch({
                key: "lt-on",
                label: "Live wallpaper",
                checked: s.on,
                onChange: view.Handler((e) => turnOn(e.checked === true)),
              })
            ),
          ]),
          ui.col({ key: "lt-scenes", w: "full", gap: 8 }, [
            ui.row({ key: "lt-scenes-head", w: "full", gap: 8, align: "center", px: 2 }, [
              ui.text("Choose a scene", { size: 12, weight: "semibold", color: "text-weak" }),
              ui.spacer(),
              ui.text(s.on ? "Active: " + cur.name : "Off", { size: 12, color: "text-weak" }),
            ]),
            ui.box(
              { key: "lt-grid", cols: 3, gap: 10, w: "full" },
              SCENES.map((sc) => sceneCard(view, s, sc, true))
            ),
          ]),
          ui.settingsList({ key: "lt-look-card", title: "Motion & backdrop" }, [
            ui.settingsRow(
              {
                id: "themes-motion",
                title: "Motion",
                description: "“Cell by cell” keeps the crisp pixel grid; “Smooth” drops the grid for soft motion",
              },
              motionControl(view, s)
            ),
            ui.settingsRow(
              {
                id: "themes-calm",
                title: "Pause with Reduce motion",
                description:
                  "Stay still while Windows “Show animations” is off or the app asks to reduce motion. Leave off to keep the wallpaper animated",
              },
              ui.switch({
                key: "lt-calm",
                label: "Pause with Reduce motion",
                checked: s.pauseOnReducedMotion,
                onChange: view.Handler((e) => commit({ pauseOnReducedMotion: e.checked === true })),
              })
            ),
            ui.settingsRow(
              {
                id: "themes-speed",
                title: "Speed",
                description: "How fast the scene plays",
              },
              speedControl(view, s)
            ),
            ui.settingsRow(
              {
                id: "themes-size",
                title: "Pixel size",
                description: "Size of each cell in the pixel grid",
              },
              sizeControl(view, s)
            ),
            ui.settingsRow(
              {
                id: "themes-backdrop",
                title: "Backdrop",
                description: "Tint strength behind panels and the sidebar so text and controls stay readable",
              },
              ui.row({ key: "lt-bd-ctl", gap: 10, align: "center" }, [
                ui.slider({
                  key: "lt-bd-slider",
                  value: bd,
                  min: 0,
                  max: 90,
                  step: 1,
                  w: 170,
                  onChange: view.Handler(onBackdropSlide),
                }),
                ui.text(bd + "%", {
                  key: "lt-bd-val",
                  size: 12,
                  color: "text-weak",
                  tabular: true,
                  w: 34,
                  textAlign: "end",
                }),
              ])
            ),
          ]),
          ui.row({ key: "lt-actions", w: "full", gap: 8, align: "center" }, [
            ui.button({
              key: "lt-prev",
              text: "Previous scene",
              variant: "outline",
              size: "small",
              icon: "chevron-left",
              onPress: view.Handler(() => cycleScene(-1)),
            }),
            ui.button({
              key: "lt-next",
              text: "Next scene",
              variant: "outline",
              size: "small",
              icon: "chevron-right",
              onPress: view.Handler(() => cycleScene(1)),
            }),
            ui.spacer({ key: "lt-actions-sp" }),
            ui.text("Shortcut: Alt+Shift+T opens the quick panel", { size: 12, color: "text-weaker" }),
            ui.button({
              key: "lt-reset",
              text: "Reset to defaults",
              variant: "ghost",
              size: "small",
              onPress: view.Handler(resetAll),
            }),
          ]),
        ]);
      }),
  });

  // A compact row under Settings → Plugins.
  ctx.AddSetting({
    id: "settings-live-themes",
    title: "Live Themes",
    description: "Live pixel-art wallpaper behind the window: scene, motion, speed, size and backdrop",
    keywords: "themes wallpaper live pixel scene background",
    render: (view) =>
      view.Memo("lt-setting-row", version(view), () => {
        const s = read();
        return ui.row({ key: "lt-setting-ctl", gap: 8, align: "center" }, [
          ui.button({
            key: "lt-setting-open",
            text: "Scenes…",
            variant: "outline",
            size: "small",
            icon: "sparkle",
            onPress: view.Handler(openSettings),
          }),
          ui.switch({
            key: "lt-setting-on",
            label: "Live wallpaper",
            checked: s.on,
            onChange: view.Handler((e) => turnOn(e.checked === true)),
          }),
        ]);
      }),
  });

  // "✦ Themes" pill at the end of the titlebar.
  ctx.AddTitlebarItem({
    id: "themes",
    alwaysInTitlebar: true,
    show: () => {
      const s = read();
      const sc = sceneOf(s.scene);
      return {
        label: "Themes",
        title: s.on
          ? "Live Themes — " + sc.name + ": " + sc.desc
          : "Live Themes — off (click to choose a scene)",
        icon: "sparkle",
        pressed: false,
      };
    },
    run: () => togglePopover(),
  });

  // Commands (palette, keybinds).
  ctx.AddCommand({
    id: "panel",
    title: "Live Themes: Toggle themes panel",
    description: "Open the quick theme picker",
    keywords: "themes wallpaper live pixel scene background theme panel",
    group: "Live Themes",
    bind: "alt+shift+t",
    editable: true,
    run: () => togglePopover(),
  });
  ctx.AddCommand({
    id: "toggle",
    title: "Live Themes: Toggle wallpaper",
    description: "Turn the live wallpaper on or off",
    keywords: "themes wallpaper live pixel scene background on off",
    group: "Live Themes",
    run: () => turnOn(!read().on),
  });
  ctx.AddCommand({
    id: "next",
    title: "Live Themes: Next scene",
    description: "Switch to the next live wallpaper",
    keywords: "themes wallpaper next scene cycle",
    group: "Live Themes",
    run: () => cycleScene(1),
  });
  ctx.AddCommand({
    id: "prev",
    title: "Live Themes: Previous scene",
    description: "Switch to the previous live wallpaper",
    keywords: "themes wallpaper previous scene cycle",
    group: "Live Themes",
    run: () => cycleScene(-1),
  });
  ctx.AddCommand({
    id: "settings",
    title: "Live Themes: Open settings",
    description: "Pick a scene and tune motion, speed, size and backdrop",
    keywords: "themes wallpaper settings options preferences configure",
    group: "Live Themes",
    run: () => openSettings(),
  });
  for (const sc of SCENES) {
    ctx.AddCommand({
      id: "scene-" + sc.id,
      title: "Live Themes: " + sc.name,
      description: sc.desc,
      keywords: "themes wallpaper scene " + sc.id,
      group: "Live Themes",
      run: () => chooseScene(sc.id),
    });
  }

  // ---- Keep the window shader in sync with settings, theme and motion preferences -----
  settings.Changed.Connect(() => {
    apply();
    revision.Fire();
  });
  Theme.Changed.Connect(() => {
    apply();
    revision.Fire();
  });
  App.ReducedMotionChanged.Connect(() => {
    apply();
    revision.Fire();
  });
  ctx.Disposing.Connect(() => {
    withdraw();
    for (const id of Object.keys(shaderIds)) {
      if (shaderIds[id]) {
        try {
          Shaders.Release(shaderIds[id]);
        } catch (e) {}
      }
      shaderIds[id] = null;
    }
    if (uniformId != null) {
      try {
        Shaders.ReleaseUniforms(uniformId);
      } catch (e) {}
      uniformId = null;
    }
  });

  // First paint.
  apply();
});
