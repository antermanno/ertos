const ertos = @import("ertos.zig");
const lo8 = ertos.lo8;
const hi8 = ertos.hi8;

pub var current_task: *Task = undefined;
pub var task_head: ?*Task = null;
pub const MAX_TASK = 2;

pub const Task = extern struct {
    sp: usize,
    status: Status,
    next: ?*Task = null,
    // task_data: usize,

    pub var tasks: [MAX_TASK + 1]Task = undefined;
    var next_task: u8 = 0;

    const Status = enum(u8) {
        ready,
        waiting,
    };

    pub const Handle = struct {
        raw: u8,

        pub fn getTaskPtrRaw(self: Handle) *Task {
            return &tasks[self.raw];
        }

        pub fn getTaskPtr(self: Handle) ?*Task {
            const idx = self.raw;
            if (idx < 0 or idx >= next_task) return null;
            return self.toTaskPtrRaw();
        }

        pub fn fromInt(handle_int: u8) Handle {
            return .{ .raw = handle_int };
        }
    };

    pub fn init(comptime task_fn: fn () void, stack: []u8) Handle {

        // find the top of the stack and set up
        // initial gpreg and sreg values as well as return address
        stack[stack.len - 2] = hi8(@intFromPtr(&task_fn));
        stack[stack.len - 1] = lo8(@intFromPtr(&task_fn));
        for (0..32) |i| stack[stack.len - 3 - i] = 0;
        stack[stack.len - 35] = 0x80;

        // init a Task
        var tcb: *Task = &tasks[next_task];
        const handle = next_task;
        next_task += 1;

        tcb.sp = @intFromPtr(&stack[stack.len - 36]);
        tcb.status = .ready;

        // prepend the task to the priority queue
        if (task_head) |head| tcb.next = head;
        task_head = tcb;

        return .{ .raw = handle };
    }
};

pub noinline fn dispatch(task: *Task) void {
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
