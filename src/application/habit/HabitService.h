// Author: Mallrec
#pragma once

#include "domain/habit/Habit.h"

namespace daily {

struct Request {
    enum Action { Load, Create, Check, Undo, Remove };
    Action action = Load;
    Day day;
    Day first;
    Day last;
    std::string name;
    int icon = 0;
    HabitId id = 0;
};

Snapshot execute(IHabitRepository &repository, const Request &request, const Day &today);

} // namespace daily
