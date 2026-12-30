// Author: Mallrec
#include <QGuiApplication>
#include <QQmlApplicationEngine>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationDisplayName(QStringLiteral("21-daily"));

    QQmlApplicationEngine engine;
    engine.loadFromModule("Daily21", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
