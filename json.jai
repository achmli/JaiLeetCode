// ============================================================================
// 极简 JSON 解析 / 转义工具
// 供 LeetCode 服务器使用：解析前端提交的 JSON 请求，转义字符串以构造响应。
// 仅支持本服务器需要的子集：object / array / string / number / bool / null。
// ============================================================================

Json_Type :: enum u8 {
    NULL;
    BOOL;
    NUMBER;
    STRING;
    ARRAY;
    OBJECT;
}

Json :: struct {
    type: Json_Type;
    bool_val: bool;
    number_val: float64;
    string_val: string;
    elements: [..] Json;   // ARRAY: 元素列表；OBJECT: 值列表（与 keys 一一对应）
    keys: [..] string;     // OBJECT: 键列表
}

Json_Parser :: struct {
    s: string;
    pos: s64;
}

json_parse :: (input: string) -> *Json, bool {
    p: Json_Parser;
    p.s = input;
    p.pos = 0;
    // 跳过可选的 UTF-8 BOM。
    if (p.s.count >= 3) && (p.s[0] == 0xEF) && (p.s[1] == 0xBB) && (p.s[2] == 0xBF) {
        p.pos = 3;
    }
    skip_ws(*p);
    node := parse_value(*p);
    if !node return null, false;
    return node, true;
}

skip_ws :: (p: *Json_Parser) {
    while p.pos < p.s.count {
        c := p.s[p.pos];
        if (c == #char " ") || (c == #char "\t") || (c == #char "\n") || (c == #char "\r") {
            p.pos += 1;
        } else {
            break;
        }
    }
}

parse_value :: (p: *Json_Parser) -> *Json {
    if p.pos >= p.s.count return null;
    c := p.s[p.pos];
    if c == #char "{" return parse_object(p);
    if c == #char "[" return parse_array(p);
    if c == #char "\"" {
        s, ok := parse_string(p);
        if !ok return null;
        j := New(Json);
        j.type = .STRING;
        j.string_val = s;
        return j;
    }
    if (c == #char "t") || (c == #char "f") return parse_bool(p);
    if c == #char "n" return parse_null(p);
    return parse_number(p);
}

parse_object :: (p: *Json_Parser) -> *Json {
    j := New(Json);
    j.type = .OBJECT;
    p.pos += 1;   // 跳过 {
    skip_ws(p);
    if (p.pos < p.s.count) && (p.s[p.pos] == #char "}") {
        p.pos += 1;
        return j;
    }
    while true {
        skip_ws(p);
        key, ok := parse_string(p);
        if !ok return null;
        skip_ws(p);
        if (p.pos >= p.s.count) || (p.s[p.pos] != #char ":") return null;
        p.pos += 1;
        skip_ws(p);
        val := parse_value(p);
        if !val return null;
        array_add(*j.keys, key);
        array_add(*j.elements, val.*);
        skip_ws(p);
        if (p.pos < p.s.count) && (p.s[p.pos] == #char ",") {
            p.pos += 1;
            continue;
        }
        if (p.pos < p.s.count) && (p.s[p.pos] == #char "}") {
            p.pos += 1;
            return j;
        }
        return null;
    }
    return null;
}

parse_array :: (p: *Json_Parser) -> *Json {
    j := New(Json);
    j.type = .ARRAY;
    p.pos += 1;   // 跳过 [
    skip_ws(p);
    if (p.pos < p.s.count) && (p.s[p.pos] == #char "]") {
        p.pos += 1;
        return j;
    }
    while true {
        skip_ws(p);
        val := parse_value(p);
        if !val return null;
        array_add(*j.elements, val.*);
        skip_ws(p);
        if (p.pos < p.s.count) && (p.s[p.pos] == #char ",") {
            p.pos += 1;
            continue;
        }
        if (p.pos < p.s.count) && (p.s[p.pos] == #char "]") {
            p.pos += 1;
            return j;
        }
        return null;
    }
    return null;
}

hex_val :: (c: u8) -> s64 {
    if (c >= #char "0") && (c <= #char "9") return cast(s64)(c - #char "0");
    if (c >= #char "a") && (c <= #char "f") return cast(s64)(c - #char "a" + 10);
    if (c >= #char "A") && (c <= #char "F") return cast(s64)(c - #char "A" + 10);
    return 0;
}

parse_string :: (p: *Json_Parser) -> string, bool {
    p.pos += 1;   // 跳过开头的 "
    out: [..] u8;
    while p.pos < p.s.count {
        c := p.s[p.pos];
        if c == #char "\"" {
            p.pos += 1;
            return to_string(out.data, out.count), true;
        }
        if c == #char "\\" {
            p.pos += 1;
            if p.pos >= p.s.count return "", false;
            e := p.s[p.pos];
            p.pos += 1;
            if e == #char "n" { array_add(*out, cast(u8) #char "\n"); continue; }
            if e == #char "t" { array_add(*out, cast(u8) #char "\t"); continue; }
            if e == #char "r" { array_add(*out, cast(u8) #char "\r"); continue; }
            if e == #char "\"" { array_add(*out, cast(u8) #char "\""); continue; }
            if e == #char "\\" { array_add(*out, cast(u8) #char "\\"); continue; }
            if e == #char "/" { array_add(*out, cast(u8) #char "/"); continue; }
            if e == #char "u" {
                // 解码 \uXXXX 为 UTF-8（BMP 范围）。
                if p.pos + 4 <= p.s.count {
                    code := (hex_val(p.s[p.pos]) << 12) | (hex_val(p.s[p.pos + 1]) << 8)
                          | (hex_val(p.s[p.pos + 2]) << 4) |  hex_val(p.s[p.pos + 3]);
                    p.pos += 4;
                    if code < 0x80 {
                        array_add(*out, cast(u8) code);
                    } else if code < 0x800 {
                        array_add(*out, cast(u8)(0xC0 | (code >> 6)));
                        array_add(*out, cast(u8)(0x80 | (code & 0x3F)));
                    } else {
                        array_add(*out, cast(u8)(0xE0 | (code >> 12)));
                        array_add(*out, cast(u8)(0x80 | ((code >> 6) & 0x3F)));
                        array_add(*out, cast(u8)(0x80 | (code & 0x3F)));
                    }
                }
                continue;
            }
            continue;
        }
        array_add(*out, c);
        p.pos += 1;
    }
    return "", false;
}

parse_bool :: (p: *Json_Parser) -> *Json {
    j := New(Json);
    j.type = .BOOL;
    if p.s[p.pos] == #char "t" {
        if p.pos + 4 <= p.s.count {
            j.bool_val = true;
            p.pos += 4;
            return j;
        }
    } else {
        if p.pos + 5 <= p.s.count {
            j.bool_val = false;
            p.pos += 5;
            return j;
        }
    }
    return null;
}

parse_null :: (p: *Json_Parser) -> *Json {
    if p.pos + 4 <= p.s.count {
        j := New(Json);
        j.type = .NULL;
        p.pos += 4;
        return j;
    }
    return null;
}

parse_number :: (p: *Json_Parser) -> *Json {
    start := p.pos;
    while p.pos < p.s.count {
        c := p.s[p.pos];
        if ((c >= #char "0") && (c <= #char "9")) || (c == #char "-") || (c == #char "+") || (c == #char ".") || (c == #char "e") || (c == #char "E") {
            p.pos += 1;
        } else {
            break;
        }
    }
    if p.pos == start return null;
    num_str := slice(p.s, start, p.pos - start);
    val, ok, _ := string_to_float64(num_str);
    if !ok return null;
    j := New(Json);
    j.type = .NUMBER;
    j.number_val = val;
    return j;
}

// 从对象中按键查找值（返回指针，找不到返回 null）。
json_find :: (obj: *Json, key: string) -> *Json {
    if !obj return null;
    if obj.type != .OBJECT return null;
    for * obj.elements {
        if obj.keys[it_index] == key return it;
    }
    return null;
}

// 转义一个字符串用于嵌入 JSON（不含外层引号）。
json_escape :: (s: string) -> string {
    builder: String_Builder;
    for i: 0..s.count-1 {
        c := s[i];
        if c == #char "\"" { append(*builder, "\\\""); }
        else if c == #char "\\" { append(*builder, "\\\\"); }
        else if c == #char "\n" { append(*builder, "\\n"); }
        else if c == #char "\r" { append(*builder, "\\r"); }
        else if c == #char "\t" { append(*builder, "\\t"); }
        else if c < 32 { append(*builder, #char " "); }
        else { append(*builder, c); }
    }
    return builder_to_string(*builder);
}
