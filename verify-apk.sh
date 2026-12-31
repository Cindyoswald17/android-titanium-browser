#!/bin/bash
# GERAL verify-apk 31 Des 2026: gerbang APK di runner CI sesudah
# sign_apk, sebelum publish. Gagal = job gagal, APK tidak diserahkan
# ke Geral. Bukan bukti UI/crash di Vivo Y18; itu tetap tes terakhir
# sesudah semua gerbang ini hijau.
set -u
APK="${1:?pakai: verify-apk.sh <file.apk>}"
fail() { echo "GERAL-VERIFY GAGAL: $1"; exit 1; }
[ -s "$APK" ] || fail "APK tidak ada/kosong: $APK"
echo "GERAL-VERIFY APK: $APK ukuran $(stat -c%s "$APK") byte"
sha256sum "$APK" || fail "sha256sum gagal"

SDK="${ANDROID_HOME:-$PWD/third_party/android_sdk/public}"
APKSIGNER=$(find "$SDK/build-tools" -name apksigner 2>/dev/null | sort | tail -n 1)
AAPT2=$(find "$SDK/build-tools" -name aapt2 2>/dev/null | sort | tail -n 1)
[ -n "$APKSIGNER" ] || fail "apksigner tidak ditemukan di $SDK/build-tools"
[ -n "$AAPT2" ] || fail "aapt2 tidak ditemukan di $SDK/build-tools"

"$APKSIGNER" verify --verbose --print-certs "$APK" > /tmp/geral-apksigner.txt 2>&1 \
  || { cat /tmp/geral-apksigner.txt; fail "apksigner verify gagal"; }
grep -i "SHA-256 digest" /tmp/geral-apksigner.txt || true
# Pin fingerprint keystore tetap (publik, aman di repo): isi file
# EXPECTED_CERT_SHA256 di samping script ini sesudah Geral pasang
# secrets. Bila file ada, fingerprint wajib cocok persis.
SCRIPT_DIR=$(realpath "$(dirname "$0")")
if [ -f "$SCRIPT_DIR/EXPECTED_CERT_SHA256" ]; then
  EXPECTED=$(tr -d ' :\n' < "$SCRIPT_DIR/EXPECTED_CERT_SHA256" | tr 'A-F' 'a-f')
  ACTUAL=$(grep -i "SHA-256 digest" /tmp/geral-apksigner.txt | head -1 \
           | sed 's/.*: //' | tr -d ' :' | tr 'A-F' 'a-f')
  [ "$ACTUAL" = "$EXPECTED" ] || fail "fingerprint cert tidak cocok pin (keystore berubah?)"
  echo "GERAL-VERIFY fingerprint cert cocok pin keystore tetap"
else
  echo "GERAL-VERIFY PERINGATAN: EXPECTED_CERT_SHA256 belum ada, signature belum terpin"
fi

BADGING=$("$AAPT2" dump badging "$APK" 2>/dev/null) || fail "aapt2 dump badging gagal"
echo "$BADGING" | head -5
echo "$BADGING" | grep -q "package: name='com.geral.browser'" \
  || fail "package bukan com.geral.browser"
echo "$BADGING" | grep -q "application-label:'Jakarta Society Browser'" \
  || fail "label bukan Jakarta Society Browser"
echo "$BADGING" | grep -q "native-code: 'arm64-v8a'" \
  || fail "native-code bukan arm64-v8a saja"

# Isi APK: Bridge CRX + bundled.json + libchrome wajib ada.
python3 - "$APK" <<'PY' || fail "isi APK tidak lengkap (lihat di atas)"
import sys, zipfile
names = zipfile.ZipFile(sys.argv[1]).namelist()
need = ["assets/extensions/nerds-bridge.crx",
        "assets/extensions/bundled.json",
        "lib/arm64-v8a/libchrome.so"]
# Path aset bisa beda prefix; cocokkan suffix.
missing = [n for n in need if not any(x.endswith(n.split("/", 1)[-1]) and
           n.split("/")[-2] in x for x in names)]
for n in need:
    hit = [x for x in names if x.endswith(n)]
    print("GERAL-VERIFY isi", n, "->", hit[:2] if hit else "TIDAK ADA (cek suffix)")
print("GERAL-VERIFY total entri APK:", len(names))
sys.exit(1 if missing else 0)
PY

# Resource: ungu + hint pencarian harus ada sebagai nilai resource.
RES=$("$AAPT2" dump resources "$APK" 2>/dev/null | grep -i -m 20 -E "#ff12081f|#ff6d28d9|Cari atau ketik alamat" || true)
echo "GERAL-VERIFY resource ungu/hint ditemukan:"
echo "$RES"
echo "$RES" | grep -qi "12081f" || fail "ungu surface #12081F tidak ada di resource APK"
echo "$RES" | grep -qi "6d28d9" || fail "ungu primary #6D28D9 tidak ada di resource APK"
echo "GERAL-VERIFY lolos semua gerbang APK"
