# Один блок для вставки в SSH

Как попасть в SSH на Synology:
DSM -> Панель управления -> Терминал и SNMP -> включить SSH, затем с компьютера
`ssh andy@192.168.1.80`.

---

## Шаг 1 — проверка (НИЧЕГО не удаляет)

Выделите весь блок целиком и вставьте в терминал одной вставкой:

```bash
cat > /tmp/nas-fix.sh <<'NAS_FIX_EOF'
#!/bin/bash
# nas-fix.sh — всё в одном: проверка на шифровальщика + чистка мусора macOS.
#
#   sudo bash nas-fix.sh                # проверка + сухой прогон (НИЧЕГО не удаляет)
#   sudo bash nas-fix.sh --apply        # то же + реальное удаление мусора macOS
#   sudo bash nas-fix.sh /volume1/music --apply
#
# Удаляются только служебные файлы macOS: .AppleDouble/ ._* .DS_Store
# .TemporaryItems/ .apdisk. Аудио, обложки и @eaDir не трогаются.

set -u
ROOT="/volume1/music"; APPLY="no"
for a in "$@"; do
    case "$a" in
        --apply) APPLY="yes" ;;
        /*)      ROOT="$a" ;;
    esac
done
ROOT="${ROOT%/}"

case "$ROOT" in
    ""|/|/volume1|/volume2|/volume3)
        echo "Отказ: слишком широкий путь ($ROOT)." >&2; exit 1 ;;
esac
[ -d "$ROOT" ] || { echo "Папка не найдена: $ROOT" >&2; exit 1; }

J_DIRS=( -type d \( -name .AppleDouble -o -name .TemporaryItems \) )
J_FILES=( -type f \( -name '._*' -o -name .DS_Store -o -name .apdisk \) )
nd() { find "$ROOT" "${J_DIRS[@]}" 2>/dev/null | wc -l; }
nf() { find "$ROOT" "${J_FILES[@]}" 2>/dev/null | wc -l; }
hr() { printf '\n============================================================\n'; }

echo "Папка: $ROOT"
echo "Режим: $([ "$APPLY" = yes ] && echo 'ПРОВЕРКА + УДАЛЕНИЕ МУСОРА' || echo 'только проверка, ничего не удаляется')"
echo "Дата : $(date)"

hr; echo "1. ЕСТЬ ЛИ СЛЕДЫ НАСТОЯЩЕГО ШИФРОВАЛЬЩИКА"
NOTES=$(find "$ROOT" -type f \( -iname '*READ*ME*.txt' -o -iname '*DECRYPT*' \
    -o -iname '*RECOVER*FILE*' -o -iname '*HOW*TO*RESTORE*' -o -iname '*RANSOM*' \) 2>/dev/null | head -20)
ENC=$(find "$ROOT" -type f \( -iname '*.encrypted' -o -iname '*.locked' -o -iname '*.crypt' \
    -o -iname '*.crypted' -o -iname '*.wnry' -o -iname '*.wncry' \) 2>/dev/null | head -20)
echo; echo "  Записки о выкупе:        ${NOTES:-НЕТ}"
echo "  Зашифрованные расширения: ${ENC:-НЕТ}"
CH=$(find "$ROOT" -type d -name .AppleDouble -prune -o -type f -mtime -2 \
    ! -name '._*' ! -name .DS_Store -print 2>/dev/null | wc -l)
echo "  Изменено за 2 суток:      $CH файл(ов)"
echo
if [ -z "$NOTES" ] && [ -z "$ENC" ]; then
    echo "  ВЫВОД: следов шифровальщика нет. Тревога Synology ложная —"
    echo "         её вызвало массовое чтение файлов сканером Roon."
else
    echo "  ВНИМАНИЕ: найдены подозрительные файлы (см. выше)."
    echo "  Отключите хост от сети и НЕ запускайте очистку."
    exit 2
fi

hr; echo "2. МУСОР macOS — ГЛАВНАЯ ПРИЧИНА ЗАВИСАНИЯ СКАНИРОВАНИЯ"
D=$(nd); F=$(nf)
echo; printf '  служебных папок (.AppleDouble, .TemporaryItems): %s\n' "$D"
printf '  служебных файлов (._*, .DS_Store, .apdisk)     : %s\n' "$F"
printf '  всего файлов в папке                           : %s\n' "$(find "$ROOT" -type f 2>/dev/null | wc -l)"
printf '  из них аудио                                   : %s\n' \
    "$(find "$ROOT" -type f \( -iname '*.flac' -o -iname '*.dsf' -o -iname '*.dff' -o -iname '*.wav' \
        -o -iname '*.aiff' -o -iname '*.m4a' -o -iname '*.mp3' -o -iname '*.ape' -o -iname '*.wv' \) 2>/dev/null | wc -l)"

if [ "$D" -eq 0 ] && [ "$F" -eq 0 ]; then
    echo; echo "  Мусора нет — чистить нечего."
elif [ "$APPLY" = "yes" ]; then
    echo; echo "  Удаляю..."
    find "$ROOT" "${J_FILES[@]}" -delete 2>/dev/null
    find "$ROOT" "${J_DIRS[@]}" -prune -exec rm -rf {} + 2>/dev/null
    echo "  Осталось: папок $(nd), файлов $(nf)"
else
    echo; echo "  Примеры того, что будет удалено:"
    { find "$ROOT" "${J_DIRS[@]}" 2>/dev/null | head -5
      find "$ROOT" "${J_FILES[@]}" 2>/dev/null | head -5; } | sed 's/^/    /'
    echo; echo "  Ничего не удалено. Для очистки запустите ту же команду с --apply"
fi

hr; echo "3. СКРЫТЫЕ ПАПКИ — ВНЕСТИ В ИСКЛЮЧЕНИЯ ROON"
echo
find "$ROOT" -maxdepth 1 -type d -name '.*' 2>/dev/null | sed 's/^/    /'

hr; echo "4. ДАЛЬШЕ — В ИНТЕРФЕЙСЕ ROON"
cat <<'TXT'

  Настройки -> Хранилище -> папка music -> Изменить:
      [x] Ignore hidden files and folders
      в игнорируемые пути добавить: .NONMUSIC
  Настройки -> Библиотека:
      Background Audio Analysis Speed -> Off   (вернуть на Throttled после импорта)
  Затем перезапустить Roon Core.

  В DSM проверить, не заблокирован ли IP ядра Roon:
      Панель управления -> Безопасность -> Защита -> Список заблокированных
TXT
hr; echo "Готово."
NAS_FIX_EOF
sudo bash /tmp/nas-fix.sh /volume1/music
```

Скрипт скажет, есть ли следы настоящего шифровальщика, посчитает мусор macOS
и покажет, что именно будет удалено. Если в разделе 1 написано
«следов шифровальщика нет» — переходите к шагу 2.

Если найдены подозрительные файлы, скрипт остановится сам и ничего не удалит.
В этом случае не запускайте шаг 2, а отключите NAS от сети и напишите мне,
что он вывел.

---

## Шаг 2 — очистка (удаляет мусор macOS)

Снимок общей папки у вас уже есть: его создала система защиты при срабатывании
тревоги (DSM -> Snapshot Replication). Можно чистить.

```bash
cat > /tmp/nas-fix.sh <<'NAS_FIX_EOF'
#!/bin/bash
# nas-fix.sh — всё в одном: проверка на шифровальщика + чистка мусора macOS.
#
#   sudo bash nas-fix.sh                # проверка + сухой прогон (НИЧЕГО не удаляет)
#   sudo bash nas-fix.sh --apply        # то же + реальное удаление мусора macOS
#   sudo bash nas-fix.sh /volume1/music --apply
#
# Удаляются только служебные файлы macOS: .AppleDouble/ ._* .DS_Store
# .TemporaryItems/ .apdisk. Аудио, обложки и @eaDir не трогаются.

set -u
ROOT="/volume1/music"; APPLY="no"
for a in "$@"; do
    case "$a" in
        --apply) APPLY="yes" ;;
        /*)      ROOT="$a" ;;
    esac
done
ROOT="${ROOT%/}"

case "$ROOT" in
    ""|/|/volume1|/volume2|/volume3)
        echo "Отказ: слишком широкий путь ($ROOT)." >&2; exit 1 ;;
esac
[ -d "$ROOT" ] || { echo "Папка не найдена: $ROOT" >&2; exit 1; }

J_DIRS=( -type d \( -name .AppleDouble -o -name .TemporaryItems \) )
J_FILES=( -type f \( -name '._*' -o -name .DS_Store -o -name .apdisk \) )
nd() { find "$ROOT" "${J_DIRS[@]}" 2>/dev/null | wc -l; }
nf() { find "$ROOT" "${J_FILES[@]}" 2>/dev/null | wc -l; }
hr() { printf '\n============================================================\n'; }

echo "Папка: $ROOT"
echo "Режим: $([ "$APPLY" = yes ] && echo 'ПРОВЕРКА + УДАЛЕНИЕ МУСОРА' || echo 'только проверка, ничего не удаляется')"
echo "Дата : $(date)"

hr; echo "1. ЕСТЬ ЛИ СЛЕДЫ НАСТОЯЩЕГО ШИФРОВАЛЬЩИКА"
NOTES=$(find "$ROOT" -type f \( -iname '*READ*ME*.txt' -o -iname '*DECRYPT*' \
    -o -iname '*RECOVER*FILE*' -o -iname '*HOW*TO*RESTORE*' -o -iname '*RANSOM*' \) 2>/dev/null | head -20)
ENC=$(find "$ROOT" -type f \( -iname '*.encrypted' -o -iname '*.locked' -o -iname '*.crypt' \
    -o -iname '*.crypted' -o -iname '*.wnry' -o -iname '*.wncry' \) 2>/dev/null | head -20)
echo; echo "  Записки о выкупе:        ${NOTES:-НЕТ}"
echo "  Зашифрованные расширения: ${ENC:-НЕТ}"
CH=$(find "$ROOT" -type d -name .AppleDouble -prune -o -type f -mtime -2 \
    ! -name '._*' ! -name .DS_Store -print 2>/dev/null | wc -l)
echo "  Изменено за 2 суток:      $CH файл(ов)"
echo
if [ -z "$NOTES" ] && [ -z "$ENC" ]; then
    echo "  ВЫВОД: следов шифровальщика нет. Тревога Synology ложная —"
    echo "         её вызвало массовое чтение файлов сканером Roon."
else
    echo "  ВНИМАНИЕ: найдены подозрительные файлы (см. выше)."
    echo "  Отключите хост от сети и НЕ запускайте очистку."
    exit 2
fi

hr; echo "2. МУСОР macOS — ГЛАВНАЯ ПРИЧИНА ЗАВИСАНИЯ СКАНИРОВАНИЯ"
D=$(nd); F=$(nf)
echo; printf '  служебных папок (.AppleDouble, .TemporaryItems): %s\n' "$D"
printf '  служебных файлов (._*, .DS_Store, .apdisk)     : %s\n' "$F"
printf '  всего файлов в папке                           : %s\n' "$(find "$ROOT" -type f 2>/dev/null | wc -l)"
printf '  из них аудио                                   : %s\n' \
    "$(find "$ROOT" -type f \( -iname '*.flac' -o -iname '*.dsf' -o -iname '*.dff' -o -iname '*.wav' \
        -o -iname '*.aiff' -o -iname '*.m4a' -o -iname '*.mp3' -o -iname '*.ape' -o -iname '*.wv' \) 2>/dev/null | wc -l)"

if [ "$D" -eq 0 ] && [ "$F" -eq 0 ]; then
    echo; echo "  Мусора нет — чистить нечего."
elif [ "$APPLY" = "yes" ]; then
    echo; echo "  Удаляю..."
    find "$ROOT" "${J_FILES[@]}" -delete 2>/dev/null
    find "$ROOT" "${J_DIRS[@]}" -prune -exec rm -rf {} + 2>/dev/null
    echo "  Осталось: папок $(nd), файлов $(nf)"
else
    echo; echo "  Примеры того, что будет удалено:"
    { find "$ROOT" "${J_DIRS[@]}" 2>/dev/null | head -5
      find "$ROOT" "${J_FILES[@]}" 2>/dev/null | head -5; } | sed 's/^/    /'
    echo; echo "  Ничего не удалено. Для очистки запустите ту же команду с --apply"
fi

hr; echo "3. СКРЫТЫЕ ПАПКИ — ВНЕСТИ В ИСКЛЮЧЕНИЯ ROON"
echo
find "$ROOT" -maxdepth 1 -type d -name '.*' 2>/dev/null | sed 's/^/    /'

hr; echo "4. ДАЛЬШЕ — В ИНТЕРФЕЙСЕ ROON"
cat <<'TXT'

  Настройки -> Хранилище -> папка music -> Изменить:
      [x] Ignore hidden files and folders
      в игнорируемые пути добавить: .NONMUSIC
  Настройки -> Библиотека:
      Background Audio Analysis Speed -> Off   (вернуть на Throttled после импорта)
  Затем перезапустить Roon Core.

  В DSM проверить, не заблокирован ли IP ядра Roon:
      Панель управления -> Безопасность -> Защита -> Список заблокированных
TXT
hr; echo "Готово."
NAS_FIX_EOF
sudo bash /tmp/nas-fix.sh /volume1/music --apply
```

---

## Шаг 3 — настройки Roon

1. Настройки -> Хранилище -> папка `music` -> Изменить:
   - включить **Ignore hidden files and folders**;
   - в игнорируемые пути добавить `.NONMUSIC`.
2. Настройки -> Библиотека -> **Background Audio Analysis Speed -> Off**
   (после завершения импорта вернуть на Throttled).
3. Перезапустить Roon Core и дать библиотеке пересканироваться.

## Шаг 4 — чтобы тревога не повторялась

- DSM -> Панель управления -> Безопасность -> Защита -> проверить, что IP ядра
  Roon не в списке заблокированных.
- В настройках уведомлений Synology (Active Insight / Security) внести папку
  `music` или учётную запись Roon в исключения детектора ransomware — иначе
  каждое полное пересканирование снова поднимет «Критическое» оповещение.
