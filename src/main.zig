const argparse = @import("args");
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

fn appMode(parsed_args: *argparse.ParseResult) !Mode {
    if (parsed_args.*.getBool("encode") orelse false) {
        return .ENCODE;
    }
    if (parsed_args.*.getBool("decode") orelse false) {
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

    var arg_parser = try argparse.ArgumentParser.init(allocator, .{
        .name = "b64",
        .version = "0.5.0",
        .description = "Command line filter to Base 64 encode or decode.",
    });
    defer arg_parser.deinit();

    try arg_parser.addFlag("encode", .{
        .short = 'e',
        .help = "Encode the stream, writing to stdout",
    });

    try arg_parser.addFlag("decode", .{
        .short = 'd',
        .help = "Decode the ba64 encoded stream, writing to stdout",
    });

    var parsed_args = try arg_parser.parseProcess(init);
    defer parsed_args.deinit();

    const mode = appMode(&parsed_args) catch {
        try arg_parser.printHelp();
        std.process.exit(1);
    };

    const input = try readInputStream(allocator, init.io);

    const b64 = base64.Base64{};

    const result = switch (mode) {
        .ENCODE => b64.encode(allocator, input) catch {
            try stderr.interface.print("Unable to encode stream!\n", .{});
            try stderr.flush();
            std.process.exit(1);
        },
        .DECODE => b64.decode(allocator, input) catch {
            try stderr.interface.print("Unable to decode stream!\n", .{});
            try stderr.flush();
            std.process.exit(1);
        },
    };

    var out_buf: [1024]u8 = undefined;
    var stdout = std.Io.File.stdout().writer(init.io, &out_buf);
    try stdout.interface.print("{s}", .{result});
    try stdout.flush();
}
