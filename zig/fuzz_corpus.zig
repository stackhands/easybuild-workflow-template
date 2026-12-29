//! Frames the seed inputs that the fuzz tests keep as string and byte literals.
//! `std.testing.Smith.slice` reads a little-endian `u32` length before the
//! bytes, so each seed is framed with that length.
const std = @import("std");

/// One corpus entry: each part of `parts` framed as one `Smith.slice`.
pub fn entry(comptime parts: []const []const u8) []const u8 {
    const framed = comptime framed: {
        var total: usize = 0;
        for (parts) |p| total += 4 + p.len;
        var out: [total]u8 = undefined;
        var at: usize = 0;
        for (parts) |p| {
            std.mem.writeInt(u32, out[at..][0..4], @intCast(p.len), .little);
            @memcpy(out[at + 4 ..][0..p.len], p);
            at += 4 + p.len;
        }
        break :framed out;
    };
    return &framed;
}
