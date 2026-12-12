cmake_minimum_required(VERSION 3.21)
project(PlasmaNative VERSION 0.1.0 LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(Qt6 6.8 REQUIRED COMPONENTS Quick OpenGL Multimedia QuickControls2 Network)
qt_standard_project_setup(REQUIRES 6.6)
include(GNUInstallDirs)
include(CMakePackageConfigHelpers)
include(CTest)
find_program(NODE_EXECUTABLE node REQUIRED)
set(PLASMA_UPSTREAM "${CMAKE_CURRENT_SOURCE_DIR}/.." CACHE PATH "Plasma UI 0.8.0")
file(GLOB_RECURSE inputs CONFIGURE_DEPENDS "${PLASMA_UPSTREAM}/src/*.ts" "${PLASMA_UPSTREAM}/src/*.tsx")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${inputs}
  "${PLASMA_UPSTREAM}/package.json" "${PLASMA_UPSTREAM}/LICENSE"
  "${CMAKE_CURRENT_SOURCE_DIR}/tools/import-upstream.mjs" "${CMAKE_CURRENT_SOURCE_DIR}/upstream.lock.json"
  "${CMAKE_CURRENT_SOURCE_DIR}/src/pearl.glsl")
set(GEN "${CMAKE_CURRENT_BINARY_DIR}/generated")
execute_process(COMMAND "${NODE_EXECUTABLE}" --experimental-strip-types
  "${CMAKE_CURRENT_SOURCE_DIR}/tools/import-upstream.mjs" "${PLASMA_UPSTREAM}" "${GEN}"
  COMMAND_ERROR_IS_FATAL ANY)

set(module Crux/Plasma)
set(importRoot "${CMAKE_CURRENT_BINARY_DIR}/qml")
file(GLOB components CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/qml/Plasma*.qml")
list(APPEND components "${GEN}/snap.js" "${GEN}/moods.js" "${GEN}/velocity.js")
foreach(f IN LISTS components)
  get_filename_component(name "${f}" NAME)
  set_source_files_properties("${f}" PROPERTIES QT_RESOURCE_ALIAS "${name}")
endforeach()
qt_add_qml_module(plasmanative SHARED
  URI Crux.Plasma VERSION 1.0 OUTPUT_DIRECTORY "${importRoot}/${module}"
  PLUGIN_TARGET plasmanative NO_PLUGIN_OPTIONAL
  SOURCES src/field.cpp src/field.h
  QML_FILES ${components})
target_include_directories(plasmanative PRIVATE src "${GEN}")
target_link_libraries(plasmanative PRIVATE Qt6::Quick Qt6::OpenGL Qt6::Multimedia Qt6::Network)
if(APPLE)
  enable_language(OBJCXX)
  target_sources(plasmanative PRIVATE src/motion.mm)
  target_link_libraries(plasmanative PRIVATE "-framework AppKit")
endif()

qt_add_executable(plasma-lab src/main.cpp)
target_link_libraries(plasma-lab PRIVATE Qt6::Quick Qt6::QuickControls2)
add_dependencies(plasma-lab plasmanative)
qt_add_resources(plasma-lab examples PREFIX /plasma BASE qml FILES qml/Main.qml qml/Gallery.qml
  qml/Pearl.qml qml/fonts/CormorantGaramond-Latin.ttf qml/fonts/Outfit-Regular.ttf
  qml/fonts/CormorantGaramond-OFL.txt qml/fonts/Outfit-OFL.txt)
set(dest "${CMAKE_INSTALL_LIBDIR}/qml/${module}")
install(TARGETS plasmanative LIBRARY DESTINATION "${dest}" RUNTIME DESTINATION "${dest}")
install(FILES "${importRoot}/${module}/qmldir" "${importRoot}/${module}/plasmanative.qmltypes"
  ${components} DESTINATION "${dest}")
install(FILES LICENSE "${GEN}/UPSTREAM-LICENSE" "${GEN}/source-manifest.json" DESTINATION share/PlasmaNative)
set(cfg "${CMAKE_INSTALL_LIBDIR}/cmake/PlasmaNative")
configure_package_config_file(cmake/PlasmaNativeConfig.cmake.in PlasmaNativeConfig.cmake
  INSTALL_DESTINATION "${cfg}")
write_basic_package_version_file(PlasmaNativeConfigVersion.cmake COMPATIBILITY SameMinorVersion)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/PlasmaNativeConfig.cmake"
  "${CMAKE_CURRENT_BINARY_DIR}/PlasmaNativeConfigVersion.cmake" DESTINATION "${cfg}")

if(BUILD_TESTING)
  find_package(Qt6 REQUIRED COMPONENTS QuickTest)
  add_test(NAME upstream-import COMMAND "${NODE_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/tests/import-test.mjs")
  qt_add_executable(plasma-tests tests/main.cpp)
  target_link_libraries(plasma-tests PRIVATE Qt6::QuickTest Qt6::QuickControls2 Qt6::Multimedia Qt6::Network)
  add_dependencies(plasma-tests plasmanative)
  configure_file(tests/tst_math.qml tests/tst_math.qml COPYONLY)
  add_test(NAME math COMMAND plasma-tests -import "${importRoot}" -input "${CMAKE_CURRENT_BINARY_DIR}/tests")
  add_test(NAME controls COMMAND plasma-tests -import "${importRoot}" -input "${CMAKE_CURRENT_SOURCE_DIR}/tests/qml")
  set_tests_properties(controls math PROPERTIES ENVIRONMENT "QT_QUICK_BACKEND=software;QT_QPA_PLATFORM=offscreen")
  qt_add_executable(plasma-capture tests/capture.cpp)
  target_link_libraries(plasma-capture PRIVATE Qt6::Quick Qt6::QuickControls2 Qt6::Test)
  add_dependencies(plasma-capture plasmanative)
  qt_add_executable(plasma-stress tests/stress.cpp)
  target_link_libraries(plasma-stress PRIVATE Qt6::Quick Qt6::OpenGL)
  add_dependencies(plasma-stress plasmanative)
  if(APPLE)
    find_program(PLASMA_QSB qsb HINTS "${Qt6_DIR}/../../../bin")
    if(PLASMA_QSB)
      set(metalHeader "${GEN}/metal/metal_shaders.h")
      add_custom_command(OUTPUT "${metalHeader}"
        COMMAND "${NODE_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/tools/metal.mjs"
          "${GEN}/upstream_shaders.h" "${GEN}/metal" "${PLASMA_QSB}"
        DEPENDS tools/metal.mjs "${GEN}/upstream_shaders.h" VERBATIM)
      qt_add_executable(plasma-metal tests/metal/stress.mm "${metalHeader}")
      set_target_properties(plasma-metal PROPERTIES OBJCXX_STANDARD 17)
      target_include_directories(plasma-metal PRIVATE src "${GEN}/metal")
      target_compile_options(plasma-metal PRIVATE "$<$<COMPILE_LANGUAGE:OBJCXX>:-fobjc-arc>")
      target_link_libraries(plasma-metal PRIVATE Qt6::Quick "-framework Metal" "-framework Foundation")
      add_dependencies(plasma-metal plasmanative)
    endif()
  endif()
  qt_add_executable(plasma-reel tests/reel.cpp)
  target_link_libraries(plasma-reel PRIVATE Qt6::Quick Qt6::QuickControls2 Qt6::Test)
  add_dependencies(plasma-reel plasmanative)
endif()
option(PLASMA_TEST_GL "Run windowed GL tests on a real desktop" OFF)
if(BUILD_TESTING AND PLASMA_TEST_GL)
  add_test(NAME graphics COMMAND plasma-tests -import "${importRoot}" -input "${CMAKE_CURRENT_SOURCE_DIR}/tests/graphics")
  set_tests_properties(graphics PROPERTIES ENVIRONMENT "PLASMA_TEST_GL=1")
  add_test(NAME capture COMMAND plasma-capture "${importRoot}" "${CMAKE_CURRENT_SOURCE_DIR}/tests" "${CMAKE_CURRENT_BINARY_DIR}/captures")
endif()
