/// 产品名与对外标识串 (见 utilxx_base/version.h)
///
/// 产品名来自构建期宏 `XX_PRODUCT_NAME` (由 CMake 变量 `XX_PRODUCT_NAME` 注入),
/// 是编译期常量, 没有运行期存储, 因此本文件不需要互斥量。

#include "utilxx_base/version.h"

#ifndef XX_PRODUCT_NAME
#error "XX_PRODUCT_NAME 未定义: 构建 cxx_utilxx_base 必须声明产品名 (见 CMakeLists.txt)"
#endif

#include <string>

namespace {

/// 编译期产品名 (CMake 保证非空且只含 RFC 9110 token 字符)
constexpr std::string_view kProductName = XX_PRODUCT_NAME;

} // namespace

std::string utilxx_base::productName() {
    return std::string{kProductName};
}

std::string utilxx_base::productToken() {
    // 一次分配拼好 product = 产品名 "/" 版本号
    std::string token{kProductName};
    token.push_back('/');
    token.append(kVersion);
    return token;
}
