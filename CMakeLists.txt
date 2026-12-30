# Author: Mallrec
cmake_minimum_required(VERSION 3.21)
project(21-daily VERSION 0.1.0 LANGUAGES CXX)

set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/requirements.txt")
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/requirements.txt" requirements REGEX "^[A-Z_]+=")
foreach(entry IN LISTS requirements)
    if(NOT entry MATCHES "^([A-Z_]+)=([0-9.]+)$")
        message(FATAL_ERROR "Invalid build requirement: ${entry}")
    endif()
    set(DAILY_${CMAKE_MATCH_1} "${CMAKE_MATCH_2}")
endforeach()

find_package(Qt6 ${DAILY_QT_VERSION} EXACT REQUIRED COMPONENTS Quick)
qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(21-daily main.cpp)
qt_add_qml_module(21-daily
    URI Daily21
    VERSION 1.0
    QML_FILES Main.qml
)
target_link_libraries(21-daily PRIVATE Qt6::Quick)

if(ANDROID)
    set_target_properties(21-daily PROPERTIES
        QT_ANDROID_PACKAGE_NAME "com.mallrec.daily21"
        QT_ANDROID_VERSION_NAME "${PROJECT_VERSION}"
        QT_ANDROID_COMPILE_SDK_VERSION "${DAILY_ANDROID_SDK_VERSION}"
        QT_ANDROID_TARGET_SDK_VERSION "${DAILY_ANDROID_SDK_VERSION}"
        QT_ANDROID_SDK_BUILD_TOOLS_REVISION "${DAILY_ANDROID_BUILD_TOOLS_VERSION}"
    )
endif()
