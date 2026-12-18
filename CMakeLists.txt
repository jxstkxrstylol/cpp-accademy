cmake_minimum_required(VERSION 3.21)

project(cpp-academy VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Quick QuickControls2 Sql)

qt_standard_project_setup(REQUIRES 6.4)

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}")

add_library(academy_core STATIC
    src/core/AppSettings.h
    src/core/AppSettings.cpp
    src/core/ContentRepository.h
    src/core/ContentRepository.cpp
    src/core/ProgressBackend.h
    src/core/ProgressBackend.cpp
    src/core/CompilerService.h
    src/core/CompilerService.cpp
    src/core/EditorSupport.h
    src/core/EditorSupport.cpp
)
target_include_directories(academy_core PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/src")
target_link_libraries(academy_core PUBLIC Qt6::Core Qt6::Gui Qt6::Sql Qt6::Quick)
target_compile_options(academy_core PRIVATE -Wall -Wextra -Wpedantic)

file(GLOB QML_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_SOURCE_DIR}/qml/*.qml")
foreach(qml_file IN LISTS QML_FILES)
    get_filename_component(qml_name "${qml_file}" NAME)
    set_source_files_properties("${qml_file}" PROPERTIES QT_RESOURCE_ALIAS "${qml_name}")
    if(qml_name STREQUAL "Theme.qml")
        set_source_files_properties("${qml_file}" PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
    endif()
endforeach()

qt_add_executable(cpp-academy src/main.cpp)
qt_add_qml_module(cpp-academy
    URI CppAcademy
    VERSION 1.0
    QML_FILES ${QML_FILES}
)
target_link_libraries(cpp-academy PRIVATE academy_core Qt6::Quick Qt6::QuickControls2)
target_compile_options(cpp-academy PRIVATE -Wall -Wextra -Wpedantic)

file(GLOB CONTENT_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_SOURCE_DIR}/content/*.json")
file(GLOB ICON_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_SOURCE_DIR}/assets/icons/*.svg")
if(CONTENT_FILES OR ICON_FILES)
    qt_add_resources(cpp-academy "app_assets"
        PREFIX "/"
        BASE "${CMAKE_CURRENT_SOURCE_DIR}"
        FILES ${CONTENT_FILES} ${ICON_FILES}
    )
endif()

include(CTest)
if(BUILD_TESTING AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/tests/test_main.cpp")
    add_executable(academy_tests tests/test_main.cpp)
    target_link_libraries(academy_tests PRIVATE academy_core Qt6::Core Qt6::Gui Qt6::Sql Qt6::Quick)
    target_compile_options(academy_tests PRIVATE -Wall -Wextra)
    if(CONTENT_FILES OR ICON_FILES)
        qt_add_resources(academy_tests "test_assets"
            PREFIX "/"
            BASE "${CMAKE_CURRENT_SOURCE_DIR}"
            FILES ${CONTENT_FILES} ${ICON_FILES}
        )
    endif()
    add_test(NAME academy_tests COMMAND academy_tests)
    set_tests_properties(academy_tests PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
        TIMEOUT 120
    )
    add_test(NAME qml_smoke_test COMMAND cpp-academy)
    set_tests_properties(qml_smoke_test PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;CPP_ACADEMY_SMOKE_TEST=1"
        TIMEOUT 20
    )
    add_test(NAME ui_integration_test COMMAND cpp-academy)
    set_tests_properties(ui_integration_test PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;CPP_ACADEMY_UI_CHECK=1"
        TIMEOUT 60
    )
endif()
