const std = @import("std");
const assert = std.debug.assert;
pub const interrupt = @import("interrupt.zig");
pub const start = @import("start.zig");
pub const board = @import("atmega328p.zig");
pub const time = @import("utils/millis.zig");
pub const uart = @import("utils/uart.zig");
pub const runtime = @import("rt.zig");
pub const clock = @import("clock.zig");
pub const sleep = @import("sleep.zig");

pub inline fn copy_data_to_ram() void {
    asm volatile (
        \\  ; load Z register with the address of the data in flash
        \\  ldi r30, lo8(__data_load_start)
        \\  ldi r31, hi8(__data_load_start)
        \\  ; load X register with address of the data in ram
        \\  ldi r26, lo8(__data_start)
        \\  ldi r27, hi8(__data_start)
        \\  ; load address of end of the data in ram
        \\  ldi r24, lo8(__data_end)
        \\  ldi r25, hi8(__data_end)
        \\  rjmp .L2
        \\
        \\.L1:
        \\  lpm r18, Z+ ; copy from Z into r18 and increment Z
        \\  st X+, r18  ; store r18 at location X and increment X
        \\
        \\.L2:
        \\  cp r26, r24
        \\  cpc r27, r25 ; check and branch if we are at the end of data
        \\  brne .L1
    );
    // Probably a good idea to add clobbers here, but compiler doesn't seem to care
}

pub inline fn clear_bss() void {
    asm volatile (
        \\  ; load X register with the beginning of bss section
        \\  ldi r26, lo8(__bss_start)
        \\  ldi r27, hi8(__bss_start)
        \\  ; load end of the bss in registers
        \\  ldi r24, lo8(__bss_end)
        \\  ldi r25, hi8(__bss_end)
        \\  ldi r18, 0x00
        \\  rjmp .L4
        \\
        \\.L3:
        \\  st X+, r18
        \\
        \\.L4:
        \\  cp r26, r24
        \\  cpc r27, r25 ; check and branch if we are at the end of bss
        \\  brne .L3
    );
    // Probably a good idea to add clobbers here, but compiler doesn't seem to care
}

// INLINE ASM IS BAD IF IT HAS MULTIPLE LABELS, and occurs in more than in once place
// fn memset_inner(begin: [*]u8, end: [*]u8, elem: u8) void {
//     const end_lo: u8 = @truncate(@intFromPtr(end));
//     const end_hi: u8 = @truncate(@intFromPtr(end) >> 8);
//     asm volatile (
//         \\ rjmp .L6
//         \\.L5:
//         \\  st X+, r18
//         \\
//         \\.L6:
//         \\  cp r26, r24
//         \\  cpc r27, r25 ; check and branch if we are at the end of bss
//         \\  brne .L5
//         :
//         : [begin] "x" (begin),
//           [end_lo] "{r24}" (end_lo),
//           [end_hi] "{r25}" (end_hi),
//           [elem] "{r18}" (elem),
//     );
// }

pub fn memcpy(dest: []u8, src: []u8) void {
    // make sure the memories have the same length
    for (dest, src) |*dest_elem, src_elem| dest_elem.* = src_elem;
}

pub fn memset(dest: []u8, elem: u8) void {
    for (dest) |*byte| byte.* = elem;
}

pub fn zero_init_stack(stack: []u8) void {
    memset(stack[0..], 0);
}

pub fn lo8(word: usize) u8 {
    return @intCast(word & 0xFF);
}
pub fn hi8(word: usize) u8 {
    return @intCast(word >> 8 & 0xFF);
}
