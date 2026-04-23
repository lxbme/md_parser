const std = @import("std");

const InlineNode = union(enum) { text: []const u8, bold: []const InlineNode, italic: []const InlineNode, code: []const u8, link: struct {
    text: []const u8,
    url: []const u8,
} };

const BlockNode = union(enum) {
    heading: struct { level: u8, content: []const InlineNode },
    paragraph: []const InlineNode,
    codeBlock: struct { language: ?[]const u8, content: []const u8 },
    quote: []const InlineNode,
    list: []const u8, // TODO
};

pub const Markdown = struct {
    raw_text: []const u8,
    parsed: ?[]BlockNode = null,
    is_parsed: bool = false,
    arena: std.heap.ArenaAllocator,

    const Self = @This();

    pub fn init(raw_text: []const u8) !Self {
        var this = Self{
            .raw_text = raw_text,
            .arena = std.heap.ArenaAllocator.init(std.heap.page_allocator),
        };
        try this.parse();
        return this;
    }

    pub fn deinit(self: *Self) void {
        self.arena.deinit();
    }

    fn parse(self: *Self) !void {
        const parser = Parser.init(self.raw_text);
        const parsed = try parser.parse(self.arena.allocator());
        self.parsed = parsed;
        self.is_parsed = true;
    }

    pub fn debug_dump(self: Self) void {
        const blocks = self.parsed orelse {
            std.debug.print("(not parsed)\n", .{});
            return;
        };
        for (blocks, 0..) |block, i| {
            std.debug.print("[{d}] ", .{i});
            dumpBlock(block, 0);
        }
    }

    fn dumpBlock(block: BlockNode, depth: usize) void {
        switch (block) {
            .heading => |h| {
                std.debug.print("Heading (level {d}):\n", .{h.level});
                for (h.content) |n| dumpInline(n, depth + 1);
            },
            .paragraph => |nodes| {
                std.debug.print("Paragraph:\n", .{});
                for (nodes) |n| dumpInline(n, depth + 1);
            },
            .codeBlock => |cb| {
                std.debug.print("CodeBlock (lang: {s}):\n", .{cb.language orelse "none"});
                indent(depth + 1);
                std.debug.print("{s}\n", .{cb.content});
            },
            .quote => |nodes| {
                std.debug.print("Quote:\n", .{});
                for (nodes) |n| dumpInline(n, depth + 1);
            },
            .list => |content| {
                std.debug.print("List: {s}\n", .{content});
            },
        }
    }

    fn dumpInline(node: InlineNode, depth: usize) void {
        indent(depth);
        switch (node) {
            .text => |t| std.debug.print("Text: \"{s}\"\n", .{t}),
            .code => |c| std.debug.print("Code: `{s}`\n", .{c}),
            .link => |l| std.debug.print("Link: \"{s}\" -> {s}\n", .{ l.text, l.url }),
            .bold => |children| {
                std.debug.print("Bold:\n", .{});
                for (children) |c| dumpInline(c, depth + 1);
            },
            .italic => |children| {
                std.debug.print("Italic:\n", .{});
                for (children) |c| dumpInline(c, depth + 1);
            },
        }
    }

    fn indent(depth: usize) void {
        var i: usize = 0;
        while (i < depth) : (i += 1) std.debug.print("  ", .{});
    }
};

const Parser = struct {
    text: []const u8,
    length: usize,

    const Self = @This();

    pub fn init(text: []const u8) Self {
        return Self{
            .text = text,
            .length = text.len,
        };
    }

    pub fn parse(self: Self, allocator: std.mem.Allocator) ![]BlockNode {
        var block_list: std.ArrayList(BlockNode) = .empty;
        var lines = std.mem.splitScalar(u8, self.text, '\n');

        while (lines.next()) |line| {
            const inlines = try allocator.dupe(InlineNode, &.{.{ .text = line }});
            try block_list.append(allocator, .{ .paragraph = inlines });
        }

        return block_list.toOwnedSlice(allocator);
    }
};
