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
export CCACHE_DIR=$HOME/.ccache-geral
export CCACHE_MAXSIZE=10G
export CCACHE_COMPILERCHECK=content
export CCACHE_NOHASHDIR=true # run #5 gagal: CCACHE_HASHDIR=false ditolak ccache (boolean tidak valid)
export CCACHE_SLOPPINESS=time_macros,include_file_mtime,include_file_ctime,pch_defines,locale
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
timeout -k 60 "$GERAL_COMPILE_BUDGET" autoninja -C out/Default chrome_public_apk chrome_public_bundle
GERAL_RC=$?
ccache -s || true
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
rm -rf $SCRIPT_DIR/keys
