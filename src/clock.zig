const ertos = @import("ertos.zig");
const reg = ertos.board.reg;

const TCCR1B = reg.TC1.TCCR1B;
const TCCR1A = reg.TC1.TCCR1B;
const TIMSK1 = reg.TC1.TIMSK1;

const TCNT1 = reg.TC1.TCNT1;
const OCR1A = reg.TC1.OCR1A;
const TIFR1 = reg.TC1.TIFR1;

pub fn start_clock_one_cycle(f_cpu: u32, ms: u32) bool {
    // Timer1 uses a /1024 prescaler. Keep the calculation wide to avoid overflow.
    const numerator: u64 = @as(u64, f_cpu) * ms;
    const denominator: u64 = 1024 * 1000;

    // Round up so a nonzero requested duration gets at least one timer tick.
    const ticks: u64 = (numerator + denominator - 1) / denominator;
    if (ticks == 0 or ticks > 65_536) return false;
    //
    // ertos.interrupt.cli();
    // defer ertos.interrupt.sei();

    // Stop the timer and disable its compare-A interrupt while configuring it.
    TCCR1B.modify(.{ .CS1 = 0b000 });
    TIMSK1.modify(.{ .OCIE1A = 0 });

    // CTC mode (WGM13:0 = 0100); counter runs from 0 through OCR1A.
    TCCR1A.modify(.{ .WGM1 = 0b00 });
    TCCR1B.modify(.{ .WGM1 = 0b01 });

    TCNT1.* = 0;
    OCR1A.* = @intCast(ticks - 1);

    // OCF1A is write-one-to-clear. Use the register's raw write API
    // rather than modify, which may read/modify/write the flag register.
    TIFR1.write_raw(1 << 1);

    // Start Timer1 with prescaler /1024.
    TIMSK1.modify(.{ .OCIE1A = 1 });
    TCCR1B.modify(.{ .CS1 = 0b101 });

    return true;
}
