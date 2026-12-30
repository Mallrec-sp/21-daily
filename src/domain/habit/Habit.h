// Author: Mallrec
#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace daily {

using HabitId = std::int64_t;
using Day = std::string; // 本地日历日期，固定为 YYYY-MM-DD，不受 UTC 偏移变化影响。
constexpr int kIconCount = 6;

struct Habit {
    HabitId id;
    std::string name;
    int icon;
    int totalDays;
    bool checked;
};

struct Snapshot {
    std::vector<Habit> habits;
    std::vector<Day> markedDays;
};

enum class Failure { InvalidName, DuplicateName, InvalidIcon, ReadOnlyDay, MissingHabit, Storage };

class IHabitRepository
{
public:
    virtual ~IHabitRepository() = default;
    virtual void create(const std::string &name, int icon, const Day &day) = 0;
    virtual void remove(HabitId id, const Day &day) = 0;
    virtual void setChecked(HabitId id, const Day &day, bool checked) = 0;
    virtual Snapshot read(const Day &day, const Day &first, const Day &last) = 0;
};

} // namespace daily
