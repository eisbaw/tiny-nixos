; Minimal BIOS MBR loader for a Linux bzImage + initrd stored as raw sectors.
; Linux x86 boot protocol >= 2.03: real-mode setup at 0x90000, protected-mode kernel at 1 MiB,
; initrd at the top of RAM (below initrd_addr_max), command line at 0x9e000.
; Build-time parameters (nasm -D): KERNEL_LBA, KERNEL_SECTORS, INITRD_LBA, INITRD_SECTORS, INITRD_SIZE.
; The command line comes from cmdline.inc (a `db` line). Requires INT 13h extensions and INT 15h E801/87h.

bits 16
org 0x7c00

SETUP_SEG equ 0x9000                 ; real-mode kernel (boot sector + setup) at 0x90000
BUF_SEG   equ 0x1000                 ; bounce buffer at 0x10000 for data destined above 1 MiB
CHUNK     equ 64                     ; sectors per read (32 KiB)

start:
    cli
    xor ax, ax
    mov ds, ax
    mov ss, ax
    mov sp, 0x7c00
    sti
    mov [drive], dl
    in al, 0x92                      ; fast A20
    or al, 2
    out 0x92, al

    ; real-mode part: read 64 sectors (32 KiB covers boot sector + setup) to 0x90000
    mov word [dap_seg], SETUP_SEG
    mov dword [dap_lba], KERNEL_LBA
    mov word [dap_cnt], CHUNK
    call read

    ; protected-mode part: starts at sector setup_sects + 1
    push SETUP_SEG
    pop es
    movzx eax, byte [es:0x1f1]       ; setup_sects
    inc ax
    mov si, KERNEL_SECTORS
    sub si, ax                       ; si = sectors to move
    add eax, KERNEL_LBA
    mov edi, 0x100000                ; destination: 1 MiB
    call copy_high

    ; initrd at (top of RAM - size) & ~0xfff, top from E801 (64 KiB blocks above 16 MiB)
    mov ax, 0xe801
    int 0x15
    or bx, bx
    jnz .have
    mov bx, dx
.have:
    movzx edi, bx
    shl edi, 16
    add edi, 0x1000000 - INITRD_SIZE
    and di, 0xf000
    push SETUP_SEG
    pop es
    mov [es:0x218], edi              ; ramdisk_image
    mov dword [es:0x21c], INITRD_SIZE ; ramdisk_size
    mov eax, INITRD_LBA
    mov si, INITRD_SECTORS
    call copy_high

    ; boot header: loader type, heap, command line
    push SETUP_SEG
    pop es
    mov byte [es:0x210], 0xff        ; type_of_loader: undefined
    or byte [es:0x211], 0x80         ; loadflags: CAN_USE_HEAP
    mov word [es:0x224], 0xde00      ; heap_end_ptr
    mov dword [es:0x228], 0x9e000    ; cmd_line_ptr
    mov si, cmdline
    mov di, 0xe000
    mov cx, cmdline_end - cmdline
    rep movsb

    cli
    mov ax, SETUP_SEG
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov sp, 0xe000
    jmp SETUP_SEG + 0x20:0

; copy_high: read si sectors from LBA eax and move them to linear address edi
copy_high:
    mov word [dap_seg], BUF_SEG
.loop:
    mov cx, CHUNK
    cmp si, cx
    jae .full
    mov cx, si
.full:
    mov [dap_cnt], cx
    mov [dap_lba], eax
    pusha
    call read
    popa
    ; INT 15h AH=87h: move cx*256 words from 0x10000 to edi
    mov ebx, edi
    mov [gdt_dst + 2], bx            ; base 0..15
    shr ebx, 16
    mov [gdt_dst + 4], bl            ; base 16..23
    mov [gdt_dst + 7], bh            ; base 24..31
    push es
    push ds
    pop es
    push eax
    push si
    push cx
    shl cx, 8                        ; words
    mov si, gdt
    mov ah, 0x87
    int 0x15
    pop cx
    pop si
    pop eax
    pop es
    movzx edx, cx
    add eax, edx                     ; next LBA
    shl edx, 9
    add edi, edx                     ; next destination
    sub si, cx
    jnz .loop
    ret

read:
    mov si, dap
    mov dl, [drive]
    mov ah, 0x42
    int 0x13
    jc $                             ; hang on disk error
    ret

drive: db 0
dap:
    db 0x10, 0
dap_cnt: dw 0
    dw 0                             ; offset
dap_seg: dw 0
dap_lba: dd 0, 0

; GDT for INT 15h AH=87h: null, null, source, destination, BIOS, BIOS
gdt:
    times 16 db 0
    dw 0xffff, 0x0000                ; source: 0x010000, limit 64 KiB
    db 0x01, 0x93, 0, 0
gdt_dst:
    dw 0xffff, 0x0000
    db 0x00, 0x93, 0, 0
    times 16 db 0

cmdline:
%include "cmdline.inc"
cmdline_end:

times 440 - ($ - $$) db 0           ; must not overflow into the disk signature / partition table
