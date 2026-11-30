cmake_minimum_required(VERSION 3.14)
project(media_kit_libs_windows_video LANGUAGES CXX)
set(MEDIA_KIT_LIBS_AVAILABLE ON CACHE INTERNAL "Provide native media_kit libraries")

# media_kit_video links these SDK directories and expects flat mpv headers.
function(fetch_sdk filename url digest destination)
  set(archive "${CMAKE_BINARY_DIR}/${filename}")
  file(DOWNLOAD "${url}" "${archive}" EXPECTED_HASH "SHA256=${digest}" TLS_VERIFY ON)
  file(MAKE_DIRECTORY "${destination}")
  execute_process(COMMAND "${CMAKE_COMMAND}" -E tar xf "${archive}"
                  WORKING_DIRECTORY "${destination}" RESULT_VARIABLE result)
  if(NOT result EQUAL 0)
    message(FATAL_ERROR "Unable to extract ${filename}")
  endif()
endfunction()

set(mpv "${CMAKE_BINARY_DIR}/libmpv")
set(angle "${CMAKE_BINARY_DIR}/ANGLE")
set(build "mpv-dev-x86_64-20261111-git-bcde6b93cc.7z")
fetch_sdk("${build}" "https://github.com/shinchiro/mpv-winbuild-cmake/releases/download/20261111/${build}"
  "273c079b11ea5575822f972756f4c9a71149a5c10130353abeb8586738938452" "${mpv}")
file(COPY "${mpv}/include/mpv/" DESTINATION "${mpv}/include")
fetch_sdk("ANGLE.7z" "https://github.com/alexmercerind/flutter-windows-ANGLE-OpenGL-ES/releases/download/v1.0.1/ANGLE.7z"
  "cc5911bb15d596fd5a2b362613ad35b7093b427117269a7359054a65746a5f9a" "${angle}")

set(plugin media_kit_libs_windows_video_plugin)
add_library(${plugin} SHARED media_kit_libs_windows_video_plugin_c_api.cpp)
apply_standard_settings(${plugin})
target_compile_definitions(${plugin} PRIVATE FLUTTER_PLUGIN_IMPL)
target_include_directories(${plugin} INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${plugin} PRIVATE flutter flutter_wrapper_plugin)
set(media_kit_libs_windows_video_bundled_libraries
  "${mpv}/libmpv-2.dll" "${angle}/d3dcompiler_47.dll" "${angle}/libEGL.dll"
  "${angle}/libGLESv2.dll" "${angle}/vk_swiftshader.dll" "${angle}/vulkan-1.dll"
  "${angle}/zlib.dll" PARENT_SCOPE)
