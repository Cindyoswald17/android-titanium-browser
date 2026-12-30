# Geral Browser (fork Titanium)

Fork pribadi Geral dari Titanium Browser (GPL-2.0, berbasis
Vanadium/Chromium) untuk browser Chromium asli dengan ekstensi
Chrome penuh (Rabby/OKX/VPN) di Android.

Overlay Geral: label tampil "Jakarta Society Browser", package
`com.geral.browser`, tint ikon ungu #6D28D9, aksen tema
violet/magenta/cyan,
Nerds Bridge (konektor Muse) di `extensions/nerds-bridge-src`.
Nama internal tetap Titanium agar path patch upstream utuh.
Atribusi dan lisensi upstream utuh di LICENSE/README.

Build: Actions > build > Run workflow > Runner isi
`ubuntu-latest`. Build pertama tanpa secrets memakai keystore
tes sekali pakai; keystore tetap dipasang lewat Settings >
Secrets (`LOCAL_TEST_JKS`, `STORE_TEST_JKS` base64).

Fix crash startup 29 Des 2026: APK clean-rebuild tetap crash-loop
di Vivo Y18. Logcat bugreport membuktikan akar masalahnya bukan
ccache/unwind/GPU/ekstensi, melainkan validasi Java
PreferenceKeyRegistries (NPE registry null) yang hanya aktif di
build non-official karena default
enable_java_asserts = dcheck_always_on || !is_official_build.
Perbaikan: args.gn enable_java_asserts=false + patch.sh membuat
KnownPreferenceKeyRegistries.onRegistryUsed dan
initializeKnownRegistries no-op (perilaku build official).
Build berikutnya: Actions > build > Run workflow > Runner
ubuntu-latest, jangan ubah apa pun antar-run; checkpoint ccache
geral-ccache2 tetap dipakai sehingga compile native mayoritas
cache hit. Sesudah APK suffix baru terbit: uninstall Geral
Browser lama dulu (signature keystore tes berganti tiap build),
install APK suffix terbaru, buka tunggu 3 menit, tes browsing +
ekstensi Chrome + VPN + Nerds Bridge. Titanium ori jangan dihapus.

Update 30 Des 2026 (nama final pilihan Geral: Jakarta Society
Browser; package tetap com.geral.browser): APK fix 1798551809
terbuka di Vivo Y18, crash-loop sembuh. Dua masalah tersisa:
(1) popup ekstensi OKX tidak tampil (terpasang+tersemat+terdeteksi
dApp, ketuk ikon diam, connect mentok "Check your wallet");
(2) UI masih cokelat bawaan (dynamic color wallpaper menimpa tema).
Perbaikan build berikutnya, semua di patch.sh (Java/resource/C++
kecil, cache native geral-ccache2 tetap mayoritas hit):
- Staging bundled extension dinyalakan lagi + switch disable-vulkan
  dicabut: paritas upstream Titanium persis, karena akar crash
  terbukti PreferenceKeyRegistries asserts, bukan ekstensi/GPU.
  Hipotesis popup: surface AnchoredPopupWindow fullscreen gagal
  dengan Vulkan mati; Titanium ori (Vulkan nyala) popup-nya jalan
  di perangkat sama. Belum terbukti sampai APK baru dites.
- Verifikasi fail-fast marker popup (anchor fallback, toolbar
  container, staging aktif, tanpa disable-vulkan) sebelum compile.
- Label app + judul tab baru + hint kotak cari halaman awal:
  "Jakarta Society Browser". Tema ungu dominan mengikuti mockup
  Contoh 2 pilihan Geral 30 Des 2026 (gradasi violet-magenta
  glassmorphism, aksen cyan) yang dibuat sedikit lebih gelap
  sesuai permintaannya "Ini bagus warnanya bisa buat sedikit
  gelap": aksen violet dalam #6D28D9, magenta gelap #A21CAF,
  cyan #06B6D4, violet muda #C084FC, surface ungu sangat gelap
  #12081F/#1B1030/#2A1B47, tint ikon #6D28D9, dynamic color
  Material You dimatikan.
- Bilah bawah Beranda/Airdrop/Tools/Tab/Menu mockup BELUM masuk:
  bottom bar Chromium hanya memindahkan omnibox dan berisiko
  mengganggu anchor popup; dikerjakan sesudah popup terbukti.
Tes Geral: Actions > build > Run workflow > Runner ubuntu-latest;
sesudah APK suffix baru terbit uninstall lama dulu (signature
keystore tes berganti), install suffix terbaru, buka, cek label
Jakarta Society Browser + UI ungu + tulisan nama di halaman awal,
pasang/pin OKX, ketuk ikon OKX (popup harus tampil), connect di
situs dApp (popup persetujuan harus tampil). Titanium ori jangan
dihapus. Log build harus memuat baris GERAL-UI dan GERAL-FIX jalur
popup terverifikasi; bila GERAL-FIX GAGAL, jangan install, laporkan.
