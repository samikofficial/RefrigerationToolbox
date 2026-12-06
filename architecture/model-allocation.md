# Распределение и проверка доступности моделей (`model-allocation`)

> **Важно:** Этот документ разделяет **целевую конфигурацию** проекта и **фактически проверенную доступность** в текущей среде Antigravity. Недоступные модели **не подменяются автоматически** без явного отчёта и согласования с пользователем.

---

## 1. Целевое распределение моделей

| Роль | Целевая модель | Тип задачи |
| :--- | :--- | :--- |
| **Orchestrator** | `Gemini 4 Neon` | Координация, декомпозиция, интеграция |
| **Chief Architect** | `Claude Opus 5.5` | Архитектура, сложные инженерные контракты |
| **Core Developer** | `Claude Sonnet 5.5` | Реализация Swift-ядра и тестов |
| **Independent Auditor** | `Gemini 4 Neon` | Независимый аудит (`cross-review`) |
| **UI Developer** | `Gemini 4 Hydrogen` | Интерфейс SwiftUI и визуализации |

---

## 2. Фактическая проверка доступности в текущей среде Antigravity

Проверка выполнена через `swarm(action: "models", all: true)` в текущей сессии `/swarm`.

| Модель | Доступность | Доступные ID и уровни рассуждений | Параллелизм и назначение | Квота (на момент проверки) |
| :--- | :--- | :--- | :--- | :--- |
| **Claude Opus 5.5** | **Доступна в `/swarm`** | `claude-opus-5-5-low`, `claude-opus-5-5-medium`, `claude-opus-5-5-high` | Полный параллелизм в `/swarm` (`add{model: ...}`); в обычном `invoke_subagent` по имени не выбирается | **100%** (сброс `2026-12-06T22:29:47Z`) |
| **Claude Sonnet 5.5** | **Доступна в `/swarm`** | `claude-sonnet-5-5-low`, `claude-sonnet-5-5-medium`, `claude-sonnet-5-5-high` | Полный параллелизм в `/swarm` (`add{model: ...}`); в обычном `invoke_subagent` по имени не выбирается | **100%** (сброс `2026-12-06T22:29:47Z`) |
| **Gemini 4 Neon** | **Доступна в `/swarm`** | `gemini-4-neon-low`, `gemini-4-neon-medium`, `gemini-4-neon-high`, `gemini-4-neon-xhigh` (и `gemini-pro-orchestrator-neon`) | Полный параллелизм в `/swarm` (`add{model: ...}`); в обычном `invoke_subagent` по имени не выбирается | **78%** (сброс `2026-12-06T19:08:09Z`) |
| **Gemini 4 Hydrogen** | **Доступна везде** | `gemini-4-hydrogen-low`, `gemini-4-hydrogen-medium`, `gemini-4-hydrogen-high`, `gemini-4-hydrogen-xhigh` | Доступна в `/swarm` и активна в текущей сессии (`Medium`), поддерживается в `invoke_subagent` через `inherit` | **78%** (сброс `2026-12-06T19:08:09Z`) |

### Важный нюанс инфраструктуры Antigravity
1. **В режиме `/swarm`:** все 4 целевые модели (`Claude Opus 5.5`, `Claude Sonnet 5.5`, `Gemini 4 Neon`, `Gemini 4 Hydrogen`) **полностью доступны**, поддерживают нужные уровни рассуждений (`Medium`/`High`/`XHigh`) и параллельную работу на общей доске.
2. **Вне `/swarm` (`invoke_subagent`):** инструмент `invoke_subagent` принимает только абстрактные профили `inherit`, `flash_lite`, `flash`, `pro` и не позволяет явно привязать `Claude` или `Gemini 4 Neon`. Поэтому мультимодельная связка `Claude + Gemini` реализуется именно через `/swarm`.

---

## 3. Утверждаемая схема назначения в `/swarm`

| Роль | Модель в `/swarm` | Режим workspace |
| :--- | :--- | :--- |
| **Coordinator / Orchestrator** | `gemini-pro-orchestrator-neon` (или `gemini-4-neon-high`) | Основной |
| **Chief Architect** (`architect`) | `claude-opus-5-5-high` | `inherit` |
| **Core Developer** (`core-dev`) | `claude-sonnet-5-5-high` | `share` |
| **Independent Auditor** (`auditor`) | `gemini-4-neon-high` | `inherit` |
| **UI Developer** (`ui-dev`) | `gemini-4-hydrogen-high` (или `medium`) | `share` |
