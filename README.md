# 日常习惯养成软件

21-daily 使用 Qt Quick 和 C++ 开发，支持在 Linux x86_64 上编译桌面程序和 Android ARM64 安装包。

## 首页与打卡

- 点击推荐卡片或“新建习惯”，填写名称、选择图标并保存。
- 点击未完成的习惯打卡。左滑已打卡的卡片，点击“取消打卡”撤销。按设备本地日期每天记录一次，累计天数不限。
- 长按今天的习惯卡片，选择“删除”后从今天起移除该习惯及今天的打卡。此前的打卡记录保留，重新创建同名习惯会从零开始累计。
- 点击年月切换周历和月历，左右滑动或点击箭头翻页。日期下方的圆点表示当天有打卡记录。可跨年查看历史记录或预览未来的习惯，只有今天可以新建习惯、打卡和撤销。点击“今天”返回。
- 习惯和记录离线保存在应用数据目录的 `habits.sqlite` 中。

## 设置与在线更新

点击首页右下角的齿轮进入设置，可查看版本号、应用介绍和数据说明。Android 版从 0.2.0 起支持通过 [Mallrec Store](https://mallrec.xyz/store/#/app/com.mallrec.daily21) 更新。使用 0.1.0 的用户首次需手动安装同一签名的新版 APK，保留原应用即可覆盖升级。

- 启动时默认自动检查版本，可在设置中关闭。没有新版本或联网失败时不会弹窗。点击“检查更新”可手动查询。检查时会发送应用包名和版本号，打卡记录留在本机。
- 发现新版本后可查看更新说明和安装包大小，选择“稍后再说”或“立即更新”。下载过程中可以取消。
- 下载完成后核对文件大小、SHA-256、包名、版本号和签名。校验通过后由 Android 系统确认安装。首次更新如需授权，点击“去授权”，允许此来源安装应用，再返回点击“继续安装”。

发布新版时，同步修改 `CMakeLists.txt` 中的 `project` 版本和 `DAILY_VERSION_CODE`。应用按递增的整数版本号判断更新。构建后需将正式签名的 Release APK 和更新说明发布到商店，单独构建不会上线。

## 编译

在项目根目录执行以下命令。首次在新电脑上构建时，先完成[环境配置](#首次配置)。

### Linux 桌面版

```bash
./scripts/build.sh           # 编译 Debug 版
./build-debug/21-daily       # 启动 Debug 版
```

编译并运行 Release 版时，使用对应的输出目录。

```bash
./scripts/build.sh Release
./build-release/21-daily
```

桌面版默认构建 Qt Test 测试。编译 Debug 版后可运行以下命令检查打卡规则、日历和 SQLite 存储。

```bash
ctest --test-dir build-debug --output-on-failure
```

### Android APK

```bash
./scripts/setup.sh --check          # 检查环境，不下载依赖
./scripts/build-android.sh          # 编译 Debug APK
./scripts/build-android.sh Release  # 编译 Release APK，自动签名并验证
```

| 用途 | APK 路径 | 签名状态 |
| --- | --- | --- |
| 手机调试 | `build-android-debug/android-build/21-daily.apk` | 已使用调试签名，可安装测试 |
| 正式发布 | `build-android-release/android-build/21-daily.apk` | 已验证正式签名，可安装 |

两个 APK 的文件名相同，请按目录区分。包名为 `com.mallrec.daily21`，目标架构为 `arm64-v8a`。首次打包时，Gradle 会联网下载依赖。

两个平台的构建脚本都默认编译 Debug 版，重复运行会复用已有构建目录。可用 `JOBS` 限制并行编译任务数，例如 `JOBS=4 ./scripts/build-android.sh`。

### Android 正式签名

Debug 构建无需正式密钥。Release 构建默认从 `~/.config/21-daily/signing/` 读取密钥库 `release.p12` 和密码文件 `release.pass`。设置了 `XDG_CONFIG_HOME` 时，配置根目录随之改变。也可以用 `DAILY21_SIGNING_DIR` 直接指定签名目录。

请将这两个文件保存在仓库外，做好加密备份，切勿提交到 Git。换电脑时从备份恢复原文件。脚本只保存公开证书的 SHA-256 指纹，缺少签名文件或证书不匹配时会停止构建。

Debug 和 Release 包名相同、签名不同，无法相互覆盖安装。若要保留已有打卡记录，请使用另一台设备或单独的模拟器测试，卸载会清除本地数据。

### 在 Android 模拟器上安装 APK

在支持 KVM 的 Linux x86_64 电脑上，先按下方说明配置 JDK 和 Android SDK。首次运行以下命令，下载 Android 15 系统镜像并创建 Pixel 7 虚拟手机 `Daily21_API35`。

```bash
./scripts/emulator.sh --setup
```

之后按需选用以下命令。安装时会自动启动这台虚拟手机，已连接的真机不会收到安装命令。

```bash
./scripts/emulator.sh                           # 只打开虚拟手机
./scripts/emulator.sh --install                 # 安装并启动已编译的 21-daily Debug APK
./scripts/emulator.sh --install "/path/app.apk" # 安装其他已签名的 APK
```

修改代码后，运行 `./scripts/build-android.sh && ./scripts/emulator.sh --install` 重新编译并覆盖安装，保留模拟器内的应用数据。

## 首次配置

[requirements.txt](requirements.txt) 使用 `名称=版本` 格式，由构建脚本和 CMake 读取。请用 `./scripts/setup.sh` 安装清单中的 Qt 和 Android 组件，无需运行 `pip install -r`。

| 组件 | 项目版本 | 准备方式 |
| --- | --- | --- |
| Qt 桌面及 Android ARM64 套件 | 6.9.1 | `setup.sh` 调用 `aqt` 安装 |
| JDK | 17 | 自行安装 |
| Android SDK Platform | 35 | `setup.sh` 调用 `sdkmanager` 安装 |
| Android Build Tools | 35.0.1 | 同上 |
| Android NDK | 27.2.12479018 | 同上 |

### 准备基础工具

在 Linux x86_64 上准备 Bash、CMake 3.21 或更高版本、Ninja、C++ 编译器和 Qt 桌面运行库。**如果只编译桌面版，并且已有对应版本的 Qt 桌面套件，可直接运行 `./scripts/build.sh`，无需安装 Android 工具链。**

完整配置还需要 JDK 17 和 Android SDK Command-line Tools。确保 `java`、`javac` 和 `sdkmanager` 可用。缺少 Qt 套件时，先用 `pipx install aqtinstall` 安装 `aqt`。

### 配置本机路径

默认在 `~/Qt` 和 `~/Android/Sdk` 下查找工具链。使用其他路径时，可设置环境变量，或将以下示例按实际路径修改后写入 `~/.config/21-daily/android-env.sh`。安装脚本和 Android 构建脚本会自动读取该文件。

```bash
export JAVA_HOME="$HOME/jdk-17"
export ANDROID_HOME="$HOME/Android/Sdk"
```

如需自定义 Qt 安装根目录，可在终端导出 `QT_INSTALL_DIR`。也可用 `QT_ROOT` 指定桌面套件、`QT_ANDROID_ROOT` 指定 Android ARM64 套件、`ANDROID_NDK_ROOT` 指定 NDK。自定义路径中的版本应与清单一致。

### 安装并检查依赖

```bash
./scripts/setup.sh
./scripts/setup.sh --check
```

安装脚本会跳过已有组件。首次安装 Android SDK 组件时，按提示阅读并确认许可协议。检查通过后，按上面的[编译步骤](#编译)选择目标平台。
