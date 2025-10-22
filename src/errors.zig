const std = @import("std");

pub const Error = error{
    OutOfMemory,

    // https://github.com/facebook/rocksdb/blob/v10.5.1/util/status.cc
    // These are all errors from the RocksDB
    NotFound,
    Corruption,
    NotSupported,
    InvalidArgument,
    IOError,
    MergeInProgress,
    Incomplete,
    ShutdownInProgress,
    TimedOut,
    Aborted,
    Busy,
    Expired,
    TryAgain,
    CompactionTooLarge,
    ColumnFamilyDropped,
    Unknown,
};

// The RocksDB C API (rocksdb/c.h) does not expose structured error codes rather human readable null terminated strings
//
// https://github.com/facebook/rocksdb/blob/v10.5.1/include/rocksdb/c.h#L30C1-L39C1
//   (3) Errors are represented by a null-terminated c string.  NULL
//   means no error.  All operations that can raise an error are passed
//   a "char** errptr" as the last argument.  One of the following must
//   be true on entry:
//      *errptr == NULL
//      *errptr points to a malloc()ed null-terminated error message
//   On success, a leveldb routine leaves *errptr unchanged.
//   On failure, leveldb frees the old value of *errptr and
//   set *errptr to a malloc()ed error message.
//
// As this API not changed a lot so it's not difficult to verify and match across versions upgrade
// https://github.com/facebook/rocksdb/blob/v10.5.1/util/status.cc
// TODO: Verify the status codes in case of upgrading dependency
//
pub fn parse_rocks_status_message(err_cstr: ?[*:0]const u8) Error!void {
    if (err_cstr == null) return; // OK

    const s = std.mem.span(err_cstr.?);

    // Match prefixes produced by Status::ToString() in util/status.cc
    if (std.mem.startsWith(u8, s, "NotFound: ")) return Error.NotFound;
    if (std.mem.startsWith(u8, s, "Corruption: ")) return Error.Corruption;
    if (std.mem.startsWith(u8, s, "Not implemented: ")) return Error.NotSupported;
    if (std.mem.startsWith(u8, s, "Invalid argument: ")) return Error.InvalidArgument;
    if (std.mem.startsWith(u8, s, "IO error: ")) return Error.IOError;
    if (std.mem.startsWith(u8, s, "Merge in progress: ")) return Error.MergeInProgress;
    if (std.mem.startsWith(u8, s, "Result incomplete: ")) return Error.Incomplete;
    if (std.mem.startsWith(u8, s, "Shutdown in progress: ")) return Error.ShutdownInProgress;
    if (std.mem.startsWith(u8, s, "Operation timed out: ")) return Error.TimedOut;
    if (std.mem.startsWith(u8, s, "Operation aborted: ")) return Error.Aborted;
    if (std.mem.startsWith(u8, s, "Resource busy: ")) return Error.Busy;
    if (std.mem.startsWith(u8, s, "Operation expired: ")) return Error.Expired;
    if (std.mem.startsWith(u8, s, "Operation failed. Try again.: ")) return Error.TryAgain;
    if (std.mem.startsWith(u8, s, "Compaction too large: ")) return Error.CompactionTooLarge;
    if (std.mem.startsWith(u8, s, "Column family dropped: ")) return Error.ColumnFamilyDropped;

    // Fallback seen when code_ is unexpected.
    if (std.mem.startsWith(u8, s, "Unknown code(")) return Error.Unknown;

    // Anything else we don't recognize -> Unknown
    return Error.Unknown;
}
