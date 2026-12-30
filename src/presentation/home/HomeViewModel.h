// Author: Mallrec
#pragma once

#include "application/habit/HabitService.h"
#include <QAbstractListModel>
#include <QDate>
#include <QThreadPool>
#include <QTimer>
#include <QtQml/qqmlregistration.h>
#include <functional>

class HomeViewModel final : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Created by the application")
    Q_PROPERTY(int count READ rowCount NOTIFY changed)
    Q_PROPERTY(int completed READ completed NOTIFY changed)
    Q_PROPERTY(QString monthLabel READ monthLabel NOTIFY changed)
    Q_PROPERTY(QString dayLabel READ dayLabel NOTIFY changed)
    Q_PROPERTY(QVariantList days READ days NOTIFY changed)
    Q_PROPERTY(QVariantList monthDays READ monthDays NOTIFY changed)
    Q_PROPERTY(bool expanded READ expanded NOTIFY changed)
    Q_PROPERTY(bool isToday READ isToday NOTIFY changed)
    Q_PROPERTY(bool isFuture READ isFuture NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
public:
    using Runner = std::function<daily::Snapshot(const daily::Request &)>;
    using Clock = std::function<QDate()>;
    explicit HomeViewModel(Runner run, Clock clock = QDate::currentDate);
    ~HomeViewModel() override;

    enum Role { Name = Qt::UserRole + 1, Icon, TotalDays, Checked, Id };
    int rowCount(const QModelIndex &parent = {}) const override;
    QHash<int, QByteArray> roleNames() const override;
    QVariant data(const QModelIndex &index, int role) const override;
    int completed() const;
    QString monthLabel() const;
    QString dayLabel() const;
    QVariantList days() const { return calendarDays(m_selected, m_expanded); }
    QVariantList monthDays() const { return calendarDays(m_selected, true); }
    bool expanded() const { return m_expanded; }
    bool isToday() const { return m_selected == m_today; }
    bool isFuture() const { return m_selected > m_today; }
    bool busy() const { return m_busy; }
    QString error() const { return m_error; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void selectDay(int index);
    Q_INVOKABLE void goToday();
    Q_INVOKABLE QVariantList adjacentDays(int direction) const;
    Q_INVOKABLE void shift(int direction);
    Q_INVOKABLE void toggleMonth();
    Q_INVOKABLE void createHabit(const QString &name, int icon);
    Q_INVOKABLE void toggleHabit(int row);
    Q_INVOKABLE void removeHabit(qint64 habitId);
    Q_INVOKABLE void clearError();

signals:
    void changed();
    void busyChanged();
    void errorChanged();
    void created();

private:
    QDate adjacentDate(int direction) const;
    QVariantList calendarDays(QDate selected, bool expanded) const;
    void load(QDate date, daily::Request request = {});
    void apply(daily::Snapshot snapshot, daily::HabitId toggledId);
    void errorMessage(daily::Failure failure);
    Runner m_run;
    Clock m_clock;
    QThreadPool m_pool;
    QTimer m_timer;
    QDate m_today, m_selected;
    bool m_expanded = false;
    bool m_busy = false;
    bool m_refreshPending = false;
    QString m_error;
    daily::Snapshot m_snapshot;
};
