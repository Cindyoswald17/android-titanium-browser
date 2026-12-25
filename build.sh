#!/bin/bash
source common.sh
set_keys
install_deps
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
echo "GERAL build mulai $(date -u +%FT%TZ) nproc=$(nproc)"; free -h | head -2; df -h / | tail -1
autoninja -C out/Default chrome_public_apk chrome_public_bundle
echo "GERAL autoninja selesai $(date -u +%FT%TZ)"; df -h / | tail -1
mv $(find out/Default/apks -name 'Chrome*.apk') out/tmp/$VERSION-arm64-v8a.apk
mv $(find out/Default/apks -name 'Chrome*.aab') out/tmp/$VERSION-arm64-v8a.aab

export PATH=$PWD/third_party/jdk/current/bin/:$PATH
export ANDROID_HOME=$PWD/third_party/android_sdk/public
sign_apk out/tmp/$VERSION-arm64-v8a.apk out/release/$VERSION-arm64-v8a.apk
sign_aab out/tmp/$VERSION-arm64-v8a.aab out/release/$VERSION-arm64-v8a.aab
rm -rf $SCRIPT_DIR/keys
