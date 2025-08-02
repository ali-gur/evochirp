# =============================================================
#                     CONSTANT DEFINITIONS
# =============================================================

.equ BUF_SIZE,       256       # Size of input/output buffer
.equ MAX_TOKENS,     1024      # Maximum number of tokens that can be processed
.equ DELIM_LEN,      1         # Length of delimiter (e.g., space or newline)
.equ LABEL_LEN,      6         # Maximum label length (for display like "Token ")
.equ START_INDEX,    1         # Start index for certain loops or processes

# Special pointer to mark the end of number_buf (used in itoa or similar)
.equ number_buf_end, number_buf + 21   # End of numeric buffer (assumed 21 chars max for 64-bit int)


# ============================================================
#                   System Call Macros
# ============================================================

.macro SYSCALL_BASIC num:req, fd:req, buf:req, len:req
    mov   $\num,   %rax            # syscall number (e.g., 1 for write)
    mov   $\fd,    %rdi            # file descriptor (e.g., 1 = stdout)
    lea   \buf(%rip), %rsi         # effective address of buffer
    mov   $\len,   %rdx            # number of bytes to write
    syscall                        # make syscall
.endm

.macro SYSCALL_NULL buf:req, len_reg:req
    lea   \buf(%rip), %rsi         # buffer address
    mov   \len_reg, %rcx           # current length in RCX
    movb  $0, (%rsi,%rcx)          # append null terminator: buf[len] = '\0'
.endm

.macro PRINT_STR lbl:req, len:req
    mov   $1, %rax                 # syscall: write
    mov   $1, %rdi                 # stdout
    lea   \lbl(%rip), %rsi         # load label address
    mov   $\len, %rdx              # string length
    syscall
.endm

.macro PRINT_BUF ptr_reg:req, len_reg:req
    mov   $1, %rax                 # syscall: write
    mov   $1, %rdi                 # stdout
    mov   \ptr_reg, %rsi           # buffer pointer
    mov   \len_reg, %rdx           # length to print
    syscall
.endm

.macro STR_NULL ptr_reg:req, len_reg:req
    movb  $0, (\ptr_reg,\len_reg)  # *(ptr + len) = '\0' (null-terminate)
.endm

# ============================================================
#             Function Prologue / Epilogue Macros
# ============================================================

.macro PUSH_ALL
    push   %rbp                    # save base pointer
    mov    %rsp, %rbp              # establish new stack frame
.endm

.macro POP_ALL
    mov    %rbp, %rsp              # restore stack pointer
    pop    %rbp                    # restore base pointer
.endm

.macro FINISH_HANDLER
    pop    %rax                    # restore saved RAX (or dummy pop if unused)
    POP_ALL                        # restore frame
    ret                            # return to caller
.endm

# ============================================================
#                 List and Memory Access Macros
# ============================================================

.macro GET_NOTE_PREV list_label:req, size_label:req, offset:req, dest_reg:req
    lea    \list_label(%rip), %rsi     # rsi = base of list
    mov    \size_label(%rip), %r15     # r15 = current size
    sub    $\offset, %r15              # r15 = index = size - offset
    movq   (%rsi,%r15,8), %\dest_reg   # dest = list[size - offset]
.endm

.macro GET_LAST_NOTE list_label:req, size_reg:req, dest_reg:req
    lea    \list_label(%rip), %rsi         # rsi = list base
    movq   (%rsi,%\size_reg,8), %\dest_reg # dest = list[size]
.endm

.macro GET_LAST_THREE list_label:req, size_label:req, x:req, y:req, z:req
    lea     \list_label(%rip), %rsi        # rsi = list base
    mov     \size_label(%rip), %r15        # r15 = size
    dec     %r15                           # index = size - 1
    movq    (%rsi,%r15,8), %\z             # z = list[size - 1]
    dec     %r15
    movq    (%rsi,%r15,8), %\y             # y = list[size - 2]
    dec     %r15
    movq    (%rsi,%r15,8), %\x             # x = list[size - 3]
.endm

# ============================================================
#              String and Character Macros
# ============================================================

.macro IS_WHITESPACE reg:req, label:req
    cmp    $' ',  \reg                 # check for space
    je     \label
    cmp    $'\n', \reg                 # check for newline
    je     \label
    cmp    $'\t', \reg                 # check for tab
    je     \label
.endm

.macro STR_COPY src:req, dst:req
1:
    movb   (\src), %al                # AL = *src
    movb   %al,    (\dst)             # *dst = AL
    inc    \src                       # src++
    inc    \dst                       # dst++
    testb  %al,    %al                # check if byte == 0
    jne    1b                         # loop until null terminator
.endm

.macro PRINT_CSTR ptr_reg:req
    mov    $1, %rax                   # syscall: write
    mov    $1, %rdi                   # stdout
    mov    \ptr_reg, %rsi             # pointer to string
    call   strlen                     # length in RAX
    syscall
.endm

# ============================================================
#             Comparison and Branching Macros
# ============================================================

.macro BOUND_CHECK reg:req, min:req, label:req
    mov    \reg(%rip), %r15           # r15 = *(reg)
    cmp    $\min, %r15                # compare to min
    jb     \label                     # jump if below bound
.endm

.macro CHECK_TOKEN_LIMIT idx_reg:req, label:req
    cmp    $MAX_TOKENS, \idx_reg      # if idx >= MAX_TOKENS
    jae    \label                     # jump if exceeded
.endm

.macro CMP_BRANCH lit_label:req, branch_label:req
    lea    \lit_label(%rip), %rsi     # rsi = literal string
    call   strcmp                     # compare to value in rdi
    cmp    $0, %rax
    je     \branch_label              # jump if equal
.endm

# ============================================================
#             Control Flow and Dispatch Macros
# ============================================================

.macro SET_ID val:req
    movq   $\val, species_id(%rip)    # set global species_id
    POP_ALL
    ret
.endm

.macro SID_DISPATCH id_val:req, label:req
    mov    species_id(%rip), %rax     # load species_id
    cmp    $\id_val, %rax             # compare with id_val
    je     \label                     # jump to label if matched
.endm

.macro DISPATCH ch:req, label:req
    cmpb   $\ch, %al                  # compare AL to character literal
    je     \label                     # jump if matched
.endm

.macro INC_PRINT
    call   print_song                 # print current generation
    incq   gen_no(%rip)              # increment generation counter
.endm


# ============================================================
#                        DATA SECTION
# ============================================================

.section .data

# ---------------- Species Strings ----------------
species_sparrow:       .asciz "Sparrow"        # Species name: Sparrow
species_warbler:       .asciz "Warbler"        # Species name: Warbler
species_nightingale:   .asciz "Nightingale"    # Species name: Nightingale

# ---------------- Output Formatting ----------------
gen_prefix:            .asciz " Gen "          # Prefix used in "Gen X"
colon_space:           .asciz ": "             # For output formatting (e.g., "Token X: Y")
newline:               .asciz "\n"             # Newline character
label_prefix:          .asciz "Token "         # Prefix for token labels
single_space:          .asciz " "              # A single space character

# ---------------- Symbol Literals ----------------
species_C:             .asciz "C"              # Literal symbol: C
species_D:             .asciz "D"              # Literal symbol: D
species_T:             .asciz "T"              # Literal symbol: T

# ---------------- Transformations ----------------
transform_C_to_T:      .asciz "T"              # Warbler: C → T
transform_T_to_C:      .asciz "C"              # Warbler: T → C
transform_D_to_D_T:    .asciz "D-T"            # Warbler: D → D-T

# ---------------- Compound Literals ----------------
literal_T_C:           .asciz "T-C"            # Warbler compound: C and T → T-C



.section .bss

# ============================================================
# Input-related buffers
# ============================================================
input_buf:     .space 256         # read input buffer (raw input line)
digit_buf:     .space 1           # temp for 1 ASCII digit (e.g., during parsing)

# ============================================================
# Tokenization
# ============================================================
tokens:        .space 8*1024      # space for 1024 token pointers (8 bytes each)
tokenlens:     .space 4*1024      # space for 1024 token lengths (4 bytes each)
num_tokens:    .quad 0            # number of tokens parsed from input

# ============================================================
# Generation state
# ============================================================
gen_no:        .quad 0            # generation number (0, 1, 2, ...)

# ============================================================
# Song list management
# ============================================================
list:          .space 8*1024      # list of up to 1024 notes (8-byte pointers)
size:          .quad 0            # number of notes currently in the song

# ============================================================
# Species identification
# ============================================================
species_id:    .quad 0            # encoded species ID (e.g., 0 = sparrow, 1 = warbler...)

# ============================================================
# Dynamic string pool
# ============================================================
string_pool:   .space 16384       # 16 KB string pool (for building/modifying strings)
pool_ptr:      .quad 0            # pointer to next free byte in string pool

# ============================================================
# Numeric buffer for printing
# ============================================================
number_buf:    .space 21          # buffer to store multi-digit gen_no as ASCII


.section .text
.global _start

# Entry point
_start:
    call main
    jmp exit_program
# Main function
main:
    PUSH_ALL                     # save old RBP, set new frame

    # 1) Initialize dynamic string pool
    #    string_pool is base; pool_ptr tracks next free byte
    lea     string_pool(%rip), %rax
    mov     %rax, pool_ptr(%rip)

    # 2) Read the entire input line into input_buf
    call    read_input            # returns with buffer null-terminated

    # 3) Tokenize & terminate
    call    tokenize
    call    terminate_tokens

    # 4) Identify species based on first token
    lea     tokens(%rip), %rsi    # RSI = &tokens[0]
    movq    (%rsi), %rdi          # RDI = tokens[0]
    call    identify_species

    # 5) Process remaining tokens (operators & notes)
    call    process_tokens

    # 6) Exit cleanly
    POP_ALL                     # restore caller’s RBP/RSP
    ret


# ============================================================
#                   Process Tokens Procedure
# ============================================================

    .globl process_tokens
process_tokens:
    PUSH_ALL
    push    %rbx                        # Save RBX (used as loop index)

    mov     $START_INDEX, %rbx         # RBX = index = START_INDEX

# ------------------- Main Token Loop ------------------------

.pt_loop:
    movq    num_tokens(%rip), %rax     # Load total token count into RAX
    cmpq    %rax, %rbx                 # if index ≥ num_tokens
    jb      .pt_body                   # if not, process current token
    jmp     .pt_done                   # else, done

# ------------------ Process Single Token --------------------

.pt_body:
    lea     tokens(%rip), %rsi         # RSI = base address of tokens array
    movq    (%rsi,%rbx,8), %rdi        # RDI = tokens[RBX] (current token pointer)

    movb    (%rdi), %al                # AL = first character of token

    # -------- Operator Dispatch --------
    DISPATCH '+', .do_plus             # if token is '+', go to .do_plus
    DISPATCH '*', .do_star             # if token is '*', go to .do_star
    DISPATCH '-', .do_minus            # if token is '-', go to .do_minus
    DISPATCH 'H', .do_H                # if token is 'H', go to .do_H

    # -------- Default: Note --------
.do_note:
    call    append_note               # treat as a musical note
    jmp     .pt_next

# ------------------ Operator Handlers -----------------------

.do_plus:
    call    handle_plus_operator      # species-specific '+' handler
    INC_PRINT                         # print updated sequence and inc generation
    jmp     .pt_next

.do_star:
    call    handle_star_operator      # species-specific '*' handler
    INC_PRINT
    jmp     .pt_next

.do_minus:
    call    handle_minus_operator     # species-specific '-' handler
    INC_PRINT
    jmp     .pt_next

.do_H:
    call    handle_H_operator         # species-specific 'H' handler
    INC_PRINT
    jmp     .pt_next

# -------------------- Next Iteration ------------------------

.pt_next:
    inc     %rbx                      # index++
    jmp     .pt_loop

# ----------------------- Cleanup ----------------------------

.pt_done:
    pop     %rbx                      # Restore RBX
    POP_ALL                           # Restore stack frame
    ret


# ============================================================
# Operator Handlers
# ============================================================

# ============================================================
#                    PLUS OPERATOR HANDLING
# ============================================================

    .globl handle_plus_operator
handle_plus_operator:
    PUSH_ALL
    push    %rax                           # Save RAX (used for comparisons)

    # Dispatch based on species_id (0 = Sparrow, 1 = Warbler, 2 = Nightingale)
    SID_DISPATCH 0, plus_sparrow
    SID_DISPATCH 1, plus_warbler
    SID_DISPATCH 2, plus_nightingale

    FINISH_HANDLER                        # Fallback return

# ============================================================
#  Sparrow '+' → Merge two most recent notes: X Y + → X-Y
# ============================================================

plus_sparrow:
    call    sparrow_merge_notes
    FINISH_HANDLER

# ============================================================
#  Warbler '+' → Combine two most recent notes into melodic call
#              X Y + → T-C (literal string)
# ============================================================

plus_warbler:
    call    warbler_melodic_call
    FINISH_HANDLER

# ============================================================
#  Nightingale '+' → Duplicate last pair: X Y + → X Y X Y
# ============================================================

plus_nightingale:
    call    nightingale_duplicate
    FINISH_HANDLER


# ============================================================
#     SPARROW BEHAVIOR: MERGE LAST TWO NOTES AS X-Y STRING
# ============================================================

    .globl sparrow_merge_notes
sparrow_merge_notes:
    PUSH_ALL
    push    %r12
    push    %r8
    push    %r9

    # 1) Check if at least 2 notes
    mov     size(%rip), %rax
    cmp     $2, %rax
    jb      .smn_done                      # Not enough notes to merge

    # 2) Fetch last two notes
    lea     list(%rip), %rsi
    movq    -16(%rsi,%rax,8), %r8          # note1 = list[size - 2]
    movq    -8(%rsi, %rax,8), %r9          # note2 = list[size - 1]

    # 3) Allocate merge buffer in pool
    mov     pool_ptr(%rip), %rdi           # destination for merged string
    mov     %rdi, %r12                     # save start address

    # 4) Copy note1, overwrite null with '-', then copy note2
    mov     %r8, %rsi
    STR_COPY %rsi, %rdi                    # copy note1
    dec     %rdi
    movb    $'-', (%rdi)                   # replace '\0' with '-'
    inc     %rdi
    mov     %r9, %rsi
    STR_COPY %rsi, %rdi                    # copy note2

    # 5) Update pool_ptr
    mov     %rdi, pool_ptr(%rip)

    # 6) Remove last two entries from list
    mov     size(%rip), %rax
    sub     $2, %rax
    mov     %rax, size(%rip)

    # 7) Append merged pointer to list
    lea     list(%rip), %rsi
    movq    %r12, (%rsi,%rax,8)
    incq    size(%rip)

.smn_done:
    pop     %r9
    pop     %r8
    pop     %r12
    POP_ALL
    ret


# ============================================================
#     WARBLER BEHAVIOR: REPLACE LAST TWO NOTES WITH "T-C"
# ============================================================

    .globl warbler_melodic_call
warbler_melodic_call:
    PUSH_ALL
    push    %r12
    push    %r13

    # 1) Check if at least 2 notes
    mov     size(%rip), %rax
    cmp     $2, %rax
    jb      .wmc_done

    # 2) Remove last two notes
    sub     $2, %rax
    mov     %rax, size(%rip)

    # 3) Copy "T-C" into pool
    mov     pool_ptr(%rip), %r12          # destination in pool
    mov     %r12, %r13                    # keep start address
    lea     literal_T_C(%rip), %rsi
    STR_COPY %rsi, %r12                   # copy "T-C" to pool

    # 4) Add pointer to "T-C" into list
    lea     list(%rip), %rsi
    mov     size(%rip), %rax
    movq    %r13, (%rsi,%rax,8)
    incq    size(%rip)

    # 5) Update pool_ptr
    mov     %r12, pool_ptr(%rip)

.wmc_done:
    pop     %r13
    pop     %r12
    POP_ALL
    ret


# ============================================================
#  NIGHTINGALE BEHAVIOR: DUPLICATE LAST TWO NOTES → X Y X Y
# ============================================================

    .globl nightingale_duplicate
nightingale_duplicate:
    PUSH_ALL
    push    %r10

    # 1) Ensure at least 2 notes exist
    mov     size(%rip), %rax
    cmp     $2, %rax
    jb      .nd_done

    # 2) Save original size
    mov     %rax, %r10

    # 3) Duplicate note at index size–2
    lea     list(%rip), %rsi
    sub     $2, %r10
    mov     (%rsi,%r10,8), %rdi
    call    append_note

    # 4) Duplicate note at index size–1
    mov     size(%rip), %r10
    sub     $2, %r10
    mov     (%rsi,%r10,8), %rdi
    call    append_note

.nd_done:
    pop     %r10
    POP_ALL
    ret


# ============================================================
#                  STAR (*) OPERATOR HANDLING
# ============================================================

    .globl handle_star_operator
handle_star_operator:
    PUSH_ALL
    push    %rax                            # Save RAX (used by SID_DISPATCH)

    # Dispatch based on species ID
    SID_DISPATCH 0, star_sparrow
    SID_DISPATCH 1, star_warbler
    SID_DISPATCH 2, star_nightingale

    FINISH_HANDLER                         # Default return

# ============================================================
# Sparrow '*' → Repeat the most recent note: X * → X X
# ============================================================

star_sparrow:
    call    star_sparrow_handler
    FINISH_HANDLER

# ============================================================
# Warbler '*' → Echo the last two notes: X Y * → X Y X Y
# ============================================================

star_warbler:
    call    star_warbler_handler
    FINISH_HANDLER

# ============================================================
# Nightingale '*' → Repeat full sequence: S * → S S
# ============================================================

star_nightingale:
    call    star_nightingale_handler
    FINISH_HANDLER


# ============================================================
#           Sparrow Star Handler: Repeat Last Note
# ============================================================

star_sparrow_handler:
    PUSH_ALL
    push    %r14                          # save temp index

    # 1) Check if at least 1 note exists
    BOUND_CHECK size, 1, .ss_done

    # 2) Compute index = size - 1
    mov     size(%rip), %r14
    dec     %r14

    # 3) Load list[size - 1] → RDI
    GET_LAST_NOTE list, r14, rdi

    # 4) Append the note again
    call    append_note

.ss_done:
    pop     %r14
    POP_ALL
    ret


# ============================================================
#           Warbler Star Handler: Echo Last Two Notes
# ============================================================

star_warbler_handler:
    PUSH_ALL
    push    %r14
    push    %r15

    # 1) Check if at least 2 notes exist
    BOUND_CHECK size, 2, .sw_done

    # 2) Repeat the second-last note (original size - 2)
    GET_NOTE_PREV list, size, 2, rdi
    call    append_note

    # 3) Repeat it again (now index has shifted)
    GET_NOTE_PREV list, size, 2, rdi
    call    append_note

.sw_done:
    pop     %r15
    pop     %r14
    POP_ALL
    ret


# ============================================================
#    Nightingale Star Handler: Repeat Entire Sequence
#    S = list of notes → S S
# ============================================================

star_nightingale_handler:
    PUSH_ALL
    push    %r12                      # scratch for note ptr
    push    %r13                      # size of list
    push    %r14                      # loop index
    push    %r15                      # temp

    # 1) Check if sequence is non-empty
    BOUND_CHECK size, 1, .sn_done

    # 2) Set up loop: r14 = 0 .. size - 1
    mov     size(%rip), %r13         # r13 = original size
    xor     %r14, %r14               # r14 = loop counter

.sn_loop:
    cmp     %r14, %r13
    je      .sn_done

    # Load list[r14] → RDI
    lea     list(%rip), %rsi
    movq    (%rsi,%r14,8), %rdi
    call    append_note

    inc     %r14
    jmp     .sn_loop

.sn_done:
    pop     %r15
    pop     %r14
    pop     %r13
    pop     %r12
    POP_ALL
    ret


# ============================================================
#                    MINUS (-) OPERATOR HANDLING
# ============================================================

    .globl handle_minus_operator
handle_minus_operator:
    PUSH_ALL
    push    %rax                            # Save RAX

    # Species-specific dispatch
    SID_DISPATCH 0, minus_sparrow
    SID_DISPATCH 1, minus_warbler
    SID_DISPATCH 2, minus_nightingale

    FINISH_HANDLER                         # Default return

# ============================================================
# Sparrow '-' → Remove first occurrence of softest note
#               Priority: C > T > D
# ============================================================

minus_sparrow:
    call    minus_sparrow_handler
    FINISH_HANDLER

# ============================================================
# Warbler '-' → Remove the last note in the current sequence
# ============================================================

minus_warbler:
    call    minus_warbler_handler
    FINISH_HANDLER

# ============================================================
# Nightingale '-' → Compress repeated notes
#                  X X - → X (if two most recent are same)
# ============================================================

minus_nightingale:
    call    minus_nightingale_handler
    FINISH_HANDLER


# ============================================================
#      SPARROW BEHAVIOR: REMOVE FIRST OCCURRENCE OF SOFTEST
# ============================================================

minus_sparrow_handler:
    push    %rbp
    mov     %rsp, %rbp
    push    %r12               # Index
    push    %r13               # Pointer to current note
    push    %r14               # Pointer to species_C/T/D
    push    %r15               # Temp

    # 1) Check if list is empty
    mov     size(%rip), %r12
    cmp     $0, %r12
    je      minus_sparrow_done

    # 2) Try removing 'C'
    lea     species_C(%rip), %r14
    call    find_and_remove
    cmp     $0, %rax
    jne     minus_sparrow_done

    # 3) Try removing 'T'
    lea     species_T(%rip), %r14
    call    find_and_remove
    cmp     $0, %rax
    jne     minus_sparrow_done

    # 4) Try removing 'D'
    lea     species_D(%rip), %r14
    call    find_and_remove

minus_sparrow_done:
    pop     %r15
    pop     %r14
    pop     %r13
    pop     %r12
    pop     %rbp
    ret


# ============================================================
#      WARBLER BEHAVIOR: REMOVE LAST NOTE IN THE SEQUENCE
# ============================================================

minus_warbler_handler:
    push    %rbp
    mov     %rsp, %rbp

    # 1) Check if list is not empty
    mov     size(%rip), %rax
    cmp     $1, %rax
    jb      minus_warbler_done

    # 2) Remove last note
    decq    size(%rip)

minus_warbler_done:
    pop     %rbp
    ret


# ============================================================
#    NIGHTINGALE BEHAVIOR: COLLAPSE LAST REPEATED NOTE
#    If last two notes are the same → remove one
# ============================================================

minus_nightingale_handler:
    push    %rbp
    mov     %rsp, %rbp
    push    %r12               # Size
    push    %r13               # Base list pointer
    push    %r14               # First note
    push    %r15               # Second note

    # 1) Require at least 2 notes
    mov     size(%rip), %r12
    cmp     $2, %r12
    jb      .mn_done

    # 2) Load last two notes
    lea     list(%rip), %r13
    mov     %r12, %r14
    dec     %r14
    mov     (%r13,%r14,8), %r15      # r15 = list[size-1]
    dec     %r14
    mov     (%r13,%r14,8), %r14      # r14 = list[size-2]

    # 3) Compare them
    mov     %r14, %rdi
    mov     %r15, %rsi
    call    strcmp
    cmp     $0, %rax
    jne     .mn_done

    # 4) If equal, collapse: size -= 1
    decq    size(%rip)

.mn_done:
    pop     %r15
    pop     %r14
    pop     %r13
    pop     %r12
    pop     %rbp
    ret


# ============================================================
#                    H (Harmonize) OPERATOR HANDLING
# ============================================================

    .globl handle_H_operator
handle_H_operator:
    PUSH_ALL
    push    %rax                           # Save RAX

    # Species-based dispatch
    SID_DISPATCH 0, .H_sparrow
    SID_DISPATCH 1, .H_warbler
    SID_DISPATCH 2, .H_nightingale

    FINISH_HANDLER                        # Default: no-op

# ============================================================
# Sparrow 'H' → Global transform: C→T, T→C, D→D-T
# ============================================================

.H_sparrow:
    call    H_sparrow_handler
    FINISH_HANDLER

# ============================================================
# Warbler 'H' → Extend last sequence with a trill: X H → X T
# ============================================================

.H_warbler:
    call    H_warbler_handler
    FINISH_HANDLER

# ============================================================
# Nightingale 'H' → Nest last three: X Y Z H → X-Z Y-X
# ============================================================

.H_nightingale:
    call    H_nightingale_handler
    FINISH_HANDLER


# ============================================================
#     SPARROW BEHAVIOR: TRANSFORM EACH NOTE IN PLACE
#     C → T, T → C, D → D-T (global list transformation)
# ============================================================

    .globl H_sparrow_handler
H_sparrow_handler:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %r12      # index
    pushq   %r13      # list base
    pushq   %r14      # current note pointer
    pushq   %r15      # current size

    xorq    %r12, %r12             # index = 0

.H_loop:
    movq    size(%rip), %r15
    cmpq    %r15, %r12
    jae     .H_done

    leaq    list(%rip), %r13
    movq    (%r13,%r12,8), %r14

    # Compare to "C"
    leaq    species_C(%rip), %rdi
    movq    %r14, %rsi
    call    strcmp
    cmpq    $0, %rax
    je      H_replace_C

    # Compare to "T"
    leaq    species_T(%rip), %rdi
    movq    %r14, %rsi
    call    strcmp
    cmpq    $0, %rax
    je      H_replace_T

    # Compare to "D"
    leaq    species_D(%rip), %rdi
    movq    %r14, %rsi
    call    strcmp
    cmpq    $0, %rax
    je      H_replace_D

    jmp     H_next

H_replace_C:
    leaq    transform_C_to_T(%rip), %r14
    jmp     H_store

H_replace_T:
    leaq    transform_T_to_C(%rip), %r14
    jmp     H_store

H_replace_D:
    leaq    transform_D_to_D_T(%rip), %r14

H_store:
    movq    %r14, (%r13,%r12,8)    # Replace current entry

H_next:
    incq    %r12
    jmp     .H_loop

.H_done:
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbp
    ret


# ============================================================
#     WARBLER BEHAVIOR: APPEND "T" (TRILL) TO END
# ============================================================

    .globl H_warbler_handler
H_warbler_handler:
    PUSH_ALL
    push    %r12
    push    %r13

    # Check: size >= 1
    BOUND_CHECK size, 1, .Hw_done

    # Append "T" after last note
    lea     species_T(%rip), %r13
    mov     %r13, %rdi
    call    append_note

.Hw_done:
    pop     %r13
    pop     %r12
    POP_ALL
    ret


# ============================================================
#   NIGHTINGALE BEHAVIOR: REARRANGE LAST 3 → X-Z, Y-X
#   Example: C T D H → C-D, T-C
# ============================================================

    .globl H_nightingale_handler
H_nightingale_handler:
    PUSH_ALL

    # 1) Check size >= 3
    mov     size(%rip), %r15
    cmp     $3, %r15
    jb      .Hn_done

    # 2) Pop last 3 notes into X, Y, Z
    GET_LAST_THREE list, size, r12, r13, r14
    subq    $3, size(%rip)             # size -= 3

    # ========== Build "X-Z" ==========
    lea     pool_ptr(%rip), %rax
    mov     (%rax), %rdi              # RDI = pool write head
    mov     %rdi, %r8                 # r8 = start_of_XZ

    mov     %r12, %rsi                # X
    STR_COPY %rsi, %rdi
    dec      %rdi
    movb     $'-', (%rdi)
    inc      %rdi

    mov     %r14, %rsi                # Z
    STR_COPY %rsi, %rdi
    mov     %rdi, %r9                 # r9 = end_of_XZ

    mov     %r8, %rdi
    call     append_note

    mov     %r9, pool_ptr(%rip)

    # ========== Build "Y-X" ==========
    lea     pool_ptr(%rip), %rax
    mov     (%rax), %rdi
    mov     %rdi, %r8                 # r8 = start_of_YX

    mov     %r13, %rsi                # Y
    STR_COPY %rsi, %rdi
    dec      %rdi
    movb     $'-', (%rdi)
    inc      %rdi

    mov     %r12, %rsi                # X
    STR_COPY %rsi, %rdi
    mov     %rdi, %r9                 # r9 = end_of_YX

    mov     %r8, %rdi
    call     append_note

    mov     %r9, pool_ptr(%rip)

.Hn_done:
    POP_ALL
    ret


# ============================================================
# Song Manipulation Helpers
# ============================================================

# ============================================================
#       Find and Remove a Note from the List
# 
#   Input: %r14 = address of note to find (target)
#   Output: %rax = 1 if found and removed, 0 if not found
# ============================================================

    .globl find_and_remove
find_and_remove:
    PUSH_ALL
    push    %r12               # index (i)
    push    %r13               # list base address
    push    %r14               # target note address (input)
    push    %r15               # loop size/temp

    xor     %r12, %r12         # i = 0
    lea     list(%rip), %r13   # r13 = base of list[]

# ----------------- Main Search Loop -------------------------

find_loop_start:
    mov     size(%rip), %r15   # r15 = current size
    cmp     %r15, %r12         # i ≥ size?
    jae     find_not_found     # exit if end reached

    # Load list[i] → rdi, target → rsi
    mov     (%r13, %r12, 8), %rdi
    mov     %r14, %rsi

    call    strcmp             # compare strings
    cmp     $0, %rax
    jne     find_continue      # no match → next iteration

# ------------------ Match Found -----------------------------

find_match:
    mov     %r12, %rdi         # pass index to remove_string
    call    remove_string
    mov     $1, %rax           # success
    jmp     find_done

# ----------------- Continue Loop ----------------------------

find_continue:
    inc     %r12               # i++
    jmp     find_loop_start

# ----------------- No Match Found ---------------------------

find_not_found:
    xor     %rax, %rax         # set return = 0 (failure)

# ----------------- Cleanup and Return -----------------------

find_done:
    pop     %r15
    pop     %r14
    pop     %r13
    pop     %r12
    pop     %rbp
    ret

# ============================================================
#                    Append a Note to the List
# 
#   Input:
#     %rdi = pointer to null-terminated string (note)
#
#   Operation:
#     list[size] = rdi
#     size++
#
#   Output:
#     None (list updated in-place)
# ============================================================

    .globl append_note
append_note:
    PUSH_ALL

    # Load base of list[]
    lea     list(%rip), %rsi          # RSI = &list[0]

    # Get current size
    mov     size(%rip), %rax          # RAX = current index

    # Append note pointer
    mov     %rdi, (%rsi,%rax,8)       # list[size] = pointer to note

    # Increment list size
    incq    size(%rip)

    POP_ALL
    ret


# ============================================================
#                Convert Number to ASCII String
#
#   Function: convert_number
#
#   Input:
#     - %rax: number to convert (e.g., generation number)
#
#   Output:
#     - %rsi: pointer to start of ASCII string
#     - %rdx: length of ASCII string
#
#   Notes:
#     - Writes digits into number_buf[], starting from the end
#     - Supports zero
# ============================================================

convert_number:
    PUSH_ALL

    # Point to end of buffer (write digits in reverse)
    lea     number_buf_end(%rip), %rsi   # RSI = &number_buf[21]

    xor     %rcx, %rcx                   # digit counter = 0

    # ------------ Handle Zero Case --------------------------
    cmp     $0, %rax
    jne     .cn_loop

    dec     %rsi                         # move back one byte
    movb    $'0', (%rsi)                 # store ASCII '0'
    inc     %rcx                         # digit count = 1
    jmp     .cn_done

# ------------ Convert Number Loop ---------------------------

.cn_loop:
    mov     $10, %r8                     # divisor
    xor     %rdx, %rdx                   # clear remainder
    div     %r8                          # RAX ÷ 10 → RAX:quotient, RDX:remainder

    dec     %rsi                         # move back to write digit
    addb    $'0', %dl                    # convert digit to ASCII
    movb    %dl, (%rsi)                  # store character

    inc     %rcx                         # digit count++
    cmp     $0, %rax
    jne     .cn_loop                     # continue if more digits

# ------------ Return Length and Buffer Pointer --------------

.cn_done:
    mov     %rcx, %rdx                   # RDX = length
    # RSI = start of ASCII string

    POP_ALL
    ret



# ============================================================
#                         Print Song
#
#   Format:
#     <Species> Gen <gen_no>: <note1> <note2> ... <noteN>\n
#
#   Uses:
#     - species_id to determine header
#     - gen_no to print generation number
#     - list[] to print note sequence
#
#   Clobbers:
#     - Uses convert_number and multiple macros
# ============================================================

    .globl print_song
print_song:
    PUSH_ALL
    push    %r15                        # loop index
    push    %r13                        # scratch register

    # -------- Species Name Header --------
    mov     species_id(%rip), %rax
    SID_DISPATCH 0, pr_sparrow
    SID_DISPATCH 1, pr_warbler
    SID_DISPATCH 2, pr_nightingale

pr_sparrow:
    PRINT_STR species_sparrow, 7
    jmp     .pr_gen

pr_warbler:
    PRINT_STR species_warbler, 7
    jmp     .pr_gen

pr_nightingale:
    PRINT_STR species_nightingale, 11

# -------- Print " Gen " and Generation Number --------

.pr_gen:
    PRINT_STR gen_prefix, 5               # " Gen "
    mov     gen_no(%rip), %rax
    call    convert_number                # → %rsi = digits, %rdx = length
    PRINT_BUF %rsi, %rdx                  # print generation number
    PRINT_STR colon_space, 2              # ": "

# -------- Loop Over Notes and Print --------

    xor     %r15, %r15                    # r15 = index = 0

.loop_print:
    cmp     size(%rip), %r15
    je      .pr_done                      # done if index == size

    lea     list(%rip), %rsi
    mov     (%rsi,%r15,8), %r9            # r9 = list[i] (note pointer)

    PRINT_CSTR %r9                        # print note string

    # Print space between notes (except after last)
    mov     size(%rip), %rax
    dec     %rax
    cmp     %r15, %rax
    je      .no_space
    PRINT_STR single_space, 1

.no_space:
    inc     %r15
    jmp     .loop_print

# -------- Final Newline --------

.pr_done:
    PRINT_STR newline, 1

    pop     %r13
    pop     %r15
    POP_ALL
    ret


# ============================================================
#                    Remove String from List
#
#   Function: remove_string
#
#   Input:
#     - %rdi: index of string to remove (0-based)
#
#   Output:
#     - list[i] is removed
#     - list is compacted (left-shift)
#     - size is decremented by 1
#
#   Behavior:
#     list[i] ← list[i+1], list[i+2], ..., list[size-1]
# ============================================================

    .globl remove_string
remove_string:
    push    %rbp
    mov     %rsp, %rbp

    # Load current size
    mov     size(%rip), %rax
    cmp     %rax, %rdi
    jae     remove_done                 # If index ≥ size, skip

# ------------------- Shift Elements Left --------------------

remove_shift_loop:
    lea     list(,%rdi,8), %rcx         # RCX = &list[index]
    lea     8(%rcx), %rdx               # RDX = &list[index + 1]
    mov     (%rdx), %r8                 # R8 = list[index + 1]
    mov     %r8, (%rcx)                 # list[index] = list[index + 1]

    inc     %rdi                        # index++
    mov     size(%rip), %rax
    dec     %rax                        # last valid index = size - 1
    cmp     %rdi, %rax
    jbe     remove_done
    jmp     remove_shift_loop

# -------------------- Decrement Size ------------------------

remove_done:
    mov     size(%rip), %rax
    dec     %rax
    mov     %rax, size(%rip)

    pop     %rbp
    ret


# ============================================================
# String Functions
# ============================================================

# ============================================================
#                        strlen
#
#   Description:
#     Compute the length of a null-terminated ASCII string.
#
#   Input:
#     %rsi → pointer to start of string
#
#   Output:
#     %rdx → length of string (not including null terminator)
#
#   Clobbers:
#     %rdx (used for counting), preserves %rsi
# ============================================================

    .globl strlen
strlen:
    PUSH_ALL
    push    %rsi                    # save original RSI (caller-saved)

    xor     %rdx, %rdx              # RDX = 0 (string length)

# ------------------- Count Loop -----------------------------

.strlen_loop:
    cmpb    $0, (%rsi)              # check if *rsi == '\0'
    je      .strlen_done            # if yes, we're done
    inc     %rsi                    # move to next character
    inc     %rdx                    # increment count
    jmp     .strlen_loop

# ------------------- Return -----------------------------

.strlen_done:
    pop     %rsi                    # restore RSI
    POP_ALL
    ret                             # return length in RDX


# ============================================================
#                          strcmp
#
#   Description:
#     Compare two null-terminated strings for equality.
#
#   Input:
#     %rdi → address of first string
#     %rsi → address of second string
#
#   Output:
#     %rax = 0  → strings are equal
#     %rax = 1  → strings are different
#
#   Clobbers:
#     %rax, %rcx
# ============================================================

    .globl strcmp
strcmp:
    PUSH_ALL
    push    %rdi                    # save original RDI
    push    %rsi                    # save original RSI

# -------------------- Compare Loop --------------------------

.scmp_loop:
    movzbq  (%rdi), %rax            # load byte from str1 → zero-extend to 64-bit
    movzbq  (%rsi), %rcx            # load byte from str2

    cmp     %rax, %rcx              # compare characters
    jne     .not_equal              # mismatch → return 1

    test    %rax, %rax              # check for null terminator
    je      .equal                  # both ended at same point → match

    inc     %rdi                    # advance both pointers
    inc     %rsi
    jmp     .scmp_loop

# -------------------- Mismatch Found ------------------------

.not_equal:
    mov     $1, %rax                # return 1 = not equal
    pop     %rsi
    pop     %rdi
    POP_ALL
    ret

# -------------------- Match Complete ------------------------

.equal:
    xor     %rax, %rax              # return 0 = equal
    pop     %rsi
    pop     %rdi
    POP_ALL
    ret



# ============================================================
# Input/Output Functions
# ============================================================

# ============================================================
#                          Read Input
#
#   Function: read_input
#
#   Description:
#     Reads up to BUF_SIZE bytes from standard input into input_buf.
#     Appends a null terminator to make it a valid C-style string.
#
#   Input:
#     None (uses hardcoded syscall and buffer label)
#
#   Output:
#     %rax → number of bytes read
#     %rdi → unchanged (assumes it's input_buf)
#     input_buf is null-terminated
#
#   Return Cases:
#     RAX =  0  → End of file (EOF)
#     RAX = -1  → Error
# ============================================================

    .globl read_input
read_input:
    PUSH_ALL                            # Set up frame
    push    %r14                        # Save caller’s R14

    # ---------- Perform sys_read ----------
    SYSCALL_BASIC 0, 0, input_buf, BUF_SIZE
    mov     %rax, %r14                  # Save number of bytes read

    # ---------- Null-terminate ----------
    SYSCALL_NULL input_buf, %r14       # input_buf[bytes_read] = '\0'

    pop     %r14                        # Restore R14
    POP_ALL                             # Restore frame
    ret

# ============================================================
#                         Tokenize
#
#   Description:
#     Parses the null-terminated string in input_buf into
#     individual tokens (whitespace-delimited substrings).
#
#   Output:
#     - tokens[]    → pointers to the start of each token
#     - tokenlens[] → corresponding lengths of each token
#     - num_tokens  → number of tokens found
#
#   Registers Used:
#     - %r12: scanner pointer
#     - %r14: token index
#     - %r9 : token start pointer
#     - %r10: token length counter
# ============================================================

tokenize:
    PUSH_ALL
    push    %r12                      # scanner
    push    %r14                      # token_index

    lea     input_buf(%rip), %r12     # R12 = scanner = &input_buf
    xor     %r14, %r14                # R14 = token_index = 0

# ---------------- Skip Leading Whitespace -------------------

.skip_whitespace:
    movzbl  (%r12), %r8d              # R8d = *scanner
    cmp     $0, %r8b
    je      .done_tokenize            # End of input string
    IS_WHITESPACE %r8b, .advance      # If whitespace → skip
    jmp     .found_token              # Otherwise → found start of token

.advance:
    inc     %r12
    jmp     .skip_whitespace

# ---------------- Parse and Store One Token -----------------

.found_token:
    CHECK_TOKEN_LIMIT %r14, .overflow

    mov     %r12, %r9                 # R9 = token_start = current scanner
    xor     %r10, %r10                # R10 = length = 0

.scan_token:
    movzbl  (%r12,%r10), %r11d        # R11d = input_buf[i + len]
    cmp     $0, %r11b
    je      .store_token              # End of string
    IS_WHITESPACE %r11b, .store_token
    inc     %r10                      # length++
    jmp     .scan_token

.store_token:
    # Store token pointer in tokens[]
    lea     tokens(%rip), %rsi
    mov     %r9, (%rsi,%r14,8)

    # Store token length in tokenlens[]
    lea     tokenlens(%rip), %rsi
    mov     %r10d, (%rsi,%r14,4)

    inc     %r14                      # token_index++
    add     %r10, %r12                # move scanner forward

    jmp     .skip_whitespace          # go find next token

# ---------------- Token Limit Exceeded ----------------------

.overflow:
    # Token limit hit; we simply stop parsing more tokens
    jmp     .done_tokenize

# ---------------- Finalize ----------------------

.done_tokenize:
    mov     %r14, num_tokens(%rip)    # Save total token count

    pop     %r14
    pop     %r12
    POP_ALL
    ret


# ============================================================
#                 Identify Species from Token
#
#   Function: identify_species
#
#   Input:
#     %rdi → pointer to first token string
#
#   Output:
#     species_id (%rip) is set to:
#       0 → Sparrow
#       1 → Warbler
#       2 → Nightingale
#       3 → Unknown (default, if none match)
#
#   Uses:
#     - CMP_BRANCH macro (uses strcmp internally)
#     - SET_ID macro (sets species_id and returns)
# ============================================================

    .globl identify_species
identify_species:
    PUSH_ALL

    # %rdi = first token
    # compare against each known species string
    CMP_BRANCH species_sparrow, set_sparrow
    CMP_BRANCH species_warbler, set_warbler
    CMP_BRANCH species_nightingale, set_nightingale

    # If no match, set to unknown (3)
    SET_ID 3

# ------------ Match Handlers (SET_ID does POP_ALL + ret) ------------

set_sparrow:
    SET_ID 0

set_warbler:
    SET_ID 1

set_nightingale:
    SET_ID 2

# =============================================================
#                  Null-Terminate Tokens
#
#   Function: terminate_tokens
#
#   Description:
#     Appends a null character (`\0`) to the end of each token
#     based on the recorded token length, so each one becomes
#     a standalone C string.
#
#   Input:
#     - tokens[i]     → pointer to token start
#     - tokenlens[i]  → length of token
#
#   Output:
#     - memory at tokens[i] + tokenlens[i] = '\0'
#
#   Notes:
#     - Uses STR_NULL macro: sets *(ptr + len) = '\0'
# =============================================================

    .globl terminate_tokens
terminate_tokens:
    PUSH_ALL
    push    %rbx                            # Save callee-saved register

    xor     %rax, %rax                      # RAX = i = 0

.NT_loop:
    movq    num_tokens(%rip), %rbx         # RBX = total token count
    cmpq    %rbx, %rax
    jge     .NT_done                        # End loop if i ≥ num_tokens

    # Load tokens[i] → RDX
    lea     tokens(%rip), %rsi
    movq    (%rsi,%rax,8), %rdx             # RDX = tokens[i]

    # Load tokenlens[i] → RCX
    lea     tokenlens(%rip), %rdi
    movl    (%rdi,%rax,4), %ecx             # ECX = tokenlens[i]

    # Null-terminate token[i] at position len
    STR_NULL %rdx, %rcx

    incq    %rax                            # i++
    jmp     .NT_loop

.NT_done:
    pop     %rbx
    POP_ALL
    ret

# ============================================================
#                        Exit Program
#
#   Description:
#     Terminates the program with exit code 0
#
#   Uses:
#     syscall: exit (syscall number 60)
#
#   Input:
#     None (hardcoded return value = 0)
#
#   Output:
#     Program exits normally
# ============================================================

exit_program:
    mov     $60, %rax         # syscall number: exit
    xor     %rdi, %rdi        # exit code: 0
    syscall                   # perform exit
