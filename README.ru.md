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
| `implementer` | Пишет и чинит код, гоняет тесты | да | да, кроме commit/push | нет |
| `reviewer` | Read-only ревью с блокирующими findings | нет | нет | нет |
| `debugger` | Read-only диагностика root cause | нет | да, кроме commit/push | нет |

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

`install.sh`:

- копирует три агента в `~/.config/opencode/agents/`;
- копирует скил в `~/.config/opencode/skills/subagent-orchestration/`;
- дописывает правило делегирования в `~/.config/opencode/AGENTS.md` между маркерами;
- делает `.bak.<timestamp>` для каждого изменяемого файла;
- пропускает блок в `AGENTS.md`, если скил уже упомянут, поэтому повторные запуски не дублируют его.

Опции:

```bash
./install.sh --help
./install.sh --dry-run
OPENCODE_CONFIG_DIR=/path/to/opencode-config ./install.sh
```

Ручная установка, если хотите контролировать каждый шаг:

```bash
mkdir -p ~/.config/opencode/agents
cp agents/*.md ~/.config/opencode/agents/

mkdir -p ~/.config/opencode/skills/subagent-orchestration
cp skills/subagent-orchestration/SKILL.md \
  ~/.config/opencode/skills/subagent-orchestration/

cat AGENTS.snippet.md >> ~/.config/opencode/AGENTS.md
opencode reload
```

Ручной путь не делает бэкапы. Если у вас уже есть свои правила, сначала сохраните `AGENTS.md`.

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

E2E smoke-тест:

```bash
mkdir -p /tmp/opencode/subagent-check && cd /tmp/opencode/subagent-check
git init -q
printf 'def greet(name):\n    return "Hello, " + name\n' > app.py
printf 'import unittest\nfrom app import greet\n\nclass T(unittest.TestCase):\n    def test_g(self):\n        self.assertEqual(greet("World"), "Hello, World")\n' > test_app.py
git add . && git commit -qm baseline

opencode run --auto --format json \
  "Добавь функцию farewell(name) с unittest-тестом и прогони python3 -m unittest" > out.json

jq -r 'select(.type=="tool_use") | [.part.tool, (.part.state.input.agent // "")] | @tsv' out.json | grep subagent
```

Ожидаемо: `subagent implementer`, затем `subagent reviewer`; `git log --oneline` по-прежнему показывает один baseline-коммит.

## Безопасность

Субагенты не в песочнице. Прочитайте это до установки.

- `implementer` имеет полный доступ к файлам и shell. Ему запрещено коммитить, пушить и стейджить, а права deny `git commit*` и `git push*` это подкрепляют, но менять файлы в рабочем дереве он может.
- `reviewer` не имеет прав на edit и shell. Diff, список untracked-файлов и вывод тестов ему передаёт координатор.
- `debugger` может запускать команды для воспроизведения, но не может править tracked-файлы и коммитить.
- Никогда не передавайте субагентам секреты, токены, содержимое `.env` и приватные ключи. Бриф уходит в дочернюю сессию.
- Смотрите diff перед коммитом. Пайплайн снижает риск, но не отменяет человеческое суждение.
- Скил и правила — это инструкции модели, а не жёсткий hook. Модель всё ещё может их проигнорировать. В репозитории есть проверки ожидаемой маршрутизации, но поведение зависит от используемой модели.

`install.sh` пишет только внутри `~/.config/opencode` (или `OPENCODE_CONFIG_DIR`), делает бэкапы и не использует `sudo` и сеть.

## Совместимость

- Только OpenCode V2. Конфигурация V1 не тестировалась.
- Модель не зафиксирована. Субагенты наследуют модель родительской сессии.
- Linux и macOS поддерживаются. На Windows скрипты можно запускать через WSL.
- Скил ссылается на опциональные superpowers-скилы:
  - `requesting-code-review`
  - `subagent-driven-development`
  - `systematic-debugging`
  - `dispatching-parallel-agents`

Базовый цикл работает и без них. Ссылки ведут на более глубокие workflow, а не на обязательные зависимости.

## Откат

```bash
rm -f ~/.config/opencode/agents/reviewer.md
rm -f ~/.config/opencode/agents/debugger.md
rm -f ~/.config/opencode/agents/implementer.md
rm -rf ~/.config/opencode/skills/subagent-orchestration
```

Затем восстановите `AGENTS.md` из `.bak.<timestamp>`, созданного `install.sh`, и выполните:

```bash
opencode reload
```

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
