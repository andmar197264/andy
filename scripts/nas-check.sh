#!/bin/bash
# nas-check.sh — read-only диагностика общей папки music на Synology.
# Ничего не меняет и не удаляет. Запускать по SSH на NAS:
#   sudo bash nas-check.sh [/volume1/music]

set -u
ROOT="${1:-/volume1/music}"

hr() { printf '\n%s\n' "------------------------------------------------------------"; }

if [ ! -d "$ROOT" ]; then
    echo "Папка не найдена: $ROOT" >&2
    exit 1
fi

echo "Проверяю: $ROOT"
echo "Дата: $(date)"

hr
echo "1. ПРИЗНАКИ НАСТОЯЩЕГО ШИФРОВАЛЬЩИКА"
echo
echo "Записки о выкупе (если строк ниже нет — их нет):"
find "$ROOT" \( -iname "*READ*ME*.txt"  -o -iname "*DECRYPT*" \
    -o -iname "*RECOVER*FILE*" -o -iname "*HOW*TO*RESTORE*" \
    -o -iname "*RANSOM*" \) -type f 2>/dev/null | head -20

echo
echo "Файлы с типичными расширениями шифровальщиков:"
find "$ROOT" \( -iname "*.encrypted" -o -iname "*.locked" -o -iname "*.crypt" \
    -o -iname "*.crypted" -o -iname "*.enc" -o -iname "*.wnry" \
    -o -iname "*.wncry" \) -type f 2>/dev/null | head -20

echo
echo "Файлы, изменённые за последние 2 суток (не считая мусора macOS):"
find "$ROOT" -type d -name ".AppleDouble" -prune -o -type f -mtime -2 ! -name "._*" ! -name ".DS_Store" -print 2>/dev/null | head -30
echo "  всего таких файлов: $(find "$ROOT" -type d -name '.AppleDouble' -prune -o -type f -mtime -2 ! -name '._*' ! -name '.DS_Store' -print 2>/dev/null | wc -l)"

hr
echo "2. МУСОР macOS (он же — главный тормоз сканирования)"
echo
printf '  папок .AppleDouble : %s\n' "$(find "$ROOT" -type d -name '.AppleDouble' 2>/dev/null | wc -l)"
printf '  файлов ._*         : %s\n' "$(find "$ROOT" -type f -name '._*' 2>/dev/null | wc -l)"
printf '  файлов .DS_Store   : %s\n' "$(find "$ROOT" -type f -name '.DS_Store' 2>/dev/null | wc -l)"
printf '  папок .TemporaryItems / .Trashes: %s\n' \
    "$(find "$ROOT" -type d \( -name '.TemporaryItems' -o -name '.Trashes' \) 2>/dev/null | wc -l)"

hr
echo "3. ОБЪЁМ БИБЛИОТЕКИ"
echo
printf '  всего файлов       : %s\n' "$(find "$ROOT" -type f 2>/dev/null | wc -l)"
printf '  аудиофайлов        : %s\n' "$(find "$ROOT" -type f \( -iname '*.flac' -o -iname '*.dsf' \
    -o -iname '*.dff' -o -iname '*.wav' -o -iname '*.aiff' -o -iname '*.m4a' \
    -o -iname '*.mp3' -o -iname '*.ape' -o -iname '*.wv' \) 2>/dev/null | wc -l)"
printf '  скрытых папок в корне: %s\n' "$(find "$ROOT" -maxdepth 1 -type d -name '.*' 2>/dev/null | wc -l)"
echo
echo "  Скрытые папки верхнего уровня (кандидаты в исключения Roon):"
find "$ROOT" -maxdepth 1 -type d -name '.*' 2>/dev/null | sed 's/^/    /'

hr
echo "4. ДИСК"
df -h "$ROOT" 2>/dev/null

hr
echo "5. АВТОБЛОКИРОВКА (не заблокирован ли IP ядра Roon)"
echo
if [ -f /etc/synoautoblock.db ] && command -v sqlite3 >/dev/null 2>&1; then
    sqlite3 /etc/synoautoblock.db \
        "SELECT IP, Deny, RecordTime FROM AutoBlockIP;" 2>/dev/null | sed 's/^/  /' \
        || echo "  не удалось прочитать (нужен sudo)"
else
    echo "  Проверьте вручную: DSM -> Панель управления -> Безопасность -> Защита -> Разрешить/Заблокировать"
fi

hr
echo "Готово. Ничего не изменено."
