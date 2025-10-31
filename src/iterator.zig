const std = @import("std");
const ffi = @import("ffi.zig");
const errors = @import("errors.zig");
const Database = @import("database.zig");

pub const IteratorOptions = struct {
    lower_bound: ?[]const u8 = null, // inclusive
    upper_bound: ?[]const u8 = null, // exclusive

    pub fn configure(opts: IteratorOptions, handle: *ffi.c.struct_rocksdb_readoptions_t) void {
        if (opts.lower_bound) |lower| {
            ffi.c.rocksdb_readoptions_set_iterate_lower_bound(handle, lower.ptr, lower.len);
        }

        if (opts.upper_bound) |upper| {
            ffi.c.rocksdb_readoptions_set_iterate_upper_bound(handle, upper.ptr, upper.len);
        }
    }
};

const Iterator = @This();

handle: *ffi.c.rocksdb_iterator_t,
read_options: *ffi.c.rocksdb_readoptions_t,

pub fn init(db: *Database, options: IteratorOptions) errors.Error!Iterator {
    const read_options = try ffi.create_read_options();
    errdefer ffi.c.rocksdb_readoptions_destroy(read_options);

    options.configure(read_options);

    const iterator = ffi.c.rocksdb_create_iterator(db.handle, read_options) orelse return errors.Error.Unknown;

    return Iterator{
        .handle = iterator,
        .read_options = read_options,
    };
}

pub fn destroy(self: *Iterator) void {
    ffi.c.rocksdb_iter_destroy(self.handle);
    ffi.c.rocksdb_readoptions_destroy(self.read_options);
}

pub fn valid(self: *Iterator) bool {
    return ffi.c.rocksdb_iter_valid(self.handle) == 1;
}

pub fn seek(self: *Iterator, needle: []const u8) void {
    ffi.c.rocksdb_iter_seek(self.handle, needle.ptr, needle.len);
}

pub fn seek_for_prev(self: *Iterator, needle: []const u8) void {
    ffi.c.rocksdb_iter_seek_for_prev(self.handle, needle.ptr, needle.len);
}

pub fn seek_to_first(self: *Iterator) void {
    ffi.c.rocksdb_iter_seek_to_first(self.handle);
}

pub fn seek_to_last(self: *Iterator) void {
    ffi.c.rocksdb_iter_seek_to_last(self.handle);
}

pub fn next(self: *Iterator) void {
    ffi.c.rocksdb_iter_next(self.handle);
}

pub fn prev(self: *Iterator) void {
    ffi.c.rocksdb_iter_prev(self.handle);
}

pub fn key(self: *Iterator) []const u8 {
    std.debug.assert(self.valid());
    var key_len: usize = 0;
    const key_ptr = ffi.c.rocksdb_iter_key(self.handle, &key_len);
    return key_ptr[0..key_len];
}

pub fn value(self: *Iterator) []const u8 {
    std.debug.assert(self.valid());
    var value_len: usize = 0;
    const value_ptr = ffi.c.rocksdb_iter_value(self.handle, &value_len);
    return value_ptr[0..value_len];
}

pub fn get_error(self: *Iterator) errors.Error!void {
    var err: [*c]u8 = null;
    ffi.c.rocksdb_iter_get_error(self.handle, &err);
    try ffi.check_err(err);
}

const testing = std.testing;

fn tmp_db_path(allocator: std.mem.Allocator, tmp_dir: std.testing.TmpDir) ![:0]const u8 {
    const tmp_dir_path = try tmp_dir.parent_dir.realpathAlloc(allocator, &tmp_dir.sub_path);
    defer allocator.free(tmp_dir_path);

    return try std.fs.path.joinZ(allocator, &[_][]const u8{ tmp_dir_path, "test.db" });
}

test "iterator respects bounds" {
    var tmp_dir = testing.tmpDir(.{});
    defer tmp_dir.cleanup();
    const db_path = try tmp_db_path(std.testing.allocator, tmp_dir);
    defer std.testing.allocator.free(db_path);

    var db = try Database.open(db_path, .{});
    defer db.close();

    try db.put("k01", "north");
    try db.put("k02", "east");
    try db.put("k10", "south");
    try db.put("k20", "west");

    var iter = try init(&db, .{
        .lower_bound = "k02",
        .upper_bound = "k20",
    });
    defer iter.destroy();

    iter.seek_to_first();
    try testing.expect(iter.valid());
    try testing.expectEqualStrings("k02", iter.key());
    try testing.expectEqualStrings("east", iter.value());

    iter.next();
    try testing.expect(iter.valid());
    try testing.expectEqualStrings("k10", iter.key());
    try testing.expectEqualStrings("south", iter.value());

    iter.next();
    try testing.expect(!iter.valid());
}
