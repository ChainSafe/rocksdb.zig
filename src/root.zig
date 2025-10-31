const std = @import("std");
const errors = @import("errors.zig");

pub const Error = errors.Error;
pub const Options = @import("options.zig");
pub const Database = @import("database.zig");
pub const WriteBatch = @import("write_batch.zig");
pub const Iterator = @import("iterator.zig");
pub const IteratorOptions = @import("iterator.zig").IteratorOptions;
pub const free = @import("database.zig").free;

// As we are using `zig build test` to run tests in each file
// That only evaluates if tests are available on comptime
comptime {
    std.testing.refAllDecls(Database);
    std.testing.refAllDecls(Iterator);
    std.testing.refAllDecls(WriteBatch);
}
