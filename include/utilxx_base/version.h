#pragma once

/// utilxx 版本标识与产品标识
///
/// - 版本号由构建侧经宏 `XX_VERSION_STRING` 注入 (superbuild 传入项目版本号);
///   未注入时回退 "0.1.0"
/// - 产品名是**编译期常量**: 由构建本库的一方在 CMake 里声明
///   `-DXX_PRODUCT_NAME=<名字>` (见 CMakeLists.txt 与 README), 未声明时配置期直接失败。
///   不再提供运行期 setter —— 一个进程里只有一份库实例, 名字在编译期定死,
///   避免"谁先调用谁生效"的隐式全局状态
/// - 两者组成对外标识串 (见 [productToken]), 用于 HTTP 服务端 `Server` 头、
///   HTTP 客户端 `User-Agent` 与 WS 客户端 `User-Agent` 等
/// - 区分: 此处为软件发行版本, 与插件 ABI 契约版本 (`PLUGINXX_API_VERSION`) 无关

#ifndef XX_VERSION_STRING
#define XX_VERSION_STRING "0.1.0"
#endif

#include <string>
#include <string_view>

#include "utilxx_base/export.h"

namespace utilxx_base {

/// 项目发布版本字符串视图 (如 "0.1.0")
inline constexpr std::string_view kVersion = XX_VERSION_STRING;

/// 当前构建的产品名 (编译期常量; 由构建方经 `-DXX_PRODUCT_NAME` 声明)
[[nodiscard]] UTILXX_BASE_API std::string productName();

/// 对外标识串: `产品名/版本号` (如 "myapp/1.0.0")
/// - 形如 RFC 9110 的 `product = token ["/" product-version]`, 可直接用作
///   `User-Agent` / `Server` 头的值
[[nodiscard]] UTILXX_BASE_API std::string productToken();

} // namespace utilxx_base
