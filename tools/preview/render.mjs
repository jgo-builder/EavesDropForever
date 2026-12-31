// Render preview PNGs from a layout dump. Reusable across addon versions.
import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const dumpPath = process.argv[2] || path.join(here, "dump.json");
const outDir = process.argv[3] || path.join(here, "../../docs/screenshots");
const dump = JSON.parse(fs.readFileSync(dumpPath, "utf8"));

fs.mkdirSync(outDir, { recursive: true });
fs.mkdirSync(path.join(here, "html"), { recursive: true });

const THEME = {
  graphite: { bg: "#121214", panel: "#1f1f21", accent: "#c7c7cc", text: "#ebebed" },
  ember: { bg: "#170d0a", panel: "#29140d", accent: "#f27a29", text: "#faeee0" },
  moonwell: { bg: "#0a0f1a", panel: "#121a29", accent: "#5994f2", text: "#e6f0ff" },
};

function rgba(c, fallback) {
  if (!c) return fallback;
  const r = Math.round((c[0] ?? 0) * 255);
  const g = Math.round((c[1] ?? 0) * 255);
  const b = Math.round((c[2] ?? 0) * 255);
  const a = c[3] ?? 1;
  return `rgba(${r},${g},${b},${a})`;
}

function anchor(box, point) {
  const p = point || "CENTER";
  let x = box.x + box.w / 2;
  let y = box.y + box.h / 2;
  if (p.includes("LEFT")) x = box.x;
  if (p.includes("RIGHT")) x = box.x + box.w;
  if (p.includes("TOP")) y = box.y;
  if (p.includes("BOTTOM")) y = box.y + box.h;
  return { x, y };
}

function place(node, relBox, point) {
  const w = node.w || (node.kind === "FontString" ? Math.max(48, String(node.text || "").length * 7) : 16);
  const h = node.h || (node.kind === "FontString" ? (node.fontSize || 12) + 2 : 16);
  const a = anchor(relBox, point.rel || point.point || "CENTER");
  const self = point.point || "TOPLEFT";
  let x = a.x + (point.x || 0);
  let y = a.y - (point.y || 0);
  if (self.includes("RIGHT")) x -= w;
  else if (!self.includes("LEFT")) x -= w / 2;
  if (self.includes("BOTTOM")) y -= h;
  else if (!self.includes("TOP")) y -= h / 2;
  return { x, y, w, h };
}

function collect(node, list) {
  if (!node) return;
  list.push(node);
  const kids = Array.isArray(node.kids) ? node.kids : Object.values(node.kids || {});
  for (const kid of kids) collect(kid, list);
}

function layout(root) {
  const nodes = [];
  collect(root, nodes);
  const byId = {};
  for (const n of nodes) byId[n.id] = n;
  const boxes = {};
  boxes[root.id] = { x: 24, y: 28, w: root.w || 480, h: root.h || 320 };
  let pending = nodes.filter((n) => n !== root);
  for (let pass = 0; pass < 10 && pending.length; pass++) {
    const next = [];
    for (const node of pending) {
      if (node.shown === false) continue;
      const pointList = Array.isArray(node.points) ? node.points : Object.values(node.points || {});
      const point = pointList[0] || { point: "TOPLEFT", x: 0, y: 0 };
      const relId = point.relTo;
      const parentId = node.parentId;
      if (relId && !boxes[relId] && byId[relId]) {
        next.push(node);
        continue;
      }
      if (parentId && !boxes[parentId] && byId[parentId]) {
        next.push(node);
        continue;
      }
      let waiting = false;
      for (const extra of pointList) {
        if (extra.relTo && !boxes[extra.relTo] && byId[extra.relTo]) waiting = true;
      }
      if (waiting) {
        next.push(node);
        continue;
      }
      const parentBox = (parentId && boxes[parentId]) || boxes[root.id];
      const relBox = (relId && boxes[relId]) || parentBox;
      const box = place(node, relBox, point);
      if (pointList.length >= 2) {
        const a = anchor((pointList[0].relTo && boxes[pointList[0].relTo]) || parentBox, pointList[0].rel || pointList[0].point);
        const b = anchor((pointList[1].relTo && boxes[pointList[1].relTo]) || parentBox, pointList[1].rel || pointList[1].point);
        const x1 = a.x + (pointList[0].x || 0);
        const x2 = b.x + (pointList[1].x || 0);
        const y1 = a.y - (pointList[0].y || 0);
        const y2 = b.y - (pointList[1].y || 0);
        const p0 = pointList[0].point || "";
        const p1 = pointList[1].point || "";
        const spanX = (p0.includes("LEFT") && p1.includes("RIGHT")) || (p0.includes("RIGHT") && p1.includes("LEFT"));
        const spanY = (p0.includes("TOP") && p1.includes("BOTTOM")) || (p0.includes("BOTTOM") && p1.includes("TOP"));
        if (spanX) {
          box.x = Math.min(x1, x2);
          box.w = Math.max(8, Math.abs(x2 - x1));
        }
        if (spanY) {
          box.y = Math.min(y1, y2);
          box.h = Math.max(8, Math.abs(y2 - y1) || box.h);
        }
      }
      const scrollFrame = parentId && byId[parentId];
      if (scrollFrame && scrollFrame.kind === "ScrollFrame" && scrollFrame.vscroll) {
        box.y -= scrollFrame.vscroll;
      }
      boxes[node.id] = box;
    }
    pending = next;
  }
  const out = [];
  for (const node of nodes) {
    if (node.shown === false) continue;
    if (boxes[node.id]) out.push({ node, box: boxes[node.id] });
  }
  return out;
}

const NOTE = "Preview render, not an in-game screenshot";

function iconLook(texture) {
  const key = String(texture || "").toLowerCase();
  if (key.includes("heal") || key.includes("holy")) return { bg: "#1f7a3a", glyph: "+", fg: "#d8ffe4" };
  if (key.includes("rupture")) return { bg: "#6a2430", glyph: "◆", fg: "#ffd0d6" };
  if (key.includes("garrote") || key.includes("shadow")) return { bg: "#5a2d82", glyph: "▲", fg: "#f0dcff" };
  if (key.includes("backstab")) return { bg: "#3d4f78", glyph: "⚔", fg: "#e4ecff" };
  if (key.includes("eviscerate")) return { bg: "#8a3a22", glyph: "✦", fg: "#ffe0c8" };
  if (key.includes("sinister")) return { bg: "#8a6a22", glyph: "†", fg: "#fff3c4" };
  if (key.includes("question")) return { bg: "#3a3a40", glyph: "?", fg: "#ddd" };
  if (key.includes("inv") || key.includes("ability") || key.includes("spell")) {
    return { bg: "#8a6a22", glyph: "†", fg: "#fff3c4" };
  }
  let hash = 0;
  for (let i = 0; i < key.length; i++) hash = (hash * 33 + key.charCodeAt(i)) >>> 0;
  const glyphs = ["†", "◆", "✦", "▲", "+"];
  const hue = hash % 360;
  return { bg: `hsl(${hue} 45% 32%)`, glyph: glyphs[hash % glyphs.length], fg: "#f4f4f4" };
}

function byIdMap(frame) {
  const nodes = [];
  collect(frame, nodes);
  const map = {};
  for (const n of nodes) map[n.id] = n;
  return map;
}

function scrollClip(node, nodes, boxes) {
  let id = node.parentId;
  while (id && nodes[id]) {
    const parent = nodes[id];
    if (parent.kind === "ScrollFrame" && boxes[parent.id]) return boxes[parent.id];
    id = parent.parentId;
  }
  return null;
}

function fullyInside(box, clip, pad) {
  const p = pad || 0;
  return box.x >= clip.x - p && box.y >= clip.y - p &&
    box.x + box.w <= clip.x + clip.w + p &&
    box.y + box.h <= clip.y + clip.h + p;
}

function contentBounds(frame, boxes, frameBox) {
  frameBox = frameBox || {
    x: 24,
    y: 28,
    w: (frame && frame.w) || 480,
    h: (frame && frame.h) || 320,
  };
  let minX = frameBox.x;
  let minY = frameBox.y;
  let maxX = frameBox.x + frameBox.w;
  let maxY = frameBox.y + frameBox.h;
  const margin = 64;
  for (const { box } of boxes) {
    const near =
      box.x + box.w >= frameBox.x - margin &&
      box.x <= frameBox.x + frameBox.w + margin &&
      box.y + box.h >= frameBox.y - margin &&
      box.y <= frameBox.y + frameBox.h + margin;
    if (!near) continue;
    minX = Math.min(minX, box.x);
    minY = Math.min(minY, box.y);
    maxX = Math.max(maxX, box.x + box.w);
    maxY = Math.max(maxY, box.y + box.h);
  }
  // Keep the page on the window. A tall scroll child must not stretch the crop.
  minX = Math.max(minX, frameBox.x - margin);
  minY = Math.max(minY, frameBox.y - margin);
  maxX = Math.min(maxX, frameBox.x + frameBox.w + margin);
  maxY = Math.min(maxY, frameBox.y + frameBox.h + margin);
  return { minX, minY, maxX, maxY };
}

function noteLayout(pageW) {
  const narrow = pageW < 420;
  const font = narrow ? 9 : 10;
  const padX = 6;
  const padY = 3;
  const maxText = Math.max(80, pageW - 24);
  const approx = Math.ceil(NOTE.length * (font * 0.56));
  const lines = approx > maxText ? 2 : 1;
  const w = Math.min(maxText, Math.max(approx, 120)) + padX * 2;
  const h = lines * (font + 3) + padY * 2;
  const x = Math.max(8, pageW - w - 8);
  return { text: NOTE, font, lines, w, h, x, narrow };
}

function htmlFor(scene) {
  const theme = THEME[scene.theme] || THEME.graphite;
  const frame = scene.frame;
  const laid = frame ? layout(frame) : [];
  const nodes = frame ? byIdMap(frame) : {};
  const boxById = {};
  for (const item of laid) boxById[item.node.id] = item.box;
  const rootBox = (frame && boxById[frame.id]) || { x: 24, y: 28, w: (frame && frame.w) || 480, h: (frame && frame.h) || 320 };
  const boxes = laid.filter(({ node, box }) => {
    const scroll = scrollClip(node, nodes, boxById);
    if (!scroll) return true;
    let cur = node;
    let curBox = box;
    while (cur) {
      const parent = cur.parentId && nodes[cur.parentId];
      if (!parent || parent.kind === "ScrollFrame") break;
      if (!curBox || !fullyInside(curBox, scroll, 1)) return false;
      cur = parent;
      curBox = boxById[cur.id];
    }
    return true;
  });
  boxes.sort((a, b) => {
    const rank = (n) => (n.kind === "FontString" ? 3 : n.kind === "Cooldown" ? 2 : n.kind === "Texture" ? 1 : 0);
    return rank(a.node) - rank(b.node);
  });
  const bounds = contentBounds(frame, boxes, rootBox);
  const shiftX = bounds.minX < 12 ? 12 - bounds.minX : 0;
  const shiftY = bounds.minY < 26 ? 26 - bounds.minY : 0;
  const parts = [];
  const clip = {
    x: rootBox.x + shiftX,
    y: rootBox.y + shiftY,
    w: rootBox.w,
    h: rootBox.h,
  };
  const now = Number(scene.now) || 506;
  for (const { node, box } of boxes) {
    const x = box.x + shiftX;
    const y = box.y + shiftY;
    const w = box.w;
    const h = box.h;
    const chrome =
      x + w >= clip.x - 64 && x <= clip.x + clip.w + 64 &&
      y + h >= clip.y - 64 && y <= clip.y + clip.h + 64;
    if (!chrome) continue;
    const isRoot = frame && node.id === frame.id;
    if (!isRoot && node.kind !== "ScrollFrame") {
      const inWindow = fullyInside({ x, y, w, h }, clip, 2);
      const tabChrome = y + h <= clip.y + 2 && y >= clip.y - 62;
      if (!inWindow && !tabChrome) continue;
    }
    const style = [
      `left:${x}px`,
      `top:${y}px`,
      `width:${w}px`,
      `height:${h}px`,
    ];
    if (node.kind === "FontString") {
      const color = node.r != null ? rgba([node.r, node.g, node.b, 1]) : theme.text;
      const raw = String(node.text || "");
      const clipText = node.wordWrap === false;
      const explicit = raw.split("\n").length;
      const chars = Math.max(8, Math.floor((box.w || 80) / 6.1));
      const wrapped = clipText ? 1 : Math.max(1, Math.ceil(raw.replace(/\n/g, "").length / chars));
      const lines = Math.max(explicit, wrapped);
      let textH = Math.max(box.h, lines * ((node.fontSize || 12) + 3));
      const room = clip.y + clip.h - y;
      if (room > 0) textH = Math.min(textH, Math.max(box.h, room));
      const wrapCss = clipText ? "nowrap" : "pre-wrap";
      const overflowCss = clipText ? "hidden" : "visible";
      parts.push(`<div class="fs" style="${style.join(";")};height:${textH}px;color:${color};font-size:${node.fontSize || 12}px;white-space:${wrapCss};overflow:${overflowCss}">${escapeHtml(node.text || "")}</div>`);
    } else if (node.kind === "Cooldown") {
      const start = node.cooldown && Number(node.cooldown.start);
      const dur = node.cooldown && Number(node.cooldown.duration);
      let remain = 1;
      if (dur && dur > 0 && start != null) remain = Math.max(0, Math.min(1, (start + dur - now) / dur));
      const gone = Math.round((1 - remain) * 360);
      parts.push(`<div class="sweep" style="${style.join(";")};background:conic-gradient(from -90deg, rgba(0,0,0,.82) 0deg ${gone}deg, rgba(255,214,120,.42) ${gone}deg 360deg)"></div>`);
    } else if (node.kind === "EditBox" && (node.name === "EavesDropForeverExport" || node.name === "EavesDropForeverImport")) {
      const shown = escapeHtml(String(node.text || "").slice(0, 36));
      parts.push(`<div class="fr" style="${style.join(";")};background:#1a1a1c;border-color:${theme.accent};overflow:hidden;color:${theme.text};font-size:11px;padding:2px 4px;box-sizing:border-box">${shown}</div>`);
    } else if (node.kind === "Texture") {
      if (node.texture && !node.color) {
        const look = iconLook(node.texture);
        parts.push(`<div class="icon" style="${style.join(";")};background:${look.bg};color:${look.fg}"><span>${look.glyph}</span></div>`);
      } else {
        const bg = node.color ? rgba(node.color) : "#3a3428";
        parts.push(`<div class="tx" style="${style.join(";")};background:${bg}"></div>`);
      }
    } else if (node.value != null && node.maxv != null) {
      const maxv = Number(node.maxv) || 1;
      const minv = Number(node.minv) || 0;
      const pct = Math.max(0, Math.min(1, ((Number(node.value) || 0) - minv) / Math.max(0.0001, maxv - minv)));
      const fill = node.barColor ? rgba(node.barColor) : theme.accent;
      const fillSafe = node.barColor ? fill : "rgba(90,90,96,0.85)";
      parts.push(`<div class="fr bar" style="${style.join(";")};background:#1a1a1c;border-color:transparent"><div class="fill" style="width:${Math.round(pct * 100)}%;background:${fillSafe}"></div></div>`);
    } else {
      const bg = node.bg ? rgba(node.bg) : (node.name ? theme.bg : "transparent");
      const border = node.border ? rgba(node.border) : "transparent";
      parts.push(`<div class="fr" style="${style.join(";")};background:${bg};border-color:${border}"></div>`);
    }
  }
  const pageW = Math.ceil(Math.max(bounds.maxX + shiftX, clip.x + clip.w) + 16);
  const note = noteLayout(pageW);
  const pageH = Math.ceil(Math.max(bounds.maxY + shiftY, clip.y + clip.h) + note.h + 16);
  note.y = pageH - note.h - 8;
  const html = `<!doctype html>
<html><head><meta charset="utf-8"><style>
html,body{margin:0;background:#0b0c0e;color:${theme.text};font-family:"Liberation Sans",sans-serif}
.stage{position:relative;width:${pageW}px;height:${pageH}px;background:linear-gradient(#1a1c16,#0e100c);overflow:hidden}
.fr{position:absolute;border:1px solid;box-sizing:border-box}
.fs{position:absolute;white-space:pre-wrap;overflow:visible;line-height:1.15}
.tx{position:absolute;border-radius:2px}
.icon{position:absolute;border-radius:3px;border:1px solid rgba(255,255,255,.45);box-sizing:border-box;display:flex;align-items:center;justify-content:center;font-size:10px;font-weight:700;line-height:1;overflow:hidden}
.sweep{position:absolute;border-radius:3px;pointer-events:none}
.bar{overflow:hidden}
.fill{height:100%}
.tag{position:absolute;left:${note.x}px;top:${note.y}px;width:${note.w}px;min-height:${note.h}px;font-size:${note.font}px;color:#d8d2c4;background:rgba(0,0,0,.55);padding:3px 6px;border-radius:3px;white-space:${note.lines > 1 ? "normal" : "nowrap"};box-sizing:border-box;line-height:1.2}
.caption{position:absolute;left:12px;top:8px;font-size:11px;color:${theme.accent};white-space:nowrap}
</style></head>
<body><div class="stage">
<div class="caption">${escapeHtml(scene.title)} · ${escapeHtml(dump.version || "")}</div>
${parts.join("\n")}
<div class="tag">${escapeHtml(NOTE)}</div>
</div></body></html>`;
  return { html, pageW, pageH, note: { x: note.x, y: note.y, w: note.w, h: note.h, text: NOTE } };
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

function chrome() {
  for (const bin of ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser"]) {
    const r = spawnSync("which", [bin], { encoding: "utf8" });
    if (r.status === 0) return bin;
  }
  throw new Error("no headless browser found");
}

const browser = chrome();
const written = [];
const notes = [];
for (const scene of dump.scenes || []) {
  if (!scene.frame) {
    console.error("missing frame for", scene.id);
    continue;
  }
  const rendered = htmlFor(scene);
  const htmlPath = path.join(here, "html", scene.id + ".html");
  const pngPath = path.join(outDir, scene.id + ".png");
  fs.writeFileSync(htmlPath, rendered.html);
  const profile = fs.mkdtempSync(path.join(here, "chrome-"));
  const shot = spawnSync(browser, [
    "--headless=new",
    "--disable-gpu",
    "--no-sandbox",
    "--hide-scrollbars",
    "--no-first-run",
    "--disable-dev-shm-usage",
    `--user-data-dir=${profile}`,
    `--window-size=${rendered.pageW},${rendered.pageH}`,
    `--screenshot=${pngPath}`,
    "file://" + htmlPath,
  ], { encoding: "utf8", timeout: 20000 });
  try { fs.rmSync(profile, { recursive: true, force: true }); } catch (err) { /* chrome may still be flushing */ }
  if (shot.status !== 0) {
    console.error(shot.stderr || shot.stdout);
    throw new Error("chrome failed for " + scene.id);
  }
  written.push(pngPath);
  notes.push({
    file: scene.id + ".png",
    pageW: rendered.pageW,
    pageH: rendered.pageH,
    note: rendered.note,
  });
  console.log("wrote", pngPath);
}
fs.writeFileSync(path.join(outDir, "index.json"), JSON.stringify({ version: dump.version, files: written.map((p) => path.basename(p)) }, null, 2));
fs.writeFileSync(path.join(outDir, "preview-notes.json"), JSON.stringify({ version: dump.version, notes }, null, 2));
