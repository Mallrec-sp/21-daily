// Author: Mallrec
#include "HomeViewModel.h"

#include <QSet>
#include <algorithm>
#include <optional>
#include <utility>

namespace {
QDate gridStart(QDate day, bool expanded)
{
    if (expanded)
        day = QDate(day.year(), day.month(), 1);
    return day.addDays(1 - day.dayOfWeek());
}

int gridSize(QDate day, bool expanded)
{
    if (!expanded)
        return 7;
    const QDate end(day.year(), day.month(), day.daysInMonth());
    return int(gridStart(day, true).daysTo(end.addDays(7 - end.dayOfWeek()))) + 1;
}

daily::Day iso(QDate day)
{
    return day.toString(Qt::ISODate).toStdString();
}
}

HomeViewModel::HomeViewModel(Runner run, Clock clock)
    : m_run(std::move(run)), m_clock(std::move(clock)), m_today(m_clock()), m_selected(m_today)
{
    m_pool.setMaxThreadCount(1);
    connect(&m_timer, &QTimer::timeout, this, [this] {
        if (m_today != m_clock())
            refresh();
    });
    m_timer.start(15000);
    refresh();
}

HomeViewModel::~HomeViewModel()
{
    m_pool.waitForDone();
}

int HomeViewModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_snapshot.habits.size());
}

QHash<int, QByteArray> HomeViewModel::roleNames() const
{
    return {{Name, "habitName"}, {Icon, "habitIcon"}, {TotalDays, "totalDays"},
            {Checked, "done"}, {Id, "habitId"}};
}

QVariant HomeViewModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= rowCount())
        return {};
    const auto &habit = m_snapshot.habits[index.row()];
    switch (role) {
    case Name: return QString::fromStdString(habit.name);
    case Icon: return habit.icon;
    case TotalDays: return habit.totalDays;
    case Checked: return habit.checked;
    case Id: return qlonglong(habit.id);
    default: return {};
    }
}

int HomeViewModel::completed() const
{
    return int(std::count_if(m_snapshot.habits.begin(), m_snapshot.habits.end(),
                             [](const auto &habit) { return habit.checked; }));
}

QString HomeViewModel::monthLabel() const
{
    return m_selected.toString(tr("yyyy年M月"));
}

QString HomeViewModel::dayLabel() const
{
    return isToday() ? tr("今日") : m_selected.toString(tr("M月d日"));
}

QVariantList HomeViewModel::calendarDays(QDate selected, bool expanded) const
{
    QSet<QString> marks;
    for (const auto &day : m_snapshot.markedDays)
        marks.insert(QString::fromStdString(day));
    QVariantList result;
    const auto first = gridStart(selected, expanded);
    const int count = gridSize(selected, expanded);
    for (int i = 0; i < count; ++i) {
        const auto day = first.addDays(i);
        result.append(QVariantMap{{"number", day.day()}, {"label", day.toString(Qt::ISODate)},
            {"selected", day == selected}, {"today", day == m_today},
            {"outside", expanded && day.month() != selected.month()},
            {"marked", marks.contains(day.toString(Qt::ISODate))}});
    }
    return result;
}

void HomeViewModel::selectDay(int index)
{
    if (index < 0 || index >= gridSize(m_selected, m_expanded))
        return;
    load(gridStart(m_selected, m_expanded).addDays(index));
}

QDate HomeViewModel::adjacentDate(int direction) const
{
    if (direction != -1 && direction != 1)
        return {};
    const auto next = m_expanded ? m_selected.addMonths(direction) : m_selected.addDays(7 * direction);
    return next.year() >= 1 && next.year() <= 9999 ? next : QDate{};
}

QVariantList HomeViewModel::adjacentDays(int direction) const
{
    const auto next = adjacentDate(direction);
    return next.isValid() ? calendarDays(next, m_expanded) : QVariantList{};
}

void HomeViewModel::shift(int direction)
{
    load(adjacentDate(direction));
}

void HomeViewModel::toggleMonth()
{
    m_expanded = !m_expanded;
    emit changed();
}

void HomeViewModel::goToday()
{
    load(m_clock());
}

void HomeViewModel::refresh()
{
    if (m_busy) {
        m_refreshPending = true;
        return;
    }
    load(isToday() ? m_clock() : m_selected);
}

void HomeViewModel::createHabit(const QString &name, int icon)
{
    daily::Request request;
    request.action = daily::Request::Create;
    request.name = name.trimmed().toStdString();
    request.icon = icon;
    load(m_selected, request);
}

void HomeViewModel::toggleHabit(int row)
{
    if (row < 0 || row >= rowCount())
        return;
    const auto &habit = m_snapshot.habits[row];
    daily::Request request;
    request.action = habit.checked ? daily::Request::Undo : daily::Request::Check;
    request.id = habit.id;
    load(m_selected, request);
}

void HomeViewModel::removeHabit(qint64 habitId)
{
    daily::Request request;
    request.action = daily::Request::Remove;
    request.id = habitId;
    load(m_selected, request);
}

void HomeViewModel::clearError()
{
    if (m_error.isEmpty())
        return;
    m_error.clear();
    emit errorChanged();
}

void HomeViewModel::errorMessage(daily::Failure failure)
{
    switch (failure) {
    case daily::Failure::InvalidName: m_error = tr("请输入习惯名称"); break;
    case daily::Failure::DuplicateName: m_error = tr("已有同名习惯，换个名字试试"); break;
    case daily::Failure::InvalidIcon: m_error = tr("请重新选择图标"); break;
    case daily::Failure::ReadOnlyDay: m_error = tr("仅能修改今天的记录，请回到今天"); break;
    case daily::Failure::MissingHabit: m_error = tr("习惯已不存在，请刷新"); break;
    case daily::Failure::Storage: m_error = tr("无法读写本地记录，请检查存储空间后重试"); break;
    }
    emit errorChanged();
}

void HomeViewModel::load(QDate date, daily::Request request)
{
    const auto today = m_clock();
    if (m_busy || !date.isValid() || date.year() < 1 || date.year() > 9999)
        return;
    clearError();
    // 连同前后月历的打卡标记一起读取，拖动预览无需再查数据库。
    const auto previous = std::max(date.addMonths(-1), QDate(1, 1, 1));
    const auto next = std::min(date.addMonths(1), QDate(9999, 12, 31));
    const auto last = gridStart(next, true).addDays(gridSize(next, true) - 1);
    request.day = iso(date);
    request.first = iso(gridStart(previous, true));
    request.last = iso(std::min(last, QDate(9999, 12, 31)));
    m_busy = true;
    emit busyChanged();

    m_pool.start([this, request, date, today] {
        daily::Snapshot result;
        std::optional<daily::Failure> error;
        try {
            result = m_run(request);
        } catch (daily::Failure failure) {
            error = failure;
        } catch (...) {
            error = daily::Failure::Storage;
        }
        const bool toggling = request.action == daily::Request::Check || request.action == daily::Request::Undo;
        QMetaObject::invokeMethod(this, [this, date, today, error, toggledId = toggling ? request.id : 0,
                creating = request.action == daily::Request::Create, result = std::move(result)]() mutable {
            if (error) {
                errorMessage(*error);
            } else {
                m_today = today;
                m_selected = date;
                apply(std::move(result), toggledId);
                emit changed();
            }
            m_busy = false;
            emit busyChanged();
            if (!error && creating)
                emit created();
            if (std::exchange(m_refreshPending, false))
                refresh();
        }, Qt::QueuedConnection);
    });
}

void HomeViewModel::apply(daily::Snapshot snapshot, daily::HabitId toggledId)
{
    auto &old = m_snapshot.habits;
    const auto &next = snapshot.habits;
    // 保留同一个卡片实例，交给 QML 从原位置滑到新位置。写入失败不会触发移动。
    if (toggledId && old.size() == next.size()) {
        const auto source = std::ranges::find(old, toggledId, &daily::Habit::id);
        const auto target = std::ranges::find(next, toggledId, &daily::Habit::id);
        const int from = int(source - old.begin());
        const int to = int(target - next.begin());
        if (source != old.end() && target != next.end() && from != to) {
            // Qt 的目标行以移动前的列表为准。
            beginMoveRows({}, from, from, {}, to > from ? to + 1 : to);
            if (from < to)
                std::rotate(source, source + 1, old.begin() + to + 1);
            else
                std::rotate(old.begin() + to, source, source + 1);
            endMoveRows();
        }
    }
    const auto sameId = [](const auto &a, const auto &b) { return a.id == b.id; };
    if (!std::equal(old.begin(), old.end(), next.begin(), next.end(), sameId)) {
        beginResetModel();
        m_snapshot = std::move(snapshot);
        endResetModel();
        return;
    }
    m_snapshot.markedDays = std::move(snapshot.markedDays);
    for (int i = 0; i < rowCount(); ++i) {
        if (old[i].checked == next[i].checked && old[i].totalDays == next[i].totalDays)
            continue;
        m_snapshot.habits[i] = next[i];
        emit dataChanged(index(i), index(i), {Checked, TotalDays});
    }
}
