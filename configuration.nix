# NixOS-конфигурация для ноутбука:
#   CPU: AMD Ryzen 5 5600H (Cezanne, 6C/12T)
#   GPU0: NVIDIA GTX 1650 Mobile (TU117, 01:00.0) — только рендер (PRIME offload)
#   GPU1: AMD Cezanne Vega  (05:00.0) — ведущий драйвер отображения (eDP-1, HDMI-A-1)
#   Экран: 1920x1080@120, Wi-Fi MT7921, Realtek RTL8111, NVMe 1 ТБ
#
# Ветка «barebone»: без оболочки и без дисплейного менеджера — только
# текстовая консоль (TTY); подходит как минимальная система или сервер.
#
# Подход: всё из готовых бинарников (cache.nixos.org), никакой локальной
# компиляции. См. README.md.
{ config, pkgs, lib, ... }:
{
  imports = [ ./hardware-configuration.nix ];

  # ===================== Nix =====================
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };
  # NVIDIA-драйвер — unfree-пакет
  nixpkgs.config.allowUnfree = true;
  # udisks2 намеренно не включён: без файловых менеджеров он не нужен
  security.polkit.enable = true; # нужен NetworkManager для действий без root
  programs.fuse.enable = true;
  # ===================== Загрузчик =====================
  # В CachyOS стоял Limine; для NixOS — стандартный systemd-boot.
  # (Если захочешь Limine: boot.loader.limine.enable = true вместо строк ниже.)
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 8; # в меню только 2 последних поколения

  # ===================== Своп =====================
  # Как в текущей системе: zram ~13.5 ГБ (100% от RAM), алгоритм zstd.
  zramSwap.enable = true;
  zramSwap.memoryPercent = 100;

  # ===================== Локаль и время =====================
  time.timeZone = "Europe/Moscow"; # ← поменяй, если нужен другой пояс
  i18n.defaultLocale = "ru_RU.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ru_RU.UTF-8";
    LC_IDENTIFICATION = "ru_RU.UTF-8";
    LC_MEASUREMENT = "ru_RU.UTF-8";
    LC_MONETARY = "ru_RU.UTF-8";
    LC_NAME = "ru_RU.UTF-8";
    LC_NUMERIC = "ru_RU.UTF-8";
    LC_PAPER = "ru_RU.UTF-8";
    LC_TELEPHONE = "ru_RU.UTF-8";
    LC_TIME = "ru_RU.UTF-8";
  };
  # Раскладка консоли; переключение us/ru — через `loadkeys ru` (или
  # `console.keyMap = "ru"`), никакой графической настройки здесь нет.
  console.keyMap = "us";

  # ===================== Сеть и Bluetooth =====================
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  # ===================== Сервисы для ноутбука =====================
  # (профили питания, батарея; bluetooth — выше)
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # ===================== Аудио =====================
  # Звук работает и без оболочки (консольные плееры/mplayer и т.п.).
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true; # совместимость со старыми приложениями (PulseAudio API)
  };
  security.rtkit.enable = true;
  # services.pipewire.alsa.support32Bit намеренно НЕ включаем:
  # 32-битные пакеты не нужны, это увело бы сборки под i686.

  # ===================== Графика =====================
  # X-сервер в этой ветке не включён; NVIDIA — для CUDA/VAAPI и рендера
  # по запросу, ведущий дисплей — AMD Cezanne Vega (05:00.0).
  services.xserver.videoDrivers = [ "nvidia" ]; # включает модуль hardware.nvidia

  hardware.nvidia = {
    modesetting.enable = true;
    open = true; # open-модули обязательны для драйвера >= 560; GTX 1650 (Turing) поддерживает
    powerManagement.enable = true; # корректное выключение GPU на ноутбуке
    videoAcceleration = true; # добавляет nvidia-vaapi-driver (аппаратное декодирование)
    # nvidiaSettings — GUI-утилита nvidia-settings; в кэше на этой ревизии нет,
    # а собирается она локально (meson+Qt). Отключаем ради «only-binary».
    nvidiaSettings = false;
    prime = {
      offload.enable = true;
      offload.enableOffloadCmd = true; # команда `nvidia-offload <программа>`
      amdgpuBusId = "PCI:5@0:0:0"; # 05:00.0 — AMD Cezanne Vega
      nvidiaBusId = "PCI:1@0:0:0"; # 01:00.0 — NVIDIA GTX 1650
    };
  };

  hardware.graphics.enable = true; # OpenGL/Vulkan (mesa + NVIDIA)

  # ===================== Оболочка и дисплейный менеджер =====================
  # Здесь их НЕТ: ни services.desktopManager.*, ни services.xserver.enable,
  # ни services.displayManager.* — система поднимается сразу в текстовую
  # консоль (TTY). Графика: только драйвер NVIDIA (CUDA/VAAPI) и mesa.
  # Если понадобится десктоп — смотри ветки main / kde-edition / light / cosmic.

  # ===================== Шрифты =====================
  # Дополнительные шрифты не ставим (графики нет); для консоли используется
  # встроенный шрифт `console.font`.

  # ===================== Пакеты (только консоль) =====================
  environment.systemPackages = with pkgs; [
    # --- редакторы ---
    vim
    micro
    tmux # сессии/окна в консоли
    # --- сеть и git ---
    git # нужен для работы с flake
    gh
    # --- мониторинг и мелочь ---
    btop-cuda
    fastfetch
    # --- консольные утилиты с GUI-зависимостями не ставим ---
    ffmpeg # NVENC/VAAPI включены по умолчанию; CUDA не требуется
    # --- инструменты разработки ---
    opencode
  ];

  # ===================== Прочее =====================
  # Переменные окружения для графики (NIXOS_OZONE_WL и т.п.) не задаются.

  services.fstrim.enable = true; # TRIM для NVMe
  # programs.dconf не включается: графических приложений нет.

  # ===================== SSH =====================
  # Удалённый доступ — основной способ администрировать «серверный» вариант.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = true; # для ноутбука с физическим доступом — ок
      PermitRootLogin = "no";
    };
  };

  # ===================== Пользователь =====================
  users.users.ayone = {
    isNormalUser = true;
    description = "ayone";
    extraGroups = [ "wheel" "networkmanager" "video" "audio" "input" ];
  };

  system.stateVersion = "26.05";
}
