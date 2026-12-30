# Author: Mallrec
cmake_minimum_required(VERSION 3.21)
project(21-daily VERSION 0.2.0 LANGUAGES CXX)
set(DAILY_VERSION_CODE 2)

set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/requirements.txt")
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/requirements.txt" requirements REGEX "^[A-Z_]+=")
foreach(entry IN LISTS requirements)
    if(NOT entry MATCHES "^([A-Z_]+)=([0-9.]+)$")
        message(FATAL_ERROR "Invalid build requirement: ${entry}")
    endif()
    set(DAILY_${CMAKE_MATCH_1} "${CMAKE_MATCH_2}")
endforeach()

find_package(Qt6 ${DAILY_QT_VERSION} EXACT REQUIRED COMPONENTS Quick Sql Svg)
qt_standard_project_setup(REQUIRES 6.5)

add_library(daily_domain INTERFACE)
target_include_directories(daily_domain INTERFACE src)
target_compile_features(daily_domain INTERFACE cxx_std_20)

add_library(daily_application STATIC src/application/habit/HabitService.cpp)
target_link_libraries(daily_application PUBLIC daily_domain)

add_library(daily_infrastructure STATIC src/infrastructure/repository/SqliteHabitRepository.cpp)
target_link_libraries(daily_infrastructure PUBLIC daily_application Qt6::Core PRIVATE Qt6::Sql)

qt_add_qml_module(daily_presentation
    STATIC
    URI Daily21.Models
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/Daily21/Models"
    SOURCES src/presentation/home/HomeViewModel.h src/presentation/home/HomeViewModel.cpp
            src/presentation/update/UpdateModel.h src/presentation/update/UpdateModel.cpp
)
target_include_directories(daily_presentation PRIVATE src/presentation/home src/presentation/update)
target_link_libraries(daily_presentation PUBLIC daily_application Qt6::Qml)
target_compile_definitions(daily_presentation PUBLIC
    DAILY_VERSION_NAME="${PROJECT_VERSION}" DAILY_VERSION_CODE=${DAILY_VERSION_CODE})
if(ANDROID)
    find_package(Qt6 REQUIRED COMPONENTS Concurrent)
    target_link_libraries(daily_presentation PRIVATE Qt6::Concurrent Qt6::Gui)
endif()

qt_add_executable(21-daily main.cpp)
set(components
    qml/components/CalendarPanel.qml
    qml/components/HabitCard.qml
    qml/components/DeleteHabitDialog.qml
    qml/components/HabitEditor.qml
    qml/components/HabitIcon.qml
    qml/components/SettingsPage.qml
    qml/components/UpdateDialog.qml
)
qt_add_qml_module(21-daily
    URI Daily21
    VERSION 1.0
    QML_FILES Main.qml ${components}
    RESOURCES resources/valley.svg resources/app-icon.svg resources/settings.svg
)
target_link_libraries(21-daily PRIVATE daily_infrastructure daily_presentation daily_presentationplugin Qt6::Quick Qt6::Svg)

if(ANDROID)
    # 显式引入 SQLite 驱动，确保 androiddeployqt 打包 SQL 插件。
    target_link_libraries(21-daily PRIVATE Qt6::Sql)
    qt_import_plugins(21-daily INCLUDE Qt6::QSQLiteDriverPlugin)
    set_target_properties(21-daily PROPERTIES
        QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
        QT_ANDROID_PACKAGE_NAME "com.mallrec.daily21"
        QT_ANDROID_APP_ICON "@mipmap/ic_launcher"
        QT_ANDROID_VERSION_NAME "${PROJECT_VERSION}"
        QT_ANDROID_VERSION_CODE "${DAILY_VERSION_CODE}"
        QT_ANDROID_COMPILE_SDK_VERSION "${DAILY_ANDROID_SDK_VERSION}"
        QT_ANDROID_TARGET_SDK_VERSION "${DAILY_ANDROID_SDK_VERSION}"
        QT_ANDROID_SDK_BUILD_TOOLS_REVISION "${DAILY_ANDROID_BUILD_TOOLS_VERSION}"
    )
endif()

if(NOT ANDROID)
    qt_add_resources(21-daily "app_icon"
        PREFIX "/icons"
        BASE "resources"
        FILES resources/app-icon.svg
    )
    include(CTest)
    if(BUILD_TESTING)
        find_package(Qt6 REQUIRED COMPONENTS Test)
        add_executable(habit_tests tests/HabitTests.cpp)
        target_link_libraries(habit_tests PRIVATE daily_infrastructure daily_presentation Qt6::Test Qt6::Sql)
        add_test(NAME habit_tests COMMAND habit_tests)
    endif()
endif()
