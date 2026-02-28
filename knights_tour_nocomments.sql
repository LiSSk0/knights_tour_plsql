SET SERVEROUTPUT ON;

DEFINE user_start_pos = 'a1'; -- Стартовая позиция (от 1 до 9999)
DEFINE user_n = '2';  -- Количество решений

DECLARE
    start_pos VARCHAR2(2);
    want_n PLS_INTEGER;

    TYPE row_tab IS TABLE OF
        PLS_INTEGER
        INDEX BY PLS_INTEGER;
    TYPE board_tab IS TABLE OF
        row_tab
        INDEX BY PLS_INTEGER;
    
    TYPE int_tab IS TABLE OF
        PLS_INTEGER
        INDEX BY PLS_INTEGER;
    TYPE cand_tab IS TABLE OF
        int_tab
        INDEX BY PLS_INTEGER;
    
    board board_tab;
    
    dr int_tab;
    dc int_tab;
    
    stack_r int_tab;
    stack_c int_tab;
    stack_next int_tab;
    cand_cnt int_tab;
    
    cand_r cand_tab;
    cand_c cand_tab;
    cand_deg cand_tab;
    
    start_r PLS_INTEGER;
    start_c PLS_INTEGER;
    
    depth PLS_INTEGER := 0;
    found PLS_INTEGER := 0;
    k PLS_INTEGER;
    nr PLS_INTEGER; nc PLS_INTEGER;
    degree PLS_INTEGER;
    rr PLS_INTEGER; cc PLS_INTEGER;
    
    e_wrong_n EXCEPTION;
    e_wrong_start_pos EXCEPTION;
BEGIN
    start_pos := '&user_start_pos';
    want_n := '&user_n';
    start_r := TO_NUMBER(SUBSTR(start_pos, 2, 1));
    
    IF want_n < 1 OR want_n > 9999 THEN
        RAISE e_wrong_n;
    END IF;
    IF start_r NOT BETWEEN 1 AND 8 THEN
        RAISE e_wrong_start_pos;
    END IF;
    
    CASE LOWER(SUBSTR(start_pos, 1, 1))
        WHEN 'a' THEN start_c := 1;
        WHEN 'b' THEN start_c := 2;
        WHEN 'c' THEN start_c := 3;
        WHEN 'd' THEN start_c := 4;
        WHEN 'e' THEN start_c := 5;
        WHEN 'f' THEN start_c := 6;
        WHEN 'g' THEN start_c := 7;
        WHEN 'h' THEN start_c := 8;
        ELSE
            RAISE e_wrong_start_pos;
    END CASE;
        
    FOR i IN 1..8 LOOP
        FOR j IN 1..8 LOOP
            board(i)(j) := 0;
        END LOOP;
    END LOOP;
    
    dr(1) := 2;  dc(1) := 1; 
    dr(2) := 1;  dc(2) := 2; 
    dr(3) := -1; dc(3) := 2; 
    dr(4) := -2; dc(4) := 1; 
    dr(5) := -2; dc(5) := -1;
    dr(6) := -1; dc(6) := -2;
    dr(7) := 1;  dc(7) := -2;
    dr(8) := 2;  dc(8) := -1;
    
    board(start_r)(start_c) := 1; 
    depth := 1; 
    stack_r(1) := start_r;
    stack_c(1) := start_c;
    stack_next(1) := 1; 
    cand_cnt(1) := 0;
    
    WHILE depth > 0 AND found < want_n LOOP
        IF depth = 64 THEN
            FOR i IN 1..8 LOOP
                IF stack_r(depth) + dr(i) = start_r AND stack_c(depth) + dc(i) = start_c THEN
                    found := found + 1;
                    DBMS_OUTPUT.PUT_LINE('Решение #' || found);
                    
                    FOR rr IN REVERSE 1..8 LOOP
                        DECLARE
                            line VARCHAR2(2000) := rr || ' |';
                        BEGIN
                            FOR cc IN 1..8 LOOP
                                line := line || LPAD(board(rr)(cc), 2, '0') || '|';
                            END LOOP;
                            DBMS_OUTPUT.PUT_LINE(line);
                        END;
                    END LOOP;
                    DBMS_OUTPUT.PUT_LINE('   a  b  c  d  e  f  g  h');
                    DBMS_OUTPUT.PUT_LINE('');
                END IF;
            END LOOP;
            
            board(stack_r(depth))(stack_c(depth)) := 0;
            depth := depth - 1;
            CONTINUE;
        END IF;
        
        IF cand_cnt(depth) = 0 THEN
            k := 0; 
            FOR i IN 1..8 LOOP
                nr := stack_r(depth) + dr(i);
                nc := stack_c(depth) + dc(i);
            
                IF nr BETWEEN 1 AND 8 AND nc BETWEEN 1 AND 8 AND board(nr)(nc) = 0 THEN
                    k := k + 1;
                    cand_r(depth)(k) := nr;
                    cand_c(depth)(k) := nc;
                    
                    degree := 0;
                    FOR j IN 1..8 LOOP
                        rr := nr + dr(j);
                        cc := nc + dc(j);
                        IF rr BETWEEN 1 AND 8 AND cc BETWEEN 1 AND 8 AND board(rr)(cc) = 0 THEN
                          degree := degree + 1;
                        END IF;
                    END LOOP;
                    
                    cand_deg(depth)(k) := degree;
                END IF;
            END LOOP;
            
            cand_cnt(depth) := k;
            
            FOR i IN 1..(k-1) LOOP
                FOR j IN (i+1)..k LOOP
                    IF cand_deg(depth)(j) < cand_deg(depth)(i) THEN
                        nr := cand_r(depth)(i);
                        nc := cand_c(depth)(i);
                        degree := cand_deg(depth)(i);
                        
                        cand_r(depth)(i) := cand_r(depth)(j);
                        cand_c(depth)(i) := cand_c(depth)(j);
                        cand_deg(depth)(i) := cand_deg(depth)(j);
                        
                        cand_r(depth)(j) := nr;
                        cand_c(depth)(j) := nc;
                        cand_deg(depth)(j) := degree;
                    END IF;
                END LOOP;
            END LOOP;
            
            stack_next(depth) := 1;
        END IF;
        
        IF stack_next(depth) <= cand_cnt(depth) THEN
            nr := cand_r(depth)(stack_next(depth));
            nc := cand_c(depth)(stack_next(depth));
            stack_next(depth) := stack_next(depth) + 1;
            
            board(nr)(nc) := depth + 1;
            
            depth := depth + 1;
            stack_r(depth) := nr;
            stack_c(depth) := nc;
            cand_cnt(depth) := 0;
            stack_next(depth) := 1;
        ELSE
            board(stack_r(depth))(stack_c(depth)) := 0;
            cand_cnt(depth) := 0;
            depth := depth - 1;
        END IF;
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('Стартовая позиция: ' || start_pos || ', кол-во решений: ' || found);
EXCEPTION
    WHEN e_wrong_n THEN
        DBMS_OUTPUT.PUT_LINE('Введено некорректное количество решений: ' || want_n || '. Должно быть от 1 до 9999 включительно.');
    WHEN e_wrong_start_pos THEN
        DBMS_OUTPUT.PUT_LINE('Введена неверная позиция: ' || start_pos || '.');
    WHEN VALUE_ERROR THEN
        DBMS_OUTPUT.PUT_LINE('Ошибка преобразования данных. Проверьте ввод.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Непредвиденная ошибка!');
        DBMS_OUTPUT.PUT_LINE('Код ошибки: ' || SQLCODE);
        DBMS_OUTPUT.PUT_LINE('Текст ошибки: ' || SQLERRM);
END;
/
