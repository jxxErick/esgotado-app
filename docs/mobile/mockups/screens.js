// The drawings of the phone app, one board per hash (#escolher, #fila…). How to render them: README.md, beside this file.

const icon = (name, size = 24) =>
  `<svg class="icon" width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true">${ICONS[name]}</svg>`;

const ICONS = {
  poster: '<path d="M5 3.5h14v17H5z"/><path d="M8.5 8h7M8.5 11.5h7M8.5 16h3.5"/>',
  ticket:
    '<path d="M3 6.5h18v3.4a2.2 2.2 0 0 0 0 4.2v3.4H3v-3.4a2.2 2.2 0 0 0 0-4.2z"/><path d="M14.5 9.5v1M14.5 13.5v1"/>',
  person: '<circle cx="12" cy="8" r="4"/><path d="M4.5 20c.8-4 3.7-5.5 7.5-5.5s6.7 1.5 7.5 5.5"/>',
  scan: '<path d="M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M4 12h16"/>',
  search: '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5 21 21"/>',
  pin: '<path d="M12 21s7-6.2 7-11.5a7 7 0 0 0-14 0C5 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>',
  back: '<path d="M15 4.5 7.5 12l7.5 7.5"/>',
  arrow: '<path d="M20 12H4.5M11 5l-7 7 7 7"/>',
  next: '<path d="m9 5 7 7-7 7"/>',
  down: '<path d="m6 9.5 6 6 6-6"/>',
  up: '<path d="m6 14.5 6-6 6 6"/>',
  close: '<path d="M5.5 5.5l13 13M18.5 5.5l-13 13"/>',
  share: '<path d="M12 15V3.5M8 7l4-3.7L16 7"/><path d="M7.5 10.5H5v10h14v-10h-2.5"/>',
  bell: '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 2h-15z"/><path d="M10 21h4"/>',
  copy: '<path d="M8.5 8.5h11v12h-11z"/><path d="M15.5 5.5v-2h-11v12h2"/>',
  bank: '<path d="M4 9.5 12 4l8 5.5zM6 12.5v5M10 12.5v5M14 12.5v5M18 12.5v5M4 20.5h16"/>',
  flash: '<path d="M13 2.5 5.5 13.5H11l-1 8 8.5-11.5H13z"/>',
  check: '<path d="m5 12.5 4.8 4.8L19.5 7.5"/>',
  cross: '<path d="m6.5 6.5 11 11M17.5 6.5l-11 11"/>',
  offline: '<path d="M3 3l18 18M8.5 6.2A6 6 0 0 1 17.5 10a4.2 4.2 0 0 1 2.3 6.8M15 18.5H7a4.5 4.5 0 0 1-1-8.9"/>',
  plane: '<path d="M12 3v18M12 9l9 5M12 9l-9 5M12 18l3.5 2.5M12 18l-3.5 2.5"/>',
  list: '<path d="M8.5 6h12M8.5 12h12M8.5 18h12M3.5 6h.1M3.5 12h.1M3.5 18h.1"/>',
};

/** The mark inside a seat, the same as on the site. */
const seat = (state, number = '') =>
  `<b class="seat seat--${state}">${
    { chosen: icon('check', 18), sold: icon('cross', 16), held: '' }[state] ?? number
  }</b>`;

const key = (state, word) =>
  `<span class="row tiny" style="gap:5px"><b class="seat seat--key seat--${state}">${
    { chosen: icon('check', 11), sold: icon('cross', 11) }[state] ?? ''
  }</b>${word}</span>`;

const poster = (lines, max = 400, extra = '') =>
  `<div class="poster" data-max="${max}" style="${extra}">${lines.map((line) => `<span>${line}</span>`).join('')}</div>`;

const qr = ({ size, d }, pixels) =>
  `<svg width="${pixels}" height="${pixels}" viewBox="-3 -3 ${size + 6} ${size + 6}" shape-rendering="crispEdges" style="background:#fff;display:block"><path d="${d}"/></svg>`;

const signal =
  '<svg width="18" height="12" viewBox="0 0 18 12" fill="currentColor"><path d="M0 8h3v4H0zM5 5.5h3V12H5zM10 3h3v9h-3zM15 0h3v12h-3z"/></svg>';
const battery =
  '<svg width="27" height="13" viewBox="0 0 27 13"><rect x=".7" y=".7" width="22.6" height="11.6" rx="3.5" fill="none" stroke="currentColor" stroke-width="1.3"/><rect x="2.5" y="2.5" width="15" height="8" rx="2" fill="currentColor"/><path d="M25 4.5v4" stroke="currentColor" stroke-width="1.6"/></svg>';

const status = (time, network = signal) =>
  `<div class="status"><span>${time}</span><span>${network}${battery}</span></div>`;

const TABS = [
  ['poster', 'Eventos'],
  ['ticket', 'Ingressos'],
  ['person', 'Conta'],
];

const tabs = (selected, all = TABS) =>
  `<div class="tabs">${all
    .map(
      ([name, label]) =>
        `<div class="${label === selected ? 'on' : ''}"><span class="pill">${icon(name, 25)}</span>${label}</div>`,
    )
    .join('')}</div>`;

const pending = (name, title, detail, clock) =>
  `<div class="pending"><span class="mark">${icon(name, 24)}</span><span class="grow"><b>${title}</b><small>${detail}</small></span><span class="clock">${clock}</span></div>`;

const event = ({ lines, when, where, price, line, day, month, hour, max = 58 }) => `
  <div class="event">
    <div class="main">
      ${poster(lines, max)}
      <div class="small strong">${when}</div>
      <div class="small soft">${where}</div>
      <div class="row small" style="gap:8px;margin-top:3px"><span>a partir de <b>${price}</b></span>${
        line ? '<span class="badge badge--amber">Com fila</span>' : ''
      }</div>
    </div>
    <div class="stub"><span class="day">${day}</span><span class="month">${month}</span><span class="hour">${hour}</span></div>
  </div>`;

const EVENTS = [
  {
    lines: ['Noite do Rock'],
    when: 'Sábado, 16 de janeiro',
    where: 'Arena Recife, Recife',
    price: 'R$ 120,00',
    line: true,
    day: 16,
    month: 'Jan',
    hour: '21:00',
  },
  {
    lines: ['Sarau de', 'Domingo'],
    when: 'Domingo, 24 de janeiro',
    where: 'Casa da Praça, Olinda',
    price: 'R$ 30,00',
    day: 24,
    month: 'Jan',
    hour: '17:00',
    max: 52,
  },
  {
    lines: ['Riso Solto'],
    when: 'Sexta, 29 de janeiro',
    where: 'Teatro da Esquina, Recife',
    price: 'R$ 45,00',
    day: 29,
    month: 'Jan',
    hour: '20:30',
  },
  {
    lines: ['Festival da', 'Varanda'],
    when: 'Sábado, 20 de fevereiro',
    where: 'Parque do Cais, Recife',
    price: 'R$ 80,00',
    day: 20,
    month: 'Fev',
    hour: '15:00',
  },
];

const showcase = (bar = '') => `
  <div class="body" style="gap:12px">
    <div class="row between" style="padding-top:4px">
      <span class="display" style="font-size:42px">Esgotado</span>
      <span class="chip">${icon('pin', 17)}Recife${icon('down', 15)}</span>
    </div>
    <div class="field soft">${icon('search', 20)}Banda, peça, festival…</div>
    <div class="chips">
      <span class="chip chip--on">Tudo</span><span class="chip">Show</span><span class="chip">Festival</span>
      <span class="chip">Teatro</span><span class="chip">Comédia</span>
    </div>
    ${EVENTS.map(event).join('')}
  </div>${bar}`;

// ---------- T3 ----------

const sector = (name, free, price, last) => `
  <div class="row between" style="padding:11px 0;${last ? '' : 'border-bottom:1px solid var(--line)'}">
    <span><b class="strong">${name}</b><br><span class="small soft">${free}</span></span>
    <span class="row" style="gap:6px"><b class="strong">${price}</b><span class="soft">${icon('next', 18)}</span></span>
  </div>`;

const eventPage = `
  <div style="background:var(--vermilion);color:#fff">
    ${status('10:03')}
    <div class="nav"><span class="side" style="color:#fff">${icon('back', 26)}</span><span class="title"></span><span class="side" style="color:#fff">${icon('share', 25)}</span></div>
    <div style="padding:2px 16px 22px">
      ${poster(['Noite do', 'Rock'], 260)}
      <div class="row between baseline" style="margin-top:16px;font:800 25px/1 var(--display);font-stretch:74%;text-transform:uppercase"><span>Sáb 16 jan</span><span>21:00</span></div>
    </div>
  </div>
  <div style="position:relative;height:0"><i style="position:absolute;top:-12px;left:-12px;width:24px;height:24px;border-radius:50%;background:var(--paper)"></i><i style="position:absolute;top:-12px;right:-12px;width:24px;height:24px;border-radius:50%;background:var(--paper)"></i><i style="position:absolute;top:-1px;right:18px;left:18px;border-top:2px dashed var(--paper)"></i></div>
  <div class="body" style="gap:10px;padding-top:15px">
    <div class="row" style="align-items:flex-start">
      <span class="grow"><b class="strong">Arena Recife</b><br><span class="small soft">Av. do Cais, 500, Recife</span></span>
      <span class="link small" style="padding-top:2px">Ver no mapa</span>
    </div>
    <div class="rule"></div>
    <div>
      ${sector('Camarote', '14 livres', 'R$ 320,00')}
      ${sector('Cadeira Inferior', '132 livres', 'R$ 180,00')}
      ${sector('Cadeira Superior', '418 livres', 'R$ 120,00', true)}
    </div>
  </div>
  <div class="sheet" style="margin:0">
    <div class="button button--primary">Entrar na fila</div>
    <div class="small soft" style="margin-top:9px;text-align:center">Você escolhe os assentos na sua vez.</div>
  </div>`;

// ---------- T4 ----------

/** One sector, for the map, for its small copy and for the list: x sold, h held, c chosen, . free. */
const SECTOR = {
  A: 'xxhxxxxhxxxxxhxxxxxx',
  B: 'xx.xxxhxxxxhxxxx.xxx',
  C: '.x....cc.xxx.xx..x.x',
  D: 'hh.x.....xhxx..x..xx',
  E: '....hh...xxxx.x...x.',
  F: '..xx...h.xx.x..h....',
  G: 'x......xxxxx....xx..',
  H: '...h.....x.xx....x..',
  I: '......x...x.......h.',
  J: 'x.x....xx.x...x....x',
  K: 'xxx......xx..x.x..xx',
  L: 'xx.xx...xx.xx..xxxxx',
  M: 'xxx..xx.x.xx.xx.xxxx',
  N: 'xxxxxx.xxxx.xxxxxxxx',
};
const STATES = { x: 'sold', h: 'held', c: 'chosen', '.': 'free' };
const freeSeats = (row) => [...SECTOR[row]].filter((mark) => mark === '.').length;

const overview = `<div class="overview">${Object.values(SECTOR)
  .map((line) => `<i>${[...line].map((mark) => `<b class="${STATES[mark]}"></b>`).join('')}</i>`)
  .join('')}</div>`;

const seatMap = `
  <div class="map">
    <div class="stage">Palco</div>
    <div class="seats">${Object.values(SECTOR)
      .map((line) => `<div class="line">${[...line].map((mark, at) => seat(STATES[mark], at + 1)).join('')}</div>`)
      .join('')}</div>
    <div class="letters">${Object.keys(SECTOR)
      .map((row) => `<span>${row}</span>`)
      .join('')}</div>
  </div>`;

const seatPage = `
  ${status('10:22')}
  <div class="nav"><span class="side">${icon('back', 26)}</span><span class="title">Noite do Rock</span><span class="side small" style="color:var(--green);font-weight:600;gap:5px;padding-right:8px;white-space:nowrap"><i style="width:8px;height:8px;border-radius:50%;background:currentColor"></i>Ao vivo</span></div>
  <div class="body" style="gap:10px">
    <div class="strip"><span>Seu passe vale por mais</span><span class="clock" style="font-size:23px">12:48</span></div>
    <div class="chips"><span class="chip" style="margin-left:-68px">Camarote</span><span class="chip chip--on">Cadeira Inferior, R$ 180</span><span class="chip">Cadeira Superior</span></div>
    ${seatMap}
    <div class="sheet" style="display:grid;gap:11px;margin-top:-10px">
      <div class="row between tiny" style="gap:4px">${key('free', 'Livre')}${key('chosen', 'Sua escolha')}${key('held', 'Reservado')}${key('sold', 'Vendido')}</div>
      <div class="row between"><span class="row" style="gap:13px">${overview}<span><b class="strong">C7 e C8</b><br><span class="small soft">2 de até 4 assentos</span></span></span><span class="row link" style="gap:7px">${icon('list', 20)}Ver em lista</span></div>
      <div class="button button--primary">Reservar 2 assentos</div>
    </div>
  </div>`;

// ---------- the waiting room ----------

const waitingRoom = `
  ${status('10:04')}
  <div class="nav"><span class="side">${icon('arrow')}</span><span class="title">Fila virtual</span></div>
  <div class="body" style="padding-bottom:50px">
    <div class="paper" style="--cut:416px;flex:1">
      <div style="display:grid;gap:12px;height:416px;align-content:start;padding:22px 22px 0">
        <div class="section" style="font-size:25px">Noite do Rock</div>
        <div class="soft">Sábado, 16 de janeiro, 21:00</div>
        <div style="margin-top:12px">Você é o</div>
        ${poster(['4.812º'], 170, 'line-height:.8')}
        <div>da fila</div>
        <div style="height:12px;margin-top:6px;border:1.5px solid var(--ink);border-radius:2px"><div style="width:4%;height:100%;background:var(--vermilion)"></div></div>
        <div class="row between small"><span>4.811 pessoas na sua frente</span><span class="soft">andou 188</span></div>
      </div>
      <div style="display:grid;gap:14px;align-content:center;flex:1;padding:20px 22px">
        <div class="row between"><span>Sua vez, por volta das<br><span class="small soft">daqui a uns 16 minutos</span></span><span class="display" style="font-size:62px">10:20</span></div>
        <div class="button button--primary">${icon('bell', 22)}Avise quando for a minha vez</div>
        <div class="small soft">Pode fechar o app: seu lugar continua guardado.</div>
      </div>
    </div>
  </div>`;

const lockScreen = `
  <div style="position:absolute;inset:0;background:linear-gradient(168deg,#3a4a58,#20272e 55%,#171b1f)"></div>
  <div style="position:relative;color:#fff;display:contents">
    <div class="status" style="position:relative;color:#fff"><span></span><span>${signal}${battery}</span></div>
    <div style="position:relative;padding:74px 26px 0;color:#fff">
      <div style="font-size:92px;font-weight:300;line-height:1">10:20</div>
      <div style="margin-top:6px;font-size:18px">sáb., 5 de dezembro</div>
    </div>
    <div style="position:relative;margin:54px 14px 0;padding:16px;border-radius:26px;background:#f1f1ee;color:#1b1b1b">
      <div class="row small" style="gap:9px"><span style="display:grid;width:24px;height:24px;place-items:center;border-radius:50%;background:var(--vermilion);color:#fff">${icon('ticket', 16)}</span><span>Esgotado</span><span style="color:#5f5f5a">agora</span></div>
      <div style="margin:11px 0 3px;font-size:17px;font-weight:700">Chegou a sua vez: Noite do Rock</div>
      <div style="color:#3e3e3a">Você tem até as 10:35 para escolher e reservar.</div>
      <div style="margin-top:15px;color:var(--vermilion-deep);font-weight:700">Escolher assentos</div>
    </div>
  </div>
  <div class="home" style="color:#fff"></div>`;

const pick = (number, on) =>
  `<span style="display:flex;width:53px;height:48px;align-items:center;justify-content:center;gap:1px;border:2px solid ${on ? 'var(--vermilion)' : 'var(--green)'};border-radius:8px;background:${on ? 'var(--vermilion)' : '#fff'};color:${on ? '#fff' : 'inherit'};font-weight:700">${on ? icon('check', 17) : ''}${number}</span>`;

const listLine = (row, open) => {
  const free = freeSeats(row);
  const seats = [...SECTOR[row]].flatMap((mark, at) =>
    mark === '.' || mark === 'c' ? [pick(at + 1, mark === 'c')] : [],
  );
  return `
  <div style="border-bottom:1px solid var(--line)">
    <div class="row between" style="min-height:56px"><b class="strong">Fileira ${row}</b><span class="row soft" style="gap:8px">${free === 0 ? 'nenhum livre' : `${free} ${free === 1 ? 'livre' : 'livres'}`}${icon(open ? 'up' : 'down', 20)}</span></div>
    ${open ? `<div class="row" style="flex-wrap:wrap;gap:8px;padding:2px 0 15px">${seats.join('')}</div>` : ''}
  </div>`;
};

const seatList = `
  ${status('10:22')}
  <div class="nav"><span class="side">${icon('arrow')}</span><span class="title grow">Noite do Rock</span><span class="small" style="color:var(--green);font-weight:700">Ao vivo</span></div>
  <div class="body" style="gap:10px">
    <div class="strip"><span>Seu passe vale por mais</span><span class="clock" style="font-size:23px">12:48</span></div>
    <div class="chips"><span class="chip">Camarote</span><span class="chip chip--on">Cadeira Inferior, R$ 180</span><span class="chip">Cadeira Superior</span></div>
    <div style="flex:1;min-height:0;overflow:hidden">
      ${Object.keys(SECTOR)
        .map((row) => listLine(row, row === 'C'))
        .join('')}
    </div>
    <div class="sheet" style="display:grid;gap:11px;padding-bottom:40px">
      <div class="row between"><span><b class="strong">C7 e C8</b><br><span class="small soft">2 de até 4 assentos</span></span><span class="link">Ver no mapa</span></div>
      <div class="button button--primary">Reservar 2 assentos</div>
    </div>
  </div>`;

// ---------- payment ----------

const seatPrice = (name, kind, price) => `
  <div style="display:grid;gap:8px">
    <div class="row between"><b class="strong">${name}</b><span>${price}</span></div>
    <div class="split"><div class="${kind === 'full' ? 'on' : ''}">Inteira</div><div class="${kind === 'half' ? 'on' : ''}">Meia</div></div>
  </div>`;

const checkout = `
  ${status('10:26')}
  <div class="nav"><span class="side">${icon('back', 26)}</span><span class="title">Pagamento</span><span class="side"></span></div>
  <div class="body" style="gap:15px">
    <div class="strip" style="margin-bottom:2px"><span>Assentos guardados por</span><span class="clock" style="font-size:23px">8:41</span></div>
    ${seatPrice('Cadeira Inferior, C7', 'full', 'R$ 178,20')}
    ${seatPrice('Cadeira Inferior, C8', 'half', 'R$ 89,10')}
    <div class="small soft" style="margin-top:-6px">Na meia, leve o documento: a portaria confere.</div>
    <div class="rule"></div>
    <div style="display:grid;gap:9px"><div class="section">Como você paga</div>
      <div class="split"><div class="on">Pix</div><div>Cartão</div></div></div>
    <div class="note note--green" style="align-items:center;padding:9px 12px"><span style="color:var(--green)">${icon('check', 20)}</span><span class="grow small"><b>ROCK10</b>, 10% de desconto</span><span class="link small">Tirar</span></div>
    <div class="rule"></div>
    <div class="sums">
      <div class="row between"><span>Ingressos</span><span>R$ 270,00</span></div>
      <div class="row between"><span>Cupom ROCK10</span><span>−R$ 27,00</span></div>
      <div class="row between"><span>Taxa de serviço</span><span>R$ 24,30</span></div>
    </div>
  </div>
  <div class="sheet" style="margin:0;display:grid;gap:12px">
    <div class="row between baseline"><b class="strong">Total</b><span class="clock" style="font-size:30px">R$ 267,30</span></div>
    <div class="button button--primary">Fechar pedido</div>
  </div>`;

const pix = `
  ${status('10:28')}
  <div class="nav"><span class="side">${icon('back', 26)}</span><span class="title">Pedido</span><span class="side"></span></div>
  <div class="body" style="gap:18px">
    <div class="strip"><span>O Pix vence em</span><span class="clock" style="font-size:23px">6:12</span></div>
    <div class="large-title" style="margin-top:4px">Pague com Pix</div>
    <div class="row between baseline"><span><b class="strong">Noite do Rock</b><br><span class="small soft">C7 inteira e C8 meia</span></span><span class="clock" style="font-size:30px">R$ 267,30</span></div>
    <div class="rule"></div>
    <div style="display:grid;gap:8px"><b class="strong small">Pix copia e cola</b><div class="code">00020126580014br.gov.bcb.pix0136<br>3f1c9a52-7d0e-4b1a-9c55-1e2a70c…</div></div>
    <div class="row between" style="min-height:52px;border:solid var(--line);border-width:1px 0"><span>Pagar com outro celular</span><span class="row soft" style="gap:8px">QR<span>${icon('down', 20)}</span></span></div>
    <div class="soft">Esta tela confirma sozinha quando o banco avisar. Pode sair: o pedido fica guardado na barra de baixo.</div>
  </div>
  <div class="sheet" style="margin:0;display:grid;gap:11px">
    <div class="button button--primary">${icon('copy', 21)}Copiar código Pix</div>
    <div class="button">${icon('bank', 21)}Abrir o app do banco (simulado)</div>
  </div>`;

const paid = `
  ${status('10:29')}
  <div class="nav"><span class="side">${icon('close', 25)}</span><span class="title">Pedido</span><span class="side"></span></div>
  <div class="body" style="gap:0;padding-bottom:42px">
    <div class="paper paper--ink paper--torn" style="--cut:402px;height:402px;flex:none">
      <div style="display:flex;flex:1;flex-direction:column;gap:16px;padding:20px 20px 24px">
        <div class="row" style="gap:8px;font-weight:650">${icon('check', 24)}Pagamento aprovado</div>
        ${poster(['Noite do', 'Rock'], 230)}
        <div class="row between" style="margin-top:auto;font:800 23px/1 var(--display);font-stretch:74%;text-transform:uppercase"><span>Sáb 16 jan</span><span>21:00</span></div>
      </div>
    </div>
    <div style="display:grid;flex:none;align-content:center;gap:12px;height:172px;margin-top:9px;padding:0 20px;border-radius:3px;background:var(--card);transform:rotate(-2.2deg);mask:radial-gradient(circle 12px at 0 0,#0000 97%,#000) left/51% 100% no-repeat,radial-gradient(circle 12px at 100% 0,#0000 97%,#000) right/51% 100% no-repeat">
      <div class="section" style="font-size:30px">2 ingressos</div>
      <div>Cadeira Inferior, fileira C<br><span class="soft">7 inteira, 8 meia</span></div>
    </div>
    <div class="grow"></div>
    <div class="soft" style="margin-bottom:14px;text-align:center">Guardados no celular: abrem sem internet.</div>
    <div class="button button--primary">Ver ingressos</div>
  </div>`;

// ---------- the wallet ----------

const wallet = `
  ${status('19:38')}
  <div class="body" style="gap:14px">
    <div style="padding-top:12px"><div class="large-title">Ingressos</div><div class="small soft" style="margin-top:6px">Guardados neste aparelho. Atualizado hoje às 18:02.</div></div>
    <div class="paper paper--ink" style="--cut:296px;flex:none">
      <div style="display:grid;gap:11px;height:296px;align-content:start;padding:18px 18px 0">
        ${poster(['Noite do', 'Rock'], 178)}
        <div style="font:800 22px/1 var(--display);font-stretch:74%;text-transform:uppercase">Hoje, 21:00</div>
      </div>
      <div class="row between" style="padding:17px 18px"><span><b class="strong">2 ingressos</b><br><span class="small">Arena Recife</span></span><span style="display:flex;align-items:center;min-height:46px;padding:0 16px;border-radius:3px;background:#fff;color:var(--ink);font-weight:700">Abrir</span></div>
    </div>
    ${event({ ...EVENTS[2], price: '' }).replace(/<div class="row small"[\s\S]*?<\/div>/, '<div class="small">1 ingresso</div>')}
    <div class="row between" style="min-height:50px;border:solid var(--line);border-width:1px 0"><span>Já passaram</span><span class="row soft">3${icon('down', 20)}</span></div>
  </div>`;

const openTicket = `
  <div style="position:absolute;inset:0;background:var(--vermilion)"></div>
  <div style="position:relative;display:flex;flex:1;flex-direction:column;color:#fff">
    ${status('20:12', `${icon('plane', 17)}`)}
    <div class="nav"><span class="side" style="color:#fff">${icon('close', 25)}</span><span class="title grow">Noite do Rock</span><span class="small">1 de 2</span></div>
    <div style="flex:1;padding:4px 16px 58px;display:flex">
      <div class="paper" style="--cut:262px;flex:1;color:var(--ink)">
        <div style="height:262px;display:grid;gap:10px;align-content:center;padding:0 22px">
          <div>${poster(['Cadeira Inferior'], 70)}</div>
          <div class="row" style="align-items:flex-end;gap:26px">
            <span><span class="soft">Fileira</span><br><span class="display" style="font-size:124px;line-height:.86">C</span></span>
            <span><span class="soft">Assento</span><br><span class="display" style="font-size:124px;line-height:.86">7</span></span>
            <span class="grow" style="display:grid;gap:8px;justify-items:end;padding-bottom:9px"><span class="badge badge--soft" style="font-size:16px">Inteira</span><span class="badge badge--green" style="font-size:16px">Válido</span></span>
          </div>
        </div>
        <div style="flex:1;display:grid;place-items:center;align-content:center;gap:10px">${qr(QR.ticket, 312)}<span class="small soft">Hoje, 21:00, Arena Recife</span></div>
      </div>
    </div>
    <div style="position:absolute;right:0;bottom:32px;left:0;display:flex;justify-content:center;gap:8px"><i style="width:22px;height:8px;border-radius:4px;background:#fff"></i><i style="width:8px;height:8px;border-radius:4px;background:#fff;opacity:.55"></i></div>
  </div>`;

const noNetwork = `
  ${status('20:09', icon('plane', 17))}
  <div class="body" style="gap:12px">
    <div class="row between" style="padding-top:4px"><span class="display" style="font-size:42px">Esgotado</span><span class="chip">${icon('pin', 17)}Recife${icon('down', 15)}</span></div>
    <div class="note note--amber" style="flex-direction:column;gap:12px;padding:15px">
      <span class="row" style="align-items:flex-start"><span style="color:var(--amber)">${icon('offline', 23)}</span><span><b class="strong">Sem internet</b><br><span class="small">Os eventos precisam de conexão para mostrar os lugares livres de agora. Seus ingressos abrem do mesmo jeito.</span></span></span>
      <span class="row" style="gap:10px"><span class="button button--primary grow" style="min-height:48px">Ver ingressos</span><span class="button grow" style="min-height:48px">Tentar de novo</span></span>
    </div>
    <div class="small soft" style="margin-top:4px">Última lista, de hoje às 18:02</div>
    ${EVENTS.slice(0, 3).map(event).join('')}
  </div>`;

// ---------- the gate ----------

const GATE_TABS = [...TABS.slice(0, 2), ['scan', 'Portaria'], TABS[2]];

const gateSetup = `
  ${status('19:02')}
  <div class="body" style="gap:16px">
    <div style="padding-top:12px"><div class="large-title">Portaria</div><div class="soft" style="margin-top:6px">Escolha o evento e dê um nome a este portão. O aparelho lembra os dois.</div></div>
    <div style="display:grid;gap:10px"><div class="section">Evento</div>
      <div class="note" style="align-items:center;border-width:2.5px;padding:14px"><span class="grow"><b class="strong">Noite do Rock</b><br><span class="small soft">Hoje, 21:00, Arena Recife</span></span><span style="color:var(--vermilion-deep)">${icon('check', 24)}</span></div>
      <div class="note" style="padding:14px;border-color:var(--line)"><span class="grow"><b class="strong">Sarau de Domingo</b><br><span class="small soft">Domingo, 24 de janeiro, 17:00</span></span></div>
    </div>
    <div style="display:grid;gap:8px"><div class="section">Nome do portão</div><div class="field">Portão B</div></div>
    <div class="grow"></div>
    <div class="button button--primary" style="margin-bottom:16px">${icon('scan', 22)}Começar a ler</div>
  </div>`;

const reading = (time, answer) => `
  <div class="camera"></div>
  <div class="shown"><div style="display:grid;place-items:center;height:196px;border-radius:3px;background:#fff">${qr(QR.ticket, 158)}</div></div>
  <svg class="finder" viewBox="0 0 236 236"><path d="M4 50V4h46M186 4h46v46M232 186v46h-46M50 232H4v-46"/></svg>
  <div style="position:relative;color:#fff">
    ${status(time)}
    <div class="nav" style="color:#fff"><span class="side" style="color:#fff">${icon('close', 25)}</span><span class="title grow" style="line-height:1.25">Noite do Rock<br><span class="small" style="font-weight:400">Portão B</span></span><span style="display:grid;width:48px;height:48px;place-items:center;border:1.5px solid #fff;border-radius:3px">${icon('flash', 23)}</span></div>
  </div>
  ${answer}`;

const valid = reading(
  '20:14',
  `<div class="answer" style="background:var(--green)">
    <div class="row" style="gap:12px">${icon('check', 66).replace('class="icon"', 'class="icon" style="stroke-width:3"')}<div class="grow">${poster(['Válido'], 104)}</div></div>
    <div style="font-size:23px;font-weight:700;line-height:1.3">Cadeira Inferior<br>Fileira C, assento 8</div>
    <div style="justify-self:start;margin-top:6px;padding:10px 14px;border-radius:3px;background:#fff;color:var(--amber);font-size:19px;font-weight:800">Meia: confira o documento</div>
    <div class="small" style="margin-top:8px">Lido às 20:14:07. Aponte para o próximo.</div>
  </div>`,
);

const used = reading(
  '20:15',
  `<div class="answer" style="background:var(--red)">
    <div class="row" style="gap:12px">${icon('cross', 66).replace('class="icon"', 'class="icon" style="stroke-width:3"')}<div class="grow">${poster(['Já usado'], 104)}</div></div>
    <div style="font-size:23px;font-weight:700;line-height:1.3">Entrou às 20:14<br>pelo Portão A</div>
    <div style="font-size:18px">Cadeira Inferior, fileira C, assento 8</div>
    <div class="small" style="margin-top:8px">Lido às 20:15:32. Aponte para o próximo.</div>
  </div>`,
);

// ---------- the account ----------

const setting = (label, on) =>
  `<div class="row between" style="min-height:56px;border-bottom:1px solid var(--line)"><span>${label}</span><span style="display:flex;width:52px;height:32px;align-items:center;justify-content:${on ? 'flex-end' : 'flex-start'};padding:3px;border:${on ? '0' : '2px solid var(--field)'};border-radius:16px;background:${on ? 'var(--vermilion)' : 'var(--sand)'}"><i style="width:${on ? 26 : 16}px;height:${on ? 26 : 16}px;border-radius:50%;background:${on ? '#fff' : 'var(--field)'}"></i></span></div>`;

const account = `
  ${status('10:28')}
  <div class="body" style="gap:18px">
    <div style="padding-top:12px"><div class="large-title">Ana Souza</div><div class="soft" style="margin-top:6px">cliente@exemplo.com</div></div>
    <div><div class="row between" style="min-height:56px;border:solid var(--line);border-width:1px 0"><span>Meus pedidos</span><span class="row soft">1 esperando o Pix${icon('next', 18)}</span></div></div>
    <div><div class="section" style="margin-bottom:4px">Avisos</div>${setting('Minha vez na fila', true)}${setting('Dia do evento', false)}
      <div class="small soft" style="margin-top:10px">O aviso da fila precisa tocar na hora certa: o passe vale 15 minutos.</div></div>
    <div class="grow"></div>
    <div style="display:grid;gap:10px;margin-bottom:18px"><div class="button">Sair deste aparelho</div><div class="small soft">Sair apaga daqui o login, os ingressos guardados e os avisos.</div></div>
  </div>
  ${pending('bank', 'Pague o Pix da Noite do Rock', 'R$ 267,30', '6:12')}`;

// ---------- boards ----------

const phone = (system, content, title, caption, home = 'var(--ink)') => `
  <figure>
    <div class="screen ${system}">${content}<div class="home" style="color:${home}"></div></div>
    <figcaption><b>${title}</b>${caption}</figcaption>
  </figure>`;

const queueBar = pending('ticket', 'Noite do Rock, na fila', 'Sua vez por volta das 10:20', '4.812º');

const BOARDS = {
  escolher: [
    phone('ios', status('10:02') + showcase() + tabs('Eventos'), 'T1 Eventos', 'Cada título ocupa a largura do seu ingresso.'),
    phone('ios', eventPage, 'T3 Evento', 'Em cima o cartaz, embaixo os setores.'),
    phone('ios', seatPage, 'T4 Assentos', 'Um setor por vez, assentos do tamanho do dedo.'),
  ],
  fila: [
    phone('android', waitingRoom, 'T6 Sala de espera', 'Uma senha de papel, com a hora da sua vez.'),
    phone('android', lockScreen, 'O aviso', 'Toca na hora estimada, com o app fechado.', '#fff'),
    phone('android', seatList, 'T5 Assentos em lista', 'Para o leitor de tela, ou para quem prefere.'),
  ],
  pagar: [
    phone('ios', checkout, 'T7 Pagamento', 'O tempo em cima, o total e a ação sempre embaixo.'),
    phone('ios', pix, 'T8 Pedido, esperando o Pix', 'No próprio celular, copiar vem antes do QR.'),
    phone('ios', paid, 'T8 Pedido, aprovado', 'O canhoto destaca: a única festa do app.'),
  ],
  ingressos: [
    phone('android', wallet + tabs('Ingressos'), 'T9 Ingressos', 'O próximo evento é o cartaz da tela.'),
    phone('android', openTicket, 'T10 Ingresso aberto', 'Em modo avião, no brilho máximo.', '#fff'),
    phone('android', noNetwork + tabs('Eventos'), 'T1 Eventos, sem internet', 'Diz o que falta e o que ainda funciona.'),
  ],
  portaria: [
    phone('android', gateSetup + tabs('Portaria', GATE_TABS), 'T13 Portaria, evento e portão', 'Uma vez só: o aparelho lembra.'),
    phone('android', valid, 'T14 Leitura, válido', 'Lê-se de longe, e o celular vibra curto.', '#fff'),
    phone('android', used, 'T14 Leitura, já usado', 'Diz quando e por onde entrou, e vibra duas vezes.', '#fff'),
  ],
  sistemas: [
    phone('ios', status('10:05') + showcase(queueBar) + tabs('Eventos'), 'No iPhone', 'Barra de abas do iOS, com a pendência logo acima.'),
    phone('android', status('10:05') + showcase(queueBar) + tabs('Eventos'), 'No Android', 'O mesmo conteúdo, na navegação do Material.'),
    phone('android', account + tabs('Conta'), 'T11 Conta', 'Pedidos, avisos e a saída que limpa o aparelho.'),
  ],
};

document.body.innerHTML = Object.entries(BOARDS)
  .map(([id, phones]) => `<section class="board" id="${id}">${phones.join('')}</section>`)
  .join('');

/** Poster lettering: each line is as wide as its box, up to the limit. */
function fitPosters() {
  document.querySelectorAll('.board').forEach((board) => {
    board.style.display = 'flex';
    board.querySelectorAll('.poster').forEach((box) => {
      const style = getComputedStyle(box.parentElement);
      const width =
        box.parentElement.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
      box.querySelectorAll('span').forEach((line) => {
        line.style.fontSize = '100px';
        const size = Math.min((width / line.getBoundingClientRect().width) * 100, Number(box.dataset.max));
        line.style.fontSize = `${size}px`;
      });
    });
    board.style.display = '';
  });
}

document.fonts.ready.then(async () => {
  await document.fonts.load("900 40px 'Archivo Variable'");
  fitPosters();
  location.hash ||= '#escolher';
});
