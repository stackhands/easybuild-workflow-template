//! The listing writes no status file.
//! Python `$` matches before a final newline, so scripts/stack.py reads `id.<hash>` with a trailing newline as a sentinel.
//! This listing refuses any newline in a sentinel name.

const std = @import("std");

const Io = std.Io;

// main stops the reader at this length, and execute refuses it, so the bytes are not stored.
const max_document_bytes: usize = 1_000_000;

pub const Sentinel = struct {
    id: []const u8,
    hash: []const u8,
};

pub const Member = struct {
    id: []const u8,
    module: []const u8,
    install: []const u8,
    // Omitted in the document when the entry has no smoke check.
    smoke: ?[]const u8 = null,
};

const Document = struct {
    members: []const Member,
};

pub const Output = struct {
    stdout: []u8,
    stderr: []u8,
    status: u8,
};

const usage = "stack-unverified: usage: stack-unverified --installed DIR --verified DIR < document.json\n";

pub fn main(init: std.process.Init) u8 {
    const gpa = init.arena.allocator();
    const io = init.io;
    var args_it = init.minimal.args.iterate();
    var args: std.ArrayList([]const u8) = .empty;
    while (args_it.next()) |arg| {
        args.append(gpa, arg) catch return 1;
    }
    var input_buffer: [4096]u8 = undefined;
    var input = Io.File.stdin().readerStreaming(io, &input_buffer);
    const body = input.interface.allocRemaining(gpa, .limited(max_document_bytes)) catch |err| {
        const stderr = Io.File.stderr();
        if (err == error.StreamTooLong) {
            stderr.writeStreamingAll(io, too_long) catch {};
        } else {
            stderr.writeStreamingAll(io, "stack-unverified: could not read the document.\n") catch {};
        }
        return 1;
    };
    const out = execute(gpa, io, args.items, body) catch return 1;
    Io.File.stdout().writeStreamingAll(io, out.stdout) catch return 1;
    Io.File.stderr().writeStreamingAll(io, out.stderr) catch return 1;
    return out.status;
}

const Ref = struct {
    id: []const u8,
    hash: []const u8,
};

pub fn listUnverified(gpa: std.mem.Allocator, members: []const Member, installed: []const Sentinel, verified: []const Sentinel) std.mem.Allocator.Error![]Member {
    const installed_index = try indexSentinels(gpa, installed);
    defer gpa.free(installed_index);
    const verified_index = try indexSentinels(gpa, verified);
    defer gpa.free(verified_index);

    var out: std.ArrayList(Member) = .empty;
    errdefer out.deinit(gpa);
    for (members) |member| {
        if (listed(member, installed_index, verified_index)) try out.append(gpa, member);
    }
    return try out.toOwnedSlice(gpa);
}

fn indexSentinels(gpa: std.mem.Allocator, items: []const Sentinel) std.mem.Allocator.Error![]Ref {
    const refs = try gpa.alloc(Ref, items.len);
    for (items, refs) |item, *ref| ref.* = .{ .id = item.id, .hash = item.hash };
    std.mem.sort(Ref, refs, {}, refLess);
    return refs;
}

fn refLess(_: void, a: Ref, b: Ref) bool {
    const id_order = std.mem.order(u8, a.id, b.id);
    if (id_order == .lt) return true;
    if (id_order == .gt) return false;
    return std.mem.order(u8, a.hash, b.hash) == .lt;
}

fn contains(items: []const Ref, id: []const u8, hash: []const u8) bool {
    var low: usize = 0;
    var high: usize = items.len;
    while (low < high) {
        const mid = low + (high - low) / 2;
        const id_order = std.mem.order(u8, items[mid].id, id);
        if (id_order == .lt) {
            low = mid + 1;
            continue;
        }
        if (id_order == .gt) {
            high = mid;
            continue;
        }
        const hash_order = std.mem.order(u8, items[mid].hash, hash);
        if (hash_order == .lt) {
            low = mid + 1;
        } else if (hash_order == .gt) {
            high = mid;
        } else return true;
    }
    return false;
}

pub fn render(gpa: std.mem.Allocator, members: []const Member) std.mem.Allocator.Error![]u8 {
    var id_width: usize = "ID".len;
    for (members) |member| id_width = @max(id_width, member.id.len);
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(gpa);
    try writeRow(gpa, &out, "ID", "MODULE", id_width);
    for (members) |member| try writeRow(gpa, &out, member.id, member.module, id_width);
    return try out.toOwnedSlice(gpa);
}

pub fn execute(gpa: std.mem.Allocator, io: Io, args: []const []const u8, stdin_bytes: []const u8) !Output {
    const paths = parseArgs(args) catch {
        return output(gpa, 1, "", usage);
    };
    if (stdin_bytes.len >= max_document_bytes) {
        return output(gpa, 1, "", too_long);
    }
    const members = parseDocument(gpa, stdin_bytes) catch |err| {
        return ownedError(gpa, try explain(gpa, err));
    };
    defer freeMembers(gpa, members);
    const installed = collectSentinels(gpa, io, paths.installed) catch |err| {
        return ownedError(gpa, try std.fmt.allocPrint(gpa, "stack-unverified: {s}: {s}\n", .{ paths.installed, @errorName(err) }));
    };
    defer freeSentinels(gpa, installed);
    const verified = collectSentinels(gpa, io, paths.verified) catch |err| {
        return ownedError(gpa, try std.fmt.allocPrint(gpa, "stack-unverified: {s}: {s}\n", .{ paths.verified, @errorName(err) }));
    };
    defer freeSentinels(gpa, verified);
    const rows = try listUnverified(gpa, members, installed, verified);
    defer gpa.free(rows);
    const text = try render(gpa, rows);
    errdefer gpa.free(text);
    return .{
        .status = 0,
        .stdout = text,
        .stderr = try gpa.dupe(u8, ""),
    };
}

fn ownedError(gpa: std.mem.Allocator, stderr: []u8) !Output {
    errdefer gpa.free(stderr);
    return .{
        .status = 1,
        .stdout = try gpa.dupe(u8, ""),
        .stderr = stderr,
    };
}

fn listed(member: Member, installed: []const Ref, verified: []const Ref) bool {
    const smoke = member.smoke orelse return false;
    if (!contains(installed, member.id, member.install)) return false;
    return !contains(verified, member.id, smoke);
}

fn hasSentinel(items: []const Sentinel, id: []const u8, hash: []const u8) bool {
    for (items) |item| {
        if (std.mem.eql(u8, item.id, id) and std.mem.eql(u8, item.hash, hash)) return true;
    }
    return false;
}

// An id may contain dots, so the hash is the 16 digits after the last dot.
// scripts/stack.py `_present` uses `^(?P<id>.+)\.(?P<hash>[0-9a-f]{16})$`.
// Python `$` also matches before a final newline, so scripts/stack.py reads `id.<hash>\n` as a sentinel.
// Any newline in the name is refused here, so such a file is not a sentinel for this listing.
fn parseSentinel(name: []const u8) ?Sentinel {
    if (std.mem.indexOfScalar(u8, name, '\n') != null) return null;
    if (name.len < 18 or name[name.len - 17] != '.') return null;
    const hash = name[name.len - 16 ..];
    const id = name[0 .. name.len - 17];
    if (id.len == 0 or !isHash(hash)) return null;
    return .{ .id = id, .hash = hash };
}

// scripts/stack.py stores sha256().hexdigest()[:16], which is lowercase.
fn isHash(text: []const u8) bool {
    if (text.len != 16) return false;
    for (text) |c| {
        if (!std.ascii.isHex(c) or std.ascii.isUpper(c)) return false;
    }
    return true;
}

// A newline in id or module would split one member across two rows.
fn oneLine(text: []const u8) bool {
    if (text.len == 0) return false;
    return std.mem.indexOfAny(u8, text, "\n\r") == null;
}

const Paths = struct {
    installed: []const u8,
    verified: []const u8,
};

fn parseArgs(args: []const []const u8) !Paths {
    var installed: ?[]const u8 = null;
    var verified: ?[]const u8 = null;
    var index: usize = 1;
    while (index < args.len) : (index += 1) {
        const arg = args[index];
        if (std.mem.eql(u8, arg, "--installed")) {
            if (installed != null) return error.Usage;
            index += 1;
            if (index >= args.len) return error.Usage;
            installed = args[index];
        } else if (std.mem.eql(u8, arg, "--verified")) {
            if (verified != null) return error.Usage;
            index += 1;
            if (index >= args.len) return error.Usage;
            verified = args[index];
        } else return error.Usage;
    }
    return .{
        .installed = installed orelse return error.Usage,
        .verified = verified orelse return error.Usage,
    };
}

fn parseDocument(gpa: std.mem.Allocator, bytes: []const u8) ![]Member {
    const parsed = std.json.parseFromSlice(Document, gpa, bytes, .{}) catch return error.InvalidDocument;
    defer parsed.deinit();
    var out: std.ArrayList(Member) = .empty;
    errdefer {
        for (out.items) |member| freeMember(gpa, member);
        out.deinit(gpa);
    }
    for (parsed.value.members) |member| {
        if (!oneLine(member.id) or !oneLine(member.module)) return error.BadField;
        if (!isHash(member.install)) return error.InvalidHash;
        if (member.smoke) |smoke| {
            if (!isHash(smoke)) return error.InvalidHash;
        }
        const id = try gpa.dupe(u8, member.id);
        errdefer gpa.free(id);
        const module = try gpa.dupe(u8, member.module);
        errdefer gpa.free(module);
        const install = try gpa.dupe(u8, member.install);
        errdefer gpa.free(install);
        const smoke = if (member.smoke) |value| try gpa.dupe(u8, value) else null;
        errdefer if (smoke) |value| gpa.free(value);
        try out.append(gpa, .{ .id = id, .module = module, .install = install, .smoke = smoke });
    }
    return try out.toOwnedSlice(gpa);
}

fn explain(gpa: std.mem.Allocator, err: anyerror) ![]u8 {
    const text = switch (err) {
        error.InvalidHash => "stack-unverified: a hash must be 16 lowercase hex digits.\n",
        error.BadField => "stack-unverified: id and module must be a non-empty single line.\n",
        else => "stack-unverified: the document is not the members JSON.\n",
    };
    return gpa.dupe(u8, text);
}

fn collectSentinels(gpa: std.mem.Allocator, io: Io, path: []const u8) ![]Sentinel {
    var dir = Io.Dir.cwd().openDir(io, path, .{ .iterate = true }) catch |err| switch (err) {
        // A prefix with no installs has no sentinel directory.
        // scripts/stack.py treats that as empty.
        error.FileNotFound => return try gpa.alloc(Sentinel, 0),
        else => return err,
    };
    defer dir.close(io);
    var it = dir.iterate();
    var out: std.ArrayList(Sentinel) = .empty;
    errdefer {
        for (out.items) |item| {
            gpa.free(item.id);
            gpa.free(item.hash);
        }
        out.deinit(gpa);
    }
    while (try it.next(io)) |entry| {
        const parsed = parseSentinel(entry.name) orelse continue;
        try appendSentinel(gpa, &out, parsed);
    }
    return try out.toOwnedSlice(gpa);
}

fn appendSentinel(gpa: std.mem.Allocator, out: *std.ArrayList(Sentinel), parsed: Sentinel) !void {
    const id = try gpa.dupe(u8, parsed.id);
    errdefer gpa.free(id);
    const hash = try gpa.dupe(u8, parsed.hash);
    errdefer gpa.free(hash);
    try out.append(gpa, .{ .id = id, .hash = hash });
}

fn writeRow(gpa: std.mem.Allocator, out: *std.ArrayList(u8), id: []const u8, module: []const u8, id_width: usize) !void {
    try out.appendSlice(gpa, id);
    if (id.len < id_width) try out.appendNTimes(gpa, ' ', id_width - id.len);
    try out.appendSlice(gpa, "  ");
    try out.appendSlice(gpa, module);
    try out.append(gpa, '\n');
}

fn output(gpa: std.mem.Allocator, status: u8, stdout: []const u8, stderr: []const u8) !Output {
    return .{
        .status = status,
        .stdout = try gpa.dupe(u8, stdout),
        .stderr = try gpa.dupe(u8, stderr),
    };
}

fn freeMember(gpa: std.mem.Allocator, member: Member) void {
    gpa.free(member.id);
    gpa.free(member.module);
    gpa.free(member.install);
    if (member.smoke) |smoke| gpa.free(smoke);
}

fn freeMembers(gpa: std.mem.Allocator, members: []Member) void {
    for (members) |member| freeMember(gpa, member);
    gpa.free(members);
}

fn freeSentinels(gpa: std.mem.Allocator, items: []Sentinel) void {
    for (items) |item| {
        gpa.free(item.id);
        gpa.free(item.hash);
    }
    gpa.free(items);
}

const too_long = "stack-unverified: the document is too long.\n";

const hash_a = "aaaaaaaaaaaaaaaa";
const hash_b = "bbbbbbbbbbbbbbbb";
const hash_c = "cccccccccccccccc";

test "a sentinel name is an id, a dot, and 16 lowercase hex digits" {
    const parsed = parseSentinel("workflow-hello-1.1." ++ hash_a).?;
    try std.testing.expectEqualStrings("workflow-hello-1.1", parsed.id);
    try std.testing.expectEqualStrings(hash_a, parsed.hash);
    try std.testing.expect(parseSentinel(hash_a) == null);
    try std.testing.expect(parseSentinel("." ++ hash_a) == null);
    try std.testing.expect(parseSentinel("id." ++ "AAAAAAAAAAAAAAA") == null);
    try std.testing.expect(parseSentinel("id." ++ "AAAAAAAAAAAAAAAa") == null);
    try std.testing.expect(parseSentinel("notes.txt") == null);
    try std.testing.expect(parseSentinel("id\n." ++ hash_a) == null);
    try std.testing.expect(parseSentinel("id." ++ hash_a ++ "\n") == null);
    const embedded = parseSentinel("foo." ++ hash_a ++ "." ++ hash_b).?;
    try std.testing.expectEqualStrings("foo." ++ hash_a, embedded.id);
    try std.testing.expectEqualStrings(hash_b, embedded.hash);
}

test "every listed member is installed and unverified for the current recipe" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "alpha", .module = "Alpha/1", .install = hash_a, .smoke = hash_b },
        .{ .id = "beta", .module = "Beta/1", .install = hash_a, .smoke = hash_b },
        .{ .id = "gamma", .module = "Gamma/1", .install = hash_a, .smoke = null },
        .{ .id = "delta", .module = "Delta/1", .install = hash_c, .smoke = hash_b },
        .{ .id = "mu", .module = "Mu/1", .install = hash_a, .smoke = hash_b },
    };
    const installed = [_]Sentinel{
        .{ .id = "alpha", .hash = hash_a },
        .{ .id = "beta", .hash = hash_a },
        .{ .id = "gamma", .hash = hash_a },
        .{ .id = "delta", .hash = hash_a },
        .{ .id = "mu", .hash = hash_a },
    };
    const verified = [_]Sentinel{
        .{ .id = "beta", .hash = hash_b },
    };
    const rows = try listUnverified(gpa, &members, &installed, &verified);
    defer gpa.free(rows);
    try std.testing.expectEqual(@as(usize, 2), rows.len);
    try std.testing.expectEqualStrings("alpha", rows[0].id);
    try std.testing.expectEqualStrings("mu", rows[1].id);
    for (rows) |row| {
        try std.testing.expect(hasSentinel(&installed, row.id, row.install));
        try std.testing.expect(row.smoke != null);
        try std.testing.expect(!hasSentinel(&verified, row.id, row.smoke.?));
    }
    const text = try render(gpa, rows);
    defer gpa.free(text);
    try std.testing.expectEqualStrings("ID     MODULE\nalpha  Alpha/1\nmu     Mu/1\n", text);
}

test "an older smoke sentinel is not the current check" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "alpha", .module = "Alpha/1", .install = hash_a, .smoke = hash_b },
        .{ .id = "beta", .module = "Beta/1", .install = hash_a, .smoke = hash_b },
        .{ .id = "gamma", .module = "Gamma/1", .install = hash_c, .smoke = hash_b },
    };
    const installed = [_]Sentinel{
        .{ .id = "alpha", .hash = hash_a },
        .{ .id = "beta", .hash = hash_a },
        .{ .id = "gamma", .hash = hash_a },
    };
    const verified = [_]Sentinel{
        .{ .id = "alpha", .hash = hash_c },
        .{ .id = "beta", .hash = hash_b },
    };
    const rows = try listUnverified(gpa, &members, &installed, &verified);
    defer gpa.free(rows);
    try std.testing.expectEqual(@as(usize, 1), rows.len);
    try std.testing.expectEqualStrings("alpha", rows[0].id);
}

test "manifest order survives a reversed sentinel list" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "mu", .module = "Mu/1", .install = hash_a, .smoke = hash_b },
        .{ .id = "alpha", .module = "Alpha/1", .install = hash_a, .smoke = hash_b },
    };
    const installed = [_]Sentinel{
        .{ .id = "alpha", .hash = hash_a },
        .{ .id = "mu", .hash = hash_a },
    };
    const rows = try listUnverified(gpa, &members, &installed, &.{});
    defer gpa.free(rows);
    try std.testing.expectEqual(@as(usize, 2), rows.len);
    try std.testing.expectEqualStrings("mu", rows[0].id);
    try std.testing.expectEqualStrings("alpha", rows[1].id);
}

test "an empty listing is the header" {
    const gpa = std.testing.allocator;
    const text = try render(gpa, &.{});
    defer gpa.free(text);
    try std.testing.expectEqualStrings("ID  MODULE\n", text);
}

test "the listing writes nothing" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true, .access_sub_paths = true });
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, "installed");
    try tmp.dir.createDirPath(io, "verified");
    var installed_dir = try tmp.dir.openDir(io, "installed", .{ .access_sub_paths = true });
    defer installed_dir.close(io);
    var verified_dir = try tmp.dir.openDir(io, "verified", .{ .access_sub_paths = true });
    defer verified_dir.close(io);
    try installed_dir.writeFile(io, .{ .sub_path = "alpha." ++ hash_a, .data = "prefix\n" });
    try installed_dir.writeFile(io, .{ .sub_path = "beta." ++ hash_a, .data = "prefix\n" });
    try installed_dir.writeFile(io, .{ .sub_path = "gamma." ++ hash_a, .data = "prefix\n" });
    try installed_dir.writeFile(io, .{ .sub_path = "delta." ++ hash_a, .data = "prefix\n" });
    try installed_dir.writeFile(io, .{ .sub_path = "notes.txt", .data = "keep\n" });
    try verified_dir.writeFile(io, .{ .sub_path = "beta." ++ hash_b, .data = "ok\n" });

    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path_len = try tmp.dir.realPath(io, &path_buf);
    const root = path_buf[0..path_len];
    const installed_path = try std.fmt.allocPrint(gpa, "{s}/installed", .{root});
    defer gpa.free(installed_path);
    const verified_path = try std.fmt.allocPrint(gpa, "{s}/verified", .{root});
    defer gpa.free(verified_path);

    const before_installed = try filesOf(gpa, io, tmp.dir, "installed");
    defer freeFiles(gpa, before_installed);
    const before_verified = try filesOf(gpa, io, tmp.dir, "verified");
    defer freeFiles(gpa, before_verified);

    const document =
        \\{"members":[
        \\{"id":"alpha","module":"Alpha/1","install":"aaaaaaaaaaaaaaaa","smoke":"bbbbbbbbbbbbbbbb"},
        \\{"id":"beta","module":"Beta/1","install":"aaaaaaaaaaaaaaaa","smoke":"bbbbbbbbbbbbbbbb"},
        \\{"id":"gamma","module":"Gamma/1","install":"aaaaaaaaaaaaaaaa"},
        \\{"id":"delta","module":"Delta/1","install":"cccccccccccccccc","smoke":"bbbbbbbbbbbbbbbb"},
        \\{"id":"mu","module":"Mu/1","install":"aaaaaaaaaaaaaaaa","smoke":"bbbbbbbbbbbbbbbb"}
        \\]}
    ;
    const args = [_][]const u8{ "stack-unverified", "--verified", verified_path, "--installed", installed_path };
    const ran = try execute(gpa, io, &args, document);
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 0), ran.status);
    try std.testing.expectEqualStrings("", ran.stderr);
    try std.testing.expectEqualStrings("ID     MODULE\nalpha  Alpha/1\n", ran.stdout);

    const after_installed = try filesOf(gpa, io, tmp.dir, "installed");
    defer freeFiles(gpa, after_installed);
    const after_verified = try filesOf(gpa, io, tmp.dir, "verified");
    defer freeFiles(gpa, after_verified);
    try expectSameFiles(before_installed, after_installed);
    try expectSameFiles(before_verified, after_verified);
    try expectAbsent(io, tmp.dir, "status.json");
    try expectAbsent(io, tmp.dir, "status.txt");
}

test "a directory whose name is a sentinel counts" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true, .access_sub_paths = true });
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, "installed/alpha." ++ hash_a);
    try tmp.dir.createDirPath(io, "verified");
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path_len = try tmp.dir.realPath(io, &path_buf);
    const root = path_buf[0..path_len];
    const installed_path = try std.fmt.allocPrint(gpa, "{s}/installed", .{root});
    defer gpa.free(installed_path);
    const verified_path = try std.fmt.allocPrint(gpa, "{s}/verified", .{root});
    defer gpa.free(verified_path);
    const document = "{\"members\":[{\"id\":\"alpha\",\"module\":\"Alpha/1\",\"install\":\"" ++ hash_a ++ "\",\"smoke\":\"" ++ hash_b ++ "\"}]}";
    const ran = try execute(gpa, io, &.{ "stack-unverified", "--installed", installed_path, "--verified", verified_path }, document);
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 0), ran.status);
    try std.testing.expectEqualStrings("ID     MODULE\nalpha  Alpha/1\n", ran.stdout);
}

test "a document of 1000000 bytes is refused" {
    const gpa = std.testing.allocator;
    const body = try gpa.alloc(u8, max_document_bytes);
    defer gpa.free(body);
    @memset(body, '{');
    const ran = try execute(gpa, std.testing.io, &.{ "stack-unverified", "--installed", "installed", "--verified", "verified" }, body);
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 1), ran.status);
    try std.testing.expectEqualStrings("", ran.stdout);
    try std.testing.expectEqualStrings("stack-unverified: the document is too long.\n", ran.stderr);
}

test "a missing sentinel directory is an empty set" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true, .access_sub_paths = true });
    defer tmp.cleanup();
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path_len = try tmp.dir.realPath(io, &path_buf);
    const root = path_buf[0..path_len];
    const installed_path = try std.fmt.allocPrint(gpa, "{s}/installed", .{root});
    defer gpa.free(installed_path);
    const verified_path = try std.fmt.allocPrint(gpa, "{s}/verified", .{root});
    defer gpa.free(verified_path);
    const document = "{\"members\":[{\"id\":\"alpha\",\"module\":\"Alpha/1\",\"install\":\"" ++ hash_a ++ "\",\"smoke\":\"" ++ hash_b ++ "\"}]}";
    const args = [_][]const u8{ "stack-unverified", "--installed", installed_path, "--verified", verified_path };
    const ran = try execute(gpa, io, &args, document);
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 0), ran.status);
    try std.testing.expectEqualStrings("ID  MODULE\n", ran.stdout);
    try expectAbsent(io, tmp.dir, "installed");
    try expectAbsent(io, tmp.dir, "verified");
}

test "a bad document is refused and writes nothing" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true, .access_sub_paths = true });
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, "installed");
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path_len = try tmp.dir.realPath(io, &path_buf);
    const root = path_buf[0..path_len];
    const installed_path = try std.fmt.allocPrint(gpa, "{s}/installed", .{root});
    defer gpa.free(installed_path);
    const verified_path = try std.fmt.allocPrint(gpa, "{s}/verified", .{root});
    defer gpa.free(verified_path);
    const args = [_][]const u8{ "stack-unverified", "--installed", installed_path, "--verified", verified_path };
    const bad_json = try execute(gpa, io, &args, "{");
    defer gpa.free(bad_json.stdout);
    defer gpa.free(bad_json.stderr);
    try std.testing.expectEqual(@as(u8, 1), bad_json.status);
    try std.testing.expectEqualStrings("stack-unverified: the document is not the members JSON.\n", bad_json.stderr);
    const bad_hash = try execute(gpa, io, &args, "{\"members\":[{\"id\":\"a\",\"module\":\"A/1\",\"install\":\"AA\"}]}");
    defer gpa.free(bad_hash.stdout);
    defer gpa.free(bad_hash.stderr);
    try std.testing.expectEqualStrings("stack-unverified: a hash must be 16 lowercase hex digits.\n", bad_hash.stderr);
    const missing = try execute(gpa, io, &.{ "stack-unverified", "--installed", installed_path }, "");
    defer gpa.free(missing.stdout);
    defer gpa.free(missing.stderr);
    try std.testing.expectEqualStrings(usage, missing.stderr);
    try expectAbsent(io, tmp.dir, "status.json");
}

const Filed = struct {
    name: []u8,
    data: []u8,
};

fn filesOf(gpa: std.mem.Allocator, io: Io, parent: Io.Dir, sub: []const u8) ![]Filed {
    var dir = try parent.openDir(io, sub, .{ .iterate = true });
    defer dir.close(io);
    var list: std.ArrayList(Filed) = .empty;
    errdefer {
        for (list.items) |item| {
            gpa.free(item.name);
            gpa.free(item.data);
        }
        list.deinit(gpa);
    }
    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        const name = try gpa.dupe(u8, entry.name);
        errdefer gpa.free(name);
        const data = try dir.readFileAlloc(io, entry.name, gpa, .limited(4096));
        errdefer gpa.free(data);
        try list.append(gpa, .{ .name = name, .data = data });
    }
    const slice = try list.toOwnedSlice(gpa);
    // Iteration order is not part of the sentinel contract.
    std.mem.sort(Filed, slice, {}, struct {
        fn less(_: void, a: Filed, b: Filed) bool {
            return std.mem.lessThan(u8, a.name, b.name);
        }
    }.less);
    return slice;
}

fn freeFiles(gpa: std.mem.Allocator, files: []Filed) void {
    for (files) |item| {
        gpa.free(item.name);
        gpa.free(item.data);
    }
    gpa.free(files);
}

fn expectSameFiles(before: []const Filed, after: []const Filed) !void {
    try std.testing.expectEqual(before.len, after.len);
    for (before, after) |left, right| {
        try std.testing.expectEqualStrings(left.name, right.name);
        try std.testing.expectEqualStrings(left.data, right.data);
    }
}

fn expectAbsent(io: Io, dir: Io.Dir, name: []const u8) !void {
    if (dir.statFile(io, name, .{})) |_| {
        return error.TestExpectedEqual;
    } else |err| switch (err) {
        error.FileNotFound => return,
        else => return err,
    }
}
