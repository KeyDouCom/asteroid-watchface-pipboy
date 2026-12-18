cmake_minimum_required(VERSION 3.10)
project(pipboy-sensors VERSION 1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 14)
set(CMAKE_AUTOMOC ON)

find_package(Qt5 REQUIRED COMPONENTS Core Qml DBus)
find_package(PkgConfig REQUIRED)
pkg_check_modules(SENSORD REQUIRED sensord-qt5)

add_library(pipboysensors SHARED
    plugin.cpp
)

target_include_directories(pipboysensors PRIVATE ${SENSORD_INCLUDE_DIRS})
target_link_libraries(pipboysensors PRIVATE Qt5::Core Qt5::Qml Qt5::DBus ${SENSORD_LDFLAGS} sensorclient-qt5 curl pthread)
