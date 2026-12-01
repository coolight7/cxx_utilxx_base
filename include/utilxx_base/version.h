#pragma once

/// utilxx 版本标识与产品标识
///
/// - 两个值都是**编译期常量**, 由构建方在 CMake 里声明后以宏传给编译器:
///     - `XX_VERSION_STRING`: 发布版本号 (如 "2026.1011.0")
///     - `XX_PRODUCT_NAME`:   对外标识的产品名 (如 "Agentxx")
/// - 本库把两者作为 **PUBLIC** 编译定义随导出目标传播, 因此同一进程里所有模块
///   (本库 / cxx_utilxx / 主程序 / 插件) 看到的名字与版本号天然一致:
///   使用方 link 到 `cxx_utilxx_base` 目标即可, 不必也不应该自己再声明成别的值
/// - 未声明时**编译期直接报错**: 没有隐藏默认值, 也不会退化成库名
/// - 两者组成对外标识串 (见 [productToken]), 用于 HTTP 服务端 `Server` 头、
///   HTTP 客户端 `User-Agent` 与 WS 客户端 `User-Agent` 等
/// - 区分: 此处为软件发行版本, 与插件 ABI 契约版本 (`PLUGINXX_API_VERSION`) 无关

#ifndef XX_VERSION_STRING
#error "XX_VERSION_STRING 未定义: 构建依赖链时须声明发布版本号 (CMake 变量 XX_VERSION_STRING)"
#endif

#ifndef XX_PRODUCT_NAME
#error "XX_PRODUCT_NAME 未定义: 构建依赖链时须声明产品名 (CMake 变量 XX_PRODUCT_NAME)"
#endif

#include <string>
#include <string_view>

namespace utilxx_base {

/// 发布版本号 (编译期常量; 构建方经 `-DXX_VERSION_STRING=...` 声明)
inline constexpr std::string_view kVersion = XX_VERSION_STRING;

/// 产品名 (编译期常量; 构建方经 `-DXX_PRODUCT_NAME=...` 声明)
inline constexpr std::string_view kProductName = XX_PRODUCT_NAME;

/// 编译期检查: 两个宏都必须是非空字符串字面量
/// - 拼错的 `-DXX_PRODUCT_NAME=` (空值) 在 CMake 侧已拦一次, 这里是第二道
static_assert(sizeof(XX_VERSION_STRING) > 1, "XX_VERSION_STRING 不能为空");
static_assert(sizeof(XX_PRODUCT_NAME) > 1, "XX_PRODUCT_NAME 不能为空");

/// 当前构建的产品名 (等价于 [kProductName])
[[nodiscard]] inline std::string productName() {
    return std::string{kProductName};
}

/// 对外标识串: `产品名/版本号` (如 "myapp/1.0.0")
/// - 形如 RFC 9110 的 `product = token ["/" product-version]`, 可直接用作
///   `User-Agent` / `Server` 头的值
[[nodiscard]] inline std::string productToken() {
    std::string token{kProductName};
    token.push_back('/');
    token.append(kVersion);
    return token;
}

} // namespace utilxx_base
