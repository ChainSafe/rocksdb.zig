const ffi = @import("ffi.zig");
const errors = @import("errors.zig");

const WriteBatch = @This();

handle: *ffi.c.rocksdb_writebatch_t,

pub fn init() errors.Error!WriteBatch {
    const handle = ffi.c.rocksdb_writebatch_create() orelse return error.Unknown;

    return WriteBatch{
        .handle = handle,
    };
}

pub fn deinit(self: *WriteBatch) void {
    ffi.c.rocksdb_writebatch_destroy(self.handle);
}

pub fn put(batch: *WriteBatch, key: []const u8, value: []const u8) void {
    ffi.c.rocksdb_writebatch_put(
        batch.handle,
        key.ptr,
        key.len,
        value.ptr,
        value.len,
    );
}

pub fn delete(batch: *WriteBatch, key: []const u8) void {
    ffi.c.rocksdb_writebatch_delete(
        batch.handle,
        key.ptr,
        key.len,
    );
}

pub fn clear(batch: *WriteBatch) void {
    ffi.c.rocksdb_writebatch_clear(batch.handle);
}
