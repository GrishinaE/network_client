#!/bin/bash
# Функциональное (приёмочное) тестирование сетевого клиента network_client
# Вариант: float, SHA-224, серверная соль SALT16, текстовый файл результатов

BIN="./network_client"
LOG="test_functional.log"
PASSED=0
FAILED=0

> "$LOG"

echo "=== Приёмочное (функциональное) тестирование network_client ==="

run_test() {
    local name="$1"
    local expected_rc="$2"
    shift 2
    echo "--- $name ---" >> "$LOG"
    "$@" >> "$LOG" 2>&1
    local rc=$?
    if [ "$rc" -eq "$expected_rc" ]; then
        echo "[PASS] $name"
        PASSED=$((PASSED + 1))
    else
        echo "[FAIL] $name (ожидался код $expected_rc, получен $rc)"
        FAILED=$((FAILED + 1))
    fi
}

# Подготовка тестовых файлов
python3 - << 'EOF'
import struct
with open("valid.bin", "wb") as f:
    vectors = [[1.0, 2.0, 3.0], [-1.2, -3.3], [2.234e12]]
    f.write(struct.pack("<I", len(vectors)))
    for v in vectors:
        f.write(struct.pack("<I", len(v)))
        for x in v:
            f.write(struct.pack("<f", x))
EOF
: > zero.bin
echo "user:P@ssW0rd" > auth.conf
echo "invalid_config_line" > bad_auth.conf

# Тесты CLI, файлов и сети
run_test "Тест 1: Справка без параметров" 0 "$BIN"
run_test "Тест 2: Справка -h" 0 "$BIN" -h
run_test "Тест 3: Справка --help" 0 "$BIN" --help
run_test "Тест 4: Отсутствует обязательный параметр -a" 1 "$BIN" -i valid.bin -o out.txt
run_test "Тест 5: Неизвестный параметр --unknown" 1 "$BIN" -a 127.0.0.1 -i valid.bin -o out.txt --unknown
run_test "Тест 6: Несуществующий входной файл" 2 "$BIN" -a 127.0.0.1 -i nonexistent.bin -o out.txt -c auth.conf
run_test "Тест 7: Пустой входной файл" 2 "$BIN" -a 127.0.0.1 -i zero.bin -o out.txt -c auth.conf
run_test "Тест 8: Некорректный файл конфигурации (без разделителя ':')" 2 "$BIN" -a 127.0.0.1 -i valid.bin -o out.txt -c bad_auth.conf
run_test "Тест 9: Сервер недоступен (Connection refused)" 3 "$BIN" -a 127.0.0.1 -p 39999 -i valid.bin -o out.txt -c auth.conf

# Тест 10: Полный цикл с учебным сервером (float:SHA224:server)
if [ -x "./vcalc" ]; then
    ./vcalc -t float -h SHA224 -s server -p 33333 -c auth.conf &
    SRV_PID=$!
    sleep 1
    run_test "Тест 10: Полный цикл работы с сервером (SHA-224 + текстовый вывод)" 0 \
        "$BIN" -a 127.0.0.1 -p 33333 -i valid.bin -o out.txt -c auth.conf
    if [ -f out.txt ]; then
        echo "Результат в out.txt: $(cat out.txt)"
    fi
    kill -15 "$SRV_PID" 2>/dev/null
    wait "$SRV_PID" 2>/dev/null
fi

echo "Итого: пройдено $PASSED, провалено $FAILED"
echo "Полный лог: $LOG"
