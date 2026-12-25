define hook-stop
  set $sreg_val = *(unsigned char*)0x80005f
  printf "----------------------------------------------------------------\n"
  printf "PC: 0x%04x  |  SP: 0x%04x  |  SREG: 0x%02x [ ", (int)$pc, (int)$sp & 0xffff, $sreg_val
  if ($sreg_val & 0x80)
    printf "I "
  else
    printf "- "
  end
  if ($sreg_val & 0x40)
    printf "T "
  else
    printf "- "
  end
  if ($sreg_val & 0x20)
    printf "H "
  else
    printf "- "
  end
  if ($sreg_val & 0x10)
    printf "S "
  else
    printf "- "
  end
  if ($sreg_val & 0x08)
    printf "V "
  else
    printf "- "
  end
  if ($sreg_val & 0x04)
    printf "N "
  else
    printf "- "
  end
  if ($sreg_val & 0x02)
    printf "Z "
  else
    printf "- "
  end
  if ($sreg_val & 0x01)
    printf "C "
  else
    printf "- "
  end
  printf "]\n"
  printf "----------------------------------------------------------------\n"
  printf "r0-r7:   %02x %02x %02x %02x  %02x %02x %02x %02x\n", $r0, $r1, $r2, $r3, $r4, $r5, $r6, $r7
  printf "r8-r15:  %02x %02x %02x %02x  %02x %02x %02x %02x\n", $r8, $r9, $r10, $r11, $r12, $r13, $r14, $r15
  printf "r16-r23: %02x %02x %02x %02x  %02x %02x %02x %02x\n", $r16, $r17, $r18, $r19, $r20, $r21, $r22, $r23
  printf "r24-r31: %02x %02x %02x %02x  %02x %02x %02x %02x\n", $r24, $r25, $r26, $r27, $r28, $r29, $r30, $r31
  printf "X(r27:26): 0x%02x%02x | Y(r29:28): 0x%02x%02x | Z(r31:30): 0x%02x%02x\n", $r27, $r26, $r29, $r28, $r31, $r30
  printf "----------------------------------------------------------------\n"
  x/10i $pc
end
