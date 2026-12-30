// Author: Mallrec
#include "UpdateModel.h"
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSettings>
#ifdef Q_OS_ANDROID
#include <QDir>
#include <QGuiApplication>
#include <QStandardPaths>
#include <QtConcurrent/QtConcurrentRun>
#endif

StoreRelease StoreRelease::parse(const QByteArray &json)
{
    const auto root = QJsonDocument::fromJson(json).object();
    const auto info = root.value("latest").toObject();
    StoreRelease release;
    release.code = info.value("versionCode").toInt();
    release.size = info.value("size").toInteger();
    release.version = info.value("version").toString().trimmed();
    release.notes = info.value("notes").toString().trimmed();
    release.sha256 = info.value("sha256").toString();
    release.signer = info.value("signer").toString();
    static const QRegularExpression digest(QStringLiteral("^[a-fA-F0-9]{64}$"));
    if (info.value("package").toString() != "com.mallrec.daily21"
        || release.code < 1 || release.version.isEmpty() || release.version.size() > 64
        || release.size <= 0 || release.size > 256LL * 1024 * 1024
        || !digest.match(release.sha256).hasMatch() || !digest.match(release.signer).hasMatch()
        || info.value("url").toString() != QStringLiteral("/store/download/com.mallrec.daily21/%1").arg(release.code))
        return {};
    return release;
}

UpdateModel::UpdateModel(QObject *parent) : QObject(parent)
{
    m_automatic = QSettings("Mallrec", "21-daily").value("updates/automatic", true).toBool();
#ifdef Q_OS_ANDROID
    // 新进程没有可继续的下载任务，清理上次安装或中断时留下的包。
    const auto cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    if (!cache.isEmpty()) {
        QDir updates(QDir(cache).filePath("updates"));
        for (const auto &file : updates.entryList({"21-daily.apk", "download-*.apk"}, QDir::Files))
            updates.remove(file);
    }
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState state) {
        if (state == Qt::ApplicationActive && (m_state == Ready || m_state == PermissionRequired))
            refreshInstallPermission();
    });
    m_progress.setInterval(100);
    connect(&m_progress, &QTimer::timeout, this, [this] {
        m_received = m_transfer.getField<jlong>("received");
        emit progressChanged();
    });
    connect(&m_watcher, &QFutureWatcher<QString>::finished, this, [this] {
        m_progress.stop();
        if (m_state == Checking)
            checked(m_watcher.result());
        else if (m_state == Downloading)
            downloaded(m_watcher.result());
    });
#endif
}

UpdateModel::~UpdateModel()
{
#ifdef Q_OS_ANDROID
    if (m_watcher.isRunning())
        m_transfer.callMethod<void>("cancel");
#endif
}

void UpdateModel::setAutomatic(bool enabled)
{
    if (enabled == m_automatic)
        return;
    m_automatic = enabled;
    QSettings("Mallrec", "21-daily").setValue("updates/automatic", enabled);
    emit automaticChanged();
}

void UpdateModel::setState(State state, const QString &message)
{
    m_state = state;
    m_message = message;
    emit changed();
}

void UpdateModel::check(bool silent)
{
    if (silent && (!m_automatic || m_state != Idle))
        return;
    if (m_state == Checking) {
        m_silent = false;
        return;
    }
    if (m_state == Ready || m_state == PermissionRequired || m_state == Available || m_state == Downloading) {
        emit updateOffered();
        return;
    }
#ifdef Q_OS_ANDROID
    m_silent = silent;
    m_transfer = QJniObject("com/mallrec/daily21/UpdateTransfer", "(Landroid/content/Context;)V",
                            QNativeInterface::QAndroidApplication::context().object());
    if (!m_transfer.isValid()) {
        setState(CheckError, tr("更新服务不可用"));
        return;
    }
    setState(Checking, tr("正在检查…"));
    m_watcher.setFuture(QtConcurrent::run([transfer = m_transfer, code = versionCode()] {
        return transfer.callObjectMethod("check", "(I)Ljava/lang/String;", jint(code)).toString();
    }));
#else
    setState(CheckError, tr("请在 Android 设备上检查更新"));
#endif
}

void UpdateModel::checked(const QString &result)
{
    if (m_silent && !m_automatic) {
        setState(Idle);
        return;
    }
    m_release = StoreRelease::parse(result.toUtf8());
    if (m_release.code == 0) {
        setState(m_silent ? Idle : CheckError, m_silent ? QString() : tr("检查失败，请检查网络后重试"));
    } else if (m_release.code <= versionCode()) {
        setState(Current, tr("已是最新版本"));
    } else {
        setState(Available, tr("发现新版本"));
        emit updateOffered();
    }
}

void UpdateModel::download()
{
#ifdef Q_OS_ANDROID
    if (m_state != Available && m_state != DownloadError)
        return;
    m_received = 0;
    emit progressChanged();
    setState(Downloading, tr("正在下载"));
    m_progress.start();
    m_watcher.setFuture(QtConcurrent::run([transfer = m_transfer, release = m_release] {
        auto sha = QJniObject::fromString(release.sha256);
        auto signer = QJniObject::fromString(release.signer);
        return transfer.callObjectMethod("download", "(IJLjava/lang/String;Ljava/lang/String;)Ljava/lang/String;",
            jint(release.code), jlong(release.size), sha.object(), signer.object()).toString();
    }));
#endif
}

void UpdateModel::cancel()
{
#ifdef Q_OS_ANDROID
    if (m_state != Downloading)
        return;
    m_progress.stop();
    m_transfer.callMethod<void>("cancel");
    // 下次检查会创建独立的下载对象，不复用已取消的请求。
    setState(Idle, tr("已取消下载"));
#endif
}

void UpdateModel::downloaded(const QString &result)
{
    if (result == "ready") {
        m_received = m_release.size;
        emit progressChanged();
        refreshInstallPermission();
#ifdef Q_OS_ANDROID
        if (m_state == Ready && QGuiApplication::applicationState() == Qt::ApplicationActive)
            install();
#endif
    } else if (result == "signer") {
        setState(SignatureMismatch, tr("签名不一致，无法覆盖安装。请勿卸载当前应用，以免丢失打卡记录。"));
    } else if (result == "storage") {
        setState(DownloadError, tr("存储空间不足或无法写入，请清理后重试"));
    } else if (result == "network") {
        setState(DownloadError, tr("下载中断，请检查网络后重试"));
    } else {
        setState(DownloadError, tr("安装包校验失败，已停止安装"));
    }
}

void UpdateModel::refreshInstallPermission()
{
#ifdef Q_OS_ANDROID
    if (m_transfer.callMethod<jboolean>("canInstall"))
        setState(Ready, tr("安装包已通过校验，点击继续安装。"));
    else
        setState(PermissionRequired, tr("安装包已通过校验。请在系统设置中允许此来源安装应用，然后返回继续安装。"));
#endif
}

void UpdateModel::install()
{
#ifdef Q_OS_ANDROID
    if (m_state != Ready && m_state != PermissionRequired)
        return;
    const auto result = m_transfer.callObjectMethod("install", "()Ljava/lang/String;").toString();
    if (result == "permission")
        refreshInstallPermission();
    else if (result == "opened")
        setState(Ready, tr("请在系统安装界面确认更新"));
    else if (result == "missing")
        setState(DownloadError, tr("安装包已被清理，请重新下载"));
    else
        setState(Ready, tr("无法打开安装界面，请检查系统安装设置"));
#endif
}
