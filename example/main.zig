const std = @import("std");
const ertos = @import("ertos");

const reg = ertos.board.reg;
const lo8 = ertos.lo8;
const hi8 = ertos.hi8;
const enter_critical_section = ertos.board.enter_critical_section;

const DDRB = reg.PORTB.DDRB;
const PORTB = reg.PORTB.PORTB;
const PINB = reg.PORTB.PINB;

const rt = ertos.runtime;

var current_task = rt.current_task;
const Task = ertos.runtime.Task;

comptime {
    ertos.start.export_startup_logic();
}

pub const interrupts = struct {};

fn schedulerTask() void {
    // while (true) {}

    var task_id: u8 = 1;
    while (true) {
        delayShort(400);
        // PINB.* = (1 << 5);
        switch (task_id) {
            1 => {
                // schedule the other task
                task_id = 2;
                rt.task_head = &Task.tasks[1];
                const cs = enter_critical_section();
                defer cs.leave();
                schedule();
            },
            2 => {
                // schedule the other task
                task_id = 1;
                rt.task_head = &Task.tasks[2];
                const cs = enter_critical_section();
                defer cs.leave();
                schedule();
            },
            else => unreachable,
        }
    }
}

fn ledToggle() void {
    var i: u8 = 0;
    while (true) : (i += 1) {
        delayShort(100);
        PINB.* = (1 << 5);
        if (i == 8) {
            i = 0;
            rt.task_head = &Task.tasks[0];
            schedule();
        }
    }
}

fn ledToggleCopy() void {
    var i: u8 = 0;
    while (true) : (i += 1) {
        delayShort(100);
        PINB.* = (1 << 4);
        if (i == 4) {
            i = 0;
            rt.task_head = &Task.tasks[0];
            schedule();
        }
    }
}
var count: u8 = 0;
fn ledToggleA() void {
    // i have to keep track of idx manually TODO: CHANGE
    // tasks[2].status = .ready;
    // tasks[1].status = .waiting;

    while (true) {
        PORTB.* |= (1 << 5);
        delayShort(400);
        PORTB.* &= ~(@as(u8, 1 << 5));
        delayShort(100);
        schedule();
        count += 1;
        if (count == 3) Task.tasks[1].status = .waiting;
    }
}

fn ledToggleB() void {
    // tasks[1].status = .ready;
    // tasks[2].status = .waiting;
    while (true) {
        PORTB.* |= (1 << 5);
        delayShort(400);
        PORTB.* &= ~(@as(u8, 1 << 5));
        delayShort(400);
        schedule();
    }
}

var idle_task_stack: [128]u8 = undefined;
var led_toggle_stack: [128]u8 = undefined;
var led_toggle_copy_stack: [128]u8 = undefined;

export fn main() void {
    DDRB.* |= (1 << 5);
    DDRB.* |= (1 << 4);

    Task.init(schedulerTask, &idle_task_stack);
    Task.init(ledToggle, &led_toggle_stack);
    Task.init(ledToggleCopy, &led_toggle_copy_stack);
    // TODO: COMPTIME CHECK FOR TOO MANY TASKS
    run();
}

fn run() void {
    schedule();
}

fn delayShort(comptime amount: u32) void {
    var i: u32 = 0;
    const counter: *volatile u32 = &i;
    while (i < 1000 * amount) : (counter.* += 1) {
        asm volatile ("nop");
    }
}

fn schedule() void {
    // tasks have to cooperatively change the task head,
    // and that will be the dispatched task
    ertos.interrupt.cli();
    const task = rt.task_head.?;

    rt.dispatch(task);
    ertos.interrupt.sei();
}

fn memmove(
    dest: [*]u8,
    src: [*]const u8,
    n: usize,
) callconv(.c) [*]u8 {
    if (@intFromPtr(dest) < @intFromPtr(src)) {
        for (0..n) |i| {
            dest[i] = src[i];
        }
    } else {
        var i = n;
        while (i > 0) {
            i -= 1;
            dest[i] = src[i];
        }
    }

    return dest;
}
fn memcpy(
    dest: [*]u8,
    src: [*]const u8,
    n: usize,
) callconv(.c) [*]u8 {
    for (0..n) |i| {
        dest[i] = src[i];
    }

    return dest;
}
