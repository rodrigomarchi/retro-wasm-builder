org 100h
mov dx, msg
mov ah, 9
int 21h
mov ax, 4C00h
int 21h
msg db 'HELLO FROM NASM', 13, 10, '$'
