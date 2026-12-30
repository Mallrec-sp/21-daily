#!/usr/bin/env bash
# Author: Mallrec
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
    echo "用法：$0 [Debug|Release]（默认 Debug）"
    echo "可选环境变量：QT_ROOT 指定 Qt 安装目录，JOBS 指定并行编译任务数。"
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

build_dir="$project_dir/build-${build_type,,}"
source "$project_dir/requirements.txt"
qt_root="${QT_ROOT:-${QT_INSTALL_DIR:-$HOME/Qt}/$QT_VERSION/gcc_64}"
if [[ ! -f "$qt_root/lib/cmake/Qt6/Qt6Config.cmake" ]]; then
    echo "找不到 Qt $QT_VERSION，请检查 QT_ROOT 或运行 scripts/setup.sh。" >&2
    exit 1
fi
qt_root="$(cd -- "$qt_root" && pwd)"

# 重新查找 Qt 组件，避免切换套件后混用旧的 qmlcachegen 和新头文件。
cmake -S "$project_dir" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE="$build_type" -U 'Qt6*_DIR' -DCMAKE_PREFIX_PATH="$qt_root"
cmake --build "$build_dir" --parallel "${JOBS:-$(nproc)}"
echo "编译完成：$build_dir/21-daily"
