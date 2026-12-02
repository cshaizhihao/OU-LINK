(function () {
  const root = document.documentElement;
  const savedTheme = localStorage.getItem("oulink_site_theme");
  const savedPalette = localStorage.getItem("oulink_site_palette") || "porcelain";
  const prefersDark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  root.setAttribute("data-theme", savedTheme || (prefersDark ? "dark" : "light"));
  root.setAttribute("data-palette", savedPalette);

  function syncThemeUI() {
    const isDark = root.getAttribute("data-theme") === "dark";
    document.querySelectorAll("[data-toggle-theme]").forEach((btn) => {
      btn.textContent = isDark ? "☀" : "☾";
      btn.setAttribute("title", isDark ? "切换浅色外观" : "切换深色外观");
    });
    const cur = root.getAttribute("data-palette") || "porcelain";
    document.querySelectorAll("[data-set-palette]").forEach((dot) => {
      dot.classList.toggle("active", dot.getAttribute("data-set-palette") === cur);
    });
  }

  /* Soft Ambient Studio Canvas (Subtle Pointer Glow + Slow Floating Nodes) */
  function initCanvas() {
    const canvas = document.getElementById("bg-canvas");
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    let w = 0, h = 0, dpr = 1;
    const ptr = { x: window.innerWidth * 0.65, y: window.innerHeight * 0.45, tx: window.innerWidth * 0.65, ty: window.innerHeight * 0.45 };
    const pts = [];

    function resize() {
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      w = window.innerWidth;
      h = window.innerHeight;
      canvas.width = Math.floor(w * dpr);
      canvas.height = Math.floor(h * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }
    resize();

    for (let i = 0; i < 18; i++) {
      pts.push({
        x: Math.random() * w,
        y: Math.random() * h,
        vx: (Math.random() - 0.5) * 0.2,
        vy: (Math.random() - 0.5) * 0.2,
        r: 1.2 + Math.random() * 1.3,
      });
    }

    window.addEventListener("resize", resize);
    window.addEventListener("pointermove", (e) => {
      ptr.tx = e.clientX;
      ptr.ty = e.clientY;
    }, { passive: true });

    let t = 0;
    function tick() {
      if (!document.hidden) {
        ctx.clearRect(0, 0, w, h);
        ptr.x += (ptr.tx - ptr.x) * 0.05;
        ptr.y += (ptr.ty - ptr.y) * 0.05;
        t += 0.01;

        const isDark = root.getAttribute("data-theme") === "dark";
        const rgb = getComputedStyle(root).getPropertyValue("--glow-rgb").trim() || "120, 130, 145";

        const g = ctx.createRadialGradient(ptr.x, ptr.y, 12, ptr.x, ptr.y, Math.max(w, h) * 0.38);
        g.addColorStop(0, `rgba(${rgb}, ${isDark ? 0.095 : 0.06})`);
        g.addColorStop(1, `rgba(${rgb}, 0)`);
        ctx.fillStyle = g;
        ctx.fillRect(0, 0, w, h);

        for (let i = 0; i < pts.length; i++) {
          const a = pts[i];
          a.x += a.vx;
          a.y += a.vy;
          if (a.x < 0 || a.x > w) a.vx *= -1;
          if (a.y < 0 || a.y > h) a.vy *= -1;

          for (let j = i + 1; j < pts.length; j++) {
            const b = pts[j];
            const dist = Math.hypot(b.x - a.x, b.y - a.y);
            if (dist < 180) {
              const alpha = (1 - dist / 180) * (isDark ? 0.1 : 0.065);
              ctx.strokeStyle = `rgba(${rgb}, ${alpha.toFixed(3)})`;
              ctx.lineWidth = 1;
              ctx.beginPath();
              ctx.moveTo(a.x, a.y);
              ctx.lineTo(b.x, b.y);
              ctx.stroke();

              if ((i + j) % 6 === 0 && dist < 145) {
                const p = (t + i * 0.21) % 1;
                ctx.fillStyle = `rgba(${rgb}, ${isDark ? 0.34 : 0.24})`;
                ctx.beginPath();
                ctx.arc(a.x + (b.x - a.x) * p, a.y + (b.y - a.y) * p, 1.7, 0, Math.PI * 2);
                ctx.fill();
              }
            }
          }

          ctx.fillStyle = `rgba(${rgb}, ${isDark ? 0.22 : 0.15})`;
          ctx.beginPath();
          ctx.arc(a.x, a.y, a.r, 0, Math.PI * 2);
          ctx.fill();
        }
      }
      requestAnimationFrame(tick);
    }
    requestAnimationFrame(tick);
  }

  document.addEventListener("DOMContentLoaded", () => {
    syncThemeUI();
    initCanvas();

    document.querySelectorAll("[data-toggle-theme]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
        root.setAttribute("data-theme", next);
        localStorage.setItem("oulink_site_theme", next);
        syncThemeUI();
      });
    });

    document.querySelectorAll("[data-set-palette]").forEach((dot) => {
      dot.addEventListener("click", () => {
        const p = dot.getAttribute("data-set-palette");
        root.setAttribute("data-palette", p);
        localStorage.setItem("oulink_site_palette", p);
        syncThemeUI();
      });
    });

    /* Stage Manager + On-Demand Detachable Multi-Window Engine */
    const stageWins = Array.from(document.querySelectorAll("#window-stage > .app-window"));
    const allWins = Array.from(document.querySelectorAll(".app-window"));
    const dockTabs = Array.from(document.querySelectorAll(".dock-tab[data-open-stage]"));
    const resetBtn = document.getElementById("reset-stage-btn");
    let topZ = 30;
    let activeStageId = "win-client";

    function updateResetVisibility() {
      const anyDetached = allWins.some((w) => w.classList.contains("free-floating") || w.classList.contains("is-expanded"));
      if (resetBtn) resetBtn.style.display = anyDetached ? "" : "none";
    }

    function elevateWindow(win) {
      if (!win) return;
      allWins.forEach((w) => w.classList.remove("focused"));
      topZ += 1;
      win.style.zIndex = String(topZ);
      win.classList.add("focused");
    }

    function syncDockActive(targetId) {
      dockTabs.forEach((tab) => {
        tab.classList.toggle("active", tab.getAttribute("data-open-stage") === targetId);
      });
    }

    function showStageWindow(winId, subtabId) {
      const target = document.getElementById(winId);
      if (!target) return;

      // Hide any other non-detached windows inside the right stage so the screen stays calm & airy!
      stageWins.forEach((w) => {
        if (w.id !== winId && !w.classList.contains("free-floating")) {
          w.classList.add("is-hidden");
          w.classList.remove("is-expanded");
        }
      });

      target.classList.remove("is-hidden");
      activeStageId = winId;
      elevateWindow(target);
      syncDockActive(winId);

      if (subtabId) {
        const subBtn = target.querySelector(`[data-subtab-btn="${subtabId}"]`);
        subBtn?.click();
      }
      updateResetVisibility();
    }

    function detachWindowToFree(win, offsetIdx = 0) {
      if (!win || window.innerWidth <= 1024) {
        win?.classList.toggle("is-expanded");
        updateResetVisibility();
        return;
      }
      const rect = win.getBoundingClientRect();
      win.classList.remove("is-expanded", "is-hidden");
      if (!win.classList.contains("free-floating")) {
        win.classList.add("free-floating");
        const left = Math.max(28, Math.min(window.innerWidth - 660, rect.left - 40 - offsetIdx * 24));
        const top = Math.max(62, Math.min(window.innerHeight - 540, rect.top + 16 + offsetIdx * 20));
        win.style.left = `${Math.round(left)}px`;
        win.style.top = `${Math.round(top)}px`;
      }
      elevateWindow(win);
      updateResetVisibility();
    }

    function resetAllWindowsToStage() {
      allWins.forEach((w) => {
        w.classList.remove("free-floating", "is-expanded");
        w.style.left = "";
        w.style.top = "";
        w.style.width = "";
        w.style.height = "";
      });
      document.getElementById("win-session")?.classList.add("is-hidden");
      showStageWindow(activeStageId || "win-client");
      updateResetVisibility();
    }

    resetBtn?.addEventListener("click", resetAllWindowsToStage);

    // Triggers on Left Pillar Cards, Top CTA, and Bottom Dock
    document.querySelectorAll("[data-open-stage]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.preventDefault();
        const winId = el.getAttribute("data-open-stage");
        const subtab = el.getAttribute("data-subtab");
        showStageWindow(winId, subtab);
      });
    });

    // Detach & Expand Buttons
    document.querySelectorAll("[data-detach-win]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.stopPropagation();
        const id = btn.getAttribute("data-detach-win");
        const win = document.getElementById(id);
        if (!win) return;
        if (win.classList.contains("free-floating")) {
          win.classList.remove("free-floating");
          win.style.left = "";
          win.style.top = "";
          showStageWindow(id);
        } else {
          detachWindowToFree(win, 1);
          // Automatically reveal client preview behind it on the right stage if another window was detached!
          if (id !== "win-client") {
            const clientWin = document.getElementById("win-client");
            if (clientWin && !clientWin.classList.contains("free-floating")) {
              clientWin.classList.remove("is-hidden");
            }
          }
          elevateWindow(win);
        }
        updateResetVisibility();
      });
    });

    document.querySelectorAll("[data-expand-win]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.stopPropagation();
        const win = document.getElementById(btn.getAttribute("data-expand-win"));
        if (!win) return;
        const expanded = win.classList.toggle("is-expanded");
        btn.textContent = expanded ? "⤡ 还原尺寸" : "⤢ 展开阅读";
        elevateWindow(win);
        updateResetVisibility();
      });
    });

    // Window Dots & Dragging
    allWins.forEach((win) => {
      win.addEventListener("pointerdown", () => elevateWindow(win));

      const bar = win.querySelector(".win-bar");
      const closeBtn = win.querySelector(".w-dot.close");
      const minBtn = win.querySelector(".w-dot.min");
      const maxBtn = win.querySelector(".w-dot.max");

      const closeOrRevert = (e) => {
        e.stopPropagation();
        win.classList.remove("is-expanded", "free-floating");
        win.style.left = "";
        win.style.top = "";
        if (win.id === "win-session") {
          win.classList.add("is-hidden");
        } else if (win.id === "win-client") {
          // Keep at least client window gentle on stage if nothing else open
          showStageWindow("win-client");
        } else {
          win.classList.add("is-hidden");
          const anyVisibleStage = stageWins.some((w) => !w.classList.contains("is-hidden"));
          if (!anyVisibleStage) showStageWindow("win-client");
        }
        updateResetVisibility();
      };

      closeBtn?.addEventListener("click", closeOrRevert);
      minBtn?.addEventListener("click", closeOrRevert);

      const toggleExpand = (e) => {
        e.stopPropagation();
        const exp = win.classList.toggle("is-expanded");
        const expBtn = win.querySelector("[data-expand-win]");
        if (expBtn) expBtn.textContent = exp ? "⤡ 还原尺寸" : "⤢ 展开阅读";
        elevateWindow(win);
        updateResetVisibility();
      };
      maxBtn?.addEventListener("click", toggleExpand);
      bar?.addEventListener("dblclick", toggleExpand);

      // Smooth pointer dragging (detaches window smoothly if dragged from stage!)
      bar?.addEventListener("pointerdown", (e) => {
        if (window.innerWidth <= 1024) return;
        if (e.target.closest("button, a")) return;
        if (win.classList.contains("is-expanded")) return;

        const startX = e.clientX;
        const startY = e.clientY;
        let dragging = false;
        let baseLeft = 0;
        let baseTop = 0;

        function onMove(ev) {
          const dx = ev.clientX - startX;
          const dy = ev.clientY - startY;
          if (!dragging && Math.hypot(dx, dy) < 5) return;

          if (!dragging) {
            dragging = true;
            const r = win.getBoundingClientRect();
            if (!win.classList.contains("free-floating") && !win.classList.contains("companion-win")) {
              win.classList.add("free-floating");
              if (win.id !== "win-client") {
                document.getElementById("win-client")?.classList.remove("is-hidden");
              }
            }
            baseLeft = r.left;
            baseTop = r.top;
            win.style.left = `${Math.round(baseLeft)}px`;
            win.style.top = `${Math.round(baseTop)}px`;
            win.classList.add("dragging");
            updateResetVisibility();
          }

          const nx = Math.min(window.innerWidth - 140, Math.max(-60, baseLeft + dx));
          const ny = Math.min(window.innerHeight - 100, Math.max(48, baseTop + dy));
          win.style.left = `${Math.round(nx)}px`;
          win.style.top = `${Math.round(ny)}px`;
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

    window.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        allWins.forEach((w) => {
          w.classList.remove("is-expanded");
          const expBtn = w.querySelector("[data-expand-win]");
          if (expBtn) expBtn.textContent = "⤢ 展开阅读";
        });
        updateResetVisibility();
      }
    });

    /* Scoped Sub-tabs Inside Windows */
    document.querySelectorAll("[data-tab-scope]").forEach((scope) => {
      const btns = scope.querySelectorAll("[data-subtab-btn]");
      const panes = scope.querySelectorAll("[data-subtab-pane]");
      btns.forEach((btn) => {
        btn.addEventListener("click", () => {
          const targetId = btn.getAttribute("data-subtab-btn");
          btns.forEach((b) => b.classList.toggle("active", b === btn));
          panes.forEach((p) => p.classList.toggle("active", p.id === targetId));
        });
      });
    });

    /* Interactive Client Simulator */
    const copyIdBtn = document.getElementById("sim-copy-id");
    copyIdBtn?.addEventListener("click", () => {
      navigator.clipboard?.writeText("102 480 916").catch(() => {});
      copyIdBtn.textContent = "已复制";
      copyIdBtn.classList.add("ok");
      setTimeout(() => {
        copyIdBtn.textContent = "复制";
        copyIdBtn.classList.remove("ok");
      }, 1300);
    });

    const refreshBtn = document.getElementById("sim-refresh-code");
    const codeVal = document.getElementById("sim-code-val");
    refreshBtn?.addEventListener("click", () => {
      const pool = "abcdefghjkmnpqrstuvwxyz23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
      let s = "";
      for (let i = 0; i < 6; i++) s += pool[Math.floor(Math.random() * pool.length)];
      if (codeVal) codeVal.textContent = s;
    });

    document.querySelectorAll("[data-conn-mode]").forEach((b) => {
      b.addEventListener("click", () => {
        document.querySelectorAll("[data-conn-mode]").forEach((x) => x.classList.remove("active"));
        b.classList.add("active");
      });
    });

    const dHandle = document.getElementById("drawer-handle");
    const dPanel = document.getElementById("drawer-panel");
    dHandle?.addEventListener("click", () => {
      const open = dPanel?.classList.toggle("open");
      dHandle.textContent = open ? "收起 ›" : "‹ 快捷";
    });

    const remoteInput = document.getElementById("sim-remote-id");
    let peerName = "测试主机-Win";
    document.querySelectorAll("[data-fill-peer]").forEach((el) => {
      el.addEventListener("click", () => {
        const pid = el.getAttribute("data-fill-peer");
        peerName = el.getAttribute("data-peer-name") || pid;
        if (remoteInput && pid) remoteInput.value = pid;
      });
    });

    const sessWin = document.getElementById("win-session");
    document.getElementById("sim-connect-btn")?.addEventListener("click", () => {
      if (!sessWin) return;
      const lbl = document.getElementById("sess-peer-label");
      if (lbl) lbl.textContent = `${peerName} (${remoteInput ? remoteInput.value : "315 704 289"})`;
      sessWin.classList.remove("is-hidden");
      elevateWindow(sessWin);
      updateResetVisibility();
    });
    document.getElementById("close-sess-btn")?.addEventListener("click", () => {
      sessWin?.classList.add("is-hidden");
      updateResetVisibility();
    });

    /* Live Proxy / TUN Route Toggle */
    let sysOn = false, tunOn = false;
    const btnSys = document.getElementById("sw-sys-proxy");
    const btnTun = document.getElementById("sw-tun-mode");
    const laneNormal = document.getElementById("lane-normal");
    const txtNormal = document.getElementById("lane-normal-txt");
    const txtOu = document.getElementById("lane-oulink-txt");

    function renderRoute() {
      btnSys?.classList.toggle("on", sysOn);
      btnTun?.classList.toggle("on", tunOn);
      const s1 = btnSys?.querySelector(".sw-txt");
      const s2 = btnTun?.querySelector(".sw-txt");
      if (s1) s1.textContent = sysOn ? "开" : "关";
      if (s2) s2.textContent = tunOn ? "开" : "关";

      const changed = sysOn || tunOn;
      laneNormal?.classList.toggle("rerouted", changed);
      if (txtNormal) {
        txtNormal.textContent = tunOn
          ? "已改走虚拟网卡 utun0 (198.18.0.1)"
          : sysOn
          ? "已改走系统代理 127.0.0.1:7890"
          : "走默认路由 en0 (192.168.1.108)";
      }
      if (txtOu) {
        txtOu.textContent = changed
          ? "仍锁定物理网卡 en0 · 绕过隧道不掉线"
          : "锁定物理接口 en0 · 会话保持在线";
      }
    }
    btnSys?.addEventListener("click", () => { sysOn = !sysOn; renderRoute(); });
    btnTun?.addEventListener("click", () => { tunOn = !tunOn; renderRoute(); });

    let sec = 728;
    const upEl = document.getElementById("live-uptime");
    const rttEl = document.getElementById("sess-rtt");
    setInterval(() => {
      sec += 1;
      if (upEl) {
        const m = String(Math.floor(sec / 60)).padStart(2, "0");
        const s = String(sec % 60).padStart(2, "0");
        upEl.textContent = `00:${m}:${s}`;
      }
      if (rttEl) rttEl.textContent = `${15 + (sec % 4)} ms`;
    }, 1000);

    /* YUV 4:4:4 Split Slider */
    const slider = document.getElementById("chroma-slider");
    const crisp = document.getElementById("chroma-crisp");
    const line = document.getElementById("chroma-line");
    slider?.addEventListener("input", () => {
      const v = Number(slider.value);
      if (crisp) crisp.style.clipPath = `inset(0 0 0 ${v}%)`;
      if (line) line.style.left = `${v}%`;
    });

    /* OS Detection & Filter */
    const ua = navigator.userAgent.toLowerCase();
    let osKey = "";
    if (ua.includes("mac")) osKey = "mac";
    else if (ua.includes("win")) osKey = "win";
    else if (ua.includes("android")) osKey = "android";

    if (osKey) {
      const firstRow = document.querySelector(`.dl-item[data-os="${osKey}"]`);
      if (firstRow) {
        firstRow.classList.add("recommended");
        const slot = firstRow.querySelector(".rec-slot");
        if (slot) slot.innerHTML = '<span class="rec-badge">当前系统推荐</span>';
      }
    }

    document.querySelectorAll("[data-dl-filter]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const f = btn.getAttribute("data-dl-filter");
        document.querySelectorAll("[data-dl-filter]").forEach((b) => b.classList.toggle("active", b === btn));
        document.querySelectorAll(".dl-item").forEach((row) => {
          row.style.display = f === "all" || row.getAttribute("data-os") === f ? "" : "none";
        });
      });
    });

    /* Copy Code Buttons */
    document.querySelectorAll("[data-copy-id]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const pre = document.getElementById(btn.getAttribute("data-copy-id"));
        if (!pre) return;
        navigator.clipboard?.writeText(pre.textContent || "").catch(() => {});
        const old = btn.textContent;
        btn.textContent = "已复制";
        setTimeout(() => { btn.textContent = old; }, 1300);
      });
    });

    /* Entry Route & Hash Handling (/ , /help/ , /privacy/) */
    const entryWin = document.body.getAttribute("data-entry-window");
    const entrySub = document.body.getAttribute("data-entry-subtab");
    const hash = (window.location.hash || "").replace(/^#/, "");

    if (entryWin) {
      let targetSub = entrySub || "";
      if (entryWin === "win-help" && hash) {
        const map = {
          "quick-start": "help-connect",
          "proxy-immune": "help-proxy",
          "high-bitrate": "help-bitrate",
          "mac-permissions": "help-mac",
          "mobile-shortcuts": "help-mobile",
        };
        if (map[hash]) targetSub = map[hash];
      }
      showStageWindow(entryWin, targetSub);
    } else if (hash) {
      if (hash === "downloads") showStageWindow("win-download");
      else if (hash === "self-host") showStageWindow("win-deploy", "dep-docker");
      else if (hash === "help") showStageWindow("win-help");
      else if (hash === "privacy") showStageWindow("win-deploy", "dep-privacy");
    }
  });
})();
