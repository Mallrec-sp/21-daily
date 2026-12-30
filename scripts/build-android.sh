#!/usr/bin/env bash
# Author: Mallrec
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
    echo "用法：$0 [Debug|Release]（默认 Debug，Release 自动签名并验证）"
    echo "构建 Android ARM64 APK，可在 ~/.config/21-daily/android-env.sh 配置本机路径。"
    echo "环境变量：JAVA_HOME、ANDROID_HOME、ANDROID_NDK_ROOT、QT_ANDROID_ROOT、QT_HOST_PATH、JOBS、DAILY21_SIGNING_DIR"
}

if (( $# > 1 )); then
    usage >&2
    exit 2
fi
case "${1:-Debug}" in
    Debug|debug) build_type=Debug ;;
    Release|release) build_type=Release ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

source "$project_dir/scripts/android-env.sh"
check_android_tools
check_android_packages
build_dir="$project_dir/build-android-${build_type,,}"

if [[ "$build_type" == Release ]]; then
    tools="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS_VERSION"
    signing_dir="${DAILY21_SIGNING_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/21-daily/signing}"
    keystore="$signing_dir/release.p12"
    password_file="$signing_dir/release.pass"
    # 只固定公开证书指纹，防止误用其他密钥导致无法覆盖升级。
    release_cert=08bb245e2473b5bf85f597231c08a09dd50d1885799006e6c2c7cdc14f2ec1b0
    if [[ ! -s "$keystore" || ! -s "$password_file" ]]; then
        echo "缺少正式签名文件，请从备份恢复 $signing_dir 下的 release.p12 和 release.pass。" >&2
        exit 1
    fi
    fingerprint="$(keytool -exportcert -keystore "$keystore" -alias daily21-release \
        -storepass:file "$password_file" | sha256sum | cut -d' ' -f1)"
    if [[ "$fingerprint" != "$release_cert" ]]; then
        echo "正式签名证书指纹不匹配，请检查 $signing_dir。" >&2
        exit 1
    fi
fi

"$qt_android/bin/qt-cmake" -S "$project_dir" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE="$build_type" \
    -DQT_HOST_PATH="$qt_host" \
    -DANDROID_SDK_ROOT="$ANDROID_HOME" \
    -DANDROID_NDK_ROOT="$ANDROID_NDK_ROOT"
cmake --build "$build_dir" --target apk --parallel "${JOBS:-$(nproc)}"

apk="$build_dir/android-build/21-daily.apk"
[[ -s "$apk" ]] || { echo "找不到生成的 APK：$apk" >&2; exit 1; }
if [[ "$build_type" == Release ]]; then
    # 只在验签通过后将 APK 放回发布路径，保留 Gradle 的原始产物。
    signing_tmp="$(mktemp -d "$build_dir/.signing.XXXXXXXX")"
    unsigned="$signing_tmp/unsigned.apk"
    signed="$signing_tmp/signed.apk"
    trap 'rm -f -- "$unsigned" "$signed"; rmdir -- "$signing_tmp"' EXIT
    mv -- "$apk" "$unsigned"
    "$tools/zipalign" -c -P 16 4 "$unsigned"
    "$tools/apksigner" sign --ks "$keystore" --ks-key-alias daily21-release \
        --ks-pass "file:$password_file" --v4-signing-enabled false --out "$signed" "$unsigned"
    certs="$("$tools/apksigner" verify --print-certs "$signed")"
    grep -Fxq "Signer #1 certificate SHA-256 digest: $release_cert" <<<"$certs" || {
        echo "APK 签名证书校验失败。" >&2
        exit 1
    }
    mv -- "$signed" "$apk"
    echo "Release 正式签名验证通过。"
fi
echo "APK：$apk"
