const std = @import("std");
const pyre = @import("pyre.zig");
const linux = std.os.linux;

const Allocator = std.mem.Allocator;
const Io = std.Io;
const Value = std.json.Value;
const List = std.json.Array;
const Strs = std.ArrayList([]const u8);

const stack_keys = [_][]const u8{ "eb_options", "entries", "lock_wait", "matrix", "prefix", "robot_paths", "serial" };
const entry_keys = [_][]const u8{ "eb_options", "id", "module", "needs", "recipe", "robot_paths", "smoke", "sources", "targets" };
const matrix_keys = [_][]const u8{ "eb_options", "name", "needs", "robot_paths", "smoke", "sources", "targets", "toolchain", "variants", "versions" };
const variant_keys = [_][]const u8{ "eb_options", "needs", "smoke", "sources", "versionsuffix" };
const smoke_keys = [_][]const u8{ "command", "expect", "expect_regex" };

const Ctx = struct {
    a: Allocator,
    io: Io,
    env: *std.process.Environ.Map,
    err: []const u8 = "",

    fn fail(c: *Ctx, where: []const u8, comptime fmt: []const u8, args: anytype) error{Stack} {
        const msg = std.fmt.allocPrint(c.a, fmt, args) catch "out of memory";
        c.err = std.fmt.allocPrint(c.a, "stack {s}: {s}", .{ where, msg }) catch msg;
        return error.Stack;
    }

    fn failRaw(c: *Ctx, comptime fmt: []const u8, args: anytype) error{Stack} {
        c.err = std.fmt.allocPrint(c.a, fmt, args) catch "out of memory";
        return error.Stack;
    }
};

const Error = error{ Stack, OutOfMemory };

fn writeAll(fd: i32, bytes: []const u8) void {
    var rest = bytes;
    while (rest.len > 0) {
        const n = linux.write(fd, rest.ptr, rest.len);
        if (linux.errno(n) == .INTR) continue;
        if (linux.errno(n) != .SUCCESS) return;
        rest = rest[n..];
    }
}

fn objGet(v: Value, key: []const u8) ?Value {
    if (v != .object) return null;
    return v.object.get(key);
}

fn isNone(v: ?Value) bool {
    const x = v orelse return true;
    return x == .null;
}

fn truthy(v: ?Value) bool {
    const x = v orelse return false;
    return switch (x) {
        .null => false,
        .bool => |b| b,
        .integer => |i| i != 0,
        .float => |f| f != 0,
        .number_string => |s| !(std.mem.eql(u8, s, "0") or std.mem.eql(u8, s, "0.0") or std.mem.eql(u8, s, "-0")),
        .string => |s| s.len > 0,
        .array => |arr| arr.items.len > 0,
        .object => |o| o.count() > 0,
    };
}

fn pyStr(a: Allocator, v: Value) Allocator.Error![]const u8 {
    return switch (v) {
        .string => |s| s,
        .integer => |i| std.fmt.allocPrint(a, "{d}", .{i}),
        .float => |f| std.fmt.allocPrint(a, "{d}", .{f}),
        .number_string => |s| s,
        .bool => |b| if (b) "True" else "False",
        .null => "None",
        else => "",
    };
}

fn onlyKeys(v: Value, keys: []const []const u8) bool {
    if (v != .object) return false;
    for (v.object.keys()) |k| {
        var found = false;
        for (keys) |allowed| {
            if (std.mem.eql(u8, k, allowed)) {
                found = true;
                break;
            }
        }
        if (!found) return false;
    }
    return true;
}

fn keyList(a: Allocator, keys: []const []const u8) Allocator.Error![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    try out.append(a, '[');
    for (keys, 0..) |k, i| {
        if (i > 0) try out.appendSlice(a, ", ");
        try out.append(a, '\'');
        try out.appendSlice(a, k);
        try out.append(a, '\'');
    }
    try out.append(a, ']');
    return out.items;
}

fn strList(c: *Ctx, value: ?Value, where: []const u8, key: []const u8) Error![]const []const u8 {
    const v = value orelse return &.{};
    if (v == .null) return &.{};
    if (v != .array) return c.fail(where, "{s} must be a list of non-empty strings.", .{key});
    var out: Strs = .empty;
    for (v.array.items) |item| {
        if (item != .string or item.string.len == 0) return c.fail(where, "{s} must be a list of non-empty strings.", .{key});
        try out.append(c.a, item.string);
    }
    return out.items;
}

fn isFile(c: *Ctx, path: []const u8) Allocator.Error!bool {
    const st = Io.Dir.cwd().statFile(c.io, try posix(c.a, path), .{}) catch return false;
    return st.kind == .file;
}

fn isDir(c: *Ctx, path: []const u8) bool {
    const st = Io.Dir.cwd().statFile(c.io, path, .{}) catch return false;
    return st.kind == .directory;
}

fn exists(c: *Ctx, path: []const u8) bool {
    _ = Io.Dir.cwd().statFile(c.io, path, .{ .follow_symlinks = false }) catch return false;
    return true;
}

fn expandUser(c: *Ctx, path: []const u8) Allocator.Error![]const u8 {
    if (std.mem.eql(u8, path, "~")) return c.env.get("HOME") orelse path;
    if (std.mem.startsWith(u8, path, "~/")) {
        const home = c.env.get("HOME") orelse return path;
        return std.fmt.allocPrint(c.a, "{s}{s}", .{ home, path[1..] });
    }
    return path;
}

/// Absolute path with links resolved where the path exists, as Path.resolve does.
fn resolve(c: *Ctx, path: []const u8) Allocator.Error![]const u8 {
    var abs: []const u8 = path;
    if (!std.fs.path.isAbsolute(path)) {
        const cwd = std.process.currentPathAlloc(c.io, c.a) catch return path;
        abs = try std.fmt.allocPrint(c.a, "{s}/{s}", .{ cwd, path });
    }
    var parts: Strs = .empty;
    var it = std.mem.splitScalar(u8, abs, '/');
    while (it.next()) |part| {
        if (part.len == 0 or std.mem.eql(u8, part, ".")) continue;
        try parts.append(c.a, part);
    }
    var current: []const u8 = "/";
    for (parts.items) |part| {
        if (std.mem.eql(u8, part, "..")) {
            current = std.fs.path.dirname(current) orelse "/";
            continue;
        }
        const next = try joinPath(c.a, current, part);
        if (exists(c, next)) {
            current = Io.Dir.cwd().realPathFileAlloc(c.io, next, c.a) catch next;
        } else {
            current = next;
        }
    }
    return current;
}

fn joinPath(a: Allocator, dir: []const u8, name: []const u8) Allocator.Error![]const u8 {
    if (std.mem.eql(u8, dir, "/")) return std.fmt.allocPrint(a, "/{s}", .{name});
    return std.fmt.allocPrint(a, "{s}/{s}", .{ dir, name });
}

fn lessStr(_: void, x: []const u8, y: []const u8) bool {
    return std.mem.lessThan(u8, x, y);
}

fn lessPy(_: void, x: []const u8, y: []const u8) bool {
    var i: usize = 0;
    var j: usize = 0;
    while (i < x.len and j < y.len) {
        const ux = unitAt(x, i);
        const uy = unitAt(y, j);
        if (ux.cp != uy.cp) return ux.cp < uy.cp;
        i += ux.len;
        j += uy.len;
    }
    return i == x.len and j < y.len;
}

fn walkFiles(c: *Ctx, dir: []const u8, out: *Strs, depth: usize) Allocator.Error!void {
    if (depth > 64) return;
    var d = Io.Dir.cwd().openDir(c.io, dir, .{ .iterate = true }) catch return;
    defer d.close(c.io);
    var it = d.iterate();
    while (true) {
        const entry = (it.next(c.io) catch return) orelse return;
        const full = try joinPath(c.a, dir, entry.name);
        if (entry.kind == .directory) {
            try walkFiles(c, full, out, depth + 1);
        } else if (try isFile(c, full)) {
            try out.append(c.a, full);
        }
    }
}

fn readFailure(c: *Ctx, path: []const u8, err: anyerror) error{Stack} {
    return switch (err) {
        error.AccessDenied, error.PermissionDenied => c.failRaw("Cannot read required stack input {s}: permission denied", .{path}),
        else => c.failRaw("Cannot read required stack input {s}: {s}", .{ path, @errorName(err) }),
    };
}

fn sha256File(c: *Ctx, path: []const u8) Error![]const u8 {
    const normalized = try posix(c.a, path);
    const before = Io.Dir.cwd().statFile(c.io, normalized, .{}) catch |err| switch (err) {
        error.AccessDenied, error.PermissionDenied => return readFailure(c, path, err),
        else => return c.failRaw("Required stack input does not exist: {s}", .{path}),
    };
    if (before.kind != .file) return c.failRaw("Required stack input does not exist: {s}", .{path});
    var file = Io.Dir.cwd().openFile(c.io, normalized, .{}) catch |err| switch (err) {
        error.FileNotFound, error.IsDir, error.NotDir => return c.failRaw("Required stack input does not exist: {s}", .{path}),
        else => return readFailure(c, path, err),
    };
    defer file.close(c.io);
    const st = file.stat(c.io) catch |err| return readFailure(c, path, err);
    if (st.kind != .file) return c.failRaw("Required stack input does not exist: {s}", .{path});
    var hasher = std.crypto.hash.sha2.Sha256.init(.{});
    var chunk: [64 * 1024]u8 = undefined;
    var offset: u64 = 0;
    while (true) {
        const n = file.readPositional(c.io, &.{&chunk}, offset) catch |err| return readFailure(c, path, err);
        if (n == 0) break;
        hasher.update(chunk[0..n]);
        offset += n;
    }
    if (offset < st.size) return c.failRaw("Cannot read required stack input {s}: short read", .{path});
    var digest: [32]u8 = undefined;
    hasher.final(&digest);
    return hexOf(c.a, digest);
}

fn hexOf(a: Allocator, digest: [32]u8) Allocator.Error![]const u8 {
    const hex = "0123456789abcdef";
    const out = try a.alloc(u8, 64);
    for (digest, 0..) |b, i| {
        out[i * 2] = hex[b >> 4];
        out[i * 2 + 1] = hex[b & 0x0f];
    }
    return out;
}

fn hexDigest(a: Allocator, bytes: []const u8) Allocator.Error![]const u8 {
    var digest: [32]u8 = undefined;
    std.crypto.hash.sha2.Sha256.hash(bytes, &digest, .{});
    return hexOf(a, digest);
}

/// Python json.dumps(value, sort_keys=True) with its default separators.
fn pyJson(a: Allocator, out: *std.ArrayList(u8), v: Value) Allocator.Error!void {
    switch (v) {
        .null => try out.appendSlice(a, "null"),
        .bool => |b| try out.appendSlice(a, if (b) "true" else "false"),
        .integer => |i| try out.print(a, "{d}", .{i}),
        .float => |f| try out.print(a, "{d}", .{f}),
        .number_string => |s| try out.appendSlice(a, s),
        .string => |s| try pyString(a, out, s),
        .array => |arr| {
            try out.append(a, '[');
            for (arr.items, 0..) |item, i| {
                if (i > 0) try out.appendSlice(a, ", ");
                try pyJson(a, out, item);
            }
            try out.append(a, ']');
        },
        .object => |o| {
            const keys = try a.dupe([]const u8, o.keys());
            std.mem.sort([]const u8, keys, {}, lessPy);
            try out.append(a, '{');
            for (keys, 0..) |k, i| {
                if (i > 0) try out.appendSlice(a, ", ");
                try pyString(a, out, k);
                try out.appendSlice(a, ": ");
                try pyJson(a, out, o.get(k).?);
            }
            try out.append(a, '}');
        },
    }
}

fn pyString(a: Allocator, out: *std.ArrayList(u8), s: []const u8) Allocator.Error!void {
    try out.append(a, '"');
    var i: usize = 0;
    while (i < s.len) {
        const b = s[i];
        switch (b) {
            '"' => {
                try out.appendSlice(a, "\\\"");
                i += 1;
            },
            '\\' => {
                try out.appendSlice(a, "\\\\");
                i += 1;
            },
            '\n' => {
                try out.appendSlice(a, "\\n");
                i += 1;
            },
            '\r' => {
                try out.appendSlice(a, "\\r");
                i += 1;
            },
            '\t' => {
                try out.appendSlice(a, "\\t");
                i += 1;
            },
            0x08 => {
                try out.appendSlice(a, "\\b");
                i += 1;
            },
            0x0c => {
                try out.appendSlice(a, "\\f");
                i += 1;
            },
            else => {
                if (b < 0x20 or b == 0x7f) {
                    try out.print(a, "\\u{x:0>4}", .{b});
                    i += 1;
                } else if (b < 0x7f) {
                    try out.append(a, b);
                    i += 1;
                } else {
                    const n = utf8Len(s[i..]) orelse {
                        try out.print(a, "\\u{x:0>4}", .{0xdc00 + @as(u21, b)});
                        i += 1;
                        continue;
                    };
                    const cp = std.unicode.utf8Decode(s[i .. i + n]) catch unreachable;
                    if (cp >= 0x10000) {
                        const v = cp - 0x10000;
                        try out.print(a, "\\u{x:0>4}\\u{x:0>4}", .{ 0xd800 + (v >> 10), 0xdc00 + (v & 0x3ff) });
                    } else {
                        try out.print(a, "\\u{x:0>4}", .{cp});
                    }
                    i += n;
                }
            },
        }
    }
    try out.append(a, '"');
}

fn utf8Len(s: []const u8) ?usize {
    const b = s[0];
    const n: usize = std.unicode.utf8ByteSequenceLength(b) catch return null;
    if (n > s.len) return null;
    _ = std.unicode.utf8Decode(s[0..n]) catch return null;
    return n;
}

fn strValue(s: []const u8) Value {
    return .{ .string = s };
}

fn strsValue(a: Allocator, items: []const []const u8) Allocator.Error!Value {
    var arr = List.init(a);
    for (items) |s| try arr.append(strValue(s));
    return .{ .array = arr };
}

fn newObject() Value {
    return .{ .object = .{} };
}

fn put(a: Allocator, obj: *Value, key: []const u8, v: Value) Allocator.Error!void {
    try obj.object.put(a, key, v);
}

fn digestOf(a: Allocator, v: Value) Allocator.Error![]const u8 {
    var buf: std.ArrayList(u8) = .empty;
    try pyJson(a, &buf, v);
    const hex = try hexDigest(a, buf.items);
    return hex[0..16];
}

const Smoke = struct {
    command: []const []const u8,
    expect: ?[]const u8 = null,
    expect_regex: ?[]const u8 = null,
};

fn smokeValue(a: Allocator, smoke: Smoke) Allocator.Error!Value {
    var o = newObject();
    try put(a, &o, "command", try strsValue(a, smoke.command));
    if (smoke.expect) |e| try put(a, &o, "expect", strValue(e));
    if (smoke.expect_regex) |e| try put(a, &o, "expect_regex", strValue(e));
    return o;
}

fn checkSmoke(c: *Ctx, smoke: ?Value, where: []const u8) Error!?Smoke {
    const s = smoke orelse return null;
    if (s == .null) return null;
    if (s == .bool and !s.bool) return null;
    if (s != .object or !onlyKeys(s, &smoke_keys)) return c.fail(where, "smoke must be a mapping with only {s}.", .{try keyList(c.a, &smoke_keys)});
    const command = try strList(c, objGet(s, "command"), where, "smoke.command");
    if (command.len == 0) return c.fail(where, "smoke.command must be a non-empty list.", .{});
    const has_expect = objGet(s, "expect") != null;
    const has_regex = objGet(s, "expect_regex") != null;
    if (has_expect == has_regex) return c.fail(where, "smoke needs exactly one of expect and expect_regex.", .{});
    var out: Smoke = .{ .command = command };
    if (has_expect) {
        const e = objGet(s, "expect").?;
        if (e != .string) return c.fail(where, "smoke.expect must be a string.", .{});
        out.expect = e.string;
    }
    if (has_regex) {
        const e = objGet(s, "expect_regex").?;
        if (e != .string) return c.fail(where, "smoke.expect_regex must be a string.", .{});
        if (try pyre.problem(c.a, e.string)) |problem| return c.fail(where, "smoke.expect_regex does not compile: {s}", .{problem});
        out.expect_regex = e.string;
    }
    return out;
}

const Field = struct { name: []const u8, text: []const u8 };

/// Replace {name}, {version}, {toolchain}, {suffix} and {variant}.
/// Other braces stay.
fn substitute(a: Allocator, v: Value, fields: []const Field) Allocator.Error!Value {
    switch (v) {
        .string => |s| {
            var cur = s;
            for (fields) |f| {
                const needle = try std.fmt.allocPrint(a, "{{{s}}}", .{f.name});
                cur = try std.mem.replaceOwned(u8, a, cur, needle, f.text);
            }
            return strValue(cur);
        },
        .array => |arr| {
            var out = List.init(a);
            for (arr.items) |item| try out.append(try substitute(a, item, fields));
            return .{ .array = out };
        },
        .object => |o| {
            var out = newObject();
            var it = o.iterator();
            while (it.next()) |kv| try put(a, &out, kv.key_ptr.*, try substitute(a, kv.value_ptr.*, fields));
            return out;
        },
        else => return v,
    }
}

fn concat(a: Allocator, x: []const []const u8, y: []const []const u8) Allocator.Error![]const []const u8 {
    var out: Strs = .empty;
    try out.appendSlice(a, x);
    try out.appendSlice(a, y);
    return out.items;
}

fn expandMatrix(c: *Ctx, matrix: ?Value) Error![]Value {
    const m = matrix orelse return &.{};
    if (m == .null) return &.{};
    if (m == .array and m.array.items.len == 0) return &.{};
    if (m != .array) return c.fail("matrix", "must be a list of mappings.", .{});
    var entries: std.ArrayList(Value) = .empty;
    for (m.array.items, 0..) |item, pos| {
        var where = try std.fmt.allocPrint(c.a, "matrix[{d}]", .{pos});
        if (item != .object or !onlyKeys(item, &matrix_keys)) return c.fail(where, "must be a mapping with only {s}.", .{try keyList(c.a, &matrix_keys)});
        const name_v = objGet(item, "name");
        if (name_v == null or name_v.? != .string or name_v.?.string.len == 0) return c.fail(where, "name is required.", .{});
        const name = name_v.?.string;
        where = try std.fmt.allocPrint(c.a, "matrix {s}", .{name});
        const versions = objGet(item, "versions");
        if (versions == null or versions.? != .array or versions.?.array.items.len == 0) return c.fail(where, "versions must be a non-empty list.", .{});
        var toolchain: []const u8 = "";
        if (truthy(objGet(item, "toolchain"))) toolchain = try pyStr(c.a, objGet(item, "toolchain").?);
        if (std.ascii.eqlIgnoreCase(toolchain, "SYSTEM")) toolchain = "";
        const Variant = struct { name: ?[]const u8, spec: Value };
        var variants: std.ArrayList(Variant) = .empty;
        const variants_v = objGet(item, "variants");
        if (isNone(variants_v)) {
            try variants.append(c.a, .{ .name = null, .spec = newObject() });
        } else {
            const vv = variants_v.?;
            if (vv != .object or vv.object.count() == 0) return c.fail(where, "variants must be a non-empty mapping of name to settings.", .{});
            var it = vv.object.iterator();
            while (it.next()) |kv| try variants.append(c.a, .{ .name = kv.key_ptr.*, .spec = kv.value_ptr.* });
        }
        for (versions.?.array.items) |version_v| {
            const version = try pyStr(c.a, version_v);
            for (variants.items) |variant| {
                var spec = variant.spec;
                if (!truthy(spec)) spec = newObject();
                const vname = variant.name orelse "None";
                if (spec != .object or !onlyKeys(spec, &variant_keys)) {
                    const vw = try std.fmt.allocPrint(c.a, "{s} variant {s}", .{ where, vname });
                    return c.fail(vw, "settings allow only {s}.", .{try keyList(c.a, &variant_keys)});
                }
                var suffix: []const u8 = "";
                if (truthy(objGet(spec, "versionsuffix"))) suffix = try pyStr(c.a, objGet(spec, "versionsuffix").?);
                const full = try std.fmt.allocPrint(c.a, "{s}{s}{s}{s}", .{ version, if (toolchain.len > 0) "-" else "", toolchain, suffix });
                const fields = [_]Field{
                    .{ .name = "name", .text = name },
                    .{ .name = "version", .text = version },
                    .{ .name = "toolchain", .text = toolchain },
                    .{ .name = "suffix", .text = suffix },
                    .{ .name = "variant", .text = variant.name orelse "" },
                };
                const entry_id = if (variant.name) |vn|
                    try std.fmt.allocPrint(c.a, "{s}-{s}-{s}", .{ name, version, vn })
                else
                    try std.fmt.allocPrint(c.a, "{s}-{s}", .{ name, version });
                var entry = newObject();
                try put(c.a, &entry, "id", strValue(entry_id));
                try put(c.a, &entry, "recipe", strValue(try std.fmt.allocPrint(c.a, "{s}-{s}.eb", .{ name, full })));
                try put(c.a, &entry, "module", strValue(try std.fmt.allocPrint(c.a, "{s}/{s}", .{ name, full })));
                for ([_][]const u8{ "robot_paths", "targets" }) |key| {
                    if (objGet(item, key)) |v| try put(c.a, &entry, key, v);
                }
                for ([_][]const u8{ "eb_options", "needs", "sources" }) |key| {
                    const both = try concat(c.a, try strList(c, objGet(item, key), where, key), try strList(c, objGet(spec, key), where, key));
                    try put(c.a, &entry, key, try strsValue(c.a, both));
                }
                const smoke = objGet(spec, "smoke") orelse objGet(item, "smoke");
                if (smoke) |sv| {
                    if (!(sv == .null or (sv == .bool and !sv.bool))) try put(c.a, &entry, "smoke", sv);
                }
                try entries.append(c.a, try substitute(c.a, entry, &fields));
            }
        }
    }
    return entries.items;
}

fn contains(list: []const []const u8, s: []const u8) bool {
    for (list) |x| if (std.mem.eql(u8, x, s)) return true;
    return false;
}

fn findRecipe(c: *Ctx, recipe: []const u8, robot: []const []const u8) Error!?[]const u8 {
    if (try isFile(c, recipe)) return recipe;
    if (std.mem.indexOfScalar(u8, recipe, '/') == null) {
        for (robot) |directory| {
            var files: Strs = .empty;
            try walkFiles(c, directory, &files, 0);
            var hits: Strs = .empty;
            for (files.items) |f| {
                if (std.mem.eql(u8, std.fs.path.basename(f), recipe)) try hits.append(c.a, f);
            }
            std.mem.sort([]const u8, hits.items, {}, lessStr);
            if (hits.items.len > 1) {
                const names = try std.mem.join(c.a, ", ", hits.items);
                return c.failRaw("Ambiguous recipe '{s}' under {s}: {s}", .{ recipe, directory, names });
            }
            if (hits.items.len == 1) return hits.items[0];
        }
    }
    return null;
}

fn robotFiles(c: *Ctx, robot: []const []const u8) Allocator.Error![]const []const u8 {
    var out: Strs = .empty;
    for (robot) |directory| {
        var files: Strs = .empty;
        try walkFiles(c, directory, &files, 0);
        for (files.items) |f| {
            const suffix = robotSuffix(f);
            if (std.mem.eql(u8, suffix, ".eb") or std.mem.eql(u8, suffix, ".patch")) try out.append(c.a, f);
        }
    }
    std.mem.sort([]const u8, out.items, {}, lessPy);
    return out.items;
}

/// One code point of a byte string, with each invalid UTF-8 byte as its own unit.
const Unit = struct { cp: u21, len: usize };

fn unitAt(s: []const u8, i: usize) Unit {
    const b = s[i];
    if (b < 0x80) return .{ .cp = b, .len = 1 };
    const n = utf8Len(s[i..]) orelse return .{ .cp = 0xdc00 + @as(u21, b), .len = 1 };
    const cp = std.unicode.utf8Decode(s[i .. i + n]) catch unreachable;
    return .{ .cp = cp, .len = n };
}

/// fnmatch.fnmatchcase: * any run, ? one character, [seq] a class.
fn fnmatch(pattern: []const u8, text: []const u8) bool {
    var p: usize = 0;
    var t: usize = 0;
    var star_p: ?usize = null;
    var star_t: usize = 0;
    while (t < text.len) {
        const tu = unitAt(text, t);
        if (p < pattern.len and pattern[p] == '*') {
            star_p = p;
            star_t = t;
            p += 1;
            continue;
        }
        if (p < pattern.len) {
            const pu = unitAt(pattern, p);
            if (pu.cp == '?') {
                p += pu.len;
                t += tu.len;
                continue;
            }
            if (pu.cp == '[') {
                if (classMatch(pattern, p, tu.cp)) |m| {
                    if (m.hit) {
                        p = m.next;
                        t += tu.len;
                        continue;
                    }
                } else if (tu.cp == '[') {
                    p += 1;
                    t += tu.len;
                    continue;
                }
            } else if (pu.cp == tu.cp) {
                p += pu.len;
                t += tu.len;
                continue;
            }
        }
        if (star_p) |sp| {
            p = sp + 1;
            star_t += unitAt(text, star_t).len;
            t = star_t;
            continue;
        }
        return false;
    }
    while (p < pattern.len and pattern[p] == '*') p += 1;
    return p == pattern.len;
}

const ClassHit = struct { hit: bool, next: usize };

fn classMatch(pattern: []const u8, start: usize, ch: u21) ?ClassHit {
    var i = start + 1;
    var negate = false;
    if (i < pattern.len and pattern[i] == '!') {
        negate = true;
        i += 1;
    }
    var hit = false;
    var first = true;
    while (i < pattern.len) {
        const pc = unitAt(pattern, i);
        if (pc.cp == ']' and !first) return .{ .hit = hit != negate, .next = i + 1 };
        first = false;
        const after = i + pc.len;
        if (after + 1 < pattern.len and pattern[after] == '-') {
            const hi = unitAt(pattern, after + 1);
            if (hi.cp != ']') {
                if (ch >= pc.cp and ch <= hi.cp) hit = true;
                i = after + 1 + hi.len;
                continue;
            }
        }
        if (pc.cp == ch) hit = true;
        i = after;
    }
    return null;
}

fn validId(id: []const u8) bool {
    if (id.len == 0 or !std.ascii.isAlphanumeric(id[0])) return false;
    for (id[1..]) |ch| {
        if (!(std.ascii.isAlphanumeric(ch) or ch == '_' or ch == '.' or ch == '+' or ch == '-')) return false;
    }
    return true;
}

const Entry = struct {
    id: []const u8,
    recipe: []const u8,
    recipe_file: ?[]const u8,
    module: []const u8,
    robot: []const []const u8,
    robot_files: []const []const u8,
    eb_options: []const []const u8,
    needs: []const []const u8,
    smoke: ?Smoke,
    targets: ?[]const []const u8,
    sources: []const []const u8,
    hash: []const u8 = "",
    smoke_hash: []const u8 = "",
    input_hashes: Value = .null,
};

const Stack = struct {
    prefix: []const u8,
    entries: []Entry,
    skipped: []const []const u8,
    serial: bool,
    lock_wait: i64,
};

fn lockWait(c: *Ctx, v: ?Value) Error!i64 {
    const x = v orelse return 7200;
    switch (x) {
        .integer => |i| return i,
        .float => |f| return @intFromFloat(f),
        .number_string => |s| {
            if (std.fmt.parseInt(i64, s, 10)) |i| return i else |_| {
                const f = std.fmt.parseFloat(f64, s) catch return c.fail("config", "lock_wait must be -1 or more (seconds).", .{});
                return @intFromFloat(f);
            }
        },
        .string => |s| return std.fmt.parseInt(i64, std.mem.trim(u8, s, " "), 10) catch c.fail("config", "lock_wait must be -1 or more (seconds).", .{}),
        .bool => |b| return if (b) 1 else 0,
        else => return c.fail("config", "lock_wait must be -1 or more (seconds).", .{}),
    }
}

const Visit = struct {
    c: *Ctx,
    entries: []Entry,
    state: []u8,
    done: *std.ArrayList(Entry),
};

fn visit(v: *Visit, index: usize, trail: []const []const u8) Error!void {
    const entry = v.entries[index];
    if (v.state[index] == 2) return;
    if (v.state[index] == 1) {
        const chain = try concat(v.c.a, trail, &.{entry.id});
        const text = try std.mem.join(v.c.a, " -> ", chain);
        const where = try std.fmt.allocPrint(v.c.a, "entry {s}", .{entry.id});
        return v.c.fail(where, "needs form a cycle: {s}", .{text});
    }
    v.state[index] = 1;
    const next_trail = try concat(v.c.a, trail, &.{entry.id});
    for (entry.needs) |need| {
        for (v.entries, 0..) |other, j| {
            if (std.mem.eql(u8, other.id, need)) {
                try visit(v, j, next_trail);
                break;
            }
        }
    }
    v.state[index] = 2;
    try v.done.append(v.c.a, entry);
}

fn order(c: *Ctx, entries: []Entry) Error![]Entry {
    const state = try c.a.alloc(u8, entries.len);
    @memset(state, 0);
    var done: std.ArrayList(Entry) = .empty;
    var v: Visit = .{ .c = c, .entries = entries, .state = state, .done = &done };
    for (0..entries.len) |i| try visit(&v, i, &.{});
    return done.items;
}

fn load(c: *Ctx, req: Value) Error!Stack {
    const cfg = objGet(req, "stack") orelse .null;
    if (cfg != .object or !onlyKeys(cfg, &stack_keys)) return c.fail("config", "must be a mapping with only {s}.", .{try keyList(c.a, &stack_keys)});
    if (!truthy(objGet(cfg, "prefix"))) return c.fail("config", "prefix is required (one owned prefix for the whole stack).", .{});
    const prefix = try resolve(c, try expandUser(c, try pyStr(c.a, objGet(cfg, "prefix").?)));
    const target = try pyStr(c.a, objGet(req, "target") orelse strValue(""));
    const workstation = truthy(objGet(req, "workstation"));
    const helper = try pyStr(c.a, objGet(req, "helper") orelse strValue(""));
    const procedure = try pyStr(c.a, objGet(req, "procedure") orelse strValue(""));
    const source_dir = try pyStr(c.a, objGet(req, "source_dir") orelse strValue(""));
    const base_robot = try strList(c, objGet(req, "base_robot"), "config", "robot_paths");
    const base_options = try strList(c, objGet(req, "base_options"), "config", "eb_options");
    const audit_allow_v = objGet(req, "audit_allow");
    const audit_allow: ?[]const u8 = if (truthy(audit_allow_v)) try pyStr(c.a, audit_allow_v.?) else null;
    const audit_allow_sha256 = try pyStr(c.a, objGet(req, "audit_allow_sha256") orelse strValue(""));
    const tools_yaml_sha256 = try pyStr(c.a, objGet(req, "tools_yaml_sha256") orelse strValue(""));

    var shared_robot: Strs = .empty;
    for (base_robot) |r| try shared_robot.append(c.a, try resolve(c, r));
    for (try strList(c, objGet(cfg, "robot_paths"), "config", "robot_paths")) |r| try shared_robot.append(c.a, try resolve(c, r));
    const shared_options = try concat(c.a, base_options, try strList(c, objGet(cfg, "eb_options"), "config", "eb_options"));
    var serial = true;
    if (objGet(cfg, "serial")) |s| {
        if (s != .bool) return c.fail("config", "serial must be true or false.", .{});
        serial = s.bool;
    }
    const lock_wait = try lockWait(c, objGet(cfg, "lock_wait"));
    if (lock_wait < -1) return c.fail("config", "lock_wait must be -1 or more (seconds).", .{});

    var raw: std.ArrayList(Value) = .empty;
    if (objGet(cfg, "entries")) |e| {
        if (truthy(e)) {
            if (e != .array) return c.fail("entries", "must be a list of mappings.", .{});
            try raw.appendSlice(c.a, e.array.items);
        }
    }
    try raw.appendSlice(c.a, try expandMatrix(c, objGet(cfg, "matrix")));
    if (raw.items.len == 0) return c.fail("config", "needs entries or matrix with at least one item.", .{});

    var seen: std.ArrayList(Entry) = .empty;
    var skipped: Strs = .empty;
    const Need = struct { id: []const u8, needs: []const []const u8, module: []const u8, kept: bool };
    var all: std.ArrayList(Need) = .empty;
    for (raw.items, 0..) |item, pos| {
        var entry_id: ?[]const u8 = null;
        if (item == .object) {
            if (objGet(item, "id")) |idv| {
                if (idv == .string) entry_id = idv.string;
            }
        }
        const where = if (entry_id != null and entry_id.?.len > 0)
            try std.fmt.allocPrint(c.a, "entry {s}", .{entry_id.?})
        else
            try std.fmt.allocPrint(c.a, "entries[{d}]", .{pos});
        if (item != .object or !onlyKeys(item, &entry_keys)) return c.fail(where, "must be a mapping with only {s}.", .{try keyList(c.a, &entry_keys)});
        if (entry_id == null or !validId(entry_id.?)) return c.fail(where, "id is required and must match [A-Za-z0-9][A-Za-z0-9_.+-]*.", .{});
        const id = entry_id.?;
        for (all.items) |prev| if (std.mem.eql(u8, prev.id, id)) return c.fail(where, "id is not unique.", .{});
        const recipe_v = objGet(item, "recipe");
        if (recipe_v == null or recipe_v.? != .string or recipe_v.?.string.len == 0) return c.fail(where, "recipe is required.", .{});
        const recipe = recipe_v.?.string;
        const module_v = objGet(item, "module");
        if (module_v == null or module_v.? != .string) return c.fail(where, "module must be NAME/VERSION.", .{});
        const module = module_v.?.string;
        if (std.mem.count(u8, module, "/") != 1 or module[0] == '/' or module[module.len - 1] == '/') return c.fail(where, "module must be NAME/VERSION.", .{});
        var own_robot: Strs = .empty;
        for (try strList(c, objGet(item, "robot_paths"), where, "robot_paths")) |r| {
            const dir = try resolve(c, r);
            if (!isDir(c, dir)) return c.fail(where, "robot_paths entry is not a directory: {s}", .{dir});
            try own_robot.append(c.a, dir);
        }
        var robot: Strs = .empty;
        try robot.appendSlice(c.a, shared_robot.items);
        for (own_robot.items) |r| if (!contains(shared_robot.items, r)) try robot.append(c.a, r);
        for (robot.items) |directory| {
            if (std.mem.indexOfScalar(u8, directory, ':') != null or !isDir(c, directory)) return c.fail(where, "robot path is not a directory without ':': {s}", .{directory});
        }
        const sources = try strList(c, objGet(item, "sources"), where, "sources");
        for (sources) |source| {
            const resolved = try resolve(c, source);
            if (!inside(resolved, source_dir)) return c.fail(where, "source is outside source_dir: {s}", .{source});
        }
        var targets: ?[]const []const u8 = null;
        if (!isNone(objGet(item, "targets"))) targets = try strList(c, objGet(item, "targets"), where, "targets");
        const needs = try strList(c, objGet(item, "needs"), where, "needs");
        for (all.items) |prev| {
            if (std.mem.eql(u8, prev.module, module)) return c.fail(where, "module {s} is already installed by entry {s}.", .{ module, prev.id });
        }
        var kept = true;
        if (targets) |ts| {
            kept = false;
            for (ts) |t| if (fnmatch(t, target)) {
                kept = true;
                break;
            };
        }
        try all.append(c.a, .{ .id = id, .needs = needs, .module = module, .kept = kept });
        if (!kept) {
            try skipped.append(c.a, id);
            continue;
        }
        const recipe_file = try findRecipe(c, recipe, robot.items);
        if (recipe_file == null and std.mem.indexOfScalar(u8, recipe, '/') != null) return c.fail(where, "recipe file not found: {s}", .{recipe});
        try seen.append(c.a, .{
            .id = id,
            .recipe = recipe,
            .recipe_file = recipe_file,
            .module = module,
            .robot = robot.items,
            .robot_files = try robotFiles(c, robot.items),
            .eb_options = try concat(c.a, shared_options, try strList(c, objGet(item, "eb_options"), where, "eb_options")),
            .needs = needs,
            .smoke = try checkSmoke(c, objGet(item, "smoke"), where),
            .targets = targets,
            .sources = sources,
        });
    }
    for (all.items) |n| {
        const where = try std.fmt.allocPrint(c.a, "entry {s}", .{n.id});
        for (n.needs) |need| {
            var found: ?Need = null;
            for (all.items) |other| if (std.mem.eql(u8, other.id, need)) {
                found = other;
                break;
            };
            const other = found orelse return c.fail(where, "needs {s}, which is not an entry id.", .{need});
            if (std.mem.eql(u8, need, n.id)) return c.fail(where, "needs itself.", .{});
            if (n.kept and !other.kept) return c.fail(where, "needs {s}, which `targets` excludes for {s}.", .{ need, target });
        }
    }
    const entries = try order(c, seen.items);
    // The hash covers this entry's recipe and the files the robot may pick up for its dependencies.
    // Sibling recipes stay out, so editing one recipe rebuilds that entry and its dependents only.
    var entry_recipes: Strs = .empty;
    for (entries) |e| if (e.recipe_file) |rf| try entry_recipes.append(c.a, rf);
    for (entries) |*e| {
        var kept_files: Strs = .empty;
        for (e.robot_files) |f| {
            if (contains(entry_recipes.items, f) and !(e.recipe_file != null and std.mem.eql(u8, e.recipe_file.?, f))) continue;
            try kept_files.append(c.a, f);
        }
        e.robot_files = kept_files.items;
    }
    for (entries) |*e| {
        var input_hashes = newObject();
        var files = newObject();
        const recipe_posix = try posix(c.a, e.recipe);
        if (e.recipe_file) |rf| {
            const digest = try sha256File(c, rf);
            try put(c.a, &input_hashes, rf, strValue(digest));
            try put(c.a, &files, recipe_posix, strValue(digest));
        } else {
            try put(c.a, &files, recipe_posix, strValue("robot"));
        }
        var names: Strs = .empty;
        for (e.sources) |s| if (!contains(names.items, s)) try names.append(c.a, s);
        for (e.robot_files) |f| if (!contains(names.items, f)) try names.append(c.a, f);
        std.mem.sort([]const u8, names.items, {}, lessPy);
        for (names.items) |name| {
            const digest = try sha256File(c, name);
            try put(c.a, &files, try posix(c.a, name), strValue(digest));
            try put(c.a, &input_hashes, name, strValue(digest));
        }
        if (audit_allow) |aa| {
            const digest = if (audit_allow_sha256.len > 0) audit_allow_sha256 else try sha256File(c, aa);
            try put(c.a, &input_hashes, aa, strValue(digest));
        }
        e.input_hashes = input_hashes;
        var identity = newObject();
        try put(c.a, &identity, "module", strValue(e.module));
        try put(c.a, &identity, "recipe", strValue(e.recipe));
        try put(c.a, &identity, "files", files);
        try put(c.a, &identity, "eb_options", try strsValue(c.a, e.eb_options));
        try put(c.a, &identity, "robot", try strsValue(c.a, e.robot));
        try put(c.a, &identity, "target", strValue(target));
        try put(c.a, &identity, "eb_local_version", strValue(helper));
        try put(c.a, &identity, "workstation", .{ .bool = workstation });
        try put(c.a, &identity, "source_dir", strValue(source_dir));
        try put(c.a, &identity, "procedure", strValue(procedure));
        try put(c.a, &identity, "audit_allow_sha256", strValue(audit_allow_sha256));
        try put(c.a, &identity, "tools_yaml_sha256", strValue(tools_yaml_sha256));
        var need_hashes = newObject();
        for (e.needs) |need| {
            for (entries) |other| {
                if (std.mem.eql(u8, other.id, need)) {
                    try put(c.a, &need_hashes, need, strValue(other.hash));
                    break;
                }
            }
        }
        try put(c.a, &identity, "needs", need_hashes);
        e.hash = try digestOf(c.a, identity);
        var smoke_id = newObject();
        try put(c.a, &smoke_id, "install", strValue(e.hash));
        try put(c.a, &smoke_id, "smoke", if (e.smoke) |s| try smokeValue(c.a, s) else .null);
        e.smoke_hash = try digestOf(c.a, smoke_id);
    }
    return .{ .prefix = prefix, .entries = entries, .skipped = skipped.items, .serial = serial, .lock_wait = lock_wait };
}

fn posix(a: Allocator, path: []const u8) Allocator.Error![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    const absolute = std.fs.path.isAbsolute(path);
    const double = path.len >= 2 and path[0] == '/' and path[1] == '/' and (path.len == 2 or path[2] != '/');
    if (double) {
        try out.appendSlice(a, "//");
    } else if (absolute) try out.append(a, '/');
    const root = out.items.len;
    var first = true;
    var it = std.mem.splitScalar(u8, path, '/');
    while (it.next()) |part| {
        if (part.len == 0 or std.mem.eql(u8, part, ".")) continue;
        if (!first and !(absolute and out.items.len == root)) try out.append(a, '/');
        try out.appendSlice(a, part);
        first = false;
    }
    if (out.items.len == 0) return ".";
    return out.items;
}

fn robotSuffix(path: []const u8) []const u8 {
    const name = std.fs.path.basename(path);
    const dot = std.mem.lastIndexOfScalar(u8, name, '.') orelse return "";
    if (dot == 0 or dot == name.len - 1) return "";
    return name[dot..];
}

fn inside(path: []const u8, dir: []const u8) bool {
    if (std.mem.eql(u8, path, dir)) return true;
    if (std.mem.eql(u8, dir, "/")) return std.fs.path.isAbsolute(path);
    return std.mem.startsWith(u8, path, dir) and path.len > dir.len and path[dir.len] == '/';
}

const Sentinels = struct { ids: Strs, hashes: std.ArrayList(Strs) };

fn present(c: *Ctx, directory: []const u8) Allocator.Error!Sentinels {
    var out: Sentinels = .{ .ids = .empty, .hashes = .empty };
    var d = Io.Dir.cwd().openDir(c.io, directory, .{ .iterate = true }) catch return out;
    defer d.close(c.io);
    var it = d.iterate();
    while (true) {
        const entry = (it.next(c.io) catch return out) orelse return out;
        const name = entry.name;
        if (name.len < 18) continue;
        if (name[name.len - 17] != '.') continue;
        const hash = name[name.len - 17 + 1 ..];
        var hex = true;
        for (hash) |ch| if (!std.ascii.isHex(ch) or std.ascii.isUpper(ch)) {
            hex = false;
        };
        if (!hex) continue;
        const id = try c.a.dupe(u8, name[0 .. name.len - 17]);
        var idx: ?usize = null;
        for (out.ids.items, 0..) |known, i| if (std.mem.eql(u8, known, id)) {
            idx = i;
            break;
        };
        if (idx) |i| {
            try out.hashes.items[i].append(c.a, try c.a.dupe(u8, hash));
        } else {
            var hs: Strs = .empty;
            try hs.append(c.a, try c.a.dupe(u8, hash));
            try out.ids.append(c.a, id);
            try out.hashes.append(c.a, hs);
        }
    }
}

fn hashesOf(s: Sentinels, id: []const u8) []const []const u8 {
    for (s.ids.items, 0..) |known, i| if (std.mem.eql(u8, known, id)) return s.hashes.items[i].items;
    return &.{};
}

const Row = struct {
    id: []const u8,
    module: []const u8,
    state: []const u8,
    smoke: []const u8,
    changed: []const u8,
    note: []const u8,
};

fn statusRows(c: *Ctx, st: Stack) Allocator.Error![]Row {
    const installed = try present(c, try joinPath(c.a, st.prefix, ".stack/installed"));
    const verified = try present(c, try joinPath(c.a, st.prefix, ".stack/verified"));
    var rows: std.ArrayList(Row) = .empty;
    for (st.entries) |e| {
        const have = hashesOf(installed, e.id);
        const current = contains(have, e.hash);
        const state: []const u8 = if (have.len == 0) "missing" else "installed";
        const changed: []const u8 = if (have.len == 0) "-" else if (current) "no" else "yes";
        var smoke: []const u8 = "none";
        if (e.smoke != null) {
            smoke = if (current and contains(hashesOf(verified, e.id), e.smoke_hash)) "ok" else "not run";
        }
        try rows.append(c.a, .{ .id = e.id, .module = e.module, .state = state, .smoke = smoke, .changed = changed, .note = "" });
    }
    var extra: Strs = .empty;
    for (installed.ids.items) |id| {
        var known = contains(st.skipped, id);
        for (st.entries) |e| if (std.mem.eql(u8, e.id, id)) {
            known = true;
        };
        if (!known) try extra.append(c.a, id);
    }
    std.mem.sort([]const u8, extra.items, {}, lessPy);
    for (extra.items) |id| try rows.append(c.a, .{ .id = id, .module = "-", .state = "installed", .smoke = "-", .changed = "-", .note = "not in manifest" });
    for (st.skipped) |id| try rows.append(c.a, .{ .id = id, .module = "-", .state = "-", .smoke = "-", .changed = "-", .note = "excluded by targets" });
    return rows.items;
}

fn cells(r: Row) [6][]const u8 {
    return .{ r.id, r.module, r.state, r.smoke, r.changed, r.note };
}

fn renderStatus(a: Allocator, rows: []const Row) Allocator.Error![]const u8 {
    const header = [_][]const u8{ "ID", "MODULE", "STATE", "SMOKE", "CHANGED", "NOTE" };
    var widths = [_]usize{ 2, 6, 5, 5, 7, 4 };
    for (rows) |r| {
        const cs = cells(r);
        for (cs, 0..) |cell, i| {
            const n = std.unicode.utf8CountCodepoints(cell) catch cell.len;
            if (n > widths[i]) widths[i] = n;
        }
    }
    var out: std.ArrayList(u8) = .empty;
    try writeRow(a, &out, header, widths);
    for (rows) |r| try writeRow(a, &out, cells(r), widths);
    return out.items;
}

fn writeRow(a: Allocator, out: *std.ArrayList(u8), row: [6][]const u8, widths: [6]usize) Allocator.Error!void {
    var line: std.ArrayList(u8) = .empty;
    for (row, 0..) |cell, i| {
        if (i > 0) try line.appendSlice(a, "  ");
        try line.appendSlice(a, cell);
        const n = std.unicode.utf8CountCodepoints(cell) catch cell.len;
        var pad = n;
        while (pad < widths[i]) : (pad += 1) try line.append(a, ' ');
    }
    try out.appendSlice(a, std.mem.trimEnd(u8, line.items, " "));
    try out.append(a, '\n');
}

fn plan(c: *Ctx, st: Stack) Allocator.Error![]const u8 {
    const installed = try present(c, try joinPath(c.a, st.prefix, ".stack/installed"));
    var out: std.ArrayList(u8) = .empty;
    try out.print(c.a, "prefix: {s}\n", .{st.prefix});
    try out.print(c.a, "installs: {s}\n", .{if (st.serial) "one at a time" else "concurrent where needs allow"});
    var step: usize = 0;
    for (st.entries) |e| {
        const have = hashesOf(installed, e.id);
        if (contains(have, e.hash)) continue;
        step += 1;
        const why = if (have.len == 0) "new" else "changed (recipe, options or a needed entry)";
        const needs = if (e.needs.len > 0) try std.fmt.allocPrint(c.a, " after {s}", .{try std.mem.join(c.a, ", ", e.needs)}) else "";
        try out.print(c.a, "{d: >3}  build  {s}  {s}  [{s}]{s}\n", .{ step, e.id, e.module, why, needs });
    }
    const verified = try present(c, try joinPath(c.a, st.prefix, ".stack/verified"));
    for (st.entries) |e| {
        if (e.smoke != null and !contains(hashesOf(verified, e.id), e.smoke_hash)) {
            step += 1;
            try out.print(c.a, "{d: >3}  smoke  {s}  {s}\n", .{ step, e.id, e.module });
        }
    }
    if (step == 0) try out.appendSlice(c.a, "nothing to do\n");
    return out.items;
}

fn report(c: *Ctx, st: Stack) Allocator.Error!Value {
    var o = newObject();
    try put(c.a, &o, "prefix", strValue(st.prefix));
    try put(c.a, &o, "serial", .{ .bool = st.serial });
    try put(c.a, &o, "lock_wait", .{ .integer = st.lock_wait });
    try put(c.a, &o, "skipped", try strsValue(c.a, st.skipped));
    var entries = List.init(c.a);
    for (st.entries) |e| {
        var eo = newObject();
        try put(c.a, &eo, "id", strValue(e.id));
        try put(c.a, &eo, "recipe", strValue(e.recipe));
        try put(c.a, &eo, "recipe_file", if (e.recipe_file) |rf| strValue(rf) else .null);
        try put(c.a, &eo, "module", strValue(e.module));
        try put(c.a, &eo, "robot", try strsValue(c.a, e.robot));
        try put(c.a, &eo, "robot_files", try strsValue(c.a, e.robot_files));
        try put(c.a, &eo, "eb_options", try strsValue(c.a, e.eb_options));
        try put(c.a, &eo, "needs", try strsValue(c.a, e.needs));
        try put(c.a, &eo, "smoke", if (e.smoke) |s| try smokeValue(c.a, s) else .null);
        try put(c.a, &eo, "targets", if (e.targets) |t| try strsValue(c.a, t) else .null);
        try put(c.a, &eo, "sources", try strsValue(c.a, e.sources));
        try put(c.a, &eo, "hash", strValue(e.hash));
        try put(c.a, &eo, "smoke_hash", strValue(e.smoke_hash));
        var pairs = List.init(c.a);
        var hashes = e.input_hashes.object.iterator();
        while (hashes.next()) |kv| {
            var pair = List.init(c.a);
            try pair.append(strValue(kv.key_ptr.*));
            try pair.append(kv.value_ptr.*);
            try pairs.append(.{ .array = pair });
        }
        try put(c.a, &eo, "input_hashes", .{ .array = pairs });
        try entries.append(eo);
    }
    try put(c.a, &o, "entries", .{ .array = entries });
    const rows = try statusRows(c, st);
    var status = newObject();
    try put(c.a, &status, "prefix", strValue(st.prefix));
    var status_rows = List.init(c.a);
    for (rows) |r| {
        var ro = newObject();
        try put(c.a, &ro, "id", strValue(r.id));
        try put(c.a, &ro, "module", strValue(r.module));
        try put(c.a, &ro, "state", strValue(r.state));
        try put(c.a, &ro, "smoke", strValue(r.smoke));
        try put(c.a, &ro, "recipe_changed", strValue(r.changed));
        try put(c.a, &ro, "note", strValue(r.note));
        try status_rows.append(ro);
    }
    try put(c.a, &status, "entries", .{ .array = status_rows });
    try put(c.a, &o, "status", status);
    try put(c.a, &o, "status_text", strValue(try renderStatus(c.a, rows)));
    try put(c.a, &o, "plan", strValue(try plan(c, st)));
    return o;
}

const marker = "\\ue000";
const marker_utf8 = "\xee\x80\x80";

fn hexDigit(c: u8) ?u8 {
    return switch (c) {
        '0'...'9' => c - '0',
        'a'...'f' => c - 'a' + 10,
        'A'...'F' => c - 'A' + 10,
        else => null,
    };
}

fn unicodeEscape(text: []const u8, i: usize) ?u16 {
    if (i + 6 > text.len) return null;
    if (text[i] != '\\' or text[i + 1] != 'u') return null;
    var v: u16 = 0;
    for (text[i + 2 .. i + 6]) |c| {
        const d = hexDigit(c) orelse return null;
        v = v * 16 + d;
    }
    return v;
}

fn markByte(a: Allocator, out: *std.ArrayList(u8), b: u8) Allocator.Error!void {
    try out.appendSlice(a, marker);
    try out.print(a, "{x:0>2}", .{b});
}

fn markSurrogates(a: Allocator, text: []const u8) Allocator.Error![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    var in_string = false;
    while (i < text.len) {
        const b = text[i];
        if (!in_string) {
            try out.append(a, b);
            if (b == '"') in_string = true;
            i += 1;
            continue;
        }
        if (b == '"') {
            try out.append(a, b);
            in_string = false;
            i += 1;
            continue;
        }
        if (b == '\\') {
            if (unicodeEscape(text, i)) |u| {
                if (u >= 0xd800 and u <= 0xdbff) {
                    try out.appendSlice(a, text[i .. i + 6]);
                    i += 6;
                    if (unicodeEscape(text, i)) |lo| {
                        if (lo >= 0xdc00 and lo <= 0xdfff) {
                            try out.appendSlice(a, text[i .. i + 6]);
                            i += 6;
                        }
                    }
                    continue;
                }
                if (u >= 0xdc80 and u <= 0xdcff) {
                    try markByte(a, &out, @intCast(u - 0xdc00));
                    i += 6;
                    continue;
                }
                if (u == 0xe000) {
                    try out.appendSlice(a, marker ++ marker);
                    i += 6;
                    continue;
                }
                try out.appendSlice(a, text[i .. i + 6]);
                i += 6;
                continue;
            }
            if (i + 1 < text.len) {
                try out.appendSlice(a, text[i .. i + 2]);
                i += 2;
            } else {
                try out.append(a, b);
                i += 1;
            }
            continue;
        }
        if (b >= 0x80) {
            if (utf8Len(text[i..])) |n| {
                if (n == 3 and b == 0xee and text[i + 1] == 0x80 and text[i + 2] == 0x80) {
                    try out.appendSlice(a, marker ++ marker);
                } else {
                    try out.appendSlice(a, text[i .. i + n]);
                }
                i += n;
            } else {
                try markByte(a, &out, b);
                i += 1;
            }
            continue;
        }
        try out.append(a, b);
        i += 1;
    }
    return out.items;
}

fn unmarkBytes(a: Allocator, s: []const u8) Allocator.Error![]const u8 {
    if (std.mem.indexOf(u8, s, marker_utf8) == null) return s;
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < s.len) {
        if (std.mem.startsWith(u8, s[i..], marker_utf8)) {
            const rest = s[i + 3 ..];
            if (std.mem.startsWith(u8, rest, marker_utf8)) {
                try out.appendSlice(a, marker_utf8);
                i += 6;
                continue;
            }
            if (rest.len >= 2) {
                const hi = hexDigit(rest[0]);
                const lo = hexDigit(rest[1]);
                if (hi != null and lo != null) {
                    try out.append(a, hi.? * 16 + lo.?);
                    i += 5;
                    continue;
                }
            }
        }
        try out.append(a, s[i]);
        i += 1;
    }
    return out.items;
}

fn unmarkValue(a: Allocator, v: *Value) Allocator.Error!void {
    switch (v.*) {
        .string => |s| v.* = .{ .string = try unmarkBytes(a, s) },
        .array => |arr| {
            for (arr.items) |*item| try unmarkValue(a, item);
        },
        .object => |o| {
            var rebuilt = newObject();
            var it = o.iterator();
            while (it.next()) |kv| {
                var item = kv.value_ptr.*;
                try unmarkValue(a, &item);
                try put(a, &rebuilt, try unmarkBytes(a, kv.key_ptr.*), item);
            }
            v.* = rebuilt;
        },
        else => {},
    }
}

pub fn main(init: std.process.Init) u8 {
    var arena_state = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    const a = arena_state.allocator();
    var c: Ctx = .{ .a = a, .io = init.io, .env = init.environ_map };
    const args = init.minimal.args.toSlice(a) catch return 1;
    if (args.len != 3 or !std.mem.eql(u8, args[1], "load")) {
        writeAll(2, "usage: stack load REQUEST\n");
        return 2;
    }
    const text = Io.Dir.cwd().readFileAlloc(init.io, args[2], a, .limited(16 << 20)) catch {
        writeAll(2, "stack: cannot read the request\n");
        return 1;
    };
    const marked = markSurrogates(a, text) catch {
        writeAll(2, "stack: out of memory\n");
        return 1;
    };
    var req = std.json.parseFromSliceLeaky(Value, a, marked, .{ .parse_numbers = false }) catch {
        writeAll(2, "stack: the request is not JSON\n");
        return 1;
    };
    unmarkValue(a, &req) catch {
        writeAll(2, "stack: out of memory\n");
        return 1;
    };
    const st = load(&c, req) catch |err| {
        if (err == error.Stack) {
            writeAll(2, c.err);
            writeAll(2, "\n");
        } else writeAll(2, "stack: out of memory\n");
        return 1;
    };
    const out = report(&c, st) catch return 1;
    var buf: std.ArrayList(u8) = .empty;
    pyJson(a, &buf, out) catch return 1;
    writeAll(1, buf.items);
    writeAll(1, "\n");
    return 0;
}

test "a matrix version becomes an entry" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: Ctx = .{ .a = a, .io = std.testing.io, .env = &env };
    const m = try std.json.parseFromSliceLeaky(Value, a, "[{\"name\":\"demo\",\"versions\":[\"1.0\"],\"toolchain\":\"SYSTEM\"}]", .{ .parse_numbers = false });
    const entries = try expandMatrix(&c, m);
    try std.testing.expectEqual(@as(usize, 1), entries.len);
    try std.testing.expectEqualStrings("demo-1.0", objGet(entries[0], "id").?.string);
    try std.testing.expectEqualStrings("demo-1.0.eb", objGet(entries[0], "recipe").?.string);
    try std.testing.expectEqualStrings("demo/1.0", objGet(entries[0], "module").?.string);
}

test "the identity JSON is Python's sorted dump" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const v = try std.json.parseFromSliceLeaky(Value, a, "{\"b\":[1,\"x y\"],\"a\":true}", .{ .parse_numbers = false });
    var out: std.ArrayList(u8) = .empty;
    try pyJson(a, &out, v);
    try std.testing.expectEqualStrings("{\"a\": true, \"b\": [1, \"x y\"]}", out.items);

    var del = newObject();
    try put(a, &del, "b", try strsValue(a, &.{"x\x7f y"}));
    try put(a, &del, "a", strValue("\x7f"));
    out.clearRetainingCapacity();
    try pyJson(a, &out, del);
    try std.testing.expectEqualStrings("{\"a\": \"\\u007f\", \"b\": [\"x\\u007f y\"]}", out.items);

    var probe = newObject();
    try put(a, &probe, "\xf0\x9f\x98\x80", strValue("emo"));
    try put(a, &probe, "\xff", strValue("bad"));
    out.clearRetainingCapacity();
    try pyJson(a, &out, probe);
    try std.testing.expectEqualStrings("{\"\\udcff\": \"bad\", \"\\ud83d\\ude00\": \"emo\"}", out.items);
}

test "fnmatch patterns match a target" {
    try std.testing.expect(fnmatch("x86_64/*", "x86_64/amd/zen2"));
    try std.testing.expect(fnmatch("a?c", "abc"));
    try std.testing.expect(fnmatch("[a-c]x", "bx"));
    try std.testing.expect(!fnmatch("[!a-c]x", "bx"));
    try std.testing.expect(!fnmatch("a*", "b"));
}

test "needs come before the entry that needs them" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: Ctx = .{ .a = a, .io = std.testing.io, .env = &env };
    var entries = [_]Entry{
        .{ .id = "b", .recipe = "b.eb", .recipe_file = null, .module = "b/1", .robot = &.{}, .robot_files = &.{}, .eb_options = &.{}, .needs = &.{"a"}, .smoke = null, .targets = null, .sources = &.{} },
        .{ .id = "a", .recipe = "a.eb", .recipe_file = null, .module = "a/1", .robot = &.{}, .robot_files = &.{}, .eb_options = &.{}, .needs = &.{}, .smoke = null, .targets = null, .sources = &.{} },
    };
    const ordered = try order(&c, &entries);
    try std.testing.expectEqualStrings("a", ordered[0].id);
    try std.testing.expectEqualStrings("b", ordered[1].id);
}

test "a cycle names its members" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var env = std.process.Environ.Map.init(a);
    var c: Ctx = .{ .a = a, .io = std.testing.io, .env = &env };
    var entries = [_]Entry{
        .{ .id = "a", .recipe = "a.eb", .recipe_file = null, .module = "a/1", .robot = &.{}, .robot_files = &.{}, .eb_options = &.{}, .needs = &.{"b"}, .smoke = null, .targets = null, .sources = &.{} },
        .{ .id = "b", .recipe = "b.eb", .recipe_file = null, .module = "b/1", .robot = &.{}, .robot_files = &.{}, .eb_options = &.{}, .needs = &.{"a"}, .smoke = null, .targets = null, .sources = &.{} },
    };
    try std.testing.expectError(error.Stack, order(&c, &entries));
    try std.testing.expectEqualStrings("stack entry a: needs form a cycle: a -> b -> a", c.err);
}

test "a non-UTF-8 byte is a surrogate escape" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var out: std.ArrayList(u8) = .empty;
    try pyString(a, &out, "a\xffb\xc0");
    try std.testing.expectEqualStrings("\"a\\udcffb\\udcc0\"", out.items);
    const marked = try markSurrogates(a, "{\"p\": \"a\\udcffb\\udcc0\"}");
    var v = try std.json.parseFromSliceLeaky(Value, a, marked, .{ .parse_numbers = false });
    try unmarkValue(a, &v);
    try std.testing.expectEqualStrings("a\xffb\xc0", objGet(v, "p").?.string);
}

test "a leading double slash stays in a files key" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("//tmp/a/b.eb", try posix(a, "//tmp/a/b.eb"));
    try std.testing.expectEqualStrings("/tmp/a/b.eb", try posix(a, "///tmp/a//./b.eb/"));
    try std.testing.expectEqualStrings("a/../b", try posix(a, "a//.././b/"));
    try std.testing.expectEqualStrings("//", try posix(a, "//"));
    try std.testing.expectEqualStrings("/", try posix(a, "///"));
}

test "a robot file is kept by its suffix" {
    try std.testing.expectEqualStrings("", robotSuffix("dir/.eb"));
    try std.testing.expectEqualStrings("", robotSuffix("dir/.patch"));
    try std.testing.expectEqualStrings(".eb", robotSuffix("dir/a.eb"));
    try std.testing.expectEqualStrings(".eb", robotSuffix("dir/.hidden.eb"));
    try std.testing.expectEqualStrings("", robotSuffix("dir/a."));
}

test "expect_regex follows Python re.compile" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expect(try pyre.problem(a, "(?:Hello)") == null);
    try std.testing.expect(try pyre.problem(a, "(?i)Hello") == null);
    try std.testing.expect(try pyre.problem(a, "(?P<name>Hello)") == null);
    try std.testing.expect(try pyre.problem(a, "(?=Hello)") == null);
    try std.testing.expectEqualStrings("nothing to repeat at position 0", (try pyre.problem(a, "*")).?);
    try std.testing.expectEqualStrings("invalid group reference 1 at position 1", (try pyre.problem(a, "\\1")).?);
    try std.testing.expect(try pyre.problem(a, "\\\\1") == null);
    try std.testing.expectEqualStrings("missing >, unterminated name at position 4", (try pyre.problem(a, "(?P<name")).?);
    try std.testing.expectEqualStrings("bad character in group name '1a' at position 4", (try pyre.problem(a, "(?P<1a>a)")).?);
    try std.testing.expect(try pyre.problem(a, "(?t)a") == null);
    try std.testing.expectEqualStrings("internal: unsupported template operator MAX_REPEAT", (try pyre.problem(a, "(?t)a*")).?);
    try std.testing.expectEqualStrings("internal: unsupported template operator MIN_REPEAT", (try pyre.problem(a, "(?t)a*?")).?);
    try std.testing.expectEqualStrings("internal: unsupported template operator POSSESSIVE_REPEAT", (try pyre.problem(a, "(?t)a*+")).?);
    try std.testing.expectEqualStrings("look-behind requires fixed-width pattern", (try pyre.problem(a, "(?t)(?<=a*)")).?);
    try std.testing.expectEqualStrings("internal: unsupported template operator MAX_REPEAT", (try pyre.problem(a, "(?t)(?<=a{0})")).?);
    try std.testing.expectEqualStrings("internal: unsupported template operator MIN_REPEAT", (try pyre.problem(a, "(?t)(?=a*?)(?<=b*)")).?);
}

test "fnmatch steps one code point" {
    try std.testing.expect(fnmatch("?", "\xc3\xa9"));
    try std.testing.expect(fnmatch("[\xc3\xa9]", "\xc3\xa9"));
    try std.testing.expect(!fnmatch("[a-z]", "\xc3\xa9"));
}

test "sha256File hashes a stack input in chunks" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const io = std.testing.io;
    var env = std.process.Environ.Map.init(a);
    var c: Ctx = .{ .a = a, .io = io, .env = &env };
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const cwd = try std.process.currentPathAlloc(io, a);
    const empty_path = try std.fmt.allocPrint(a, "{s}/.zig-cache/tmp/{s}/empty", .{ cwd, &tmp.sub_path });
    try tmp.dir.writeFile(io, .{ .sub_path = "empty", .data = "" });
    try std.testing.expectEqualStrings("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", try sha256File(&c, empty_path));
    var body: [70 * 1024]u8 = undefined;
    for (&body, 0..) |*byte, i| byte.* = @intCast(i & 0xff);
    try tmp.dir.writeFile(io, .{ .sub_path = "wide.bin", .data = &body });
    const wide_path = try std.fmt.allocPrint(a, "{s}/.zig-cache/tmp/{s}/wide.bin", .{ cwd, &tmp.sub_path });
    try std.testing.expectEqualStrings("7eef8781c29227527dcb70af4df77b29e23ca318775a4562e91eb19b793c500b", try sha256File(&c, wide_path));
    const slashed = try std.fmt.allocPrint(a, "{s}/", .{wide_path});
    try std.testing.expect(try isFile(&c, slashed));
    try std.testing.expectEqualStrings("7eef8781c29227527dcb70af4df77b29e23ca318775a4562e91eb19b793c500b", try sha256File(&c, slashed));
    const dotted = try std.fmt.allocPrint(a, "{s}/.", .{wide_path});
    try std.testing.expect(try isFile(&c, dotted));
    try std.testing.expectEqualStrings("7eef8781c29227527dcb70af4df77b29e23ca318775a4562e91eb19b793c500b", try sha256File(&c, dotted));
    const absent = try std.fmt.allocPrint(a, "{s}/.zig-cache/tmp/{s}/absent", .{ cwd, &tmp.sub_path });
    try std.testing.expectError(error.Stack, sha256File(&c, absent));
    try std.testing.expectEqualStrings(try std.fmt.allocPrint(a, "Required stack input does not exist: {s}", .{absent}), c.err);
    try tmp.dir.createDir(io, "subdir", .default_dir);
    const dir_path = try std.fmt.allocPrint(a, "{s}/.zig-cache/tmp/{s}/subdir", .{ cwd, &tmp.sub_path });
    try std.testing.expectError(error.Stack, sha256File(&c, dir_path));
    try std.testing.expectEqualStrings(try std.fmt.allocPrint(a, "Required stack input does not exist: {s}", .{dir_path}), c.err);
    if (linux.geteuid() != 0) {
        try tmp.dir.setFilePermissions(io, "wide.bin", @fromBackingInt(@intCast(0)), .{});
        try std.testing.expectError(error.Stack, sha256File(&c, wide_path));
        try std.testing.expectEqualStrings(try std.fmt.allocPrint(a, "Cannot read required stack input {s}: permission denied", .{wide_path}), c.err);
        try tmp.dir.setFilePermissions(io, "wide.bin", .default_file, .{});
    }
}

test "emitted input_hashes pairs keep insertion order" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const io = std.testing.io;
    var env = std.process.Environ.Map.init(a);
    var c: Ctx = .{ .a = a, .io = io, .env = &env };
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const cwd = try std.process.currentPathAlloc(io, a);
    const root = try std.fmt.allocPrint(a, "{s}/.zig-cache/tmp/{s}", .{ cwd, &tmp.sub_path });
    try tmp.dir.createDir(io, "robot", .default_dir);
    try tmp.dir.createDir(io, "sources", .default_dir);
    try tmp.dir.writeFile(io, .{ .sub_path = "robot/workflow-hello-1.0.eb", .data = "recipe" });
    try tmp.dir.writeFile(io, .{ .sub_path = "robot/a-fix.patch", .data = "patch" });
    try tmp.dir.writeFile(io, .{ .sub_path = "sources/b.tar.gz", .data = "source" });
    try tmp.dir.writeFile(io, .{ .sub_path = "0-allow", .data = "allow" });
    const recipe = try std.fmt.allocPrint(a, "{s}/robot/workflow-hello-1.0.eb", .{root});
    const patch = try std.fmt.allocPrint(a, "{s}/robot/a-fix.patch", .{root});
    const source = try std.fmt.allocPrint(a, "{s}/sources/b.tar.gz", .{root});
    const allow = try std.fmt.allocPrint(a, "{s}/0-allow", .{root});
    const request = try std.fmt.allocPrint(a, "{{\"stack\":{{\"prefix\":\"{s}/prefix\",\"robot_paths\":[\"{s}/robot\"],\"entries\":[{{\"id\":\"hello\",\"recipe\":\"{s}\",\"module\":\"workflow-hello/1.0\",\"sources\":[\"{s}\"]}}]}},\"target\":\"x86_64/generic\",\"source_dir\":\"{s}/sources\",\"audit_allow\":\"{s}\"}}", .{ root, root, recipe, source, root, allow });
    const req = try std.json.parseFromSliceLeaky(Value, a, request, .{ .parse_numbers = false });
    const st = try load(&c, req);
    try std.testing.expectEqual(@as(usize, 1), st.entries.len);
    const stored = st.entries[0].input_hashes.object.keys();
    const expected = [_][]const u8{ recipe, patch, source, allow };
    try std.testing.expectEqual(expected.len, stored.len);
    for (expected, stored) |want, got| try std.testing.expectEqualStrings(want, got);

    const out = try report(&c, st);
    var buf: std.ArrayList(u8) = .empty;
    try pyJson(a, &buf, out);
    const emitted = try std.json.parseFromSliceLeaky(Value, a, buf.items, .{ .parse_numbers = false });
    const entry = objGet(emitted, "entries").?.array.items[0];
    const pairs = objGet(entry, "input_hashes").?;
    try std.testing.expect(pairs == .array);
    try std.testing.expectEqual(expected.len, pairs.array.items.len);
    const digests = [_][]const u8{
        try hexDigest(a, "recipe"),
        try hexDigest(a, "patch"),
        try hexDigest(a, "source"),
        try hexDigest(a, "allow"),
    };
    for (expected, digests, pairs.array.items) |want, digest, pair| {
        try std.testing.expect(pair == .array);
        try std.testing.expectEqual(@as(usize, 2), pair.array.items.len);
        try std.testing.expectEqualStrings(want, pair.array.items[0].string);
        try std.testing.expectEqualStrings(digest, pair.array.items[1].string);
    }

    var identity = newObject();
    try put(a, &identity, "recipe", strValue("recipe"));
    try put(a, &identity, "a-fix", strValue("patch"));
    buf.clearRetainingCapacity();
    try pyJson(a, &buf, identity);
    try std.testing.expectEqualStrings("{\"a-fix\": \"patch\", \"recipe\": \"recipe\"}", buf.items);
}
