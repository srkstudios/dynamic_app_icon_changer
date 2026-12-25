cmake_minimum_required(VERSION 3.14)
set(PROJECT_NAME "dynamic_app_icon_changer")
project(${PROJECT_NAME} LANGUAGES CXX)

set(PLUGIN_NAME "${PROJECT_NAME}_plugin")

list(APPEND PLUGIN_SOURCES
  "dynamic_app_icon_changer_plugin.cpp"
  "dynamic_app_icon_changer_plugin.h"
  "dynamic_app_icon_changer_plugin_c_api.cpp"
  "include/dynamic_app_icon_changer/dynamic_app_icon_changer_plugin_c_api.h"
  # Shared desktop core implementing the dart:ffi C ABI.
  "../src/dynamic_app_icon_changer_ffi.h"
  "../src/desktop_icon_core.h"
  "../src/desktop_icon_core.cc"
)

add_library(${PLUGIN_NAME} SHARED
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})

set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)

target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_include_directories(${PLUGIN_NAME} PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}/../src")

target_link_libraries(${PLUGIN_NAME} PRIVATE flutter flutter_wrapper_plugin shell32)
