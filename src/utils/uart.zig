const ertos = @import("../ertos.zig");
const board = ertos.board;
const reg = board.reg;

const sei = ertos.interrupt.sei;
const cli = ertos.interrupt.cli;
pub const CPU_FREQ = board.CPU_FREQ;

pub fn init(comptime baud: comptime_int) void {
    // Set baudrate
    reg.USART0.UBRR0.* = (CPU_FREQ / (8 * baud)) - 1;

    // Default uart settings are 8n1, so no need to change them!
    reg.USART0.UCSR0A.modify(.{ .U2X0 = 1 });

    // Enable transmitter!
    reg.USART0.UCSR0B.modify(.{ .TXEN0 = 1 });
}

pub fn write(data: []const u8) void {
    for (data) |ch| {
        write_ch(ch);
    }

    // Wait till we are actually done sending
    while (reg.USART0.UCSR0A.read().TXC0 != 1) {}
}

pub fn write_ch(ch: u8) void {
    // Wait till the transmit buffer is empty
    while (reg.USART0.UCSR0A.read().UDRE0 != 1) {}

    reg.USART0.UDR0.* = ch;
}
