#!/bin/bash
# nas-clean-macos-junk.sh — удаление мусора macOS из музыкальной папки на Synology.
#
# По умолчанию НИЧЕГО НЕ УДАЛЯЕТ — только показывает, что будет удалено.
# Чтобы удалить на самом деле, добавьте --apply:
#
#   sudo bash nas-clean-macos-junk.sh /volume1/music           # сухой прогон
#   sudo bash nas-clean-macos-junk.sh /volume1/music --apply   # удалить
#
# Удаляются ТОЛЬКО служебные файлы macOS:
#   .AppleDouble/  ._*  .DS_Store  .TemporaryItems/  .apdisk
# Аудиофайлы, обложки (Folder.jpg, cover.jpg) и @eaDir (миниатюры Synology)
# НЕ ТРОГАЮТСЯ.
#
# ПЕРЕД ЗАПУСКОМ С --apply: убедитесь, что есть снимок (снапшот) общей папки.

set -u
ROOT="${1:-/volume1/music}"
APPLY="no"
for arg in "$@"; do
    [ "$arg" = "--apply" ] && APPLY="yes"
done

case "$ROOT" in
    /|/volume1|/volume2|/volume1/|/volume2/)
        echo "Отказ: слишком широкий путь ($ROOT). Укажите конкретную общую папку." >&2
        exit 1
        ;;
esac

if [ ! -d "$ROOT" ]; then
    echo "Папка не найдена: $ROOT" >&2
    exit 1
fi

echo "Папка : $ROOT"
echo "Режим : $([ "$APPLY" = yes ] && echo 'УДАЛЕНИЕ' || echo 'сухой прогон (ничего не удаляется)')"
echo

count_dirs=$(find "$ROOT" -type d \( -name '.AppleDouble' -o -name '.TemporaryItems' \) 2>/dev/null | wc -l)
count_files=$(find "$ROOT" -type f \( -name '._*' -o -name '.DS_Store' -o -name '.apdisk' \) 2>/dev/null | wc -l)

echo "Найдено:"
printf '  служебных папок (.AppleDouble, .TemporaryItems) : %s\n' "$count_dirs"
printf '  служебных файлов (._*, .DS_Store, .apdisk)      : %s\n' "$count_files"
echo

if [ "$count_dirs" -eq 0 ] && [ "$count_files" -eq 0 ]; then
    echo "Мусора macOS нет — чистить нечего."
    exit 0
fi

if [ "$APPLY" != "yes" ]; then
    echo "Примеры того, что будет удалено (первые 20 строк):"
    find "$ROOT" -type d \( -name '.AppleDouble' -o -name '.TemporaryItems' \) 2>/dev/null | head -10 | sed 's/^/  /'
    find "$ROOT" -type f \( -name '._*' -o -name '.DS_Store' -o -name '.apdisk' \) 2>/dev/null | head -10 | sed 's/^/  /'
    echo
    echo "Ничего не удалено. Для реального удаления запустите тот же скрипт с --apply."
    exit 0
fi

echo "Удаляю служебные файлы..."
find "$ROOT" -type f \( -name '._*' -o -name '.DS_Store' -o -name '.apdisk' \) -delete 2>/dev/null
echo "Удаляю служебные папки..."
find "$ROOT" -type d \( -name '.AppleDouble' -o -name '.TemporaryItems' \) -prune -exec rm -rf {} + 2>/dev/null

echo
echo "Осталось после очистки:"
printf '  служебных папок : %s\n' "$(find "$ROOT" -type d \( -name '.AppleDouble' -o -name '.TemporaryItems' \) 2>/dev/null | wc -l)"
printf '  служебных файлов: %s\n' "$(find "$ROOT" -type f \( -name '._*' -o -name '.DS_Store' -o -name '.apdisk' \) 2>/dev/null | wc -l)"
echo
echo "Готово. Теперь перезапустите Roon Core и дайте библиотеке пересканироваться."
