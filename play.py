#!/usr/bin/env python3
"""Play chess against the RPG chess engine.

You play white, engine plays black. Enter moves like: e2e4
Type 'q' to quit, 'b' to show board.
"""

import time
import sys

EMPTY = 0
wPAWN = 1; wKNIGHT = 2; wBISHOP = 3; wROOK = 4; wQUEEN = 5; wKING = 6
bPAWN = 9; bKNIGHT = 10; bBISHOP = 11; bROOK = 12; bQUEEN = 13; bKING = 14
WHITE = 0; BLACK = 1
MAX_DEPTH = 4; INF = 30000

KN_DIR = [-17, -15, -10, -6, 6, 10, 15, 17]
RK_DIR = [-8, 8, -1, 1]
BP_DIR = [-9, -7, 7, 9]

MAT_VAL = [0]*15
MAT_VAL[1]=100;MAT_VAL[2]=320;MAT_VAL[3]=330;MAT_VAL[4]=500;MAT_VAL[5]=900;MAT_VAL[6]=20000
MAT_VAL[9]=100;MAT_VAL[10]=320;MAT_VAL[11]=330;MAT_VAL[12]=500;MAT_VAL[13]=900;MAT_VAL[14]=20000

pst_pawn=[0]*65
pst_pawn[28]=20;pst_pawn[29]=30;pst_pawn[30]=30;pst_pawn[27]=20
pst_pawn[36]=20;pst_pawn[37]=30;pst_pawn[38]=30;pst_pawn[35]=20
pst_pawn[20]=10;pst_pawn[21]=15;pst_pawn[22]=15;pst_pawn[19]=10

pst_knight=[0]*65
pst_knight[27]=10;pst_knight[28]=15;pst_knight[29]=15;pst_knight[30]=10
pst_knight[35]=10;pst_knight[36]=15;pst_knight[37]=15;pst_knight[38]=10
pst_knight[19]=5;pst_knight[20]=10;pst_knight[21]=10;pst_knight[22]=5
pst_knight[43]=5;pst_knight[44]=10;pst_knight[45]=10;pst_knight[46]=5

pst_king=[0]*65
pst_king[62]=20;pst_king[63]=30;pst_king[58]=20;pst_king[59]=30

board = [0]*65
stk_from = []; stk_to = []; stk_cap = []
nodes_searched = 0

PIECE_SYM = {
    EMPTY: '.', wPAWN: '♙', wKNIGHT: '♘', wBISHOP: '♗',
    wROOK: '♖', wQUEEN: '♕', wKING: '♔',
    bPAWN: '♟', bKNIGHT: '♞', bBISHOP: '♝',
    bROOK: '♜', bQUEEN: '♛', bKING: '♚',
}

PIECE_ASCII = {
    EMPTY: '.', wPAWN: 'P', wKNIGHT: 'N', wBISHOP: 'B',
    wROOK: 'R', wQUEEN: 'Q', wKING: 'K',
    bPAWN: 'p', bKNIGHT: 'n', bBISHOP: 'b',
    bROOK: 'r', bQUEEN: 'q', bKING: 'k',
}

use_unicode = True


def init_board():
    global board
    board = [0]*65
    board[1]=bROOK;board[2]=bKNIGHT;board[3]=bBISHOP;board[4]=bQUEEN
    board[5]=bKING;board[6]=bBISHOP;board[7]=bKNIGHT;board[8]=bROOK
    for i in range(9,17): board[i]=bPAWN
    for i in range(49,57): board[i]=wPAWN
    board[57]=wROOK;board[58]=wKNIGHT;board[59]=wBISHOP;board[60]=wQUEEN
    board[61]=wKING;board[62]=wBISHOP;board[63]=wKNIGHT;board[64]=wROOK


def sq_row(sq): return (sq-1)//8+1
def sq_col(sq): return (sq-1)%8+1

def sq_to_alg(sq):
    return "abcdefgh"[(sq-1)%8] + str(8-(sq-1)//8)

def alg_to_sq(s):
    if len(s) != 2: return -1
    c = ord(s[0]) - ord('a')
    r = int(s[1]) - 1
    if c < 0 or c > 7 or r < 0 or r > 7: return -1
    return (7-r)*8 + c + 1


def print_board():
    sym = PIECE_SYM if use_unicode else PIECE_ASCII
    print()
    for r in range(1,9):
        rank = f" {9-r} "
        for c in range(1,9):
            sq = (r-1)*8+c
            pc = board[sq]
            ch = sym.get(pc, '?')
            # checkerboard background
            if (r+c) % 2 == 0:
                rank += f" {ch}"
            else:
                rank += f" {ch}"
        print(rank)
    print("    a b c d e f g h")
    print()


def generate_moves(side):
    moves = []
    for sq in range(1,65):
        pc = board[sq]
        if pc == EMPTY: continue
        if pc >= 9: pc_side=BLACK; pc_type=pc-8
        else: pc_side=WHITE; pc_type=pc
        if pc_side != side: continue
        row=sq_row(sq); col=sq_col(sq)

        if pc_type == 1:
            if side == WHITE:
                tgt=sq-8
                if 1<=tgt and board[tgt]==EMPTY:
                    moves.append((sq,tgt))
                    if row==7:
                        tgt2=sq-16
                        if board[tgt2]==EMPTY: moves.append((sq,tgt2))
                if col>1:
                    tgt=sq-9
                    if tgt>=1 and board[tgt]>=9: moves.append((sq,tgt))
                if col<8:
                    tgt=sq-7
                    if tgt>=1 and board[tgt]>=9: moves.append((sq,tgt))
            else:
                tgt=sq+8
                if tgt<=64 and board[tgt]==EMPTY:
                    moves.append((sq,tgt))
                    if row==2:
                        tgt2=sq+16
                        if board[tgt2]==EMPTY: moves.append((sq,tgt2))
                if col>1:
                    tgt=sq+7
                    if tgt<=64 and 1<=board[tgt]<=6: moves.append((sq,tgt))
                if col<8:
                    tgt=sq+9
                    if tgt<=64 and 1<=board[tgt]<=6: moves.append((sq,tgt))

        elif pc_type == 2:
            for d in KN_DIR:
                tgt=sq+d
                if 1<=tgt<=64:
                    tr=sq_row(tgt);tc=sq_col(tgt)
                    if abs(tr-row)+abs(tc-col)==3:
                        tp=board[tgt]
                        if tp==EMPTY: moves.append((sq,tgt))
                        elif side==WHITE and tp>=9: moves.append((sq,tgt))
                        elif side==BLACK and 1<=tp<=6: moves.append((sq,tgt))

        elif pc_type in (3, 5):
            dirs = BP_DIR if pc_type==3 else BP_DIR+RK_DIR
            for d in dirs:
                tgt=sq+d; cr,cc=row,col
                while 1<=tgt<=64:
                    tr=sq_row(tgt);tc=sq_col(tgt)
                    if d in (1,-1) and tr!=cr: break
                    if d in BP_DIR and abs(tc-cc)!=abs(tr-cr): break
                    tp=board[tgt]
                    if tp==EMPTY: moves.append((sq,tgt))
                    elif side==WHITE and tp>=9: moves.append((sq,tgt));break
                    elif side==BLACK and 1<=tp<=6: moves.append((sq,tgt));break
                    else: break
                    cr,cc=tr,tc; tgt+=d

        elif pc_type == 4:
            for d in RK_DIR:
                tgt=sq+d
                while 1<=tgt<=64:
                    tr=sq_row(tgt);tc=sq_col(tgt)
                    if d in (1,-1) and tr!=row: break
                    tp=board[tgt]
                    if tp==EMPTY: moves.append((sq,tgt))
                    elif side==WHITE and tp>=9: moves.append((sq,tgt));break
                    elif side==BLACK and 1<=tp<=6: moves.append((sq,tgt));break
                    else: break
                    tgt+=d

        elif pc_type == 6:
            for d in RK_DIR+BP_DIR:
                tgt=sq+d
                if 1<=tgt<=64:
                    tr=sq_row(tgt);tc=sq_col(tgt)
                    if d in (1,-1) and tr!=row: continue
                    if d in BP_DIR and (abs(tc-col)!=1 or abs(tr-row)!=1): continue
                    tp=board[tgt]
                    if tp==EMPTY: moves.append((sq,tgt))
                    elif side==WHITE and tp>=9: moves.append((sq,tgt))
                    elif side==BLACK and 1<=tp<=6: moves.append((sq,tgt))
    return moves


def make_move(frm,to):
    stk_from.append(frm);stk_to.append(to);stk_cap.append(board[to])
    board[to]=board[frm];board[frm]=EMPTY

def undo_move():
    f=stk_from.pop();t=stk_to.pop();c=stk_cap.pop()
    board[f]=board[t];board[t]=c

def evaluate():
    s=0
    for i in range(1,65):
        pc=board[i]
        if pc==EMPTY: continue
        if 1<=pc<=6:
            s+=MAT_VAL[pc]
            if pc==wPAWN: s+=pst_pawn[i]
            elif pc==wKNIGHT: s+=pst_knight[i]
            elif pc==wKING: s+=pst_king[i]
        elif 9<=pc<=14:
            s-=MAT_VAL[pc]
            mi=65-i
            if pc==bPAWN: s-=pst_pawn[mi]
            elif pc==bKNIGHT: s-=pst_knight[mi]
            elif pc==bKING: s-=pst_king[mi]
    return s

def minimax(depth,alpha,beta,mm_side):
    global nodes_searched
    nodes_searched+=1
    if depth==0:
        s=evaluate()
        return s if mm_side==WHITE else -s
    moves=generate_moves(mm_side)
    if not moves: return -INF
    def mo(m):
        c=board[m[1]]; return -MAT_VAL[c] if c!=EMPTY else 0
    moves.sort(key=mo)
    best=-INF
    ns=BLACK if mm_side==WHITE else WHITE
    for f,t in moves:
        make_move(f,t)
        sc=-minimax(depth-1,-beta,-alpha,ns)
        undo_move()
        if sc>best: best=sc
        if best>alpha: alpha=best
        if alpha>=beta: break
    return best

def find_best_move(side):
    global nodes_searched; nodes_searched=0
    moves=generate_moves(side)
    if not moves: return None
    def mo(m):
        c=board[m[1]]; return -MAT_VAL[c] if c!=EMPTY else 0
    moves.sort(key=mo)
    best_score=-INF; best_move=moves[0]
    ns=BLACK if side==WHITE else WHITE
    for f,t in moves:
        make_move(f,t)
        sc=-minimax(MAX_DEPTH-1,-INF,-best_score,ns)
        undo_move()
        if sc>best_score: best_score=sc; best_move=(f,t)
    return best_move


def main():
    global use_unicode
    init_board()

    print()
    print("  ╔══════════════════════════════╗")
    print("  ║    RPG CHESS ENGINE v1.0     ║")
    print("  ║  You = White, Engine = Black ║")
    print("  ║  Moves: e2e4, d7d5, etc.    ║")
    print("  ║  Commands: q=quit, b=board   ║")
    print("  ╚══════════════════════════════╝")
    print()

    print_board()
    move_num = 1

    while True:
        # Your move (White)
        while True:
            try:
                raw = input(f"  {move_num}. Your move: ").strip().lower()
            except (EOFError, KeyboardInterrupt):
                print("\nBye!"); return

            if raw == 'q':
                print("Bye!"); return
            if raw == 'b':
                print_board(); continue

            if len(raw) != 4:
                print("  Format: e2e4 (from-square to-square)"); continue

            frm = alg_to_sq(raw[:2])
            to = alg_to_sq(raw[2:])
            if frm < 1 or to < 1:
                print("  Invalid square. Use a1-h8."); continue

            legal = generate_moves(WHITE)
            if (frm, to) not in legal:
                print(f"  Illegal move. {len(legal)} legal moves available."); continue

            break

        make_move(frm, to)
        print(f"        You: {raw[:2]}{raw[2:]}")
        print_board()

        # Check if black has moves
        black_moves = generate_moves(BLACK)
        if not black_moves:
            print("  Black has no moves. You win!"); break

        # Engine move (Black)
        print(f"  Engine thinking...", end="", flush=True)
        t0 = time.time()
        bm = find_best_move(BLACK)
        elapsed = time.time() - t0

        if bm is None:
            print("\n  Black has no moves. You win!"); break

        bf, bt = bm
        cap = board[bt]
        make_move(bf, bt)
        cap_str = ""
        if cap != EMPTY:
            cap_str = f" captures {PIECE_ASCII.get(cap, '?')}"
        print(f"\r  {move_num}...  Engine: {sq_to_alg(bf)}{sq_to_alg(bt)}{cap_str}  "
              f"({nodes_searched:,} nodes, {elapsed:.1f}s)")
        print_board()

        # Check if white has moves
        white_moves = generate_moves(WHITE)
        if not white_moves:
            print("  You have no moves. Engine wins!"); break

        move_num += 1


if __name__ == "__main__":
    main()
