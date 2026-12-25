const std = @import("std");
const ertos = @import("ertos");
const init_millis = ertos.time.init_millis;

const reg = ertos.board.reg;
const uart = ertos.uart;

const DDRB = reg.PORTB.DDRB;
const PORTB = reg.PORTB.PORTB;
const PINB = reg.PORTB.PINB;

comptime {
    ertos.start.export_startup_logic();
}

pub const interrupts = struct {};

var current_task: *Task = undefined;
var task_head: ?*Task = null;
const MAX_TASK = 2;

const Task = extern struct {
    sp: usize,
    // status: Status,
    next: ?*Task = null,
    // task_data: usize,

    var tasks: [MAX_TASK + 1]Task = undefined;
    var next_task: u8 = 0;

    const Status = enum(u8) {
        ready,
        waiting,
    };

    pub fn init(comptime task_fn: fn () void, stack: []u8) void {

        // find the top of the stack and set up
        // initial gpreg and sreg values as well as return address
        stack[stack.len - 2] = hi8(@intFromPtr(&task_fn));
        stack[stack.len - 1] = lo8(@intFromPtr(&task_fn));
        for (0..32) |i| stack[stack.len - 3 - i] = 0;
        // ertos.memset(stack[stack.len - 32 ..][0..32], 0);
        // stack[stack.len - 33] = 0x80;
        stack[stack.len - 35] = 0x80;

        // init a Task
        var tcb: *Task = &tasks[next_task];
        next_task += 1;

        tcb.sp = @intFromPtr(&stack[stack.len - 36]);

        // prepend the task to the priority queue
        if (task_head) |head| tcb.next = head;
        task_head = tcb;
    }
};

fn lo8(word: usize) u8 {
    return @intCast(word & 0xFF);
}
fn hi8(word: usize) u8 {
    return @intCast(word >> 8 & 0xFF);
}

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
                task_head = &Task.tasks[1];
                schedule();
            },
            2 => {
                // schedule the other task
                task_id = 1;
                task_head = &Task.tasks[2];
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
            task_head = &Task.tasks[0];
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
            task_head = &Task.tasks[0];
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

noinline fn dispatch(task: *Task) void {

    // const current_task_sp = @intFromPtr(&current_task.sp);
    // const current_task_base = @intFromPtr(current_task);

    asm volatile (push_all ++
            \\ 
            \\ in r0, __SREG__
            \\ push r0
            \\ lds r28, %[current_task]
            \\ lds r29, %[current_task]+1
            \\ sbiw r28, 0                      ; null check in the w register (r24:r25)
            \\ breq 1f                          ; if is null skip the following sequence
            \\ in r0, __SP_L__                  ; saving stack ptr to currently active task
            \\ std Y+%[offset_lo], r0
            \\ in r0, __SP_H__
            \\ std Y+%[offset_hi], r0
            \\ 1:                               ; dispatching
            \\ sts %[current_task], r30         ; set current task from from z pointer
            \\ sts %[current_task]+1, r31
            \\ 
            \\ ldd r0, Z+%[offset_lo]           ; load sp from sp field from the task Z points to
            \\ out __SP_L__, r0                 ; that is the new task
            \\ ldd r0, Z+%[offset_hi]
            \\ out __SP_H__, r0
            \\
            \\ pop r31                          ; status into r31: andi requires register above 15
            \\ bst r31, %[I]                    ; we don't want to enable interrupts just yet, so store the interrupt status in T
            \\ bld r31, %[T]                    ; flag is on the call clobber list and tasks are only blocked as a result of a function call
            \\ andi r31, %[nI_MASK]             ; I is now stored in T, so clear I
            \\ out __SREG__, r31 
            \\
        ++ pop_all ++
            \\
            \\ brtc 2f                          ; if the T flag is clear, do the non-interrupt enable return
            \\ reti
            \\ 2:
            \\ ret
        :
        : [current_task] "i" (&current_task),
          [next_task] "z" (task),
          [offset_lo] "I" (@offsetOf(Task, "sp")),
          [offset_hi] "I" (@offsetOf(Task, "sp") + 1),
          [I] "i" (7),
          [T] "i" (6),
          [nI_MASK] "i" (~@as(u8, 1 << 7)),
    );
}

export var idle_task_stack: [128]u8 = undefined;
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
    const task = task_head.?;

    dispatch(task);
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

const push_all =
    \\ push r31
    \\ push r30
    \\ push r29
    \\ push r28
    \\ push r27
    \\ push r26
    \\ push r25
    \\ push r24
    \\ push r23
    \\ push r22
    \\ push r21
    \\ push r20
    \\ push r19
    \\ push r18
    \\ push r17
    \\ push r16
    \\ push r15
    \\ push r14
    \\ push r13
    \\ push r12
    \\ push r11
    \\ push r10
    \\ push r9 
    \\ push r8 
    \\ push r7 
    \\ push r6 
    \\ push r5 
    \\ push r4 
    \\ push r3 
    \\ push r2 
    \\ push r1 
    \\ push r0
;

const pop_all =
    \\ pop  r0 
    \\ pop  r1 
    \\ pop  r2 
    \\ pop  r3 
    \\ pop  r4 
    \\ pop  r5 
    \\ pop  r6 
    \\ pop  r7 
    \\ pop  r8 
    \\ pop  r9 
    \\ pop  r10
    \\ pop  r11
    \\ pop  r12
    \\ pop  r13
    \\ pop  r14
    \\ pop  r15
    \\ pop  r16
    \\ pop  r17
    \\ pop  r18
    \\ pop  r19
    \\ pop  r20
    \\ pop  r21
    \\ pop  r22
    \\ pop  r23
    \\ pop  r24
    \\ pop  r25
    \\ pop  r26
    \\ pop  r27
    \\ pop  r28
    \\ pop  r29
    \\ pop  r30
    \\ pop  r31
;
