# ===== cxx_utilxx_base: 无重依赖基础工具库 =====
#
# 定位: 与主程序无关的基础设施 (日志/JSON/字符串/容器/环境/系统探测/取消令牌/
# 异步卸载), 供 cxx_utilxx / cxx_pluginxx 与各主程序复用。
# 依赖: fmt / simdjson / Boost (头) / iconv + uchardet (可选, 字符编码) /
# liburing (可选, Linux 文件异步 I/O; 导出接口以库名 PkgConfig::uring 声明)
# 产物: 动态库与静态库同时产出 (命名规则: Release 无后缀, Debug 文件名追加 d)
#       Release: libcxx_utilxx_base.so       libcxx_utilxx_base_static.a
#       Debug:   libcxx_utilxx_based.so      libcxx_utilxx_base_staticd.a
#
# 使用 (处理方; 顺序: 先按开关查找条件依赖, 再 find_package 本库):
#   if (XX_LINUX_IO_URING_SUPPORTED)   # 与依赖库构建时的开关保持一致
#     find_package(PkgConfig REQUIRED)
#     pkg_check_modules(uring REQUIRED IMPORTED_TARGET liburing)
#   endif ()
#   find_package(cxx_utilxx_base REQUIRED)
#   target_link_libraries(<your_target> PRIVATE cxx_utilxx_base_static)  # 或 _shared
# 理由: 导出接口以目标名 PkgConfig::uring 声明该条件依赖 (不含库文件路径),
# 目标须在 find_package 之前就绪 (见 cmake/cxx_utilxx_baseConfig.cmake.in)

cmake_minimum_required(VERSION 3.10)
cmake_policy(SET CMP0074 NEW) # find_package 使用 <PackageName>_ROOT 变量
cmake_policy(SET CMP0091 NEW) # MSVC 运行时库由抽象层选择
cmake_policy(SET CMP0144 NEW) # find_package 使用大写的 _ROOT 变量
cmake_policy(SET CMP0167 OLD) # 不使用 CMake 内置 FindBoost 模块

set(UTILXX_BASE_VERSION "0.1.0")
project(cxx_utilxx_base VERSION ${UTILXX_BASE_VERSION} LANGUAGES C CXX)

include(GNUInstallDirs)
include(CMakePackageConfigHelpers)

set(CMAKE_CXX_STANDARD 26)
set(CMAKE_CXX_STANDARD_REQUIRED OFF)

if (XX_IS_MSVC_D)
  list(PREPEND CMAKE_FIND_LIBRARY_SUFFIXES .lib .a)
else ()
  list(PREPEND CMAKE_FIND_LIBRARY_SUFFIXES .a)
endif ()

# 平台/编译器/架构宏 (XX_*_D) 的唯一一份: 嵌套构建沿用上层判定, 独立构建本地推导,
# 其他自研库/主程序/插件都 include 本文件 (安装后也在包目录里, 变量名
# CXX_UTILXX_BASE_PLATFORM_MACROS)
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/xx_platform_macros.cmake")
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/xx_rpath.cmake")

option(CXX_UTILXX_BASE_ENABLE_CHARSET "Enable iconv/uchardet charset support." ON)
# 正则加速 (utilxx/regex.h): 开启后需本机有 HyperScan; 关闭时用 std::regex
# 导出接口以目标名 PkgConfig::hyperscan + 裸库名 hs_runtime 声明该条件依赖
option(CXX_UTILXX_BASE_ENABLE_HYPERSCAN "Use HyperScan for regex (std::regex if off)." OFF)
option(CXX_UTILXX_BASE_USE_BOOST_ASIO "Use Boost.Asio (define UTILXX_USE_BOOST_ASIO)." ON)
# Linux/Android 文件异步 I/O: asio 的底层实现是 io_uring, system.cpp 的运行时探测
# 直接调用 io_uring_queue_init/io_uring_queue_exit; 开启后本库自身需要 liburing
# 头与符号, 导出接口则以**目标名** (PkgConfig::uring) 声明该依赖 —— 处理方须先
# 在本机查找该目标, 再 find_package(cxx_utilxx_base)
option(CXX_UTILXX_BASE_LINUX_IO_URING_SUPPORTED "Linux io_uring supported (asio file async IO)." OFF)

# ===== 对外标识 (编译期常量, 使用方必须声明) =====
# HTTP 服务端 Server 头与 HTTP/WS 客户端 User-Agent 的产品标识与版本号。
# 不再有运行期设置接口 (旧 utilxx_base::setProductName 已删): 两者在编译期定死,
# 以 **PUBLIC** 编译定义随导出目标传播给使用方 —— 同一进程里库、cxx_utilxx、
# 主程序、插件看到的值天然一致 (使用方不必自己再声明)。
# 使用方必须在配置本库时声明 (无默认值, 未声明/非法直接失败):
#   -DXX_PRODUCT_NAME=<名字>       只允许 RFC 9110 token 字符 (会原样进 HTTP 头)
#   -DXX_VERSION_STRING=<版本号>    只允许版本号字符 (字母数字与 . + -)
set(XX_PRODUCT_NAME "" CACHE STRING "对外标识的产品名 (HTTP Server/User-Agent 前缀), 使用方必须声明")
set(XX_VERSION_STRING "" CACHE STRING "对外标识的发布版本号 (产品名/版本号的后半段), 使用方必须声明")
if (XX_PRODUCT_NAME STREQUAL "")
  message(FATAL_ERROR
    "[cxx_utilxx_base] 必须声明产品名: -DXX_PRODUCT_NAME=<名字>\n"
    "  它是编译期常量, 决定 Server / User-Agent 里的产品标识 (没有运行期 setter)\n"
    "  例: -DXX_PRODUCT_NAME=Agentxx")
endif ()
if (NOT XX_PRODUCT_NAME MATCHES "^[A-Za-z0-9!#$%&'*+.^_`|~-]+$")
  message(FATAL_ERROR
    "[cxx_utilxx_base] XX_PRODUCT_NAME='${XX_PRODUCT_NAME}' 含非法字符\n"
    "  只允许 RFC 9110 token 字符: 字母数字与 !#$%&'*+.^_`|~-")
endif ()
if (XX_VERSION_STRING STREQUAL "")
  message(FATAL_ERROR
    "[cxx_utilxx_base] 必须声明发布版本号: -DXX_VERSION_STRING=<版本号>\n"
    "  它是编译期常量, 组成 `产品名/版本号` 标识串 (User-Agent / Server 头)\n"
    "  例: -DXX_VERSION_STRING=1.2.3")
endif ()
if (NOT XX_VERSION_STRING MATCHES "^[0-9A-Za-z][0-9A-Za-z.+-]*$")
  message(FATAL_ERROR
    "[cxx_utilxx_base] XX_VERSION_STRING='${XX_VERSION_STRING}' 含非法字符\n"
    "  只允许字母数字与 . + - (例: 1.2.3 / 2026.1011.0 / 1.0.0-rc1)")
endif ()

# 库产物安装目录: 嵌套构建时由 superbuild 传入 (与上层库同目录, 便于
# 统一管理运行期搜索路径); 独立构建时随标准库目录
if (NOT DEFINED XX_EXEC_INSTALL_PREFIX)
  set(XX_EXEC_INSTALL_PREFIX "${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_LIBDIR}")
endif ()

find_package(PkgConfig REQUIRED)
find_package(Boost CONFIG REQUIRED)
find_package(fmt REQUIRED)
find_package(simdjson REQUIRED)
if (CXX_UTILXX_BASE_ENABLE_CHARSET)
  # 必须显式 CONFIG 模式: CMake >= 3.28 内置 FindIconv 模块会命中系统 iconv
  # (且只创建 Iconv::Iconv 目标), CONFIG 模式强制匹配本项目安装的 iconvConfig.cmake
  find_package(iconv CONFIG REQUIRED)
  find_package(uchardet REQUIRED)
endif ()

# ===== 可选依赖: io_uring =====
# system.cpp 的异步文件 I/O 探测在 -DASIO_HAS_IO_URING 下直接调用
# io_uring_queue_init/io_uring_queue_exit, 本库自身链接该实现; 导出接口只**声明
# 依赖名 PkgConfig::uring**, 不写死库文件路径 —— 处理方 (主程序库/插件/可执行
# 程序) 需先在本机查找该目标, 再 find_package(cxx_utilxx_base)
# (主程序构建按自己的顶层开关判断, 与本处开关同源)。
# 静态变体不携带依赖二进制, 处理方漏查找时会在运行期 (dlopen) 报
# `undefined symbol: io_uring_queue_init`
if (CXX_UTILXX_BASE_LINUX_IO_URING_SUPPORTED)
  pkg_check_modules(uring REQUIRED IMPORTED_TARGET liburing)
endif ()

# ===== 可选依赖: HyperScan (正则加速, 见 include/utilxx/regex.h) =====
# 开启时 utilxx::XXRegex 用 HyperScan, 否则回退 std::regex。
# 与 io_uring 同理: 导出接口只声明依赖名 PkgConfig::hyperscan 与裸库名 hs_runtime
# (libhs.pc 未覆盖后者), 处理方要在 find_package(cxx_utilxx_base) 之前先查目标。
set(_CXX_UTILXX_BASE_EXTRA_LIBS "")
set(_CXX_UTILXX_BASE_EXTRA_DEFS "")
set(_CXX_UTILXX_BASE_EXTRA_INCLUDES "")
set(_CXX_UTILXX_BASE_EXTRA_LINK_DIRS "")
if (CXX_UTILXX_BASE_ENABLE_HYPERSCAN)
  pkg_check_modules(hyperscan REQUIRED IMPORTED_TARGET libhs)
  list(APPEND _CXX_UTILXX_BASE_EXTRA_LIBS PkgConfig::hyperscan hs_runtime)
  set(_CXX_UTILXX_BASE_EXTRA_INCLUDES ${hyperscan_INCLUDE_DIRS})
  set(_CXX_UTILXX_BASE_EXTRA_LINK_DIRS ${hyperscan_LIBRARY_DIRS})
  list(APPEND _CXX_UTILXX_BASE_EXTRA_DEFS UTILXX_BASE_ENABLE_HYPERSCAN=1)
endif ()

set(_CXX_UTILXX_BASE_SOURCES
  src/env.cpp
  src/json.cpp
  src/json_view.cpp
  src/log.cpp
  src/regex.cpp
  src/string_util.cpp
  src/system.cpp
)

# ===== 目标: 静态 + 动态同时产出 =====
# - GCC/Clang: OBJECT 库只编译一次, 动态/静态复用同一批目标文件
# - MSVC: 双编译路径 (导出符号等语义差异, 与项目其它库保持一致)
if (XX_IS_MSVC_D)
  add_library(cxx_utilxx_base_shared SHARED ${_CXX_UTILXX_BASE_SOURCES})
  add_library(cxx_utilxx_base_static STATIC ${_CXX_UTILXX_BASE_SOURCES})
  set(_CXX_UTILXX_BASE_TARGETS cxx_utilxx_base_shared cxx_utilxx_base_static)
else ()
  add_library(cxx_utilxx_base_obj OBJECT ${_CXX_UTILXX_BASE_SOURCES})
  set_target_properties(cxx_utilxx_base_obj PROPERTIES POSITION_INDEPENDENT_CODE ON)
  add_library(cxx_utilxx_base_shared SHARED $<TARGET_OBJECTS:cxx_utilxx_base_obj>)
  add_library(cxx_utilxx_base_static STATIC $<TARGET_OBJECTS:cxx_utilxx_base_obj>)
  set(_CXX_UTILXX_BASE_TARGETS cxx_utilxx_base_obj cxx_utilxx_base_shared cxx_utilxx_base_static)
endif ()

if (XX_IS_DEBUG_D)
  set_target_properties(cxx_utilxx_base_shared PROPERTIES OUTPUT_NAME "cxx_utilxx_based")
  set_target_properties(cxx_utilxx_base_static PROPERTIES OUTPUT_NAME "cxx_utilxx_base_staticd")
else ()
  set_target_properties(cxx_utilxx_base_shared PROPERTIES OUTPUT_NAME "cxx_utilxx_base")
  set_target_properties(cxx_utilxx_base_static PROPERTIES OUTPUT_NAME "cxx_utilxx_base_static")
endif ()

set_target_properties(${_CXX_UTILXX_BASE_TARGETS} PROPERTIES
  PREFIX "lib"
  POSITION_INDEPENDENT_CODE ON
  CXX_STANDARD 26
  CXX_STANDARD_REQUIRED OFF
  LINK_LIBRARIES_STRATEGY "REORDER_MINIMALLY"
)

if (NOT XX_IS_MSVC_D)
  # GCC/Clang: 默认隐藏全部符号, 仅导出头文件中标注 UTILXX_BASE_API 的公开 API
  # (该宏在 GCC/Clang 下展开为 visibility("default"))。与本项目其它模块一致
  # (主程序库/插件均用 hidden + 白名单), 让链接器可安全裁剪内部符号
  # (含静态链入的第三方符号与 std 模板实例)。
  set_target_properties(${_CXX_UTILXX_BASE_TARGETS} PROPERTIES
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
  )
endif ()

if (XX_IS_MSVC_D)
  # 导出面控制 (MSVC): 动态库默认不导出任何符号, 仅导出标注 UTILXX_BASE_API 的公开 API。
  # 不能使用 WINDOWS_EXPORT_ALL_SYMBOLS (CMake 自动导出): 该机制要解析每个 .obj 的
  # 符号表生成 .def, 而 /GL (LTO) 产物不含符号表 (dumpbin: "ANONYMOUS OBJECT"),
  # 解析必失败 ("unrecognized file format in 'xxx.obj, 0'"), 即自动导出与 LTO 互斥。
  target_compile_definitions(cxx_utilxx_base_shared PRIVATE CXX_UTILXX_BASE_EXPORTS)
endif ()

# 静态链接本库的使用方走此定义: 头文件中的 UTILXX_BASE_API 展开为空 (避免 dllimport)
target_compile_definitions(cxx_utilxx_base_static PUBLIC CXX_UTILXX_BASE_STATIC=1)

# ===== usage requirements: 施加到全部目标 (obj 供编译, shared/static 供传播) =====
set(_CXX_UTILXX_BASE_LINK_LIBS fmt::fmt simdjson::simdjson)
if (CXX_UTILXX_BASE_ENABLE_CHARSET)
  list(APPEND _CXX_UTILXX_BASE_LINK_LIBS uchardet::libuchardet Iconv::iconv)
  # Iconv::charset 仅 libiconv-native 的 config 提供 (Windows 需要 charset 支持)
  if (TARGET Iconv::charset)
    list(APPEND _CXX_UTILXX_BASE_LINK_LIBS Iconv::charset)
  endif ()
endif ()
if (CXX_UTILXX_BASE_LINUX_IO_URING_SUPPORTED)
  # 导出接口只声明依赖名 PkgConfig::uring (不写死库文件路径): 处理方自行
  # pkg_check_modules(uring REQUIRED IMPORTED_TARGET liburing) 解析;
  # 本库自身 (obj/shared 供链接) 也经该目标链接, 静态变体经 INTERFACE 传给处理方
  list(APPEND _CXX_UTILXX_BASE_LINK_LIBS PkgConfig::uring)
endif ()
if (XX_IS_WIN_D)
  # asio 网络栈: ws2_32 (socket) / mswsock (AcceptEx 等, MinGW 需显式链接)
  list(APPEND _CXX_UTILXX_BASE_LINK_LIBS ws2_32 mswsock)
endif ()
list(APPEND _CXX_UTILXX_BASE_LINK_LIBS ${_CXX_UTILXX_BASE_EXTRA_LIBS})

foreach (_t ${_CXX_UTILXX_BASE_TARGETS})
  target_compile_definitions(${_t} PUBLIC
    ${XX_PLATFORM_COMPILE_DEFINITIONS}
    BOOST_ASIO_STANDALONE=1
    ASIO_STANDALONE=1
    BOOST_ASIO_NO_DEPRECATED=1
    ASIO_NO_DEPRECATED=1
    BOOST_ASIO_HAS_STD_INVOKE_RESULT=1
    ASIO_HAS_STD_INVOKE_RESULT=1
    BOOST_PROCESS_USE_STD_FS=1
  )
  # 对外标识 (产品名 / 版本号): 编译期常量, 本库与使用方必须拿到同一套值,
  # 因此作为 PUBLIC 编译定义随导出目标传播
  target_compile_definitions(${_t} PUBLIC
    "XX_PRODUCT_NAME=\"${XX_PRODUCT_NAME}\""
    "XX_VERSION_STRING=\"${XX_VERSION_STRING}\""
  )
  if (CXX_UTILXX_BASE_USE_BOOST_ASIO)
    target_compile_definitions(${_t} PUBLIC UTILXX_USE_BOOST_ASIO=1)
  endif ()
  if (XX_IS_WIN_D)
    target_compile_definitions(${_t} PUBLIC _WIN32_WINNT=0x0A00)
  endif ()
  target_compile_definitions(${_t} PUBLIC ${_CXX_UTILXX_BASE_EXTRA_DEFS})
  target_include_directories(${_t} PUBLIC
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
    $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>
  )
  # asio 前缀映射: 源码写 asio/xxx.hpp, 由 ${Boost_INCLUDE_DIRS}/boost/ 命中
  # boost/asio/xxx.hpp; boost asio 内部 <boost/asio/...> 由 ${Boost_INCLUDE_DIRS} 命中。
  # 两个 include 根缺一会让内部头回退到系统 Boost, 与主程序 asio 混用
  target_include_directories(${_t} SYSTEM PUBLIC
    "${Boost_INCLUDE_DIRS}"
    "${Boost_INCLUDE_DIRS}/boost/"
  )
  # 依赖全部 PUBLIC 传递 (静态库处理者需连带链接)
  target_link_libraries(${_t} PUBLIC ${_CXX_UTILXX_BASE_LINK_LIBS})
  if (CXX_UTILXX_BASE_LINUX_IO_URING_SUPPORTED)
    # 本库自身编译 system.cpp 需要 <liburing.h>: 只作本库内部编译用, 不进导出接口
    target_include_directories(${_t} SYSTEM PRIVATE ${uring_INCLUDE_DIRS})
  endif ()
  if (CXX_UTILXX_BASE_ENABLE_HYPERSCAN)
    # 本库自身编译 regex.cpp 需要 <hs_compile.h> 与 hs_runtime: 只作内部编译/链接用
    target_include_directories(${_t} SYSTEM PRIVATE ${_CXX_UTILXX_BASE_EXTRA_INCLUDES})
    target_link_directories(${_t} PRIVATE ${_CXX_UTILXX_BASE_EXTRA_LINK_DIRS})
  endif ()
endforeach ()
unset(_t)

# 动态库自身目录搜索路径 ($ORIGIN, 仅 ELF 生效)
cxx_lib_set_own_dir_rpath(cxx_utilxx_base_shared)

# 只在自己是顶层工程时安装/导出: 被主工程 add_subdirectory 引入时,
# 依赖目标 (fmt / simdjson / uchardet / iconv / html2md) 不在同一个导出集里,
# install(EXPORT) 会报 "requires target ... not in any export set"; 那种用法也不需要安装。
if (CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
  # ===== 安装与导出 =====
  install(TARGETS cxx_utilxx_base_shared cxx_utilxx_base_static
    EXPORT cxx_utilxx_baseTargets
    DESTINATION "${XX_EXEC_INSTALL_PREFIX}"
    LIBRARY DESTINATION "${XX_EXEC_INSTALL_PREFIX}"
    RUNTIME DESTINATION "${XX_EXEC_INSTALL_PREFIX}"
    ARCHIVE DESTINATION "${XX_EXEC_INSTALL_PREFIX}"
  )
  install(DIRECTORY include/ DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}")
  install(EXPORT cxx_utilxx_baseTargets
    NAMESPACE ""
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/cxx_utilxx_base"
  )

  configure_package_config_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/cxx_utilxx_baseConfig.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/cxx_utilxx_baseConfig.cmake"
    INSTALL_DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/cxx_utilxx_base"
  )
  install(FILES "${CMAKE_CURRENT_BINARY_DIR}/cxx_utilxx_baseConfig.cmake"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/cxx_utilxx_base"
  )
  # 平台/编译器/架构宏推导脚本 (全项目唯一一份): 随包安装, 使用方经
  # cxx_utilxx_baseConfig.cmake 的 CXX_UTILXX_BASE_PLATFORM_MACROS 找到它
  install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/cmake/xx_platform_macros.cmake"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/cxx_utilxx_base"
  )
else ()
  message(STATUS "[cxx_utilxx_base] add_subdirectory 引入: 跳过 install/export")
endif ()
