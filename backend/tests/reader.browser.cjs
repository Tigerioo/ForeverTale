// Optional smoke test: install Playwright Chromium, then run
// uv run node --test tests/reader.browser.cjs from backend/.
const test = require("node:test");
const assert = require("node:assert/strict");
const { chromium } = require("playwright");
const { spawn } = require("node:child_process");
const { once } = require("node:events");
const { mkdtemp, rm, stat } = require("node:fs/promises");
const path = require("node:path");
const os = require("node:os");

const fixture = `
import socket, sys, uvicorn
from pathlib import Path
from azeroth_chronicle import web_app
root = Path(sys.argv[1])
good, bad = root / "ForeverTale.lua", root / "AzerothChronicle.lua"
good.write_text('''ForeverTaleDB = {
  ["characters"] = {
    ["Player-A"] = {
      ["meta"] = { ["name"] = "云雀", ["realm"] = "本地" },
      ["summary"] = { ["currentLevel"] = 10, ["peakMoneyCopper"] = 1168923,
                       ["rolledUpGold"] = { ["unverified"] = true } },
      ["milestones"] = {
        { ["id"] = 1, ["type"] = "custom_note", ["title"] = "<b>旅途</b>", ["level"] = 10, ["recordedAt"] = 1795000000 }
      }
    },
    ["Player-B"] = {
      ["meta"] = { ["name"] = "苍鹰", ["realm"] = "本地" },
      ["summary"] = { ["currentLevel"] = 15 },
    }
  }
}''', encoding="utf-8")
bad.write_text("AzerothChronicleDB = {", encoding="utf-8")
web_app.discover_saved_variables = lambda: [good, bad]
listener = socket.socket()
listener.bind(("127.0.0.1", 0))
listener.listen()
print(listener.getsockname()[1], flush=True)
uvicorn.run(web_app.create_app(root / "test.db"), fd=listener.fileno(), log_level="error")
`;

test("reader: demo, exports, preferences, manual sync and quick switching", async t => {
  const temp = await mkdtemp(path.join(os.tmpdir(), "forevertale-ui-"));
  const server = spawn("python", ["-c", fixture, temp], { stdio: ["ignore", "pipe", "inherit"] });
  t.after(async () => {
    if (server.exitCode === null) {
      server.kill();
      await once(server, "exit");
    }
    await rm(temp, { recursive: true, force: true });
  });
  const [line] = await Promise.race([
    once(server.stdout, "data"),
    once(server, "exit").then(() => { throw new Error("Test server exited before startup"); }),
  ]);
  const browser = await chromium.launch();
  t.after(() => browser.close());
  const page = await browser.newPage();
  page.setDefaultTimeout(5000);
  const errors = [];
  page.on("pageerror", e => errors.push(e.message));
  await page.goto("http://127.0.0.1:" + line.toString().trim());
  await page.click("#seedDemoBtn");
  await page.waitForSelector("#kpiGrid .stat");
  assert.equal(await page.locator(".column").count(), 59);
  await page.press("#levelChart input", "Home");
  assert.match(await page.innerText("#levelChart .chart-readout"), /Lv\.2\b/);
  await page.click("#sourceBtn");
  await page.waitForSelector("#kpiSources .metric");
  assert.equal(await page.locator("#kpiSources .metric").count(), 3);
  assert.match(await page.innerText("#kpiSources"), /本地累计|保留明细|官方快照/);
  await page.keyboard.press("Escape");
  for (const view of ["chronicle", "zones", "nemesis", "pvp", "gold", "legacy", "collection", "mcp", "overview"]) {
    await page.click(`[data-view="${view}"]`);
    await page.waitForSelector("#view-" + view);
    for (const width of [320, 390, 1024, 1440]) {
      await page.setViewportSize({ width, height: 840 });
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), view + "@" + width);
    }
    if (view === "gold") {
      await page.waitForSelector("#goldPeakBadge:has-text('随身余额峰值')");
      assert.equal(await page.locator("#goldUnverified").isVisible(), false);
    }
    if (view === "chronicle") {
      await page.fill("#fromLevel", "40");
      await page.fill("#toLevel", "30");
      await page.click("#queryJourneyBtn");
      assert.equal(await page.locator("#fromLevel").evaluate(e => e.validity.customError), true);
      await page.fill("#fromLevel", "25");
      await page.click("#queryJourneyBtn");
      await page.waitForSelector("#journeyCoverage:has-text('共 6 条')");
    }
  }
  await page.click("#exportBtn");
  for (const [button, ext] of [["Excel", ".xlsx"], ["Markdown", ".md"], ["Poster", ".png"]]) {
    const download = page.waitForEvent("download");
    await page.click("#export" + button + "Btn");
    const file = await download;
    assert.ok(file.suggestedFilename().endsWith(ext) && file.suggestedFilename().includes("演示"));
    assert.ok((await stat(await file.path())).size > 100);
  }
  await page.check("#privatePoster");
  await page.evaluate(() => {
    window.posterLines = [];
    const draw = CanvasRenderingContext2D.prototype.fillText;
    CanvasRenderingContext2D.prototype.fillText = function(...args) {
      window.posterLines.push(args[0]);
      return draw.apply(this, args);
    };
  });
  const privatePoster = page.waitForEvent("download");
  await page.click("#exportPosterBtn");
  assert.match((await privatePoster).suggestedFilename(), /匿名旅人/);
  assert.doesNotMatch(await page.evaluate(() => window.posterLines.join(" ")), /艾尔文之光|无限一区|成长里程碑|迪菲亚掠夺者/);
  await page.keyboard.press("Escape");
  await page.click("#exitDemoBtn");
  await page.click("#syncEmptyBtn");
  await page.waitForSelector("#syncList input");
  assert.equal(await page.isDisabled("#import"), true);
  for (const input of await page.locator("#syncList input").all()) await input.check();
  await page.click("#import");
  await page.waitForSelector("#syncMessage:has-text('已同步 1 份，未导入 1 份')");
  await page.click("#sync [data-close]");
  await page.selectOption("#charSelect", "Player-A");
  await page.waitForSelector("#archetypeTitle:has-text('云雀')");
  assert.match(await page.innerText("#milestoneTimeline"), /<b>旅途<\/b>/);
  assert.equal(await page.locator("#milestoneTimeline b").count(), 0);
  await page.click('[data-view="gold"]');
  await page.waitForSelector("#goldUnverified");
  assert.equal(await page.innerText("#goldPeakBadge"), "随身余额峰值 116.8923 g");
  await page.click('[data-view="overview"]');
  await page.click("#openNotes");
  await page.check("#onlyNotes");
  await page.fill("#noteSearch", "不存在");
  await page.waitForSelector("#noteCount:has-text('0 条')");
  await page.click("#notes [data-close]");
  let release;
  const hold = new Promise(resolve => { release = resolve; });
  await page.route("**/api/overview?character=Player-B", async route => { await hold; await route.continue(); }, { times: 1 });
  const slow = page.waitForRequest("**/api/overview?character=Player-B");
  await page.selectOption("#charSelect", "Player-B");
  await slow;
  await page.selectOption("#charSelect", "Player-A");
  release();
  await page.waitForSelector("#view-overview");
  assert.equal(await page.innerText("#archetypeTitle"), "云雀");
  await page.selectOption("#charSelect", "Player-B");
  await page.waitForSelector("#archetypeTitle:has-text('苍鹰')");
  await page.click("#settingsBtn");
  await page.selectOption("#theme", "paper");
  await page.uncheck('[data-show="curve"]');
  await page.keyboard.press("Escape");
  await page.reload();
  await page.waitForSelector("#view-overview");
  assert.equal(await page.innerText("#archetypeTitle"), "苍鹰");
  assert.equal(await page.getAttribute("html", "data-theme"), "paper");
  assert.equal(await page.isVisible("#levelChart"), false);
  await page.route("**/api/gold?*", route => route.fulfill({ status: 500 }), { times: 1 });
  await page.click('[data-view="gold"]');
  await page.waitForSelector("#error");
  await page.click("#retry");
  await page.waitForSelector("#view-gold");
  assert.deepEqual(errors, []);
});
