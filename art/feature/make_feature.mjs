// Gráfico de funciones de Google Play (1024x500): docs/store/grafico_1024x500.png
// Uso: node art/feature/make_feature.mjs   (dibuja con Microsoft Edge en modo oculto)
import { readFileSync, writeFileSync, mkdtempSync, existsSync, statSync, rmSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, "../..");
// El Sol con el pico es el mismo dibujo del icono
const emblem = readFileSync(join(root, "art/icon/foreground.svg"), "utf8").replace(/^[\s\S]*?<svg[^>]*>/, "").replace(/<\/svg>\s*$/, "");

let seed = 7;
const rnd = (a = 0, b = 1) => { seed = (seed * 16807) % 2147483647; return a + (b - a) * (seed / 2147483647); };
const times = (n, f) => Array.from({ length: n }, (_, i) => f(i)).join("");

const HORIZON = 332, TOP = 392, FLOOR = 466; // superficie, techo y suelo de la galería

const stars = times(60, () => `<circle cx="${rnd(0, 1024).toFixed(0)}" cy="${rnd(0, 220).toFixed(0)}" r="${rnd(.6, 1.9).toFixed(1)}" fill="#f5ead6" opacity="${rnd(.2, .7).toFixed(2)}"/>`);
const embers = times(34, () => `<circle cx="${rnd(540, 1010).toFixed(0)}" cy="${rnd(20, 325).toFixed(0)}" r="${rnd(1, 2.8).toFixed(1)}" fill="#ffb53a" opacity="${rnd(.35, .9).toFixed(2)}"/>`);

const meander = times(44, i => { const x = i * 24; return `<path d="M${x} 362 V346 H${x + 18} V357 H${x + 8} V352" />`; });

const lamp = x => `<circle cx="${x}" cy="${TOP + 16}" r="42" fill="url(#lamp)"/><path d="M${x} ${TOP}V${TOP + 11}" stroke="#5a2a14" stroke-width="2"/><circle cx="${x}" cy="${TOP + 16}" r="5" fill="#fff2b8"/>`;
const post = x => `<rect x="${x - 5}" y="${TOP}" width="10" height="${FLOOR - TOP}" fill="#7a3d1e"/><path d="M${x - 20} ${TOP + 5}H${x + 20}M${x - 5} ${TOP + 20}L${x - 18} ${TOP + 6}M${x + 5} ${TOP + 20}L${x + 18} ${TOP + 6}" stroke="#7a3d1e" stroke-width="7"/>`;

const miner = (x, flip, pick) => `<g transform="translate(${x},${FLOOR}) scale(${flip ? -1 : 1},1)">
  <rect x="-9" y="-12" width="8" height="12" rx="2" fill="#17233f"/><rect x="2" y="-12" width="8" height="12" rx="2" fill="#17233f"/>
  <rect x="-12" y="-34" width="24" height="25" rx="6" fill="#2f6bc4"/>
  <circle cx="1" cy="-41" r="9.5" fill="#e8b48c"/>
  <path d="M-11 -42 A12 12 0 0 1 13 -42 L17 -42 L17 -39 L-11 -39Z" fill="#f2b134"/>
  <path d="M15 -47 L70 -60 L70 -26Z" fill="url(#beam)"/><circle cx="12" cy="-46" r="3.6" fill="#fff6cf"/>
  ${pick ? `<g transform="translate(12,-24) rotate(35)"><rect x="-2" y="-30" width="4.5" height="36" rx="2" fill="#a06a38"/><path d="M-19 -25 Q0 -41 19 -25 Q0 -33 -19 -25Z" fill="#c3c6ce" stroke="#2a2b30" stroke-width="1.5"/></g>` : ""}
</g>`;
const cart = x => `<g transform="translate(${x},${FLOOR})">
  ${[[-24, -36, 9], [-8, -42, 11], [9, -39, 10], [23, -35, 8]].map(([a, b, r]) => `<path d="M${a - r} ${b + 4}L${a - r * .4} ${b - r * .8}L${a + r * .6} ${b - r * .7}L${a + r} ${b + 3}L${a} ${b + r}Z" fill="#ffd04a" stroke="#c98a1a" stroke-width="1.5"/>`).join("")}
  <path d="M-38 -34H38L30 -8H-30Z" fill="#6c6f7c" stroke="#2a2b30" stroke-width="2.5"/><path d="M-40 -34H40" stroke="#9a9dab" stroke-width="5" stroke-linecap="round"/>
  <circle cx="-18" cy="-5" r="7" fill="#2a2b30"/><circle cx="18" cy="-5" r="7" fill="#2a2b30"/><circle cx="-18" cy="-5" r="2.5" fill="#9a9dab"/><circle cx="18" cy="-5" r="2.5" fill="#9a9dab"/></g>`;
const drill = x => `<g transform="translate(${x},${FLOOR})">
  <rect x="-44" y="-44" width="78" height="32" rx="7" fill="#f2b134" stroke="#5a3a0c" stroke-width="2.5"/>
  <rect x="-30" y="-62" width="38" height="22" rx="6" fill="#f2b134" stroke="#5a3a0c" stroke-width="2.5"/><rect x="-20" y="-57" width="22" height="13" rx="3" fill="#bfeaff"/>
  <path d="M34 -50L92 -28L34 -8Z" fill="#aeb2be" stroke="#2a2b30" stroke-width="2.5" stroke-linejoin="round"/>
  <path d="M46 -45L54 -16M60 -40L67 -21M74 -35L79 -25" stroke="#5c606c" stroke-width="3.5"/>
  <rect x="-48" y="-14" width="86" height="14" rx="7" fill="#2a2b30"/>${[-38, -20, -2, 16, 29].map(a => `<circle cx="${a}" cy="-7" r="4.2" fill="#8a8d99"/>`).join("")}</g>`;
const gem = (x, y, s, a, b) => `<g transform="translate(${x},${y}) scale(${s})"><circle r="22" fill="${a}" opacity=".5" filter="url(#soft)"/><path d="M-9 8L-13 -4L-5 -14L1 -4L9 -17L14 -3L10 9Z" fill="${a}"/><path d="M-5 -14L1 -4L-1 9L-9 8Z M9 -17L10 9L4 9L5 -5Z" fill="${b}"/></g>`;

const headframe = `<g transform="translate(552,${HORIZON + 2})" stroke="#170b08" fill="none" stroke-linecap="round">
  <path d="M-24 0L-8 -78H8L24 0M-19 -26H19M-14 -52H14M-19 -26L14 -52M19 -26L-14 -52" stroke-width="5"/>
  <circle cy="-82" r="13" stroke-width="5" fill="#ffb53a" fill-opacity=".35"/><path d="M-13 -82H13M0 -95V-69" stroke-width="2.5"/></g>`;

const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="500" viewBox="0 0 1024 500">
<defs>
  <filter id="soft" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="9"/></filter>
  <linearGradient id="fsky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#25101c"/><stop offset=".5" stop-color="#6d231c"/><stop offset=".85" stop-color="#c2572a"/><stop offset="1" stop-color="#e98b3f"/></linearGradient>
  <radialGradient id="fhalo" gradientUnits="userSpaceOnUse" cx="786" cy="178" r="340"><stop offset="0" stop-color="#ffb04a" stop-opacity=".85"/><stop offset=".45" stop-color="#ff7a2a" stop-opacity=".35"/><stop offset="1" stop-color="#ff7a2a" stop-opacity="0"/></radialGradient>
  <linearGradient id="shade" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#170810" stop-opacity=".72"/><stop offset=".6" stop-color="#170810" stop-opacity="0"/></linearGradient>
  <linearGradient id="soil" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b9582d"/><stop offset="1" stop-color="#6b2a17"/></linearGradient>
  <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff3c0"/><stop offset=".5" stop-color="#ffc84a"/><stop offset="1" stop-color="#f08a24"/></linearGradient>
  <radialGradient id="lamp"><stop offset="0" stop-color="#ffdf8a" stop-opacity=".75"/><stop offset="1" stop-color="#ffb53a" stop-opacity="0"/></radialGradient>
  <linearGradient id="beam" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff2b8" stop-opacity=".6"/><stop offset="1" stop-color="#fff2b8" stop-opacity="0"/></linearGradient>
</defs>
<rect width="1024" height="500" fill="url(#fsky)"/>${stars}
<rect width="1024" height="500" fill="url(#fhalo)"/>
<path d="M0 306 Q90 262 190 296 T400 290 T600 300 T820 292 T1024 284 V350 H0Z" fill="#3a1512"/>
<g transform="translate(786,178) scale(1.32) translate(-210,-220)">${emblem}</g>${embers}
<rect width="1024" height="${HORIZON}" fill="url(#shade)"/>
${headframe}
<path d="M0 ${HORIZON} Q130 ${HORIZON - 8} 260 ${HORIZON} T520 ${HORIZON} T780 ${HORIZON} T1024 ${HORIZON} V500 H0Z" fill="url(#soil)"/>
<path d="M0 ${HORIZON} Q130 ${HORIZON - 8} 260 ${HORIZON} T520 ${HORIZON} T780 ${HORIZON} T1024 ${HORIZON}" fill="none" stroke="#170b08" stroke-width="5"/>
<g fill="none" stroke="#2a100a" stroke-width="3.2">${meander}</g>
<rect x="536" y="${HORIZON}" width="32" height="70" fill="#170b08"/><path d="M552 ${HORIZON - 70}V${TOP}" stroke="#a88a6a" stroke-width="2"/>
<rect x="-10" y="${TOP}" width="1044" height="${FLOOR - TOP}" fill="#170b08"/>
${[70, 250, 430, 640, 820, 985].map(post).join("")}${[160, 340, 552, 730, 902].map(lamp).join("")}
<path d="M0 ${TOP}H536M568 ${TOP}H1024" stroke="#7a3d1e" stroke-width="6"/><path d="M0 ${FLOOR}H1024" stroke="#7a3d1e" stroke-width="6"/>
${miner(130, false, true)}${gem(196, FLOOR - 14, 1.1, "#6fd3ff", "#d8f6ff")}${cart(322)}${miner(394, true, false)}${miner(520, false, true)}${gem(588, FLOOR - 13, 1, "#ff7ac0", "#ffd0ea")}${cart(706)}${drill(884)}
${gem(60, 484, .55, "#ffc04a", "#fff2b8")}${gem(470, 484, .55, "#6fd3ff", "#d8f6ff")}${gem(800, 484, .55, "#ff7ac0", "#ffd0ea")}
<g font-family="Georgia, 'Times New Roman', serif" font-weight="700" paint-order="stroke" stroke="#1c0a08" stroke-linejoin="round">
  <text x="52" y="136" font-size="104" textLength="446" lengthAdjust="spacingAndGlyphs" stroke-width="14" fill="url(#gold)">EMBERS</text>
  <text x="54" y="218" font-size="71" textLength="444" lengthAdjust="spacingAndGlyphs" stroke-width="12" fill="url(#gold)">OF THE SUN</text>
</g>
<path d="M56 262H150M402 262H496" stroke="#f2b134" stroke-width="3"/>
<text x="276" y="273" text-anchor="middle" font-family="'Segoe UI', Arial, sans-serif" font-weight="700" font-size="32" letter-spacing="6" fill="#fbeed8" paint-order="stroke" stroke="#1c0a08" stroke-width="6">IDLE MINER</text>
</svg>`;

const dir = mkdtempSync(join(tmpdir(), "feature-"));
const html = join(dir, "feature.html");
writeFileSync(html, `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;background:#170b08;overflow:hidden}svg{display:block}</style>${svg}`);
const edge = ["C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe", "C:/Program Files/Microsoft/Edge/Application/msedge.exe"].find(existsSync);
const out = join(root, "docs/store/grafico_1024x500.png");
rmSync(out, { force: true });
execFileSync(edge, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1", "--no-first-run",
  `--user-data-dir=${join(dir, "perfil")}`, "--window-size=1024,500", `--screenshot=${out}`, pathToFileURL(html).href], { stdio: "ignore", timeout: 45000 });
// Edge puede devolver el control antes de terminar de escribir
for (let i = 0; i < 100 && !(existsSync(out) && statSync(out).size > 0); i++) await new Promise(r => setTimeout(r, 200));
await new Promise(r => setTimeout(r, 300));
const png = readFileSync(out);
console.log(out, `${png.readUInt32BE(16)}x${png.readUInt32BE(20)}`, png[25] === 2 ? "RGB (sin transparencia)" : `tipo de color ${png[25]}`, `${(png.length / 1024).toFixed(0)} KB`);
