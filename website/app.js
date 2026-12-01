(function () {
  const root = document.documentElement;
  const savedTheme = localStorage.getItem("oulink_site_theme");
  const savedPalette = localStorage.getItem("oulink_site_palette") || "porcelain";

  const prefersDark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  const initTheme = savedTheme || (prefersDark ? "dark" : "light");
  root.setAttribute("data-theme", initTheme);
  root.setAttribute("data-palette", savedPalette);

  function updateThemeButtons() {
    const isDark = root.getAttribute("data-theme") === "dark";
    document.querySelectorAll("[data-toggle-theme]").forEach((btn) => {
      btn.textContent = isDark ? "☀" : "☾";
      btn.setAttribute("title", isDark ? "切换浅色模式" : "切换深色模式");
    });
  }

  function updatePaletteSwatches() {
    const cur = root.getAttribute("data-palette") || "porcelain";
    document.querySelectorAll("[data-set-palette]").forEach((dot) => {
      dot.classList.toggle("active", dot.getAttribute("data-set-palette") === cur);
    });
  }

  document.addEventListener("DOMContentLoaded", () => {
    updateThemeButtons();
    updatePaletteSwatches();

    document.querySelectorAll("[data-toggle-theme]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
        root.setAttribute("data-theme", next);
        localStorage.setItem("oulink_site_theme", next);
        updateThemeButtons();
      });
    });

    document.querySelectorAll("[data-set-palette]").forEach((dot) => {
      dot.addEventListener("click", () => {
        const p = dot.getAttribute("data-set-palette");
        root.setAttribute("data-palette", p);
        localStorage.setItem("oulink_site_palette", p);
        updatePaletteSwatches();
      });
    });

    // Interactive Simulator controls
    const copyBtn = document.getElementById("sim-copy-btn");
    if (copyBtn) {
      copyBtn.addEventListener("click", () => {
        copyBtn.textContent = "✓ 已复制";
        copyBtn.classList.add("copied");
        setTimeout(() => {
          copyBtn.textContent = "复制";
          copyBtn.classList.remove("copied");
        }, 1400);
      });
    }

    document.querySelectorAll(".seg-item").forEach((seg) => {
      seg.addEventListener("click", () => {
        document.querySelectorAll(".seg-item").forEach((s) => s.classList.remove("active"));
        seg.classList.add("active");
      });
    });

    const drawerHandle = document.getElementById("sim-drawer-handle");
    const drawerPanel = document.getElementById("sim-drawer-panel");
    if (drawerHandle && drawerPanel) {
      drawerHandle.addEventListener("click", () => {
        const open = drawerPanel.classList.toggle("open");
        drawerHandle.textContent = open ? "› 快捷" : "‹ 快捷";
      });
    }

    const remoteInput = document.getElementById("sim-remote-input");
    document.querySelectorAll("[data-fill-id]").forEach((el) => {
      el.addEventListener("click", () => {
        if (remoteInput) {
          remoteInput.value = el.getAttribute("data-fill-id");
        }
      });
    });

    // Smart OS detection for Hero CTA & Download Card highlight
    const ua = navigator.userAgent.toLowerCase();
    const primaryDl = document.getElementById("hero-primary-dl");
    if (primaryDl) {
      if (ua.includes("mac")) {
        primaryDl.textContent = "下载 macOS 客户端 (.dmg)";
        document.getElementById("dl-card-mac")?.classList.add("recommended");
      } else if (ua.includes("android")) {
        primaryDl.textContent = "下载 Android 客户端 (.apk)";
        document.getElementById("dl-card-android")?.classList.add("recommended");
      } else if (ua.includes("win")) {
        primaryDl.textContent = "下载 Windows 绿色免安装版 (.exe)";
        document.getElementById("dl-card-win")?.classList.add("recommended");
      }
    }
  });
})();
