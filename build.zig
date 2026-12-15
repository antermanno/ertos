const std = @import("std");

pub fn build(b: *std.Build) void {
    // For now the repo can only build atmega328p;
    // the most popular beginner microcontroller, source : ME
    // TODO: allow for other microcontrollers, next in line attiny80 ()
    const target = b.resolveTargetQuery(.{
        .cpu_arch = .avr,
        .os_tag = .freestanding,
        .cpu_model = .{
            .explicit = &std.Target.avr.cpu.atmega328p,
        },
    });

    // For microcontrollers we alway build small, flash is expensive
    const optimize: std.builtin.Optimize = .small;

    // arduinoz module that we will import in our main file
    const ertos = b.addModule("arduinoz", .{
        .root_source_file = b.path("src/ertos.zig"),
        .target = target,
        .optimize = optimize,
    });

    const exe = b.addExecutable(.{
        .name = "firmware.elf",
        .root_module = b.createModule(.{
            .root_source_file = b.path("example/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "ertos", .module = ertos },
            },
        }),
    });
    // We get rid of zig compiler runtime, too chonky to fit
    // to fit on a small MCU
    exe.bundle_compiler_rt = false;
    exe.bundle_ubsan_rt = false;
    // The holy linker script
    // TODO: add linker-scripts with bootloader
    exe.setLinkerScript(b.path("linker/link.ld"));

    // avr-objcopy -j .text -j .data -O ihex blinky.elf blinky.hex
    const strip_command = b.addSystemCommand(&.{
        "llvm-objcopy",
        "-j",
        ".text",
        "-j",
        ".data",
        "-O",
        "ihex",
    });
    strip_command.addFileArg(exe.getEmittedBin());
    const binary = strip_command.addOutputFileArg("firmware.hex");

    const install_hex = b.addInstallFile(binary, "firmware/firmware.hex");
    b.getInstallStep().dependOn(&install_hex.step);

    var emit_asm = b.option(
        bool,
        "emit-asm",
        "Generate assembly in [prefix-dir]/firmware",
    ) orelse false;

    var emit_elf = b.option(
        bool,
        "emit-elf",
        "Generate elf file in [prefix-dir]/firmware",
    ) orelse false;

    const no_debug = b.option(
        bool,
        "no-debug",
        "Generate both asm and elf for debug purposes",
    ) orelse false;

    if (!no_debug) {
        emit_asm = true;
        emit_elf = true;
    }

    if (emit_asm) {
        // Install Assembly
        const assembly = exe.getEmittedAsm();

        const install_asm = b.addInstallFile(assembly, "firmware/firmware.S");
        b.getInstallStep().dependOn(&install_asm.step);
    }
    if (emit_elf) {
        const elf_file = exe.getEmittedBin();

        const install_elf = b.addInstallFile(elf_file, "firmware/firmware.elf");
        b.getInstallStep().dependOn(&install_elf.step);
    }

    const upload_cmd = b.addSystemCommand(&.{
        "avrdude",
        "-C",
    });
    upload_cmd.addFileArg(b.path("tools/avrdude/avrdude.conf"));
    upload_cmd.addArgs(&.{
        "-p",
        "atmega328p",
        "-c",
        "arduino",
        "-P",
        "COM4",
        "-b",
        "115200",
        "-U",
        // TODO: MAKE a module to format avrdude commands
        "flash:w:zig-out/firmware/firmware.hex:i",
    });

    // Upload only after the hex has been installed
    upload_cmd.step.dependOn(&install_hex.step);

    // `zig build upload`
    const upload_step = b.step("upload", "Build and upload the firmware");
    upload_step.dependOn(&upload_cmd.step);
}
