//! By convention, root.zig is the root source file when making a package.
const std = @import("std");

pub const Base64Error = error{
    IndexOutOfRange,
};

const Base64 = struct {
    table: *const [64]u8,

    pub fn init() Base64 {
        const upper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
        const lower = "abcdefghijklmnopqrstuvwxyz";
        const digits_syms = "0123456789+/";
        return Base64{
            .table = upper ++ lower ++ digits_syms,
        };
    }

    /// returns the location of the character within the base 64 encoding character pool.
    /// returns an IndexOutOfRange error should `index` be outsize the pool length.
    pub fn charAt(self: Base64, index: usize) Base64Error!u8 {
        if (index > self.table.len - 1) {
            return Base64Error.IndexOutOfRange;
        }
        return self.table[index];
    }

    /// returns the index of the given character within the pool of valid base64 encoding characters
    fn charIndex(self: Base64, char: u8) Base64Error!u8 {
        if (char == '=')
            return 64;

        var i: u8 = 0;
        var output_index: u8 = 0;

        while (i < 64) : (i += 1) {
            if (try self.charAt(i) == char)
                break;
            output_index += 1;
        }

        return output_index;
    }

    // returns the base 64 encoding for a string.
    pub fn encode(self: Base64, allocator: std.mem.Allocator, input: []const u8) ![]u8 {
        if (input.len == 0) {
            return "";
        }

        const n_out = try encoded_size(input);
        var out = try allocator.alloc(u8, n_out);
        var buf = [3]u8{ 0, 0, 0 };
        var count: u8 = 0;
        var iout: u64 = 0;

        for (input, 0..) |_, i| {
            buf[count] = input[i];
            count += 1;
            if (count == 3) {
                out[iout] = try self.charAt(buf[0] >> 2);
                out[iout + 1] = try self.charAt(((buf[0] & 0x03) << 4) + (buf[1] >> 4));
                out[iout + 2] = try self.charAt(((buf[1] & 0x0f) << 2) + (buf[2] >> 6));
                out[iout + 3] = try self.charAt(buf[2] & 0x3f);
                iout += 4;
                count = 0;
            }
        }

        if (count == 1) {
            out[iout] = try self.charAt(buf[0] >> 2);
            out[iout + 1] = try self.charAt((buf[0] & 0x03) << 4);
            out[iout + 2] = '=';
            out[iout + 3] = '=';
        }

        if (count == 2) {
            out[iout] = try self.charAt(buf[0] >> 2);
            out[iout + 1] = try self.charAt(((buf[0] & 0x03) << 4) + (buf[1] >> 4));
            out[iout + 2] = try self.charAt((buf[1] & 0x0f) << 2);
            out[iout + 3] = '=';
            iout += 4;
        }

        return out;
    }

    /// Decode a base 64 encoded string (slice of bytes)
    fn decode(self: Base64, allocator: std.mem.Allocator, input: []const u8) ![]u8 {
        if (input.len == 0)
            return "";

        const n_output = try decoded_size(input);
        var tmp_buffer = [4]u8{ 0, 0, 0, 0 };
        var count: u8 = 0;
        var output_index: u64 = 0;
        var output = try allocator.alloc(u8, n_output);
        @memset(output[0..], 0);

        for (0..input.len) |i| {
            tmp_buffer[count] = try self.charIndex(input[i]);
            count += 1;
            if (count == 4) {
                output[output_index] = (tmp_buffer[0] << 2) + (tmp_buffer[1] >> 4);
                if (tmp_buffer[2] != 64) {
                    output[output_index + 1] = (tmp_buffer[1] << 4) + (tmp_buffer[2] >> 2);
                }
                if (tmp_buffer[3] != 64) {
                    output[output_index + 2] = (tmp_buffer[2] << 6) + tmp_buffer[3];
                }
                output_index += 3;
                count = 0;
            }
        }

        return output;
    }
};

/// compute the length in bytes of the encoded output buffer
fn encoded_size(input: []const u8) !usize {
    if (input.len < 3) {
        return 4;
    }
    const ngroups = try std.math.divCeil(usize, input.len, 3);
    return ngroups * 4;
}

/// compute the length in byutes of the decoded output buffer
fn decoded_size(input: []const u8) !usize {
    if (input.len < 4) {
        return 3;
    }

    const n_groups: usize = try std.math.divFloor(usize, input.len, 4);
    var multiple_groups: usize = n_groups * 3;

    if (std.mem.endsWith(u8, input, "==")) {
        multiple_groups -= 2;
    } else if (std.mem.endsWith(u8, input, "=")) {
        multiple_groups -= 1;
    }
    return multiple_groups;
}

// MARK: - tests

test "stuct initialization" {
    const upper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    const lower = "abcdefghijklmnopqrstuvwxyz";
    const digits_syms = "0123456789+/";
    const b64 = Base64.init();
    try std.testing.expectEqual(b64.table, upper ++ lower ++ digits_syms);
}

test "char_at" {
    const b64 = Base64.init();
    try std.testing.expectEqual(65, b64.charAt(0));
    try std.testing.expectEqual(97, b64.charAt(26));
    try std.testing.expectEqual(48, b64.charAt(52));
    try std.testing.expectEqual(Base64Error.IndexOutOfRange, b64.charAt(64));
    try std.testing.expectEqual(Base64Error.IndexOutOfRange, b64.charAt(128));
}

test "encoded_size" {
    try std.testing.expectEqual(4, encoded_size(""));
    try std.testing.expectEqual(4, encoded_size("1"));
    try std.testing.expectEqual(4, encoded_size("12"));
    try std.testing.expectEqual(4, encoded_size("123"));
    try std.testing.expectEqual(12, encoded_size("123456789"));
    try std.testing.expectEqual(16, encoded_size("123456789AB"));
}

test "decoded_size" {
    try std.testing.expectEqual(1, decoded_size("YQ=="));
    try std.testing.expectEqual(2, decoded_size("YWI="));
    try std.testing.expectEqual(6, decoded_size("YWJmc2Rm"));
}

test "encoding tests" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const b64 = Base64.init();
    try std.testing.expectEqualStrings("YQ==", try b64.encode(allocator, "a"));
    try std.testing.expectEqualStrings("YWI=", try b64.encode(allocator, "ab"));
    try std.testing.expectEqualStrings("YWJj", try b64.encode(allocator, "abc"));
    try std.testing.expectEqualStrings("YWJiYSBjYWRhYmJh", try b64.encode(allocator, "abba cadabba"));
}

test "decoding tests" {
    var gpa = std.heap.DebugAllocator(.{}){};
    const allocator = gpa.allocator();

    const b64 = Base64.init();
    try std.testing.expectEqualStrings("a", try b64.decode(allocator, "YQ=="));
    try std.testing.expectEqualStrings("ab", try b64.decode(allocator, "YWI="));
    try std.testing.expectEqualStrings("abc", try b64.decode(allocator, "YWJj"));
    try std.testing.expectEqualStrings("abba cadabba", try b64.decode(allocator, "YWJiYSBjYWRhYmJh"));
}
