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

Update 30 Des 2026 malam (tes Geral run #20 suffix 1798616675,
6 masalah): (1) UI tidak berubah karena HP mode terang, patch
warna hanya surface gelap; sekarang default tema DARK
(NightModeUtils.getThemeSetting), warna Contoh 2 diperluas,
hint pencarian persis "Cari atau ketik alamat". Panel Harga
Kripto/Quest, shortcut Airdrop/Wallet/Tools/X/YouTube, logo
robot di NTP, dan bilah kaca Beranda/Airdrop/Tools/Tab/Menu
mockup BELUM masuk (butuh patch NTP Java dalam, sesudah popup
terbukti). (2) Popup OKX tetap tidak tampil; Vulkan dipulihkan
tidak menyembuhkan dan popup memang tidak terpicu di Titanium
ori sejak 24 Des. Build ini: ukuran WebContents popup tidak
lagi bisa 0 (display metrics) + log GERAL-POPUP untuk
logcat/bugreport; belum terbukti sampai dites, workaround
buka home.html OKX sebagai tab tetap berlaku. (3) Konektor
Muse tidak ada karena extensions/dist tidak pernah ada dan
bundled.json kosong; sekarang Nerds Bridge di-pack CRX3 saat
build dan dibundel bawaan (ID berubah tiap build), pairing
relay tetap di popup ekstensi oleh Geral. (4) Pencarian
default kembali Google (duckduckgo.id -> google.id di
prepopulate fallback), DuckDuckGo tetap bisa dipilih manual.
(5) Performa: kLoadAllTabsAtStartup dicabut; Chromium 410MB
di Helio G85 tetap lebih berat dari browser bawaan,
is_official_build tetap false. (6) CAPTCHA tidak muncul:
default block cookie pihak ketiga Vanadium dikembalikan ke
Chromium (diizinkan) agar challenge Cloudflare/Turnstile/
hCaptcha bisa render; bukan bypass, tetap dijawab Geral.
Tes: Run workflow ubuntu-latest, uninstall lama, install
suffix terbaru, cek UI ungu gelap + judul Jakarta Society
Browser, cari langsung dari omnibox (harus Google), Nerds
Bridge ada di chrome://extensions, buka situs Cloudflare
(challenge harus tampil), ketuk ikon OKX (popup; bila tetap
diam, kirim bugreport sesudah ketuk ikon, cari GERAL-POPUP).
Log build harus memuat GERAL-UI default tema gelap total >=1,
GERAL-SEARCH >=1, GERAL-BRIDGE dibundel, GERAL-CAPTCHA >=1;
angka 0 berarti pola upstream berubah, laporkan.

Update 31 Des 2026 (tes Geral run #21 suffix 1798644837):
UI gelap jalan tetapi ungu tidak tampil (sampel screenshot
bg #202125, tombol #89B4F8 = dynamic Material You wallpaper).
Akar: res values-v31 isinya referensi material_dynamic_*
(bukan hex) + DynamicColors Java menimpa tema runtime;
feature C++ dimatikan saja tidak cukup. Perbaikan build
berikutnya di patch.sh: referensi material_dynamic_* semua
values-v31 colors.xml ditulis ulang hex ungu Contoh 2 per
tone (terverifikasi di file Chromium asli: 23 referensi,
sisa 0), panggilan DynamicColors.applyToActivityIfAvailable
dinetralkan, hex baseline gm3 diperluas. Log build harus
memuat GERAL-UI dynamic v31 total >=1; 0 berarti pola
berubah, laporkan jangan install. Popup OKX tetap tidak
tampil dan ketuk ikon membuka tab web3.okx.com
ERR_CONNECTION_CLOSED (situs terjangkau dari VM, dugaan
jaringan/DNS/VPN ekstensi di HP; tes matikan VeePN + ganti
jaringan). Workaround tetap: home.html OKX sebagai tab.
Pairing Nerds Bridge: popup ekstensi sama-sama tidak
tampil, jadi buka popup.html Bridge sebagai tab lewat
chrome://extensions (salin ID, buka
chrome-extension://ID/popup.html), isi kode pairing dari
Muse, Pair & nyalakan, saklar baca/interaksi sesuai
kebutuhan. Belum terbukti sampai APK baru dites Vivo Y18.

Update crash 31 Des 2026 01:41 WIB (bugreport Geral):
run #21 suffix 1798644837 crash-loop 7x 01:39:09-01:40:56,
SIGABRT tabs_event_router.cc:430 Check failed: contents
(OnTabAdded, tab restore lazy WebContents null). Bukan
Java asserts lama, bukan LMK/ANR. Patch Material You
f7168d2 tidak menyembuhkannya; patch.sh kini menambah
guard null di handler TabsEventRouter (log build harus
memuat GERAL-CRASH tabs_event_router guard null total
>=1, idealnya 5-6; 0 berarti pola berubah, jangan
install). Tes build berikutnya: Run workflow, uninstall
lama, install suffix terbaru, buka browser berulang +
restore tab lama + ketuk ikon OKX; tidak boleh balik
home sendiri. Workaround sebelum build baru: clear
storage / uninstall-reinstall menghapus sesi tab pemicu,
tetapi ekstensi dan wallet extension ikut hilang, jadi
hanya bila Geral setuju. Belum terbukti sampai dites.

Update build 23 (31 Des 2026, diagnosis build 22 + bugreport
10:36 WIB): crash PINDAH SIGABRT->SIGSEGV null saat relaunch
restore; guard router saja tidak cukup. Akar upstream: trio
kLoadAllTabsAtStartup + kWebContentsDiscard +
kLazyBrowserInterfaceBroker (invariant desktop-Android agar
GetContents() non-null) + CachedFlag sLoadAllTabsAtStartup
default true. Pencabutan LoadAllTabs demi performa DIBATALKAN.
Semua blok GERAL kini FAIL-FAST (assert total/post-state,
heredoc Python gagal = build berhenti). UI: DynamicColors
semua varian + wrapContext + NTP + gate
shouldApplyDynamicColors=false; dynamicColorThemeOverlay
baru dihitung, belum diarahkan ke overlay ungu statis.
Popup OKX: showPopupOnAnchor terpanggil, SW registration
failed Status 3 = kErrorStartWorkerFailed; patch logging
GERAL-SW saja, perilaku menunggu baris error kedua.
Dry-run: commit file PATCH_DRY_RUN di samping build.sh (atau
env GERAL_PATCH_DRY_RUN=1), Run workflow biasa, baca total
GERAL-* + diff di log, hapus flag untuk build penuh.
Run #36 commit 9498645 (2 Jan 2027): step Build SUKSES =
patch+semua assert LOLOS di checkout asli; run merah hanya
karena step Set mencari APK/AAB yang tidak dibuat dry-run.
Sejak perbaikan sesudah run #36, dry-run lolos berhenti di
build.sh dengan anotasi ::notice GERAL-PATCH-DRY-RUN LOLOS
+ exit 1 sengaja (Set/Publish skipped, bukan patch gagal,
tidak ada APK placeholder diterbitkan).
verify-apk.sh gerbang sesudah sign. Keystore tetap via
secrets LOCAL_TEST_JKS/STORE_TEST_JKS + pin
EXPECTED_CERT_SHA256. Detail: FIX-PLAN-BUILD23-20261231.md.
BELUM terbukti sampai dry-run checkout asli + smoke + Vivo.
Jangan serahkan APK hanya dari workflow success.

Update 2 Jan 2027 malam: run #37 commit 972dbaa dry-run
GERAL-PATCH-DRY-RUN LOLOS terkonfirmasi. Workflow build.yml
sudah memetakan env LOCAL_TEST_JKS/STORE_TEST_JKS dari
repository secrets. common.sh sekarang fail-closed: build
penuh GAGAL bila kedua secret kosong (keystore sekali pakai
hanya dengan GERAL_REQUIRE_STABLE_KEYSTORE=0 eksplisit).
PATCH_DRY_RUN tetap aktif sampai Geral memasang kedua secret
di Settings > Secrets and variables > Actions dan mengirim
fingerprint SHA-256 publik untuk pin EXPECTED_CERT_SHA256;
baru sesudah itu flag dihapus dalam commit tersendiri.
Private key/password tidak pernah masuk repo/chat/log.
