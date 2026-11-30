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
> Ты на ветке **`barebone`**: без оболочки и без дисплейного менеджера —
> только консоль (TTY) + SSH. Подходит как минимальная система или сервер.

Железо: **AMD Ryzen 5 5600H · NVIDIA GTX 1650 Mobile + AMD iGPU (Cezanne) ·
16 ГБ RAM · Wi-Fi MT7921 · экран 1920×1080@120**.

Всё ПО собирается из **готовых бинарников** бинарного кэша
`cache.nixos.org` (закреплённая ревизия `nixpkgs-unstable`
`9996594bd380…` — на ней проверено наличие всех пакетов), без локальной
компиляции.

## Состав

| Компонент | Как реализован |
|---|---|
| Без оболочки | ни `services.desktopManager.*`, ни `services.xserver.enable` — только TTY |
| Без дисплейного менеджера | ни `services.displayManager.*`; вход только в текстовой консоли |
| SSH | `services.openssh.enable` (`PermitRootLogin = "no"`) — удалённое администрирование |
| NVIDIA PRIME offload | `hardware.nvidia.prime.offload` (AMD `PCI:5@0:0:0`, NVIDIA `PCI:1@0:0:0`), open-модули, `modesetting` |
| Vim, micro, tmux, git, gh, ffmpeg, btop-cuda, fastfetch | пакеты из канала (только консольные) |

### Про CUDA / NVENC (важно)

Глобальный флаг `nixpkgs.config.cudaSupport = true` **не включался**:
он пересобирает пакеты локально (их бинарников в кэше тогда не будет).
Аппаратное кодирование при этом **работает**:

- `ffmpeg` собран с `--enable-nvenc`/`--enable-nvdec` (динамическая
  линковка `nv-codec-headers`, CUDA не нужна);
- `hardware.nvidia.videoAcceleration = true` подключает
  `nvidia-vaapi-driver`, плюс VAAPI AMD (radeonsi) — аппаратное
  декодирование доступно без единой локальной сборки;
- сам NVIDIA-драйвер ставится ради CUDA/рендера: `btop-cuda` и
  `nvidia-offload` работают даже без X-сервера.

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
(допустимо `will be built` только для самого замка системы/`buildEnv` —
он не компилирует исходники).

## Что обычно захочется поменять

- **Часовой пояс** — `time.timeZone` в `configuration.nix`.
- **Раскладка консоли** — `console.keyMap` (сейчас `us`; русская раскладка
  в TTY — `loadkeys ru`).
- **SSH** — после настройки ключей стоит выставить
  `services.openssh.settings.PasswordAuthentication = false`.
- **Сеть/имя хоста** — `networking.hostName`, `networking.networkmanager`.
- **Хотите десктоп?** — переключись на ветку `main` (niri), `kde-edition`,
  `light` (Xfce) или `cosmic` и пересобери систему.
- **Загрузчик** — сейчас systemd-boot; для Limine (как в CachyOS):
  ```nix
  boot.loader.systemd-boot.enable = false;
  boot.loader.limine.enable = true;
  ```
