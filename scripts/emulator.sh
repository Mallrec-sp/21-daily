#!/usr/bin/env bash
# Author: Mallrec
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$project_dir/scripts/android-env.sh"
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"
avd="Daily21_API35"
image="system-images;android-35;google_apis;x86_64"

usage() {
    echo "用法：$0 [--setup | --install [APK]]"
    echo "无参数时打开 $avd。--setup 安装模拟器并创建虚拟手机。"
    echo "--install 安装并启动 21-daily 调试包，指定 APK 时只安装该文件。"
}

fail() {
    echo "$*" >&2
    exit 1
}

case "${1:-}" in
    --help|-h) usage; exit 0 ;;
    --setup) (( $# == 1 )) || fail "请单独使用 --setup" ;;
    --install)
        (( $# <= 2 )) || fail "请指定单个 APK"
        apk="${2:-$project_dir/build-android-debug/android-build/21-daily.apk}"
        [[ -f "$apk" ]] || fail "找不到 $apk，请检查路径或先运行 ./scripts/build-android.sh"
        apk="$(realpath -- "$apk")"
        ;;
    "") ;;
    *) usage >&2; exit 2 ;;
esac

if [[ "${1:-}" == --setup ]]; then
    [[ "$(uname -m)" == x86_64 ]] || fail "此虚拟设备需要 x86_64 主机"
    packages=()
    [[ -x "$ANDROID_HOME/emulator/emulator" ]] || packages+=(emulator)
    [[ -x "$ANDROID_HOME/platform-tools/adb" ]] || packages+=(platform-tools)
    [[ -f "$ANDROID_HOME/system-images/android-35/google_apis/x86_64/system.img" ]] || packages+=("$image")
    if (( ${#packages[@]} )); then
        sdkmanager --sdk_root="$ANDROID_HOME" "${packages[@]}"
    fi
    emulator -accel-check
    if ! emulator -list-avds | grep -Fxq "$avd"; then
        avdmanager create avd --name "$avd" --package "$image" --device pixel_7 <<<no
    fi
    echo "虚拟手机已就绪：$avd"
    exit 0
fi

emulator -list-avds | grep -Fxq "$avd" || fail "请先运行 ./scripts/emulator.sh --setup"
adb start-server

# 按 AVD 名称定位目标。即使同时连接了真机或其他模拟器，也只向本项目的虚拟手机安装。
find_phone() {
    local device name
    while read -r device; do
        name="$(timeout 3 adb -s "$device" emu avd name 2>/dev/null | tr -d '\r' | sed -n '1p')" || continue
        if [[ "$name" == "$avd" ]]; then
            echo "$device"
            return 0
        fi
    done < <(adb devices | awk '$1 ~ /^emulator-[0-9]+$/ {print $1}')
    return 1
}

if ! serial="$(find_phone)"; then
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/21-daily"
    mkdir -p "$cache"
    log="$cache/emulator.log"
    echo "正在启动 $avd，日志位于 $log"
    nohup "$ANDROID_HOME/emulator/emulator" -avd "$avd" -memory 3072 -cores 4 \
        -gpu auto -no-boot-anim -timezone Asia/Shanghai >"$log" 2>&1 </dev/null &
    pid=$!
    for ((i=0; i<90; ++i)); do
        if serial="$(find_phone)"; then break; fi
        kill -0 "$pid" 2>/dev/null || fail "模拟器启动失败，请查看 $log"
        sleep 1
    done
    [[ -n "$serial" ]] || fail "未找到 $avd，请查看 $log"
fi
echo "$avd ($serial)"
[[ "${1:-}" == --install ]] || exit 0

for ((i=0; i<180; ++i)); do
    if [[ "$(adb -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; then
        [[ "$(find_phone)" == "$serial" ]] || fail "虚拟手机连接已变化，请重试"
        adb -s "$serial" install -r "$apk"
        if (( $# == 1 )); then
            adb -s "$serial" shell am start -W -n com.mallrec.daily21/.DailyActivity
        fi
        exit 0
    fi
    sleep 1
done
fail "等待 Android 开机超时，请查看虚拟手机窗口"
