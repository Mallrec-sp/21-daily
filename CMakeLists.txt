# Author: Mallrec
cmake_minimum_required(VERSION 3.21)
project(21-daily VERSION 0.1.0 LANGUAGES CXX)

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick)
qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(21-daily main.cpp)
qt_add_qml_module(21-daily
    URI Daily21
    VERSION 1.0
    QML_FILES Main.qml
)
target_link_libraries(21-daily PRIVATE Qt6::Quick)
