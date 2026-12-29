//! Root of the easybuild-workflow-template fuzz tests.
//! `zig build test` replays the seed inputs.
//! `zig build fuzz` runs these tests in safe optimization under a bounded `--fuzz` limit.
test {
    _ = @import("fuzz_stack_test.zig");
    _ = @import("fuzz_listing_test.zig");
}
