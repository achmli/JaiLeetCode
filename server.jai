// ============================================================================
// Jai 版 LeetCode —— 本地运行的单机服务器
//
// 职责：
//   1. 作为 HTTP 服务器，向浏览器提供网页与 JSON API（模仿 LeetCode）。
//   2. 作为判题机（judge）：把用户提交的 Jai 代码编译并运行，与测试用例比对。
//
// 解法接口：每道题用户实现一个【带类型签名】的函数（如 two_sum、reverse）。
// 判题流程：写 tmp/solution.jai -> jai.exe 编译 -> 逐测试用例运行 solution.exe。
// 反序列化/序列化由各题在 problems.jai 中的 driver 自动完成。
//
// 可扩展点（接口）：
//   - 题库：problems/ 目录下的题目文件（每道题一个 .txt，启动时自动加载）。
//   - API：/api/problems、/api/problem?id=N、/api/judge（JSON）。
//   - 编译器路径：下方 JAI_COMPILER_PATH 常量。
// ============================================================================

#import "Basic";
#import "String";
#import "System";
File    :: #import "File";

Socket  :: #import "Socket";
Process :: #import "Process";

#load "json.jai";
#load "problems.jai";

HTTP_PORT         :: 8080;
JAI_COMPILER_PATH :: "C:/jai/bin/jai.exe";
TMP_DIR           :: "tmp";
MAX_REQUEST_BYTES :: (4 * 1024 * 1024);

Sock :: Socket.Socket;

// 每题是否已通过（内存态，重启后清空）。
solved_status: [..] bool;

// 判题机的 harness 头：提供用户函数可能用到的导入。
// 生成的完整程序 = HARNESS_HEAD + 用户代码 + 该题的 driver（见 problems.jai）。
HARNESS_HEAD :: #string END
#import "Basic";
#import "String";

// ================= 用户解法 =================
END

// ============================================================================
// 字符串 / HTTP 小工具
// ============================================================================

index_of_substring :: (haystack: string, needle: string) -> s64 {
    if needle.count == 0 return 0;
    if needle.count > haystack.count return -1;
    for i: 0..haystack.count - needle.count {
        match := true;
        for j: 0..needle.count-1 {
            if haystack[i + j] != needle[j] {
                match = false;
                break;
            }
        }
        if match return i;
    }
    return -1;
}

parse_content_length :: (s: string) -> s64 {
    idx := index_of_substring(s, "Content-Length:");
    if idx < 0 { idx = index_of_substring(s, "content-length:"); }
    if idx < 0 return 0;
    pos := idx + 15;   // "Content-Length:" 的长度
    while (pos < s.count) && ((s[pos] == #char " ") || (s[pos] == #char "\t")) { pos += 1; }
    start := pos;
    while (pos < s.count) && (s[pos] >= #char "0") && (s[pos] <= #char "9") { pos += 1; }
    num_str := slice(s, start, pos - start);
    val, ok, _ := string_to_int(num_str);
    if !ok return 0;
    return val;
}

parse_query_int :: (query: string, key: string) -> s32 {
    prefix := tprint("%=", key);
    idx := index_of_substring(query, prefix);
    if idx < 0 return -1;
    val_str := slice(query, idx + prefix.count, query.count - idx - prefix.count);
    amp := index_of_substring(val_str, "&");
    if amp >= 0 { val_str = slice(val_str, 0, amp); }
    val, ok, _ := string_to_int(val_str);
    if !ok return -1;
    return cast(s32) val;
}

content_type_for :: (path: string) -> string {
    if ends_with(path, ".html") return "text/html; charset=utf-8";
    if ends_with(path, ".css")  return "text/css; charset=utf-8";
    if ends_with(path, ".js")   return "application/javascript; charset=utf-8";
    if ends_with(path, ".svg")  return "image/svg+xml";
    if ends_with(path, ".png")  return "image/png";
    if ends_with(path, ".ico")  return "image/x-icon";
    return "application/octet-stream";
}

send_response :: (sock: Sock, status: string, content_type: string, body: string) {
    header := tprint("HTTP/1.1 %\r\nContent-Type: %\r\nContent-Length: %\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\n\r\n",
                     status, content_type, body.count);
    Socket.send(sock, header.data, cast(s32) header.count, 0);
    if body.count {
        Socket.send(sock, body.data, cast(s32) body.count, 0);
    }
}

// ============================================================================
// 请求读取
// ============================================================================

HTTP_Request :: struct {
    method: string;
    path: string;
    query: string;
    body: string;
}

read_request :: (sock: Sock) -> HTTP_Request, bool {
    buf: [..] u8;
    sent_continue := false;
    while true {
        chunk: [8192] u8;
        n := Socket.recv(sock, chunk.data, cast(s32) chunk.count, 0);
        if n <= 0 break;
        for i: 0..n-1 { array_add(*buf, chunk[i]); }
        if buf.count > MAX_REQUEST_BYTES break;
        s := to_string(buf.data, buf.count);
        he := index_of_substring(s, "\r\n\r\n");
        if he >= 0 {
            cl := parse_content_length(s);
            if buf.count >= he + 4 + cl break;

            // 头已读完但 body 未到：如果客户端期望 100-continue，先应答之。
            if !sent_continue {
                if (index_of_substring(s, "Expect: 100-continue") >= 0) ||
                   (index_of_substring(s, "expect: 100-continue") >= 0) {
                    cont := "HTTP/1.1 100 Continue\r\n\r\n";
                    Socket.send(sock, cont.data, cast(s32) cont.count, 0);
                    sent_continue = true;
                }
            }
        }
    }
    if buf.count == 0 return .{}, false;

    s := to_string(buf.data, buf.count);
    req: HTTP_Request;

    line_end := index_of_substring(s, "\r\n");
    first_line := s;
    if line_end >= 0 { first_line = slice(s, 0, line_end); }
    parts := split(first_line, " ");
    if parts.count < 2 return .{}, false;

    req.method = parts[0];
    target := parts[1];
    q_idx := index_of_substring(target, "?");
    if q_idx >= 0 {
        req.path  = slice(target, 0, q_idx);
        req.query = slice(target, q_idx + 1, target.count - q_idx - 1);
    } else {
        req.path  = target;
        req.query = "";
    }

    he := index_of_substring(s, "\r\n\r\n");
    if he >= 0 {
        cl := parse_content_length(s);
        req.body = slice(s, he + 4, cl);
    } else {
        req.body = "";
    }
    return req, true;
}

// ============================================================================
// 静态文件与 API
// ============================================================================

serve_static :: (sock: Sock, url_path: string) {
    if index_of_substring(url_path, "..") >= 0 {
        send_response(sock, "403 Forbidden", "text/plain; charset=utf-8", "Forbidden");
        return;
    }
    rel := url_path;
    if rel == "/" { rel = "/index.html"; }
    file_path := tprint("web%", rel);
    content, ok := File.read_entire_file(file_path, log_errors=false);
    if !ok {
        send_response(sock, "404 Not Found", "text/plain; charset=utf-8", "Not Found");
        return;
    }
    send_response(sock, "200 OK", content_type_for(rel), content);
}

api_problems :: (sock: Sock) {
    builder: String_Builder;
    append(*builder, "{\"problems\":[");
    for * problems {
        if it_index > 0 { append(*builder, ","); }
        append(*builder, "{");
        print_to_builder(*builder, "\"id\":%,", it.id);
        print_to_builder(*builder, "\"title\":\"%\",", json_escape(it.title));
        print_to_builder(*builder, "\"difficulty\":\"%\",", json_escape(it.difficulty));
        print_to_builder(*builder, "\"solved\":%", solved_status[it.id]);
        append(*builder, "}");
    }
    append(*builder, "]}");
    send_response(sock, "200 OK", "application/json; charset=utf-8", builder_to_string(*builder));
}

api_problem_detail :: (sock: Sock, id: s32) {
    p := find_problem(id);
    if !p {
        send_response(sock, "404 Not Found", "application/json; charset=utf-8", "{\"error\":\"not found\"}");
        return;
    }
    builder: String_Builder;
    append(*builder, "{");
    print_to_builder(*builder, "\"id\":%,", p.id);
    print_to_builder(*builder, "\"title\":\"%\",", json_escape(p.title));
    print_to_builder(*builder, "\"difficulty\":\"%\",", json_escape(p.difficulty));
    print_to_builder(*builder, "\"description\":\"%\",", json_escape(p.description));
    append(*builder, "\"examples\":[");
    for * p.examples {
        if it_index > 0 { append(*builder, ","); }
        print_to_builder(*builder, "{\"input\":\"%\",\"output\":\"%\",\"explanation\":\"%\"}",
                         json_escape(it.input), json_escape(it.output), json_escape(it.explanation));
    }
    append(*builder, "],");
    append(*builder, "\"constraints\":[");
    for * p.constraints {
        if it_index > 0 { append(*builder, ","); }
        print_to_builder(*builder, "\"%\"", json_escape(it.*));
    }
    append(*builder, "],");
    print_to_builder(*builder, "\"starter_code\":\"%\"", json_escape(p.starter_code));
    append(*builder, "}");
    send_response(sock, "200 OK", "application/json; charset=utf-8", builder_to_string(*builder));
}

// ============================================================================
// 判题机
// ============================================================================

judge :: (problem_id: s32, code: string) -> string {
    p := find_problem(problem_id);
    if !p {
        return "{\"status\":\"error\",\"error\":\"problem not found\"}";
    }

    File.make_directory_if_it_does_not_exist(TMP_DIR);

    solution := tprint("%\n\n%\n\n%", HARNESS_HEAD, code, p.driver);
    solution_path := tprint("%/solution.jai", TMP_DIR);
    File.write_entire_file(solution_path, solution);

    // 1) 编译
    process_result, _, compile_err, compile_timeout := Process.run_command(
        JAI_COMPILER_PATH, solution_path,
        capture_and_return_output = true, timeout_ms = 30000);

    if compile_timeout || (process_result.type != .EXITED) || (process_result.exit_code != 0) {
        builder: String_Builder;
        append(*builder, "{\"status\":\"compile_error\",\"error\":\"");
        append(*builder, json_escape(compile_err));
        append(*builder, "\"}");
        return builder_to_string(*builder);
    }

    // 2) 逐测试用例运行
    exe_path := tprint("%/solution.exe", TMP_DIR);
    builder: String_Builder;
    append(*builder, "{\"status\":\"done\",\"results\":[");
    all_pass := true;
    for * p.test_cases {
        if it_index > 0 { append(*builder, ","); }

        run_result, stdout, _, _ := Process.run_command(
            exe_path, it.input,
            capture_and_return_output = true, timeout_ms = 5000);

        actual := trim(stdout);
        pass := (run_result.type == .EXITED) && (actual == it.expected);
        if !pass { all_pass = false; }

        print_to_builder(*builder, "{\"input\":\"%\",\"expected\":\"%\",\"actual\":\"%\",\"pass\":%}",
                         json_escape(it.input), json_escape(it.expected), json_escape(actual), pass);
    }
    append(*builder, "],");
    print_to_builder(*builder, "\"all_pass\":%}", all_pass);

    if all_pass {
        solved_status[problem_id] = true;
    }
    return builder_to_string(*builder);
}

api_judge :: (sock: Sock, body: string) {
    root, ok := json_parse(body);
    if !ok {
        send_response(sock, "400 Bad Request", "application/json; charset=utf-8", "{\"error\":\"invalid json\"}");
        return;
    }
    pid_node  := json_find(root, "problem_id");
    code_node := json_find(root, "code");
    if !pid_node || !code_node {
        send_response(sock, "400 Bad Request", "application/json; charset=utf-8", "{\"error\":\"missing fields\"}");
        return;
    }
    pid := cast(s32) pid_node.number_val;
    code := code_node.string_val;
    result := judge(pid, code);
    send_response(sock, "200 OK", "application/json; charset=utf-8", result);
}

// ============================================================================
// 路由与主循环
// ============================================================================

handle_client :: (sock: Sock) {
    req, ok := read_request(sock);
    if !ok return;

    if req.method == "GET" {
        if req.path == "/api/problems" {
            api_problems(sock);
            return;
        }
        if req.path == "/api/problem" {
            id := parse_query_int(req.query, "id");
            api_problem_detail(sock, id);
            return;
        }
        serve_static(sock, req.path);
        return;
    }

    if (req.method == "POST") && (req.path == "/api/judge") {
        api_judge(sock, req.body);
        return;
    }

    send_response(sock, "404 Not Found", "text/plain; charset=utf-8", "Not Found");
}

main :: () {
    // 以可执行文件所在目录为工作目录（web/、tmp/ 相对此目录）。
    exe_dir := path_strip_filename(get_path_of_running_executable());
    set_working_directory(exe_dir);

    init_problems();
    max_id: s32 = 0;
    for problems {
        if it.id > max_id max_id = it.id;
    }
    // solved_status 按题目 id 下标访问，因此按最大 id 分配容量。
    for 0..max_id { array_add(*solved_status, false); }

    if !Socket.socket_init() {
        print("Failed to initialize sockets.\n");
        return;
    }

    server := Socket.socket(Socket.AF_INET, .STREAM, .TCP);
    if server == Socket.INVALID_SOCKET {
        print("Failed to create socket.\n");
        return;
    }

    reuse: s32 = 1;
    Socket.setsockopt(server, Socket.SOL_SOCKET, Socket.SO_REUSEADDR, cast(*u8) *reuse, size_of(s32));

    if Socket.bind(server, Socket.INADDR_ANY, cast(u16) HTTP_PORT) != 0 {
        print("Failed to bind port %. Is it already in use?\n", HTTP_PORT);
        return;
    }

    Socket.listen(server, 16);
    print("==============================================\n");
    print("  Jai LeetCode  running at  http://localhost:%\n", HTTP_PORT);
    print("  Open the URL in your browser. Ctrl+C to stop.\n");
    print("==============================================\n");

    while true {
        client, _ := Socket.accept(server);
        if client == Socket.INVALID_SOCKET { continue; }
        handle_client(client);
        Socket.close_and_reset(*client);
        reset_temporary_storage();
    }
}
