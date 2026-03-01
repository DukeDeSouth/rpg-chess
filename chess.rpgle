**FREE
ctl-opt dftactgrp(*no) main(Main);

// ═══════════════════════════════════════════════════════════════
// CHESS - Chess Engine in RPG IV Free Format
// Negamax with alpha-beta pruning, material + PST evaluation.
// Compile: CRTRPGMOD + CRTPGM or CRTBNDRPG
// ═══════════════════════════════════════════════════════════════

// ─── Constants ────────────────────────────────────────────────

dcl-c EMPTY    0;
dcl-c wPAWN    1;
dcl-c wKNIGHT  2;
dcl-c wBISHOP  3;
dcl-c wROOK    4;
dcl-c wQUEEN   5;
dcl-c wKING    6;
dcl-c bPAWN    9;
dcl-c bKNIGHT  10;
dcl-c bBISHOP  11;
dcl-c bROOK    12;
dcl-c bQUEEN   13;
dcl-c bKING    14;

dcl-c WHITE    0;
dcl-c BLACK    1;

dcl-c MAX_MOVES 256;
dcl-c MAX_DEPTH 4;
dcl-c INF      30000;

// ─── Board ────────────────────────────────────────────────────
// 64 squares, index 1..64. Row-major: sq 1..8 = rank 8 (black),
// sq 57..64 = rank 1 (white). col = %rem(sq-1:8)+1, row = %div(sq-1:8)+1

dcl-s board packed(3:0) dim(64);

// ─── Move Generation ──────────────────────────────────────────

dcl-s mvFrom packed(3:0) dim(256);
dcl-s mvTo   packed(3:0) dim(256);
dcl-s mvCount packed(5:0);

// ─── Move Stack (for make/undo) ──────────────────────────────

dcl-s stkFrom  packed(3:0) dim(100);
dcl-s stkTo    packed(3:0) dim(100);
dcl-s stkCap   packed(3:0) dim(100);
dcl-s stkIdx   packed(3:0) inz(0);

// ─── Direction Tables ─────────────────────────────────────────
// Knight offsets (8 directions)

dcl-s knDir packed(3:0) dim(8);

// Sliding directions: orthogonal (rook) and diagonal (bishop)
dcl-s rkDir packed(3:0) dim(4);
dcl-s bpDir packed(3:0) dim(4);

// ─── Material Values ─────────────────────────────────────────

dcl-s matVal packed(7:0) dim(14);

// ─── Piece-Square Table (simplified, white perspective) ──────
// Bonuses for central control. Indexed by square (1..64).

dcl-s pstPawn   packed(5:0) dim(64);
dcl-s pstKnight packed(5:0) dim(64);
dcl-s pstKing   packed(5:0) dim(64);

// ─── Search Globals ──────────────────────────────────────────

dcl-s side    packed(3:0);
dcl-s bestFrom packed(3:0);
dcl-s bestTo   packed(3:0);

// ─── Working Variables ───────────────────────────────────────

dcl-s sq     packed(3:0);
dcl-s pc     packed(3:0);
dcl-s pcType packed(3:0);
dcl-s pcSide packed(3:0);
dcl-s tgt    packed(3:0);
dcl-s tgtPc  packed(3:0);
dcl-s row    packed(3:0);
dcl-s col    packed(3:0);
dcl-s tRow   packed(3:0);
dcl-s tCol   packed(3:0);
dcl-s dIdx   packed(3:0);
dcl-s dir    packed(3:0);
dcl-s score  packed(7:0);
dcl-s i      packed(5:0);
dcl-s j      packed(3:0);
dcl-s moveNum packed(3:0);

// Output line
dcl-s outLine char(80);
dcl-s moveStr char(10);

// ═══════════════════════════════════════════════════════════════
// initTables — direction arrays, material values, PST
// ═══════════════════════════════════════════════════════════════

begsr initTables;

  // Knight directions (row*8 + col offsets on 64-sq board)
  knDir(1) = -17;  // -2 rows, -1 col
  knDir(2) = -15;  // -2 rows, +1 col
  knDir(3) = -10;  // -1 row,  -2 cols
  knDir(4) = -6;   // -1 row,  +2 cols
  knDir(5) = 6;    // +1 row,  -2 cols
  knDir(6) = 10;   // +1 row,  +2 cols
  knDir(7) = 15;   // +2 rows, -1 col
  knDir(8) = 17;   // +2 rows, +1 col

  // Rook directions
  rkDir(1) = -8;   // up
  rkDir(2) = 8;    // down
  rkDir(3) = -1;   // left
  rkDir(4) = 1;    // right

  // Bishop directions
  bpDir(1) = -9;   // up-left
  bpDir(2) = -7;   // up-right
  bpDir(3) = 7;    // down-left
  bpDir(4) = 9;    // down-right

  // Material values (index = piece code)
  matVal(1)  = 100;   // wPawn
  matVal(2)  = 320;   // wKnight
  matVal(3)  = 330;   // wBishop
  matVal(4)  = 500;   // wRook
  matVal(5)  = 900;   // wQueen
  matVal(6)  = 20000; // wKing
  matVal(9)  = 100;   // bPawn
  matVal(10) = 320;   // bKnight
  matVal(11) = 330;   // bBishop
  matVal(12) = 500;   // bRook
  matVal(13) = 900;   // bQueen
  matVal(14) = 20000; // bKing

  // Pawn PST (encourages central advance)
  for i = 1 to 64;
    pstPawn(i) = 0;
  endfor;
  // Ranks 4-5 center pawns get bonus
  pstPawn(28) = 20; pstPawn(29) = 30; pstPawn(30) = 30; pstPawn(27) = 20;
  pstPawn(36) = 20; pstPawn(37) = 30; pstPawn(38) = 30; pstPawn(35) = 20;
  // Rank 6 (advanced)
  pstPawn(20) = 10; pstPawn(21) = 15; pstPawn(22) = 15; pstPawn(19) = 10;

  // Knight PST (encourages center)
  for i = 1 to 64;
    pstKnight(i) = 0;
  endfor;
  pstKnight(27) = 10; pstKnight(28) = 15; pstKnight(29) = 15; pstKnight(30) = 10;
  pstKnight(35) = 10; pstKnight(36) = 15; pstKnight(37) = 15; pstKnight(38) = 10;
  pstKnight(19) = 5;  pstKnight(20) = 10; pstKnight(21) = 10; pstKnight(22) = 5;
  pstKnight(43) = 5;  pstKnight(44) = 10; pstKnight(45) = 10; pstKnight(46) = 5;

  // King PST (stay on back rank in opening)
  for i = 1 to 64;
    pstKing(i) = 0;
  endfor;
  pstKing(62) = 20; pstKing(63) = 30; // g1, f1 (kingside castle position)
  pstKing(58) = 20; pstKing(59) = 30; // c1, b1 (queenside)

endsr;

// ═══════════════════════════════════════════════════════════════
// initBoard — starting position
// ═══════════════════════════════════════════════════════════════

begsr initBoard;

  for i = 1 to 64;
    board(i) = EMPTY;
  endfor;

  // Rank 8 (squares 1-8): black pieces
  board(1) = bROOK;   board(2) = bKNIGHT; board(3) = bBISHOP; board(4) = bQUEEN;
  board(5) = bKING;   board(6) = bBISHOP; board(7) = bKNIGHT; board(8) = bROOK;

  // Rank 7 (squares 9-16): black pawns
  for i = 9 to 16;
    board(i) = bPAWN;
  endfor;

  // Rank 2 (squares 49-56): white pawns
  for i = 49 to 56;
    board(i) = wPAWN;
  endfor;

  // Rank 1 (squares 57-64): white pieces
  board(57) = wROOK;   board(58) = wKNIGHT; board(59) = wBISHOP; board(60) = wQUEEN;
  board(61) = wKING;   board(62) = wBISHOP; board(63) = wKNIGHT; board(64) = wROOK;

endsr;

// ═══════════════════════════════════════════════════════════════
// addMove — append a move to the move list
// ═══════════════════════════════════════════════════════════════

begsr addMove;
  if mvCount < MAX_MOVES;
    mvCount = mvCount + 1;
    mvFrom(mvCount) = sq;
    mvTo(mvCount) = tgt;
  endif;
endsr;

// ═══════════════════════════════════════════════════════════════
// generateMoves — fill mvFrom/mvTo for current side
// ═══════════════════════════════════════════════════════════════

begsr generateMoves;

  mvCount = 0;

  for sq = 1 to 64;
    pc = board(sq);
    if pc = EMPTY;
      iter;
    endif;

    // Determine piece color
    if pc >= 9;
      pcSide = BLACK;
      pcType = pc - 8;
    else;
      pcSide = WHITE;
      pcType = pc;
    endif;

    if pcSide <> side;
      iter;
    endif;

    row = %div(sq - 1 : 8) + 1;
    col = %rem(sq - 1 : 8) + 1;

    // ── Pawn Moves ──
    if pcType = 1;
      if side = WHITE;
        // Push forward (-8)
        tgt = sq - 8;
        if tgt >= 1;
          if board(tgt) = EMPTY;
            exsr addMove;
            // Double push from rank 2
            if row = 7;
              tgt = sq - 16;
              if board(tgt) = EMPTY;
                exsr addMove;
              endif;
            endif;
          endif;
        endif;
        // Captures
        if col > 1;
          tgt = sq - 9;
          if tgt >= 1;
            tgtPc = board(tgt);
            if tgtPc >= 9;
              exsr addMove;
            endif;
          endif;
        endif;
        if col < 8;
          tgt = sq - 7;
          if tgt >= 1;
            tgtPc = board(tgt);
            if tgtPc >= 9;
              exsr addMove;
            endif;
          endif;
        endif;
      else;
        // Black pawn: push forward (+8)
        tgt = sq + 8;
        if tgt <= 64;
          if board(tgt) = EMPTY;
            exsr addMove;
            // Double push from rank 7
            if row = 2;
              tgt = sq + 16;
              if board(tgt) = EMPTY;
                exsr addMove;
              endif;
            endif;
          endif;
        endif;
        // Captures
        if col > 1;
          tgt = sq + 7;
          if tgt <= 64;
            tgtPc = board(tgt);
            if tgtPc >= 1 and tgtPc <= 6;
              exsr addMove;
            endif;
          endif;
        endif;
        if col < 8;
          tgt = sq + 9;
          if tgt <= 64;
            tgtPc = board(tgt);
            if tgtPc >= 1 and tgtPc <= 6;
              exsr addMove;
            endif;
          endif;
        endif;
      endif;

    // ── Knight Moves ──
    elseif pcType = 2;
      for dIdx = 1 to 8;
        tgt = sq + knDir(dIdx);
        if tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          // Verify knight didn't wrap around the board
          if %abs(tRow - row) + %abs(tCol - col) = 3;
            tgtPc = board(tgt);
            if tgtPc = EMPTY;
              exsr addMove;
            elseif side = WHITE and tgtPc >= 9;
              exsr addMove;
            elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
              exsr addMove;
            endif;
          endif;
        endif;
      endfor;

    // ── Bishop Moves ──
    elseif pcType = 3;
      for dIdx = 1 to 4;
        dir = bpDir(dIdx);
        tgt = sq + dir;
        dow tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          // Verify diagonal didn't wrap
          if %abs(tCol - col) <> %abs(tRow - row);
            leave;
          endif;
          tgtPc = board(tgt);
          if tgtPc = EMPTY;
            exsr addMove;
          elseif side = WHITE and tgtPc >= 9;
            exsr addMove;
            leave;
          elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
            exsr addMove;
            leave;
          else;
            leave;
          endif;
          row = tRow;
          col = tCol;
          tgt = tgt + dir;
        enddo;
        // Restore row/col for next direction
        row = %div(sq - 1 : 8) + 1;
        col = %rem(sq - 1 : 8) + 1;
      endfor;

    // ── Rook Moves ──
    elseif pcType = 4;
      for dIdx = 1 to 4;
        dir = rkDir(dIdx);
        tgt = sq + dir;
        dow tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          // Verify rook didn't wrap (horizontal moves)
          if dir = 1 or dir = -1;
            if tRow <> row;
              leave;
            endif;
          endif;
          tgtPc = board(tgt);
          if tgtPc = EMPTY;
            exsr addMove;
          elseif side = WHITE and tgtPc >= 9;
            exsr addMove;
            leave;
          elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
            exsr addMove;
            leave;
          else;
            leave;
          endif;
          tgt = tgt + dir;
        enddo;
      endfor;

    // ── Queen Moves (rook + bishop combined) ──
    elseif pcType = 5;
      // Orthogonal (rook-like)
      for dIdx = 1 to 4;
        dir = rkDir(dIdx);
        tgt = sq + dir;
        dow tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          if dir = 1 or dir = -1;
            if tRow <> row;
              leave;
            endif;
          endif;
          tgtPc = board(tgt);
          if tgtPc = EMPTY;
            exsr addMove;
          elseif side = WHITE and tgtPc >= 9;
            exsr addMove;
            leave;
          elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
            exsr addMove;
            leave;
          else;
            leave;
          endif;
          tgt = tgt + dir;
        enddo;
      endfor;
      // Diagonal (bishop-like)
      for dIdx = 1 to 4;
        dir = bpDir(dIdx);
        tgt = sq + dir;
        dow tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          if %abs(tCol - col) <> %abs(tRow - row);
            leave;
          endif;
          tgtPc = board(tgt);
          if tgtPc = EMPTY;
            exsr addMove;
          elseif side = WHITE and tgtPc >= 9;
            exsr addMove;
            leave;
          elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
            exsr addMove;
            leave;
          else;
            leave;
          endif;
          row = tRow;
          col = tCol;
          tgt = tgt + dir;
        enddo;
        row = %div(sq - 1 : 8) + 1;
        col = %rem(sq - 1 : 8) + 1;
      endfor;

    // ── King Moves ──
    elseif pcType = 6;
      // All 8 directions, 1 step
      for dIdx = 1 to 4;
        tgt = sq + rkDir(dIdx);
        if tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          if rkDir(dIdx) = 1 or rkDir(dIdx) = -1;
            if tRow <> row;
              iter;
            endif;
          endif;
          tgtPc = board(tgt);
          if tgtPc = EMPTY;
            exsr addMove;
          elseif side = WHITE and tgtPc >= 9;
            exsr addMove;
          elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
            exsr addMove;
          endif;
        endif;
      endfor;
      for dIdx = 1 to 4;
        tgt = sq + bpDir(dIdx);
        if tgt >= 1 and tgt <= 64;
          tRow = %div(tgt - 1 : 8) + 1;
          tCol = %rem(tgt - 1 : 8) + 1;
          if %abs(tCol - col) = 1 and %abs(tRow - row) = 1;
            tgtPc = board(tgt);
            if tgtPc = EMPTY;
              exsr addMove;
            elseif side = WHITE and tgtPc >= 9;
              exsr addMove;
            elseif side = BLACK and tgtPc >= 1 and tgtPc <= 6;
              exsr addMove;
            endif;
          endif;
        endif;
      endfor;

    endif;

  endfor;

endsr;

// ═══════════════════════════════════════════════════════════════
// makeMove — apply move, push to stack
// ═══════════════════════════════════════════════════════════════

begsr makeMove;
  stkIdx = stkIdx + 1;
  stkFrom(stkIdx) = sq;
  stkTo(stkIdx) = tgt;
  stkCap(stkIdx) = board(tgt);
  board(tgt) = board(sq);
  board(sq) = EMPTY;
endsr;

// ═══════════════════════════════════════════════════════════════
// undoMove — restore from stack
// ═══════════════════════════════════════════════════════════════

begsr undoMove;
  sq = stkFrom(stkIdx);
  tgt = stkTo(stkIdx);
  board(sq) = board(tgt);
  board(tgt) = stkCap(stkIdx);
  stkIdx = stkIdx - 1;
endsr;

// ═══════════════════════════════════════════════════════════════
// evaluate — material + PST score from white perspective
// ═══════════════════════════════════════════════════════════════

begsr evaluate;
  score = 0;
  for i = 1 to 64;
    pc = board(i);
    if pc = EMPTY;
      iter;
    endif;
    if pc >= 1 and pc <= 6;
      // White piece
      score = score + matVal(pc);
      if pc = wPAWN;
        score = score + pstPawn(i);
      elseif pc = wKNIGHT;
        score = score + pstKnight(i);
      elseif pc = wKING;
        score = score + pstKing(i);
      endif;
    elseif pc >= 9 and pc <= 14;
      // Black piece — mirror PST index: 65 - i
      score = score - matVal(pc);
      if pc = bPAWN;
        score = score - pstPawn(65 - i);
      elseif pc = bKNIGHT;
        score = score - pstKnight(65 - i);
      elseif pc = bKING;
        score = score - pstKing(65 - i);
      endif;
    endif;
  endfor;
endsr;

// ═══════════════════════════════════════════════════════════════
// minimax — negamax with alpha-beta (recursive ILE procedure)
//
// Returns evaluation score. Uses global board[].
// Sign convention: positive = good for 'side' argument.
// ═══════════════════════════════════════════════════════════════

dcl-proc minimax;
  dcl-pi minimax packed(7:0);
    mmDepth packed(3:0) value;
    mmAlpha packed(7:0) value;
    mmBeta  packed(7:0) value;
    mmSide  packed(3:0) value;
  end-pi;

  dcl-s localScore packed(7:0);
  dcl-s bestScore  packed(7:0);
  dcl-s lMvFrom packed(3:0) dim(256);
  dcl-s lMvTo   packed(3:0) dim(256);
  dcl-s lMvCnt  packed(5:0);
  dcl-s mi      packed(5:0);
  dcl-s prevSq  packed(3:0);
  dcl-s prevTgt packed(3:0);

  // Leaf node: evaluate
  if mmDepth = 0;
    side = mmSide;
    exsr evaluate;
    if mmSide = WHITE;
      return score;
    else;
      return -score;
    endif;
  endif;

  // Generate moves for current side
  side = mmSide;
  exsr generateMoves;

  // Copy move list (it will be overwritten by recursive calls)
  lMvCnt = mvCount;
  for mi = 1 to lMvCnt;
    lMvFrom(mi) = mvFrom(mi);
    lMvTo(mi) = mvTo(mi);
  endfor;

  if lMvCnt = 0;
    // No legal moves — stalemate/checkmate approximation
    if mmSide = WHITE;
      return -INF;
    else;
      return -INF;
    endif;
  endif;

  bestScore = -INF;

  for mi = 1 to lMvCnt;
    // Make the move
    sq = lMvFrom(mi);
    tgt = lMvTo(mi);
    exsr makeMove;

    // Recurse with flipped side
    if mmSide = WHITE;
      localScore = -minimax(mmDepth - 1 : -mmBeta : -mmAlpha : BLACK);
    else;
      localScore = -minimax(mmDepth - 1 : -mmBeta : -mmAlpha : WHITE);
    endif;

    // Undo
    exsr undoMove;

    if localScore > bestScore;
      bestScore = localScore;
    endif;

    if bestScore > mmAlpha;
      mmAlpha = bestScore;
    endif;

    // Beta cutoff
    if mmAlpha >= mmBeta;
      return bestScore;
    endif;

  endfor;

  return bestScore;

end-proc;

// ═══════════════════════════════════════════════════════════════
// findBestMove — root search, sets bestFrom/bestTo
// ═══════════════════════════════════════════════════════════════

begsr findBestMove;

  dcl-s rootScore packed(7:0);
  dcl-s rootBest  packed(7:0);
  dcl-s ri        packed(5:0);
  dcl-s rMvFrom   packed(3:0) dim(256);
  dcl-s rMvTo     packed(3:0) dim(256);
  dcl-s rMvCnt    packed(5:0);

  exsr generateMoves;

  rMvCnt = mvCount;
  for ri = 1 to rMvCnt;
    rMvFrom(ri) = mvFrom(ri);
    rMvTo(ri) = mvTo(ri);
  endfor;

  rootBest = -INF;
  bestFrom = 0;
  bestTo = 0;

  for ri = 1 to rMvCnt;
    sq = rMvFrom(ri);
    tgt = rMvTo(ri);
    exsr makeMove;

    if side = WHITE;
      rootScore = -minimax(MAX_DEPTH - 1 : -INF : -rootBest : BLACK);
    else;
      rootScore = -minimax(MAX_DEPTH - 1 : -INF : -rootBest : WHITE);
    endif;

    exsr undoMove;

    if rootScore > rootBest;
      rootBest = rootScore;
      bestFrom = rMvFrom(ri);
      bestTo = rMvTo(ri);
    endif;
  endfor;

endsr;

// ═══════════════════════════════════════════════════════════════
// sqToAlg — convert square index to algebraic notation
// Returns 2-char string like 'e2'
// ═══════════════════════════════════════════════════════════════

dcl-proc sqToAlg;
  dcl-pi sqToAlg char(2);
    sqNum packed(3:0) value;
  end-pi;

  dcl-s aCol packed(3:0);
  dcl-s aRow packed(3:0);
  dcl-s result char(2);

  aCol = %rem(sqNum - 1 : 8) + 1;
  aRow = 9 - (%div(sqNum - 1 : 8) + 1);

  %subst(result : 1 : 1) = %subst('abcdefgh' : aCol : 1);
  %subst(result : 2 : 1) = %char(aRow);

  return result;

end-proc;

// ═══════════════════════════════════════════════════════════════
// printBoard — display the board via dsply
// ═══════════════════════════════════════════════════════════════

begsr printBoard;

  dcl-s pRow  packed(3:0);
  dcl-s pCol  packed(3:0);
  dcl-s pSq   packed(3:0);
  dcl-s pPc   packed(3:0);
  dcl-s pChar char(1);
  dcl-s pLine char(20);
  dcl-s pRank char(1);

  for pRow = 1 to 8;
    pRank = %char(9 - pRow);
    pLine = pRank + ' ';
    for pCol = 1 to 8;
      pSq = (pRow - 1) * 8 + pCol;
      pPc = board(pSq);
      select;
        when pPc = EMPTY;    pChar = '.';
        when pPc = wPAWN;    pChar = 'P';
        when pPc = wKNIGHT;  pChar = 'N';
        when pPc = wBISHOP;  pChar = 'B';
        when pPc = wROOK;    pChar = 'R';
        when pPc = wQUEEN;   pChar = 'Q';
        when pPc = wKING;    pChar = 'K';
        when pPc = bPAWN;    pChar = 'p';
        when pPc = bKNIGHT;  pChar = 'n';
        when pPc = bBISHOP;  pChar = 'b';
        when pPc = bROOK;    pChar = 'r';
        when pPc = bQUEEN;   pChar = 'q';
        when pPc = bKING;    pChar = 'k';
        other;               pChar = '?';
      endsl;
      pLine = %trimr(pLine) + ' ' + pChar;
    endfor;
    dsply pLine;
  endfor;
  dsply '  a b c d e f g h';

endsr;

// ═══════════════════════════════════════════════════════════════
// Main — engine plays both sides for 40 moves
// ═══════════════════════════════════════════════════════════════

dcl-proc Main;

  exsr initTables;
  exsr initBoard;

  dsply '=== RPG CHESS ENGINE ===';
  dsply 'Negamax alpha-beta, depth 4';
  dsply '';

  exsr printBoard;

  for moveNum = 1 to 40;

    // White move
    side = WHITE;
    exsr findBestMove;
    if bestFrom = 0;
      dsply 'White has no moves.';
      leave;
    endif;
    moveStr = %char(moveNum) + '. ' +
              sqToAlg(bestFrom) + sqToAlg(bestTo);
    dsply moveStr;
    sq = bestFrom;
    tgt = bestTo;
    exsr makeMove;

    // Black move
    side = BLACK;
    exsr findBestMove;
    if bestFrom = 0;
      dsply 'Black has no moves.';
      leave;
    endif;
    moveStr = %char(moveNum) + '... ' +
              sqToAlg(bestFrom) + sqToAlg(bestTo);
    dsply moveStr;
    sq = bestFrom;
    tgt = bestTo;
    exsr makeMove;

    if moveNum = 10 or moveNum = 20 or moveNum = 30 or moveNum = 40;
      exsr printBoard;
    endif;

  endfor;

  dsply '=== GAME COMPLETE ===';
  exsr printBoard;

  *inlr = *on;
  return;

end-proc;
