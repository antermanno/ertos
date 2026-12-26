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
const Task = rt.Task;

comptime {
    ertos.start.export_startup_logic();
}

pub const interrupts = struct {};

fn schedulerTask() void {
    // while (true) {}

    while (true) {
        PINB.* = (1 << 3);
        delayShort(500);

        const scheduler: rt.Task.Handle = .fromInt(2);
        const taskA: rt.Task.Handle = .fromInt(1);
        const taskB: rt.Task.Handle = .fromInt(0);

        const tcb_s = scheduler.getTaskPtrRaw();
        const tcb_a = taskA.getTaskPtrRaw();
        const tcb_b = taskB.getTaskPtrRaw();

        tcb_s.status = .waiting;
        tcb_a.status = .ready;
        tcb_b.status = .waiting;

        priority_schedule();
    }
}

fn ledToggle() void {
    var i: u8 = 0;
    while (true) : (i += 1) {
        delayShort(100);
        PINB.* = (1 << 5);
        if (i == 8) {
            i = 0;

            const scheduler: rt.Task.Handle = .fromInt(2);
            const taskA: rt.Task.Handle = .fromInt(1);
            const taskB: rt.Task.Handle = .fromInt(0);

            const tcb_s = scheduler.getTaskPtrRaw();
            const tcb_a = taskA.getTaskPtrRaw();
            const tcb_b = taskB.getTaskPtrRaw();

            tcb_s.status = .waiting;
            tcb_a.status = .waiting;
            tcb_b.status = .ready;

            priority_schedule();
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

            const scheduler: rt.Task.Handle = .fromInt(2);
            const taskA: rt.Task.Handle = .fromInt(1);
            const taskB: rt.Task.Handle = .fromInt(0);

            const tcb_s = scheduler.getTaskPtrRaw();
            const tcb_a = taskA.getTaskPtrRaw();
            const tcb_b = taskB.getTaskPtrRaw();

            tcb_s.status = .ready;
            tcb_a.status = .waiting;
            tcb_b.status = .waiting;
            priority_schedule();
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
        priority_schedule();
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
        priority_schedule();
    }
}

var idle_task_stack: [128]u8 = undefined;
var led_toggle_stack: [128]u8 = undefined;
var led_toggle_copy_stack: [128]u8 = undefined;

export fn main() void {
    DDRB.* |= (1 << 5);
    DDRB.* |= (1 << 4);
    DDRB.* |= (1 << 3);

    _ = Task.init(ledToggleCopy, &led_toggle_copy_stack);
    _ = Task.init(ledToggle, &led_toggle_stack); // lowest prio
    _ = Task.init(schedulerTask, &idle_task_stack); // highest prio
    // TODO: COMPTIME CHECK FOR TOO MANY TASKS
    run();
}

fn run() void {
    priority_schedule();
}

fn delayShort(comptime amount: u32) void {
    var i: u32 = 0;
    const counter: *volatile u32 = &i;
    while (i < 1000 * amount) : (counter.* += 1) {
        asm volatile ("nop");
    }
}

fn priority_schedule() void {
    // tasks have to cooperatively change the task head,
    // and that will be the dispatched task
    // const task = rt.task_head.?;
    PINB.* = (1 << 3);

    var task = rt.task_head;
    while (task) |tcb| {
        if (tcb.status == .ready) break;
        task = tcb.next;
    } else {
        // no task found, should error, for now just return without scheduling
        // write to pinb4
        PINB.* = (1 << 3);
        return;
    }
    // ATOMIC section for dispatching
    {
        const cs = enter_critical_section();
        defer cs.leave();
        rt.dispatch(task.?);
    }
}
