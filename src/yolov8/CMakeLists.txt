cmake_minimum_required(VERSION 3.15)

project(rknn_yolov8_image C CXX)

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 11)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(NOT RKNN_INCLUDE_DIR OR NOT RKNN_LIBRARY OR
   NOT JPEG_INCLUDE_DIR OR NOT JPEG_LIBRARY)
    message(FATAL_ERROR "RKNN and JPEG paths are required")
endif()

add_executable(rknn_yolov8_image
    cpp/main.cc
    cpp/postprocess.cc
    cpp/rknpu2/yolov8.cc
    utils/file_utils.c
    utils/image_utils.c
)

target_compile_definitions(rknn_yolov8_image PRIVATE
    DISABLE_RGA
)
target_compile_options(rknn_yolov8_image PRIVATE
    -ffunction-sections
    -fdata-sections
)
target_link_options(rknn_yolov8_image PRIVATE -Wl,--gc-sections)
target_include_directories(rknn_yolov8_image PRIVATE
    cpp
    utils
    third_party/stb_image
    ${RKNN_INCLUDE_DIR}
    ${JPEG_INCLUDE_DIR}
)
target_link_libraries(rknn_yolov8_image PRIVATE
    ${JPEG_LIBRARY}
    ${RKNN_LIBRARY}
    dl
    m
    pthread
)
set_target_properties(rknn_yolov8_image PROPERTIES
    BUILD_WITH_INSTALL_RPATH TRUE
    INSTALL_RPATH "$ORIGIN/lib"
    INSTALL_RPATH_USE_LINK_PATH FALSE
)
