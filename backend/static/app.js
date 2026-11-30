const state = {
  characters: [],
  activeGuid: null,
  activeView: "overview",
  lastOverview: null,
};

const CAT_LABELS = {
  quest: "任务奖励",
  ah: "拍卖行",
  loot: "怪物拾取",
  vendor: "商人买卖",
  repair: "修理装备",
  mount: "坐骑/骑术",
  trainer: "技能训练",
  mail: "邮箱",
  taxi: "飞行点",
  other: "其他",
};

const STACK_COLORS = ["#d7a645", "#2b8a9c", "#8c6d46", "#5c6bc0", "#4ade80", "#94a3b8"];

async function apiGet(path) {
  const res = await fetch(path);
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

function fmtDate(iso) {
  if (!iso) return "";
  return iso.slice(0, 10);
}

function renderBarSVG(container, items, valueKey, labelKey, unit) {
  if (!items.length) {
    container.innerHTML = `<div class="muted">暂无数据</div>`;
    return;
  }
  const w = Math.max(520, items.length * 16);
  const h = 210;
  const padL = 36, padB = 26, padT = 16, padR = 12;
  const plotW = w - padL - padR;
  const plotH = h - padT - padB;
  const maxVal = Math.max(...items.map((d) => d[valueKey]), 1);
  const barW = Math.max(4, plotW / items.length - 3);

  const bars = items
    .map((d, i) => {
      const val = d[valueKey];
      const bh = Math.max(2, (val / maxVal) * plotH);
      const x = padL + i * (plotW / items.length);
      const y = padT + plotH - bh;
      const highlight = d[labelKey] === 40 || d[labelKey] === 60;
      const fill = highlight ? "#f2cf7e" : "url(#goldGrad)";
      const tip = `Lv.${d[labelKey]} · ${val}${unit}${d.zone ? ` · ${d.zone}` : ""}`;
      return `<rect x="${x.toFixed(1)}" y="${y.toFixed(1)}" width="${barW.toFixed(1)}" height="${bh.toFixed(1)}" rx="2" fill="${fill}"><title>${tip}</title></rect>`;
    })
    .join("");

  const xTicks = items
    .filter((_, i) => i === 0 || i === items.length - 1 || items[i][labelKey] % 10 === 0)
    .map((d) => {
      const idx = items.indexOf(d);
      const x = padL + idx * (plotW / items.length) + barW / 2;
      return `<text x="${x.toFixed(1)}" y="${h - 6}" fill="#94a3b8" font-size="11" text-anchor="middle">Lv.${d[labelKey]}</text>`;
    })
    .join("");

  container.innerHTML = `
    <svg class="chart-svg" viewBox="0 0 ${w} ${h}" preserveAspectRatio="none">
      <defs>
        <linearGradient id="goldGrad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="#e3b659"/>
          <stop offset="100%" stop-color="#7c5718"/>
        </linearGradient>
      </defs>
      <line x1="${padL}" y1="${padT + plotH}" x2="${w - padR}" y2="${padT + plotH}" stroke="rgba(255,255,255,0.12)"/>
      <text x="6" y="${padT + 8}" fill="#94a3b8" font-size="10">${maxVal}${unit}</text>
      <text x="6" y="${padT + plotH}" fill="#94a3b8" font-size="10">0</text>
      ${bars}
      ${xTicks}
    </svg>`;
}

async function loadOverview() {
  const q = encodeURIComponent(state.activeGuid);
  const data = await apiGet(`/api/overview?character=${q}`);
  state.lastOverview = data;
  const k = data.kpis;
  const c = data.character;
  const prof = data.adventurer_profile || { title: "艾泽拉斯行者", traits: [] };

  document.getElementById("charMeta").textContent =
    `Lv.${c.current_level} ${c.race || ""} ${c.class_name || ""} · ${c.realm}`;

  document.getElementById("archetypeTitle").textContent = `${c.name} · ${prof.title}`;
  document.getElementById("archetypeTraits").innerHTML = (prof.traits || [])
    .map((t) => `<span class="trait-chip"><strong>${t.tag}</strong> · ${t.desc}</span>`)
    .join("");

  document.getElementById("kpiGrid").innerHTML = `
    <div class="kpi-card"><div class="kpi-label">总冒险时长</div><div class="kpi-value">${k.total_played_hours} h</div><div class="kpi-sub">当前等级 Lv.${c.current_level}</div></div>
    <div class="kpi-card"><div class="kpi-label">已完成任务</div><div class="kpi-value">${k.quest_count}</div><div class="kpi-sub">累计击杀 ${k.total_kills} 怪</div></div>
    <div class="kpi-card"><div class="kpi-label">踏足地图</div><div class="kpi-value">${k.unique_zones}</div><div class="kpi-sub">累计阵亡 ${k.total_deaths} 次</div></div>
    <div class="kpi-card"><div class="kpi-label">当前金币资产</div><div class="kpi-value">${k.gold_balance} g</div><div class="kpi-sub">版本：${c.game_flavor}</div></div>
  `;

  renderBarSVG(document.getElementById("levelChart"), data.level_curve, "hours", "level", "h");

  document.getElementById("milestoneTimeline").innerHTML = data.recent_milestones.length
    ? data.recent_milestones
        .map(
          (m) => `
        <div class="tl-item">
          <div class="tl-title">[Lv.${m.level}] ${m.title}</div>
          <div class="tl-meta">${fmtDate(m.occurred_at)} · ${m.zone_name || "艾泽拉斯"}</div>
        </div>`
        )
        .join("")
    : `<div class="muted">在游戏里使用 /ft note 记录你的第一条旅途随笔吧！</div>`;

  const maxZoneSec = Math.max(...data.top_zones.map((z) => z.seconds), 1);
  document.getElementById("topZonesBars").innerHTML = data.top_zones
    .slice(0, 6)
    .map(
      (z) => `
      <div class="bar-row">
        <span>${z.zone_name}</span>
        <div class="bar-track"><div class="bar-fill" style="width:${((z.seconds / maxZoneSec) * 100).toFixed(1)}%"></div></div>
        <span class="num">${z.hours}h</span>
      </div>`
    )
    .join("");

  const nem = data.top_nemesis;
  const comp = data.top_companion;
  const fl = data.flight_summary || { total_flights: 0, total_flight_minutes: 0, top_route: null };
  document.getElementById("funProfile").innerHTML = `
    <div class="fun-card">
      <div class="fun-title">⚔ 最大宿敌</div>
      <div class="fun-main">${nem ? `${nem.killer_name}（击杀你 ${nem.deaths_caused} 次）` : "尚未阵亡，无伤战神！"}</div>
      <div class="fun-sub">${nem ? (nem.revenge_kills > 0 ? `已反杀 ${nem.revenge_kills} 次成功复仇！` : "尚未成功反杀，君子报仇十年不晚") : ""}</div>
    </div>
    <div class="fun-card">
      <div class="fun-title">★ 黄金搭档 · 航旅记录</div>
      <div class="fun-main">${comp ? `${comp.name}（同行 ${comp.hours}h）` : "暂无组队同行记录"}</div>
      <div class="fun-sub">${fl.total_flights > 0 ? `累计坐鸟 ${fl.total_flights} 次（空中 ${fl.total_flight_minutes} 分钟）${fl.top_route ? ` · 常飞 ${fl.top_route}` : ""}` : "乘坐飞行点后将自动记录航线与空中时长"}</div>
    </div>
  `;
}

async function loadJourney() {
  const q = encodeURIComponent(state.activeGuid);
  const lo = document.getElementById("fromLevel").value || 30;
  const hi = document.getElementById("toLevel").value || 40;
  const data = await apiGet(`/api/journey?character=${q}&from_level=${lo}&to_level=${hi}`);
  const s = data.summary;

  document.getElementById("journeySummary").innerHTML = `
    <div class="slice-pill"><div class="k">阶段耗时</div><div class="v">${s.total_hours} h</div></div>
    <div class="slice-pill"><div class="k">跨越天数</div><div class="v">${s.calendar_span_days} 天</div></div>
    <div class="slice-pill"><div class="k">完成任务</div><div class="v">${s.quests_completed}</div></div>
    <div class="slice-pill"><div class="k">净赚 / 支出</div><div class="v">+${s.total_gold_earned}g / -${s.total_gold_spent}g</div></div>
  `;

  document.getElementById("journeyZones").innerHTML = data.top_zones.length
    ? `
      <div class="stacked-bar">
        ${data.top_zones
          .map(
            (z, i) =>
              `<div style="width:${z.share_pct}%;background:${STACK_COLORS[i % STACK_COLORS.length]}" title="${z.zone_name} ${z.share_pct}%"></div>`
          )
          .join("")}
      </div>
      <div class="stacked-legend">
        ${data.top_zones
          .map(
            (z, i) =>
              `<span><i style="display:inline-block;width:9px;height:9px;border-radius:2px;background:${STACK_COLORS[i % STACK_COLORS.length]};margin-right:5px"></i>${z.zone_name} ${z.share_pct}% (${z.hours}h)</span>`
          )
          .join("")}
      </div>`
    : `<div class="muted">该等级段暂无地图足迹记录。</div>`;

  document.getElementById("journeyTable").innerHTML = `
    <table>
      <thead><tr><th>等级</th><th>达成日期</th><th>本级耗时</th><th>升级地图</th><th>临门一脚</th></tr></thead>
      <tbody>
        ${data.levels
          .map(
            (lv) =>
              `<tr><td><strong>Lv.${lv.level}</strong></td><td>${fmtDate(lv.reached_at)}</td><td class="num">${lv.hours} h</td><td>${lv.zone}</td><td>${lv.trigger}</td></tr>`
          )
          .join("")}
      </tbody>
    </table>`;
}

async function loadZones() {
  const q = encodeURIComponent(state.activeGuid);
  const [data, flights] = await Promise.all([
    apiGet(`/api/zones?character=${q}`),
    apiGet(`/api/flights?character=${q}`),
  ]);

  const fs = flights.summary || { total_flights: 0, total_flight_minutes: 0, total_cost_gold: 0, longest_flight: null };
  document.getElementById("flightSummaryPills").innerHTML = `
    <div class="slice-pill"><div class="k">累计飞行次数</div><div class="v">${fs.total_flights} 次</div></div>
    <div class="slice-pill"><div class="k">累计空中时长</div><div class="v">${fs.total_flight_minutes} 分钟</div></div>
    <div class="slice-pill"><div class="k">累计机票花费</div><div class="v">${fs.total_cost_gold} g</div></div>
    <div class="slice-pill"><div class="k">最长单次航程</div><div class="v">${fs.longest_flight ? `${Math.round(fs.longest_flight.duration_sec / 60)}m` : "--"}</div></div>
  `;

  document.getElementById("flightRoutesTable").innerHTML = (flights.top_routes || []).length
    ? `<table>
        <thead><tr><th>黄金航线（起点 → 终点）</th><th>飞行次数</th><th>累计空中时长</th><th>累计车费</th></tr></thead>
        <tbody>
          ${flights.top_routes
            .map(
              (r) =>
                `<tr><td><strong>${r.route}</strong></td><td class="num">${r.trips} 次</td><td class="num">${r.total_minutes} 分钟</td><td class="num">${r.total_cost_gold} g</td></tr>`
            )
            .join("")}
        </tbody>
      </table>`
    : `<div class="muted">尚无鸟点飞行记录，在游戏里坐一次狮鹫 / 双足飞龙即可自动记录起终点与时长。</div>`;

  document.getElementById("zonesTable").innerHTML = `
    <table>
      <thead><tr><th>地图区域</th><th>累计停留</th><th>活跃等级段</th><th>首次踏足</th><th>完成任务</th><th>阵亡次数</th></tr></thead>
      <tbody>
        ${data.zones
          .map(
            (z) =>
              `<tr><td><strong>${z.zone_name}</strong></td><td class="num">${z.hours} h</td><td>${z.level_band}</td><td>${fmtDate(z.first_visited)}</td><td class="num">${z.quests}</td><td class="num">${z.deaths}</td></tr>`
          )
          .join("")}
      </tbody>
    </table>`;
}

async function loadNemesis() {
  const q = encodeURIComponent(state.activeGuid);
  const data = await apiGet(`/api/nemesis?character=${q}`);

  document.getElementById("nemesisList").innerHTML = data.nemesis.length
    ? `<table>
        <thead><tr><th>宿敌名称</th><th>杀你次数</th><th>出没区域</th><th>复仇状态</th></tr></thead>
        <tbody>
          ${data.nemesis
            .map(
              (n) =>
                `<tr><td><strong>${n.killer_name}</strong></td><td class="num">${n.deaths_caused}</td><td>${n.zones}</td><td>${n.avenged ? `<span class="tag-ok">已反杀 ${n.revenge_kills} 次</span>` : `<span class="tag-warn">未复仇</span>`}</td></tr>`
            )
            .join("")}
        </tbody>
      </table>`
    : `<div class="muted">暂无阵亡记录。</div>`;

  document.getElementById("companionsList").innerHTML = data.companions.length
    ? `<table>
        <thead><tr><th>队友</th><th>职业</th><th>并肩时长</th></tr></thead>
        <tbody>
          ${data.companions
            .map((c) => `<tr><td><strong>${c.name}</strong></td><td>${c.class_name}</td><td class="num">${c.hours} h</td></tr>`)
            .join("")}
        </tbody>
      </table>`
    : `<div class="muted">暂无组队同行记录。</div>`;

  document.getElementById("huntedList").innerHTML = `
    <table>
      <thead><tr><th>怪物</th><th>类型</th><th>击杀数</th></tr></thead>
      <tbody>
        ${data.top_hunted
          .slice(0, 8)
          .map((m) => `<tr><td>${m.npc_name}</td><td>${m.npc_rank}</td><td class="num">${m.total_kills}</td></tr>`)
          .join("")}
      </tbody>
    </table>`;
}

async function loadGold() {
  const q = encodeURIComponent(state.activeGuid);
  const data = await apiGet(`/api/gold?character=${q}`);
  document.getElementById("richestDayBadge").textContent = data.richest_day
    ? `最赚钱一天：${data.richest_day.day} (+${data.richest_day.net_gold}g)`
    : "";

  document.getElementById("goldCategoryTable").innerHTML = `
    <table>
      <thead><tr><th>收支分类</th><th>累计收入</th><th>累计支出</th><th>笔数</th></tr></thead>
      <tbody>
        ${data.by_category
          .map(
            (r) =>
              `<tr><td>${CAT_LABELS[r.category] || r.category}</td><td class="num tag-ok">+${r.income_gold}g</td><td class="num tag-warn">-${r.expense_gold}g</td><td class="num">${r.tx_count}</td></tr>`
          )
          .join("")}
      </tbody>
    </table>`;

  document.getElementById("biggestExpenseTable").innerHTML = `
    <table>
      <thead><tr><th>等级</th><th>分类</th><th>地点</th><th>花费</th></tr></thead>
      <tbody>
        ${data.biggest_expenses
          .map(
            (e) =>
              `<tr><td>Lv.${e.level}</td><td>${CAT_LABELS[e.category] || e.category}</td><td>${e.zone}</td><td class="num tag-warn">-${e.spent_gold}g</td></tr>`
          )
          .join("")}
      </tbody>
    </table>`;

  renderBarSVG(document.getElementById("goldChart"), data.net_worth_by_level, "balance_gold", "level", "g");
}

function renderMcpGuide() {
  const cfg = {
    mcpServers: {
      "azeroth-chronicle": {
        command: "/path/to/azeroth-chronicle/backend/.venv/bin/azeroth-mcp",
        args: [],
        env: {
          AZEROTH_CHRONICLE_DB: "~/.azeroth-chronicle/chronicle.db",
        },
      },
    },
  };
  document.getElementById("mcpSnippet").textContent = JSON.stringify(cfg, null, 2);
}

async function loadLegacy() {
  const q = encodeURIComponent(state.activeGuid);
  const data = await apiGet(`/api/legacy?character=${q}`);
  const s = data.summary || {
    total_challenges: 0,
    completed_challenges: 0,
    explore_total: 0,
    explore_completed: 0,
    family_characters: 0,
  };

  document.getElementById("legacyKpis").innerHTML = `
    <div class="kpi-card"><div class="kpi-label">已点亮传承挑战</div><div class="kpi-value">${s.completed_challenges}${s.total_challenges ? ` / ${s.total_challenges}` : ""}</div><div class="kpi-sub">全战网跨角色汇总</div></div>
    <div class="kpi-card"><div class="kpi-label">全图探索制霸</div><div class="kpi-value">${s.explore_completed}${s.explore_total ? ` / ${s.explore_total}` : ""}</div><div class="kpi-sub">地图探索类传承</div></div>
    <div class="kpi-card"><div class="kpi-label">家族参战角色</div><div class="kpi-value">${s.family_characters}</div><div class="kpi-sub">已入库本地 SQLite</div></div>
    <div class="kpi-card"><div class="kpi-label">待冲刺高进度项</div><div class="kpi-value">${(data.near_complete || []).filter((x) => x.pct >= 50).length}</div><div class="kpi-sub">完成度 ≥ 50% 顺路拿点</div></div>
  `;

  document.getElementById("legacyFamilyList").innerHTML = (data.family_contributions || []).length
    ? data.family_contributions
        .map(
          (f) => `
      <div class="fun-card">
        <div class="fun-title">★ 贡献 ${f.unlocked_count} 项传承印记</div>
        <div class="fun-main">${f.char_name} · Lv.${f.current_level} ${f.class_name || ""}</div>
        <div class="fun-sub">已点亮：${f.items.slice(0, 6).join(" · ")}${f.items.length > 6 ? " 等" : ""}</div>
      </div>`
        )
        .join("")
    : `<div class="muted">暂无角色传承解锁记录。进入无限服加载 v0.4.0 并下线同步后，将自动汇聚全战网家族贡献。</div>`;

  document.getElementById("legacyNearList").innerHTML = (data.near_complete || []).length
    ? data.near_complete
        .slice(0, 8)
        .map((c) => {
          const miss = (c.missing || []).length ? ` · 尚缺：${c.missing.slice(0, 3).join("、")}` : "";
          return `
        <div>
          <div style="display:flex;justify-content:space-between;font-size:13px;margin-bottom:4px;">
            <span><strong>${c.name}</strong> <span class="muted">(${c.cat_name}${miss})</span></span>
            <span class="num" style="color:var(--gold-bright)">${c.cur_val}/${c.max_val} (${c.pct}%)</span>
          </div>
          <div class="bar-track"><div class="bar-fill" style="width:${c.pct}%"></div></div>
        </div>`;
        })
        .join("")
    : `<div class="muted">游戏内加载 v0.4.0 并完成一次下线同步后，这里将自动按完成度列出最容易拿点的传承挑战。</div>`;

  document.getElementById("legacyUnlocksTable").innerHTML = (data.unlock_history || []).length
    ? `<table>
        <thead><tr><th>传承挑战</th><th>分类</th><th>解锁角色</th><th>达成等级</th><th>达成地点</th><th>日期</th></tr></thead>
        <tbody>
          ${data.unlock_history
            .map(
              (u) =>
                `<tr><td><strong>${u.name}</strong></td><td>${u.cat_name}</td><td>${u.char_name} (${u.class_name || ""})</td><td>Lv.${u.level}</td><td>${u.zone_name}${u.subzone_name ? ` · ${u.subzone_name}` : ""}</td><td>${fmtDate(u.unlocked_at)}</td></tr>`
            )
            .join("")}
        </tbody>
      </table>`
    : `<div class="muted">尚无传承点亮时间轴记录。</div>`;
}

async function refreshActiveView() {
  if (!state.activeGuid) return;
  if (state.activeView === "overview") await loadOverview();
  else if (state.activeView === "legacy") await loadLegacy();
  else if (state.activeView === "chronicle") await loadJourney();
  else if (state.activeView === "zones") await loadZones();
  else if (state.activeView === "nemesis") await loadNemesis();
  else if (state.activeView === "gold") await loadGold();
  else if (state.activeView === "mcp") renderMcpGuide();
}

async function bootstrap() {
  renderMcpGuide();
  const chars = await apiGet("/api/characters");
  state.characters = chars;

  const emptyEl = document.getElementById("emptyState");
  const views = document.querySelectorAll(".view");

  if (!chars.length) {
    emptyEl.classList.remove("hidden");
    views.forEach((v) => v.classList.remove("active"));
    document.getElementById("charMeta").textContent = "暂无角色数据";
    return;
  }

  emptyEl.classList.add("hidden");
  const sel = document.getElementById("charSelect");
  sel.innerHTML = chars
    .map((c) => `<option value="${c.char_guid}">${c.name} · Lv.${c.current_level} ${c.class_name || ""}</option>`)
    .join("");
  state.activeGuid = chars[0].char_guid;

  views.forEach((v) => v.classList.toggle("active", v.id === `view-${state.activeView}`));
  await refreshActiveView();
}

document.querySelectorAll(".nav-item").forEach((btn) => {
  btn.addEventListener("click", async () => {
    state.activeView = btn.dataset.view;
    document.querySelectorAll(".nav-item").forEach((b) => b.classList.toggle("active", b === btn));
    if (state.activeGuid || state.activeView === "mcp") {
      document.getElementById("emptyState").classList.add("hidden");
      document.querySelectorAll(".view").forEach((v) => v.classList.toggle("active", v.id === `view-${state.activeView}`));
      await refreshActiveView();
    }
  });
});

document.getElementById("charSelect").addEventListener("change", async (e) => {
  state.activeGuid = e.target.value;
  await refreshActiveView();
});

document.getElementById("queryJourneyBtn").addEventListener("click", () => loadJourney());

document.getElementById("seedDemoBtn").addEventListener("click", async () => {
  await fetch("/api/seed-demo", { method: "POST" });
  state.activeView = "overview";
  await bootstrap();
});

function exportChroniclePoster() {
  const data = state.lastOverview;
  if (!data) return;
  const c = data.character;
  const k = data.kpis;
  const prof = data.adventurer_profile || { title: "艾泽拉斯行者", traits: [] };

  const W = 1080, H = 1440;
  const canvas = document.createElement("canvas");
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext("2d");

  // Background gradient
  const bg = ctx.createLinearGradient(0, 0, 0, H);
  bg.addColorStop(0, "#1c1712");
  bg.addColorStop(0.45, "#10131b");
  bg.addColorStop(1, "#0a0c12");
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, W, H);

  // Outer gold border
  ctx.strokeStyle = "#c89b3c";
  ctx.lineWidth = 4;
  ctx.strokeRect(32, 32, W - 64, H - 64);
  ctx.strokeStyle = "rgba(242, 207, 126, 0.35)";
  ctx.lineWidth = 1.5;
  ctx.strokeRect(46, 46, W - 92, H - 92);

  // Header
  ctx.fillStyle = "#f2cf7e";
  ctx.font = "700 28px 'PingFang SC', sans-serif";
  ctx.fillText("FOREVERTALE · 无限物语旅行手账", 84, 118);

  ctx.fillStyle = "#ffffff";
  ctx.font = "800 58px 'PingFang SC', sans-serif";
  ctx.fillText(c.name, 84, 198);

  ctx.fillStyle = "#d7c39a";
  ctx.font = "600 26px 'PingFang SC', sans-serif";
  ctx.fillText(`Lv.${c.current_level} ${c.race || ""} ${c.class_name || ""} · ${c.realm || "无限服"}`, 84, 244);

  const leg = data.legacy_summary || { completed: 0, total: 0 };
  ctx.fillStyle = "#f2cf7e";
  ctx.font = "700 24px 'PingFang SC', sans-serif";
  ctx.fillText(
    `专属冒险画像：${prof.title}${leg.completed > 0 ? `  ·  传承印记 ${leg.completed}${leg.total ? `/${leg.total}` : ""} 项` : ""}`,
    84,
    294
  );

  // Divider
  ctx.strokeStyle = "rgba(200, 155, 60, 0.45)";
  ctx.beginPath(); ctx.moveTo(84, 328); ctx.lineTo(W - 84, 328); ctx.stroke();

  // 4 KPI Cards
  const kpis = [
    ["总冒险时长", `${k.total_played_hours} h`],
    ["已完成任务", `${k.quest_count}`],
    ["踏足地图", `${k.unique_zones}`],
    ["当前资产", `${k.gold_balance} g`],
  ];
  kpis.forEach(([label, val], idx) => {
    const x = 84 + idx * 234;
    const y = 364;
    ctx.fillStyle = "#161b26";
    ctx.fillRect(x, y, 214, 124);
    ctx.strokeStyle = "rgba(200, 155, 60, 0.4)";
    ctx.lineWidth = 1.5;
    ctx.strokeRect(x, y, 214, 124);
    ctx.fillStyle = "#94a3b8";
    ctx.font = "500 20px 'PingFang SC', sans-serif";
    ctx.fillText(label, x + 20, y + 42);
    ctx.fillStyle = "#f2cf7e";
    ctx.font = "800 38px 'PingFang SC', sans-serif";
    ctx.fillText(val, x + 20, y + 96);
  });

  // Top Zones section
  ctx.fillStyle = "#f2cf7e";
  ctx.font = "700 28px 'PingFang SC', sans-serif";
  ctx.fillText("艾泽拉斯足迹 TOP 5", 84, 560);
  const topZ = (data.top_zones || []).slice(0, 5);
  const maxSec = Math.max(...topZ.map((z) => z.seconds), 1);
  topZ.forEach((z, i) => {
    const y = 602 + i * 62;
    ctx.fillStyle = "#e5e7eb";
    ctx.font = "600 22px 'PingFang SC', sans-serif";
    ctx.fillText(z.zone_name, 84, y + 26);
    ctx.fillStyle = "#1d2433";
    ctx.fillRect(300, y + 6, 560, 24);
    const barGrad = ctx.createLinearGradient(300, 0, 860, 0);
    barGrad.addColorStop(0, "#b88428");
    barGrad.addColorStop(1, "#f2cf7e");
    ctx.fillStyle = barGrad;
    ctx.fillRect(300, y + 6, Math.max(12, (z.seconds / maxSec) * 560), 24);
    ctx.fillStyle = "#f2cf7e";
    ctx.fillText(`${z.hours} h`, 884, y + 26);
  });

  // Nemesis & Companion highlight
  const nem = data.top_nemesis;
  const comp = data.top_companion;
  ctx.fillStyle = "#161b26";
  ctx.fillRect(84, 940, 444, 150);
  ctx.strokeStyle = "rgba(200, 155, 60, 0.4)";
  ctx.strokeRect(84, 940, 444, 150);
  ctx.fillStyle = "#c89b3c";
  ctx.font = "700 20px 'PingFang SC', sans-serif";
  ctx.fillText("最大宿敌", 110, 984);
  ctx.fillStyle = "#ffffff";
  ctx.font = "700 26px 'PingFang SC', sans-serif";
  ctx.fillText(nem ? `${nem.killer_name} (${nem.deaths_caused}次)` : "无伤战神", 110, 1028);
  ctx.fillStyle = "#94a3b8";
  ctx.font = "500 19px 'PingFang SC', sans-serif";
  ctx.fillText(nem ? (nem.revenge_kills > 0 ? `已反杀 ${nem.revenge_kills} 次成功雪耻` : "君子报仇，十年不晚") : "尚未阵亡", 110, 1064);

  ctx.fillStyle = "#161b26";
  ctx.fillRect(552, 940, 444, 150);
  ctx.strokeRect(552, 940, 444, 150);
  ctx.fillStyle = "#c89b3c";
  ctx.font = "700 20px 'PingFang SC', sans-serif";
  ctx.fillText("黄金搭档", 578, 984);
  ctx.fillStyle = "#ffffff";
  ctx.font = "700 26px 'PingFang SC', sans-serif";
  ctx.fillText(comp ? comp.name : "独行游侠", 578, 1028);
  ctx.fillStyle = "#94a3b8";
  ctx.font = "500 19px 'PingFang SC', sans-serif";
  ctx.fillText(comp ? `并肩冒险 ${comp.hours} 小时` : "组队后自动记录同行战友", 578, 1064);

  // Recent Milestones
  ctx.fillStyle = "#f2cf7e";
  ctx.font = "700 26px 'PingFang SC', sans-serif";
  ctx.fillText("成长里程碑节选", 84, 1152);
  (data.recent_milestones || []).slice(0, 4).forEach((m, i) => {
    const y = 1196 + i * 44;
    ctx.fillStyle = "#d5cbb8";
    ctx.font = "500 21px 'PingFang SC', sans-serif";
    ctx.fillText(`• [Lv.${m.level}] ${m.title}`.slice(0, 44), 92, y);
  });

  // Footer
  ctx.fillStyle = "#64748b";
  ctx.font = "500 18px 'PingFang SC', sans-serif";
  ctx.fillText("Generated locally by ForeverTale (无限物语) · 100% Local-First WoW Forever Travel Journal", 84, H - 64);

  const link = document.createElement("a");
  link.download = `ForeverTale-${c.name}-Lv${c.current_level}.png`;
  link.href = canvas.toDataURL("image/png");
  link.click();
}

async function exportTravelJournalMarkdown() {
  if (!state.activeGuid) return;
  const q = encodeURIComponent(state.activeGuid);
  const res = await apiGet(`/api/travel-report?character=${q}`);
  const blob = new Blob([res.markdown || ""], { type: "text/markdown;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.download = res.filename || "ForeverTale-Journal.md";
  link.href = url;
  link.click();
  URL.revokeObjectURL(url);
}

async function syncLocalSavedVariables(btn) {
  const prev = btn ? btn.textContent : "";
  if (btn) {
    btn.disabled = true;
    btn.textContent = "同步中…";
  }
  try {
    const res = await fetch("/api/sync-local", { method: "POST" });
    const data = await res.json();
    await bootstrap();
    if (btn) {
      btn.textContent = data.files_found > 0 ? `已同步 (${data.characters} 角色)` : "未找到游戏存档";
      setTimeout(() => { btn.textContent = prev; btn.disabled = false; }, 2200);
    }
  } catch (e) {
    if (btn) {
      btn.textContent = "同步失败";
      setTimeout(() => { btn.textContent = prev; btn.disabled = false; }, 2200);
    }
  }
}

document.getElementById("exportPosterBtn").addEventListener("click", exportChroniclePoster);
const excelBtn = document.getElementById("exportExcelBtn");
if (excelBtn) {
  excelBtn.addEventListener("click", () => {
    if (!state.activeGuid) return;
    const q = encodeURIComponent(state.activeGuid);
    window.location.href = `/api/export-excel?character=${q}`;
  });
}
const mdBtn = document.getElementById("exportMarkdownBtn");
if (mdBtn) mdBtn.addEventListener("click", exportTravelJournalMarkdown);
const syncBtn = document.getElementById("syncLocalBtn");
if (syncBtn) syncBtn.addEventListener("click", () => syncLocalSavedVariables(syncBtn));
const syncEmptyBtn = document.getElementById("syncEmptyBtn");
if (syncEmptyBtn) syncEmptyBtn.addEventListener("click", () => syncLocalSavedVariables(syncEmptyBtn));

bootstrap().catch((err) => console.error("Bootstrap error:", err));
