/* Hireloot —— 冒险群岛：按每天完成的任务数画一张像素小岛地图（类似 GitHub 的贡献格子）
 * 每天一格，一列是一周（周日在上）。有完成任务的日子是陆地，相邻的陆地会自动连成一座岛。
 * 档位：0 大海 / 1 沙洲 / 2-3 草岛 / 4-5 森林 / 6+ 宝藏
 * 原生 app 的 apple/Hireloot/UI/IslandMap.swift 是同一套算法，改这里要一起改那边；
 * ART 里的图案会被 apple/tools/export-game-data.js 导出到 GameData.json。 */
(function () {
  'use strict';
  const N = 12; // 每格 12×12 个像素
  const ART = {
    // 档位门槛：完成数 >= 这个数就到下一档
    levels: [1, 2, 4, 6],
    pal: {
      W: '#1d3384', V: '#2a46a6', w: '#4a6fd0', f: '#a9c6ff', F: '#d8e6ff',
      s: '#f0d58a', S: '#cfae5e', q: '#fff1c4', c: '#8a5426', C: '#5a3214',
      g: '#4fae4c', G: '#79d064', h: '#33873a', T: '#2c7a3a', t: '#4fb04c', u: '#8fe07a', b: '#7a4a22',
      k: '#0c0b16', y: '#ffcf4a', Y: '#fff4c2', B: '#a0622d', p: '#ffd6f0', x: '#ffffff'
    },
    tree: ['...kkkk...', '..kuttTk..', '.kuttTTTk.', 'kutttTTTTk', 'ktttTTTTTk', 'kTTTTTTThk', '.kTThhThk.', '..kkbbkk..', '....bb....', '...kbbk...'],
    palm: ['.kk..kk.', 'kttkkttk', '.kkttkk.', '..kbbk..', '...kb...', '...kb...', '..kbk...', '.kkkk...'],
    chest: ['..kkkkkk..', '.kBBBBBBk.', 'kBYyyyyBBk', 'kkkkyykkkk', 'kBBkYykBBk', 'kBBBkkBBBk', 'kBBBBBBBBk', '.kkkkkkkk.']
  };

  // 32 位整数哈希（Swift 那边用 UInt32 的 &* 算出同样的结果），用来给每格挑浪花/装饰的位置
  function hash(a, b, c) {
    let h = (Math.imul(a, 374761393) + Math.imul(b, 668265263) + Math.imul(c, 1442695041)) >>> 0;
    h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0;
    return (h ^ (h >>> 16)) >>> 0;
  }
  function level(n) { let lv = 0; ART.levels.forEach((min) => { if (n >= min) lv++; }); return lv; }

  function stamp(px, art, ox, oy) {
    art.forEach((row, y) => [...row].forEach((ch, x) => {
      if (ch !== '.' && px[oy + y] && px[oy + y][ox + x] !== undefined) px[oy + y][ox + x] = ch;
    }));
  }

  // 一格的像素图。nb 是八个方向邻居的档位（t b l r tl tr bl br），超出地图算大海
  function tile(lv, nb, seed) {
    const land = (l) => l > 0;
    const px = Array.from({ length: N }, () => Array(N).fill('W'));
    if (!land(lv)) {
      // 海浪
      const r = seed % 5;
      const waves = [[2 + r % 3, 2], [7, 4 + r % 2], [3, 8], [8 + r % 2, 9]];
      waves.slice(0, 2 + seed % 3).forEach(([x, y]) => { px[y][x] = 'w'; px[y][x + 1] = 'w'; px[y - 1][x + 2] = 'w'; });
      // 靠岸的一侧有白色浪花
      for (let i = 0; i < N; i++) {
        if (land(nb.t)) { px[0][i] = 'f'; if ((i + seed) % 3 === 0) px[1][i] = 'F'; }
        if (land(nb.b)) px[N - 1][i] = (i + seed) % 2 ? 'f' : 'V';
        if (land(nb.l)) { px[i][0] = 'f'; if ((i + seed) % 3 === 0) px[i][1] = 'F'; }
        if (land(nb.r)) { px[i][N - 1] = 'f'; if ((i + seed) % 3 === 1) px[i][N - 2] = 'F'; }
      }
      if (land(nb.tl) && !land(nb.t) && !land(nb.l)) px[0][0] = 'f';
      if (land(nb.tr) && !land(nb.t) && !land(nb.r)) px[0][N - 1] = 'f';
      if (land(nb.bl) && !land(nb.b) && !land(nb.l)) px[N - 1][0] = 'f';
      if (land(nb.br) && !land(nb.b) && !land(nb.r)) px[N - 1][N - 1] = 'f';
      return px.map((row) => row.join(''));
    }
    const sandy = lv === 1;
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const v = hash(x, y, seed) % 23;
      px[y][x] = sandy ? (v === 0 ? 'S' : v === 1 ? 'q' : 's') : (v === 0 ? 'G' : v === 1 ? 'h' : 'g');
    }
    const T = !land(nb.t), B = !land(nb.b), L = !land(nb.l), R = !land(nb.r);
    if (sandy) {
      if (T) for (let i = 0; i < N; i++) px[0][i] = 'q';
      if (B) for (let i = 0; i < N; i++) { px[N - 2][i] = 'S'; px[N - 1][i] = 'c'; }
    } else {
      // 朝海的一边是两格宽的沙滩，南边是悬崖
      for (let i = 0; i < N; i++) {
        if (T) { px[0][i] = 's'; px[1][i] = 's'; }
        if (L) { px[i][0] = 's'; px[i][1] = 's'; }
        if (R) { px[i][N - 1] = 's'; px[i][N - 2] = 's'; }
        if (B) { px[N - 3][i] = 's'; px[N - 2][i] = 'c'; px[N - 1][i] = 'C'; }
      }
      for (let i = 0; i < N; i++) {
        if (T && px[2][i] === 'g' && i % 3) px[2][i] = 'h';
        if (B && px[N - 4][i] === 'g') px[N - 4][i] = 'h';
      }
      // 挨着沙洲的一边撒点沙子，过渡自然些
      for (let i = 0; i < N; i++) {
        if (nb.t === 1 && (i + seed) % 2 === 0 && px[0][i] === 'g') px[0][i] = 's';
        if (nb.b === 1 && (i + seed) % 2 === 1 && px[N - 1][i] !== 'C') px[N - 1][i] = 's';
        if (nb.l === 1 && (i + seed) % 2 === 0) px[i][0] = 's';
        if (nb.r === 1 && (i + seed) % 2 === 1) px[i][N - 1] = 's';
      }
    }
    // 外圆角
    if (T && L) { px[0][0] = 'W'; px[0][1] = 'f'; px[1][0] = 'f'; }
    if (T && R) { px[0][N - 1] = 'W'; px[0][N - 2] = 'f'; px[1][N - 1] = 'f'; }
    if (B && L) { px[N - 1][0] = 'W'; px[N - 2][0] = 'W'; px[N - 1][1] = 'W'; }
    if (B && R) { px[N - 1][N - 1] = 'W'; px[N - 2][N - 1] = 'W'; px[N - 1][N - 2] = 'W'; }
    // 内角：两边是陆地、斜对角是海
    if (!T && !L && !land(nb.tl)) px[0][0] = 'W';
    if (!T && !R && !land(nb.tr)) px[0][N - 1] = 'W';
    if (!B && !L && !land(nb.bl)) px[N - 1][0] = 'C';
    if (!B && !R && !land(nb.br)) px[N - 1][N - 1] = 'C';
    // 装饰
    const cy = B ? 0 : 1;
    if (lv === 1) {
      const x = 3 + seed % 5, y = 3 + (seed >> 3) % 4;
      px[y][x] = 'Y'; px[y][x + 1] = 'S';
      if (seed % 3 === 0) px[y + 3][x - 1] = 'p';
    } else if (lv === 2) {
      const a = hash(seed, 1, 0) % 7 + 2, b = hash(seed, 2, 0) % 5 + 3;
      px[b][a] = 'G'; px[b - 1][a] = 'u'; px[b][a + 1] = 'G';
      const c = hash(seed, 3, 0) % 6 + 3, d = hash(seed, 4, 0) % 4 + 5;
      if (seed % 2) { px[d][c] = 'p'; px[d - 1][c] = 'x'; px[d][c + 1] = 'h'; } else { px[d][c] = 'y'; px[d][c + 1] = 'h'; }
    } else if (lv === 3) {
      if (seed % 4 === 0) stamp(px, ART.palm, 2 + seed % 2, cy + 1);
      else stamp(px, ART.tree, 1 + seed % 2, cy);
    } else {
      stamp(px, ART.chest, 1, cy + 2);
      px[cy + 1][seed % 2 ? 9 : 1] = 'Y';
    }
    return px.map((row) => row.join(''));
  }

  const dayNum = (s) => { const [y, m, d] = s.split('-').map(Number); return Math.round(Date.UTC(y, m - 1, d) / 864e5); };
  const fromNum = (n) => { const d = new Date(n * 864e5); const p = (v) => String(v).padStart(2, '0'); return `${d.getUTCFullYear()}-${p(d.getUTCMonth() + 1)}-${p(d.getUTCDate())}`; };

  // 地图数据：weeks 列，最后一列是今天所在的周；今天之后的格子是 future
  function layout(counts, today, weeks) {
    const t = dayNum(today), dow = new Date(t * 864e5).getUTCDay();
    const start = t - dow - (weeks - 1) * 7;
    const cols = [];
    for (let c = 0; c < weeks; c++) {
      const col = [];
      for (let r = 0; r < 7; r++) {
        const n = start + c * 7 + r, date = fromNum(n), future = n > t;
        col.push({ date, n, future, today: n === t, count: future ? 0 : (counts[date] || 0), lv: future ? 0 : level(counts[date] || 0) });
      }
      cols.push(col);
    }
    const at = (c, r) => (cols[c] && r >= 0 && r < 7 ? cols[c][r].lv : 0);
    cols.forEach((col, c) => col.forEach((cell, r) => {
      cell.nb = { t: at(c, r - 1), b: at(c, r + 1), l: at(c - 1, r), r: at(c + 1, r), tl: at(c - 1, r - 1), tr: at(c + 1, r - 1), bl: at(c - 1, r + 1), br: at(c + 1, r + 1) };
      cell.seed = hash(cell.n, 7, 0) % 997;
    }));
    // 月份标在这个月第一个周日所在的列
    const months = [];
    cols.forEach((col, c) => { const d = Number(col[0].date.slice(8)); if (d <= 7) months.push({ col: c, month: Number(col[0].date.slice(5, 7)) }); });
    // 连续天数：从今天往前数（今天还没完成就从昨天开始数）
    let streak = 0;
    for (let n = counts[today] ? t : t - 1; counts[fromNum(n)]; n--) streak++;
    // 最大的岛（上下左右相连的陆地格数）
    let biggest = 0; const seen = new Set();
    cols.forEach((col, c) => col.forEach((cell, r) => {
      if (!cell.lv || seen.has(c * 7 + r)) return;
      let size = 0; const stack = [[c, r]]; seen.add(c * 7 + r);
      while (stack.length) {
        const [x, y] = stack.pop(); size++;
        [[1, 0], [-1, 0], [0, 1], [0, -1]].forEach(([dx, dy]) => {
          const nx = x + dx, ny = y + dy;
          if (at(nx, ny) && !seen.has(nx * 7 + ny)) { seen.add(nx * 7 + ny); stack.push([nx, ny]); }
        });
      }
      biggest = Math.max(biggest, size);
    }));
    const total = cols.flat().reduce((s, cell) => s + cell.count, 0);
    return { cols, months, streak, biggest, total };
  }

  // 图例：每一档画一座 2×2 的小岛，从一片海慢慢长成带宝箱的岛
  const LEGEND = [[[0, 0], [0, 0]], [[1, 0], [0, 0]], [[2, 1], [0, 0]], [[3, 2], [1, 2]], [[3, 4], [2, 3]]];
  function legendTiles(lv) {
    const g = [[0, 0, 0, 0], [0, ...LEGEND[lv][0], 0], [0, ...LEGEND[lv][1], 0], [0, 0, 0, 0]];
    const at = (c, r) => g[r][c];
    const out = [];
    for (let r = 1; r < 3; r++) for (let c = 1; c < 3; c++) {
      out.push(tile(g[r][c], { t: at(c, r - 1), b: at(c, r + 1), l: at(c - 1, r), r: at(c + 1, r), tl: at(c - 1, r - 1), tr: at(c + 1, r - 1), bl: at(c - 1, r + 1), br: at(c + 1, r + 1) }, hash(c, r, lv * 13) % 997));
    }
    return out;
  }
  const RANGES = ['0', '1', '2-3', '4-5', '6+'];

  // ============ 网页渲染 ============
  // h: { t, sprite, lang }；counts: { 'YYYY-MM-DD': 完成数 }
  function render(el, h, counts, today) {
    // 能放下几周：按内容区宽度算（日志页隐藏时它的宽度是 0，所以量外层 .content）
    const box = document.querySelector('.content');
    const w = (box && box.clientWidth) || 800;
    const narrow = w < 560;
    const weeks = Math.max(8, Math.min(53, Math.floor((w - (narrow ? 128 : 170)) / 24)));
    el.dataset.weeks = weeks;
    const m = layout(counts, today, weeks);
    const svg = (rows) => h.sprite(rows, ART.pal, 2);
    const num = (key, n) => `<span>${h.t(key, { n: `<b>${n}</b>` })}</span>`;
    const flame = `<span class="ico">${h.sprite(['...r...', '..rr...', '..ryr..', '.ryyr.r', '.ryyyrr', 'ryywyyr', 'ryywwyr', '.ryyyr.'], { r: '#ff6b3c', y: '#ffcf4a', w: '#fff4c2' }, 2)}</span>`;
    const monthNames = h.t('log.mapMonths');
    const days = h.t('log.mapDays');
    const names = h.t('log.mapLevels');
    let todayCol = 0, todayRow = 0;
    const cells = m.cols.map((col, c) => col.map((cell, r) => {
      if (cell.today) { todayCol = c; todayRow = r; }
      const tip = cell.future ? '' : ` title="${cell.date} · ${h.t('log.mapDone', { n: cell.count })}"`;
      return `<i class="ic${cell.today ? ' today' : ''}${cell.future ? ' future' : ''}"${tip}>${svg(tile(cell.lv, cell.nb, cell.seed))}</i>`;
    }).join('')).join('');
    el.innerHTML = `
      <div class="panel-head"><h2>${h.t('log.mapTitle')}</h2>
        <div class="isl-stats">
          <span class="isl-stat">${num('log.mapDone', m.total)}</span>
          <span class="isl-stat hot">${flame}${num('log.mapStreak', m.streak)}</span>
          <span class="isl-stat">${num('log.mapIsland', m.biggest)}</span>
        </div></div>
      <div class="isl-wrap">
        <div class="isl-days">${days.map((d) => `<span>${d}</span>`).join('')}</div>
        <div class="isl-main">
          <div class="isl-months">${m.months.map((x) => `<span style="left:${x.col * 24}px">${monthNames[x.month - 1]}</span>`).join('')}</div>
          <div class="isl-board">
            <div class="isl-frame"><div class="isl-grid">${cells}</div></div>
            <div class="isl-tag" style="top:${todayRow * 24 + 3}px;left:${(todayCol + 1) * 24 + 16}px"><span class="arr"></span>${h.t('log.mapToday')}</div>
          </div>
        </div>
      </div>
      <div class="isl-legend">${[0, 1, 2, 3, 4].map((lv) => `<div class="lg-step"><div class="lg-isl">${legendTiles(lv).map((rows) => `<i>${svg(rows)}</i>`).join('')}</div><small>${names[lv]}<em>${RANGES[lv]}</em></small></div>`).join('<span class="lg-arrow">▶</span>')}</div>`;
  }

  window.HirelootIslands = { ART, N, hash, level, tile, layout, legendTiles, RANGES, render };
})();
