// Author: Mallrec
#include "infrastructure/repository/SqliteHabitRepository.h"
#include "presentation/home/HomeViewModel.h"
#include "presentation/update/UpdateModel.h"
#include <QAbstractItemModelTester>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSignalSpy>
#include <QSqlDatabase>
#include <QSqlQuery>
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
    void storeReleaseValidation()
    {
        QJsonObject latest{
            {"package", "com.mallrec.daily21"}, {"version", "0.2.0"}, {"versionCode", 2},
            {"size", 16000000}, {"notes", "  更新说明  "},
            {"signer", QString(64, 'a')}, {"sha256", QString(64, 'b')},
            {"url", "/store/download/com.mallrec.daily21/2"}
        };
        const auto parse = [](QJsonObject info) {
            return StoreRelease::parse(QJsonDocument(QJsonObject{{"latest", info}}).toJson());
        };
        const auto release = parse(latest);
        QCOMPARE(release.code, 2);
        QCOMPARE(release.notes, QStringLiteral("更新说明"));
        QCOMPARE(release.size, 16000000);
        QCOMPARE(StoreRelease::parse("not json").code, 0);
        for (const auto &key : {"package", "version", "versionCode", "size", "signer", "sha256", "url"}) {
            auto incomplete = latest;
            incomplete.remove(key);
            QCOMPARE(parse(incomplete).code, 0);
        }
        const QJsonObject invalid{
            {"package", "com.example.other"}, {"version", " "}, {"versionCode", 3},
            {"size", 268435457}, {"signer", QString(64, 'g')}, {"sha256", "deadbeef"},
            {"url", "https://example.org/app.apk"}
        };
        for (auto it = invalid.begin(); it != invalid.end(); ++it) {
            auto changed = latest;
            changed.insert(it.key(), it.value());
            QCOMPARE(parse(changed).code, 0);
        }
    }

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
        for (auto action : {Request::Create, Request::Check, Request::Undo, Request::Remove}) {
            r.action = action;
            expectFailure("2027-01-01", Failure::ReadOnlyDay);
            expectFailure("2026-12-30", Failure::ReadOnlyDay);
        }
        r.action = Request::Load;
        const auto result = runTransaction(path, r, "2027-01-01");
        QCOMPARE(result.habits.size(), size_t(1));
        QCOMPARE(result.habits.front().totalDays, 0);
    }

    void removeAfterUpgradePreservesOnlyPastRecords()
    {
        QTemporaryDir dir;
        const auto path = dir.filePath("v1.sqlite");
        {
            auto db = QSqlDatabase::addDatabase("QSQLITE", "v1");
            db.setDatabaseName(path);
            QVERIFY(db.open());
            QSqlQuery q(db);
            QVERIFY(q.exec("CREATE TABLE habits (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, "
                           "icon INTEGER NOT NULL, created_day TEXT NOT NULL)"));
            QVERIFY(q.exec("CREATE TABLE check_ins (habit_id INTEGER NOT NULL REFERENCES habits(id), "
                           "day TEXT NOT NULL, PRIMARY KEY(habit_id, day))"));
            QVERIFY(q.exec("CREATE INDEX check_ins_day ON check_ins(day)"));
            QVERIFY(q.exec("INSERT INTO habits VALUES (8,'阅读',1,'2026-12-29'),(23,'散步',2,'2026-12-30')"));
            QVERIFY(q.exec("INSERT INTO check_ins VALUES (8,'2026-12-29'),(8,'2026-12-30')"));
            QVERIFY(q.exec("PRAGMA user_version = 1"));
        }
        QSqlDatabase::removeDatabase("v1");
        const QDate today(2026, 12, 30);
        HomeViewModel model([&](const Request &r) {
            return runTransaction(path, r, iso(today));
        }, [today] { return today; });
        QTRY_VERIFY(!model.busy());
        QVERIFY(model.error().isEmpty());
        QCOMPARE(model.completed(), 1);
        QCOMPARE(model.data(model.index(1), HomeViewModel::Name).toString(), "阅读");
        QCOMPARE(model.data(model.index(1), HomeViewModel::TotalDays).toInt(), 2);
        model.removeHabit(model.data(model.index(1), HomeViewModel::Id).toLongLong());
        QTRY_VERIFY(!model.busy());
        QVERIFY(model.error().isEmpty());
        QCOMPARE(model.rowCount(), 1);
        QCOMPARE(model.data(model.index(0), HomeViewModel::Name).toString(), "散步");
        QCOMPARE(model.completed(), 0);
        QVERIFY(model.days().at(1).toMap().value("marked").toBool());
        QVERIFY(!model.days().at(2).toMap().value("marked").toBool());
        const auto yesterday = runTransaction(path, forDay(today.addDays(-1)), iso(today));
        QCOMPARE(yesterday.habits.size(), size_t(1));
        QCOMPARE(yesterday.habits.front().id, 8);
        QVERIFY(yesterday.habits.front().checked);
        QCOMPARE(runTransaction(path, forDay(today.addDays(1)), iso(today)).habits.size(), size_t(1));
        model.createHabit("阅读", 1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(model.rowCount(), 2);
        QCOMPARE(model.data(model.index(1), HomeViewModel::TotalDays).toInt(), 0);
        model.removeHabit(8);
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.error().isEmpty());
        QCOMPARE(model.rowCount(), 2);
    }

    void checkInMovesToEndAndUndoRestoresOrder()
    {
        QTemporaryDir dir;
        const auto path = dir.filePath("order.sqlite");
        const QDate today(2026, 12, 30);
        HomeViewModel model([&](const Request &r) {
            return runTransaction(path, r, iso(today));
        }, [today] { return today; });
        QAbstractItemModelTester tester(&model, QAbstractItemModelTester::FailureReportingMode::QtTest);
        QTRY_VERIFY(!model.busy());
        for (const auto &name : {"A", "B", "C", "D"}) {
            model.createHabit(name, 0);
            QTRY_VERIFY(!model.busy());
        }
        const auto order = [&] {
            QString names;
            for (int i = 0; i < model.rowCount(); ++i)
                names += model.index(i).data(HomeViewModel::Name).toString();
            return names;
        };
        QSignalSpy moves(&model, &QAbstractItemModel::rowsMoved);
        QSignalSpy resets(&model, &QAbstractItemModel::modelReset);
        QPersistentModelIndex b(model.index(1));
        model.toggleHabit(1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "ACDB");
        QCOMPARE(b.row(), 3);
        QVERIFY(b.data(HomeViewModel::Checked).toBool());
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "CDBA");
        QCOMPARE(b.row(), 2);
        model.toggleHabit(b.row());
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "BCDA");
        QCOMPARE(b.row(), 0);
        QCOMPARE(b.data(HomeViewModel::TotalDays).toInt(), 0);
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "CDAB");
        QCOMPARE(moves.size(), 4);
        QCOMPARE(resets.size(), 0);

        model.createHabit("E", 1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "CDEAB");
        model.shift(1);
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "ABCDE");
        model.goToday();
        QTRY_VERIFY(!model.busy());
        QCOMPARE(order(), "CDEAB");
        QCOMPARE(model.completed(), 2);
    }

    void lastRowAndFailedCheckDoNotMove()
    {
        QTemporaryDir dir;
        const auto path = dir.filePath("last.sqlite");
        const QDate today(2026, 12, 30);
        HomeViewModel model([&](const Request &r) {
            if (r.action == Request::Check && r.id == 1)
                throw Failure::Storage;
            return runTransaction(path, r, iso(today));
        }, [today] { return today; });
        QTRY_VERIFY(!model.busy());
        model.createHabit("A", 0);
        QTRY_VERIFY(!model.busy());
        model.createHabit("B", 1);
        QTRY_VERIFY(!model.busy());
        QSignalSpy moves(&model, &QAbstractItemModel::rowsMoved);
        QSignalSpy resets(&model, &QAbstractItemModel::modelReset);
        model.toggleHabit(1);
        QTRY_VERIFY(!model.busy());
        QVERIFY(model.index(1).data(HomeViewModel::Checked).toBool());
        model.toggleHabit(0);
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.error().isEmpty());
        QCOMPARE(model.completed(), 1);
        QCOMPARE(model.index(0).data(HomeViewModel::Name).toString(), "A");
        QVERIFY(!model.index(0).data(HomeViewModel::Checked).toBool());
        QCOMPARE(moves.size(), 0);
        QCOMPARE(resets.size(), 0);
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
