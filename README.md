<div align="center">

# 🎨 LIVE THEMES — Opencode DESKTOP

### *Pixel-art wallpaper plugin for OpenCode Desktop dengan 9 scene animasi*

[![Platform](https://img.shields.io/badge/OS-Windows%2010%20%F0%9F%87%8D%2011-0078D6?style=for-the-badge&logo=windows)](https://microsoft.com/windows)
[![Offline](https://img.shields.io/badge/Mode-100%25%20Offline%20%7C%200%20Token-a855f7?style=for-the-badge)](https://github.com/oziajayakan/Theme-Opencode-Tzy)
[![Live Themes](https://img.shields.io/badge/Live%20Themes-v2.0-c084fc?style=for-the-badge)](https://github.com/oziajayakan/Theme-Opencode-Tzy/releases)
[![Reduce Motion](https://img.shields.io/badge/Reduce%20Motion-Override%20Off-E3A008?style=for-the-badge)](https://github.com/oziajayakan/Theme-Opencode-Tzy)

</div>

<br/>

## ✨ Apaan ini?

**Live Themes** adalah plugin native untuk OpenCode Desktop yang menampilkan 9 scene pixel-art animasi sebagai wallpaper belakang. Semua animasi jalan langsung di dalam runtime — **100% offline, tidak ada permintaan jaringan, dan nol kuota token AI**.

- **9 Scene Pixel-Art** — dari Moonlit hingga Neon Rain, setiap scene memiliki atmosfer unik
- **Panel Cepat (Alt+Shift+T)** — toggle tema, ganti scene, atur motion, speed, size, backdrop
- **Setelan Persisten** — scene, speed, size, backdrop (0-90%), motion (cell/smooth), on/off disimpan di DB
- **Kompositing Light Theme** — lantak ke warna pastel untuk theme terang
- **Shader WGSL** — efekt grid pixel tetap (Cell) atau gerakan halus (Smooth)

---

## 📦 9 Scene Tersedia

| ID | Nama | Deskripsi |
|----|------|-----------|
| `moonlit` | Moonlit | Lanskap malam dengan bulan lengket awan dan bintang berkedip |
| `neonrain` | Neon Rain | Hujan neon warna-warni di lorong kota malam |
| `koipond` | Koi Pond | Kolam ikan koi dengan lumut dan daun terompet |
| `fireflies` | Fireflies | Lumpur denganlisik di malam yang kegelapan |
| `clawd` | Clawd | Kerangga raksasa di lorong air hitam |
| `honulagoon` | Honu Lagoon | Pawagen laut tropis dengan penyu mengembara |
| `lanternnight` | Lantern Night | Lorong dengan lampion meng penerangi malam |
| `jellyfish` | Jellyfish | Lumut dalam dengan lumut luminosa yang mengambang |
| `clouddrift` | Cloud Drift | Awan bertiup dengan sinar matahari terbit |

---

## ⚡ Fitur Utama

### Animasi & Grafis
- **Cell by Cell** — menjaga grid pixel yang tajam & kristal
- **Smooth** — membuang grid untuk gerakan halus & lembut
- **Speed 1×/2×/4×** — kontrol kecepatan pemutar
- **Size Small/Medium/Large** — ukuran cell pixel
- **Backdrop 0–90%** — kekuatan tint belakang agar teks tetap terbaca

### UI & Navigasi
- **Quick Panel (Alt+Shift+T)** — buka panel tema cepat
- **Titlebar Pill** — tampilkan di judul bar ("Live Themes: Moonlit: Crescent moon...")
- **Settings Page** — halaman penyesuaian lengkap
- **Taskbar/Command Entries** — entri menu dan shortcut

### Perilaku
- **Selalu Beranimasi** — tidak mengikuti status *Reduce motion* Windows (default Off)
- **Pause with Reduce Motion** — opsi opsional untuk menghentikan animasi saat sistem meminta reduce motion
- **Setelan Persisten** — scene, speed, size, backdrop, motion, on/off disimpan di database

---

## ⚙️ Instalasi

### Langkah 1 — Clone Repository

```bash
git clone https://github.com/oziajayakan/Theme-Opencode-Tzy.git
cd Theme-Opencode-Tzy
```

### Langkah 2 — ke OpenCode Desktop

1. Salin folder `live-themes` ke direktori plugin OpenCode:
   ```
   C:\Users\<user>\.config\opencode\plugins\live-themes\
   ```
   (Atau gunakan `git clone` ke folder tersebut)

2. Atau lewat perintah CLI:
   ```bash
   opencode-desktop.exe --plugin-dir ./lt-build\plugin
   ```

3. Buka OpenCode Desktop → **Settings → Extensions → Plugins**
4. Klik **Reload**, lalu **Enable** pada dialog muncul

### Langkah 3 — Aktifkan Wallpaper

1. Tekan **Alt+Shift+T** untuk membuka panel tema
2. Pilih scene yang diinginkan (misal: *Moonlit*)
3. Atur opsi di panel *Motion & backdrop* jika perlu
4. Pastikan switch *"Pause with Reduce motion"* berada pada **Off** (default) agar wallpaper selalu bergerak

---

## ⌨️ Shortcut & Navigasi

| Tindakan | Shortcut | Keterangan |
|----------|----------|------------|
| Buka Panel Tema | **Alt+Shift+T** | Toggle panel tema cepat |
| Toggle Wallpaper | **Alt+Shift+T** (kali kedua) | Nyalikan/matikan wallpaper |
| Next Scene | **Alt+Shift+T** → *next* | Pindah ke scene berikutnya |
| Previous Scene | **Alt+Shift+T** → *prev* | Pindah ke scene sebelumnya |
| Buka Settings | **Alt+Shift+T** → *settings* | Buka halaman pengaturan |
| Scene: Moonlit | Pilih dari panel | Scene pertama |
| Setelan Lainnya | Dari panel *Motion & backdrop* | Atur motion, speed, size, backdrop |

---

## 🛠 Setelan (Settings Page)

Halaman pengaturan tersedia di **Settings → Extensions → Plugins → Live Themes**.

| Opsi | Nilai Default | Deskripsi |
|------|---------------|-----------|
| **Scene** | `moonlit` | Pilih scene wallpaper |
| **Motion** | `smooth` | *Cell by cell* atau *Smooth* |
| **Size** | `small` | Ukuran cell pixel (small/medium/large) |
| **Speed** | `2` | Kecepatan 1×/2×/4× |
| **Backdrop** | `40` | Kekuatan tint backdrop (0–90%) |
| **on** | `true` | Nyalikan/matikan wallpaper |
| **Pause with Reduce motion** | `false` | Jeda animika saat Reduce motion aktif |

---

## 🎨 Preview

<img src="./preview.png" alt="Live Themes 9 Scene Preview" width="640" />

*Tampilan 9 scene pixel-art dengan opsi motion & backdrop*

---

## ☕ Support Developer

Kalo plugin ini bikin OpenCode lu makin nyaman, traktir kopi di sini:

<div align="center">

[![Saweria](https://img.shields.io/badge/Saweria-Traktir%20Kopi-E3A008?style=for-the-badge&logo=coffee&logoColor=black)](https://saweria.co/kyokundesu)

</div>

<div align="center">

👆👆👆👆👆

</div>

<div align="center">

<sub>Dibuat oleh <a href="https://github.com/oziajayakan">@oziajayakan</a></sub>

</div>

---

## 📜 Lisensi

Distributed under the MIT License. Lihat `LICENSE` untuk info lebih lanjut.

---

**Live Themes — 9 scene pixel-art animasi untuk OpenCode Desktop.** 🎨✨
