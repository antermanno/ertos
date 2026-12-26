const ertos = @import("ertos.zig");
const reg = ertos.board.reg;
// sleep.zig — illustrative register/API names; adapt to your AVR bindings.
//
const SMCR = reg.CPU.SMCR;
pub const SleepMode = enum(u3) {
    idle = 0x0,
    adc = 0x1,
    power_Down = 0x2,
    power_save = 0x3,
    standby = 0x6,
    extended_standby = 0x7,
};

pub fn configure_sleep(mode: SleepMode) void {
    SMCR.modify(.{
        .SM = @backingInt(mode),
        .SE = 0,
    });
}

pub inline fn sleep_isn() void {
    asm volatile ("sleep");
}

pub fn sleep() void {
    ertos.interrupt.cli();
    reg.CPU.SMCR.modify(.{ .SE = 1 });

    // AVR idiom: enable interrupts immediately before sleeping.
    ertos.interrupt.sei();
    ertos.sleep.sleep_isn();
    // I interrupt during sleep
    // i go into an interrupt
    // i switch task !!!
    // i return from interrupt in another task without deactivating sleep!!!
    // FIX: Global sleep state tracking?

    reg.CPU.SMCR.modify(.{ .SE = 0 });
}
