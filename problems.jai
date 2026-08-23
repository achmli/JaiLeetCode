// ============================================================================
// 题目定义（Jai 版 LeetCode 的题库）
//
// 每道题用户实现一个【带类型签名】的函数，例如：
//     two_sum :: (nums: [] int, target: int) -> [2] int
// 判题时，每道题配有一个 driver（见各题的 driver 字段），负责：
//     把字符串测试用例反序列化成类型化参数 -> 调用用户函数 -> 把结果序列化成字符串。
// 用户不需要关心字符串解析/序列化。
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

init_problems :: () {
    // ---------------------------------------------------------------- 1
    {
        p: Problem;
        p.id = 1;
        p.title = "两数之和";
        p.difficulty = "Easy";
        p.description = #string END
给定一个整数数组 nums 和一个整数目标值 target，请你在该数组中找出和为目标值 target 的那两个整数，并返回它们的数组下标。

你可以假设每种输入只会对应一个答案，并且你不能使用两次相同的元素。

你可以按任意顺序返回答案。
END
        p.examples = .[
            Example.{input = "nums = [2,7,11,15], target = 9", output = "[0,1]", explanation = "因为 nums[0] + nums[1] == 9，返回 [0,1]。"},
            Example.{input = "nums = [3,2,4], target = 6",    output = "[1,2]", explanation = ""},
            Example.{input = "nums = [3,3], target = 6",      output = "[0,1]", explanation = ""},
        ];
        p.constraints = .[
            "2 <= nums.length <= 10^4",
            "-10^9 <= nums[i] <= 10^9",
            "-10^9 <= target <= 10^9",
            "只会存在一个有效答案",
        ];
        p.starter_code = #string END
// 两数之和：在 nums 中找出两个和为 target 的数，返回它们的下标。
two_sum :: (nums: [] int, target: int) -> [2] int {
    // TODO: 实现算法，返回两个下标
    return .[0, 0];
}
END
        p.driver = #string END
main :: () {
    args := get_command_line_arguments();
    input := args[1];
    semi := find_index_from_left(input, #char ";");
    nums_str := slice(input, 0, semi);
    target_str := slice(input, semi + 1, input.count - semi - 1);
    target, _, _ := string_to_int(target_str);
    parts := split(nums_str, ",");
    nums := NewArray(parts.count, int);
    for i: 0..parts.count-1 {
        v, _, _ := string_to_int(parts[i]);
        nums[i] = v;
    }
    result := two_sum(nums, target);
    if result.count == 2 {
        print("%,%", result[0], result[1]);
    }
}
END
        p.test_cases = .[
            Test_Case.{input = "2,7,11,15;9", expected = "0,1"},
            Test_Case.{input = "3,2,4;6",      expected = "1,2"},
            Test_Case.{input = "3,3;6",        expected = "0,1"},
            Test_Case.{input = "1,5,8,3;8",    expected = "1,3"},
            Test_Case.{input = "-3,4,3,90;0",  expected = "0,2"},
        ];
        array_add(*problems, p);
    }

    // ---------------------------------------------------------------- 2
    {
        p: Problem;
        p.id = 2;
        p.title = "整数反转";
        p.difficulty = "Easy";
        p.description = #string END
给你一个 32 位有符号整数 x，返回将 x 中的数字部分反转后的结果。

如果反转后整数超过 32 位有符号整数的范围 [-2^31, 2^31 - 1]，就返回 0。

假设环境不允许存储 64 位整数（有符号或无符号）。
END
        p.examples = .[
            Example.{input = "x = 123",  output = "321",  explanation = ""},
            Example.{input = "x = -123", output = "-321", explanation = ""},
            Example.{input = "x = 120",  output = "21",   explanation = ""},
        ];
        p.constraints = .[
            "-2^31 <= x <= 2^31 - 1",
        ];
        p.starter_code = #string END
// 整数反转：反转 32 位有符号整数的数字部分，溢出返回 0。
reverse :: (x: int) -> int {
    // TODO: 实现算法
    return 0;
}
END
        p.driver = #string END
main :: () {
    args := get_command_line_arguments();
    x, _, _ := string_to_int(args[1]);
    print("%", reverse(x));
}
END
        p.test_cases = .[
            Test_Case.{input = "123",         expected = "321"},
            Test_Case.{input = "-123",        expected = "-321"},
            Test_Case.{input = "120",         expected = "21"},
            Test_Case.{input = "1534236469",  expected = "0"},
            Test_Case.{input = "-2147483648", expected = "0"},
        ];
        array_add(*problems, p);
    }

    // ---------------------------------------------------------------- 3
    {
        p: Problem;
        p.id = 3;
        p.title = "回文数";
        p.difficulty = "Easy";
        p.description = #string END
给你一个整数 x，如果 x 是一个回文整数，返回 true；否则，返回 false。

回文数是指正序（从左向右）和倒序（从右向左）读都是一样的整数。例如 121 是回文，而 123 不是。

提示：负数不是回文数。
END
        p.examples = .[
            Example.{input = "x = 121",  output = "true",  explanation = "从左向右读为 121，从右向左读也为 121。"},
            Example.{input = "x = -121", output = "false", explanation = "从左向右读为 -121，从右向左读为 121-，因此不是回文数。"},
            Example.{input = "x = 10",   output = "false", explanation = "从右向左读为 01，因此不是回文数。"},
        ];
        p.constraints = .[
            "-2^31 <= x <= 2^31 - 1",
        ];
        p.starter_code = #string END
// 回文数：判断整数是否为回文（负数不是回文）。
is_palindrome :: (x: int) -> bool {
    // TODO: 实现算法
    return false;
}
END
        p.driver = #string END
main :: () {
    args := get_command_line_arguments();
    x, _, _ := string_to_int(args[1]);
    if is_palindrome(x) { print("true"); } else { print("false"); }
}
END
        p.test_cases = .[
            Test_Case.{input = "121",  expected = "true"},
            Test_Case.{input = "-121", expected = "false"},
            Test_Case.{input = "10",   expected = "false"},
            Test_Case.{input = "1221", expected = "true"},
            Test_Case.{input = "0",    expected = "true"},
        ];
        array_add(*problems, p);
    }

    // ---------------------------------------------------------------- 4
    {
        p: Problem;
        p.id = 4;
        p.title = "有效的括号";
        p.difficulty = "Easy";
        p.description = #string END
给定一个只包括 '('，')'，'{'，'}'，'['，']' 的字符串 s，判断字符串是否有效。

有效字符串需满足：
1. 左括号必须用相同类型的右括号闭合。
2. 左括号必须以正确的顺序闭合。
3. 每个右括号都有一个对应的相同类型的左括号。
END
        p.examples = .[
            Example.{input = "s = \"()\"",     output = "true",  explanation = ""},
            Example.{input = "s = \"()[]{}\"", output = "true",  explanation = ""},
            Example.{input = "s = \"(]\"",     output = "false", explanation = ""},
            Example.{input = "s = \"([)]\"",   output = "false", explanation = ""},
        ];
        p.constraints = .[
            "1 <= s.length <= 10^4",
            "s 仅由括号 '()[]{}' 组成",
        ];
        p.starter_code = #string END
// 有效的括号：判断只含 ()[]{} 的字符串是否有效。
is_valid :: (s: string) -> bool {
    // TODO: 实现算法
    return false;
}
END
        p.driver = #string END
main :: () {
    args := get_command_line_arguments();
    if is_valid(args[1]) { print("true"); } else { print("false"); }
}
END
        p.test_cases = .[
            Test_Case.{input = "()",     expected = "true"},
            Test_Case.{input = "()[]{}", expected = "true"},
            Test_Case.{input = "(]",     expected = "false"},
            Test_Case.{input = "([)]",   expected = "false"},
            Test_Case.{input = "{[]}",   expected = "true"},
        ];
        array_add(*problems, p);
    }
}

find_problem :: (id: s32) -> *Problem {
    for * problems {
        if it.id == id return it;
    }
    return null;
}
