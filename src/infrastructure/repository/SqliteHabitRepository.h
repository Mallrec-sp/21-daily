// Author: Mallrec
#pragma once

#include "application/habit/HabitService.h"
#include <QString>

namespace daily {

// 每次操作在调用线程内打开连接，事务提交后才返回可展示的数据。
Snapshot runTransaction(const QString &path, const Request &request, const Day &today);

} // namespace daily
