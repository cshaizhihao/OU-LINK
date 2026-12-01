(function () {
  const root = document.documentElement;
  const savedTheme = localStorage.getItem("oulink_site_theme");
  const savedPalette = localStorage.getItem("oulink_site_palette") || "porcelain";
  const prefersDark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  root.setAttribute("data-theme", savedTheme || (prefersDark ? "dark" : "light"));
  root.setAttribute("data-palette", savedPalette);

  function syncThemeControls() {
    const isDark = root.getAttribute("data-theme") === "dark";
    document.querySelectorAll("[data-toggle-theme]").forEach((btn) => {
      btn.textContent = isDark ? "☀" : "☾";
      btn.setAttribute("title", isDark ? "切换浅色模式" : "切换深色模式");
    });
    const curPalette = root.getAttribute("data-palette") || "porcelain";
    document.querySelectorAll("[data-set-palette]").forEach((dot) => {
      dot.classList.toggle("active", dot.getAttribute("data-set-palette") === curPalette);
    });
  }

  /* 1. Ambient Canvas Effect (Subtle Pointer Glow + Constellation Pulse) */
  function initAmbientCanvas() {
    const canvas = document.getElementById("bg-canvas");
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    let w = 0, h = 0, dpr = 1;
    const pointer = { x: window.innerWidth * 0.5, y: window.innerHeight * 0.4, tx: window.innerWidth * 0.5, ty: window.innerHeight * 0.4 };
    const nodes = [];
    const NODE_COUNT = 26;

    function resize() {
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      w = window.innerWidth;
      h = window.innerHeight;
      canvas.width = Math.floor(w * dpr);
      canvas.height = Math.floor(h * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }

    resize();
    for (let i = 0; i < NODE_COUNT; i++) {
      nodes.push({
        x: Math.random() * w,
        y: Math.random() * h,
        vx: (Math.random() - 0.5) * 0.26,
        vy: (Math.random() - 0.5) * 0.26,
        r: 1.3 + Math.random() * 1.4,
      });
    }

    window.addEventListener("resize", resize);
    window.addEventListener("pointermove", (e) => {
      pointer.tx = e.clientX;
      pointer.ty = e.clientY;
    }, { passive: true });

    function readGlowRgb() {
      const val = getComputedStyle(root).getPropertyValue("--glow-rgb").trim();
      return val || "120, 130, 145";
    }

    let pulseT = 0;
    function frame() {
      if (!document.hidden) {
        ctx.clearRect(0, 0, w, h);
        pointer.x += (pointer.tx - pointer.x) * 0.06;
        pointer.y += (pointer.ty - pointer.y) * 0.06;
        pulseT += 0.012;

        const isDark = root.getAttribute("data-theme") === "dark";
        const rgb = readGlowRgb();

        // Soft pointer radial spotlight
        const grad = ctx.createRadialGradient(pointer.x, pointer.y, 10, pointer.x, pointer.y, Math.max(w, h) * 0.42);
        grad.addColorStop(0, `rgba(${rgb}, ${isDark ? 0.11 : 0.075})`);
        grad.addColorStop(1, `rgba(${rgb}, 0)`);
        ctx.fillStyle = grad;
        ctx.fillRect(0, 0, w, h);

        // Update & draw subtle network nodes
        for (let i = 0; i < nodes.length; i++) {
          const a = nodes[i];
          a.x += a.vx;
          a.y += a.vy;
          if (a.x < 0 || a.x > w) a.vx *= -1;
          if (a.y < 0 || a.y > h) a.vy *= -1;

          for (let j = i + 1; j < nodes.length; j++) {
            const b = nodes[j];
            const dx = b.x - a.x;
            const dy = b.y - a.y;
            const dist = Math.hypot(dx, dy);
            if (dist < 165) {
              const alpha = (1 - dist / 165) * (isDark ? 0.14 : 0.09);
              ctx.strokeStyle = `rgba(${rgb}, ${alpha.toFixed(3)})`;
              ctx.lineWidth = 1;
              ctx.beginPath();
              ctx.moveTo(a.x, a.y);
              ctx.lineTo(b.x, b.y);
              ctx.stroke();

              // Occasional traveling signal dot on first few close pairs
              if ((i + j) % 7 === 0 && dist < 130) {
                const frac = (pulseT + i * 0.17) % 1;
                const px = a.x + dx * frac;
                const py = a.y + dy * frac;
                ctx.fillStyle = `rgba(${rgb}, ${isDark ? 0.42 : 0.3})`;
                ctx.beginPath();
                ctx.arc(px, py, 1.8, 0, Math.PI * 2);
                ctx.fill();
              }
            }
          }

          ctx.fillStyle = `rgba(${rgb}, ${isDark ? 0.28 : 0.2})`;
          ctx.beginPath();
          ctx.arc(a.x, a.y, a.r, 0, Math.PI * 2);
          ctx.fill();
        }
      }
      requestAnimationFrame(frame);
    }
    requestAnimationFrame(frame);
  }

  /* 2. Multi-Window Workspace Manager */
  document.addEventListener("DOMContentLoaded", () => {
    syncThemeControls();
    initAmbientCanvas();

    // Clock in top menubar
    const clockEl = document.getElementById("menubar-clock");
    function updateClock() {
      if (!clockEl) return;
      const now = new Date();
      const hh = String(now.getHours()).padStart(2, "0");
      const mm = String(now.getMinutes()).padStart(2, "0");
      clockEl.textContent = `${hh}:${mm}`;
    }
    updateClock();
    setInterval(updateClock, 15000);

    // Theme & Palette Switchers
    document.querySelectorAll("[data-toggle-theme]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
        root.setAttribute("data-theme", next);
        localStorage.setItem("oulink_site_theme", next);
        syncThemeControls();
      });
    });

    document.querySelectorAll("[data-set-palette]").forEach((dot) => {
      dot.addEventListener("click", () => {
        const p = dot.getAttribute("data-set-palette");
        root.setAttribute("data-palette", p);
        localStorage.setItem("oulink_site_palette", p);
        syncThemeControls();
      });
    });

    const stage = document.getElementById("desktop-stage");
    const windows = Array.from(document.querySelectorAll(".app-window"));
    const dockItems = Array.from(document.querySelectorAll(".dock-item[data-win]"));
    const activeTitleEl = document.getElementById("active-win-name");
    const modeTileBtn = document.getElementById("mode-tile-btn");
    const modeFreeBtn = document.getElementById("mode-free-btn");

    let topZ = 20;

    function syncDockAndMenu() {
      let topWin = null;
      let maxZ = -1;
      windows.forEach((win) => {
        win.classList.remove("focused");
        if (!win.classList.contains("is-hidden")) {
          const z = parseInt(win.style.zIndex || "1", 10);
          if (z > maxZ) {
            maxZ = z;
            topWin = win;
          }
        }
      });
      if (topWin) {
        topWin.classList.add("focused");
        if (activeTitleEl) {
          activeTitleEl.textContent = topWin.getAttribute("data-title") || "OU LINK";
        }
      }
      dockItems.forEach((btn) => {
        const id = btn.getAttribute("data-win");
        const w = document.getElementById(id);
        if (!w) return;
        const isOpen = !w.classList.contains("is-hidden");
        btn.classList.toggle("open", isOpen);
        btn.classList.toggle("focused", w === topWin && isOpen);
      });
    }

    function focusWindow(win) {
      if (!win) return;
      if (win.classList.contains("is-hidden")) {
        win.classList.remove("is-hidden");
      }
      topZ += 1;
      win.style.zIndex = String(topZ);
      syncDockAndMenu();
    }

    function snapshotTileRectsToFree() {
      if (!stage || !stage.classList.contains("layout-tile")) return;
      const stageRect = stage.getBoundingClientRect();
      const rects = [];
      windows.forEach((win) => {
        if (!win.classList.contains("is-hidden")) {
          const r = win.getBoundingClientRect();
          rects.push({
            win,
            left: Math.max(8, r.left - stageRect.left),
            top: Math.max(6, r.top - stageRect.top),
            width: r.width,
            height: r.height,
          });
        }
      });
      stage.classList.remove("layout-tile");
      stage.classList.add("layout-free");
      modeTileBtn?.classList.remove("active");
      modeFreeBtn?.classList.add("active");
      rects.forEach(({ win, left, top, width, height }) => {
        win.classList.remove("floating-overlay");
        win.style.left = `${Math.round(left)}px`;
        win.style.top = `${Math.round(top)}px`;
        win.style.width = `${Math.round(width)}px`;
        win.style.height = `${Math.round(height)}px`;
      });
    }

    function applyFreeCascadeDefaults() {
      if (!stage) return;
      const sw = stage.clientWidth;
      const sh = stage.clientHeight - 66;
      const presets = {
        "win-client": { l: 0.02, t: 0.02, w: 0.54, h: 0.94 },
        "win-download": { l: 0.57, t: 0.02, w: 0.41, h: 0.46 },
        "win-tech": { l: 0.57, t: 0.50, w: 0.41, h: 0.46 },
        "win-help": { l: 0.14, t: 0.06, w: 0.72, h: 0.84 },
        "win-deploy": { l: 0.18, t: 0.10, w: 0.64, h: 0.76 },
        "win-about": { l: 0.20, t: 0.08, w: 0.60, h: 0.80 },
        "win-session": { l: 0.22, t: 0.12, w: 0.56, h: 0.70 },
      };
      windows.forEach((win) => {
        const p = presets[win.id] || { l: 0.15, t: 0.1, w: 0.65, h: 0.75 };
        win.classList.remove("floating-overlay", "is-maximized");
        win.style.left = `${Math.round(sw * p.l)}px`;
        win.style.top = `${Math.round(sh * p.t)}px`;
        win.style.width = `${Math.round(Math.max(320, sw * p.w))}px`;
        win.style.height = `${Math.round(Math.max(240, sh * p.h))}px`;
      });
    }

    function setTileMode() {
      if (!stage) return;
      stage.classList.remove("layout-free");
      stage.classList.add("layout-tile");
      modeTileBtn?.classList.add("active");
      modeFreeBtn?.classList.remove("active");
      // Ensure the 3 grid slot windows are visible and auxiliary windows close cleanly unless focused
      ["win-client", "win-download", "win-tech"].forEach((id) => {
        const w = document.getElementById(id);
        if (w) {
          w.classList.remove("is-hidden", "is-maximized", "floating-overlay");
        }
      });
      ["win-help", "win-deploy", "win-about", "win-session"].forEach((id) => {
        const w = document.getElementById(id);
        if (w && !w.classList.contains("is-hidden")) {
          w.classList.remove("is-maximized");
          w.classList.add("floating-overlay");
        }
      });
      focusWindow(document.getElementById("win-client"));
    }

    function setFreeMode() {
      if (!stage) return;
      if (stage.classList.contains("layout-tile")) {
        snapshotTileRectsToFree();
        // Also position hidden auxiliary windows ready for opening
        const sw = stage.clientWidth;
        const sh = stage.clientHeight - 66;
        ["win-help", "win-deploy", "win-about", "win-session"].forEach((id, idx) => {
          const w = document.getElementById(id);
          if (w && w.classList.contains("is-hidden")) {
            w.style.left = `${Math.round(sw * (0.14 + idx * 0.04))}px`;
            w.style.top = `${Math.round(sh * (0.07 + idx * 0.04))}px`;
            w.style.width = `${Math.round(Math.min(820, sw * 0.68))}px`;
            w.style.height = `${Math.round(Math.min(520, sh * 0.80))}px`;
          }
        });
      } else {
        applyFreeCascadeDefaults();
      }
      syncDockAndMenu();
    }

    modeTileBtn?.addEventListener("click", setTileMode);
    modeFreeBtn?.addEventListener("click", setFreeMode);

    function openOrToggleWindow(winId, forceOpen = false) {
      const win = document.getElementById(winId);
      if (!win || !stage) return;
      const isNarrow = window.innerWidth <= 980;
      const isGridCore = win.hasAttribute("data-slot");

      if (!forceOpen && !isNarrow && !win.classList.contains("is-hidden") && win.classList.contains("focused") && !isGridCore) {
        win.classList.add("is-hidden");
        syncDockAndMenu();
        return;
      }

      if (stage.classList.contains("layout-tile") && !isGridCore && !isNarrow) {
        win.classList.add("floating-overlay");
      } else if (stage.classList.contains("layout-free") && !win.style.width) {
        applyFreeCascadeDefaults();
      }

      focusWindow(win);
    }

    // Bind Window Pointer Focus, Controls & Smooth Dragging
    windows.forEach((win) => {
      win.addEventListener("pointerdown", () => {
        focusWindow(win);
      });

      const bar = win.querySelector(".win-titlebar");
      const btnClose = win.querySelector(".w-dot.close");
      const btnMin = win.querySelector(".w-dot.min");
      const btnMax = win.querySelector(".w-dot.max");

      const hideWin = (e) => {
        e.stopPropagation();
        win.classList.add("is-hidden");
        win.classList.remove("is-maximized");
        if (stage?.classList.contains("layout-tile") && win.hasAttribute("data-slot")) {
          snapshotTileRectsToFree();
          win.classList.add("is-hidden");
        }
        syncDockAndMenu();
      };

      btnClose?.addEventListener("click", hideWin);
      btnMin?.addEventListener("click", hideWin);

      const toggleMax = (e) => {
        e.stopPropagation();
        focusWindow(win);
        win.classList.toggle("is-maximized");
      };
      btnMax?.addEventListener("click", toggleMax);
      bar?.addEventListener("dblclick", toggleMax);

      // Drag window by titlebar (auto-switches Tile -> Free seamlessly with zero jump!)
      bar?.addEventListener("pointerdown", (e) => {
        if (window.innerWidth <= 980) return;
        if (e.target.closest("button, a")) return;
        if (win.classList.contains("is-maximized")) return;

        let startX = e.clientX;
        let startY = e.clientY;
        let moved = false;
        let origLeft = 0;
        let origTop = 0;

        function onMove(ev) {
          const dx = ev.clientX - startX;
          const dy = ev.clientY - startY;
          if (!moved && Math.hypot(dx, dy) < 4) return;

          if (!moved) {
            moved = true;
            if (stage?.classList.contains("layout-tile")) {
              snapshotTileRectsToFree();
            }
            origLeft = parseFloat(win.style.left || "0");
            origTop = parseFloat(win.style.top || "0");
            win.classList.add("dragging");
          }

          const maxLeft = Math.max(0, (stage?.clientWidth || window.innerWidth) - 120);
          const maxTop = Math.max(0, (stage?.clientHeight || window.innerHeight) - 90);
          const nextL = Math.min(maxLeft, Math.max(-40, origLeft + dx));
          const nextT = Math.min(maxTop, Math.max(0, origTop + dy));
          win.style.left = `${Math.round(nextL)}px`;
          win.style.top = `${Math.round(nextT)}px`;
        }

        function onUp() {
          win.classList.remove("dragging");
          window.removeEventListener("pointermove", onMove);
          window.removeEventListener("pointerup", onUp);
        }

        window.addEventListener("pointermove", onMove);
        window.addEventListener("pointerup", onUp);
      });
    });

    // Bind Dock Buttons & Any [data-open-win] Triggers
    dockItems.forEach((btn) => {
      btn.addEventListener("click", () => {
        const targetId = btn.getAttribute("data-win");
        openOrToggleWindow(targetId, false);
      });
    });

    document.querySelectorAll("[data-open-win]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.preventDefault();
        const targetId = el.getAttribute("data-open-win");
        const tabKey = el.getAttribute("data-open-tab");
        openOrToggleWindow(targetId, true);
        if (tabKey) {
          activateSubTab(targetId, tabKey);
        }
      });
    });

    function activateSubTab(winId, tabKey) {
      const win = document.getElementById(winId);
      if (!win) return;
      const btn = win.querySelector(`[data-tab-target="${tabKey}"]`);
      if (btn) btn.click();
    }

    // Generic Scoped Tab Switchers inside Any Window
    document.querySelectorAll("[data-tab-group]").forEach((container) => {
      const btns = container.querySelectorAll("[data-tab-target]");
      btns.forEach((btn) => {
        btn.addEventListener("click", () => {
          const group = container.getAttribute("data-tab-group");
          const target = btn.getAttribute("data-tab-target");
          btns.forEach((b) => b.classList.toggle("active", b === btn));
          document.querySelectorAll(`[data-tab-pane="${group}"]`).forEach((pane) => {
            pane.classList.toggle("active", pane.id === target);
            pane.style.display = pane.id === target ? "" : "none";
          });
        });
      });
    });

    /* 3. Interactive Client Simulator Controls */
    const copyIdBtn = document.getElementById("sim-copy-id");
    if (copyIdBtn) {
      copyIdBtn.addEventListener("click", () => {
        navigator.clipboard?.writeText("102 480 916").catch(() => {});
        copyIdBtn.textContent = "已复制";
        copyIdBtn.classList.add("ok");
        setTimeout(() => {
          copyIdBtn.textContent = "复制";
          copyIdBtn.classList.remove("ok");
        }, 1300);
      });
    }

    const refreshCodeBtn = document.getElementById("sim-refresh-code");
    const codeValEl = document.getElementById("sim-code-val");
    if (refreshCodeBtn && codeValEl) {
      const chars = "abcdefghjkmnpqrstuvwxyz23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
      refreshCodeBtn.addEventListener("click", () => {
        let next = "";
        for (let i = 0; i < 6; i++) {
          next += chars[Math.floor(Math.random() * chars.length)];
        }
        codeValEl.textContent = next;
      });
    }

    // Mode pills inside client card
    document.querySelectorAll("[data-conn-mode]").forEach((btn) => {
      btn.addEventListener("click", () => {
        document.querySelectorAll("[data-conn-mode]").forEach((b) => b.classList.remove("active"));
        btn.classList.add("active");
      });
    });

    // Right Roller-Blind Quick Drawer
    const qHandle = document.getElementById("quick-drawer-handle");
    const qPanel = document.getElementById("quick-drawer-panel");
    if (qHandle && qPanel) {
      qHandle.addEventListener("click", () => {
        const open = qPanel.classList.toggle("open");
        qHandle.textContent = open ? "收起 ›" : "‹ 快捷";
      });
    }

    const remoteInput = document.getElementById("sim-remote-id");
    let currentPeerLabel = "测试主机-Win";
    document.querySelectorAll("[data-fill-peer]").forEach((el) => {
      el.addEventListener("click", () => {
        const pid = el.getAttribute("data-fill-peer");
        const pname = el.getAttribute("data-peer-name") || pid;
        if (remoteInput && pid) remoteInput.value = pid;
        currentPeerLabel = pname;
      });
      el.addEventListener("dblclick", () => {
        launchSimulatedSession();
      });
    });

    function launchSimulatedSession() {
      const sessWin = document.getElementById("win-session");
      const sessDock = document.getElementById("dock-session");
      const peerSpan = document.getElementById("sess-peer-title");
      if (!sessWin) return;
      if (peerSpan) {
        const idStr = remoteInput ? remoteInput.value : "315 704 289";
        peerSpan.textContent = `${currentPeerLabel} (${idStr})`;
      }
      if (sessDock) sessDock.style.display = "";
      openOrToggleWindow("win-session", true);
    }

    document.getElementById("sim-connect-btn")?.addEventListener("click", launchSimulatedSession);
    document.getElementById("sess-disconnect-btn")?.addEventListener("click", () => {
      const sessWin = document.getElementById("win-session");
      sessWin?.classList.add("is-hidden");
      syncDockAndMenu();
    });

    /* 4. Live Network Proxy / TUN Simulator & Uptime Counter */
    let sysProxyOn = false;
    let tunModeOn = false;
    const btnSysProxy = document.getElementById("toggle-sys-proxy");
    const btnTunMode = document.getElementById("toggle-tun-mode");
    const normalLane = document.getElementById("lane-normal-app");
    const normalRouteDesc = document.getElementById("normal-route-desc");
    const oulinkRouteDesc = document.getElementById("oulink-route-desc");

    function updateRouteSimulation() {
      btnSysProxy?.classList.toggle("on", sysProxyOn);
      btnTunMode?.classList.toggle("on", tunModeOn);
      const sysStateEl = btnSysProxy?.querySelector(".sw-state");
      const tunStateEl = btnTunMode?.querySelector(".sw-state");
      if (sysStateEl) sysStateEl.textContent = sysProxyOn ? "开启" : "关闭";
      if (tunStateEl) tunStateEl.textContent = tunModeOn ? "开启" : "关闭";

      const rerouted = sysProxyOn || tunModeOn;
      normalLane?.classList.toggle("rerouted", rerouted);
      if (normalRouteDesc) {
        if (tunModeOn) {
          normalRouteDesc.textContent = "流向虚拟网卡 utun0 (198.18.0.1)";
        } else if (sysProxyOn) {
          normalRouteDesc.textContent = "流向本地代理端口 127.0.0.1:7890";
        } else {
          normalRouteDesc.textContent = "默认路由 en0 (192.168.1.108)";
        }
      }
      if (oulinkRouteDesc) {
        oulinkRouteDesc.textContent = rerouted
          ? "已锁定物理网卡 en0 · 绕过代理保持连接"
          : "绑定物理网卡 en0 · 会话正常";
      }
    }

    btnSysProxy?.addEventListener("click", () => {
      sysProxyOn = !sysProxyOn;
      updateRouteSimulation();
    });
    btnTunMode?.addEventListener("click", () => {
      tunModeOn = !tunModeOn;
      updateRouteSimulation();
    });

    // Live Uptime & RTT ticker
    let uptimeSec = 524;
    const uptimeEl = document.getElementById("route-uptime");
    const sessRttEl = document.getElementById("sess-live-rtt");
    setInterval(() => {
      uptimeSec += 1;
      if (uptimeEl) {
        const mm = String(Math.floor(uptimeSec / 60)).padStart(2, "0");
        const ss = String(uptimeSec % 60).padStart(2, "0");
        uptimeEl.textContent = `00:${mm}:${ss}`;
      }
      if (sessRttEl) {
        const rtt = 15 + (uptimeSec % 4);
        sessRttEl.textContent = `${rtt} ms`;
      }
    }, 1000);

    /* 5. Interactive YUV 4:2:0 vs 4:4:4 Chroma Slider */
    const chromaInput = document.getElementById("chroma-range");
    const chromaCrisp = document.getElementById("chroma-crisp-layer");
    const chromaDivider = document.getElementById("chroma-divider");
    if (chromaInput && chromaCrisp && chromaDivider) {
      chromaInput.addEventListener("input", () => {
        const val = Number(chromaInput.value);
        chromaCrisp.style.clipPath = `inset(0 0 0 ${val}%)`;
        chromaDivider.style.left = `${val}%`;
      });
    }

    /* 6. Smart OS Detection & Filter in Downloads Window */
    const ua = navigator.userAgent.toLowerCase();
    let detectedOs = "all";
    if (ua.includes("mac")) detectedOs = "mac";
    else if (ua.includes("win")) detectedOs = "win";
    else if (ua.includes("android")) detectedOs = "android";

    if (detectedOs !== "all") {
      document.querySelectorAll(`.dl-row[data-os="${detectedOs}"]`).forEach((row, idx) => {
        if (idx === 0) {
          row.classList.add("recommended");
          const badgeSlot = row.querySelector(".rec-slot");
          if (badgeSlot) badgeSlot.innerHTML = '<span class="rec-tag">当前系统推荐</span>';
        }
      });
    }

    document.querySelectorAll("[data-dl-filter]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const f = btn.getAttribute("data-dl-filter");
        document.querySelectorAll("[data-dl-filter]").forEach((b) => b.classList.toggle("active", b === btn));
        document.querySelectorAll(".dl-row").forEach((row) => {
          row.style.display = f === "all" || row.getAttribute("data-os") === f ? "" : "none";
        });
      });
    });

    /* 7. Copy Buttons for Sanitized Self-Host Code Blocks */
    document.querySelectorAll("[data-copy-target]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const id = btn.getAttribute("data-copy-target");
        const codeEl = document.getElementById(id);
        if (!codeEl) return;
        navigator.clipboard?.writeText(codeEl.textContent || "").catch(() => {});
        const orig = btn.textContent;
        btn.textContent = "已复制";
        setTimeout(() => {
          btn.textContent = orig;
        }, 1300);
      });
    });

    /* 8. Cmd+K / Ctrl+K Spotlight Quick Switcher */
    const cmdkBackdrop = document.getElementById("cmdk-backdrop");
    const cmdkInput = document.getElementById("cmdk-input");
    const cmdkItems = Array.from(document.querySelectorAll(".cmdk-item"));

    function openCmdk() {
      if (!cmdkBackdrop) return;
      cmdkBackdrop.classList.add("open");
      if (cmdkInput) {
        cmdkInput.value = "";
        filterCmdk("");
        setTimeout(() => cmdkInput.focus(), 20);
      }
    }

    function closeCmdk() {
      cmdkBackdrop?.classList.remove("open");
    }

    function filterCmdk(q) {
      const lower = q.trim().toLowerCase();
      cmdkItems.forEach((item) => {
        const txt = (item.textContent || "").toLowerCase();
        item.style.display = !lower || txt.includes(lower) ? "" : "none";
      });
    }

    document.getElementById("open-cmdk-btn")?.addEventListener("click", openCmdk);
    cmdkBackdrop?.addEventListener("click", (e) => {
      if (e.target === cmdkBackdrop) closeCmdk();
    });
    cmdkInput?.addEventListener("input", () => filterCmdk(cmdkInput.value));

    cmdkItems.forEach((item) => {
      item.addEventListener("click", () => {
        const winId = item.getAttribute("data-cmd-win");
        const action = item.getAttribute("data-cmd-action");
        closeCmdk();
        if (winId) {
          openOrToggleWindow(winId, true);
        } else if (action === "tile") {
          setTileMode();
        } else if (action === "free") {
          setFreeMode();
        } else if (action === "theme") {
          document.querySelector("[data-toggle-theme]")?.click();
        }
      });
    });

    window.addEventListener("keydown", (e) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        if (cmdkBackdrop?.classList.contains("open")) closeCmdk();
        else openCmdk();
      } else if (e.key === "Escape") {
        closeCmdk();
      }
    });

    /* 9. Initial Entry Window & URL Hash Routing (for /, /help/, /privacy/) */
    focusWindow(document.getElementById("win-client"));

    const entryWin = document.body.getAttribute("data-entry-window");
    const hash = (window.location.hash || "").replace(/^#/, "");

    if (entryWin) {
      openOrToggleWindow(entryWin, true);
      if (entryWin === "win-help") {
        const hashMap = {
          "quick-start": "help-pane-connect",
          "proxy-immune": "help-pane-proxy",
          "high-bitrate": "help-pane-display",
          "mac-permissions": "help-pane-mac",
          "mobile-shortcuts": "help-pane-mobile",
        };
        if (hash && hashMap[hash]) {
          activateSubTab("win-help", hashMap[hash]);
        }
      }
    } else if (hash) {
      if (hash === "downloads") openOrToggleWindow("win-download", true);
      else if (hash === "self-host") openOrToggleWindow("win-deploy", true);
      else if (hash === "help") openOrToggleWindow("win-help", true);
      else if (hash === "privacy") openOrToggleWindow("win-about", true);
    }
  });
})();
