# subagent-auto-opencode

[English](README.md) | [Русский](README.ru.md)

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![OpenCode](https://img.shields.io/badge/OpenCode-V2-blue)

Скил и три субагента, которые заставляют OpenCode делегировать код и проверять его блокирующим ревью.

Главный агент перестаёт писать и ревьюить собственный diff. `implementer` пишет и чинит код, `reviewer` проверяет его read-only, а `debugger` находит root cause до того, как кто-то тронет код.

## Зачем я это сделал

Я пользуюсь OpenCode каждый день и постоянно упирался в одну и ту же проблему: главный агент пишет изменение, сам смотрит на свой diff и объявляет победу. Мелкие регрессии проскакивают, потому что один и тот же контекст и пишет, и судит работу.

Я собрал этот скил и трёх субагентов, чтобы разделить эти роли. Координатор держит свой контекст для маршрутизации и решений; писатель, ревьюер и дебаггер получают свежий контекст и точный бриф. Ревьюер не может править файлы и запускать shell, поэтому «read-only» обеспечен правами, а не вежливой просьбой.

Это репозиторий той связки, которой я пользуюсь сам. Это не фреймворк и здесь не зафиксирована модель: субагенты наследуют модель текущей сессии.

## Что вы получаете

| Компонент | Роль | Edit | Shell | Commit |
|---|---|---|---|---|
| Скил `subagent-orchestration` | Маршрутизирует работу и ведёт цикл ревью | — | — | — |
| `implementer` | Пишет и чинит код, гоняет тесты | да | да, кроме commit/push/add/stage/reset/stash | нет |
| `reviewer` | Read-only ревью с блокирующими findings | нет | нет | нет |
| `debugger` | Диагностика root cause; shell только для воспроизведения | нет | да, кроме commit/push, разрушительных Git, rm/mv/sed -i/perl -pi | нет |

В скиле также есть шаблоны брифов для каждой роли, лимит в три раунда фиксов и список отговорок, из-за которых агент обычно пропускает ревью.

## Как это работает

Маршрутизация:

| Ситуация | Субагенты |
|---|---|
| Нетривиальное изменение кода | `implementer` → `reviewer` |
| Ревьюер вернул Critical или Important | `implementer` (фикс) → `reviewer` (повторное ревью) |
| Баг, падающий тест, воспроизводимая ошибка | `debugger` → `implementer` → `reviewer` |
| Вопрос по существующему коду | `explore` |
| Опечатка, форматирование, только docs | без субагентов |

Цикл:

1. Координатор классифицирует задачу и пишет бриф.
2. `implementer` меняет код, прогоняет названные тесты и оставляет всё незакоммиченным.
3. Координатор собирает `git status --short`, `git diff HEAD`, список untracked-файлов и вывод тестов в review package.
4. `reviewer` возвращает `VERDICT: APPROVE` или `VERDICT: REQUEST CHANGES` с findings по severity и `file:line`.
5. Critical и Important уходят обратно `implementer` дословно, затем снова к `reviewer`. После трёх раундов без чистого вердикта координатор останавливается и спрашивает пользователя.
6. Minor фиксируются и откладываются.

Задача завершена только когда последний вердикт — `APPROVE` без Critical и Important.

## Установка

Требования:

- OpenCode V2.
- Bash и `git`.
- Опционально: superpowers-скилы, ссылки на которые есть в конце README.

Быстрый старт:

```bash
git clone https://github.com/Vlad175cm/subagent-auto-opencode.git
cd subagent-auto-opencode
./install.sh
opencode reload
```

По умолчанию установщик использует `${XDG_CONFIG_HOME:-$HOME/.config}/opencode`.

`install.sh`:

- копирует три агента в `agents/` конфига;
- копирует скил в `skills/subagent-orchestration/` конфига;
- добавляет или обновляет правило в `AGENTS.md` между маркерами;
- делает `.bak.<timestamp>` для каждого изменяемого файла;
- отказывается писать в симлинки, поэтому для stow/chezmoi нужна ручная установка;
- пропускает неизменённый блок и заменяет устаревший, поэтому повторные запуски не дублируют его.

Опции:

```bash
./install.sh --help
./install.sh --dry-run
OPENCODE_CONFIG_DIR=/path/to/opencode-config ./install.sh
```

Ручная установка, если хотите контролировать каждый шаг:

```bash
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"

mkdir -p "$CONFIG_DIR/agents"
cp agents/*.md "$CONFIG_DIR/agents/"

mkdir -p "$CONFIG_DIR/skills/subagent-orchestration"
cp skills/subagent-orchestration/SKILL.md \
  "$CONFIG_DIR/skills/subagent-orchestration/"

if ! grep -q "subagent-orchestration" "$CONFIG_DIR/AGENTS.md" 2>/dev/null; then
  touch "$CONFIG_DIR/AGENTS.md"
  printf '\n' >> "$CONFIG_DIR/AGENTS.md"
  cat AGENTS.snippet.md >> "$CONFIG_DIR/AGENTS.md"
fi

opencode reload
```

Ручной путь не делает бэкапы, а `cp agents/*.md` перезаписывает существующие файлы с теми же именами. Сначала сохраните свои агенты и `AGENTS.md`. Добавляйте сниппет только один раз или используйте установщик с маркерами на уже управляемом конфиге.

## Использование

Вызывать скил вручную не нужно. Глобальное правило загружает его для нетривиальных изменений кода и багфиксов.

Фича:

```text
Добавь функцию farewell(name) с unittest-тестом и прогони python3 -m unittest.
```

Ожидаемо: `implementer` пишет код и тест, затем `reviewer` возвращает вердикт. Коммита нет.

Баг:

```text
Тест падает с AssertionError. Разберись и почини.
```

Ожидаемо: `debugger` выдаёт root cause и план регрессионного теста, `implementer` применяет фикс, `reviewer` проверяет результат.

Только ревью:

```text
Сделай ревью текущего diff. Ничего не меняй.
```

Ожидаемо: `reviewer` возвращает `APPROVE` или `REQUEST CHANGES` с findings и `file:line`.

Если нужно форсировать пайплайн, скажите явно:

```text
Загрузи скил subagent-orchestration и работай по нему.
```

Тривиальные правки намеренно остаются главному агенту: опечатки, форматирование, комментарии и переименования без изменения поведения.

## Проверка установки

```bash
opencode reload

# Три агента должны быть в режиме subagent.
opencode debug agents

# Скил должен быть виден.
opencode api get /api/skill
```

Если есть `jq`:

```bash
opencode debug agents \
  | jq -r '.[] | select(.id=="reviewer" or .id=="debugger" or .id=="implementer") | [.id,.mode] | @tsv'

opencode api get /api/skill \
  | jq -r '.data[] | select(.id=="subagent-orchestration") | .id'
```

Ожидаемо:

```text
debugger	subagent
implementer	subagent
reviewer	subagent
subagent-orchestration
```

Самопроверка репозитория:

```bash
bash scripts/check.sh
```

E2E smoke-тест. Нужны `jq`, `python3` и настроенный Git identity:

```bash
WORK="$(mktemp -d)"
cd "$WORK"
git init -q
printf 'def greet(name):\n    return "Hello, " + name\n' > app.py
printf 'import unittest\nfrom app import greet\n\nclass T(unittest.TestCase):\n    def test_g(self):\n        self.assertEqual(greet("World"), "Hello, World")\n' > test_app.py
git add . && git commit -qm baseline

opencode run --auto --format json \
  "Добавь функцию farewell(name) с unittest-тестом и прогони python3 -m unittest" > out.json

ROWS="$(jq -r 'select(.type=="tool_use") | [.part.tool, (.part.state.input.agent // "")] | @tsv' out.json \
  | awk -F '\t' '$1=="subagent" && ($2=="implementer" || $2=="reviewer")')"

test "$(printf '%s\n' "$ROWS" | grep -c .)" -eq 2
test "$(printf '%s\n' "$ROWS" | sed -n '1p')" = $'subagent\timplementer'
test "$(printf '%s\n' "$ROWS" | sed -n '2p')" = $'subagent\treviewer'
test "$(git log --oneline | wc -l)" -eq 1
```

Ожидаемо: `subagent implementer`, затем `subagent reviewer`; `git log --oneline` по-прежнему показывает один baseline-коммит.

## Безопасность

Субагенты не в песочнице. Прочитайте это до установки.

- `implementer` имеет полный доступ к файлам и shell. Ему запрещено коммитить, пушить и стейджить, а права deny `git commit*`, `git push*`, `git add*`, `git stage*` и `git reset*` это подкрепляют, но менять файлы в рабочем дереве он может.
- `reviewer` не имеет прав на edit и shell. Он также deny-ит чтение `.env`, `grep`, `glob`, внешние каталоги, Code Mode `execute`, `webfetch` и `websearch`. Diff, список untracked-файлов и вывод тестов ему передаёт координатор.
- `debugger` не может править через edit-инструменты и не должен менять tracked-файлы. Он может запускать shell для воспроизведения, но разрушительные Git-команды, `rm`, `mv`, `sed -i` и `perl -pi` запрещены. Shell — не песочница: список запретов снижает риск, но не доказывает read-only поведение.
- Никогда не передавайте субагентам секреты, токены, содержимое `.env` и приватные ключи. Бриф уходит в дочернюю сессию.
- Смотрите diff перед коммитом. Пайплайн снижает риск, но не отменяет человеческое суждение.
- Скил и правила — это инструкции модели, а не жёсткий hook. Модель всё ещё может их проигнорировать. `scripts/check.sh` проверяет пакет и установщик, но не запускает модель. Маршрутизация проверена ручным smoke-тестом, автоматический E2E запланирован в T-002.

`install.sh` пишет только внутри `${XDG_CONFIG_HOME:-$HOME/.config}/opencode` (или `OPENCODE_CONFIG_DIR`), делает бэкапы, отказывается писать в симлинки и не использует `sudo` и сеть.

## Совместимость

- Только OpenCode V2. Конфигурация V1 не тестировалась.
- Модель не зафиксирована. Субагенты наследуют модель родительской сессии.
- Linux и macOS поддерживаются. На Windows WSL подходит только если сам OpenCode запущен внутри WSL: установщик пишет в WSL-home, а не в профиль Windows.
- Скил ссылается на опциональные скилы; базовый цикл работает и без них:
  - `task-understanding`
  - `requesting-code-review`
  - `subagent-driven-development`
  - `systematic-debugging`
  - `dispatching-parallel-agents`

Ссылки ведут на более глубокие workflow, а не на обязательные зависимости. Если `task-understanding` нет, скил откатывается к обычной классификации.

## Откат

Установщик делает бэкап каждого перезаписанного файла. Если до установки у вас были свои агенты, восстановите их из самых старых бэкапов: в них состояние до установки. Если `AGENTS.md` не существовал до установки, удалите размеченный блок, а не восстанавливайте бэкап.

```bash
CONFIG_DIR="${OPENCODE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/opencode}"

# 1. Удалить установленные файлы. Папку скила не удаляйте, если в ней есть другие файлы.
rm -f "$CONFIG_DIR/agents/reviewer.md"
rm -f "$CONFIG_DIR/agents/debugger.md"
rm -f "$CONFIG_DIR/agents/implementer.md"
rm -f "$CONFIG_DIR/skills/subagent-orchestration/SKILL.md"
rmdir "$CONFIG_DIR/skills/subagent-orchestration" 2>/dev/null || true

# 2. Восстановить самый старый бэкап: это состояние до установки и апгрейдов.
for f in agents/reviewer.md agents/debugger.md agents/implementer.md; do
  backup="$(ls -1tr "$CONFIG_DIR/$f".bak.* 2>/dev/null | head -1 || true)"
  [ -n "$backup" ] && cp "$backup" "$CONFIG_DIR/$f"
done

backup="$(ls -1tr "$CONFIG_DIR/skills/subagent-orchestration/SKILL.md".bak.* 2>/dev/null | head -1 || true)"
[ -n "$backup" ] && cp "$backup" "$CONFIG_DIR/skills/subagent-orchestration/SKILL.md"

# 3. Восстановить AGENTS.md из бэкапа или удалить размеченный блок, если бэкапа нет.
backup="$(ls -1tr "$CONFIG_DIR/AGENTS.md".bak.* 2>/dev/null | head -1 || true)"
if [ -n "$backup" ]; then
  cp "$backup" "$CONFIG_DIR/AGENTS.md"
else
  perl -0pi -e 's/<!-- subagent-auto-opencode:begin -->.*?<!-- subagent-auto-opencode:end -->\n?//s' "$CONFIG_DIR/AGENTS.md"
  [ -s "$CONFIG_DIR/AGENTS.md" ] || rm -f "$CONFIG_DIR/AGENTS.md"
fi

opencode reload
```

`install.sh` отказывается писать в симлинки и симлинкованные родительские папки, поэтому для stow/chezmoi откатывайте копию в своём dotfiles-репозитории.

## Структура репозитория

```text
subagent-auto-opencode/
├── README.md
├── README.ru.md
├── LICENSE
├── .gitignore
├── install.sh
├── AGENTS.snippet.md
├── agents/
│   ├── reviewer.md
│   ├── debugger.md
│   └── implementer.md
├── skills/
│   └── subagent-orchestration/
│       └── SKILL.md
├── scripts/
│   └── check.sh
└── docs/
    ├── PROJECT.md
    ├── TASKS.md
    ├── CHANGELOG.md
    └── DECISIONS.md
```

## Лицензия

MIT. См. [LICENSE](LICENSE).

Автор: [Vladislav (Vlad175cm)](https://github.com/Vlad175cm).
