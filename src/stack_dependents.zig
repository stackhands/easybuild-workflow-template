//! The listing writes no status file.
//! Dependents follow `needs` only.
//! A rebuild from a shared robot path is outside this listing.
//! `load` in `zig/stack.zig` rejects a duplicate id and a needs cycle.

const std = @import("std");

const Io = std.Io;

// main stops the reader at this length, and execute refuses it, so the bytes are not stored.
const max_document_bytes: usize = 1_000_000;

pub const Member = struct {
    id: []const u8,
    module: []const u8,
    needs: []const []const u8 = &.{},
};

const Document = struct {
    entry: ?[]const u8 = null,
    members: []const Member,
};

pub const Output = struct {
    stdout: []u8,
    stderr: []u8,
    status: u8,
};

const usage = "stack-dependents: usage: stack-dependents < document.json\n";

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
            stderr.writeStreamingAll(io, "stack-dependents: could not read the document.\n") catch {};
        }
        return 1;
    };
    const out = execute(gpa, args.items, body) catch return 1;
    Io.File.stdout().writeStreamingAll(io, out.stdout) catch return 1;
    Io.File.stderr().writeStreamingAll(io, out.stderr) catch return 1;
    return out.status;
}

pub fn listDependents(gpa: std.mem.Allocator, members: []const Member, entry: []const u8) (error{UnknownEntry} || std.mem.Allocator.Error)![]Member {
    var known = false;
    for (members) |member| {
        if (std.mem.eql(u8, member.id, entry)) {
            known = true;
            break;
        }
    }
    if (!known) return error.UnknownEntry;

    const hit = try gpa.alloc(bool, members.len);
    defer gpa.free(hit);
    @memset(hit, false);

    var queue: std.ArrayList([]const u8) = .empty;
    defer queue.deinit(gpa);
    try queue.append(gpa, entry);

    var read: usize = 0;
    while (read < queue.items.len) : (read += 1) {
        const needed = queue.items[read];
        for (members, 0..) |member, index| {
            if (hit[index]) continue;
            // The named entry is not a dependent of itself, even when needs has a cycle.
            if (std.mem.eql(u8, member.id, entry)) continue;
            if (!neededBy(member.needs, needed)) continue;
            hit[index] = true;
            if (!queued(queue.items, member.id)) try queue.append(gpa, member.id);
        }
    }

    var out: std.ArrayList(Member) = .empty;
    errdefer out.deinit(gpa);
    for (members, hit) |member, on| {
        if (on) try out.append(gpa, member);
    }
    return try out.toOwnedSlice(gpa);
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

pub fn execute(gpa: std.mem.Allocator, args: []const []const u8, stdin_bytes: []const u8) !Output {
    parseArgs(args) catch {
        return output(gpa, 1, "", usage);
    };
    if (stdin_bytes.len >= max_document_bytes) {
        return output(gpa, 1, "", too_long);
    }
    const doc = parseDocument(gpa, stdin_bytes) catch |err| {
        return ownedError(gpa, try explain(gpa, err));
    };
    defer freeDocument(gpa, doc);
    if (duplicateId(doc.members)) |id| {
        return ownedError(gpa, try std.fmt.allocPrint(gpa, "stack-dependents: duplicate id '{s}'.\n", .{id}));
    }
    const rows = listDependents(gpa, doc.members, doc.entry) catch |err| switch (err) {
        error.UnknownEntry => return ownedError(gpa, try unknownEntry(gpa, doc.entry)),
        else => return err,
    };
    defer gpa.free(rows);
    const text = try render(gpa, rows);
    errdefer gpa.free(text);
    return .{
        .status = 0,
        .stdout = text,
        .stderr = try gpa.dupe(u8, ""),
    };
}

fn duplicateId(members: []const Member) ?[]const u8 {
    for (members, 0..) |member, index| {
        for (members[index + 1 ..]) |other| {
            if (std.mem.eql(u8, member.id, other.id)) return member.id;
        }
    }
    return null;
}

fn neededBy(needs: []const []const u8, id: []const u8) bool {
    for (needs) |need| {
        if (std.mem.eql(u8, need, id)) return true;
    }
    return false;
}

fn queued(ids: []const []const u8, id: []const u8) bool {
    for (ids) |item| {
        if (std.mem.eql(u8, item, id)) return true;
    }
    return false;
}

fn unknownEntry(gpa: std.mem.Allocator, value: []const u8) ![]u8 {
    return std.fmt.allocPrint(gpa, "stack-dependents: stack_entry '{s}' names no entry of the manifest.\n", .{value});
}

fn ownedError(gpa: std.mem.Allocator, stderr: []u8) !Output {
    errdefer gpa.free(stderr);
    return .{
        .status = 1,
        .stdout = try gpa.dupe(u8, ""),
        .stderr = stderr,
    };
}

// A newline in id, module or a need would split one row, or one need, across lines.
fn oneLine(text: []const u8) bool {
    if (text.len == 0) return false;
    return std.mem.indexOfAny(u8, text, "\n\r") == null;
}

fn parseArgs(args: []const []const u8) !void {
    if (args.len != 1) return error.Usage;
}

const Owned = struct {
    entry: []u8,
    members: []Member,
};

fn parseDocument(gpa: std.mem.Allocator, bytes: []const u8) !Owned {
    const parsed = std.json.parseFromSlice(Document, gpa, bytes, .{}) catch return error.InvalidDocument;
    defer parsed.deinit();
    const entry_src = parsed.value.entry orelse "";
    if (std.mem.indexOfAny(u8, entry_src, "\n\r") != null) return error.BadField;
    const entry = try gpa.dupe(u8, entry_src);
    errdefer gpa.free(entry);
    var out: std.ArrayList(Member) = .empty;
    errdefer {
        for (out.items) |member| freeMember(gpa, member);
        out.deinit(gpa);
    }
    for (parsed.value.members) |member| {
        if (!oneLine(member.id) or !oneLine(member.module)) return error.BadField;
        var needs_list: std.ArrayList([]u8) = .empty;
        errdefer {
            for (needs_list.items) |need| gpa.free(need);
            needs_list.deinit(gpa);
        }
        for (member.needs) |need| {
            if (!oneLine(need)) return error.BadField;
            const copy = try gpa.dupe(u8, need);
            errdefer gpa.free(copy);
            try needs_list.append(gpa, copy);
        }
        const needs = try needs_list.toOwnedSlice(gpa);
        errdefer {
            for (needs) |need| gpa.free(need);
            gpa.free(needs);
        }
        const id = try gpa.dupe(u8, member.id);
        errdefer gpa.free(id);
        const module = try gpa.dupe(u8, member.module);
        errdefer gpa.free(module);
        try out.append(gpa, .{ .id = id, .module = module, .needs = needs });
    }
    return .{
        .entry = entry,
        .members = try out.toOwnedSlice(gpa),
    };
}

fn explain(gpa: std.mem.Allocator, err: anyerror) ![]u8 {
    const text = switch (err) {
        error.BadField => "stack-dependents: id, module and needs must be non-empty single lines.\n",
        else => "stack-dependents: the document is not the entry and members JSON.\n",
    };
    return gpa.dupe(u8, text);
}

fn writeRow(gpa: std.mem.Allocator, out: *std.ArrayList(u8), id: []const u8, module: []const u8, id_width: usize) !void {
    try out.appendSlice(gpa, id);
    if (id.len < id_width) try out.appendNTimes(gpa, ' ', id_width - id.len);
    try out.appendSlice(gpa, "  ");
    try out.appendSlice(gpa, module);
    try out.append(gpa, '\n');
}

fn output(gpa: std.mem.Allocator, status: u8, stdout_text: []const u8, stderr_text: []const u8) !Output {
    return .{
        .status = status,
        .stdout = try gpa.dupe(u8, stdout_text),
        .stderr = try gpa.dupe(u8, stderr_text),
    };
}

fn freeMember(gpa: std.mem.Allocator, member: Member) void {
    gpa.free(member.id);
    gpa.free(member.module);
    for (member.needs) |need| gpa.free(need);
    gpa.free(member.needs);
}

fn freeDocument(gpa: std.mem.Allocator, doc: Owned) void {
    gpa.free(doc.entry);
    for (doc.members) |member| freeMember(gpa, member);
    gpa.free(doc.members);
}

const too_long = "stack-dependents: the document is too long.\n";

fn needsOf(members: []const Member, id: []const u8) ?[]const []const u8 {
    for (members) |member| {
        if (std.mem.eql(u8, member.id, id)) return member.needs;
    }
    return null;
}

// `needs` is the only edge. Fuel stops a cycle in this oracle.
fn reaches(members: []const Member, from: []const u8, to: []const u8, fuel: usize) bool {
    if (fuel == 0) return false;
    const needs = needsOf(members, from) orelse return false;
    for (needs) |need| {
        if (std.mem.eql(u8, need, to)) return true;
        if (reaches(members, need, to, fuel - 1)) return true;
    }
    return false;
}

fn expectDependents(members: []const Member, rows: []const Member, entry: []const u8) !void {
    for (rows) |row| {
        try std.testing.expect(!std.mem.eql(u8, row.id, entry));
        try std.testing.expect(reaches(members, row.id, entry, members.len));
    }
    for (members) |member| {
        if (std.mem.eql(u8, member.id, entry)) continue;
        const on = reaches(members, member.id, entry, members.len);
        var listed = false;
        for (rows) |row| {
            if (std.mem.eql(u8, row.id, member.id) and std.mem.eql(u8, row.module, member.module)) listed = true;
        }
        try std.testing.expectEqual(on, listed);
    }
}

test "a direct dependent is listed and the named entry is not" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "base", .module = "Base/1", .needs = &.{} },
        .{ .id = "mid", .module = "Mid/1", .needs = &.{"base"} },
        .{ .id = "side", .module = "Side/1", .needs = &.{} },
    };
    const rows = try listDependents(gpa, &members, "base");
    defer gpa.free(rows);
    try expectDependents(&members, rows, "base");
    try std.testing.expectEqual(@as(usize, 1), rows.len);
    try std.testing.expectEqualStrings("mid", rows[0].id);
    const text = try render(gpa, rows);
    defer gpa.free(text);
    try std.testing.expectEqualStrings("ID   MODULE\nmid  Mid/1\n", text);
}

test "a transitive dependent is listed in manifest order" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "base", .module = "Base/1", .needs = &.{} },
        .{ .id = "mu", .module = "Mu/1", .needs = &.{"base"} },
        .{ .id = "alpha", .module = "Alpha/1", .needs = &.{"mu"} },
        .{ .id = "side", .module = "Side/1", .needs = &.{} },
    };
    const rows = try listDependents(gpa, &members, "base");
    defer gpa.free(rows);
    try expectDependents(&members, rows, "base");
    try std.testing.expectEqual(@as(usize, 2), rows.len);
    try std.testing.expectEqualStrings("mu", rows[0].id);
    try std.testing.expectEqualStrings("alpha", rows[1].id);
    const text = try render(gpa, rows);
    defer gpa.free(text);
    try std.testing.expectEqualStrings("ID     MODULE\nmu     Mu/1\nalpha  Alpha/1\n", text);
}

test "a diamond lists each dependent once, in manifest order" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "top", .module = "Top/1", .needs = &.{ "left", "right" } },
        .{ .id = "right", .module = "Right/1", .needs = &.{"base"} },
        .{ .id = "left", .module = "Left/1", .needs = &.{"base"} },
        .{ .id = "base", .module = "Base/1", .needs = &.{} },
    };
    const rows = try listDependents(gpa, &members, "base");
    defer gpa.free(rows);
    try expectDependents(&members, rows, "base");
    try std.testing.expectEqual(@as(usize, 3), rows.len);
    try std.testing.expectEqualStrings("top", rows[0].id);
    try std.testing.expectEqualStrings("right", rows[1].id);
    try std.testing.expectEqualStrings("left", rows[2].id);
}

test "a needs cycle lists the other entries and not the named entry" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "a", .module = "A/1", .needs = &.{"b"} },
        .{ .id = "b", .module = "B/1", .needs = &.{"a"} },
        .{ .id = "c", .module = "C/1", .needs = &.{"b"} },
        .{ .id = "d", .module = "D/1", .needs = &.{} },
    };
    const rows = try listDependents(gpa, &members, "a");
    defer gpa.free(rows);
    try expectDependents(&members, rows, "a");
    try std.testing.expectEqual(@as(usize, 2), rows.len);
    try std.testing.expectEqualStrings("b", rows[0].id);
    try std.testing.expectEqualStrings("c", rows[1].id);
    const text = try render(gpa, rows);
    defer gpa.free(text);
    try std.testing.expectEqualStrings("ID  MODULE\nb   B/1\nc   C/1\n", text);
    try std.testing.expect(std.mem.indexOf(u8, text, "A/1") == null);
}

test "an entry that needs itself is not listed as its own dependent" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "a", .module = "A/1", .needs = &.{"a"} },
        .{ .id = "b", .module = "B/1", .needs = &.{"a"} },
    };
    const rows = try listDependents(gpa, &members, "a");
    defer gpa.free(rows);
    try std.testing.expectEqual(@as(usize, 1), rows.len);
    try std.testing.expectEqualStrings("b", rows[0].id);
}

// Two entries with no needs edge do not list each other.
// A shared robot path would rebuild both, and this listing does not.
test "a shared robot path does not add a dependent" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "alpha", .module = "Alpha/1", .needs = &.{} },
        .{ .id = "beta", .module = "Beta/1", .needs = &.{} },
    };
    const rows = try listDependents(gpa, &members, "alpha");
    defer gpa.free(rows);
    try expectDependents(&members, rows, "alpha");
    try std.testing.expectEqual(@as(usize, 0), rows.len);
    const text = try render(gpa, rows);
    defer gpa.free(text);
    try std.testing.expectEqualStrings("ID  MODULE\n", text);
}

test "an unknown need does not become a dependent" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "base", .module = "Base/1", .needs = &.{} },
        .{ .id = "mid", .module = "Mid/1", .needs = &.{"missing"} },
    };
    const rows = try listDependents(gpa, &members, "base");
    defer gpa.free(rows);
    try std.testing.expectEqual(@as(usize, 0), rows.len);
}

test "the listing writes nothing" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true, .access_sub_paths = true });
    defer tmp.cleanup();
    try tmp.dir.writeFile(io, .{ .sub_path = "keep.txt", .data = "keep\n" });
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path_len = try tmp.dir.realPath(io, &path_buf);
    const root = path_buf[0..path_len];

    const before = try filesOf(gpa, io, tmp.dir);
    defer freeFiles(gpa, before);
    const document =
        \\{"entry":"base","members":[
        \\{"id":"base","module":"Base/1","needs":[]},
        \\{"id":"mid","module":"Mid/1","needs":["base"]},
        \\{"id":"top","module":"Top/1","needs":["mid"]}
        \\]}
    ;
    const ran = try execute(gpa, &.{ "stack-dependents", root }, document);
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 1), ran.status);
    try std.testing.expectEqualStrings(usage, ran.stderr);
    try std.testing.expectEqualStrings("", ran.stdout);

    const listed = try execute(gpa, &.{"stack-dependents"}, document);
    defer gpa.free(listed.stdout);
    defer gpa.free(listed.stderr);
    try std.testing.expectEqual(@as(u8, 0), listed.status);
    try std.testing.expectEqualStrings("", listed.stderr);
    try std.testing.expectEqualStrings("ID   MODULE\nmid  Mid/1\ntop  Top/1\n", listed.stdout);

    const after = try filesOf(gpa, io, tmp.dir);
    defer freeFiles(gpa, after);
    try expectSameFiles(before, after);
    try expectAbsent(io, tmp.dir, "status.json");
    try expectAbsent(io, tmp.dir, "status.txt");
}

test "a missing stack_entry names the empty value" {
    const gpa = std.testing.allocator;
    const ran = try execute(gpa, &.{"stack-dependents"}, "{\"members\":[{\"id\":\"a\",\"module\":\"A/1\",\"needs\":[]}]}");
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 1), ran.status);
    try std.testing.expectEqualStrings("", ran.stdout);
    try std.testing.expectEqualStrings("stack-dependents: stack_entry '' names no entry of the manifest.\n", ran.stderr);
}

test "an unknown stack_entry names the value" {
    const gpa = std.testing.allocator;
    const ran = try execute(gpa, &.{"stack-dependents"}, "{\"entry\":\"nope\",\"members\":[{\"id\":\"a\",\"module\":\"A/1\",\"needs\":[]}]}");
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 1), ran.status);
    try std.testing.expectEqualStrings("stack-dependents: stack_entry 'nope' names no entry of the manifest.\n", ran.stderr);
}

test "a document of 1000000 bytes is refused" {
    const gpa = std.testing.allocator;
    const body = try gpa.alloc(u8, max_document_bytes);
    defer gpa.free(body);
    @memset(body, '{');
    const ran = try execute(gpa, &.{"stack-dependents"}, body);
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 1), ran.status);
    try std.testing.expectEqualStrings("", ran.stdout);
    try std.testing.expectEqualStrings("stack-dependents: the document is too long.\n", ran.stderr);
}

test "a bad document is refused and names no path" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{ .iterate = true });
    defer tmp.cleanup();
    const bad_json = try execute(gpa, &.{"stack-dependents"}, "{");
    defer gpa.free(bad_json.stdout);
    defer gpa.free(bad_json.stderr);
    try std.testing.expectEqual(@as(u8, 1), bad_json.status);
    try std.testing.expectEqualStrings("stack-dependents: the document is not the entry and members JSON.\n", bad_json.stderr);
    const bad_field = try execute(gpa, &.{"stack-dependents"}, "{\"entry\":\"a\",\"members\":[{\"id\":\"a\\n\",\"module\":\"A/1\",\"needs\":[]}]}");
    defer gpa.free(bad_field.stdout);
    defer gpa.free(bad_field.stderr);
    try std.testing.expectEqualStrings("stack-dependents: id, module and needs must be non-empty single lines.\n", bad_field.stderr);
    const bad_entry = try execute(gpa, &.{"stack-dependents"}, "{\"entry\":\"a\\nb\",\"members\":[]}");
    defer gpa.free(bad_entry.stdout);
    defer gpa.free(bad_entry.stderr);
    try std.testing.expectEqualStrings("stack-dependents: id, module and needs must be non-empty single lines.\n", bad_entry.stderr);
    try expectAbsent(io, tmp.dir, "status.json");
}

test "an entry the named entry needs is not a dependent" {
    const gpa = std.testing.allocator;
    const members = [_]Member{
        .{ .id = "base", .module = "Base/1", .needs = &.{} },
        .{ .id = "mid", .module = "Mid/1", .needs = &.{"base"} },
        .{ .id = "top", .module = "Top/1", .needs = &.{"mid"} },
    };
    const rows = try listDependents(gpa, &members, "mid");
    defer gpa.free(rows);
    try expectDependents(&members, rows, "mid");
    try std.testing.expectEqual(@as(usize, 1), rows.len);
    try std.testing.expectEqualStrings("top", rows[0].id);
}

test "a duplicate id names the value" {
    const gpa = std.testing.allocator;
    const ran = try execute(gpa, &.{"stack-dependents"}, "{\"entry\":\"base\",\"members\":[{\"id\":\"base\",\"module\":\"Base/1\",\"needs\":[]},{\"id\":\"base\",\"module\":\"Other/1\",\"needs\":[]}]}");
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 1), ran.status);
    try std.testing.expectEqualStrings("", ran.stdout);
    try std.testing.expectEqualStrings("stack-dependents: duplicate id 'base'.\n", ran.stderr);
}

test "a member without needs is read as a member with no need" {
    const gpa = std.testing.allocator;
    const ran = try execute(gpa, &.{"stack-dependents"}, "{\"entry\":\"base\",\"members\":[{\"id\":\"base\",\"module\":\"Base/1\"},{\"id\":\"mid\",\"module\":\"Mid/1\",\"needs\":[\"base\"]}]}");
    defer gpa.free(ran.stdout);
    defer gpa.free(ran.stderr);
    try std.testing.expectEqual(@as(u8, 0), ran.status);
    try std.testing.expectEqualStrings("", ran.stderr);
    try std.testing.expectEqualStrings("ID   MODULE\nmid  Mid/1\n", ran.stdout);
}

const Filed = struct {
    name: []u8,
    data: []u8,
};

fn filesOf(gpa: std.mem.Allocator, io: Io, dir: Io.Dir) ![]Filed {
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
