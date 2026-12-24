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
