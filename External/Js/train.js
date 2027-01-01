// What LfsJs.dll is optimised for (LfsJsTrain.c, build.ps1): the kinds of work the projects' scripts do, some of each.
// What it calculates is of no use; only what the engine does for it counts.

// ---- A race

const DRIVERS = 24;
const LAPS = 40;
const race = { drivers: {}, order: [], log: [] };

class Driver {
  constructor(plid, name) {
    this.plid = plid;
    this.name = name;
    this.laps = [];
    this.best = 0;
    this.fuel = 100;
    this.place = { x: 0, y: 0, z: 0 };
  }

  lap(time) {
    this.laps.push(time);
    if (!this.best || time < this.best) this.best = time;
    this.fuel -= 0.8;
  }

  get average() {
    let sum = 0;
    for (const time of this.laps) sum += time;
    return this.laps.length ? sum / this.laps.length : 0;
  }
}

function distance(a, b) {
  const dx = a.x - b.x;
  const dy = a.y - b.y;
  return Math.sqrt(dx * dx + dy * dy);
}

function drive() {
  for (let i = 0; i < DRIVERS; i++) race.drivers[i] = new Driver(i, `^${i % 8}Racer${i}`);
  for (let lap = 0; lap < LAPS; lap++) {
    for (const id in race.drivers) {
      const driver = race.drivers[id];
      driver.lap(60000 + ((lap * 37 + driver.plid * 91) % 1500));
      for (let step = 0; step < 10; step++) {
        const angle = (step + lap) * 0.17 + driver.plid;
        driver.place.x = Math.cos(angle) * 400 + step;
        driver.place.y = Math.sin(angle) * 250 - step;
      }
    }
  }
  race.order = Object.values(race.drivers).sort((a, b) => a.best - b.best || a.average - b.average);
  let near = 0;
  for (const a of race.order) {
    for (const b of race.order) if (a !== b && distance(a.place, b.place) < 60) near++;
  }
  return near + race.order.filter((driver) => driver.fuel < 70).map((driver) => driver.plid).length;
}

// ---- Texts

function lapTime(ms) {
  const seconds = Math.floor(ms / 1000) % 60;
  return Math.floor(ms / 60000) + ':' + String(seconds).padStart(2, '0') + '.' + String(ms % 1000).padStart(3, '0');
}

function texts() {
  let count = 0;
  race.order.forEach((driver, i) => {
    const line = `${i + 1}. ${driver.name.replace(/\^[0-9]/g, '')} ${lapTime(driver.best)}`;
    const parts = /^(\d+)\.\s+(\w+)\s+([\d:.]+)$/.exec(line);
    if (parts) race.log.push(parts[2].toLowerCase() + ';' + parts[3] + ';' + driver.average.toFixed(2));
    count += line.length;
  });
  for (const line of race.log) {
    const [name, time] = line.split(';');
    if (name.startsWith('racer1') && time.includes(':')) count++;
  }
  race.log.length = Math.min(race.log.length, 50);
  return count;
}

// ---- Objects as JSON, a drawing for the host

function data() {
  const { drivers } = JSON.parse(JSON.stringify(race));
  const times = new Set();
  for (const id of Object.keys(drivers)) times.add(drivers[id].best);
  const places = new Map([...times].map((time, i) => [time, i]));
  let sum = 0;
  for (const [time, place] of places) sum += time * place;
  return sum;
}

function drawing() {
  const shapes = [{ kind: 'text', x: 10, y: 12.5, text: 'Speed "km/h"', color: '#ffffff' }];
  for (let i = 0; i < 40; i++) {
    shapes.push({
      kind: 'line',
      x: i * 1.5,
      y: 100 - i,
      points: [i, i * 0.25, Math.sin(i)],
      width: 2,
      color: '#ff8000',
    });
  }
  show('dash', shapes);
}

// ---- The rest of the language

function* squares(count) {
  for (let i = 0; i < count; i++) yield [i, i * i];
}

function language() {
  let sum = 0;
  for (const [a, b] of squares(200)) sum += a ^ b;
  try {
    race.none.x = 1;
  } catch (e) {
    sum += e.message.length;
  }
  switch (sum & 3) {
    case 0:
      sum += 1;
      break;
    case 1:
      sum += 2;
      break;
    default:
      sum += 3;
  }
  const last = [];
  for (let i = 0; i < 300; i++) {
    last.unshift(i);
    if (last.length > 20) last.pop();
  }
  const copy = { ...race.order[0], extra: 1 };
  Promise.resolve(3).then(async (value) => {
    await null;
    race.later = value;
  });
  return sum + copy.fuel + last.indexOf(290);
}

function numbers() {
  let hash = 5381;
  let value = 1.5;
  for (let i = 0; i < 60000; i++) {
    hash = ((hash << 5) + hash + (i & 127)) | 0;
    if (hash % 3 === 0) value = value * 1.0001 + 0.5;
    else value -= 0.25;
    while (value > 1000) value /= 2;
  }
  return hash + value;
}

function primes(limit) {
  const crossed = new Uint8Array(limit + 1);
  let count = 0;
  for (let i = 2; i <= limit; i++) {
    if (crossed[i]) continue;
    count++;
    for (let j = i * 2; j <= limit; j += i) crossed[j] = 1;
  }
  return count;
}

function ackermann(m, n) {
  if (m === 0) return n + 1;
  return n === 0 ? ackermann(m - 1, 1) : ackermann(m - 1, ackermann(m, n - 1));
}

// ---- Called by LfsJsTrain.c

function work() {
  let sum = 0;
  for (let i = 0; i < 6; i++) {
    sum += drive() + texts() + data() + language();
    drawing();
  }
  return sum + numbers() + primes(60000) + ackermann(2, 60);
}

function onCarUpdate(plid, info) {
  const driver = race.drivers[plid % DRIVERS];
  if (!driver) return;
  driver.place = info;
  if (info.speed > carSpeed(plid)) show(plid, `${lapTime(driver.best)} ${info.speed.toFixed(1)}`);
  return { lap: info.lap, far: distance(info, race.order[0].place) > 100 };
}
