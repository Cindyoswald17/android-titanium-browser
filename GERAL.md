# Geral Browser (fork Titanium)

Fork pribadi Geral dari Titanium Browser (GPL-2.0, berbasis
Vanadium/Chromium) untuk browser Chromium asli dengan ekstensi
Chrome penuh (Rabby/OKX/VPN) di Android.

Overlay Geral: label tampil "Geral Browser", package
`com.geral.browser`, tint ikon ungu #7C5CFF, aksen tema ungu/teal,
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
