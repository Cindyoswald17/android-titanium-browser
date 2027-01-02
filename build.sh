#!/bin/bash
GERAL_BUILD_START=$(date +%s)
source common.sh
set_keys
install_deps ccache
sudo dpkg --add-architecture i386; sudo apt-get update; sudo apt-get install -y libgcc-s1:i386

# GERAL-OVERLAY disk: bebaskan ruang runner ubuntu-latest
sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/share/boost /opt/hostedtoolcache/CodeQL 2>/dev/null || true
df -h / | tail -1
fetch_chromium
sync_chromium
./build/install-build-deps.sh --no-prompt

source $SCRIPT_DIR/patch.sh
GERAL_PATCH_RC=$?
if [ "$GERAL_PATCH_RC" -ne 0 ]; then
    echo "GERAL-ASSERT GAGAL: patch.sh rc=$GERAL_PATCH_RC, berhenti sebelum gn/compile"
    echo "::error title=GERAL-ASSERT GAGAL::patch.sh rc=$GERAL_PATCH_RC (assert spesifik di anotasi sebelumnya)"
    exit 1
fi
echo "GERAL patch.sh selesai rc=0, semua assert GERAL lolos"
# GERAL dry-run 31 Des 2026: GERAL_PATCH_DRY_RUN=1 berhenti di sini
# (checkout + patch + assert saja, tanpa gn/compile 2 jam). Dipakai
# CI patch dry-run untuk membuktikan pola cocok di source asli dan
# membaca total GERAL-* sebelum build penuh dibakar.
if [ "${GERAL_PATCH_DRY_RUN:-0}" = "1" ] || [ -f "$SCRIPT_DIR/PATCH_DRY_RUN" ]; then
    echo "GERAL-PATCH-DRY-RUN: diff stat sesudah patch (flag file/env, tanpa compile):"
    git diff --stat
    git diff --name-status | head -100
    git status --porcelain | head -100
    # Run #36 (2 Jan 2027): patch+assert LOLOS (step Build sukses),
    # tetapi exit 0 di sini membuat step workflow berikutnya (Set)
    # gagal menyesatkan karena mencari APK/AAB yang memang tidak
    # dibuat dry-run, lalu Publish/Attest skipped. Workflow tidak
    # boleh diedit dari konektor, dan APK placeholder tidak boleh
    # diterbitkan. Jadi dry-run yang lolos berhenti di sini dengan
    # anotasi sukses yang eksplisit + exit 1 yang disengaja: run
    # merah di step Build dengan judul LOLOS = dry-run hijau,
    # bukan patch gagal. Build penuh hanya sesudah file flag
    # PATCH_DRY_RUN dihapus dalam commit terpisah yang disetujui.
    echo "GERAL-PATCH-DRY-RUN LOLOS: semua assert GERAL hijau di checkout asli; berhenti sengaja sebelum gn/compile/Set/Publish, tidak ada APK dari run ini"
    echo "::notice title=GERAL-PATCH-DRY-RUN LOLOS::Patch dan semua assert GERAL lolos di checkout asli. Run dihentikan sengaja sebelum compile/Set/Publish karena flag PATCH_DRY_RUN masih aktif; tidak ada APK. Ini bukan kegagalan patch."
    exit 1
fi
cp $SCRIPT_DIR/args.gn out/Default/args.gn
gn gen out/Default # gn args out/Default; echo 'treat_warnings_as_errors = false' >> out/Default/args.gn
mkdir -p out/tmp out/release

# GERAL: arm64 saja (Vivo Y18 arm64). Dua arsitektur + official build
# menembus batas job 6 jam runner gratis (run #2 cancelled 6h0m).
# Run #3 (arm64 + non-official) tetap cancelled 6h0m di 36.502/91.271
# target (40%): compile penuh +-14 jam di 4 vCPU, tidak muat satu job.
# Strategi: ccache (cc_wrapper) + checkpoint antar-run (checkpoint.py).
# Compile dibatasi sendiri supaya checkpoint sempat tersimpan sebelum
# batas 6 jam; run berikutnya memulihkan cache dan melanjutkan.
# Jalankan workflow berulang (runner ubuntu-latest) sampai APK terbit.
export CCACHE_DIR=$HOME/.ccache-geral2 # GERAL clean rebuild: cache segar, jangan warisi objek lintas-argumen
export CCACHE_MAXSIZE=10G
export CCACHE_COMPILERCHECK=content
export CCACHE_NOHASHDIR=true # run #5 gagal: CCACHE_HASHDIR=false ditolak ccache (boolean tidak valid)
# Run #6/#7: checkpoint tersimpan tapi progres nyaris diam (54,1% ->
# 55,4% dalam 5j35m) karena 84,78% panggilan compiler UNCACHEABLE
# (cacheable hanya 4.351/28.581, hit 100% dari yang cacheable).
# Manual ccache: kompilasi -fmodules tidak di-cache kecuali
# sloppiness=modules + direct mode + depend mode. Tambahkan keduanya;
# probe di bawah membuktikan/menolak hipotesis ini dalam 15 menit.
export CCACHE_SLOPPINESS=time_macros,include_file_mtime,include_file_ctime,pch_defines,locale,modules
export CCACHE_DEPEND=true
export CCACHE_BASEDIR=$PWD
python3 $SCRIPT_DIR/checkpoint.py restore || true
mkdir -p "$CCACHE_DIR"
if ! ccache -z; then echo "GERAL konfigurasi ccache tidak valid, berhenti sebelum compile"; exit 1; fi
echo "GERAL build mulai $(date -u +%FT%TZ) nproc=$(nproc)"; free -h | head -2; df -h / | tail -1
# Sisa anggaran compile: job 6 jam dikurangi setup yang sudah lewat dan
# cadangan +-25 menit untuk menyimpan checkpoint.
GERAL_NOW=$(date +%s)
GERAL_COMPILE_BUDGET=$((GERAL_BUILD_START + 20100 - GERAL_NOW))
if [ "$GERAL_COMPILE_BUDGET" -lt 3600 ]; then GERAL_COMPILE_BUDGET=3600; fi
echo "GERAL anggaran compile ${GERAL_COMPILE_BUDGET}s"
# Diagnostik flag compile sebenarnya dari file ninja hasil gn gen.
for GERAL_PAT in fmodules fmodule-file fprebuilt-module-path fprebuilt-implicit-modules Xclang ftime-trace; do
    echo "GERAL flag -$GERAL_PAT: $(grep -o -e "-$GERAL_PAT" out/Default/build.ninja out/Default/toolchain.ninja 2>/dev/null | wc -l) kemunculan"
done
# Probe 15 menit target base (C++ khas): bila mayoritas panggilan
# compiler tetap uncacheable, checkpoint antar-run tidak akan maju,
# jadi berhenti dini + simpan checkpoint + tampilkan alasan verbose
# ccache, daripada membakar 5,5 jam untuk progres ~1%.
timeout -k 30 900 autoninja -C out/Default base || true
ccache -s -v || true
GERAL_STATS=$(ccache -s 2>/dev/null)
GERAL_UNCACHEABLE=$(echo "$GERAL_STATS" | awk '/Uncacheable calls/ {print $3}')
GERAL_TOTALCALLS=$(echo "$GERAL_STATS" | awk '/Uncacheable calls/ {print $5}')
echo "GERAL probe ccache: uncacheable=${GERAL_UNCACHEABLE:-?} total=${GERAL_TOTALCALLS:-?}"
if [ -n "$GERAL_UNCACHEABLE" ] && [ -n "$GERAL_TOTALCALLS" ] && [ "$GERAL_TOTALCALLS" -ge 500 ] && [ $((GERAL_UNCACHEABLE * 2)) -gt "$GERAL_TOTALCALLS" ]; then
    echo "GERAL probe GAGAL: mayoritas panggilan compiler uncacheable, checkpoint ccache tidak efektif; berhenti dini, lihat alasan verbose ccache di atas"
    python3 $SCRIPT_DIR/checkpoint.py save || true
    exit 1
fi
echo "GERAL probe ccache lolos, lanjut compile penuh"
GERAL_NOW=$(date +%s)
GERAL_COMPILE_BUDGET=$((GERAL_BUILD_START + 20100 - GERAL_NOW))
if [ "$GERAL_COMPILE_BUDGET" -lt 3600 ]; then GERAL_COMPILE_BUDGET=3600; fi
echo "GERAL sisa anggaran compile ${GERAL_COMPILE_BUDGET}s"
# Run #11 gagal di [54993/62240] setelah 1j0m: bookmark_import_export_helper.o
# fatal error header generated bookmark_html_parser.mojom-forward.h tidak
# ditemukan. ccache hit 99,95% membuat CXX melaju jauh lebih cepat daripada
# run compile sungguhan, sehingga balapan dependensi generated-header yang
# tidak langsung di graph GN muncul. Perbaikan: generate target mojom itu
# dulu sebelum compile penuh, lalu autoninja diulang maks 3x bila gagal
# non-timeout (file generated lain yang balapan sudah ada di percobaan
# berikut), tetap di dalam anggaran checkpoint yang sama.
# Run #12: prebuild target mojom utuh menarik 30.532 action dan kena
# timeout 900s di [26818/30532] sebelum header ter-generate; 3x retry
# compile penuh gagal identik header yang sama tidak ditemukan (header
# memang tidak pernah ter-generate di graph compile utama). Bangun file
# header generated-nya langsung sebagai target ninja (subgraph minimal),
# lalu verifikasi file-nya benar-benar ada sebelum compile penuh.
GERAL_MOJOM_HDR=gen/components/user_data_importer/mojom/bookmark_html_parser.mojom-forward.h
timeout -k 30 1800 autoninja -C out/Default "$GERAL_MOJOM_HDR" || echo "GERAL prebuild header mojom gagal rc=$?"
if [ -f "out/Default/$GERAL_MOJOM_HDR" ]; then
    echo "GERAL header mojom ada: out/Default/$GERAL_MOJOM_HDR"
else
    echo "GERAL header mojom MASIH tidak ada sesudah prebuild; diagnostik target ninja:"
    (cd out/Default && ../../third_party/ninja/ninja -t targets all 2>/dev/null | grep -i bookmark_html_parser | head -20) || true
    grep -m 5 -n bookmark_html_parser out/Default/build.ninja || echo "GERAL bookmark_html_parser tidak ada di build.ninja"
    find out/Default/gen/components/user_data_importer -name '*.h' 2>/dev/null | head -20 || true
fi
GERAL_RC=1
for GERAL_ATTEMPT in 1 2 3; do
    GERAL_NOW=$(date +%s)
    GERAL_COMPILE_BUDGET=$((GERAL_BUILD_START + 20100 - GERAL_NOW))
    if [ "$GERAL_COMPILE_BUDGET" -lt 600 ]; then
        echo "GERAL anggaran compile habis sebelum percobaan $GERAL_ATTEMPT"
        break
    fi
    echo "GERAL compile percobaan $GERAL_ATTEMPT anggaran ${GERAL_COMPILE_BUDGET}s"
    timeout -k 60 "$GERAL_COMPILE_BUDGET" autoninja -C out/Default chrome_public_apk chrome_public_bundle
    GERAL_RC=$?
    if [ "$GERAL_RC" -eq 0 ]; then break; fi
    if [ "$GERAL_RC" -eq 124 ] || [ "$GERAL_RC" -eq 137 ]; then
        echo "GERAL compile kena batas anggaran (rc=$GERAL_RC), tidak diulang"
        break
    fi
    echo "GERAL compile percobaan $GERAL_ATTEMPT gagal rc=$GERAL_RC, mengulang autoninja"
done
ccache -s -v || true
if [ "$GERAL_RC" -ne 0 ]; then
    echo "GERAL compile belum selesai (rc=$GERAL_RC), menyimpan checkpoint ccache"
    python3 $SCRIPT_DIR/checkpoint.py save || true
    echo "GERAL checkpoint selesai; jalankan workflow lagi (runner ubuntu-latest) untuk melanjutkan"
    exit 1
fi
echo "GERAL autoninja selesai $(date -u +%FT%TZ)"; df -h / | tail -1
mv $(find out/Default/apks -name 'Chrome*.apk') out/tmp/$VERSION-arm64-v8a.apk
mv $(find out/Default/apks -name 'Chrome*.aab') out/tmp/$VERSION-arm64-v8a.aab

export PATH=$PWD/third_party/jdk/current/bin/:$PATH
export ANDROID_HOME=$PWD/third_party/android_sdk/public
sign_apk out/tmp/$VERSION-arm64-v8a.apk out/release/$VERSION-arm64-v8a.apk
sign_aab out/tmp/$VERSION-arm64-v8a.aab out/release/$VERSION-arm64-v8a.aab
# GERAL verify gate: APK diperiksa di runner sebelum publish.
bash $SCRIPT_DIR/verify-apk.sh out/release/$VERSION-arm64-v8a.apk || { echo "GERAL-ASSERT GAGAL: verify-apk"; exit 1; }
rm -rf $SCRIPT_DIR/keys
