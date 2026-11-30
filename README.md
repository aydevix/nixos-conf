# NixOS-конфигурация для этого ноутбука

> **Ветки.** Репозиторий содержит несколько вариантов одной системы —
> они отличаются оболочкой (рабочим окружением), дисплейным менеджером
> и набором пакетов; железо, загрузчик и базовые сервисы одинаковы:
>
> | Ветка | Оболочка | Дисплейный менеджер |
> |---|---|---|
> | `main` | niri (Wayland) + Noctalia | SDDM + тема astronaut |
> | `kde-edition` | KDE Plasma 6 | Plasma Login Manager |
> | `light` | Xfce (X11) | LightDM |
> | `cosmic` | COSMIC (Wayland) | COSMIC Login (`cosmic-greeter`) |
> | `barebone` | без оболочки: консоль/минимал, вариант для сервера | — |
>
> ```bash
> git switch kde-edition            # переключиться на вариант
> sudo nixos-rebuild switch --flake /etc/nixos
> ```
>
> Ты на ветке **`kde-edition`**: KDE Plasma 6 + Plasma Login Manager.

Железо: **AMD Ryzen 5 5600H · NVIDIA GTX 1650 Mobile + AMD iGPU (Cezanne) ·
16 ГБ RAM · Wi-Fi MT7921 · экран 1920×1080@120**.

Всё ПО собирается из **готовых бинарников** бинарного кэша
`cache.nixos.org` (закреплённая ревизия `nixpkgs-unstable`
`9996594bd380…` — на ней проверено наличие всех пакетов), без локальной
компиляции.

## Состав

| Компонент | Как реализован |
|---|---|
| KDE Plasma 6 | `services.desktopManager.plasma6.enable` (Wayland- и X11-сессии, KWin, xdg-порталы) |
| Plasma Login Manager | `services.displayManager.plasma-login-manager.enable` — форк SDDM от KDE с грейтером на Plasma (с NixOS 26.05) |
| NVIDIA PRIME offload | `hardware.nvidia.prime.offload` (AMD `PCI:5@0:0:0`, NVIDIA `PCI:1@0:0:0`), open-модули, `modesetting` |
| Telegram, Firefox, Vim, mpv, OBS, Ghostty, Dolphin, ffmpeg, btop-cuda, ark, Discord, Audacity | пакеты из канала |
| Freesm Launcher | официальный Flake |

### Про CUDA / NVENC (важно)

Глобальный флаг `nixpkgs.config.cudaSupport = true` **не включался**:
он пересобирает `obs-studio` и `ffmpeg` локально (их бинарников в кэше
тогда не будет). Аппаратное кодирование NVENC при этом **работает**:

- `ffmpeg` собран с `--enable-nvenc`/`--enable-nvdec` (динамическая
  линковка `nv-codec-headers`, CUDA не нужна);
- `obs-studio` собран с `nv-codec-headers-12` и прогоняет
  `addDriverRunpath` по своим `.so` — кодировщики NVIDIA в OBS доступны;
- `hardware.nvidia.videoAcceleration = true` подключает
  `nvidia-vaapi-driver`, плюс VAAPI AMD (radeonsi) для встроенного
  видео в браузере.

Если когда-нибудь понадобится настоящий CUDA — придётся добавить
`nixpkgs.config.cudaSupport = true` и смириться с локальной сборкой
нужных пакетов.

## Файлы

```
nixos-config/
├── flake.nix                  # пин nixpkgs, nixosConfigurations.nixos
├── configuration.nix          # весь софт и сервисы
└── hardware-configuration.nix # корень по метке nixos, /boot по UUID, initrd, микрокод
```

## Установка

1. **Отключи Secure Boot** в BIOS (иначе загрузчик не подпишется) и
   скачай NixOS Minimal ISO (x86_64) с <https://nixos.org/download>,
   запиши на флешку.
2. Загрузись с флешки, подключи сеть (`iwctl` или `nmtui`).
3. **Разметка** — два варианта:

   **A. Стереть CachyOS** (корень — p2, 401 ГБ):
   ```bash
   mkfs.ext4 -L nixos /dev/nvme0n1p2      # ⚠ стирает данные CachyOS
   mount /dev/nvme0n1p2 /mnt
   mount --mkdir /dev/nvme0n1p1 /boot      # EFI общий, не трогаем
   ```

   **B. Поставить NixOS на пустой раздел p3 (200 ГБ), CachyOS сохранить:**
   ```bash
   mkfs.ext4 -L nixos /dev/nvme0n1p3
   mount /dev/nvme0n1p3 /mnt
   mount --mkdir /dev/nvme0n1p1 /boot
   ```
   Метка `nixos` ставится **и в варианте A, и в варианте B** — именно по ней
   система находит корень, поэтому `hardware-configuration.nix` править не
   надо. Проверь только, что такая метка у одного раздела:
   `lsblk -o NAME,LABEL`.

4. **Скопируй этот каталог** (`flake.nix`, `configuration.nix`,
   `hardware-configuration.nix`) в `/mnt/etc/nixos/`
   (на флешке, через `git clone` и т.п.). Файл `hardware-configuration.nix`
   из репозитория подходит для обоих вариантов: корень — по метке `nixos`,
   `/boot` — по UUID EFI-раздела. Сгенерировать его самому (`nixos-generate-config --root /mnt`)
   понадобится только для чистого диска, на котором EFI-раздела ещё нет.
5. Установка:
   ```bash
   nixos-install --flake /mnt/etc/nixos#nixos
   ```
   Затем задай пароль пользователя (root-пароль спросит установщик):
   ```bash
   nixos-enter --root /mnt -c 'passwd ayone'
   ```
6. Перезагрузка, сними флешку.

## После установки

```bash
sudo nixos-rebuild switch --flake /etc/nixos#nixos   # применение изменений
```

Проверка, что всё скачивается, а не собирается:

```bash
nix build --dry-run /etc/nixos#nixosConfigurations.nixos.config.system.build.toplevel
```

в выводе не должно быть строк `will be built` для пакетов из списка
(допустимо `will be built` только для самого замка системы/`buildEnv`
и для FHS-обёртки Freesm — они не компилируют исходники).

## Что обычно захочется поменять

- **Часовой пояс** — `time.timeZone` в `configuration.nix`.
- **Раскладка** — «Системные настройки → Клавиатура» (сейчас `us,ru`;
  для раскладки консоли — `console.keyMap` в `configuration.nix`).
- **Разрешение/частота экрана** — «Системные настройки → Мониторы»
  (на ветке `main` это блок `output "eDP-1"` в `niri/config.kdl`).
- **Обои/панель/экран входа** — «Системные настройки → Оформление»
  и «Системные настройки → Экран входа» (KCM Plasma Login Manager).
- **Загрузчик** — сейчас systemd-boot; для Limine (как в CachyOS):
  ```nix
  boot.loader.systemd-boot.enable = false;
  boot.loader.limine.enable = true;
  ```
