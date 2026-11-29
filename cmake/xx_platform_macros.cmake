# ===== 平台/编译器/架构宏推导 (XX_*_D) —— 全项目唯一一份 =====
#
# 使用方 (不要各自复制一份):
# - cxx_utilxx / cxx_pluginxx / cxx_pluginxx_ui / agentxx 主程序 / agentxx 插件目录
#   都 include 本文件; 路径按下列顺序解析 (见各 CMakeLists 的查找段):
#   调用方传入的 CXX_UTILXX_BASE_PLATFORM_MACROS → 同仓并列的 cxx_utilxx_base 源码目录
#   → find_package(cxx_utilxx_base) 的包目录 (cxx_utilxx_baseConfig.cmake 给出该变量)
# - 嵌套构建 (作为 superbuild 的子项目) 时上层通常已传入 XX_*_D, 本文件只补未定义的
#   变量, 因此与上层判定一致, 不会被覆盖;
# - 独立构建 (第三方/其他主程序直接 add_subdirectory 或在 find_package 前构建) 时
#   上层未传入, 此处按 CMAKE_SYSTEM_NAME / CMAKE_SYSTEM_PROCESSOR / 编译器 ID 本地推导。
#
# 代码里统一用 XX_IS_*_D, 不要直接写 _WIN32 / _MSC_VER / __linux__ / __APPLE__ /
# _M_* 一类编译器内置宏 (内置宏无法由 CMake 统一控制, 交叉编译/模拟环境/未来工具链
# 变化时判定规则就会散开)。**例外**是导出的 C ABI 接口头 —— `agentxx/ffi_api.h`、
# `agentxx/plugin/api/**`、`pluginxx/api/**` 及其引用的头: 这些头必须"只有头文件
# 就能用" (第三方插件/外部语言不经过我们的 CMake), 所以它们继续用内置宏。
#
# 用法: include("${CXX_UTILXX_BASE_PLATFORM_MACROS}")
# 结果: 定义变量 XX_IS_<平台>_D / XX_IS_<工具链>_D / XX_IS_<架构>_D (取值 0 或 1),
#       以及打包好编译定义的 XX_PLATFORM_COMPILE_DEFINITIONS

if (NOT DEFINED XX_IS_LINUX_D)
  set(XX_IS_LINUX_D 0)
endif ()
if (NOT DEFINED XX_IS_WIN_D)
  set(XX_IS_WIN_D 0)
endif ()
if (NOT DEFINED XX_IS_MACOS_D)
  set(XX_IS_MACOS_D 0)
endif ()
if (NOT DEFINED XX_IS_ANDROID_D)
  set(XX_IS_ANDROID_D 0)
endif ()
if (NOT DEFINED XX_IS_IOS_D)
  set(XX_IS_IOS_D 0)
endif ()
if (NOT DEFINED XX_IS_MSVC_D)
  set(XX_IS_MSVC_D 0)
endif ()
if (NOT DEFINED XX_IS_GCC_D)
  set(XX_IS_GCC_D 0)
endif ()
if (NOT DEFINED XX_IS_CLANG_D)
  set(XX_IS_CLANG_D 0)
endif ()
if (NOT DEFINED XX_IS_MINGW_D)
  set(XX_IS_MINGW_D 0)
endif ()
if (NOT DEFINED XX_IS_X86_64_D)
  set(XX_IS_X86_64_D 0)
endif ()
if (NOT DEFINED XX_IS_X86_32_D)
  set(XX_IS_X86_32_D 0)
endif ()
if (NOT DEFINED XX_IS_ARM64_D)
  set(XX_IS_ARM64_D 0)
endif ()
if (NOT DEFINED XX_IS_ARM32_D)
  set(XX_IS_ARM32_D 0)
endif ()
if (NOT DEFINED XX_IS_RISCV64_D)
  set(XX_IS_RISCV64_D 0)
endif ()
if (NOT DEFINED XX_IS_LOONGARCH64_D)
  set(XX_IS_LOONGARCH64_D 0)
endif ()
if (NOT DEFINED XX_IS_DEBUG_D)
  if (CMAKE_BUILD_TYPE STREQUAL "Debug" OR CMAKE_BUILD_TYPE STREQUAL "RelWithDebInfo")
    set(XX_IS_DEBUG_D 1)
  else ()
    set(XX_IS_DEBUG_D 0)
  endif ()
endif ()
if (NOT DEFINED XX_IS_RELEASE_D)
  if (XX_IS_DEBUG_D)
    set(XX_IS_RELEASE_D 0)
  else ()
    set(XX_IS_RELEASE_D 1)
  endif ()
endif ()

# 平台判定 (仅在上层未给出任何平台标志时执行)
if (NOT XX_IS_LINUX_D AND NOT XX_IS_WIN_D AND NOT XX_IS_MACOS_D
    AND NOT XX_IS_ANDROID_D AND NOT XX_IS_IOS_D)
  if (CMAKE_SYSTEM_NAME STREQUAL "Windows")
    set(XX_IS_WIN_D 1)
  elseif (CMAKE_SYSTEM_NAME STREQUAL "Android")
    set(XX_IS_ANDROID_D 1)
  elseif (APPLE AND CMAKE_SYSTEM_NAME STREQUAL "Darwin")
    set(XX_IS_MACOS_D 1)
  elseif (APPLE AND CMAKE_SYSTEM_NAME STREQUAL "iOS")
    set(XX_IS_IOS_D 1)
  elseif (CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set(XX_IS_LINUX_D 1)
  endif ()
endif ()

# 编译器判定 (仅在上层未给出任何编译器标志时执行)
if (NOT XX_IS_MSVC_D AND NOT XX_IS_GCC_D AND NOT XX_IS_CLANG_D)
  if (MSVC)
    set(XX_IS_MSVC_D 1)
  elseif (CMAKE_C_COMPILER_ID MATCHES "GNU")
    set(XX_IS_GCC_D 1)
  elseif (CMAKE_C_COMPILER_ID MATCHES "Clang")
    set(XX_IS_CLANG_D 1)
  endif ()
endif ()

# MinGW: Windows 目标 + 非 MSVC 编译器
if (XX_IS_WIN_D AND NOT XX_IS_MSVC_D)
  set(XX_IS_MINGW_D 1)
endif ()

# 架构判定 (仅在上层未给出任何架构标志时执行)
# - CMAKE_SYSTEM_PROCESSOR 各家写法不一 (AMD64 / x86_64 / aarch64 / armv7-a ...),
#   这里归一化成固定几个名字; 交叉编译时它就是目标架构
if (NOT XX_IS_X86_64_D AND NOT XX_IS_X86_32_D AND NOT XX_IS_ARM64_D
    AND NOT XX_IS_ARM32_D AND NOT XX_IS_RISCV64_D AND NOT XX_IS_LOONGARCH64_D)
  string(TOLOWER "${CMAKE_SYSTEM_PROCESSOR}" _xx_cpu)
  if (_xx_cpu MATCHES "^(x86_64|amd64|x64)$")
    set(XX_IS_X86_64_D 1)
  elseif (_xx_cpu MATCHES "^(i[3-6]86|x86)$")
    set(XX_IS_X86_32_D 1)
  elseif (_xx_cpu MATCHES "^(aarch64|arm64|arm64e)$")
    set(XX_IS_ARM64_D 1)
  elseif (_xx_cpu MATCHES "^(arm|armv[4-9].*)$")
    set(XX_IS_ARM32_D 1)
  elseif (_xx_cpu MATCHES "^riscv64$")
    set(XX_IS_RISCV64_D 1)
  elseif (_xx_cpu MATCHES "^loongarch64$")
    set(XX_IS_LOONGARCH64_D 1)
  endif ()
  unset(_xx_cpu)
endif ()

# 供各库的 CMakeLists 统一施加到自己的全部目标 (含 INTERFACE 传播)
# - 新增宏只改这一处, agentxx 的 lib/plugins 直接用该变量, 不再手抄列表
set(XX_PLATFORM_COMPILE_DEFINITIONS
  XX_IS_DEBUG_D=${XX_IS_DEBUG_D}
  XX_IS_RELEASE_D=${XX_IS_RELEASE_D}
  XX_IS_LINUX_D=${XX_IS_LINUX_D}
  XX_IS_WIN_D=${XX_IS_WIN_D}
  XX_IS_MACOS_D=${XX_IS_MACOS_D}
  XX_IS_ANDROID_D=${XX_IS_ANDROID_D}
  XX_IS_IOS_D=${XX_IS_IOS_D}
  XX_IS_MINGW_D=${XX_IS_MINGW_D}
  XX_IS_MSVC_D=${XX_IS_MSVC_D}
  XX_IS_GCC_D=${XX_IS_GCC_D}
  XX_IS_CLANG_D=${XX_IS_CLANG_D}
  XX_IS_X86_64_D=${XX_IS_X86_64_D}
  XX_IS_X86_32_D=${XX_IS_X86_32_D}
  XX_IS_ARM64_D=${XX_IS_ARM64_D}
  XX_IS_ARM32_D=${XX_IS_ARM32_D}
  XX_IS_RISCV64_D=${XX_IS_RISCV64_D}
  XX_IS_LOONGARCH64_D=${XX_IS_LOONGARCH64_D}
)

message("[xx] platform: linux=${XX_IS_LINUX_D} win=${XX_IS_WIN_D} macos=${XX_IS_MACOS_D} "
        "android=${XX_IS_ANDROID_D} ios=${XX_IS_IOS_D} | toolchain: msvc=${XX_IS_MSVC_D} "
        "gcc=${XX_IS_GCC_D} clang=${XX_IS_CLANG_D} mingw=${XX_IS_MINGW_D} | "
        "arch: x86_64=${XX_IS_X86_64_D} x86_32=${XX_IS_X86_32_D} arm64=${XX_IS_ARM64_D} "
        "arm32=${XX_IS_ARM32_D} riscv64=${XX_IS_RISCV64_D} "
        "loongarch64=${XX_IS_LOONGARCH64_D} | debug=${XX_IS_DEBUG_D}")
