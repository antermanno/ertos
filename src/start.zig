const interrupts = @import("interrupt.zig");
const ertos = @import("ertos.zig");
const init_millis = ertos.time.init_millis;

pub fn init() void {

    // disable global interrupts during initialization
    ertos.interrupt.cli();
    defer ertos.interrupt.sei();

    // clear bss write initialized vars to ram
    ertos.clear_bss();
    // ertos.copy_data_to_ram();

    init_millis(ertos.board.CPU_FREQ);
}

fn vector_table() linksection(".vectors") callconv(.naked) noreturn {
    asm volatile (interrupts.generate_vector_table(.jmp));
}

pub fn export_startup_logic() void {
    @export(&vector_table, .{
        .name = "_start",
    });
}
