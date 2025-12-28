# VESC LISP Control Scripts

This repository contains LISP scripts for VESC (Vedder Electronic Speed Controller) motor controllers.

## English

### Scripts Overview

1. **main.lisp** - Cruise control and speed profile switching
2. **s886.lisp** - UART communication and speed control interface

---

## main.lisp - Cruise Control Script

### Description
This LISP script implements cruise control functionality for VESC motor controllers. The script allows users to activate cruise control via a button press, switch between speed profiles, and automatically deactivates cruise control when throttle or brake is used.

### Main Features

1. **Cruise Control**
   - Activate cruise control by pressing the RX button
   - Maintains current speed automatically
   - Automatically deactivates when throttle or brake is pressed
   - Only activates when speed is above zero

2. **Speed Profiles**
   - Three configurable speed profiles:
     - Profile 0: Slow (25 km/h)
     - Profile 1: Medium (35 km/h)
     - Profile 2: Fast (50 km/h)
   - Switch between profiles using the TX button
   - Audio feedback (beep tones) when switching profiles
   - Different beep frequencies for each profile (500Hz, 750Hz, 1000Hz)

3. **Button Control**
   - RX button: Activates/deactivates cruise control
   - TX button: Switches between speed profiles
   - Both buttons use pull-up configuration (pressed = LOW)

4. **Safety Features**
   - Cruise control deactivates automatically when throttle is pressed
   - Cruise control deactivates automatically when brake is pressed
   - Only activates if current speed is above zero
   - Monitors throttle and brake via ADC channels (ADC1 and ADC2)

5. **Technical Details**
   - Uses RPM control mode for speed maintenance
   - Temporarily disables app output when cruise control is active
   - Monitors buttons and sensors every 50ms
   - Edge detection for button presses (prevents multiple activations)

### Hardware Requirements

- VESC motor controller
- RX pin configured as input with pull-up (for cruise control button)
- TX pin configured as input with pull-up (for profile switching button)
- ADC app must be running for throttle/brake detection:
  - ADC1 (channel 0): Throttle input
  - ADC2 (channel 1): Brake input

### Configuration

**Speed Profiles:**
- Profile 0: 25 km/h (6.94 m/s)
- Profile 1: 35 km/h (9.72 m/s)
- Profile 2: 50 km/h (13.89 m/s)

**Monitoring Intervals:**
- Button monitoring: 50ms
- Throttle/brake monitoring: 50ms

**ADC Thresholds:**
- Throttle/Brake detection threshold: 0.05 (5% of full range)
- Edge detection prevents deactivation if throttle/brake is already held

### Usage

1. **Activating Cruise Control:**
   - Press and release the RX button while moving
   - Current speed will be maintained automatically
   - A confirmation message will be printed

2. **Switching Speed Profiles:**
   - Press the TX button to cycle through profiles
   - Profiles cycle: Slow → Medium → Fast → Slow
   - Audio beep indicates profile change
   - Profile is applied immediately

3. **Deactivating Cruise Control:**
   - Press throttle (cruise control deactivates automatically)
   - Press brake (cruise control deactivates automatically)

### Functions

- `activate-cruise-control()`: Activates cruise control at current speed
- `deactivate-cruise-control()`: Deactivates cruise control and restores app output
- `monitor-rx-button()`: Monitors RX button for cruise control activation
- `monitor-tx-button()`: Monitors TX button for profile switching
- `monitor-throttle-brake()`: Monitors throttle and brake inputs
- `apply-profile(profile-index)`: Applies speed profile configuration
- `switch-profile()`: Switches to next speed profile

---

## s886.lisp - UART Communication Script

### Description
This LISP script is designed for VESC motor controllers to interface with external devices via UART communication. The script enables speed control, temperature monitoring, and various safety features for electric vehicles or e-bikes.

### Main Features

1. **UART Communication**
   - Handles UART communication at 9600 baud rate
   - Supports both standard VESC and Express hardware variants
   - Implements CRC error checking for data integrity
   - Automatic detection of hardware type (Express vs standard)

2. **Speed Control**
   - Receives throttle commands via UART
   - Converts throttle values to motor current control
   - Calculates speed impulses based on wheel diameter
   - Supports speed limiting with progressive unlock:
     - Initial: 25 km/h
     - After 3 mode switches: 35 km/h
     - After 6 mode switches: 50 km/h

3. **ADC Override**
   - Automatically detaches ADC when throttle exceeds 50%
   - Overrides ADC input with UART throttle values
   - Normalizes throttle values (divides by 300)

4. **CAN Bus Support**
   - Handles CAN messages for command 100
   - Responds to CAN requests with text data
   - Supports both standard ID (SID) and extended ID (EID) frames

5. **Safety Features**
   - CRC validation for all incoming data
   - Error handling for corrupted data
   - Automatic ADC override when throttle exceeds 50%
   - Mode switching detection with speed limit unlock

### Protocol Details

**Receive Buffer (20 bytes):**
- Byte 0: Header (must be 1)
- Byte 1: Length (must be 20)
- Byte 4: Current mode
- Bytes 7-8: Wheel diameter (big-endian, in inches)
- Bytes 16-17: Throttle value (little-endian)
- Byte 19: CRC checksum (XOR of bytes 0-18)

**Transmit Buffer (14 bytes):**
- Fixed header: `0x02 0x0E 0x01 0x00 0x80 0x00 0x00 0x00`
- Bytes 8-9: Speed impulses (big-endian)
  - Calculated based on current speed and wheel diameter
  - Set to 0x1770 when speed is 0
- Remaining bytes: Fixed values
- Byte 13: CRC checksum (XOR of bytes 0-12)

**Speed Impulse Calculation:**
- Converts wheel diameter from inches to meters
- Calculates wheel circumference
- Determines rotations per second based on current speed
- Converts to impulse period (milliseconds)

### Configuration

- Initial max speed: 25 km/h (6.94 m/s)
- Medium speed unlock: 35 km/h (after 3 mode switches)
- Fast speed unlock: 50 km/h (after 6 mode switches)
- Throttle normalization: divides raw value by 300
- UART reading interval: 100ms
- UART baud rate: 9600
- Express variant UART pins: 20 (TX), 21 (RX)

### Hardware Compatibility

- Standard VESC hardware
- VESC Express (with different UART pin configuration)
- Automatic hardware detection and configuration

### Functions

- `check-crc()`: Validates CRC checksum of received data
- `calculate-impulses()`: Calculates speed impulses based on speed and wheel diameter
- `send-response()`: Calculates CRC and sends response buffer via UART
- `read-thd()`: Main UART reading thread
- `can-event-handler()`: Handles CAN bus events for command 100
- `send-cmd100-response-can(can-id)`: Sends command 100 response via CAN

### Usage

1. Load the script into VESC through VESC Tool
2. Configure UART communication with external device at 9600 baud
3. Ensure external device sends properly formatted 20-byte packets
4. Script automatically starts processing commands
5. Speed limit unlocks progressively as mode switches occur

### Notes

- Script requires external device to send properly formatted UART packets
- CRC validation ensures data integrity
- ADC override activates automatically when throttle exceeds 50%
- CAN command 100 handler responds with predefined text data

---

## Русский

### Обзор скриптов

1. **main.lisp** - Круиз-контроль и переключение профилей скорости
2. **s886.lisp** - UART коммуникация и интерфейс управления скоростью

---

## main.lisp - Скрипт круиз-контроля

### Описание
Этот LISP-скрипт реализует функцию круиз-контроля для контроллеров двигателей VESC. Скрипт позволяет пользователям активировать круиз-контроль нажатием кнопки, переключаться между профилями скорости и автоматически деактивирует круиз-контроль при использовании газа или тормоза.

### Основные функции

1. **Круиз-контроль**
   - Активация круиз-контроля нажатием кнопки RX
   - Автоматическое поддержание текущей скорости
   - Автоматическая деактивация при нажатии газа или тормоза
   - Активируется только при скорости выше нуля

2. **Профили скорости**
   - Три настраиваемых профиля скорости:
     - Профиль 0: Медленный (25 км/ч)
     - Профиль 1: Средний (35 км/ч)
     - Профиль 2: Быстрый (50 км/ч)
   - Переключение между профилями кнопкой TX
   - Звуковая обратная связь (звуковые сигналы) при переключении профилей
   - Разные частоты сигналов для каждого профиля (500Гц, 750Гц, 1000Гц)

3. **Управление кнопками**
   - Кнопка RX: Активирует/деактивирует круиз-контроль
   - Кнопка TX: Переключает профили скорости
   - Обе кнопки используют конфигурацию с подтяжкой (нажатие = LOW)

4. **Функции безопасности**
   - Круиз-контроль автоматически деактивируется при нажатии газа
   - Круиз-контроль автоматически деактивируется при нажатии тормоза
   - Активируется только если текущая скорость выше нуля
   - Мониторинг газа и тормоза через каналы ADC (ADC1 и ADC2)

5. **Технические детали**
   - Использует режим управления RPM для поддержания скорости
   - Временно отключает вывод приложения при активном круиз-контроле
   - Мониторинг кнопок и датчиков каждые 50мс
   - Обнаружение фронта для нажатий кнопок (предотвращает множественные активации)

### Требования к оборудованию

- Контроллер двигателя VESC
- Пин RX настроен как вход с подтяжкой (для кнопки круиз-контроля)
- Пин TX настроен как вход с подтяжкой (для кнопки переключения профилей)
- Приложение ADC должно быть запущено для обнаружения газа/тормоза:
  - ADC1 (канал 0): Вход газа
  - ADC2 (канал 1): Вход тормоза

### Конфигурация

**Профили скорости:**
- Профиль 0: 25 км/ч (6.94 м/с)
- Профиль 1: 35 км/ч (9.72 м/с)
- Профиль 2: 50 км/ч (13.89 м/с)

**Интервалы мониторинга:**
- Мониторинг кнопок: 50мс
- Мониторинг газа/тормоза: 50мс

**Пороги ADC:**
- Порог обнаружения газа/тормоза: 0.05 (5% от полного диапазона)
- Обнаружение фронта предотвращает деактивацию, если газ/тормоз уже нажат

### Использование

1. **Активация круиз-контроля:**
   - Нажмите и отпустите кнопку RX во время движения
   - Текущая скорость будет поддерживаться автоматически
   - Будет выведено сообщение подтверждения

2. **Переключение профилей скорости:**
   - Нажмите кнопку TX для переключения между профилями
   - Профили переключаются: Медленный → Средний → Быстрый → Медленный
   - Звуковой сигнал указывает на изменение профиля
   - Профиль применяется немедленно

3. **Деактивация круиз-контроля:**
   - Нажмите газ (круиз-контроль деактивируется автоматически)
   - Нажмите тормоз (круиз-контроль деактивируется автоматически)

### Функции

- `activate-cruise-control()`: Активирует круиз-контроль на текущей скорости
- `deactivate-cruise-control()`: Деактивирует круиз-контроль и восстанавливает вывод приложения
- `monitor-rx-button()`: Мониторит кнопку RX для активации круиз-контроля
- `monitor-tx-button()`: Мониторит кнопку TX для переключения профилей
- `monitor-throttle-brake()`: Мониторит входы газа и тормоза
- `apply-profile(profile-index)`: Применяет конфигурацию профиля скорости
- `switch-profile()`: Переключает на следующий профиль скорости

---

## s886.lisp - Скрипт UART коммуникации

### Описание
Этот LISP-скрипт предназначен для контроллеров двигателей VESC для взаимодействия с внешними устройствами через UART-связь. Скрипт обеспечивает управление скоростью и различные функции безопасности для электрических транспортных средств или электровелосипедов.

### Основные функции

1. **UART-связь**
   - Обработка UART-связи на скорости 9600 бод
   - Поддержка стандартного VESC и вариантов Express
   - Реализация проверки CRC для целостности данных
   - Автоматическое определение типа оборудования (Express vs стандартный)

2. **Управление скоростью**
   - Получение команд газа через UART
   - Преобразование значений газа в управление током двигателя
   - Расчет импульсов скорости на основе диаметра колеса
   - Поддержка ограничения скорости с прогрессивной разблокировкой:
     - Начальная: 25 км/ч
     - После 3 переключений режима: 35 км/ч
     - После 6 переключений режима: 50 км/ч

3. **Переопределение ADC**
   - Автоматическое отключение ADC при превышении газа 50%
   - Переопределение входа ADC значениями газа из UART
   - Нормализация значений газа (деление на 300)

4. **Поддержка CAN шины**
   - Обработка CAN сообщений для команды 100
   - Ответ на CAN запросы текстовыми данными
   - Поддержка стандартных ID (SID) и расширенных ID (EID) кадров

5. **Функции безопасности**
   - Проверка CRC для всех входящих данных
   - Обработка ошибок поврежденных данных
   - Автоматическое переопределение ADC при превышении газа 50%
   - Обнаружение переключения режимов с разблокировкой ограничения скорости

### Детали протокола

**Буфер приема (20 байт):**
- Байт 0: Заголовок (должен быть 1)
- Байт 1: Длина (должна быть 20)
- Байт 4: Текущий режим
- Байты 7-8: Диаметр колеса (big-endian, в дюймах)
- Байты 16-17: Значение газа (little-endian)
- Байт 19: Контрольная сумма CRC (XOR байтов 0-18)

**Буфер передачи (14 байт):**
- Фиксированный заголовок: `0x02 0x0E 0x01 0x00 0x80 0x00 0x00 0x00`
- Байты 8-9: Импульсы скорости (big-endian)
  - Рассчитываются на основе текущей скорости и диаметра колеса
  - Устанавливаются в 0x1770 при скорости 0
- Остальные байты: Фиксированные значения
- Байт 13: Контрольная сумма CRC (XOR байтов 0-12)

**Расчет импульсов скорости:**
- Преобразует диаметр колеса из дюймов в метры
- Рассчитывает окружность колеса
- Определяет обороты в секунду на основе текущей скорости
- Преобразует в период импульса (миллисекунды)

### Конфигурация

- Начальная максимальная скорость: 25 км/ч (6.94 м/с)
- Разблокировка средней скорости: 35 км/ч (после 3 переключений режима)
- Разблокировка быстрой скорости: 50 км/ч (после 6 переключений режима)
- Нормализация газа: деление исходного значения на 300
- Интервал чтения UART: 100мс
- Скорость UART: 9600 бод
- Пины UART для варианта Express: 20 (TX), 21 (RX)

### Совместимость с оборудованием

- Стандартное оборудование VESC
- VESC Express (с другой конфигурацией пинов UART)
- Автоматическое определение оборудования и конфигурация

### Функции

- `check-crc()`: Проверяет контрольную сумму CRC полученных данных
- `calculate-impulses()`: Рассчитывает импульсы скорости на основе скорости и диаметра колеса
- `send-response()`: Рассчитывает CRC и отправляет буфер ответа через UART
- `read-thd()`: Основной поток чтения UART
- `can-event-handler()`: Обрабатывает события CAN шины для команды 100
- `send-cmd100-response-can(can-id)`: Отправляет ответ команды 100 через CAN

### Использование

1. Загрузите скрипт в VESC через VESC Tool
2. Настройте UART-связь с внешним устройством на 9600 бод
3. Убедитесь, что внешнее устройство отправляет правильно отформатированные 20-байтовые пакеты
4. Скрипт автоматически запустится и начнет обработку команд
5. Ограничение скорости разблокируется прогрессивно при переключениях режима

### Примечания

- Скрипт требует, чтобы внешнее устройство отправляло правильно отформатированные UART пакеты
- Проверка CRC обеспечивает целостность данных
- Переопределение ADC активируется автоматически при превышении газа 50%
- Обработчик CAN команды 100 отвечает предопределенными текстовыми данными
