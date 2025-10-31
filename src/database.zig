const std = @import("std");
const ffi = @import("ffi.zig");
const errors = @import("errors.zig");
const Options = @import("options.zig");
const WriteBatch = @import("write_batch.zig");

const Database = @This();

handle: *ffi.c.rocksdb_t,
options: *ffi.c.rocksdb_options_t,
read_options: *ffi.c.rocksdb_readoptions_t,
write_options: *ffi.c.rocksdb_writeoptions_t,

pub fn open(path: [:0]const u8, options: Options) errors.Error!Database {
    const opts = try ffi.create_db_options();
    errdefer ffi.c.rocksdb_options_destroy(opts);

    options.configure(opts);

    var err: [*c]u8 = null;
    const handle_opt = ffi.c.rocksdb_open(
        opts,
        path.ptr,
        &err,
    );
    try ffi.check_err(err);
    const handle = handle_opt orelse return errors.Error.Unknown;

    const read_options = try ffi.create_read_options();
    errdefer ffi.c.rocksdb_readoptions_destroy(read_options);

    const write_options = try ffi.create_write_options();
    errdefer ffi.c.rocksdb_writeoptions_destroy(write_options);

    return Database{
        .handle = handle,
        .options = opts,
        .read_options = read_options,
        .write_options = write_options,
    };
}

pub fn destroy(path: [:0]const u8) errors.Error!void {
    const opts = try ffi.create_db_options();
    defer ffi.c.rocksdb_options_destroy(opts);

    var err: [*c]u8 = null;
    ffi.c.rocksdb_destroy_db(opts, path.ptr, &err);
    try ffi.check_err(err);
}

pub fn close(db: *Database) void {
    ffi.c.rocksdb_close(db.handle);
    ffi.c.rocksdb_options_destroy(db.options);
    ffi.c.rocksdb_readoptions_destroy(db.read_options);
    ffi.c.rocksdb_writeoptions_destroy(db.write_options);
}

/// Stores a key-value pair in the database.
pub fn put(db: *Database, key: []const u8, value: []const u8) errors.Error!void {
    var err: [*c]u8 = null;
    ffi.c.rocksdb_put(
        db.handle,
        db.write_options,
        key.ptr,
        key.len,
        value.ptr,
        value.len,
        &err,
    );
    try ffi.check_err(err);
}

/// Retrieves the value associated with a key.
/// Returns the value as a slice pointing to C-allocated memory, or null if the key is unknown.
/// Warning: The returned slice must be freed with `free()` to avoid memory leaks.
/// Returns null if the key is unknown.
pub fn get(db: *Database, key: []const u8) errors.Error!?[]const u8 {
    var err: [*c]u8 = null;
    var value_len: usize = 0;

    const value_ptr = ffi.c.rocksdb_get(
        db.handle,
        db.read_options,
        key.ptr,
        key.len,
        &value_len,
        &err,
    );

    try ffi.check_err(err);

    if (value_ptr == null) return null;

    return value_ptr[0..value_len];
}

pub fn delete(db: *Database, key: []const u8) errors.Error!void {
    var err: [*c]u8 = null;

    ffi.c.rocksdb_delete(
        db.handle,
        db.write_options,
        key.ptr,
        key.len,
        &err,
    );
    try ffi.check_err(err);
}

pub fn write(db: *Database, batch: *const WriteBatch) errors.Error!void {
    var err: [*c]u8 = null;

    ffi.c.rocksdb_write(
        db.handle,
        db.write_options,
        batch.handle,
        &err,
    );
    try ffi.check_err(err);
}

/// Frees memory allocated by RocksDB.
/// Use this to free slices returned by functions like `Database.get()`
pub fn free(ptr: [*]const u8) void {
    ffi.c.rocksdb_free(@ptrCast(@constCast(ptr)));
}

const testing = std.testing;

fn tmp_db_path(allocator: std.mem.Allocator, tmp_dir: std.testing.TmpDir) ![:0]const u8 {
    const tmp_dir_path = try tmp_dir.parent_dir.realpathAlloc(allocator, &tmp_dir.sub_path);
    defer allocator.free(tmp_dir_path);

    return try std.fs.path.joinZ(allocator, &[_][]const u8{ tmp_dir_path, "test.db" });
}

test "opens the database connection" {
    var tmp_dir = testing.tmpDir(.{});
    defer tmp_dir.cleanup();
    const db_path = try tmp_db_path(std.testing.allocator, tmp_dir);
    defer std.testing.allocator.free(db_path);

    var db = try open(db_path, .{});
    defer db.close();

    try testing.expect(true);
}

test "put/get/delete" {
    var tmp_dir = testing.tmpDir(.{});
    defer tmp_dir.cleanup();
    const db_path = try tmp_db_path(std.testing.allocator, tmp_dir);
    defer std.testing.allocator.free(db_path);

    var db = try open(db_path, .{});
    defer db.close();

    try db.put("key", "value");
    const value1 = try db.get("key");
    defer if (value1) |bytes| free(bytes.ptr);

    try testing.expect(value1 != null);
    try testing.expectEqualStrings("value", value1.?);

    try db.delete("key");
    const value2 = try db.get("key");
    defer if (value2) |bytes| free(bytes.ptr);

    try testing.expect(value2 == null);
}

test "get not existing key" {
    var tmp_dir = testing.tmpDir(.{});
    defer tmp_dir.cleanup();
    const db_path = try tmp_db_path(std.testing.allocator, tmp_dir);
    defer std.testing.allocator.free(db_path);

    var db = try Database.open(db_path, .{});
    defer db.close();

    const value1 = try db.get("key");
    defer if (value1) |bytes| free(bytes.ptr);
    try testing.expectEqual(value1, null);
}

test "write batch" {
    var tmp_dir = testing.tmpDir(.{});
    defer tmp_dir.cleanup();
    const db_path = try tmp_db_path(std.testing.allocator, tmp_dir);
    defer std.testing.allocator.free(db_path);

    var db = try Database.open(db_path, .{});
    defer db.close();

    var batch = try WriteBatch.init();
    defer batch.destroy();

    batch.put("a", "one");
    batch.put("b", "two");
    try db.write(&batch);

    const value_a = try db.get("a");
    defer if (value_a) |bytes| free(bytes.ptr);
    try testing.expectEqualStrings("one", value_a.?);

    const value_b = try db.get("b");
    defer if (value_b) |bytes| free(bytes.ptr);
    try testing.expectEqualStrings("two", value_b.?);
}
