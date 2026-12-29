//! Fuzz tests for the `stack-dependents` and `stack-unverified` listings.
const std = @import("std");
const testing = std.testing;
const Smith = testing.Smith;
const corpus = @import("fuzz_corpus.zig");
const dependents = @import("stack_dependents");
const unverified = @import("stack_unverified");

const max_input = 1024;
const ids = [_][]const u8{ "a", "b", "c", "d", "e", "f" };
const hashes = [_][]const u8{ "aaaaaaaaaaaaaaaa", "bbbbbbbbbbbbbbbb", "cccccccccccccccc" };

const dependents_seeds = [_][]const u8{
    corpus.entry(&.{"{\"entry\":\"base\",\"members\":[{\"id\":\"base\",\"module\":\"Base/1\"},{\"id\":\"mid\",\"module\":\"Mid/1\",\"needs\":[\"base\"]},{\"id\":\"top\",\"module\":\"Top/1\",\"needs\":[\"mid\"]}]}"}),
    corpus.entry(&.{"{\"entry\":\"a\",\"members\":[{\"id\":\"a\",\"module\":\"A/1\",\"needs\":[\"b\"]},{\"id\":\"b\",\"module\":\"B/1\",\"needs\":[\"a\"]}]}"}),
    corpus.entry(&.{"{\"entry\":\"nope\",\"members\":[{\"id\":\"a\",\"module\":\"A/1\",\"needs\":[]}]}"}),
    corpus.entry(&.{"{\"entry\":\"a\",\"members\":[{\"id\":\"a\\n\",\"module\":\"A/1\"}]}"}),
    corpus.entry(&.{""}),
};

const unverified_seeds = [_][]const u8{
    corpus.entry(&.{"{\"members\":[{\"id\":\"alpha\",\"module\":\"Alpha/1\",\"install\":\"aaaaaaaaaaaaaaaa\",\"smoke\":\"bbbbbbbbbbbbbbbb\"},{\"id\":\"beta\",\"module\":\"Beta/1\",\"install\":\"cccccccccccccccc\"}]}"}),
    corpus.entry(&.{"{\"members\":[{\"id\":\"alpha\",\"module\":\"Alpha/1\",\"install\":\"AAAAAAAAAAAAAAAA\"}]}"}),
    corpus.entry(&.{"{\"members\":[]}"}),
    corpus.entry(&.{""}),
};

const sentinel_seeds = [_][]const u8{
    corpus.entry(&.{"alpha.1.aaaaaaaaaaaaaaaa"}),
    corpus.entry(&.{".aaaaaaaaaaaaaaaa"}),
    corpus.entry(&.{"alpha.AAAAAAAAAAAAAAAA"}),
    corpus.entry(&.{"alpha\n.aaaaaaaaaaaaaaaa"}),
    corpus.entry(&.{"it's \"x\"\\\t\n\x7f\xff\xc0\x80\xee\x80\x80ff\xf0\x9f\x98\x80\x00"}),
    corpus.entry(&.{""}),
};

const args_seeds = [_][]const u8{
    corpus.entry(&.{"--installed\n/i\n--verified\n/v"}),
    corpus.entry(&.{"--verified\n/v\n--installed\n/i"}),
    corpus.entry(&.{"--installed\n/i\n--installed\n/j"}),
    corpus.entry(&.{"--installed"}),
    corpus.entry(&.{""}),
};

const graph_seeds = [_][]const u8{
    corpus.entry(&.{"\x04\x00\x00\x00\x00\x01\x00\x00\x00\x02\x01\x00\x00\x03\x02\x01\x00"}),
    corpus.entry(&.{"\x03\x01\x00\x01\x00\x01\x02\x00\x02\x00\x00\x00\x00\x00\x00\x00"}),
    corpus.entry(&.{""}),
};

fn input(smith: *Smith, buf: []u8) []const u8 {
    const n = smith.slice(buf);
    return buf[0..n];
}

fn byteAt(raw: []const u8, i: usize) u8 {
    return if (i < raw.len) raw[i] else 0;
}

fn expectListing(prefix: []const u8, status: u8, stdout: []const u8, stderr: []const u8) !void {
    if (status == 0) {
        try testing.expectEqual(@as(usize, 0), stderr.len);
        try testing.expect(std.mem.startsWith(u8, stdout, "ID"));
        try testing.expect(std.mem.endsWith(u8, stdout, "\n"));
        try testing.expect(std.mem.indexOfScalar(u8, stdout, '\r') == null);
    } else {
        try testing.expectEqual(@as(u8, 1), status);
        try testing.expectEqual(@as(usize, 0), stdout.len);
        try testing.expect(std.mem.startsWith(u8, stderr, prefix));
    }
}

fn fuzzDependents(_: void, smith: *Smith) anyerror!void {
    const gpa = testing.allocator;
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);
    const out = try dependents.execute(gpa, &.{"stack-dependents"}, raw);
    defer gpa.free(out.stdout);
    defer gpa.free(out.stderr);
    try expectListing("stack-dependents: ", out.status, out.stdout, out.stderr);
}

test "fuzz the stack-dependents document" {
    try testing.fuzz({}, fuzzDependents, .{ .corpus = &dependents_seeds });
}

fn fuzzDependentsGraph(_: void, smith: *Smith) anyerror!void {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var buf: [32]u8 = undefined;
    const raw = input(smith, &buf);
    if (raw.len == 0) return;

    const count: usize = 1 + raw[0] % ids.len;
    const members = try a.alloc(dependents.Member, count);
    var edges: [ids.len][ids.len]bool = @splat(@splat(false));
    for (members, 0..) |*m, i| {
        var needs: std.ArrayList([]const u8) = .empty;
        for (0..3) |k| {
            const pick: usize = byteAt(raw, 2 + i * 3 + k) % (count + 2);
            if (pick < count) {
                try needs.append(a, ids[pick]);
                edges[i][pick] = true;
            }
        }
        m.* = .{ .id = ids[i], .module = "M/1", .needs = needs.items };
    }
    const entry: usize = byteAt(raw, 1) % count;
    const rows = try dependents.listDependents(testing.allocator, members, ids[entry]);
    defer testing.allocator.free(rows);

    var reach: [ids.len]bool = @splat(false);
    reach[entry] = true;
    for (0..count) |_| {
        for (0..count) |i| {
            for (0..count) |j| {
                if (edges[i][j] and reach[j]) reach[i] = true;
            }
        }
    }
    var at: usize = 0;
    for (0..count) |i| {
        if (i == entry or !reach[i]) continue;
        try testing.expect(at < rows.len);
        try testing.expectEqualStrings(ids[i], rows[at].id);
        at += 1;
    }
    try testing.expectEqual(at, rows.len);
}

test "fuzz listDependents against a closure of the needs graph" {
    try testing.fuzz({}, fuzzDependentsGraph, .{ .corpus = &graph_seeds });
}

fn fuzzUnverified(_: void, smith: *Smith) anyerror!void {
    const gpa = testing.allocator;
    var buf: [max_input]u8 = undefined;
    const raw = input(smith, &buf);
    const absent = "/nonexistent-workflow-fuzz/sentinels";
    const out = try unverified.execute(gpa, testing.io, &.{ "stack-unverified", "--installed", absent, "--verified", absent }, raw);
    defer gpa.free(out.stdout);
    defer gpa.free(out.stderr);
    try expectListing("stack-unverified: ", out.status, out.stdout, out.stderr);
    if (out.status != 0) return;
    try testing.expectEqual(@as(usize, 1), std.mem.count(u8, out.stdout, "\n"));

    const members = try unverified.parseDocument(gpa, raw);
    defer unverified.freeMembers(gpa, members);
    const installed = try gpa.alloc(unverified.Sentinel, members.len);
    defer gpa.free(installed);
    for (members, installed) |m, *s| s.* = .{ .id = m.id, .hash = m.install };
    const rows = try unverified.listUnverified(gpa, members, installed, &.{});
    defer gpa.free(rows);
    var smoked: usize = 0;
    for (members) |m| {
        if (m.smoke != null) smoked += 1;
    }
    try testing.expectEqual(smoked, rows.len);
    const text = try unverified.render(gpa, rows);
    defer gpa.free(text);
    try testing.expectEqual(rows.len + 1, std.mem.count(u8, text, "\n"));
}

test "fuzz the stack-unverified document" {
    try testing.fuzz({}, fuzzUnverified, .{ .corpus = &unverified_seeds });
}

fn holds(items: []const unverified.Sentinel, id: []const u8, hash: []const u8) bool {
    for (items) |s| {
        if (std.mem.eql(u8, s.id, id) and std.mem.eql(u8, s.hash, hash)) return true;
    }
    return false;
}

fn sentinelOf(b: u8) unverified.Sentinel {
    return .{ .id = ids[b % ids.len], .hash = hashes[(b / ids.len) % hashes.len] };
}

fn fuzzUnverifiedTable(_: void, smith: *Smith) anyerror!void {
    var buf: [32]u8 = undefined;
    const raw = input(smith, &buf);
    if (raw.len == 0) return;
    var members: [ids.len]unverified.Member = undefined;
    for (&members, 0..) |*m, i| {
        const b = byteAt(raw, i);
        const smoke: usize = (b / hashes.len) % (hashes.len + 1);
        m.* = .{ .id = ids[i], .module = "M/1", .install = hashes[b % hashes.len], .smoke = if (smoke < hashes.len) hashes[smoke] else null };
    }
    var installed: [8]unverified.Sentinel = undefined;
    var verified: [8]unverified.Sentinel = undefined;
    for (&installed, &verified, 0..) |*x, *y, i| {
        x.* = sentinelOf(byteAt(raw, 6 + i));
        y.* = sentinelOf(byteAt(raw, 14 + i));
    }
    const rows = try unverified.listUnverified(testing.allocator, &members, &installed, &verified);
    defer testing.allocator.free(rows);
    var at: usize = 0;
    for (members) |m| {
        const smoke = m.smoke orelse continue;
        if (!holds(&installed, m.id, m.install) or holds(&verified, m.id, smoke)) continue;
        try testing.expect(at < rows.len);
        try testing.expectEqualStrings(m.id, rows[at].id);
        at += 1;
    }
    try testing.expectEqual(at, rows.len);
}

test "fuzz listUnverified against a linear scan of the sentinels" {
    try testing.fuzz({}, fuzzUnverifiedTable, .{ .corpus = &graph_seeds });
}

fn fuzzSentinel(_: void, smith: *Smith) anyerror!void {
    var buf: [256]u8 = undefined;
    const raw = input(smith, &buf);
    const s = unverified.parseSentinel(raw) orelse return;
    try testing.expect(s.id.len > 0);
    try testing.expectEqual(@as(usize, 16), s.hash.len);
    try testing.expectEqual(raw.len, s.id.len + 1 + s.hash.len);
    try testing.expectEqual(@as(u8, '.'), raw[s.id.len]);
    try testing.expect(std.mem.indexOfScalar(u8, raw, '\n') == null);
    for (s.hash) |ch| try testing.expect(std.ascii.isDigit(ch) or (ch >= 'a' and ch <= 'f'));
}

test "fuzz parseSentinel" {
    try testing.fuzz({}, fuzzSentinel, .{ .corpus = &sentinel_seeds });
}

fn fuzzArgs(_: void, smith: *Smith) anyerror!void {
    var buf: [256]u8 = undefined;
    const raw = input(smith, &buf);
    var args: [8][]const u8 = undefined;
    args[0] = "stack-unverified";
    var n: usize = 1;
    var it = std.mem.splitScalar(u8, raw, '\n');
    while (it.next()) |arg| {
        if (n == args.len) break;
        args[n] = arg;
        n += 1;
    }
    const paths = unverified.parseArgs(args[0..n]) catch return;
    try testing.expectEqual(@as(usize, 5), n);
    try testing.expect(paths.installed.ptr == args[2].ptr or paths.installed.ptr == args[4].ptr);
    try testing.expect(paths.verified.ptr == args[2].ptr or paths.verified.ptr == args[4].ptr);
}

test "fuzz the stack-unverified arguments" {
    try testing.fuzz({}, fuzzArgs, .{ .corpus = &args_seeds });
}
