<!-- Author: Mallrec -->

# 21-daily 应用架构

21-daily 是一款日常习惯养成应用。项目采用模块化单体架构，在一个应用中按职责分层，层内按业务组织代码。QML 负责展示和交互，C++ 实现页面状态、业务规则和数据访问。首要目标平台为 Android，日常开发和快速调试使用 Linux 桌面环境。

## 1. 当前状态与设计目标

| 范围 | 当前工程 | 目标架构 |
| --- | --- | --- |
| 启动 | `main.cpp` 组装 `HomeViewModel` 并加载 `Daily21.Main` | 在应用入口组装依赖并创建首页 |
| 界面 | 首页支持周历、月历、新建习惯、打卡和撤销 | MVVM、页面导航、统一主题和公共组件 |
| 构建 | CMake 3.21 起，Qt Quick 和 Android 工具链版本见 [requirements.txt](../requirements.txt) | 按模块限制编译依赖，核心模块使用 C++20 |
| 业务与存储 | C++ 用例、后台串行任务、SQLite 本地存储 | 标准 C++ 业务规则、本地 SQLite 存储 |
| 平台 | 已在 Linux 桌面启动，可构建 Android ARM64 APK | 优先验证 Android 真机运行，按需扩展到 iOS 和 Windows |

首版采用设备本地日期。每个习惯每天最多打卡一次，当天可以撤销。漏签不清零，累计天数不设上限。历史页面只显示当时已创建的习惯，累计天数计算到所选日为止。历史记录只读，日历上的圆点表示当日至少有一条打卡记录。

`HomeViewModel` 同时作为习惯列表模型。它将操作交给单线程任务池，工作线程在应用数据目录的 `habits.sqlite` 中按事务读写，主线程收到成功结果后刷新界面。数据库用 `(habit_id, day)` 联合主键防止重复打卡。应用恢复前台时刷新，前台运行时每 15 秒检查是否跨日。

后续章节描述目标架构和示例接口。导航、统计、设置等模块按需求逐步实现。

## 2. 技术选型

| 领域 | 选型 | 用途 |
| --- | --- | --- |
| 语言与构建 | C++20、CMake、Ninja | 编译业务库、Qt 模块和测试 |
| 界面 | Qt 6、Qt Quick、QML、Qt Quick Controls | 页面、控件、绑定和动画 |
| 开发环境 | Qt Creator、Qt 6.9.1 桌面套件 | Linux 开发与调试 |
| 本地存储 | Qt SQL、SQLite、QSettings | 业务记录、数据库迁移和轻量偏好 |
| 异步执行 | QThread、Qt Concurrent | 数据库工作线程、按需执行计算密集任务 |
| 网络 | Qt Network、QJsonDocument | 有远程服务需求时处理异步请求和 JSON |
| 平台能力 | Qt 平台接口、JNI、Java 或 Kotlin | 接入 Android 专属能力 |
| 日志与国际化 | QLoggingCategory、Qt Linguist | 分类日志与翻译资源 |
| 测试 | GoogleTest 或 Qt Test、Qt Quick Test | 业务规则、集成行为、界面交互 |
| 工程工具 | Git、clang-format、clang-tidy | 版本管理、代码格式和静态检查 |

## 3. 分层与依赖方向

```mermaid
flowchart TD
    View["QML 页面与组件"] -->|"用户操作"| VM["C++ ViewModel / ListModel"]
    VM -->|"属性和模型通知"| View
    VM -->|"提交任务"| Worker["异步执行适配器"]
    Worker --> UC["应用用例 UseCase"]
    UC --> Entity["领域实体与规则"]
    UC --> Repo["仓储接口 IHabitRepository"]
    UC --> Port["平台服务接口"]
    SQLiteRepo["SqliteHabitRepository"] -.->|"实现"| Repo
    SQLiteRepo --> DB[("SQLite")]
    Android["Android 平台适配器"] -.->|"实现"| Port
    Linux["Linux 平台适配器"] -.->|"实现"| Port
```

实线表示运行时调用或通知，虚线表示接口实现。应用入口负责选择具体实现，并通过构造函数把它们交给使用方。

| 层次 | 负责 | 依赖边界 |
| --- | --- | --- |
| 表现层 Presentation | QML、ViewModel、列表模型、加载与错误状态 | 通过用例访问业务，页面不执行 SQL |
| 应用层 Application | 组织一次业务操作，协调仓储与服务，返回结果 | 依赖领域对象和抽象接口，保持用例可独立测试 |
| 领域层 Domain | 习惯、打卡记录、进度计算与规则校验 | 仅依赖 C++ 标准库 |
| 基础设施层 Infrastructure | SQLite、配置存储、网络和日志 | 实现上层接口，不持有页面或 ViewModel |
| 平台适配 Platform | 通知、权限、系统生命周期等平台差异 | 实现应用层定义的平台服务接口 |
| 应用入口 App | 初始化、依赖组装、线程与退出顺序 | 知道各模块的具体实现，不承担业务判断 |

### CMake 目标

| 目标 | 直接依赖 |
| --- | --- |
| `daily_domain` | C++ 标准库 |
| `daily_application` | `daily_domain` |
| `daily_presentation` | `daily_application`、Qt Core、Qt QML、Qt Quick |
| `daily_infrastructure` | `daily_domain`、所需应用接口、Qt SQL，按需增加 Qt Network |
| `daily_platform` | 应用服务接口、Qt Core、目标平台 API |
| `21-daily` | 组装上述模块，承载 `Daily21` QML 模块和资源 |

每个目标只公开调用方需要的头文件。优先使用目标级的 `target_link_libraries` 和 `target_compile_features`，按照公开头文件是否暴露依赖选择 `PUBLIC` 或 `PRIVATE`。领域测试应能单独链接 `daily_domain`，无需启动 QML 引擎。

## 4. 目标目录

保留可执行文件名 `21-daily` 和 QML 模块名 `Daily21`。迁移入口文件时同步更新 CMake 资源路径和 QML 加载测试。目录按实际需求建立。

```text
21-daily/
├── CMakeLists.txt
├── CMakePresets.json
├── README.md
├── .gitignore
├── .clang-format
├── .clang-tidy
├── cmake/                          # 编译选项、依赖配置
├── src/
│   ├── app/                        # main.cpp、Application、AppContainer
│   ├── domain/
│   │   ├── common/                 # Result、Error
│   │   └── habit/                  # Habit、CheckInRecord、HabitRules、IHabitRepository
│   ├── application/
│   │   ├── habit/                  # CreateHabit、GetHabits、CheckIn、DeleteHabit 用例
│   │   ├── statistics/             # 统计查询
│   │   └── ports/                  # 时钟、通知等外部服务接口
│   ├── presentation/
│   │   ├── home/                   # HomeViewModel、HabitListModel
│   │   ├── habit/                  # HabitViewModel
│   │   ├── statistics/             # StatisticsViewModel
│   │   └── settings/               # SettingsViewModel
│   ├── infrastructure/
│   │   ├── database/               # 连接、事务、迁移
│   │   ├── repository/             # SqliteHabitRepository
│   │   ├── network/                # HTTP 客户端、接口适配
│   │   ├── storage/                # 偏好设置
│   │   └── logging/                # 日志分类和输出
│   └── platform/                   # android、linux，按需增加 ios、windows
├── qml/
│   ├── Main.qml
│   ├── navigation/                 # 页面栈、底部导航
│   ├── pages/                      # home、habit、statistics、settings
│   ├── components/                 # 按钮、卡片、输入框、弹窗、状态提示
│   └── theme/                      # 颜色、字体、间距、圆角和动画
├── resources/                      # 图标、图片、字体、翻译资源
├── android/                        # AndroidManifest.xml、原生代码和打包资源
├── tests/                          # 按层组织测试及测试替身
├── docs/                           # 架构、开发和数据库文档
└── scripts/                        # 构建与辅助脚本
```

## 5. MVVM 与界面组织

### 页面和 ViewModel

页面通过属性读取状态，通过方法提交用户意图。下面的片段展示目标接口，假设页面已经获得 `viewModel` 对象。

```qml
Button {
    text: viewModel.checkedIn ? qsTr("已打卡") : qsTr("立即打卡")
    enabled: !viewModel.checkedIn && !viewModel.loading
    onClicked: viewModel.checkIn()
}
```

`HabitViewModel` 通过 `Q_PROPERTY` 暴露 `checkedIn`、`loading` 和错误状态，通过 `Q_INVOKABLE` 暴露 `checkIn()`。状态变化时发出对应的 `NOTIFY` 信号。页面只展示结果，是否允许打卡由业务规则决定。

- 通过注册的 QML 类型和明确的页面属性传入依赖。由 C++ 创建的对象需要明确所有者。
- 动态列表使用 `QAbstractListModel`。以稳定的习惯 ID 执行操作，避免排序后把行号当成业务 ID。
- 插入、删除和修改时发送对应的模型通知。单条数据变化只更新受影响的行和角色。
- 页面覆盖加载、空数据、正常内容和失败状态。临时消息通过信号展示，需要跨页面恢复的业务状态从仓储重新读取。

### 导航、主题与组件

`ApplicationWindow` 承载根 `StackView`。主页面使用 `TabBar` 和 `StackLayout` 切换首页、统计和个人设置。详情、编辑等页面压入页面栈。返回时先关闭弹窗，再退出当前详情页，最后交给平台处理根页面返回行为。

主题统一提供颜色、排版、间距、圆角、阴影和动画参数。通过 QML 单例暴露语义化属性，例如 `Theme.background`、`Theme.textPrimary`。组件绑定这些属性，便于切换深浅主题。

公共组件从实际重复使用的控件中提取，优先考虑 `AppButton`、`AppTextField`、`AppCard`、`AppDialog`、`AppToast` 和空状态组件。页面使用布局和可用空间适配屏幕，当前的 390 × 844 仅作为桌面预览尺寸。界面文案使用 `qsTr()`，业务错误码在表现层转换为可翻译文案。

## 6. 业务规则与完整数据流

### 核心对象与接口

| 类型 | 职责 |
| --- | --- |
| `Habit` | 保存习惯标识、名称、目标等信息，维护自身约束 |
| `CheckInRecord` | 表达一次打卡，保留习惯 ID、业务日期和发生时间 |
| `HabitRules` | 判断打卡资格、计算进度等可独立测试的规则 |
| `CheckInUseCase` | 获取习惯、执行校验、请求保存并返回结果 |
| `IHabitRepository` | 描述业务需要的数据操作，约定写入的原子性 |
| `SqliteHabitRepository` | 负责 SQL、实体映射、事务和错误转换 |
| `MemoryHabitRepository` | 用于单元测试，模拟成功、重复写入和存储失败 |

以下是接口草图，省略类型定义和实现。`Result<T>` 表示成功值或业务错误，`std::optional` 表示一次成功查询可能没有匹配记录。

```cpp
class IHabitRepository
{
public:
    virtual ~IHabitRepository() = default;

    virtual Result<std::optional<Habit>> findById(HabitId id) = 0;
    virtual Result<std::vector<Habit>> findAll() = 0;
    virtual Result<void> save(const Habit& habit) = 0;
    virtual Result<void> addCheckIn(const CheckInRecord& record) = 0;
    virtual Result<void> remove(HabitId id) = 0;
};

class CheckInUseCase
{
public:
    explicit CheckInUseCase(IHabitRepository& repository)
        : m_repository(repository)
    {
    }

    Result<void> execute(HabitId id, std::chrono::year_month_day date);

private:
    IHabitRepository& m_repository;
};
```

日期作为明确的输入传给用例，便于覆盖跨日、月底和闰日。真实时间由应用边界提供。业务日期采用哪个时区、时区变化后如何解释历史记录，需要在确定打卡规则时一并约定。

### 示例流程：每日打卡

假设同一习惯在同一业务日最多成功打卡一次。

```mermaid
sequenceDiagram
    actor User as 用户
    participant Page as QML 页面
    participant VM as HabitViewModel
    participant Task as 工作线程
    participant UC as CheckInUseCase
    participant Repo as 仓储
    participant DB as SQLite

    User->>Page: 点击打卡
    Page->>VM: checkIn()
    VM-->>Page: loading = true
    VM->>Task: 提交习惯 ID 和日期
    Task->>UC: execute(id, date)
    UC->>Repo: 查询习惯
    Repo->>DB: 读取数据
    DB-->>Repo: 查询结果
    Repo-->>UC: 返回习惯或查询错误
    UC->>UC: 校验习惯与打卡规则
    alt 校验通过
        UC->>Repo: addCheckIn(record)
        Repo->>DB: 写入记录，提交或回滚
        DB-->>Repo: 成功、重复或写入失败
        Repo-->>UC: 转换为业务结果
    else 查询或校验失败
        UC->>UC: 构造错误结果
    end
    UC-->>Task: Result
    Task-->>VM: 回到主线程交付结果
    VM-->>Page: 结束加载，更新状态或提示错误
```

- **成功**。提交完成后更新详情和首页对应记录，并使相关统计失效或刷新。
- **重复打卡**。重新读取已保存的状态，保持进度不变，不重复计数。
- **写入失败**。保留上次确认的状态，解除加载状态，允许用户重试。
- **页面已关闭**。任务按其事务边界完成或回滚，不再访问已销毁的页面。再次进入时从仓储加载最新结果。

## 7. 依赖注入、线程与生命周期

### 对象组装

`main.cpp` 创建 Qt 应用，初始化日志和存储路径，再由 `AppContainer` 组装对象。具体实现由入口选择，业务对象通过构造函数声明所需接口。避免在业务代码中查找全局服务或调用全局单例。

| 生命周期 | 对象 | 管理方式 |
| --- | --- | --- |
| 应用级 | 配置、日志、平台服务、工作线程 | 应用入口持有，退出时按依赖顺序销毁 |
| 工作线程级 | 数据库连接、SQLite 仓储、使用该仓储的用例 | 在线程启动后创建，在所属线程关闭和释放 |
| 页面级 | ViewModel、列表模型 | 页面工厂创建并明确所有权，页面销毁后停止接收结果 |
| 操作级 | 输入、实体快照、结果 | 优先按值传递，避免跨线程共享可变对象 |

初始化时先完成数据库打开和迁移，再开放依赖数据库的操作。退出时先停止接收任务，处理在途写入，释放查询和连接，再退出工作线程。每次打卡都应及时持久化，不能依赖应用退出时统一保存。

### 异步与线程约束

- **主线程**负责 QML、ViewModel 和列表模型。耗时 I/O 不阻塞界面。
- **数据库工作线程**串行处理本地读写。连接在所属线程创建、使用和清理。跨线程传递值对象，禁止传递活动查询。
- **计算线程池**按需通过 Qt Concurrent 处理较大的统计计算，使用只读数据快照。
- **网络请求**通过 `QNetworkAccessManager` 异步执行，管理器和请求对象留在其所属线程。
- **结果回传**通过有接收者上下文的排队信号或回调更新界面。使用请求序号或业务 ID 检查结果是否仍适用于当前页面，防止旧请求覆盖新状态。

用例保持同步、可直接测试。异步执行适配器负责把调用投递给工作线程，再把结果送回主线程。ViewModel 不直接调用属于其他线程的仓储对象。

## 8. 存储、迁移与错误处理

优先实现离线可用的本地存储。首版不要求登录或依赖服务器。

| 数据 | 存储位置 |
| --- | --- |
| 习惯、打卡记录 | 应用数据目录中的 SQLite 数据库 |
| 主题、语言等偏好 | QSettings |
| 用户图片、导出文件 | 应用文件目录或用户选定位置 |
| 可重建的临时数据 | 缓存目录 |
| 登录凭据（如引入账户） | 平台安全存储 |
| 运行日志 | 分类输出，需要落盘时控制大小和保留周期 |

### 数据一致性

- 用版本号管理数据库结构，逐版本执行迁移。迁移失败时保留原数据，提供可诊断的错误。
- 同一次业务操作涉及多条写入时使用事务。写入失败必须回滚，提交成功后才通知界面成功。
- 使用参数绑定执行 SQL。根据实际查询建立索引，明确删除习惯时关联记录的处理策略。
- 如果采纳每日一次规则，将习惯 ID 和业务日期设为非空，并在数据库增加唯一约束。按钮禁用只负责交互反馈，数据库负责并发写入时的一致性。
- 优先从打卡记录计算进度。如果后续增加汇总缓存，应明确更新和重建方式，避免出现两套不一致的数据。

```sql
CREATE UNIQUE INDEX uq_check_in_habit_date
ON check_in_records (habit_id, check_in_date);
```

### 错误与日志

基础设施将数据库、网络和系统错误转换为稳定的错误类型。应用层区分未找到、规则冲突、存储失败等情况。表现层决定如何提示或重试。日志使用 `QLoggingCategory` 按模块分类，记录操作、错误码和必要上下文，避免输出凭据和用户填写的习惯内容。

## 9. Android 与跨平台适配

优先使用 Qt 的跨平台能力。涉及 Android 通知、权限、定时提醒、系统分享或后台任务时，在应用层定义所需能力，在 `src/platform/android/` 实现 C++ 适配器。需要调用原生 API 的代码集中放在 `android/src/`，由 JNI 连接。

以通知为例，应用用例依赖 `INotificationService`，Android 实现负责系统通知，Linux 开发环境可使用桌面实现或测试替身。接口应能表达权限被拒绝、平台不支持以及调用失败等结果。平台选择集中在构建配置和入口组装处。

Android 验证覆盖安装、冷启动、返回键、前后台切换、进程重建后的数据恢复、不同屏幕尺寸以及权限拒绝。Linux 桌面测试单独记录，Android 实机结果独立验收。

## 10. 编码与测试规范

### C++ 与 QML 约定

| 项目 | 约定 | 示例 |
| --- | --- | --- |
| 类型、枚举、QML 文件 | PascalCase | `HabitViewModel`、`HabitStatus`、`HomePage.qml` |
| 方法、局部变量 | camelCase | `checkIn()`、`habitName` |
| 成员变量 | `m_` 前缀 | `m_repository` |
| 常量 | `k` 前缀 | `kDefaultTargetDays` |
| 抽象接口 | `I` 前缀 | `IHabitRepository` |
| 命名空间 | 小写分层 | `daily::domain` |
| C++ 文件 | 与主要类型同名 | `Habit.h`、`Habit.cpp` |
| 缩进与文件头 | 4 个空格，新文件注明作者 | `Author: Mallrec` |

优先使用值语义和 RAII。独占所有权用 `std::unique_ptr`，确实需要共享所有权时使用 `std::shared_ptr`。QObject 采用明确的父子关系或单一所有者，避免两套机制同时释放对象。使用 `enum class`、`const`、`constexpr`、`override` 和恰当的 `noexcept` 表达接口约束。

### 测试策略

| 范围 | 重点场景 | 验证手段 |
| --- | --- | --- |
| 领域层 | 进度边界、日期切换、重复打卡规则 | 纯 C++ 单元测试 |
| 应用层 | 正常流程、习惯不存在、仓储失败 | 内存仓储、固定日期、可控错误 |
| 基础设施 | 唯一约束、事务回滚、旧版本升级、重启读取 | 临时 SQLite 数据库集成测试 |
| 表现层 | 加载状态复位、信号次数、旧结果丢弃、列表刷新 | Qt Test、QSignalSpy |
| QML | 按钮状态、导航、空页面、失败重试 | Qt Quick Test |
| Android | 打包安装、生命周期、权限和持久化 | 模拟器与真机验证 |

## 11. 分阶段实施

| 阶段 | 主要交付 | 完成标准 |
| --- | --- | --- |
| 1. 工程基础 | C++20、构建目标、入口组装、日志、测试入口、Android 工具链 | 桌面可启动，纯 C++ 测试可运行，Android 调试包可安装启动 |
| 2. UI 框架 | 主题、基础组件、页面导航、首个 ViewModel | 可操作示例页面，状态绑定和返回行为通过测试 |
| 3. 首条业务流程 | 创建习惯、列表、打卡、SQLite 持久化 | 离线可用，重启后记录仍在，重复提交和写入失败行为可验证 |
| 4. 工程完善 | 迁移、异常恢复、平台适配、性能检查、自动构建 | 旧数据可升级，关键场景有回归测试，可重复生成 Android 安装包 |
| 5. 按需扩展 | 数据导入导出、账户、同步、多设备或其他平台 | 每项需求单独定义数据规则、失败处理和验收条件 |

第一阶段优先验证端到端构建和最小测试。后续以一个可运行的业务流程为单位扩展，只在出现实际职责时新增模块和接口。
