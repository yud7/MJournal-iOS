#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
echo "Готовлю MJournal для Mac. Первая сборка может занять минуту…"
bundle="$(bash scripts/build-mac.sh)"
open "$bundle" --args -AppleLanguages '(ru)' -AppleLocale ru_RU
echo "В приложении нажмите «Войти в журнал» и выберите взвод 101."
