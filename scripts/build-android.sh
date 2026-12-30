#!/usr/bin/env bash
# Author: Mallrec
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
    echo "用法：$0 [Debug|Release]（默认 Debug，Release 未签名）"
    echo "构建 Android ARM64 APK，可在 ~/.config/21-daily/android-env.sh 配置本机路径。"
    echo "环境变量：JAVA_HOME、ANDROID_HOME、ANDROID_NDK_ROOT、QT_ANDROID_ROOT、QT_HOST_PATH、JOBS"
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

"$qt_android/bin/qt-cmake" -S "$project_dir" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE="$build_type" \
    -DQT_HOST_PATH="$qt_host" \
    -DANDROID_SDK_ROOT="$ANDROID_HOME" \
    -DANDROID_NDK_ROOT="$ANDROID_NDK_ROOT"
cmake --build "$build_dir" --target apk --parallel "${JOBS:-$(nproc)}"

apk="$build_dir/android-build/21-daily.apk"
[[ -s "$apk" ]] || { echo "找不到生成的 APK：$apk" >&2; exit 1; }
echo "APK：$apk"
if [[ "$build_type" == Release ]]; then
    echo "Release 包未签名，正式签名后才可安装。"
fi
