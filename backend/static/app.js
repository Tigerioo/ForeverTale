"use strict";

const byId = id => document.getElementById(id);
const all = selector => [...document.querySelectorAll(selector)];
const state = { characters: [], character: null, demo: false, request: null, range: null };
const sources = { savedvariables: "游戏存档", legacy: "旧版存档", merged: "合并存档", demo: "演示数据" };
const categoryNames = {
  rollup: "未分类归档",
  quest: "任务奖励", ah: "拍卖行", loot: "怪物拾取", vendor: "商人买卖", repair: "修理装备",
  mount: "坐骑 / 骑术", trainer: "技能训练", mail: "邮箱", taxi: "飞行点", other: "其他",
};
const classColors = {
  WARRIOR: "#C79C6E", PALADIN: "#F58CBA", HUNTER: "#ABD473", ROGUE: "#FFF569", PRIEST: "#FFFFFF",
  SHAMAN: "#0070DE", MAGE: "#69CCF0", WARLOCK: "#9482C9", DRUID: "#FF7D0A", UNKNOWN: "#94A3B8",
};
const dateTime = new Intl.DateTimeFormat("zh-CN", {dateStyle: "medium", timeStyle: "short"});
const formatDate = iso => {
  const date = new Date(iso);
  return iso && Number.isFinite(date.getTime()) ? dateTime.format(date) : "未记录";
};
const sourceName = c => sources[c.source_kind] || "历史数据 · 来源未记录";
const empty = (message = "当前存档暂无相关记录。") => el("p", "empty", message);
const hours = value => value == null ? "—" : `${value} h`;
const level = value => value ? `Lv.${value}` : "—";
const money = value => value == null ? "—" : `${value} g`;
const num = value => value == null ? "—" : value.toLocaleString("zh-CN");
const join = (...parts) => parts.filter(Boolean).join(" · ");

// SavedVariables and notes are untrusted, including strings shown in SVG legends.
function el(tag, className, ...children) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  node.append(...children);
  return node;
}

function icon(name) {
  const ns = "http://www.w3.org/2000/svg";
  const svg = document.createElementNS(ns, "svg");
  svg.setAttribute("class", "icon");
  svg.setAttribute("aria-hidden", "true");
  const ref = document.createElementNS(ns, "use");
  ref.setAttribute("href", `/static/icons.svg#${name}`);
  svg.append(ref);
  return svg;
}

function renderStats(id, items) {
  byId(id).replaceChildren(...items.map(([label, value, sub, symbol]) =>
    el("div", "stat",
      el("div", "stat-label", ...(symbol ? [icon(symbol)] : []), label),
      el("div", "stat-value", value ?? "—"),
      ...(sub ? [el("div", "muted", sub)] : []))));
}

function renderTable(id, headers, rows, noRows) {
  const container = byId(id);
  if (!rows.length) return container.replaceChildren(empty(noRows));
  const head = el("tr", "", ...headers.map(label => el("th", "", label)));
  const body = el("tbody", "", ...rows.map(row => el("tr", "", ...row.map(cell =>
    el("td", "", cell === "" || cell == null ? "—" : cell)))));
  const table = el("table", "", el("thead", "", head), body);
  const scroll = el("div", "table-scroll", table);
  scroll.tabIndex = 0;
  scroll.setAttribute("role", "region");
  scroll.setAttribute("aria-label", headers.join("、"));
  container.replaceChildren(scroll);
  if (rows.length < 9) return;
  const search = el("input");
  search.type = "search";
  search.placeholder = `筛选这 ${rows.length} 条记录`;
  search.setAttribute("aria-label", `筛选表格（${headers[0]}等）`);
  const count = el("span", "muted");
  count.setAttribute("role", "status");
  search.oninput = () => {
    const query = search.value.trim().toLowerCase();
    let matches = 0;
    for (const row of body.rows) {
      row.hidden = !row.textContent.toLowerCase().includes(query);
      if (!row.hidden) matches++;
    }
    count.textContent = query ? `匹配 ${matches} 条` : "";
  };
  container.prepend(el("div", "inline-controls filter", search, count));
}

function bar(value, max, color) {
  const fill = el("div", "bar-fill");
  fill.style.width = `${Math.min(100, Math.max(0, value / Math.max(max, 1) * 100))}%`;
  if (color) fill.style.background = color;
  return el("div", "bar-track", fill);
}

function renderChart(id, items, key, unit) {
  const container = byId(id);
  if (!items.length) return container.replaceChildren(empty("还没有这个角色的分级记录。"));
  const maxVal = Math.max(1, ...items.map(d => d[key]));
  const axis = el("div", "chart-axis", el("span", "", `${maxVal} ${unit}`), el("span", "", "0"));
  const values = items.map(d => {
    const column = el("span", "column");
    column.style.height = `${Math.max(0, d[key]) / maxVal * 100}%`;
    return column;
  });
  const plot = el("div", "plot", ...values);
  const readout = el("div", "chart-readout");
  const slider = el("input", "chart-slider");
  slider.type = "range";
  slider.min = 0;
  slider.max = items.length - 1;
  slider.setAttribute("aria-label", id === "levelChart" ? "按等级查看升级耗时" : "按等级查看金币余额");
  const show = i => {
    const d = items[i];
    const detail = join(level(d.level), `${d[key]} ${unit}`, d.zone);
    slider.value = i;
    slider.setAttribute("aria-valuetext", detail);
    readout.textContent = detail;
    values.forEach((column, index) => column.classList.toggle("selected", i === index));
  };
  slider.oninput = () => show(slider.valueAsNumber);
  slider.onpointermove = e => {
    if (e.pointerType !== "mouse" || e.buttons) return;
    const bounds = slider.getBoundingClientRect();
    show(Math.min(items.length - 1, Math.max(0, Math.floor((e.clientX - bounds.left) * items.length / bounds.width))));
  };
  slider.onclick = e => {
    if (e.detail && slider.clientWidth) {
      show(Math.min(items.length - 1, Math.max(0, Math.floor(e.offsetX * items.length / slider.clientWidth))));
    }
  };
  plot.append(slider);
  const ticks = el("div", "chart-ticks");
  const step = Math.max(1, Math.ceil((items.length - 1) / 4));
  items.forEach((d, i) => {
    if (i % step === 0 && items.length - i > step / 2 || i === items.length - 1) {
      const tick = el("span", "", d.level);
      tick.style.left = `${100 * (i + 0.5) / items.length}%`;
      ticks.append(tick);
    }
  });
  container.replaceChildren(el("div", "chart", axis, plot, ticks), readout);
  show(items.length - 1);
}

function renderNotes(id, notes) {
  byId(id).replaceChildren(...(notes.length ? notes.map(n =>
    el("div", "event",
      el("div", "event-title", el("span", "", level(n.level)), n.title || "无标题"),
      el("div", "muted", join(n.zone_name, formatDate(n.occurred_at)))))
    : [empty("暂无匹配的记录。在游戏里用 /ft note 写下旅途随笔。")]));
}

function overview(data) {
  const { character: c, kpis: k, adventurer_profile: profile } = data;
  if (c.char_guid !== state.character.char_guid) throw new Error("Character changed");
  byId("heroMeta").textContent = join(level(c.current_level), c.race, c.class_name, c.game_flavor);
  byId("archetypeTitle").textContent = c.name;
  byId("archetypeTraits").replaceChildren(...(profile?.traits || []).map(t => {
    const trait = el("span", "trait", t.tag);
    trait.title = t.desc;
    return trait;
  }));
  renderStats("kpiGrid", [
    ["累计游玩", hours(k.total_played_hours), `升级记录 ${data.level_curve.length} 条`, "clock"],
    ["完成任务", num(k.quest_count), `击杀 ${num(k.total_kills)} 次`, "flag"],
    ["野外地图", num(k.unique_zones), `阵亡 ${num(k.total_deaths)} 次`, "map"],
    ["金币余额", money(k.gold_balance), "角色存档快照", "coin"],
  ]);
  renderChart("levelChart", data.level_curve, "hours", "h");
  renderNotes("milestoneTimeline", data.recent_milestones);
  const zones = data.top_zones.filter(z => z.seconds > 0).slice(0, 6);
  byId("topZonesBars").replaceChildren(...(zones.length ? zones.map(z =>
    el("div", "bar-row", el("span", "", z.zone_name), bar(z.seconds, zones[0].seconds), el("span", "", hours(z.hours))))
    : [empty("没有可计算停留时长的野外记录。")]));
  const { top_nemesis: nem, top_companion: comp, flight_summary: flight } = data;
  const stories = [
    ["首要宿敌", nem?.killer_name, nem && `使你阵亡 ${nem.deaths_caused} 次 · 同名击杀 ${nem.revenge_kills} 次`],
    ["同行最久", comp?.name, comp && `并肩作战 ${hours(comp.hours)}`],
    ["常飞航线", flight?.top_route, flight && `共飞行 ${flight.total_flights} 次 · ${flight.total_flight_minutes} 分钟`],
  ];
  byId("funProfile").replaceChildren(...stories.map(([label, title, sub]) =>
    el("div", "story", el("span", "accent", label), el("div", "", title || "暂无记录", el("div", "muted", sub || "")))));
}

function journey(data) {
  const s = data.summary;
  const { from_level: first, to_level: last } = data.range;
  byId("journeyCoverage").textContent = `Lv.${first}–${last} · 共 ${s.levels_recorded} 条升级记录。耗时仅汇总已记录的等级，地图占比按停留时间最长的六张地图计算。任务和收支只统计保留的明细。`;
  renderStats("journeySummary", [
    ["记录耗时", s.levels_recorded ? hours(s.total_hours) : "—"],
    ["跨越天数", s.levels_recorded ? `${s.calendar_span_days} 天` : "—"],
    ["任务记录", num(s.quests_completed)],
    ["收入 / 支出", `+${money(s.total_gold_earned)} / −${money(s.total_gold_spent)}`],
  ]);
  const palette = ["#ce9853", "#489e9e", "#9d7156", "#9584c3", "#8eab62", "#768cad"];
  const stacked = el("div", "stacked-bar");
  const legend = el("div", "legend");
  for (const [i, z] of data.top_zones.entries()) {
    const segment = el("div");
    const dot = el("i");
    segment.style.width = `${z.share_pct}%`;
    segment.style.background = dot.style.background = palette[i % palette.length];
    stacked.append(segment);
    legend.append(el("span", "", dot, `${z.zone_name} ${z.share_pct}% (${hours(z.hours)})`));
  }
  byId("journeyZones").replaceChildren(...(stacked.childElementCount ? [stacked, legend] : [empty("该等级段暂无地图记录。")]));
  renderTable("journeyTable", ["等级", "达成时间", "耗时", "地图", "升级方式"],
    data.levels.map(d => [level(d.level), formatDate(d.reached_at), hours(d.hours), d.zone, d.trigger]));
}

function zones([data, flights]) {
  const s = flights.summary;
  renderStats("flightSummaryPills", [
    ["累计飞行", `${s.total_flights} 次`], ["累计时长", `${s.total_flight_minutes} 分钟`],
    ["飞行费用", money(s.total_cost_gold)], ["最长航程", s.longest_flight ? `${s.longest_flight.duration_sec} 秒` : "—"],
  ]);
  renderTable("flightRoutesTable", ["常飞航线", "次数", "累计时长", "累计费用"],
    flights.top_routes.map(d => [d.route, d.trips, `${d.total_minutes} 分钟`, money(d.total_cost_gold)]));
  renderTable("zonesTable", ["地图", "停留时长", "活跃等级", "首次记录", "任务", "阵亡"],
    data.zones.map(d => [d.zone_name, hours(d.hours), d.first_visited ? d.level_band : "—", formatDate(d.first_visited), d.quests, d.deaths]));
}

function nemesis(data) {
  renderTable("nemesisList", ["宿敌名称", "阵亡次数", "出没区域", "同名击杀"],
    data.nemesis.map(d => [d.killer_name, d.deaths_caused, d.zones, d.revenge_kills]));
  renderTable("companionsList", ["队友", "职业", "并肩时长"],
    data.companions.map(d => [d.name, d.class_name, hours(d.hours)]));
  renderTable("huntedList", ["怪物", "类型", "击杀数"],
    data.top_hunted.slice(0, 8).map(d => [d.npc_name, d.npc_rank, d.total_kills]));
}

function gold(data) {
  const day = data.richest_day;
  const peak = data.peak_balance;
  byId("goldUnverified").hidden = !data.unverified;
  byId("goldPeakBadge").textContent = peak
    ? join(`随身余额峰值 ${money(peak.balance_gold)}`, peak.level && level(peak.level), peak.recorded_at && formatDate(peak.recorded_at))
    : "暂无余额记录";
  byId("richestDayBadge").textContent = day ? `明细最高日净额（UTC） · ${day.day} (${money(day.net_gold)})` : "";
  renderTable("goldCategoryTable", ["收支分类", "累计收入", "累计支出", "记录条数"],
    data.by_category.map(d => [categoryNames[d.category] || d.category, el("span", "income", `+${money(d.income_gold)}`),
      el("span", "expense", `−${money(d.expense_gold)}`), d.tx_count ?? "—"]));
  renderTable("biggestExpenseTable", ["等级", "分类", "地点", "花费"],
    data.biggest_expenses.map(d => [level(d.level), categoryNames[d.category] || d.category, d.zone,
      el("span", "expense", `−${money(d.spent_gold)}`)]));
  renderChart("goldChart", data.net_worth_by_level, "balance_gold", "g");
}

function legacy(data) {
  const s = data.summary;
  renderStats("legacyKpis", [
    ["传承挑战", s.total_challenges ? `${s.completed_challenges} / ${s.total_challenges}` : "—", "当前角色快照"],
    ["地图探索", s.explore_total ? `${s.explore_completed} / ${s.explore_total}` : "—", "当前角色快照"],
    ["家族成员", s.family_characters, "同一份存档"],
    ["接近达成", data.snapshot_guid ? data.near_complete.filter(c => c.pct >= 50).length : "—", "进度前 12 项中已过半"],
  ]);
  byId("legacyFamilyList").replaceChildren(...(data.family_contributions.length ?
    data.family_contributions.map(f => el("div", "family",
      el("strong", "", join(f.char_name, level(f.current_level), f.class_name)),
      el("div", "muted", `已点亮 ${f.unlocked_count} 项 · ${f.items.slice(0, 6).join("、")}`)))
    : [empty()]));
  byId("legacyNearList").replaceChildren(...(data.near_complete.length ?
    data.near_complete.map(c => el("div", "challenge",
      el("div", "", join(c.name, c.cat_name, `${c.cur_val}/${c.max_val} (${c.pct}%)`)),
      bar(c.pct, 100), el("div", "muted", c.missing?.length ? `尚缺 ${c.missing.join("、")}` : "")))
    : [empty(data.snapshot_guid ? "未找到尚未达成的挑战。" : "这个角色暂无传承快照。")]));
  renderTable("legacyUnlocksTable", ["传承挑战", "分类", "解锁角色", "等级", "地点", "时间"],
    data.unlock_history.map(d => [d.name, d.cat_name, join(d.char_name, d.class_name), level(d.level),
      join(d.zone_name, d.subzone_name), formatDate(d.unlocked_at)]));
}

function collection({ pets, stamps }) {
  renderStats("collectionKpis", [
    ["解锁印章", stamps.unlocked_count, `佩戴 ${stamps.equipped.length} 枚`],
    ["印章总星数", stamps.total_stars, `五阶以上 ${stamps.max_tier_count} 枚`],
    ["宠物记录", pets.total, `已退役 ${pets.retired} 只`],
    ["宠物同行", hours(pets.total_hours), "累计活跃时长"],
  ]);
  renderTable("stampsTable", ["印章 ID", "阶数", "佩戴状态"],
    stamps.items.map(d => [d.stamp_id, d.tier, d.equipped ? "已佩戴" : "未佩戴"]));
  renderTable("petsTable", ["名字", "家族", "等级", "同行时长", "共同击杀", "首领", "驯服地点", "备注"],
    pets.roster.map(d => [d.name, d.family, level(d.level), hours(d.active_hours), d.kills_together, d.boss_kills_together, d.tamed_zone, d.note]));
}

function pvp(data) {
  const s = data.summary;
  renderStats("pvpKpis", [
    ["生涯荣誉击杀", num(s.lifetime_hk), s.rank_name ? join(s.rank_name, s.rank_number && `R${s.rank_number}`) : "无军衔记录"],
    ["野外击杀记录", num(s.world_kills), `战场击杀 ${s.bg_kills}`],
    ["战场胜率", s.bg_wins + s.bg_losses ? `${s.bg_win_rate}%` : "—", `${s.bg_wins} 胜 / ${s.bg_losses} 负 · 共 ${s.bg_matches} 场`],
    ["插旗胜率", s.duels_total ? `${s.duel_win_rate}%` : "—", `${s.duel_wins} 胜 / ${s.duel_losses} 负 · 共 ${s.duels_total} 场`],
  ]);
  const donut = el("div", "donut", el("strong", "", `${num(s.world_kills)} 杀`));
  const legend = el("div", "legend");
  const bounds = [];
  let offset = 0;
  const slices = data.world_class_breakdown.map(d => {
    const color = classColors[d.class_token] || classColors.UNKNOWN;
    const dot = el("i");
    dot.style.background = color;
    legend.append(el("div", "", dot, join(d.class_name, `${d.kills} 杀`, `${d.pct}%`)));
    const start = offset;
    offset += d.kills / s.world_kills * 100;
    bounds.push(offset);
    return `${color} ${start}% ${offset}%`;
  });
  donut.style.background = `conic-gradient(${slices.join(",")})`;
  const highlight = event => {
    const rect = donut.getBoundingClientRect();
    const x = event.clientX - rect.left - rect.width / 2;
    const y = event.clientY - rect.top - rect.height / 2;
    const pct = (100 + Math.atan2(x, -y) * 50 / Math.PI) % 100;
    const index = bounds.findIndex(bound => bound > pct);
    const slice = data.world_class_breakdown[index];
    if (!slice) return;
    donut.firstChild.textContent = join(slice.class_name, `${slice.pct}%`);
    [...legend.children].forEach((label, i) => label.classList.toggle("accent", i === index));
  };
  donut.onpointermove = donut.onpointerdown = highlight;
  donut.onpointerleave = event => {
    if (event.pointerType === "touch") return;
    donut.firstChild.textContent = `${num(s.world_kills)} 杀`;
    [...legend.children].forEach(label => label.classList.remove("accent"));
  };
  byId("pvpClassDonut").replaceChildren(...(slices.length ? [donut, legend] : [empty()]));
  byId("pvpWorldZones").replaceChildren(...data.world_hot_zones.slice(0, 5).map(d =>
    el("span", "muted", join(d.zone_name, `${d.kills} 杀`))));
  renderTable("pvpKillsTable", ["时间", "目标", "职业", "地点", "荣誉", "来源"],
    data.recent_world_kills.map(d => [formatDate(d.occurred_at), d.victim_name, d.class_name || d.class_token, d.zone_name, d.honor, d.source]));
  const result = won => won === 1 ? "胜" : won === 0 ? "负" : "未结算";
  renderTable("pvpMatchesTable", ["时间", "战场", "赛果", "K/HK/D", "荣誉"],
    data.recent_matches.map(d => [formatDate(d.occurred_at), d.name, result(d.won), `${d.killing_blows}/${d.honorable_kills}/${d.deaths}`, d.honor]));
  renderTable("pvpDuelsTable", ["时间", "对手", "职业", "地点", "结果"],
    data.recent_duels.map(d => [formatDate(d.occurred_at), d.opponent, d.class_name || d.class_token, d.zone_name, result(d.won)]));
}


const defaults = { theme: "night", size: "regular", hidden: [], remember: true };
const prefKey = "forevertale.reader.v1";
let prefs = { ...defaults };
try {
  const saved = JSON.parse(localStorage.getItem(prefKey));
  if (saved && Array.isArray(saved.hidden)) prefs = { ...defaults, ...saved };
} catch { /* Storage can be unavailable in a private tab. */ }

const light = matchMedia("(prefers-color-scheme: light)");
function applySettings() {
  const root = document.documentElement;
  root.dataset.theme = prefs.theme === "system" ? (light.matches ? "paper" : "night") : prefs.theme;
  root.dataset.size = prefs.size;
  byId("theme").value = prefs.theme;
  byId("size").value = prefs.size;
  byId("remember").checked = prefs.remember;
  for (const control of all("[data-show]")) {
    control.checked = !prefs.hidden.includes(control.dataset.show);
    document.querySelector(`[data-panel="${control.dataset.show}"]`).hidden = !control.checked;
  }
}
function saveSettings() {
  if (!prefs.remember) delete prefs.guid;
  else if (!state.demo && state.character) prefs.guid = state.character.char_guid;
  try {
    localStorage.setItem(prefKey, JSON.stringify(prefs));
  } catch {
    byId("settings").querySelector(".muted").textContent = "无法写入浏览器存储，偏好仅在本页有效。";
  }
}
light.addEventListener("change", applySettings);
byId("settings").onchange = () => {
  prefs.theme = byId("theme").value;
  prefs.size = byId("size").value;
  prefs.hidden = all("[data-show]:not(:checked)").map(c => c.dataset.show);
  prefs.remember = byId("remember").checked;
  applySettings();
  saveSettings();
};
byId("resetSettings").onclick = () => {
  prefs = { ...defaults };
  applySettings();
  saveSettings();
};
byId("settingsBtn").onclick = () => {
  byId("previewBtn").hidden = state.demo;
  byId("settings").showModal();
};
byId("previewBtn").onclick = () => {
  byId("settings").close();
  switchDemo(true);
};
for (const button of all("[data-close]")) button.onclick = () => button.closest("dialog").close();

byId("sourceBtn").onclick = async () => {
  const c = state.character;
  const demo = state.demo || c.source_kind === "demo";
  byId("saveContext").hidden = demo;
  byId("demoContext").hidden = !demo;
  const fields = [
    ["角色", join(c.name, c.realm)], ["来源", sourceName(c)],
    ["入库时间", formatDate(c.imported_at || c.updated_at)],
  ];
  if (!demo) fields.push(
    ["最近记录", formatDate(c.observed_at)], ["插件版本", c.addon_version],
    ["存档格式版本", c.schema_version], ["文件 SHA-256", c.source_sha256],
  );
  byId("sourceDetails").replaceChildren(...fields.flatMap(([label, value]) =>
    [el("dt", "", label), el("dd", "", value || "未记录")]));
  const signal = modalRead(byId("sources"));
  const details = byId("kpiSources");
  details.textContent = "正在读取…";
  try {
    const data = await read("overview", signal);
    if (signal.aborted) return;
    if (data.character.char_guid !== c.char_guid) throw new Error("Invalid character");
    const counters = [["quest_count", "任务"], ["total_kills", "击杀"], ["total_deaths", "阵亡"]];
    const names = { server_snapshot: "官方快照", tracked: "本地累计", detail: "保留明细" };
    details.replaceChildren(...counters.map(([key, label]) => {
      const metrics = data.kpi_sources?.[key];
      const source = names[metrics?.source] || "来源未记录";
      const row = el("section", "metric", el("strong", "", join(label, num(data.kpis[key]), source)));
      if (metrics) {
        row.append(el("div", "muted", join(
          `服务器 ${num(metrics.official)}`, `累计 ${num(metrics.tracked)}`, `明细 ${num(metrics.detail)}`)));
        if (metrics.verified_at) row.append(el("div", "muted", `核验时间 ${formatDate(metrics.verified_at)}`));
      }
      return row;
    }));
  } catch {
    if (!signal.aborted) details.textContent = "统计来源读取失败，请关闭后重试。";
  }
};

function requestPath(name, params = {}) {
  const query = new URLSearchParams(params);
  if (state.character) query.set("character", state.character.char_guid);
  if (state.demo) query.set("demo", "true");
  return `/api/${name}?${query}`;
}

async function request(path, options = {}) {
  let signal = options.signal;
  if (AbortSignal.timeout && AbortSignal.any) {
    const timeout = AbortSignal.timeout(options.method === "POST" ? 120000 : 45000);
    signal = signal ? AbortSignal.any([signal, timeout]) : timeout;
  }
  const res = await fetch(path, { cache: "no-store", ...options, signal });
  if (!res.ok) {
    const error = new Error(`HTTP ${res.status}`);
    error.status = res.status;
    throw error;
  }
  return res;
}

async function read(name, signal, params) {
  return (await request(requestPath(name, params), { signal })).json();
}

function setCharacter(c) {
  state.character = c;
  const select = byId("charSelect");
  select.disabled = !c;
  byId("sourceLine").hidden = byId("exportBtn").hidden = !c;
  byId("syncLocalBtn").hidden = state.demo || !c;
  byId("exitDemoBtn").hidden = !state.demo;
  byId("charMeta").textContent = c ? join(c.race, c.class_name, c.realm) : "";
  if (!c) return;
  select.value = c.char_guid;
  byId("sourceMeta").textContent = state.demo ? "演示手账 · 临时数据库" :
    join(sourceName(c), `最近入库 ${formatDate(c.imported_at || c.updated_at)}`);
  if (!state.demo && c.source_kind === "demo") byId("sourceMeta").textContent = "演示数据 · 已存入本机库";
  saveSettings();
}

function viewKey() {
  return all(".nav-item").find(b => b.hash === location.hash)?.dataset.view || "overview";
}
const views = {
  overview: ["overview", overview], legacy: ["legacy", legacy], nemesis: ["nemesis", nemesis],
  gold: ["gold", gold], collection: ["stamps-pets", collection], pvp: ["pvp", pvp],
  chronicle: ["journey", journey], zones: [["zones", "flights"], zones],
};

function resetRange() {
  state.range = { from_level: 1, to_level: Math.min(100, Math.max(1, state.character.current_level || 60)) };
  byId("fromLevel").setCustomValidity("");
  byId("fromLevel").value = state.range.from_level;
  byId("toLevel").value = state.range.to_level;
}

// Each navigation owns the entire read, including the character list. A late
// response can never stamp the previous character's data onto the active view.
async function refresh({ reload = false, guid, reset = false } = {}) {
  state.request?.abort();
  const controller = new AbortController();
  state.request = controller;
  const { signal } = controller;
  const view = viewKey();
  for (const b of all(".nav-item")) {
    if (b.dataset.view === view) {
      b.setAttribute("aria-current", "page");
      byId("pageTitle").textContent = b.textContent;
      document.title = `${b.textContent} · ForeverTale`;
      if (b.parentElement.scrollWidth > b.parentElement.clientWidth) {
        b.parentElement.scrollLeft = b.offsetLeft - 15;
      }
    } else b.removeAttribute("aria-current");
  }
  for (const section of all(".view")) section.hidden = true;
  byId("status").textContent = "正在读取手账…";
  byId("status").hidden = false;
  byId("error").hidden = byId("emptyState").hidden = true;
  byId("main").setAttribute("aria-busy", "true");
  byId("exportBtn").disabled = byId("sourceBtn").disabled = true;
  try {
    const previous = state.character;
    if (reload || !state.characters.length) {
      state.characters = [];
      setCharacter(null);
      byId("charSelect").replaceChildren(new Option("正在读取…", ""));
      const chars = await read("characters", signal);
      if (signal.aborted) return;
      state.characters = chars;
      byId("charSelect").replaceChildren(...(chars.length ? chars.map(c => new Option(
        join(c.source_kind === "demo" && !state.demo && "演示", c.name, level(c.current_level), chars.length > 1 && c.realm), c.char_guid))
        : [new Option("暂无角色", "")]));
    }
    const wanted = guid || previous?.char_guid || (!state.demo && prefs.guid);
    const c = state.characters.find(c => c.char_guid === wanted) || state.characters[0];
    setCharacter(c);
    if (c && (reset || !state.range || c.char_guid !== previous?.char_guid)) resetRange();
    if (view !== "mcp") {
      if (!c) {
        byId("emptyState").hidden = false;
        return;
      }
      const [endpoint, render] = views[view];
      const result = Array.isArray(endpoint)
        ? await Promise.all(endpoint.map(name => read(name, signal)))
        : await read(endpoint, signal, view === "chronicle" ? state.range : {});
      if (signal.aborted) return;
      render(result);
    }
    byId(`view-${view}`).hidden = false;
  } catch (error) {
    if (signal.aborted) return;
    byId("errorText").textContent = error.status === 404 ? "未找到所选角色。请刷新存档列表。" : "暂时无法读取手账。请确认本地阅读器正在运行。";
    byId("error").hidden = false;
    if (!state.characters.length) byId("charSelect").replaceChildren(new Option("读取失败", ""));
    console.error(error);
  } finally {
    if (!signal.aborted) {
      byId("main").setAttribute("aria-busy", "false");
      byId("exportBtn").disabled = byId("sourceBtn").disabled = false;
      byId("status").hidden = true;
    }
  }
}

byId("retry").onclick = () => refresh({ reload: true });
byId("charSelect").onchange = e => refresh({ guid: e.target.value });
byId("skip").onclick = e => { e.preventDefault(); byId("main").focus(); };
window.addEventListener("hashchange", () => {
  window.scrollTo(0, 0);
  byId("main").focus({ preventScroll: true });
  refresh();
});
for (const name of ["fromLevel", "toLevel"]) byId(name).oninput = () => byId("fromLevel").setCustomValidity("");
byId("journeyForm").onsubmit = e => {
  e.preventDefault();
  const from = byId("fromLevel"), to = byId("toLevel");
  if (from.valueAsNumber > to.valueAsNumber) {
    from.setCustomValidity("起始等级不能高于结束等级。");
    return from.reportValidity();
  }
  state.range = { from_level: from.valueAsNumber, to_level: to.valueAsNumber };
  refresh().then(() => byId("queryJourneyBtn").focus({ preventScroll: true }));
};
byId("wholeJourney").onclick = () => refresh({ reset: true });
function switchDemo(demo) {
  state.demo = demo;
  state.character = null;
  state.range = null;
  history.replaceState(null, "", "#overview");
  return refresh({ reload: true });
}
byId("seedDemoBtn").onclick = () => switchDemo(true);
byId("exitDemoBtn").onclick = () => switchDemo(false);

function modalRead(dialog) {
  const controller = new AbortController();
  dialog.addEventListener("close", () => controller.abort(), { once: true });
  dialog.showModal();
  return controller.signal;
}

byId("openNotes").onclick = async () => {
  const signal = modalRead(byId("notes"));
  const search = byId("noteSearch"), only = byId("onlyNotes");
  search.value = "";
  only.checked = false;
  search.disabled = only.disabled = true;
  byId("allNotes").replaceChildren();
  byId("noteCount").textContent = "正在读取…";
  try {
    const notes = await read("milestones", signal);
    if (signal.aborted) return;
    search.disabled = only.disabled = false;
    search.oninput = only.onchange = () => {
      const query = search.value.trim().toLowerCase();
      const matches = notes.filter(n => (!only.checked || n.milestone_type === "custom_note") &&
        join(n.title, n.zone_name).toLowerCase().includes(query));
      byId("noteCount").textContent = `${matches.length} 条手记`;
      renderNotes("allNotes", matches);
    };
    search.oninput();
    search.focus();
  } catch {
    if (!signal.aborted) byId("noteCount").textContent = "手记读取失败，请关闭后重试。";
  }
};

const syncButton = byId("import");
const syncList = byId("syncList");
const syncMessage = byId("syncMessage");
const selectedSources = () => all("#syncList input:checked").map(input => input.value);
let scan;
async function scanSources() {
  scan?.abort();
  scan = new AbortController();
  const { signal } = scan;
  syncButton.disabled = true;
  syncList.replaceChildren();
  syncMessage.textContent = "正在查找本机存档…";
  try {
    const sources = await (await request("/api/sync-sources", { signal })).json();
    if (signal.aborted) return;
    syncMessage.textContent = sources.length ? `找到 ${sources.length} 份存档，请选择本次要同步的文件。`
      : "未找到存档。请检查游戏目录下的 WTF/Account 文件夹，或使用 azeroth-sync --lua 指定文件。";
    sources.forEach((source, i) => {
      const input = el("input");
      input.type = "checkbox";
      input.value = source.id;
      input.checked = sources.length === 1;
      input.onchange = () => { syncButton.disabled = !selectedSources().length; };
      syncList.append(el("label", "file", input, join(`#${i+1}`, source.flavor, source.account_hint, source.file)));
    });
    syncButton.disabled = !selectedSources().length;
  } catch {
    if (!signal.aborted) syncMessage.textContent = "无法查找存档。请检查目录访问权限，稍后重试。";
  }
}
byId("syncLocalBtn").onclick = byId("syncEmptyBtn").onclick = () => {
  byId("sync").showModal();
  scanSources();
};
byId("rescan").onclick = scanSources;
byId("sync").onclose = () => scan?.abort();
syncButton.onclick = async () => {
  const files = selectedSources();
  if (!files.length || state.demo) return;
  const dialog = byId("sync");
  dialog.oncancel = e => e.preventDefault();
  for (const control of all("#sync button, #sync input")) control.disabled = true;
  syncMessage.textContent = "正在同步所选存档…";
  try {
    const result = await (await request("/api/sync-local", {
      method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(files),
    })).json();
    syncMessage.textContent = `已同步 ${result.synced.length} 份，未导入 ${result.failed.length} 份。`;
    const reasons = {
      invalid: "存档不完整或格式不受支持，请检查插件和阅读器版本",
      invalid_or_stale: "存档过旧、已变化或存在冲突，请核对账号并重新保存",
      unreadable: "无法读取，请检查文件权限",
      database: "数据库写入失败，请稍后重试", empty: "没有可导入的角色",
    };
    for (const control of all("#syncList input")) {
      const ok = result.synced.find(d => d.id === control.value);
      const failure = result.failed.find(d => d.id === control.value);
      if (!ok && !failure) control.parentElement.remove();
      else {
        control.parentElement.append(el("span", ok ? "income" : "expense",
          ok ? `已导入 ${ok.characters} 名角色` : reasons[failure.reason] || "导入失败"));
        control.remove();
      }
    }
    if (result.synced.length) await refresh({ reload: true });
  } catch (error) {
    syncMessage.textContent = error.status === 409 ? "存档列表已变化，请重新查找。" : "未能确认同步结果，请刷新后检查导入时间。";
  } finally {
    dialog.oncancel = null;
    byId("rescan").disabled = dialog.querySelector("[data-close]").disabled = false;
    syncButton.disabled = true;
  }
};

function download(blob, filename) {
  const link = el("a");
  link.download = filename;
  link.href = URL.createObjectURL(blob);
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 30000);
}

byId("exportBtn").onclick = () => {
  const signal = modalRead(byId("exports"));
  const c = state.character;
  const demo = state.demo || c.source_kind === "demo";
  const base = `ForeverTale-${demo ? "演示-" : ""}${c.name}-Lv${c.current_level}`;
  byId("exportWho").textContent = join(c.name, c.realm, sourceName(c));
  const message = byId("exportMessage");
  message.textContent = "";
  const buttons = all("#exports > button");
  for (const button of buttons) {
    button.disabled = false;
    button.onclick = async () => {
      buttons.forEach(b => { b.disabled = true; });
      message.textContent = "正在生成文件…";
      try {
        if (button.id === "exportExcelBtn") {
          const blob = await (await request(requestPath("export-excel"), { signal })).blob();
          if (!signal.aborted) download(blob, `${base}.xlsx`);
        } else if (button.id === "exportMarkdownBtn") {
          const result = await read("travel-report", signal);
          if (!result.markdown || result.character.char_guid !== c.char_guid) throw new Error("Invalid report");
          const intro = demo ? "> 演示数据\n\n" : "";
          if (!signal.aborted) download(new Blob([intro, result.markdown], { type: "text/markdown;charset=utf-8" }), `${base}.md`);
        } else {
          const data = await read("overview", signal);
          if (data.character.char_guid !== c.char_guid) throw new Error("Invalid character");
          if (!signal.aborted) exportChroniclePoster(data, demo, byId("privatePoster").checked);
        }
        if (!signal.aborted) message.textContent = "已生成文件，请查看浏览器下载列表。";
      } catch {
        if (!signal.aborted) message.textContent = "导出失败，请检查本地阅读器后重试。";
      } finally {
        if (!signal.aborted) buttons.forEach(b => { b.disabled = false; });
      }
    };
  }
};

byId("mcpSnippet").textContent = JSON.stringify({
  mcpServers: {
    "azeroth-chronicle": {
      command: "/path/to/ForeverTale/backend/.venv/bin/azeroth-mcp",
      args: [], env: { FOREVERTALE_DB: "/path/to/.azeroth-chronicle/chronicle.db" },
    },
  },
}, null, 2);

applySettings();
refresh();

function exportChroniclePoster(data, demo, hideNames) {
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
  ctx.fillText(demo ? "FOREVERTALE · 演示手账" : "FOREVERTALE · 艾泽拉斯旅行手账", 84, 118);

  ctx.fillStyle = "#ffffff";
  ctx.font = "800 58px 'PingFang SC', sans-serif";
  const title = hideNames ? "匿名旅人" : c.name;
  ctx.fillText(title, 84, 198, W - 168);

  ctx.fillStyle = "#d7c39a";
  ctx.font = "600 26px 'PingFang SC', sans-serif";
  ctx.fillText(join(level(c.current_level), c.race, c.class_name, !hideNames && c.realm), 84, 244, W - 168);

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
    ["完成任务", `${k.quest_count}`],
    ["踏足地图", `${k.unique_zones}`],
    ["存档余额", `${k.gold_balance} g`],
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
    ctx.fillText(val, x + 20, y + 96, 174);
  });

  // Top Zones section
  ctx.fillStyle = "#f2cf7e";
  ctx.font = "700 28px 'PingFang SC', sans-serif";
  ctx.fillText("野外停留时间 TOP 5", 84, 560);
  const topZ = (data.top_zones || []).filter(z => z.seconds > 0).slice(0, 5);
  const maxSec = Math.max(...topZ.map((z) => z.seconds), 1);
  topZ.forEach((z, i) => {
    const y = 602 + i * 62;
    ctx.fillStyle = "#e5e7eb";
    ctx.font = "600 22px 'PingFang SC', sans-serif";
    ctx.fillText(z.zone_name, 84, y + 26, 206);
    ctx.fillStyle = "#1d2433";
    ctx.fillRect(300, y + 6, 560, 24);
    const barGrad = ctx.createLinearGradient(300, 0, 860, 0);
    barGrad.addColorStop(0, "#b88428");
    barGrad.addColorStop(1, "#f2cf7e");
    ctx.fillStyle = barGrad;
    ctx.fillRect(300, y + 6, (z.seconds / maxSec) * 560, 24);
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
  ctx.fillText(nem ? `${hideNames ? "阵亡" : nem.killer_name} (${nem.deaths_caused}次)` : "暂无记录", 110, 1028, 392);
  ctx.fillStyle = "#94a3b8";
  ctx.font = "500 19px 'PingFang SC', sans-serif";
  ctx.fillText(nem ? (nem.revenge_kills > 0 ? `同名击杀 ${nem.revenge_kills} 次` : "无同名击杀记录") : "", 110, 1064);

  ctx.fillStyle = "#161b26";
  ctx.fillRect(552, 940, 444, 150);
  ctx.strokeRect(552, 940, 444, 150);
  ctx.fillStyle = "#c89b3c";
  ctx.font = "700 20px 'PingFang SC', sans-serif";
  ctx.fillText("黄金搭档", 578, 984);
  ctx.fillStyle = "#ffffff";
  ctx.font = "700 26px 'PingFang SC', sans-serif";
  ctx.fillText(comp ? (hideNames ? "匿名战友" : comp.name) : "暂无记录", 578, 1028, 392);
  ctx.fillStyle = "#94a3b8";
  ctx.font = "500 19px 'PingFang SC', sans-serif";
  ctx.fillText(comp ? `并肩冒险 ${comp.hours} 小时` : "", 578, 1064);

  // The sharing option omits all free-form notes, including milestone titles.
  ctx.fillStyle = "#f2cf7e";
  ctx.font = "700 26px 'PingFang SC', sans-serif";
  ctx.fillText(hideNames ? "冒险拾遗" : "成长里程碑节选", 84, 1152);
  const lines = hideNames ? [
    `累计击杀 ${num(k.total_kills)} 次`, `累计阵亡 ${num(k.total_deaths)} 次`,
    `飞行记录 ${num(data.flight_summary?.total_flights)} 次`, `升级记录 ${data.level_curve.length} 条`,
  ] : data.recent_milestones.slice(0, 4).map(m => `[${level(m.level)}] ${m.title}`);
  lines.forEach((line, i) => {
    ctx.fillStyle = "#d5cbb8";
    ctx.font = "500 21px 'PingFang SC', sans-serif";
    ctx.fillText(`• ${line}`.slice(0, 44), 92, 1196 + i * 44, W - 184);
  });

  // Footer
  ctx.fillStyle = "#64748b";
  ctx.font = "500 18px 'PingFang SC', sans-serif";
  ctx.fillText("Generated locally by ForeverTale · Azeroth Travel Journal", 84, H - 64);

  const link = document.createElement("a");
  link.download = `ForeverTale-${demo ? "演示-" : ""}${title}-Lv${c.current_level}.png`;
  link.href = canvas.toDataURL("image/png");
  link.click();
}
