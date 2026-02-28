SET SERVEROUTPUT ON;

DEFINE user_start_pos = 'a11'; -- Стартовая позиция (от 1 до 9999)
DEFINE user_n = '2';  -- Количество решений

DECLARE
    start_pos VARCHAR2(2);  -- начальная позиция
    want_n PLS_INTEGER;  -- сколько решений найти
    
    -- Ассоциативные массивы (индексные таблицы)
    TYPE row_tab IS TABLE OF  -- строка таблицы
        PLS_INTEGER
        INDEX BY PLS_INTEGER;
    TYPE board_tab IS TABLE OF  -- таблица строк row_tab (получается сама доска)
        row_tab
        INDEX BY PLS_INTEGER;
    
    TYPE int_tab IS TABLE OF  -- строка таблицы кандидатов
        PLS_INTEGER
        INDEX BY PLS_INTEGER;
    TYPE cand_tab IS TABLE OF  -- таблица строк int_tab (получается таблица кандидатов)
        int_tab
        INDEX BY PLS_INTEGER;
    
    -- Доска 8x8
    board board_tab;
    
    -- Возможные ходы коня
    dr int_tab;  -- строки
    dc int_tab;  -- столбцы
    
    -- Стек для поиска
    stack_r int_tab;  -- строки
    stack_c int_tab;  -- столбцы
    stack_next int_tab;  -- какого кандидата на этом уровне будем пробовать следующим
    cand_cnt int_tab;  -- сколько кандидатов на этом уровне
    
    -- Кандидаты ходов на каждом уровне
    cand_r cand_tab;
    cand_c cand_tab;
    cand_deg cand_tab;
    
    -- Стек ходов, чтобы можно было откатываться при DFS
    start_r PLS_INTEGER;  -- номер стартовой позиции в ряду
    start_c PLS_INTEGER;  -- номер стартовой позиции в столбце
    
    depth PLS_INTEGER := 0;  -- глубина (номер текущего хода)
    found PLS_INTEGER := 0;  -- кол-во найденных решений
    --i PLS_INTEGER; j PLS_INTEGER;
    k PLS_INTEGER;  -- подсчет кол-ва кандидатов
    nr PLS_INTEGER; nc PLS_INTEGER;
    degree PLS_INTEGER;
    rr PLS_INTEGER; cc PLS_INTEGER;  -- для подсчета степени
    
    -- Пользовательские исключения
    e_wrong_n EXCEPTION;
    e_wrong_start_pos EXCEPTION;
BEGIN
    start_pos := '&user_start_pos';  -- начальная позиция
    want_n := '&user_n';  -- сколько решений найти
    start_r := TO_NUMBER(SUBSTR(start_pos, 2, 1));  -- получаем номер стартового ряда
    
    -- Проверка корректности n
    IF want_n < 1 OR want_n > 9999 THEN
        RAISE e_wrong_n;
    END IF;
    -- Проверка корректности номера стартовой позиции
    IF start_r NOT BETWEEN 1 AND 8 THEN
        RAISE e_wrong_start_pos;
    END IF;
    
    -- Разбор стартового столбца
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
        
    -- Инициализация доски 8x8
    FOR i IN 1..8 LOOP
        FOR j IN 1..8 LOOP
            board(i)(j) := 0;
        END LOOP;
    END LOOP;
    
    -- Все возможные ходы коня
    dr(1) := 2;  dc(1) := 1;  -- например, конь может ходить 2 вправо и 1 вверх
    dr(2) := 1;  dc(2) := 2;  -- или 1 вправо и 2 вверх
    dr(3) := -1; dc(3) := 2;  -- или 1 влево и 2 вверх
    dr(4) := -2; dc(4) := 1;  -- и так далее
    dr(5) := -2; dc(5) := -1;
    dr(6) := -1; dc(6) := -2;
    dr(7) := 1;  dc(7) := -2;
    dr(8) := 2;  dc(8) := -1;
    
    -- Старт
    board(start_r)(start_c) := 1;  -- помечаем старт на доске (1)
    depth := 1;  -- глубина = 1
    stack_r(1) := start_r;  -- стек ходов, чтобы можно было откатываться при DFS
    stack_c(1) := start_c;
    stack_next(1) := 1;  -- какого кандидата на этом уровне будем пробовать следующим
    cand_cnt(1) := 0;  -- кол-во кандидатов
    
    -- Основной цикл поиска  
    WHILE depth > 0 AND found < want_n LOOP
        -- Если заполнены все 64 клетки
        IF depth = 64 THEN
            -- Проверка замкнутости
            FOR i IN 1..8 LOOP
                IF stack_r(depth) + dr(i) = start_r AND stack_c(depth) + dc(i) = start_c THEN
                    -- если можно вернуться в стартовую позицию, то решение найдено
                    found := found + 1;
                    DBMS_OUTPUT.PUT_LINE('Решение #' || found);
                    
                    -- Вывод всей доски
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
            
            -- откат в начало
            board(stack_r(depth))(stack_c(depth)) := 0;
            depth := depth - 1;
            CONTINUE;
        END IF;
        
        -- Построение кандидатов
        -- На каждом уровне ищем все возможные непосещённые клетки, куда конь может сходить
        IF cand_cnt(depth) = 0 THEN  -- если 0 кандидатов, то ищем их
            k := 0;  -- текущее кол-во кандидатов
            FOR i IN 1..8 LOOP
                nr := stack_r(depth) + dr(i);
                nc := stack_c(depth) + dc(i);
            
                IF nr BETWEEN 1 AND 8 AND nc BETWEEN 1 AND 8 AND board(nr)(nc) = 0 THEN
                    k := k + 1;  -- найден кандидат (пустая клетка)
                    cand_r(depth)(k) := nr;
                    cand_c(depth)(k) := nc;
                    
                    -- считаем степень (degree) кандидата - сколько новых клеток можно будет посетить из этой позиции.
                    -- (это эвристика Ворнсдорфа, которая ускоряет поиск, выбирая ходы с наименьшей степенью сначала)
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
            
            cand_cnt(depth) := k;  -- устанавливаем значение в таблицу
            
            -- После вычисления всех кандидатов - сортируем по степени
            -- (чтобы потом сначала выбирать ходы с наименьшей степенью)
            FOR i IN 1..(k-1) LOOP
                FOR j IN (i+1)..k LOOP
                    IF cand_deg(depth)(j) < cand_deg(depth)(i) THEN
                        -- меняем местами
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
        
        -- Переход к следующему кандидату на доске
        -- если ещё остались кандидаты на текущем уровне, то берём следующего, отмечаем ход на доске, увеличиваем depth
        -- если кандидаты закончились - откатываемся (backtracking)
        IF stack_next(depth) <= cand_cnt(depth) THEN
            -- выбираем следующего кандидата и идём глубже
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
            -- откат, если кандидаты закончились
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
