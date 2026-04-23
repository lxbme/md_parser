const std = @import("std");

const parser = @import("parser.zig");

pub fn main() !void {
    const raw = "is this the real life?\n It's just the fantasy \n\n hello";
    var md = try parser.Markdown.init(raw);
    defer md.deinit();
    md.debug_dump();
}
