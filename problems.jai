// ============================================================================
// 题库加载器
//
// 题目以文件形式存放在 problems/ 目录：每个题目一个 .txt 文件，使用分节文本格式。
// 服务器启动时（init_problems）扫描该目录，解析每个文件，生成 Problem。
//
// 新增题目：在 problems/ 下新建一个 .txt 文件即可，无需改代码。
// 文件格式见 README.md 的「如何新增题目」一节。
// ============================================================================

Problem :: struct {
    id: s32;
    title: string;
    difficulty: string;   // "Easy" / "Medium" / "Hard"
    description: string;
    examples: [] Example;
    constraints: [] string;
    starter_code: string; // 用户要实现的函数（含类型签名与 TODO 体）
    driver: string;       // 判题 driver（反序列化 -> 调用 -> 序列化），内含 main
    test_cases: [] Test_Case;
}

Example :: struct {
    input: string;
    output: string;
    explanation: string;
}

Test_Case :: struct {
    input: string;
    expected: string;
}

problems: [..] Problem;

PROBLEMS_DIR :: "problems";

File_Utilities :: #import "File_Utilities";

// ----------------------------------------------------------------------------
// 分节文本解析
//
// 题目文件格式：
//   id: 1
//   title: 两数之和
//   difficulty: Easy
//
//   === description ===
//   多行题目描述……
//
//   === examples ===
//   输入 || 输出 || 解释
//
//   === constraints ===
//   每行一条约束
//
//   === starter_code ===
//   起始代码（多行 Jai）
//
//   === driver ===
//   判题 driver（多行 Jai，内含 main）
//
//   === test_cases ===
//   输入 => 期望输出
// ----------------------------------------------------------------------------

// 判断一行是否是分节标记 "=== name ==="。
section_name_from_line :: (line: string) -> string, bool {
    t := trim(line);
    if !begins_with(t, "===") return "", false;
    if !ends_with(t, "===") return "", false;
    if t.count <= 6 return "", false;
    name := trim(slice(t, 3, t.count - 6));
    if name.count == 0 return "", false;
    return name, true;
}

// 把某个分节里累积的多行内容转成字符串，并去掉末尾空白（含末尾空行）。
section_content :: (builder: *String_Builder) -> string {
    return trim_right(builder_to_string(builder));
}

parse_examples :: (content: string) -> [] Example {
    result: [..] Example;
    lines := split(content, "\n");
    for lines {
        t := trim(it);
        if t.count == 0 continue;
        parts := split(t, "||");
        ex: Example;
        if parts.count > 0 ex.input = trim(parts[0]);
        if parts.count > 1 ex.output = trim(parts[1]);
        if parts.count > 2 ex.explanation = trim(parts[2]);
        array_add(*result, ex);
    }
    return result;
}

parse_lines :: (content: string) -> [] string {
    result: [..] string;
    lines := split(content, "\n");
    for lines {
        t := trim(it);
        if t.count == 0 continue;
        array_add(*result, t);
    }
    return result;
}

parse_test_cases :: (content: string) -> [] Test_Case {
    result: [..] Test_Case;
    lines := split(content, "\n");
    for lines {
        t := trim(it);
        if t.count == 0 continue;
        tc: Test_Case;
        found, input, expected := split_from_left(t, "=>");
        if found {
            tc.input = trim(input);
            tc.expected = trim(expected);
        } else {
            tc.input = t;
            tc.expected = "";
        }
        array_add(*result, tc);
    }
    return result;
}

// 把一个分节的内容写入 Problem 的对应字段。
apply_section :: (p: *Problem, name: string, builder: *String_Builder) {
    content := section_content(builder);
    if name == "description" {
        p.description = content;
    } else if name == "examples" {
        p.examples = parse_examples(content);
    } else if name == "constraints" {
        p.constraints = parse_lines(content);
    } else if name == "starter_code" {
        p.starter_code = content;
    } else if name == "driver" {
        p.driver = content;
    } else if name == "test_cases" {
        p.test_cases = parse_test_cases(content);
    }
}

// 解析一个题目文件的内容。
parse_problem :: (text: string) -> Problem, bool {
    p: Problem;
    p.id = -1;

    lines := split(text, "\n");

    section := "";               // 当前分节名；"" 表示文件头（id / title / difficulty）
    builder: String_Builder;

    for lines {
        name, is_section := section_name_from_line(it);
        if is_section {
            apply_section(*p, section, *builder);
            section = name;
            continue;
        }

        if section == "" {
            t := trim(it);
            if t.count == 0 continue;
            found, key, value := split_from_left(t, #char ":");
            if !found continue;
            key = trim(key);
            value = trim(value);
            if key == "id" {
                v, ok, _ := string_to_int(value);
                if ok p.id = cast(s32) v;
            } else if key == "title" {
                p.title = value;
            } else if key == "difficulty" {
                p.difficulty = value;
            }
        } else {
            append(*builder, it);
            append(*builder, "\n");
        }
    }
    apply_section(*p, section, *builder);

    if p.id < 0 return .{}, false;
    if p.title.count == 0 return .{}, false;
    if p.driver.count == 0 return .{}, false;
    return p, true;
}

sort_problems :: () {
    for i: 1..problems.count-1 {
        key := problems[i];
        j := i - 1;
        while (j >= 0) && (problems[j].id > key.id) {
            problems[j + 1] = problems[j];
            j -= 1;
        }
        problems[j + 1] = key;
    }
}

// 扫描 problems/ 目录，加载所有 .txt 题目文件。
init_problems :: () {
    files := File_Utilities.file_list(PROBLEMS_DIR);
    for files {
        if !ends_with(it, ".txt") continue;
        content, ok := File.read_entire_file(it, log_errors=false);
        if !ok {
            print("Warning: 无法读取题目文件 '%'\n", it);
            continue;
        }
        normalize_line_endings(*content);
        p, ok2 := parse_problem(content);
        if !ok2 {
            print("Warning: 无法解析题目文件 '%'\n", it);
            continue;
        }
        array_add(*problems, p);
    }
    sort_problems();
    print("已从 '%' 加载 % 道题。\n", PROBLEMS_DIR, problems.count);
}

find_problem :: (id: s32) -> *Problem {
    for * problems {
        if it.id == id return it;
    }
    return null;
}
