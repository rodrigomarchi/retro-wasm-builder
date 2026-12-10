; A launcher in C:\FDOS\LINKS: starts the program whose full path follows this
; code (the build appends it, NUL-terminated), with the command line it was
; given, and exits with that program's exit code.
;
; A batch-file launcher would do the same but loses what a batch cannot pass
; on: redirection (PROG < IN > OUT applies to the batch, not to the program
; it runs) and being run from another batch without CALL. A .COM started by
; EXEC inherits the open handles, so redirection and pipes reach the program.
;
; Assemble with: nasm -f bin -o LAUNCH.BIN LAUNCH.ASM

        org     100h

start:
        ; A .COM owns all free memory: keep 64 KiB (code, stack) and give the
        ; rest back, or EXEC has nothing to load the program into.
        mov     sp, 0FFFEh
        mov     ah, 4Ah
        mov     bx, 1000h
        int     21h

        ; EXEC parameter block: inherit the environment, pass on our command
        ; tail (PSP:80h) and the two FCBs DOS parsed from it (PSP:5Ch, 6Ch).
        mov     [params + 4], cs
        mov     [params + 8], cs
        mov     [params + 12], cs
        mov     dx, target
        mov     bx, params
        mov     ax, 4B00h
        int     21h

        ; EXEC may leave every register but CS:IP undefined: restore ours.
        mov     bx, cs
        mov     ds, bx
        mov     es, bx
        cli
        mov     ss, bx
        mov     sp, 0FFFEh
        sti
        jc      failed

        mov     ah, 4Dh                 ; the program's exit code
        int     21h
        mov     ah, 4Ch
        int     21h

failed:
        ; "Cannot start <path> (DOS error N)", N in decimal, then exit 1.
        push    ax
        mov     dx, cannot
        mov     ah, 9
        int     21h
        mov     si, target
.path:  lodsb
        or      al, al
        jz      .code
        mov     dl, al
        mov     ah, 2
        int     21h
        jmp     .path
.code:  mov     dx, error
        mov     ah, 9
        int     21h
        pop     ax
        xor     ah, ah
        mov     bl, 10
        div     bl                      ; AL = tens, AH = units (codes < 100)
        push    ax
        add     al, '0'
        mov     dl, al
        mov     ah, 2
        int     21h
        pop     ax
        mov     dl, ah
        add     dl, '0'
        mov     ah, 2
        int     21h
        mov     dx, close
        mov     ah, 9
        int     21h
        mov     ax, 4C01h
        int     21h

cannot  db      'Cannot start $'
error   db      ' (DOS error $'
close   db      ')', 13, 10, '$'

params  dw      0                       ; environment: the caller's
        dw      80h, 0                  ; command tail
        dw      5Ch, 0                  ; first FCB
        dw      6Ch, 0                  ; second FCB

target:                                 ; the build appends 'C:\PATH\PROG.EXE', 0
