#!/usr/bin/env node
"use strict";
// rebrand-t3-code.cjs — Unifies T3 Code Extensions on Linux into a single clean app named "T3 Code"
// (official T3 icon, no "Beta", no "Extensions" suffix in menu, dock, or window title)
// while keeping all T3 Code Extensions features, AppArmor sandbox, and in-app updates intact.

const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const extRepoDir = process.argv[2] || path.join(os.homedir(), "t3code-extensions");
const { readAsar, writeAsar, checkModuleSyntax } = require(path.join(extRepoDir, "lib", "asar.cjs"));

const xdg = (name, fallback) => {
  const v = process.env[name]?.trim();
  return v && path.isAbsolute(v) ? v : path.join(os.homedir(), fallback);
};

const dataHome = xdg("XDG_DATA_HOME", ".local/share");
const installDir = path.join(dataHome, "t3code-extensions");
const appDir = path.join(installDir, "app");
const appAsarPath = path.join(appDir, "resources", "app.asar");
const serverAsarPath = path.join(appDir, "resources", "server.asar");
const desktopFile = path.join(dataHome, "applications", "t3code-extensions.desktop");
const iconSrc = path.join(installDir, "t3code-extensions.png");
const iconDestDir = path.join(dataHome, "icons", "hicolor", "256x256", "apps");
const iconDest = path.join(iconDestDir, "t3-code.png");
const launchScript = path.join(installDir, "launch.sh");
const localBinDir = path.join(os.homedir(), ".local", "bin");
const cliLink = path.join(localBinDir, "t3-code");

assert(fs.existsSync(appAsarPath), `Expected installed app.asar at ${appAsarPath}`);
assert(fs.existsSync(serverAsarPath), `Expected installed server.asar at ${serverAsarPath}`);

// 1. Patch preload.cjs in app.asar so window title & renderer branding display "T3 Code" (no "(Beta)")
const BRAND_MARKER = "/* T3_UNIFIED_BRAND_V1 */";
const appAsar = readAsar(appAsarPath);
const preloadKey = "apps/desktop/dist-electron/preload.cjs";
if (appAsar.files.has(preloadKey)) {
  const origPreload = appAsar.read(preloadKey).toString("utf8");
  if (!origPreload.includes(BRAND_MARKER)) {
    const pattern = /(getAppBranding:\s*\(\)\s*=>\s*\{[\s\S]{0,260}?if\s*\(\s*typeof result !== "object" \|\| result === null\s*\)\s*return null;\s*)return result;/;
    if (pattern.test(origPreload)) {
      const patched = origPreload.replace(
        pattern,
        `$1return Object.assign({}, result, { baseName: "T3 Code", displayName: "T3 Code", stageLabel: "" }); ${BRAND_MARKER}`,
      );
      const patchedBuf = Buffer.from(patched, "utf8");
      checkModuleSyntax(patchedBuf, "preload.cjs (T3 Code branding)", ".cjs");
      const tmpOut = `${appAsarPath}.rebrand.tmp`;
      writeAsar(appAsar, new Map([[preloadKey, patchedBuf]]), tmpOut);
      fs.renameSync(tmpOut, appAsarPath);
      console.log("    Patched window branding in app.asar -> T3 Code");
    } else {
      console.log("    Note: preload.cjs getAppBranding signature changed; skipping window-title patch safely.");
    }
  } else {
    console.log("    Window branding already patched in app.asar.");
  }
}

// 2. Patch <title> in server.asar index.html ("T3 Code (Beta)" -> "T3 Code")
const serverAsar = readAsar(serverAsarPath);
const indexKey = "apps/server/dist/client/index.html";
if (serverAsar.files.has(indexKey)) {
  const origHtml = serverAsar.read(indexKey).toString("utf8");
  const patchedHtml = origHtml.replace(/<title>[^<]*T3 Code[^<]*<\/title>/i, "<title>T3 Code</title>");
  if (patchedHtml !== origHtml) {
    const tmpOut = `${serverAsarPath}.rebrand.tmp`;
    writeAsar(serverAsar, new Map([[indexKey, Buffer.from(patchedHtml, "utf8")]]), tmpOut);
    fs.renameSync(tmpOut, serverAsarPath);
    console.log("    Patched splash/page title in server.asar -> T3 Code");
  }
}

// 3. Install official T3 Code icon into standard hicolor icon theme too
if (fs.existsSync(iconSrc)) {
  fs.mkdirSync(iconDestDir, { recursive: true });
  fs.copyFileSync(iconSrc, iconDest);
}

// 4. Write single clean "T3 Code" desktop entry (official icon, no Beta, no Extensions)
const escapeExec = (s) => s.replace(/(["\\`$])/g, "\\$1").replace(/%/g, "%%");
const desktopContent = [
  "[Desktop Entry]",
  "Type=Application",
  "Name=T3 Code",
  "GenericName=AI Coding Workspace",
  "Comment=T3 Code with built-in Extensions support",
  `Exec="${escapeExec(launchScript)}" %U`,
  `Icon=${iconSrc.replace(/\\/g, "\\\\")}`,
  "Terminal=false",
  "StartupWMClass=com.t3tools.T3Code",
  "Categories=Development;IDE;",
  "MimeType=x-scheme-handler/t3code;",
  "Keywords=T3;T3 Code;AI;Coding;Agents;",
  "",
].join("\n");

fs.mkdirSync(path.dirname(desktopFile), { recursive: true });
fs.writeFileSync(desktopFile, desktopContent, "utf8");
console.log(`    Updated launcher -> ${desktopFile} (Name=T3 Code)`);

// 5. Keep launch.sh self-healing so Name=T3 Code persists even after in-app updates
if (fs.existsSync(launchScript)) {
  const origLaunch = fs.readFileSync(launchScript, "utf8");
  const HEAL_MARKER = "# T3_UNIFIED_DESKTOP_HEAL";
  if (!origLaunch.includes(HEAL_MARKER)) {
    const lines = origLaunch.split("\n");
    const shebang = lines[0]?.startsWith("#!") ? lines.shift() : "#!/bin/sh";
    const healSnippet = [
      shebang,
      HEAL_MARKER,
      `if [ -f "${desktopFile}" ] && grep -q '^Name=T3 Code Extensions$' "${desktopFile}" 2>/dev/null; then`,
      `  sed -i 's/^Name=T3 Code Extensions$/Name=T3 Code/' "${desktopFile}" 2>/dev/null || true`,
      "fi",
      ...lines,
    ].join("\n");
    fs.writeFileSync(launchScript, healSnippet, { mode: 0o755 });
  }
}

// 6. Add convenient ~/.local/bin/t3-code launcher (symlink, or tiny exec wrapper fallback)
fs.mkdirSync(localBinDir, { recursive: true });
try { fs.unlinkSync(cliLink); } catch {}
try {
  fs.symlinkSync(launchScript, cliLink);
} catch {
  fs.writeFileSync(cliLink, `#!/bin/sh\nexec "${escapeExec(launchScript)}" "$@"\n`, { mode: 0o755 });
}
console.log(`    Created CLI command -> ${cliLink}`);
