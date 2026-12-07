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
    try writer.print("OVERVIEW: a command line filter to Base 64 encode/decode an input stream.\n\n", .{});
    try writer.print("Usage: b64 [-e | -d]\n\n", .{});
    try writer.print("OPTIONS:\n", .{});
    try writer.print("\t-e : Encode the input stream, writing to stdout\n", .{});
    try writer.print("\t-d : Deccode the input stream, writing to stdout\n", .{});
    try writer.flush();
}

fn appMode(flag: [:0]const u8) !Mode {
    if (std.mem.eql(u8, flag, "-e")) {
        return .ENCODE;
    }
    if (std.mem.eql(u8, flag, "-d")) {
        return .DECODE;
    }
    return AppError.InvalidFlag;
}

fn readInputStream(a: std.mem.Allocator, io: std.Io) ![]u8 {
    var buf: [4096]u8 = undefined;
    var stdin = std.Io.File.stdin().readerStreaming(io, &buf);
    const all = try stdin.interface.allocRemaining(a, .unlimited);
    return all;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var err_buf: [1024]u8 = undefined;
    var stderr = std.Io.File.stderr().writer(init.io, &err_buf);

    const args = try init.minimal.args.toSlice(allocator);
    if (args.len != 2) {
        try printHelp(&stderr.interface);
        std.process.exit(1);
    }

    const mode = appMode(args[1]) catch {
        try stderr.interface.print("Invalid argument: '{s}'\n", .{args[1]});
        try printHelp(&stderr.interface);
        std.process.exit(1);
    };

    const input = try readInputStream(allocator, init.io);

    const b64 = base64.Base64{};

    const result = switch (mode) {
        .ENCODE => try b64.encode(allocator, input),
        .DECODE => try b64.decode(allocator, input),
    };

    var out_buf: [1024]u8 = undefined;
    var stdout = std.Io.File.stdout().writer(init.io, &out_buf);
    try stdout.interface.print("{s}", .{result});
    try stdout.flush();
}
