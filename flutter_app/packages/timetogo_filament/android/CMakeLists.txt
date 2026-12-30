cmake_minimum_required(VERSION 3.18.1)
project(timetogo_filament LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Optional: point -DTIMETOGO_FILAMENT_SDK_DIR=/path/to/filament-android-sdk
# (containing include/filament/*.h and lib/<abi>/libfilament.a + libgltfio.a)
set(TIMETOGO_FILAMENT_SDK_DIR "" CACHE PATH "Path to prebuilt Google Filament C++ SDK")

set(PLUGIN_SOURCES
    ../src/camera_controller.cpp
    ../src/earth_mesh.cpp
    ../src/instanced_aircraft_layer.cpp
    ../src/airport_package_loader.cpp
    ../src/filament_engine_core.cpp
    ../src/ffi_bridge.cpp
    jni_bridge.cpp
)

add_library(timetogo_filament SHARED ${PLUGIN_SOURCES})

target_include_directories(timetogo_filament PRIVATE ../src)

find_library(ANDROID_LIB android)
find_library(LOG_LIB log)

if(TIMETOGO_FILAMENT_SDK_DIR AND EXISTS "${TIMETOGO_FILAMENT_SDK_DIR}/include/filament/Engine.h")
    message(STATUS "timetogo_filament: Linking Google Filament SDK from ${TIMETOGO_FILAMENT_SDK_DIR}")
    target_compile_definitions(timetogo_filament PRIVATE TIMETOGO_HAS_FILAMENT=1)
    target_include_directories(timetogo_filament PRIVATE "${TIMETOGO_FILAMENT_SDK_DIR}/include")
    set(FILAMENT_ABI_DIR "${TIMETOGO_FILAMENT_SDK_DIR}/lib/${ANDROID_ABI}")
    target_link_directories(timetogo_filament PRIVATE "${FILAMENT_ABI_DIR}")
    target_link_libraries(
        timetogo_filament
        filament
        backend
        bluevk
        bluegl
        filabridge
        filaflat
        filamat
        gltfio_core
        utils
        geometry
        ibl
        vkshaders
        ${ANDROID_LIB}
        ${LOG_LIB}
        GLESv3
        EGL
        vulkan
    )
else()
    message(WARNING "timetogo_filament: TIMETOGO_FILAMENT_SDK_DIR not set; building C++ bridge with explicit unlinked diagnostic state.")
    target_compile_definitions(timetogo_filament PRIVATE TIMETOGO_HAS_FILAMENT=0)
    target_link_libraries(
        timetogo_filament
        ${ANDROID_LIB}
        ${LOG_LIB}
    )
endif()
