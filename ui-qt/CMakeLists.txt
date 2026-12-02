cmake_minimum_required(VERSION 3.21)

project(clevo-cc-ui VERSION 0.2.2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.2 REQUIRED COMPONENTS
    Core
    Gui
    Widgets
    Qml
    Quick
    QuickControls2
    DBus
    Network
)

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_AUTOUIC ON)

qt_add_executable(clevo-cc-ui
    src/main.cpp
    src/backend.cpp
    src/backend.h
    src/daemonworker.cpp
    src/daemonworker.h
    src/hardware.cpp
    src/hardware.h
    src/i18n.cpp
    src/i18n.h
    src/parsing.cpp
    src/parsing.h
)

target_include_directories(clevo-cc-ui PRIVATE src)
target_link_libraries(clevo-cc-ui PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Widgets
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::DBus
    Qt6::Network
)

qt_add_resources(clevo-cc-ui "ui"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES
        i18n.json
        Main.qml
        utils.js
        pages/OverviewPage.qml
        pages/FansPage.qml
        pages/RgbPage.qml
        pages/PowerPage.qml
        cards/BatteryCard.qml
        components/FanCurve.qml
        components/SettingsDialog.qml
)

install(TARGETS clevo-cc-ui RUNTIME DESTINATION bin)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../packaging/desktop/org.clevo.cc.ui.qt.desktop"
        DESTINATION share/applications)

include(CTest)
if(BUILD_TESTING)
    find_package(Qt6 6.2 REQUIRED COMPONENTS Test DBus)

    qt_add_executable(clevo-cc-ui-tests
        tests/tst_logic.cpp
        src/hardware.cpp
        src/hardware.h
        src/i18n.cpp
        src/i18n.h
        src/parsing.cpp
        src/parsing.h
    )
    target_include_directories(clevo-cc-ui-tests PRIVATE src)
    target_link_libraries(clevo-cc-ui-tests PRIVATE Qt6::Core Qt6::DBus Qt6::Test)
    qt_add_resources(clevo-cc-ui-tests "test_ui"
        PREFIX "/"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}"
        FILES i18n.json
    )
    add_test(NAME clevo-cc-ui-logic COMMAND clevo-cc-ui-tests)
endif()
