# Author: Mallrec
# 供 setup.sh 和 build-android.sh 共用。只在当前脚本进程中设置环境。
env_file="${XDG_CONFIG_HOME:-$HOME/.config}/21-daily/android-env.sh"
if [[ -f "$env_file" ]]; then
    source "$env_file"
fi
source "$project_dir/requirements.txt"

export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_NDK_ROOT="${ANDROID_NDK_ROOT:-$ANDROID_HOME/ndk/$ANDROID_NDK_VERSION}"
export PATH="${JAVA_HOME:+$JAVA_HOME/bin:}$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
qt_base="${QT_INSTALL_DIR:-$HOME/Qt}"
qt_host="${QT_HOST_PATH:-${QT_ROOT:-$qt_base/$QT_VERSION/gcc_64}}"
qt_android="${QT_ANDROID_ROOT:-$qt_base/$QT_VERSION/android_arm64_v8a}"

check_android_tools() {
    local tool cmake_version
    for tool in cmake ninja java javac; do
        command -v "$tool" >/dev/null || { echo "找不到命令：$tool" >&2; return 1; }
    done
    cmake_version="$(cmake --version | awk 'NR == 1 {print $3}')"
    if ! printf '%s\n' 3.21 "$cmake_version" | sort -VC; then
        echo "需要 CMake 3.21 或更高版本，当前为 $cmake_version。" >&2
        return 1
    fi
    if [[ ! "$(javac -version 2>&1)" =~ ^javac[[:space:]]$JDK_MAJOR(\.|$) ]]; then
        echo "需要 JDK $JDK_MAJOR，请检查 JAVA_HOME。" >&2
        return 1
    fi
}

check_android_packages() {
    local path
    for path in "$qt_android/bin/qt-cmake" "$qt_host/bin/androiddeployqt" \
                "$ANDROID_NDK_ROOT/build/cmake/android.toolchain.cmake" \
                "$ANDROID_HOME/platforms/android-$ANDROID_SDK_VERSION/android.jar" \
                "$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS_VERSION/apksigner"; do
        if [[ ! -f "$path" ]]; then
            echo "缺少 $path，请运行 scripts/setup.sh。" >&2
            return 1
        fi
    done
    for path in "$qt_host" "$qt_android"; do
        if ! grep -Fxq "QT_VERSION = $QT_VERSION" "$path/mkspecs/qconfig.pri"; then
            echo "Qt 版本不匹配，需要 $QT_VERSION，请检查 $path。" >&2
            return 1
        fi
    done
    if ! grep -Eq '^[[:space:]]*QT_TARGET_ARCH = arm64$' "$qt_android/mkspecs/qconfig.pri"; then
        echo "需要 Qt Android ARM64 套件，请检查 $qt_android。" >&2
        return 1
    fi
    if ! grep -Fxq "Pkg.Revision = $ANDROID_NDK_VERSION" "$ANDROID_NDK_ROOT/source.properties"; then
        echo "需要 NDK $ANDROID_NDK_VERSION，请检查 ANDROID_NDK_ROOT。" >&2
        return 1
    fi
}
