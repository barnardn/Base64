const std = @import("std");
const lib = @import("lib");
const base64 = lib.base64;

const Mode = enum {
    ENCODE,
    DECODE,
};

pub const AppError = error{
    InvalidFlag,
    FileNotFound,
};

fn printHelp(writer: *std.Io.Writer) !void {
    try writer.print("b64: Base64 Encode/Decode a file.\n", .{});
    try writer.print("Usage:\n", .{});
    try writer.print("b64 -[e|d] <file> where:\n", .{});
    try writer.print("-e <file> : Encodes the input <file> and write to stdout\n", .{});
    try writer.print("-d <file> : Deccodes the input <file> and write to stdout\n", .{});
    try writer.flush();
}

fn mode(flag: [:0]const u8) !Mode {
    if (std.mem.eql(u8, flag, "-e")) {
        return .ENCODE;
    }
    if (std.mem.eql(u8, flag, "-d")) {
        return .DECODE;
    }
    return AppError.InvalidFlag;
}

pub fn main(init: std.process.Init) !void {
    var gpa = std.heap.DebugAllocator(.{}){};
    defer _ = gpa.deinit();

    const allocator = gpa.allocator();

    var err_buf: [1024]u8 = undefined;
    var stderr = std.Io.File.stderr().writer(init.io, &err_buf);

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 3) {
        try printHelp(&stderr.interface);
        std.process.exit(1);
    }

    const b64 = base64.Base64{};
    var result: []u8 = undefined;
    switch (try mode(args[1])) {
        .ENCODE => {
            result = try b64.encode(allocator, "now is the winter of our discontent");
        },
        .DECODE => {
            result = try b64.decode(allocator, "bm93IGlzIHRoZSB3aW50ZXIgb2Ygb3VyIGRpc2NvbnRlbnQ=");
        },
    }
    std.debug.print("{s}\n", .{result});
    allocator.free(result);
}
