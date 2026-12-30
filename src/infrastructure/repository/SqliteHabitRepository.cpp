// Author: Mallrec
#include "SqliteHabitRepository.h"

#include <QDir>
#include <QFileInfo>
#include <QSqlDatabase>
#include <QSqlError>
#include <QSqlQuery>
#include <QUuid>
#include <QVariant>

namespace daily {
namespace {

class SqliteHabitRepository final : public IHabitRepository
{
public:
    explicit SqliteHabitRepository(QSqlDatabase &db) : m_db(db) {}

    QSqlQuery query(const QString &sql, const QVariantList &args = {})
    {
        QSqlQuery q(m_db);
        if (!q.prepare(sql))
            throw Failure::Storage;
        for (const auto &value : args)
            q.addBindValue(value);
        if (!q.exec())
            throw Failure::Storage;
        return q;
    }

    void migrate()
    {
        auto version = query("PRAGMA user_version");
        if (!version.next())
            throw Failure::Storage;
        const int current = version.value(0).toInt();
        version.finish();
        if (current == 1)
            return;
        if (current != 0)
            throw Failure::Storage;
        query("CREATE TABLE habits (id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, "
              "icon INTEGER NOT NULL, created_day TEXT NOT NULL)");
        query("CREATE TABLE check_ins (habit_id INTEGER NOT NULL REFERENCES habits(id), "
              "day TEXT NOT NULL, PRIMARY KEY(habit_id, day))");
        query("CREATE INDEX check_ins_day ON check_ins(day)");
        query("PRAGMA user_version = 1");
    }

    void create(const std::string &name, int icon, const Day &day) override
    {
        auto q = query("INSERT INTO habits(name,icon,created_day) VALUES(?,?,?) "
                       "ON CONFLICT(name) DO NOTHING",
                       {QString::fromStdString(name), icon, QString::fromStdString(day)});
        if (!q.numRowsAffected())
            throw Failure::DuplicateName;
    }

    void setChecked(HabitId id, const Day &day, bool checked) override
    {
        const QVariantList args{qlonglong(id), QString::fromStdString(day)};
        if (!query("SELECT 1 FROM habits WHERE id=? AND created_day<=?", args).next())
            throw Failure::MissingHabit;
        if (checked)
            query("INSERT INTO check_ins(habit_id,day) VALUES(?,?) "
                  "ON CONFLICT(habit_id,day) DO NOTHING", args);
        else
            query("DELETE FROM check_ins WHERE habit_id=? AND day=?", args);
    }

    Snapshot read(const Day &day, const Day &first, const Day &last) override
    {
        Snapshot result;
        const auto date = QString::fromStdString(day);
        auto q = query("SELECT h.id,h.name,h.icon,COUNT(c.day),MAX(c.day)=? "
                       "FROM habits h LEFT JOIN check_ins c ON c.habit_id=h.id AND c.day<=? "
                       "WHERE h.created_day<=? GROUP BY h.id ORDER BY h.id", {date, date, date});
        while (q.next()) {
            result.habits.push_back({q.value(0).toLongLong(), q.value(1).toString().toStdString(),
                                     q.value(2).toInt(), q.value(3).toInt(), q.value(4).toBool()});
        }
        if (q.lastError().isValid())
            throw Failure::Storage;
        auto marks = query("SELECT DISTINCT day FROM check_ins WHERE day BETWEEN ? AND ?",
                           {QString::fromStdString(first), QString::fromStdString(last)});
        while (marks.next())
            result.markedDays.push_back(marks.value(0).toString().toStdString());
        if (marks.lastError().isValid())
            throw Failure::Storage;
        return result;
    }

private:
    QSqlDatabase &m_db;
};

struct Connection {
    const QString name = QUuid::createUuid().toString();
    QSqlDatabase db = QSqlDatabase::addDatabase("QSQLITE", name);

    ~Connection()
    {
        db.close();
        db = {};
        QSqlDatabase::removeDatabase(name);
    }
};

} // namespace

Snapshot runTransaction(const QString &path, const Request &request, const Day &today)
{
    if (!QDir().mkpath(QFileInfo(path).absolutePath()))
        throw Failure::Storage;
    Connection connection;
    auto &db = connection.db;
    db.setDatabaseName(path);
    db.setConnectOptions("QSQLITE_BUSY_TIMEOUT=2500");
    if (!db.open())
        throw Failure::Storage;
    SqliteHabitRepository repository(db);
    repository.query("PRAGMA foreign_keys = ON");
    if (!db.transaction())
        throw Failure::Storage;
    try {
        repository.migrate();
        auto result = execute(repository, request, today);
        if (!db.commit())
            throw Failure::Storage;
        return result;
    } catch (...) {
        db.rollback();
        throw;
    }
}

} // namespace daily
