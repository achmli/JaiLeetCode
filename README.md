# Jai LeetCode

一个用 **Jai 语言** 编写的本地 LeetCode 仿制品：浏览器访问网页，在线用 Jai 解题，由 Jai 判题机编译并运行你的代码、与测试用例比对。

- **前端**：模仿 LeetCode 的网页（题库列表 + 题目详情 + 代码编辑器 + 运行/提交 + 结果面板）。
- **后端**：纯 Jai 编写的 HTTP 服务器（基于 Socket 模块），提供 JSON REST API。
- **判题机**：纯 Jai —— 把用户代码写入 `tmp/solution.jai`，调用 `jai.exe` 编译，再逐个测试用例运行 `solution.exe` 并比对输出。

## 快速开始

1. 确保已安装 Jai 编译器，并且 `C:\jai\bin\jai.exe` 存在。
   （如果 jai 装在其他位置，请修改 `server.jai` 顶部的 `JAI_COMPILER_PATH` 常量。）

2. 编译并启动服务器（Windows 下直接双击 `run.bat`，或在终端执行）：

   ```
   C:\jai\bin\jai.exe server.jai -release
   server.exe
   ```

3. 打开浏览器访问 <http://localhost:8080>，即可看到题库。

   端口也可修改（`server.jai` 顶部的 `HTTP_PORT`）。

## 使用

- 点击题目进入详情页，左侧是题目描述/示例/约束，右侧是 Jai 代码编辑器。
- 点击 **运行** 或 **提交**：判题机会编译你的代码并运行全部测试用例，展示每个用例的通过/失败、期望输出与实际输出。
- 通过全部用例后，该题在题库中会标记为 ✓（内存态，重启后清空）。
- 按 `Tab` 在编辑器内缩进。

## 解法接口（类型化签名，像 LeetCode 一样）

每道题用户实现一个**带类型签名**的函数，不用手动解析字符串。例如：

```jai
// 两数之和
two_sum :: (nums: [] int, target: int) -> [2] int {
    for i: 0..nums.count-1 {
        for j: i+1..nums.count-1 {
            if nums[i] + nums[j] == target {
                return .[i, j];
            }
        }
    }
    return .[0, 0];
}
```

字符串的反序列化（把测试用例变成 `nums`、`target`）和结果序列化都由每道题配套的 **driver** 自动完成，用户只写算法。

判题机生成的完整程序结构：

```jai
#import "Basic";
#import "String";

// ================= 用户解法 =================
<用户写的函数，例如 two_sum>

// ================= 判题 driver（该题自带） =================
main :: () {
    args := get_command_line_arguments();
    // 1. 把 args[1] 反序列化成类型化参数
    // 2. 调用用户函数
    // 3. 把结果序列化后 print 出来
}
```

## HTTP API（开放接口）

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/` | 网页（题库） |
| GET | `/api/problems` | 题目列表 JSON |
| GET | `/api/problem?id=1` | 单题详情 JSON |
| POST | `/api/judge` | 判题，body：`{"problem_id":1,"code":"..."}` |

判题响应示例：

```json
{
  "status": "done",
  "results": [
    {"input":"2,7,11,15;9","expected":"0,1","actual":"0,1","pass":true}
  ],
  "all_pass": true
}
```

编译失败时返回 `{"status":"compile_error","error":"<jai 编译错误信息>"}`。

## 如何新增题目

在 `problems/` 目录下新建一个 `.txt` 文件（文件名随意，建议用「编号_英文名.txt」），按下面的分节格式填写，然后**重启服务器**即可（无需改代码、无需重新编译）：

```text
id: 7
title: 题目名称
difficulty: Easy

=== description ===
题目描述（可多行，空行会保留为段落分隔）

=== examples ===
输入 || 输出 || 解释（解释可省略）
输入2 || 输出2 ||

=== constraints ===
每行一条约束

=== starter_code ===
// 展示给用户的起始代码（含类型签名 + TODO 体）
my_func :: (x: int) -> int {
    // TODO: 实现算法
    return 0;
}

=== driver ===
main :: () {
    args := get_command_line_arguments();
    x, _, _ := string_to_int(args[1]);
    print("%", my_func(x));
}

=== test_cases ===
输入1 => 期望输出1
输入2 => 期望输出2
```

字段说明：

- 文件头三行：`id`（题目编号，唯一）、`title`（标题）、`difficulty`（"Easy"/"Medium"/"Hard"）。
- 每个 `=== 名称 ===` 开始一个分节，内容直到下一个分节标记或文件结束。
  - `description`：题目描述，多行，可含空行。
  - `examples`：每行一个示例，用 `||` 分隔「输入 / 输出 / 解释」。
  - `constraints`：每行一条约束。
  - `starter_code`：展示给用户的起始代码（类型化函数签名 + TODO 体）。
  - `driver`：判题 driver（把测试输入反序列化 → 调用用户函数 → 序列化输出），必须包含 `main`。
  - `test_cases`：每行一个用例，用 `=>` 分隔「输入 / 期望输出」。
- 服务器启动时会扫描 `problems/` 目录并按 `id` 升序排列，修改题目后重启服务器即可生效。

## 目录结构

```
JaiLeetCode/
├── server.jai      # HTTP 服务器 + 路由 + 判题机（主程序）
├── json.jai        # 极简 JSON 解析 / 转义
├── problems.jai    # 题库加载器（扫描 problems/ 目录）
├── problems/       # 题目目录（每道题一个 .txt 文件）
├── web/            # 前端静态文件
│   ├── index.html
│   ├── style.css
│   └── app.js
├── tmp/            # 判题临时目录（solution.jai / solution.exe）
├── run.bat         # 一键编译并启动
└── README.md
```

## 说明与已知限制

- 服务器是单线程、面向本地使用的简单实现，每个连接处理完即关闭。
- 判题机对每次提交都调用 `jai.exe` 编译（约 1~2 秒），与 LeetCode 的提交体验一致。
- 未做沙箱隔离：提交的代码就是本机 Jai 程序，请只运行你信任的代码。
- 判题机的解析/内存方面采用了最简实现，面向本地演示；如需更强判题（时间/内存限制、多语言、沙箱），可以此为基础扩展。
