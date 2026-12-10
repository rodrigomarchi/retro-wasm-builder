org 0x0100
mov dx,msg
mov ah,0x09
int 0x21
mov ax,0x4c00
int 0x21
msg: db "HELLO FROM TINYASM",13,10,"$"
