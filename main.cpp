// Author: Mallrec
#include "infrastructure/repository/SqliteHabitRepository.h"
#include "presentation/home/HomeViewModel.h"

#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QStandardPaths>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationDisplayName(QStringLiteral("21-daily"));
#ifndef Q_OS_ANDROID
    QGuiApplication::setWindowIcon(QIcon(QStringLiteral(":/icons/app-icon.svg")));
#endif

    const auto data = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    HomeViewModel home([data](const daily::Request &request) {
        if (data.isEmpty())
            throw daily::Failure::Storage;
        return daily::runTransaction(QDir(data).filePath("habits.sqlite"), request,
                                     QDate::currentDate().toString(Qt::ISODate).toStdString());
    });
    QObject::connect(&app, &QGuiApplication::applicationStateChanged, &home,
                     [&home](Qt::ApplicationState state) {
        if (state == Qt::ApplicationActive)
            home.refresh();
    });

    QQmlApplicationEngine engine;
    engine.setInitialProperties({{"home", QVariant::fromValue(&home)}});
    engine.loadFromModule("Daily21", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;
    return app.exec();
}
