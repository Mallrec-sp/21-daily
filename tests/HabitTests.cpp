// Author: Mallrec
#include "infrastructure/repository/SqliteHabitRepository.h"
#include "presentation/home/HomeViewModel.h"
#include <QTemporaryDir>
#include <QTest>

using namespace daily;

namespace {
Day iso(QDate date) { return date.toString(Qt::ISODate).toStdString(); }
Request forDay(QDate date, Request::Action action = Request::Load)
{
    Request r;
    r.action = action;
    r.day = iso(date);
    r.first = iso(date.addDays(-6));
    r.last = r.day;
    return r;
}
}

class HabitTests : public QObject
{
    Q_OBJECT

private slots:
    void persistedCountsAndUndo()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const auto path = dir.filePath("subdir/test.sqlite");
        const QDate first(2024, 2, 9);
        auto r = forDay(first, Request::Create);
        r.name = "阅读 '20' 分钟";
        const auto id = runTransaction(path, r, r.day).habits.at(0).id;
        for (int i = 0; i < 23; ++i) {
            r = forDay(first.addDays(i), Request::Check);
            r.id = id;
            runTransaction(path, r, r.day);
            const auto duplicate = runTransaction(path, r, r.day);
            QCOMPARE(duplicate.habits.at(0).totalDays, i + 1);
            QVERIFY(duplicate.habits.at(0).checked);
        }
        r.action = Request::Undo;
        runTransaction(path, r, r.day);
        const auto undone = runTransaction(path, r, r.day);
        QCOMPARE(undone.habits.at(0).totalDays, 22);
        QVERIFY(!undone.habits.at(0).checked);
        QCOMPARE(undone.markedDays.size(), size_t(6));

        const auto history = runTransaction(path, forDay(QDate(2024, 2, 29)), r.day);
        QCOMPARE(history.habits.at(0).totalDays, 21);
        QVERIFY(history.habits.at(0).checked);
        QVERIFY(runTransaction(path, forDay(first.addDays(-1)), r.day).habits.empty());
    }

    void rejectsHistoryChangesAndDuplicates()
    {
        QTemporaryDir dir;
        const auto path = dir.filePath("test.sqlite");
        auto r = forDay(QDate(2026, 12, 31), Request::Create);
        const auto expectFailure = [&](const Day &today, Failure expected) {
            try {
                runTransaction(path, r, today);
                QFAIL("Expected rejected operation");
            } catch (Failure actual) {
                QCOMPARE(actual, expected);
            }
        };
        r.name = "   ";
        expectFailure(r.day, Failure::InvalidName);
        r.name = "晨跑";
        r.id = runTransaction(path, r, r.day).habits.at(0).id;
        expectFailure(r.day, Failure::DuplicateName);
        for (auto action : {Request::Create, Request::Check, Request::Undo}) {
            r.action = action;
            expectFailure("2027-01-01", Failure::ReadOnlyDay);
            expectFailure("2026-12-30", Failure::ReadOnlyDay);
        }
        r.action = Request::Load;
        const auto result = runTransaction(path, r, "2027-01-01");
        QCOMPARE(result.habits.size(), size_t(1));
        QCOMPARE(result.habits.front().totalDays, 0);
    }

    void calendarAndMidnight()
    {
        QTemporaryDir dir;
        QDate now(2024, 2, 29);
        HomeViewModel model([&](const Request &r) {
            return runTransaction(dir.filePath("test.sqlite"), r, iso(now));
        }, [&] { return now; });
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days().size(), 7);
        QCOMPARE(model.days().at(0).toMap().value("label").toString(), "2024-02-26");
        model.createHabit("  阅读  ", 1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.data(model.index(0), HomeViewModel::Name).toString(), "阅读");
        model.toggleHabit(0);
        model.toggleHabit(0); // 写入进行中忽略重复点击
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.completed(), 1);
        QVERIFY(model.days().at(3).toMap().value("marked").toBool());
        QVERIFY(model.isToday());
        now = now.addDays(1);
        model.refresh();
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.completed(), 0);
        QVERIFY(model.isToday());
        model.toggleMonth();
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days().size(), 35);
        model.shift(-1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days().at(31).toMap().value("label").toString(), "2024-02-29");
        model.selectDay(31);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.completed(), 1);
        QVERIFY(!model.isToday());
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.error().isEmpty());
        QCOMPARE(model.completed(), 1);
        model.goToday();
        QTRY_VERIFY(!model.busy());
        QVERIFY(model.error().isEmpty());
        QVERIFY(model.isToday());
        QCOMPARE(model.completed(), 0);
        QCOMPARE(model.data(model.index(0), HomeViewModel::TotalDays).toInt(), 1);
    }

    void browseFutureAcrossNewYear()
    {
        QTemporaryDir dir;
        const QDate now(2026, 12, 30);
        HomeViewModel model([&](const Request &r) {
            return runTransaction(dir.filePath("test.sqlite"), r, iso(now));
        }, [now] { return now; });
        QTRY_VERIFY(!model.busy());
        model.createHabit("阅读", 1);
        QTRY_VERIFY(!model.busy());
        model.selectDay(4); // 周历中跨年的星期五
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.monthLabel(), "2027年1月");
        QVERIFY(model.isFuture());
        QCOMPARE(model.dayLabel(), "1月1日");
        QVERIFY(model.days().at(4).toMap().value("selected").toBool());
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.error().isEmpty());
        QCOMPARE(model.completed(), 0);
        model.refresh();
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.dayLabel(), "1月1日");
        model.shift(1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.dayLabel(), "1月8日");
        model.goToday();
        QTRY_VERIFY(!model.busy());
        QVERIFY(model.isToday());
        QVERIFY(!model.isFuture());
        model.toggleMonth();
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days().at(32).toMap().value("label").toString(), "2027-01-01");
        model.selectDay(32); // 12 月月历最后一行的下月日期
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.monthLabel(), "2027年1月");
        QCOMPARE(model.dayLabel(), "1月1日");
        model.shift(1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.monthLabel(), "2027年2月");
    }

    void monthPreviewKeepsMarksOutsideCurrentWeek()
    {
        QTemporaryDir dir;
        QDate now(2026, 12, 1);
        HomeViewModel model([&](const Request &r) {
            return runTransaction(dir.filePath("test.sqlite"), r, iso(now));
        }, [&] { return now; });
        QTRY_VERIFY(!model.busy());
        model.createHabit("阅读", 1);
        QTRY_VERIFY(!model.busy());
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());

        now = QDate(2026, 12, 30);
        model.refresh();
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days().size(), 7);
        const auto preview = model.monthDays();
        QCOMPARE(preview.size(), 35);
        QVERIFY(preview.at(1).toMap().value("marked").toBool());
        QVERIFY(preview.at(30).toMap().value("selected").toBool());
        model.toggleMonth();
        QVERIFY(!model.busy());
        QCOMPARE(model.days(), preview);
        model.toggleMonth();
        QCOMPARE(model.days().size(), 7);
        QVERIFY(model.isToday());
    }

    void adjacentCalendarPreviewMatchesPage()
    {
        QTemporaryDir dir;
        QDate now(2026, 12, 30);
        HomeViewModel model([&](const Request &r) {
            return runTransaction(dir.filePath("test.sqlite"), r, iso(now));
        }, [&] { return now; });
        QTRY_VERIFY(!model.busy());
        const auto nextWeek = model.adjacentDays(1);
        QCOMPARE(nextWeek.at(2).toMap().value("label").toString(), "2027-01-06");
        QVERIFY(model.isToday());
        model.shift(1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days(), nextWeek);

        model.goToday();
        QTRY_VERIFY(!model.busy());
        model.createHabit("阅读", 1);
        QTRY_VERIFY(!model.busy());
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());
        now = QDate(2027, 1, 31);
        model.refresh();
        QTRY_VERIFY(!model.busy());
        model.toggleMonth();
        const auto december = model.adjacentDays(-1);
        QVERIFY(december.at(30).toMap().value("marked").toBool());
        const auto february = model.adjacentDays(1);
        QCOMPARE(february.size(), 28);
        QVERIFY(february.last().toMap().value("selected").toBool());
        model.shift(1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.days(), february);
    }

    void retryAfterFailure()
    {
        bool fail = true;
        HomeViewModel model([&](const Request &) {
            if (fail)
                throw Failure::Storage;
            return Snapshot{};
        });
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.error().isEmpty());
        fail = false;
        model.refresh();
        QTRY_VERIFY(!model.busy());
        QVERIFY(model.error().isEmpty());
    }
};

QTEST_GUILESS_MAIN(HabitTests)
#include "HabitTests.moc"
