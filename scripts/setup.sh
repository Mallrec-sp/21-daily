#!/usr/bin/env bash
# Author: Mallrec
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
usage() {
    echo "用法：$0 [--check]"
    echo "按 requirements.txt 安装缺少的 Qt 和 Android 组件。--check 仅检查。"
}
if (( $# > 1 )); then
    usage >&2
    exit 2
fi
case "${1:-}" in
    --check|'') ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

source "$project_dir/scripts/android-env.sh"
check_android_tools

install_qt() {
    local target="$1" arch="$2" path="$3"
    if [[ -f "$path/bin/qt-cmake" ]]; then
        return
    fi
    if [[ "${path%/}" != "${qt_base%/}/$QT_VERSION/${arch#linux_}" ]]; then
        echo "自定义 Qt 路径缺少 qt-cmake：$path" >&2
        exit 1
    fi
    command -v aqt >/dev/null || { echo "请先安装 aqt：pipx install aqtinstall" >&2; exit 1; }
    # aqt 会在当前目录写日志，放到 Qt 安装目录中。
    mkdir -p "$qt_base"
    (cd "$qt_base" && aqt install-qt linux "$target" "$QT_VERSION" "$arch" -O "$PWD")
}

if [[ "${1:-}" != --check ]]; then
    install_qt desktop linux_gcc_64 "$qt_host"
    install_qt android android_arm64_v8a "$qt_android"
    packages=()
    [[ -f "$ANDROID_HOME/platforms/android-$ANDROID_SDK_VERSION/android.jar" ]] ||
        packages+=("platforms;android-$ANDROID_SDK_VERSION")
    [[ -f "$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS_VERSION/apksigner" ]] ||
        packages+=("build-tools;$ANDROID_BUILD_TOOLS_VERSION")
    if [[ ! -f "$ANDROID_NDK_ROOT/build/cmake/android.toolchain.cmake" ]]; then
        if [[ "$ANDROID_NDK_ROOT" != "$ANDROID_HOME/ndk/$ANDROID_NDK_VERSION" ]]; then
            echo "自定义 ANDROID_NDK_ROOT 无效：$ANDROID_NDK_ROOT" >&2
            exit 1
        fi
        packages+=("ndk;$ANDROID_NDK_VERSION")
    fi
    if (( ${#packages[@]} )); then
        command -v sdkmanager >/dev/null || { echo "请先安装 Android SDK Command-line Tools。" >&2; exit 1; }
        sdkmanager --sdk_root="$ANDROID_HOME" "${packages[@]}"
    fi
fi

check_android_packages
echo "环境检查通过：Qt $QT_VERSION（Linux / Android ARM64），JDK $JDK_MAJOR"
echo "Android SDK $ANDROID_SDK_VERSION，NDK $ANDROID_NDK_VERSION，Build Tools $ANDROID_BUILD_TOOLS_VERSION"
