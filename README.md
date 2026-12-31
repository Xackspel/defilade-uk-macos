# defilade-uk-macos

Українська локалізація для гри **Defilade** на **macOS** (Universal 2: Apple Silicon + Intel).

## Особливості
- **Жоден оригінальний файл гри не змінюється.** `Defilade.pck`, бінарник гри та оригінальний `libgodotsteam` залишаються недоторканими.
- Перекладено **2 786** точних рядків + **127** динамічних шаблонів (меню, режими, налаштування, лобі, Wiki, оновлення/Patch Notes, будівництво баз та укріплень, FPV OSD, звання, склад відділень, діалоги збережень, бойові сповіщення та вигуки бійців).
- Рантайм-патчер підключає **92** UI-скрипти `.gdc` для коректного перекладу кастомно намальованого інтерфейсу (без зміни файлів гри).
- Автоматичний кириличний fallback-шрифт (`І`, `Ї`, `Є`, `Ґ`) з підтримкою власного `mod/defilade_uk/fonts/custom.ttf`.
- Гарячі клавіші прямо у грі:
  - **`F7`** — перезавантажити словник (`messages_uk.json` і `patterns_uk.json`) без перезапуску гри.
  - **`F8`** — перемкнути мову Українська ↔ English на льоту.

## Сумісність
- macOS 11+ (Apple Silicon `arm64` та Intel `x86_64`).
- Перевірено на Defilade `v0.1.261` – `v0.1.283`.

## Встановлення
```bash
git clone https://github.com/Xackspel/defilade-uk-macos.git
cd defilade-uk-macos
./scripts/install.sh
```
Або з власним шляхом до папки гри:
```bash
./scripts/install.sh "/шлях/до/Steam/steamapps/common/Defilade"
```
Також можна завантажити готовий архів `defilade-uk-macos-v1.0.1.zip` із розділу **Releases**, або за посиланням [defilade-uk-macos-v1.0.1.zip](https://github.com/Xackspel/defilade-uk-macos/releases/download/v1.0.1/defilade-uk-macos-v1.0.1.zip), потім розпакувати його й запустити `./scripts/install.sh` у Терміналі.

## Видалення
```bash
./scripts/uninstall.sh
```

## Для розробників
- Перезбірка проксі-бібліотеки (Universal 2):
  ```bash
  ./loader/mac/build_mac.sh
  ```
- Збірка релізного `.zip`-архіву (автоматично вимикає `log_missing` для гравців):
  ```bash
  ./scripts/package.sh
  ```
- Щоб збирати неперекладені рядки під час гри, увімкніть `log_missing = true` у `mod/defilade_uk/config.cfg`, а потім перевіряйте через:
  ```bash
  ./scripts/show_misses.sh 100
  ```

## Структура проєкту
- `loader/mac/proxy_mac.c` — C-проксі для `libgodotsteam` (Universal 2).
- `loader/mac/build_mac.sh` — збірка, підпис та самоперевірка dylib.
- `mod/defilade_uk/bootstrap.gd` — точка входу Godot autoload.
- `mod/defilade_uk/patcher.gd` — локальний `.gdc` display-hook патчер (кешується у `user://defilade_uk/overlay_uk.zip`).
- `mod/defilade_uk/translator.gd` — кастомний `Translation` (точний пошук, case-insensitive, regex-шаблони, лог пропусків).
- `mod/defilade_uk/font_patch.gd` — кириличні шрифти (fallback).
- `mod/defilade_uk/messages_uk.json` — український словник + карта `sinks`.
- `mod/defilade_uk/patterns_uk.json` — шаблони динамічних рядків.
- `scripts/` — `install.sh`, `uninstall.sh`, `package.sh`, `show_misses.sh`.

## Ліцензія та подяки
MIT — див. [LICENSE](LICENSE).  
Архітектура macOS-проксі `libgodotsteam`, мінімальний `gdextension_interface.h` (MIT, Godot Engine) та підхід рантайм `.gdc`-патчера адаптовані з відкритого проєкту [Defilade_zh](https://github.com/Minidoracat/Defilade_zh).
