// Author: Mallrec
#include "HabitService.h"

namespace daily {

Snapshot execute(IHabitRepository &repository, const Request &request, const Day &today)
{
    if (request.action != Request::Load && request.day != today)
        throw Failure::ReadOnlyDay;

    switch (request.action) {
    case Request::Create:
        if (request.name.find_first_not_of(" \t\r\n") == std::string::npos)
            throw Failure::InvalidName;
        if (request.icon < 0 || request.icon >= kIconCount)
            throw Failure::InvalidIcon;
        repository.create(request.name, request.icon, today);
        break;
    case Request::Check:
    case Request::Undo:
        repository.setChecked(request.id, today, request.action == Request::Check);
        break;
    case Request::Remove:
        repository.remove(request.id, today);
        break;
    case Request::Load:
        break;
    }
    return repository.read(request.day, request.first, request.last);
}

} // namespace daily
