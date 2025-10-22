const std = @import("std");
const errors = @import("errors.zig");

pub const c = @cImport({
    @cInclude("rocksdb/c.h");
});

// https://github.com/facebook/rocksdb/blob/v10.5.1/include/rocksdb/c.h#L40C1-L41C1
//   (4) Bools have the type unsigned char (0 == false; rest == true)
pub fn to_u8_bool(value: bool) u8 {
    return if (value) 1 else 0;
}

pub fn check_err(err_ptr: [*c]u8) errors.Error!void {
    if (err_ptr == null) return;

    const err_any: ?*anyopaque = @ptrCast(err_ptr);
    defer c.rocksdb_free(err_any);

    return errors.parse_rocks_status_message(err_ptr);
}

pub fn create_read_options() errors.Error!*c.rocksdb_readoptions_t {
    return c.rocksdb_readoptions_create() orelse errors.Error.Unknown;
}

pub fn create_write_options() errors.Error!*c.rocksdb_writeoptions_t {
    return c.rocksdb_writeoptions_create() orelse errors.Error.Unknown;
}
