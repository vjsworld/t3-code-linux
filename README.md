# T3 Code Unified Linux Installer (`t3-code-linux`)

Cleanly removes duplicate T3 Code / T3 Code (Beta) / T3 Code Extensions installs on Linux and installs the newest compatible **T3 Code + Extensions** as **one single app named `T3 Code`**—official icon, no "(Beta)", no "Extensions" suffix, full **Settings → Extensions** support, AppArmor sandbox, and in-app updates.

Your `~/.t3` data (threads, projects, settings, themes, and linked environments) is **never deleted**.

## 1. Uninstall All Existing T3 Installs (Clean Slate)

```bash
curl -fsSL https://raw.githubusercontent.com/vjsworld/t3-code-linux/main/uninstall-t3.sh | bash
```

## 2. Install Unified `T3 Code` (Newest Version + Extensions Built In)

```bash
curl -fsSL https://raw.githubusercontent.com/vjsworld/t3-code-linux/main/install-t3-code.sh | bash
```

*(Supports both `x86_64` and `arm64` Linux, and automatically fetches a temporary Node 24 binary if your system Node is older than 24.)*

## What It Does
- Always installs the newest official `pingdotgg/t3code` version supported by the latest `ZiHao256/t3code-extensions` release (currently **T3 Code `v0.1.17`** + **Extensions `v0.14.1`**).
- Combines them into **one** app entry in your Applications menu named **`T3 Code`** with the official T3 Code icon (and a `t3-code` terminal command).
- Removes `(Beta)` from the window title, splash screen, and taskbar while keeping **Settings → Extensions** and in-app updates working cleanly.
- Adds a self-healing launcher check so `Name=T3 Code` stays clean even after future in-app updates.

## Recommended Extensions (Install in Settings → Extensions → Browse)
- **Nested Threads:** `https://github.com/vjsworld/t3x-nested-threads`
- **Context Carbon Copy:** `https://github.com/vjsworld/t3x-context-carbon-copy`
