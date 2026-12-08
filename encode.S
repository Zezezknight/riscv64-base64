#include <asm/unistd.h>

    .option norelax

    .data
alpha:
    .ascii "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

inbuf:
    .skip 4096

outbuf:
    .skip 8192

    .text
    .globl _start

_start:
    # s0 - адрес алфавита, s1 - число обработанных байтов
    # s2 - текущий входной байт, s3 - позиция записи, s4 - длина вывода
    la s0, (alpha)
    la s3, (outbuf)

    li a7, __NR_read
    li a0, 0
    la a1, inbuf
    li a2, 4096
    ecall

    # До конца кодирования a0 хранит результат read, a1 - позицию чтения.
    mv s1, zero
    mv s4, zero

.Lencode_next:
    beq s1, a0, .Lfinish_group

    # Позиция байта внутри тройки определяет, какие группы битов готовы.
    li t0, 3
    remu t0, s1, t0
    addi s1, s1, 1
    lbu s2, (a1)

    beqz t0, .Lemit_c0

    li t1, 1
    beq t0, t1, .Lemit_c1

    addi t1, t1, 1
    beq t0, t1, .Lemit_c2_c3

.Lemit_c0:
    # c0 - старшие 6 бит первого байта.
    srli t0, s2, 2
    add t0, s0, t0
    lbu t0, (t0)
    sb t0, (s3)

    addi s3, s3, 1
    addi a1, a1, 1
    addi s4, s4, 1

    j .Lencode_next

.Lemit_c1:
    # c1 - младшие 2 бита первого байта и старшие 4 бита второго.
    lbu t0, -1(a1)
    andi t0, t0, 0x03
    slli t0, t0, 4
    srli t1, s2, 4
    or t0, t0, t1

    add t0, s0, t0
    lbu t0, (t0)
    sb t0, (s3)

    addi s3, s3, 1
    addi a1, a1, 1
    addi s4, s4, 1

    j .Lencode_next

.Lemit_c2_c3:
    # c2 - младшие 4 бита второго байта и старшие 2 бита третьего.
    lbu t0, -1(a1)
    andi t0, t0, 0x0f
    slli t0, t0, 2
    srli t1, s2, 6
    or t0, t0, t1

    add t0, s0, t0
    lbu t0, (t0)
    sb t0, (s3)
    addi s3, s3, 1

    # c3 - младшие 6 бит третьего байта.
    andi t0, s2, 0x3f
    add t0, s0, t0
    lbu t0, (t0)
    sb t0, (s3)

    addi s3, s3, 1
    addi a1, a1, 1
    addi s4, s4, 2

    j .Lencode_next

.Lfinish_group:
    # Остаток от деления длины на 3 задаёт размер хвоста.
    li t0, 3
    remu t0, a0, t0

    li t1, 1
    beq t0, t1, .Ltail_one

    addi t1, t1, 1
    beq t0, t1, .Ltail_two

.Lwrite_output:
    # Добавим в конец вывода \n
    addi s4, s4, 1
    li t0, '\n'
    sb t0, (s3)

    li a7, __NR_write
    li a0, 1
    la a1, outbuf
    mv a2, s4
    ecall

    li a7, __NR_exit
    li a0, 0
    ecall

.Ltail_one:
    # c0 уже записан. Дополняем c1 четырьмя нулевыми битами и ставим ==.
    lbu t0, -1(a1)
    andi t0, t0, 0x03
    slli t0, t0, 4

    add t0, s0, t0
    lbu t0, (t0)
    sb t0, (s3)

    addi s3, s3, 1
    li t0, '='
    sb t0, (s3)

    addi s3, s3, 1
    li t0, '='
    sb t0, (s3)

    addi s4, s4, 3
    addi s3, s3, 1
    j .Lwrite_output

.Ltail_two:
    # c0 и c1 уже записаны. Дополняем c2 двумя нулевыми битами и ставим =.
    lbu t0, -1(a1)
    andi t0, t0, 0x0f
    slli t0, t0, 2

    add t0, s0, t0
    lbu t0, (t0)
    sb t0, (s3)

    addi s3, s3, 1
    li t0, '='
    sb t0, (s3)

    addi s4, s4, 2
    addi s3, s3, 1
    j .Lwrite_output
    