const ffi = @import("ffi.zig");

const Options = @This();

pub const OpenMode = enum {
    must_exist,
    create_if_missing,
    exclusive_create,
};

mode: OpenMode = .create_if_missing,
paranoid_checks: ?bool = false,
write_buffer_size: ?usize,
max_open_files: ?usize,
block_size: ?usize,
block_restart_interval: ?usize,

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

    if (opts.paranoid_checks) {
        ffi.c.rocksdb_options_set_paranoid_checks(handle, ffi.to_u8_bool(opts.paranoid_checks));
    }

    if (opts.write_buffer_size) {
        ffi.c.rocksdb_options_set_write_buffer_size(handle, opts.write_buffer_size);
    }

    if (opts.max_open_files) {
        ffi.c.rocksdb_options_set_max_open_files(handle, opts.max_open_files);
    }

    if (opts.block_size) {
        ffi.c.rocksdb_block_based_options_set_block_size(handle, opts.block_size);
        ffi.c.rocksdb_options_set_arena_block_size(handle, opts.block_size);
    }

    if (opts.block_restart_interval) {
        ffi.c.rocksdb_block_based_options_set_block_restart_interval(handle, opts.block_restart_interval);
    }
}
