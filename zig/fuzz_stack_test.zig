//! Fuzz tests for the request, matrix, smoke, lock_wait, path and pattern
//! handling of `zig/stack.zig` and the regex parser of `zig/pyre.zig`.
const std = @import("std");
const testing = std.testing;
const Smith = testing.Smith;
const Value = std.json.Value;
const corpus = @import("fuzz_corpus.zig");
const stack = @import("stack");

const max_input = 1024;
const max_pattern = 256;
/// No directory exists below this path, so `load` and `report` read no files.
const absent_prefix = "/nonexistent-workflow-fuzz/prefix";
const absent_recipe = "workflow-fuzz-absent.eb";

const json_seeds = [_][]const u8{
    corpus.entry(&.{"{\"stack\":{\"prefix\":\"/srv/stack\",\"lock_wait\":600,\"serial\":false,\"entries\":[{\"id\":\"hello\",\"recipe\":\"workflow-hello-1.0.eb\",\"module\":\"workflow-hello/1.0\",\"targets\":[\"x86_64/*\"],\"smoke\":{\"command\":[\"workflow-hello\"],\"expect\":\"hello\"}},{\"id\":\"extra\",\"recipe\":\"workflow-hello-1.1.eb\",\"module\":\"workflow-hello/1.1\",\"needs\":[\"hello\"]}]},\"target\":\"x86_64/generic\",\"source_dir\":\"/srv/sources\"}"}),
    corpus.entry(&.{"[{\"name\":\"demo\",\"versions\":[\"1.0\",\"1.1\",2],\"toolchain\":\"foss-2026.1\",\"targets\":[\"x86_64/*\"],\"needs\":[\"{name}-base\"],\"smoke\":{\"command\":[\"{name}\",\"--version\"],\"expect_regex\":\"{version}.*\"},\"variants\":{\"cpu\":{},\"gpu\":{\"versionsuffix\":\"-cuda\",\"eb_options\":[\"--{variant}\"]}}}]"}),
    corpus.entry(&.{"{\"p\":\"a\\udcffb\\udcc0\",\"m\":\"\\ue000ff\",\"e\":\"\\ud83d\\ude00\",\"c\":\"\\u007f\\n\\t\\\"\\\\\",\"n\":[1,-2.5,1e309,null,true]}"}),
    corpus.entry(&.{"{\"command\":[\"workflow-hello\",\"--version\"],\"expect_regex\":\"(?i)^hello\\\\s+\\\\d+\"}"}),
    corpus.entry(&.{"[-1, 0, 15.9, -1.2, 9223372036854775807, -9223372036854775809, 1e309, \" 30 \", true, null]"}),
    corpus.entry(&.{"{\"k\xff\":\"v\xee\x80\x80\"}"}),
    corpus.entry(&.{""}),
};

const matrix_seeds = [_][]const u8{
    corpus.entry(&.{"[{\"name\":\"demo\",\"versions\":[\"1.0\",\"1.1\",2],\"toolchain\":\"foss-2026.1\",\"targets\":[\"x86_64/*\"],\"needs\":[\"{name}-base\"],\"smoke\":{\"command\":[\"{name}\",\"--version\"],\"expect_regex\":\"{version}.*\"},\"variants\":{\"cpu\":{},\"gpu\":{\"versionsuffix\":\"-cuda\",\"eb_options\":[\"--{variant}\"]}}}]"}),
    corpus.entry(&.{"[{\"name\":\"demo\",\"versions\":[\"1.0\"],\"toolchain\":\"SYSTEM\"}]"}),
    corpus.entry(&.{"[{\"name\":\"x\",\"versions\":[\"{version}{suffix}\"],\"variants\":{\"a\":null,\"b\":{\"versionsuffix\":\"-b\"}}}]"}),
    corpus.entry(&.{""}),
};

const smoke_seeds = [_][]const u8{
    corpus.entry(&.{"{\"command\":[\"workflow-hello\",\"--version\"],\"expect_regex\":\"(?i)^hello\\\\s+\\\\d+\"}"}),
    corpus.entry(&.{"{\"command\":[\"workflow-hello\"],\"expect\":\"hello\"}"}),
    corpus.entry(&.{"{\"command\":[\"x\"],\"expect_regex\":\"*\"}"}),
    corpus.entry(&.{"false"}),
    corpus.entry(&.{""}),
};

const lock_seeds = [_][]const u8{
    corpus.entry(&.{"[-1, 0, 15.9, -1.2, 9223372036854775807, -9223372036854775809, 1e309, \" 30 \", true, null]"}),
    corpus.entry(&.{"100000000000000000000e-20"}),
    corpus.entry(&.{"-9223372036854775808"}),
    corpus.entry(&.{""}),
};

const text_seeds = [_][]const u8{
    corpus.entry(&.{"workflow-hello-1.0"}),
    corpus.entry(&.{"x86_64/amd/zen2"}),
    corpus.entry(&.{"it's \"x\"\\\t\n\x7f\xff\xc0\x80\xee\x80\x80ff\xf0\x9f\x98\x80\x00"}),
    corpus.entry(&.{""}),
};

const path_seeds = [_][]const u8{
    corpus.entry(&.{"//srv//stack/./a/../b/workflow-hello-1.0.eb"}),
    corpus.entry(&.{"~/stack/prefix"}),
    corpus.entry(&.{"../../a/./b/"}),
    corpus.entry(&.{"it's \"x\"\\\t\n\x7f\xff\xc0\x80\xee\x80\x80ff\xf0\x9f\x98\x80\x00"}),
    corpus.entry(&.{""}),
};

const glob_seeds = [_][]const u8{
    corpus.entry(&.{ "x86_64/[a-z]*/zen?", "x86_64/amd/zen2" }),
    corpus.entry(&.{ "[!a-c]x", "dx" }),
    corpus.entry(&.{ "*a*[", "ba[" }),
    corpus.entry(&.{ "[]]x", "]x" }),
    corpus.entry(&.{ "[a-", "a" }),
    corpus.entry(&.{ "*\xff?", "a\xff\xc3\xa9" }),
    corpus.entry(&.{""}),
};

const regex_seeds = [_][]const u8{
    corpus.entry(&.{"(?P<name>hello)(?=\\s)(?<=o)[a-z]{1,3}+?"}),
    corpus.entry(&.{"(?P<name"}),
    corpus.entry(&.{"\\1(?i)[\\w-]"}),
    corpus.entry(&.{"(a)(?(1)b|c){2,}"}),
    corpus.entry(&.{"\\N{LATIN SMALL LETTER A}\\x41\\u0041"}),
    corpus.entry(&.{"it's \"x\"\\\t\n\x7f\xff\xc0\x80\xee\x80\x80ff\xf0\x9f\x98\x80\x00"}),
    corpus.entry(&.{""}),
};

const graph_seeds = [_][]const u8{
    corpus.entry(&.{"\x04\x00\x00\x00\x00\x01\x00\x00\x00\x02\x01\x00\x00\x03\x02\x01\x00"}),
    corpus.entry(&.{"\x03\x00\x01\x00\x00\x01\x02\x00\x00\x02\x00\x00\x00"}),
    corpus.entry(&.{""}),
};

fn input(smith: *Smith, buf: []u8) []const u8 {
    const n = smith.slice(buf);
    return buf[0..n];
}

/// Decodes a request the way `stack load` does.
fn decode(a: std.mem.Allocator, text: []const u8) !?Value {
    const marked = try stack.markSurrogates(a, text);
    var v = std.json.parseFromSliceLeaky(Value, a, marked, .{ .parse_numbers = false }) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        else => return null,
    };
    try stack.unmarkValue(a, &v);
    return v;
}

fn encode(a: std.mem.Allocator, v: Value) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    try stack.pyJson(a, &out, v);
    return out.items;
}

fn expectAscii(text: []const u8) !void {
    for (text) |b| try testing.expect(b >= 0x20 and b < 0x7f);
}

/// A refusal must be `error.Stack` and must leave a message.
fn refused(c: *stack.Ctx, err: anyerror) !void {
    if (err != error.Stack) return err;
    try testing.expect(c.err.len > 0);
    c.err = "";
}

fn fuzzJson(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);

    const v = (try decode(a, raw)) orelse return;
    const once = try encode(a, v);
    try expectAscii(once);
    const back = (try decode(a, once)) orelse return error.TestUnexpectedResult;
    try testing.expectEqualStrings(once, try encode(a, back));
}

test "fuzz request decoding and the sorted JSON dump" {
    try testing.fuzz({}, fuzzJson, .{ .corpus = &json_seeds });
}

fn fuzzText(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);

    var quoted: std.ArrayList(u8) = .empty;
    try stack.pyString(a, &quoted, raw);
    try expectAscii(quoted.items);
    try testing.expect(quoted.items.len >= 2 and quoted.items[0] == '"' and quoted.items[quoted.items.len - 1] == '"');
    const back = (try decode(a, quoted.items)) orelse return error.TestUnexpectedResult;
    try testing.expectEqualStrings(raw, back.string);

    const shown = try stack.pyRepr(a, raw);
    try testing.expect(shown.len >= 2);
    try testing.expect(shown[0] == '\'' or shown[0] == '"');
    try testing.expectEqual(shown[0], shown[shown.len - 1]);
    try testing.expect(std.unicode.utf8ValidateSlice(shown));
    try testing.expect(std.mem.indexOfAny(u8, shown, "\n\r\t") == null);

    if (stack.validId(raw)) {
        try testing.expect(raw.len > 0 and std.ascii.isAlphanumeric(raw[0]));
        try testing.expect(std.mem.indexOfScalar(u8, raw, '/') == null);
    }

    const half = raw[0 .. raw.len / 2];
    try testing.expect(!stack.lessPy({}, raw, raw));
    try testing.expect(!(stack.lessPy({}, raw, half) and stack.lessPy({}, half, raw)));
    try testing.expect(!stack.lessPath({}, raw, raw));
    try testing.expect(!(stack.lessPath({}, raw, half) and stack.lessPath({}, half, raw)));
    _ = try stack.unmarkBytes(a, raw);
}

test "fuzz pyString, pyRepr, validId and the Python string order" {
    try testing.fuzz({}, fuzzText, .{ .corpus = &text_seeds });
}

fn fuzzPath(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    try env.put("HOME", "/home/workflow");
    var c: stack.Ctx = .{ .a = a, .io = testing.io, .env = &env };
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);

    const p = try stack.posix(a, raw);
    try testing.expect(p.len > 0);
    try testing.expectEqualStrings(p, try stack.posix(a, p));

    const n = try stack.normPath(a, raw);
    try testing.expect(n.len > 0);
    try testing.expectEqualStrings(n, try stack.normPath(a, n));
    if (std.fs.path.isAbsolute(n)) {
        var it = std.mem.splitScalar(u8, n, '/');
        while (it.next()) |part| try testing.expect(!std.mem.eql(u8, part, ".."));
    }

    const split = stack.splitPath(raw);
    try testing.expect(std.mem.endsWith(u8, raw, split.name));
    try testing.expect(std.mem.indexOfScalar(u8, split.name, '/') == null);
    const joined = try stack.pyJoin(a, split.dir, split.name);
    try testing.expect(std.mem.endsWith(u8, joined, split.name));

    const suffix = stack.robotSuffix(raw);
    if (suffix.len > 0) try testing.expect(suffix[0] == '.' and suffix.len > 1);
    try testing.expect(stack.inside(n, n));

    if (!namesHostAccount(p)) {
        if (stack.expandUser(&c, raw)) |home| {
            try testing.expect(std.mem.indexOfScalar(u8, home, 0) == null);
        } else |err| try refused(&c, err);
    }
}

/// True when the normalized `path` starts with `~name`.
/// That form reads the host account database, so the fuzz input skips it.
fn namesHostAccount(path: []const u8) bool {
    if (path.len < 2 or path[0] != '~') return false;
    const slash = std.mem.indexOfScalar(u8, path, '/') orelse path.len;
    return slash > 1;
}

test "fuzz posix, normPath, splitPath, robotSuffix and expandUser" {
    try testing.fuzz({}, fuzzPath, .{ .corpus = &path_seeds });
}

fn fuzzGlob(_: void, smith: *Smith) anyerror!void {
    var pattern_buf: [max_pattern]u8 = undefined;
    var text_buf: [max_pattern]u8 = undefined;
    const pattern = input(smith, &pattern_buf);
    const text = input(smith, &text_buf);

    const hit = stack.fnmatch(pattern, text);
    try testing.expectEqual(hit, stack.fnmatch(pattern, text));
    try testing.expect(stack.fnmatch("*", text));
    if (std.mem.indexOfAny(u8, text, "*?[") == null) try testing.expect(stack.fnmatch(text, text));
}

test "fuzz fnmatch on a pattern and a target" {
    try testing.fuzz({}, fuzzGlob, .{ .corpus = &glob_seeds });
}

fn fuzzRegex(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var buf: [max_pattern]u8 = undefined;
    const raw = input(smith, &buf);

    const first = try stack.pyre.problem(a, raw);
    const again = try stack.pyre.problem(a, raw);
    if (first) |problem| {
        try testing.expect(problem.len > 0);
        try testing.expectEqualStrings(problem, again orelse return error.TestUnexpectedResult);
    } else try testing.expect(again == null);
}

test "fuzz the Python regex parser of pyre" {
    try testing.fuzz({}, fuzzRegex, .{ .corpus = &regex_seeds });
}

fn fuzzMatrix(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: stack.Ctx = .{ .a = a, .io = testing.io, .env = &env };
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);

    const v = (try decode(a, raw)) orelse return;
    const entries = stack.expandMatrix(&c, v) catch |err| return refused(&c, err);
    for (entries) |entry| {
        try testing.expect(stack.objGet(entry, "id").? == .string);
        try testing.expect(stack.objGet(entry, "recipe").? == .string);
        try testing.expect(stack.objGet(entry, "module").? == .string);
        try expectAscii(try encode(a, entry));
    }
}

test "fuzz expandMatrix" {
    try testing.fuzz({}, fuzzMatrix, .{ .corpus = &matrix_seeds });
}

fn fuzzSmoke(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: stack.Ctx = .{ .a = a, .io = testing.io, .env = &env };
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);

    const v = (try decode(a, raw)) orelse return;
    const smoke = (stack.checkSmoke(&c, v, "entry fuzz") catch |err| return refused(&c, err)) orelse return;
    try testing.expect(smoke.command.len > 0);
    try testing.expect((smoke.expect == null) != (smoke.expect_regex == null));
}

test "fuzz checkSmoke" {
    try testing.fuzz({}, fuzzSmoke, .{ .corpus = &smoke_seeds });
}

fn lockAny(c: *stack.Ctx, v: Value) !void {
    _ = stack.lockWait(c, v) catch |err| return refused(c, err);
}

fn fuzzLockWait(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: stack.Ctx = .{ .a = a, .io = testing.io, .env = &env };
    var buf: [max_pattern]u8 = undefined;
    const raw = input(smith, &buf);

    try lockAny(&c, stack.strValue(raw));
    try lockAny(&c, .{ .number_string = raw });
    if (raw.len >= 8) {
        const f: f64 = @bitCast(std.mem.readInt(u64, raw[0..8], .little));
        if (stack.lockWait(&c, .{ .float = f })) |_| {
            try testing.expect(std.math.isFinite(f));
        } else |err| try refused(&c, err);
    }
    const v = (try decode(a, raw)) orelse return;
    if (v == .array) {
        for (v.array.items) |item| try lockAny(&c, item);
    } else try lockAny(&c, v);
}

test "fuzz lockWait" {
    try testing.fuzz({}, fuzzLockWait, .{ .corpus = &lock_seeds });
}

fn expectOrdered(entries: []const stack.Entry) !void {
    for (entries, 0..) |entry, i| {
        for (entry.needs) |need| {
            for (entries[i..]) |later| try testing.expect(!std.mem.eql(u8, later.id, need));
        }
    }
}

const graph_ids = [_][]const u8{ "a", "b", "c", "d", "e", "f" };

fn fuzzOrder(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: stack.Ctx = .{ .a = a, .io = testing.io, .env = &env };
    var buf: [32]u8 = undefined;
    const raw = input(smith, &buf);
    if (raw.len == 0) return;

    const count: usize = 1 + raw[0] % graph_ids.len;
    const entries = try a.alloc(stack.Entry, count);
    for (entries, 0..) |*entry, i| {
        var needs: std.ArrayList([]const u8) = .empty;
        for (0..4) |k| {
            const at = 1 + i * 4 + k;
            if (at >= raw.len) break;
            const pick: usize = raw[at] % (count + 2);
            if (pick < count) try needs.append(a, graph_ids[pick]);
        }
        entry.* = .{ .id = graph_ids[i], .recipe = absent_recipe, .recipe_file = null, .module = "m/1", .robot = &.{}, .robot_files = &.{}, .eb_options = &.{}, .needs = needs.items, .smoke = null, .targets = null, .sources = &.{} };
    }
    const ordered = stack.order(&c, entries) catch |err| return refused(&c, err);
    try testing.expectEqual(count, ordered.len);
    try expectOrdered(ordered);
}

test "fuzz order on a needs graph" {
    try testing.fuzz({}, fuzzOrder, .{ .corpus = &graph_seeds });
}

/// Keeps every path that `load` reads on the absent prefix and the absent recipe.
fn confine(a: std.mem.Allocator, v: Value) !Value {
    var req = stack.newObject();
    for ([_][]const u8{ "target", "workstation", "helper", "procedure", "base_options", "audit_allow_sha256", "tools_yaml_sha256" }) |key| {
        if (stack.objGet(v, key)) |x| try stack.put(a, &req, key, x);
    }
    const given = stack.objGet(v, "stack") orelse return req;
    if (given != .object) {
        try stack.put(a, &req, "stack", given);
        return req;
    }
    var cfg = stack.newObject();
    try stack.put(a, &cfg, "prefix", stack.strValue(absent_prefix));
    for ([_][]const u8{ "eb_options", "lock_wait", "serial" }) |key| {
        if (stack.objGet(given, key)) |x| try stack.put(a, &cfg, key, x);
    }
    if (stack.objGet(given, "entries")) |entries| {
        if (entries == .array) {
            var list = std.json.Array.init(a);
            for (entries.array.items) |item| {
                if (item != .object) {
                    try list.append(item);
                    continue;
                }
                var entry = stack.newObject();
                var it = item.object.iterator();
                while (it.next()) |kv| {
                    const key = kv.key_ptr.*;
                    if (std.mem.eql(u8, key, "robot_paths") or std.mem.eql(u8, key, "sources")) continue;
                    if (std.mem.eql(u8, key, "recipe") and kv.value_ptr.* == .string and kv.value_ptr.string.len > 0) {
                        try stack.put(a, &entry, key, stack.strValue(absent_recipe));
                        continue;
                    }
                    try stack.put(a, &entry, key, kv.value_ptr.*);
                }
                try list.append(entry);
            }
            try stack.put(a, &cfg, "entries", .{ .array = list });
        } else try stack.put(a, &cfg, "entries", entries);
    }
    try stack.put(a, &req, "stack", cfg);
    return req;
}

fn fuzzLoad(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: stack.Ctx = .{ .a = a, .io = testing.io, .env = &env };
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);

    const v = (try decode(a, raw)) orelse return;
    const req = try confine(a, v);
    const st = stack.load(&c, req) catch |err| return refused(&c, err);
    try testing.expect(st.lock_wait >= -1);
    try expectOrdered(st.entries);
    for (st.entries) |entry| {
        try testing.expect(stack.validId(entry.id));
        try testing.expectEqual(@as(usize, 16), entry.hash.len);
        try testing.expectEqual(@as(usize, 16), entry.smoke_hash.len);
    }
    const out = stack.report(&c, st) catch |err| return refused(&c, err);
    try expectAscii(try encode(a, out));
}

test "fuzz load and report on a request with no readable paths" {
    try testing.fuzz({}, fuzzLoad, .{ .corpus = &json_seeds });
}
