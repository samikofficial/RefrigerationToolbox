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

Проверка выполнена через `swarm(action: "models", all: true)` (`2026-12-22`).

| Модель | Доступность | Доступные ID и уровни рассуждений | Квота (на момент проверки) |
| :--- | :--- | :--- | :--- |
| **Claude Opus 5.5** | **Доступна в `/swarm`** | `claude-opus-5-5-low`, `claude-opus-5-5-medium`, `claude-opus-5-5-high` | **100%** (сброс `2026-12-22T12:25:28Z`) |
| **Claude Sonnet 5.5** | **Доступна в `/swarm`** | `claude-sonnet-5-5-low`, `claude-sonnet-5-5-medium`, `claude-sonnet-5-5-high` | **100%** (сброс `2026-12-22T12:25:28Z`) |
| **Gemini Carbon** | **Доступна в `/swarm`** | `gemini-4-carbon-low`, `gemini-4-carbon-medium`, `gemini-4-carbon-high` (и `gemini-pro-orchestrator`) | **100%** (сброс `2026-12-22T12:25:28Z`) |
| **Gemini Neon** | **Доступна в `/swarm`** | `gemini-4-neon-low`, `gemini-4-neon-medium`, `gemini-4-neon-high`, `gemini-4-neon-xhigh` (и `gemini-pro-orchestrator-neon`) | **100%** (сброс `2026-12-22T12:25:28Z`) |
| **Gemini Hydrogen** | **Доступна в `/swarm`** | `gemini-4-hydrogen-low`, `gemini-4-hydrogen-medium`, `gemini-4-hydrogen-high`, `gemini-4-hydrogen-xhigh` | **100%** (сброс `2026-12-22T12:25:28Z`) |
| **Gemini Helium** | **Доступна в `/swarm`** | `gemini-helium-low`, `gemini-helium-medium`, `gemini-helium-high`, `gemini-helium-xhigh` | **100%** (сброс `2026-12-22T12:25:28Z`) |

### Важный нюанс инфраструктуры Antigravity
1. **В режиме `/swarm`:** все перечисленные модели полностью доступны, поддерживают переключение уровня рассуждений (`low`/`medium`/`high`) на лету без потери контекста (`swarm{action: "model"}`).
2. **Вне `/swarm` (`invoke_subagent`):** инструмент принимает только абстрактные профили `inherit`, `flash_lite`, `flash`, `pro` и не позволяет явно привязать `Claude` или конкретную модель `Gemini`. Поэтому мультимодельная связка `Claude + Gemini` реализуется именно через `/swarm`.

---

## 3. Экономичная схема назначения в `/swarm` (`low` / `medium` по умолчанию, `high` по требованию)

> **Принцип экономии токенов (обновлено `2026-12-22`):** по умолчанию ни один рабочий агент не сидит постоянно на `high`. Повышение до `high` включается точечно только на одну сложную задачу и сразу откатывается обратно на `medium`/`low`.

| Роль | Базовая модель в `/swarm` | Когда временно поднимать на `high` | Режим workspace |
| :--- | :--- | :--- | :--- |
| **Coordinator / Orchestrator** | `gemini-pro-orchestrator-neon` (или `medium` при перерасходе) | — (планирование крупного этапа) | Основной |
| **Chief Architect** (`architect`) | `claude-opus-5-5-medium` | `claude-opus-5-5-high` — новая архитектура, сложная термодинамика / баги в 3+ файлах | `inherit` |
| **Core Developer** (`core-dev`) | `claude-sonnet-5-5-medium` (`low` для правок/переименований/простых тестов) | `claude-sonnet-5-5-high` — редкий сложный баг с гонками/численной неустойчивостью | `share` |
| **Independent Auditor** (`auditor`) | `gemini-4-neon-medium` | `gemini-4-neon-high` (или `gemini-4-carbon-medium/high` на финальный релиз безопасности) | `inherit` |
| **UI Developer** (`ui-dev`) | `gemini-helium-medium` | `gemini-4-neon-medium` — если нужно отладить сложную привязку SwiftUI/графиков | `share` |
| **Search / Research / Docs** (`rev-eng`) | `gemini-helium-low` | `gemini-helium-medium` — написание Python ETL / парсеров, `neon-medium` — глубокий синтез | `inherit` |
| **Monitor** (`monitor`) | `gemini-helium-low` | Никогда (только проверка зависаний доски) | `inherit` |
