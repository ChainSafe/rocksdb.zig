const ffi = @import("ffi.zig");

const Options = @This();

pub const OpenMode = enum {
    must_exist,
    create_if_missing,
    exclusive_create,
};

mode: OpenMode = .create_if_missing,

pub fn configure(opts: Options, handle: *ffi.c.rocksdb_options_t) void {
    const create_if_missing = switch (opts.mode) {
        .must_exist => false,
        .create_if_missing, .exclusive_create => true,
    };

    const error_if_exists = switch (opts.mode) {
        .exclusive_create => true,
        else => false,
    };

    ffi.c.rocksdb_options_set_create_if_missing(handle, ffi.to_u8_bool(create_if_missing));
    ffi.c.rocksdb_options_set_error_if_exists(handle, ffi.to_u8_bool(error_if_exists));
}
