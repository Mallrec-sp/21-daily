// Author: Mallrec
#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>
#ifdef Q_OS_ANDROID
#include <QFutureWatcher>
#include <QJniObject>
#include <QTimer>
#endif

struct StoreRelease
{
    int code = 0;
    qint64 size = 0;
    QString version, notes, sha256, signer;
    static StoreRelease parse(const QByteArray &json);
};

class UpdateModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(State state READ state NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(int versionCode READ versionCode CONSTANT)
    Q_PROPERTY(QString latest READ latest NOTIFY changed)
    Q_PROPERTY(QString notes READ notes NOTIFY changed)
    Q_PROPERTY(qint64 size READ size NOTIFY changed)
    Q_PROPERTY(qint64 received READ received NOTIFY progressChanged)
    Q_PROPERTY(bool automatic READ automatic WRITE setAutomatic NOTIFY automaticChanged)

public:
    enum State { Idle, Checking, Current, Available, Downloading, PermissionRequired, Ready,
                 CheckError, DownloadError, SignatureMismatch };
    Q_ENUM(State)
    explicit UpdateModel(QObject *parent = nullptr);
    ~UpdateModel() override;
    State state() const { return m_state; }
    QString message() const { return m_message; }
    QString version() const { return QStringLiteral(DAILY_VERSION_NAME); }
    int versionCode() const { return DAILY_VERSION_CODE; }
    QString latest() const { return m_release.version; }
    QString notes() const { return m_release.notes; }
    qint64 size() const { return m_release.size; }
    qint64 received() const { return m_received; }
    bool automatic() const { return m_automatic; }
    void setAutomatic(bool enabled);

    Q_INVOKABLE void check(bool silent);
    Q_INVOKABLE void download();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void install();

signals:
    void changed();
    void automaticChanged();
    void progressChanged();
    void updateOffered();

private:
    void setState(State state, const QString &message = {});
    void checked(const QString &result);
    void downloaded(const QString &result);
    void refreshInstallPermission();
    State m_state = Idle;
    QString m_message;
    StoreRelease m_release;
    bool m_automatic = true;
    bool m_silent = false;
    qint64 m_received = 0;
#ifdef Q_OS_ANDROID
    QJniObject m_transfer;
    QFutureWatcher<QString> m_watcher;
    QTimer m_progress;
#endif
};
