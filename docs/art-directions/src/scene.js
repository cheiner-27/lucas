// One first-person combat moment, rendered in three art directions.
// ?style=ink | prism | paint
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

const STYLE = new URLSearchParams(location.search).get('style') || 'ink';

const STYLES = {
  ink: {
    sky: ['#3f8fb8', '#9fd6d2', '#f6e3b0'], cloud: [0.55, 0.02, '#fff6dc'],
    fog: ['#c9dccb', 40, 420], sun: ['#fff1d0', 3.4, [-0.45, 0.8, 0.35]], hemi: ['#9fb4e8', '#6a5a78', 1.9],
    stone: ['#b9b3a4', '#a8a79d', '#c7bda8', '#9b9a96'], stoneDark: '#77788a', trim: '#1fb5a6', accent: '#e8b23a',
    foliage: '#6aa86a',
    enemy: { body: '#d8315f', belly: '#ff8a5c', bone: '#fff0cf', eye: '#fff36b' },
    elite: { body: '#7a2a8c', belly: '#d8315f', bone: '#ffe9c2', eye: '#ffef5a' },
    boss: { body: '#4a2f78', belly: '#b23a8a', bone: '#f3d9b0', eye: '#ffd84a' },
    spell: '#27d7ff', spellHot: '#eaffff', ally1: '#ff9a1f', ally2: '#9dff3a', ally3: '#ffe14a',
    glove: '#2d3f63', cloth: '#f2e8d2', metal: '#e8b23a', rift: ['#ff3fa4', '#fff0ff'],
  },
  prism: {
    sky: ['#2b2a7a', '#c05ab8', '#ffc29a'], cloud: [0.6, 0.25, '#ff9fd0'],
    fog: ['#e79ac0', 35, 380], sun: ['#fff2e6', 3.0, [0.5, 0.75, 0.3]], hemi: ['#8f9bff', '#c45aa8', 2.0],
    stone: ['#6f7fd0', '#7c6fd0', '#5f8fd0', '#8a7ad8'], stoneDark: '#3f3a8f', trim: '#7dffe0', accent: '#ffd9f4',
    foliage: '#56e0c8',
    enemy: { body: '#ff6a3a', belly: '#ffb03a', bone: '#2a1840', eye: '#fffbe0' },
    elite: { body: '#e8283c', belly: '#ff7a2a', bone: '#2a1840', eye: '#fff7b0' },
    boss: { body: '#2a1848', belly: '#ff5a3a', bone: '#ff9a4a', eye: '#fff2a0' },
    spell: '#c6ff4a', spellHot: '#ffffff', ally1: '#4ae8ff', ally2: '#ffffff', ally3: '#ff7aff',
    glove: '#22204f', cloth: '#f4f0ff', metal: '#7dffe0', rift: ['#fff2c0', '#ffffff'],
  },
  paint: {
    sky: ['#5fa3c8', '#bfe0d0', '#ffe7b8'], cloud: [0.5, 0.3, '#fff8e8'],
    fog: ['#e6dcb8', 40, 420], sun: ['#ffe6b0', 3.6, [-0.35, 0.85, -0.25]], hemi: ['#8fc8d8', '#7a6a58', 1.7],
    stone: ['#cdbb92', '#c2ad86', '#d8c8a0', '#b8a888'], stoneDark: '#8a8570', trim: '#2a8f9a', accent: '#d8a23a',
    foliage: '#5f9a58',
    enemy: { body: '#5a3fa8', belly: '#a05ad8', bone: '#f2e6c8', eye: '#7dfff0' },
    elite: { body: '#3a2a78', belly: '#c83a7a', bone: '#f2e6c8', eye: '#7dfff0' },
    boss: { body: '#2f2a5a', belly: '#7a4ab8', bone: '#e8dcb8', eye: '#8dfff0' },
    spell: '#ff3d8a', spellHot: '#fff0f5', ally1: '#3ad8e8', ally2: '#b0ff6a', ally3: '#c9a0ff',
    glove: '#6a3a2a', cloth: '#f0e6d0', metal: '#d8a23a', rift: ['#3ad8c8', '#eafff8'],
  },
};
const S = STYLES[STYLE];
const C = (hex) => new THREE.Color(hex);

// ---------- helpers ----------
function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const R = rng(7);
const rr = (a, b) => a + (b - a) * R();
const pick = (arr) => arr[Math.floor(R() * arr.length)];

function xf(p = [0, 0, 0], r = [0, 0, 0], s = [1, 1, 1]) {
  const sc = typeof s === 'number' ? [s, s, s] : s;
  return new THREE.Matrix4().compose(
    new THREE.Vector3(...p), new THREE.Quaternion().setFromEuler(new THREE.Euler(...r)), new THREE.Vector3(...sc));
}
function tint(g, top, bot) {
  const pos = g.attributes.position;
  g.computeBoundingBox();
  const { min, max } = g.boundingBox;
  const a = C(top), b = C(bot ?? top), c = new THREE.Color();
  const arr = new Float32Array(pos.count * 3);
  for (let i = 0; i < pos.count; i++) {
    const t = max.y > min.y ? (pos.getY(i) - min.y) / (max.y - min.y) : 1;
    c.copy(b).lerp(a, t);
    arr.set([c.r, c.g, c.b], i * 3);
  }
  g.setAttribute('color', new THREE.BufferAttribute(arr, 3));
  return g;
}
// Normalise any primitive so everything can merge into one mesh.
function P(geo, color, m, bot) {
  const g = geo.index ? geo.toNonIndexed() : geo;
  if (m) g.applyMatrix4(m);
  for (const k of Object.keys(g.attributes)) if (!['position', 'normal'].includes(k)) g.deleteAttribute(k);
  return tint(g, color, bot);
}
const box = (w, h, d) => new THREE.BoxGeometry(w, h, d);
const cyl = (rt, rb, h, n = 12) => new THREE.CylinderGeometry(rt, rb, h, n);
const cone = (r, h, n = 8) => new THREE.ConeGeometry(r, h, n);
const sph = (r, w = 14, h = 10) => new THREE.SphereGeometry(r, w, h);
const ico = (r, d = 0) => new THREE.IcosahedronGeometry(r, d);
const jitter = (hex, amt = 0.06) => {
  const c = C(hex); const hsl = {}; c.getHSL(hsl);
  c.setHSL(hsl.h + rr(-0.01, 0.01), hsl.s, THREE.MathUtils.clamp(hsl.l + rr(-amt, amt), 0, 1));
  return '#' + c.getHexString();
};
const stone = () => jitter(pick(S.stone));

function taperTube(points, r0, r1, seg = 28, rad = 7) {
  const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)));
  const g = new THREE.TubeGeometry(curve, seg, 1, rad, false);
  const pos = g.attributes.position;
  const c = new THREE.Vector3(), v = new THREE.Vector3();
  for (let i = 0; i <= seg; i++) {
    curve.getPointAt(i / seg, c);
    const r = r0 + (r1 - r0) * (i / seg);
    for (let j = 0; j <= rad; j++) {
      const k = i * (rad + 1) + j;
      v.fromBufferAttribute(pos, k).sub(c).multiplyScalar(r).add(c);
      pos.setXYZ(k, v.x, v.y, v.z);
    }
  }
  g.computeVertexNormals();
  return g;
}

// ---------- renderer / scene ----------
const W = innerWidth, H = innerHeight, DPR = devicePixelRatio;
const renderer = new THREE.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true });
renderer.setPixelRatio(DPR);
renderer.setSize(W, H);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

const scene = new THREE.Scene();
scene.fog = new THREE.Fog(C(S.fog[0]), S.fog[1], S.fog[2]);
const camera = new THREE.PerspectiveCamera(70, W / H, 0.05, 1200);
camera.position.set(0.8, 3.6, 4);
camera.lookAt(-0.6, 4.6, -40);
camera.rotateZ(-0.07);
scene.add(camera);
const FX = 1; // layer for unlit spell effects (skipped by the outline pass)

const sun = new THREE.DirectionalLight(C(S.sun[0]), S.sun[1]);
const sunDir = new THREE.Vector3(...S.sun[2]).normalize();
sun.position.copy(sunDir).multiplyScalar(120).add(new THREE.Vector3(0, 0, -30));
sun.target.position.set(0, 0, -30);
sun.castShadow = true;
sun.shadow.mapSize.set(4096, 4096);
Object.assign(sun.shadow.camera, { left: -60, right: 60, top: 60, bottom: -60, near: 1, far: 320 });
sun.shadow.bias = -0.0004;
sun.shadow.normalBias = 0.06;
scene.add(sun, sun.target);
scene.add(new THREE.HemisphereLight(C(S.hemi[0]), C(S.hemi[1]), S.hemi[2]));

function makeSolidMaterial() {
  if (STYLE === 'ink') {
    const ramp = new THREE.DataTexture(new Uint8Array([70, 70, 150, 255, 255]), 5, 1, THREE.RedFormat);
    ramp.minFilter = ramp.magFilter = THREE.NearestFilter;
    ramp.needsUpdate = true;
    return new THREE.MeshToonMaterial({ vertexColors: true, gradientMap: ramp });
  }
  const m = new THREE.MeshStandardMaterial({
    vertexColors: true, roughness: STYLE === 'prism' ? 0.45 : 0.95, metalness: 0, flatShading: STYLE === 'prism',
  });
  const rim = STYLE === 'prism' ? ['vec3(0.75,0.95,1.0)', '2.5', '0.55'] : ['vec3(1.0,0.9,0.7)', '3.0', '0.18'];
  m.onBeforeCompile = (sh) => {
    if (STYLE === 'paint') {
      sh.fragmentShader = sh.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
        vec3 bp = vViewPosition * 0.9;
        float bn = sin(bp.x * 2.1 + sin(bp.y * 3.3 + bp.z * 1.7) * 1.6) * sin(bp.y * 2.7 + sin(bp.z * 2.9 + bp.x) * 1.4) * sin(bp.z * 1.9 + bp.x * 0.7);
        diffuseColor.rgb *= 1.0 + bn * 0.16;
        diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * vec3(1.08, 0.98, 0.9), step(0.1, bn));`);
    }
    sh.fragmentShader = sh.fragmentShader.replace('#include <opaque_fragment>',
      `float rimF = pow(1.0 - clamp(dot(normal, normalize(vViewPosition)), 0.0, 1.0), ${rim[1]});
       outgoingLight += ${rim[0]} * rimF * ${rim[2]};
       #include <opaque_fragment>`);
  };
  return m;
}
const solidMat = makeSolidMaterial();
const solids = [];
function addSolid(list, parent = scene) {
  const mesh = new THREE.Mesh(mergeGeometries(list), solidMat);
  mesh.castShadow = mesh.receiveShadow = true;
  parent.add(mesh);
  return mesh;
}
function fxMat(color, opts = {}) {
  return new THREE.MeshBasicMaterial({ color: C(color), fog: false, toneMapped: false, ...opts });
}
function addFx(geo, color, opts = {}, parent = scene) {
  const m = new THREE.Mesh(geo, fxMat(color, opts));
  m.layers.set(FX);
  parent.add(m);
  return m;
}
const glow = (color, opacity = 0.5) => ({ transparent: true, opacity, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide });

// ---------- textures ----------
function glyphTexture(seed, tiles = 6) {
  const r = rng(seed), N = 1024, cv = document.createElement('canvas');
  cv.width = cv.height = N;
  const g = cv.getContext('2d');
  g.translate(N / 2, N / 2);
  g.strokeStyle = g.fillStyle = '#fff';
  g.lineCap = g.lineJoin = 'round';
  const ring = (rad, w) => { g.lineWidth = w; g.beginPath(); g.arc(0, 0, rad, 0, 7); g.stroke(); };
  ring(490, 14); ring(455, 5); ring(250, 6);
  for (let i = 0; i < 48; i++) {
    const a = (i / 48) * Math.PI * 2, l = i % 4 === 0 ? 30 : 14;
    g.lineWidth = 5; g.beginPath();
    g.moveTo(Math.cos(a) * 455, Math.sin(a) * 455); g.lineTo(Math.cos(a) * (455 - l), Math.sin(a) * (455 - l)); g.stroke();
  }
  // rune tiles joined by circuit traces: spells are programs, drawn as glyphs
  const pts = [];
  for (let i = 0; i < tiles; i++) {
    const a = (i / tiles) * Math.PI * 2 - Math.PI / 2;
    pts.push([Math.cos(a) * 345, Math.sin(a) * 345, a]);
  }
  g.lineWidth = 7;
  pts.forEach(([x, y, a], i) => {
    const [nx, ny] = pts[(i + 1) % tiles];
    const mx = Math.cos(a + Math.PI / tiles) * 250, my = Math.sin(a + Math.PI / tiles) * 250;
    g.beginPath(); g.moveTo(x, y); g.lineTo(mx, my); g.lineTo(nx, ny); g.stroke();
    g.beginPath(); g.arc(mx, my, 13, 0, 7); g.fill();
    if (i % 2 === 0) { g.beginPath(); g.moveTo(mx, my); g.lineTo(mx * 0.45, my * 0.45); g.stroke(); }
  });
  pts.forEach(([x, y, a]) => {
    g.save(); g.translate(x, y); g.rotate(a + Math.PI / 2);
    g.globalCompositeOperation = 'destination-out'; g.fillRect(-62, -62, 124, 124);
    g.globalCompositeOperation = 'source-over';
    g.lineWidth = 8; g.strokeRect(-62, -62, 124, 124);
    g.lineWidth = 10; g.beginPath();
    let px = (Math.floor(r() * 3) - 1) * 34, py = -40;
    g.moveTo(px, py);
    for (let k = 0; k < 4; k++) {
      px = (Math.floor(r() * 3) - 1) * 34; py = -40 + (k + 1) * 20 + (r() < 0.3 ? -20 : 0);
      g.lineTo(px, py);
    }
    g.stroke();
    g.beginPath(); g.arc((Math.floor(r() * 3) - 1) * 34, 38, 9, 0, 7); g.fill();
    g.restore();
  });
  g.lineWidth = 8; g.beginPath();
  for (let i = 0; i <= 6; i++) {
    const a = (i / 6) * Math.PI * 2; g.lineTo(Math.cos(a) * 170, Math.sin(a) * 170);
  }
  g.stroke();
  g.beginPath();
  for (let i = 0; i <= 3; i++) {
    const a = (i / 3) * Math.PI * 2 - Math.PI / 2; g.lineTo(Math.cos(a) * 170, Math.sin(a) * 170);
  }
  g.stroke();
  g.beginPath(); g.arc(0, 0, 46, 0, 7); g.fill();
  const t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8;
  return t;
}
function haloTexture() {
  const cv = document.createElement('canvas'); cv.width = cv.height = 256;
  const g = cv.getContext('2d'), gr = g.createRadialGradient(128, 128, 0, 128, 128, 128);
  gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.25, 'rgba(255,255,255,0.45)'); gr.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = gr; g.fillRect(0, 0, 256, 256);
  return new THREE.CanvasTexture(cv);
}
const HALO = haloTexture();
function halo(pos, size, color, opacity = 0.6, parent = scene) {
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: HALO, color: C(color), blending: THREE.AdditiveBlending, depthWrite: false, opacity, fog: false, toneMapped: false }));
  s.position.set(...pos); s.scale.setScalar(size); s.layers.set(FX); parent.add(s);
  return s;
}
function glyphDisc(tex, radius, color, opacity = 1) {
  const m = addFx(new THREE.PlaneGeometry(radius * 2, radius * 2), color, { map: tex, transparent: true, opacity, depthWrite: false, side: THREE.DoubleSide });
  return m;
}

// ---------- sky ----------
function addSky() {
  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, fog: false,
    uniforms: {
      top: { value: C(S.sky[0]) }, mid: { value: C(S.sky[1]) }, bot: { value: C(S.sky[2]) },
      cloudCol: { value: C(S.cloud[2]) }, cloudCut: { value: S.cloud[0] }, cloudSoft: { value: S.cloud[1] },
      sunDir: { value: sunDir }, stars: { value: STYLE === 'prism' ? 1 : 0 },
    },
    vertexShader: 'varying vec3 d; void main(){ d = normalize(position); gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.0); }',
    fragmentShader: `
      varying vec3 d; uniform vec3 top, mid, bot, cloudCol, sunDir; uniform float cloudCut, cloudSoft, stars;
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
      float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
        return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y); }
      float fbm(vec2 p){ float a=0.5, s=0.0; for(int i=0;i<5;i++){ s+=a*n(p); p*=2.03; a*=0.5; } return s; }
      void main(){
        vec3 dir = normalize(d);
        float y = dir.y;
        vec3 c = mix(bot, mid, smoothstep(-0.05, 0.22, y));
        c = mix(c, top, smoothstep(0.18, 0.75, y));
        vec2 uv = dir.xz / (abs(y) + 0.25) * 1.6;
        float cl = fbm(uv + vec2(3.0, 1.0));
        float m = smoothstep(cloudCut, cloudCut + cloudSoft + 0.001, cl) * smoothstep(0.0, 0.15, y);
        c = mix(c, cloudCol, m * 0.85);
        float sd = max(dot(dir, sunDir), 0.0);
        c += vec3(1.0, 0.95, 0.8) * (smoothstep(0.9985, 0.999, sd) + pow(sd, 24.0) * 0.25);
        if (stars > 0.5) {
          vec2 g = floor(dir.xy / (abs(dir.z) + 0.3) * 90.0);
          float s = step(0.993, h(g)) * smoothstep(0.15, 0.6, y);
          c += vec3(1.0, 0.95, 1.0) * s * 0.9;
        }
        gl_FragColor = vec4(c, 1.0);
      }`,
  });
  const sky = new THREE.Mesh(new THREE.SphereGeometry(900, 32, 16), mat);
  sky.layers.set(FX);
  scene.add(sky);
}

// ---------- environments ----------
const HALL = 13; // half width of the play space
let groundY = () => 0;
let wallX = HALL;

// Trimmed slabs mark what can be wall-run: the same visual rule in every style.
function runSlab(env, x, z, len, y0 = 1.4, h = 5.2, lean = 0) {
  const side = Math.sign(x), t = 0.5;
  const m = (p, s) => xf([x - side * t * 0.5 + p[0], y0 + h / 2 + p[1], z + p[2]], [0, 0, lean * side], s);
  env.push(P(box(t, h, len), jitter(S.stone[2], 0.02), m([0, 0, 0])));
  env.push(P(box(t + 0.12, 0.28, len + 0.1), S.trim, m([0, h / 2 - 0.3, 0])));
  env.push(P(box(t + 0.12, 0.28, len + 0.1), S.trim, m([0, -h / 2 + 0.3, 0])));
  for (let i = -1; i <= 1; i++) env.push(P(box(t + 0.1, h - 1.4, 0.16), S.accent, m([0, 0, i * len * 0.33])));
}

function warpedTower(env, x, z, h, r, bend, flip = false) {
  const n = 9;
  for (let i = 0; i < n; i++) {
    const t = i / n, sh = h / n;
    const ox = Math.sin(t * 2.4) * bend, oz = Math.cos(t * 3.1) * bend * 0.4;
    const y = flip ? 150 - t * h : t * h + sh / 2;
    env.push(P(cyl(r * (1 - t * 0.25), r * (1 - (t - 1 / n) * 0.25), sh * 1.02, 10), stone(),
      xf([x + ox, y, z + oz], [Math.cos(t * 3) * 0.08 * bend * 0.3, t * 1.2, Math.sin(t * 2.4) * 0.05 * bend * 0.3])));
    if (i % 3 === 2) env.push(P(cyl(r * (1 - t * 0.25) + 0.5, r * (1 - t * 0.25) + 0.3, 0.8, 10), S.stoneDark, xf([x + ox, y, z + oz])));
  }
  const tx = x + Math.sin(2.4) * bend, tz = z + Math.cos(3.1) * bend * 0.4;
  const ty = flip ? 150 - h - r * 1.2 : h + r * 1.2;
  env.push(P(cone(r * 1.15, r * 3, 10), S.trim, xf([tx, ty, tz], [flip ? Math.PI : 0, 0, 0.12 * Math.sign(bend)])));
}

function buildCastle() {
  const env = [];
  env.push(P(box(400, 1, 400), S.stoneDark, xf([0, -0.52, -60])));
  for (let ix = -7; ix < 7; ix++) for (let iz = -2; iz < 46; iz++) {
    const s = 1.86, h = rr(0.04, 0.14);
    env.push(P(box(s * rr(0.9, 1), h, s * rr(0.9, 1)), stone(), xf([ix * 2 + 1, h / 2 - 0.02, -iz * 2 + 3], [0, rr(-0.03, 0.03), 0])));
  }
  for (const side of [-1, 1]) {
    for (let i = 0; i < 12; i++) {
      const z = 8 - i * 9, x = side * (HALL + 1.5), h = 13 + Math.sin(i * 1.7) * 2;
      env.push(P(box(3, h, 9.05), stone(), xf([x, h / 2, z])));
      env.push(P(box(2.2, h + 2.5, 1.6), jitter(S.stone[3]), xf([side * (HALL + 0.2), (h + 2.5) / 2, z + 4.5], [0, 0, side * 0.04])));
      for (let k = -1; k <= 1; k++) env.push(P(box(3.3, 1.3, 1.5), stone(), xf([x, h + 0.65, z + k * 3])));
      if (i % 2 === 1 && i < 9) runSlab(env, side * HALL, z, 7);
    }
  }
  // twisted arches over the hall
  for (const [z, tw] of [[-34, 0.25]]) {
    const arch = new THREE.TorusGeometry(HALL + 1, 1.1, 6, 24, Math.PI);
    env.push(P(arch, jitter(S.stone[0]), xf([0, 14, z], [0, tw, tw * 0.3])));
    env.push(P(box(2, 2.4, 2), S.trim, xf([0, 14 + HALL + 1, z], [0, tw, 0.78])));
  }
  for (const [x, z, h, r, b, f] of [[-30, -50, 46, 4.5, 7, 0], [28, -40, 38, 4, -6, 0], [-44, -95, 62, 6, -10, 0], [42, -105, 70, 6.5, 12, 0],
    [24, -140, 80, 7, 5, 1], [-18, -150, 70, 6, -8, 1], [-70, -70, 40, 5, 6, 0], [72, -75, 44, 5, -7, 0]]) warpedTower(env, x, z, h, r, b, !!f);
  // rubble lifting towards the rift
  for (let i = 0; i < 70; i++) {
    const a = rr(0, 6.28), d = rr(8, 60), y = rr(14, 70), s = rr(0.5, 3.2);
    env.push(P(box(s, s * rr(0.5, 1.2), s * rr(0.6, 1.3)), stone(), xf([Math.cos(a) * d, y, -105 + Math.sin(a) * d * 0.5], [rr(0, 3), rr(0, 3), rr(0, 3)])));
  }
  addSolid(env);
  // the rift: a tear in the sky where the dimension breaks
  const shape = new THREE.Shape();
  const L = [], Rr = [];
  for (let i = 0; i <= 14; i++) {
    const t = i / 14, y = -55 + t * 110, w = Math.sin(t * Math.PI) * 13 * rr(0.5, 1.2) + 0.3, c = Math.sin(t * 9) * 6;
    L.push([c - w, y]); Rr.push([c + w, y]);
  }
  shape.moveTo(...L[0]); L.forEach((p) => shape.lineTo(...p)); Rr.reverse().forEach((p) => shape.lineTo(...p));
  const outer = addFx(new THREE.ShapeGeometry(shape), S.rift[0]);
  outer.position.set(-4, 62, -200); outer.rotation.z = 0.18; outer.scale.set(3.2, 1.5, 1);
  const inner = addFx(new THREE.ShapeGeometry(shape), S.rift[1]);
  inner.position.set(-4, 62, -199.5); inner.rotation.z = 0.18; inner.scale.set(1.5, 1.35, 1);
}

function buildCrystal() {
  const env = [], hexes = [], Rh = 1.7, dz = Math.sqrt(3) * Rh;
  const hN = rng(3);
  for (let c = -16; c <= 16; c++) for (let r = -3; r < 34; r++) {
    const x = c * 1.5 * Rh, z = -(r * dz + (c & 1 ? dz / 2 : 0)) + 6, ax = Math.abs(x);
    if (ax > 7 && hN() < 0.16 + (ax > 15 ? 0.3 : 0)) continue;
    let y = Math.floor(hN() * 3) * 0.14;
    if (ax > 10) y += (ax - 10) * 0.85 + hN() * 1.6;
    const depth = 10 + hN() * 26;
    env.push(P(cyl(Rh * 0.97, Rh * 0.8, depth, 6), jitter(pick(S.stone), 0.05), xf([x, y - depth / 2, z]), S.stoneDark));
    hexes.push([x, z, y]);
  }
  groundY = (x, z) => {
    let best = null, bd = 1e9;
    for (const h of hexes) { const d = (h[0] - x) ** 2 + (h[1] - z) ** 2; if (d < bd) { bd = d; best = h; } }
    return bd < (Rh * 0.85) ** 2 ? best[2] : null;
  };
  const shard = (x, y, z, h, r, rot, col) => {
    env.push(P(cyl(r * 0.25, r, h * 0.8, 6), col, xf([x, y, z], rot).multiply(xf([0, h * 0.4, 0])), S.stoneDark));
    env.push(P(cone(r * 0.25, h * 0.06, 6), '#ffffff', xf([x, y, z], rot).multiply(xf([0, h * 0.83, 0]))));
  };
  const cols = ['#58e0d8', '#8f7aff', '#ff8ad8', '#6fb8ff'];
  for (let i = 0; i < 46; i++) {
    const side = i % 2 ? 1 : -1, z = rr(0, -110), x = side * rr(15, 46), base = (Math.abs(x) - 10) * 0.6;
    const big = rr(6, 30) * (z < -70 ? 2 : 1);
    for (let k = 0; k < 4; k++) shard(x + rr(-3, 3), base - 2, z + rr(-3, 3), big * rr(0.4, 1), big * 0.13, [rr(-0.4, 0.4), rr(0, 3), rr(-0.4, 0.4) - side * 0.15], pick(cols));
  }
  // floating monoliths double as wall-run surfaces
  for (const [side, z, lean] of [[-1, -12, 0.06], [1, -22, 0.05], [-1, -38, 0.04], [1, -50, 0.07]]) {
    env.push(P(box(1.6, 11, 9), jitter(S.stone[1]), xf([side * (HALL + 1.1), 6.5, z], [0, 0, lean * side]), S.stoneDark));
    runSlab(env, side * HALL, z, 7.5, 2.4, 5.6, lean);
  }
  wallX = HALL;
  // distant islands and a ringed body low on the horizon
  for (let i = 0; i < 16; i++) {
    const a = rr(-1.3, 1.3), d = rr(130, 320), x = Math.sin(a) * d, z = -Math.cos(a) * d, y = rr(-20, 70), s = rr(8, 26);
    env.push(P(cone(s, s * 1.6, 7), jitter(S.stone[0]), xf([x, y - s * 0.8, z], [Math.PI, rr(0, 3), 0]), S.stoneDark));
    for (let k = 0; k < 3; k++) shard(x + rr(-s, s) * 0.5, y, z + rr(-s, s) * 0.5, s * rr(0.8, 2), s * 0.14, [rr(-0.3, 0.3), 0, rr(-0.3, 0.3)], pick(cols));
  }
  for (let i = 0; i < 60; i++) {
    const s = rr(0.3, 1.6);
    env.push(P(new THREE.OctahedronGeometry(s), pick(cols), xf([rr(-40, 40), rr(6, 50), rr(-10, -120)], [rr(0, 3), rr(0, 3), 0], [1, rr(1.5, 3), 1])));
  }
  addSolid(env);
  const orb = addFx(sph(70, 48, 32), '#ffd9c0', { fog: false });
  orb.position.set(-150, 80, -420);
  const ring = addFx(new THREE.TorusGeometry(110, 3.5, 4, 96), S.rift[0], glow(S.rift[0], 0.8));
  ring.position.copy(orb.position); ring.rotation.set(1.25, 0.3, 0);
  const ring2 = addFx(new THREE.TorusGeometry(128, 1.2, 4, 96), '#ffffff', glow('#fff', 0.6));
  ring2.position.copy(orb.position); ring2.rotation.set(1.25, 0.3, 0);
}

function buildTemple() {
  const env = [];
  env.push(P(box(400, 1, 400), S.stoneDark, xf([0, -0.52, -60])));
  for (let ix = -5; ix < 5; ix++) for (let iz = -1; iz < 24; iz++) {
    const h = rr(0.05, 0.16);
    env.push(P(box(3.9 * rr(0.92, 1), h, 3.9 * rr(0.92, 1)), stone(), xf([ix * 4 + 2, h / 2 - 0.02, -iz * 4 + 3], [0, rr(-0.02, 0.02), 0])));
  }
  for (let ix = -6; ix < 6; ix++) env.push(P(box(3.9, 0.12, 0.5), S.trim, xf([ix * 4 + 2, 0.08, -17.1])));
  // steps up to the gate
  for (let i = 0; i < 9; i++) env.push(P(box(60 - i * 2, 0.9, 30), jitter(S.stone[i % 4], 0.03), xf([0, i * 0.9 + 0.45, -108 + i * -1.6 + 14])));
  const column = (x, z, h, broken) => {
    env.push(P(box(3.6, 0.9, 3.6), stone(), xf([x, 0.45, z])));
    const n = 6;
    for (let i = 0; i < n; i++) {
      if (broken && i > 2) break;
      env.push(P(cyl(1.35 - i * 0.03, 1.38 - i * 0.03, h / n - 0.06, 14), stone(), xf([x + rr(-0.05, 0.05), 0.9 + (i + 0.5) * h / n, z], [0, rr(0, 3), 0])));
    }
    if (broken) {
      env.push(P(cyl(1.25, 1.25, 4, 14), stone(), xf([x - Math.sign(x) * 3.5, 1.25, z + 2], [1.5, 0.5, 0.15])));
      return;
    }
    env.push(P(box(3.8, 1.2, 3.8), stone(), xf([x, h + 1.5, z])));
    env.push(P(box(3.2, 0.5, 3.2), S.accent, xf([x, h + 0.75, z])));
  };
  for (const side of [-1, 1]) {
    for (let i = 0; i < 11; i++) {
      const z = 6 - i * 10, broken = (side === 1 && i === 3) || (side === -1 && i === 6);
      column(side * (HALL + 4.5), z, 17, broken);
      env.push(P(box(3, 20, 10.05), stone(), xf([side * (HALL + 9.5), 10, z])));
      if (i % 2 === 1 && i < 9) {
        env.push(P(box(2.2, 8, 8), jitter(S.stone[3]), xf([side * (HALL + 1.1), 4, z])));
        runSlab(env, side * HALL, z, 7);
      }
      if (!broken && i < 10 && !((side === 1 && i === 2) || (side === -1 && i === 5))) {
        env.push(P(box(3.6, 2.2, 10.05), stone(), xf([side * (HALL + 4.5), 20.2, z - 5])));
      }
      // foliage and vines soften the stone and add a second hue
      if (i % 2 === 0) {
        for (let k = 0; k < 5; k++) env.push(P(ico(rr(0.8, 1.7), 1), jitter(S.foliage, 0.05), xf([side * (HALL + 4.5) + rr(-1.5, 1.5), rr(18.5, 21), z + rr(-2, 2)], [0, 0, 0], [1, 0.7, 1])));
        for (let k = 0; k < 4; k++) {
          const l = rr(3, 9);
          env.push(P(cyl(0.05, 0.05, l, 5), jitter(S.foliage, 0.05), xf([side * (HALL + 4.5) + rr(-1.6, 1.6) - side * 1.2, 19 - l / 2, z + rr(-1.5, 1.5)])));
        }
      }
    }
  }
  // roof beams, some fallen: gaps let light shafts in
  for (let i = 0; i < 10; i++) {
    if (i === 2 || i > 3) continue;
    env.push(P(box(2 * (HALL + 6.5), 1.6, 2.4), stone(), xf([0, 22.1, 1 - i * 10], [0, rr(-0.03, 0.03), 0])));
  }
  env.push(P(box(16, 1.6, 2.4), stone(), xf([9, 0.9, -52], [0.1, 0.5, 0.12])));
  // the gate: a stone ring holding a portal, the grounded world's weird break
  const gz = -128, gy = 30;
  env.push(P(new THREE.TorusGeometry(24, 3.6, 8, 36), jitter(S.stone[0]), xf([0, gy, gz])));
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    env.push(P(box(3, 3, 8.4), i % 2 ? S.accent : stone(), xf([Math.cos(a) * 24, gy + Math.sin(a) * 24, gz], [0, 0, a])));
  }
  for (const side of [-1, 1]) env.push(P(box(14, 60, 10), stone(), xf([side * 36, 30, gz - 2])));
  for (let i = 0; i < 40; i++) {
    const a = rr(0, 6.28), d = rr(26, 44), s = rr(0.6, 2.6);
    env.push(P(box(s, s, s), stone(), xf([Math.cos(a) * d, gy + Math.sin(a) * d, gz + rr(2, 14)], [rr(0, 3), rr(0, 3), 0])));
  }
  addSolid(env);
  const portal = addFx(new THREE.CircleGeometry(23, 48), S.rift[0]);
  portal.position.set(0, gy, gz);
  const tex = glyphTexture(91, 8);
  const pg = glyphDisc(tex, 22, S.rift[1], 0.9); pg.position.set(0, gy, gz + 0.3);
  const core = addFx(new THREE.CircleGeometry(9, 32), S.rift[1], glow(S.rift[1], 0.5)); core.position.set(0, gy, gz + 0.5);
  // light shafts through the roof gaps
  for (const z of [-19, -49]) for (let k = 0; k < 2; k++) {
    const m = addFx(new THREE.PlaneGeometry(7, 34), S.sun[0], glow(S.sun[0], 0.08));
    m.position.set(-4 + k * 1.5, 11, z + k * 3 - 1.5);
    m.rotation.set(0, 0.15 + k * 0.5, -0.38);
  }
}

// ---------- creatures ----------
function fodderGeo(pal) {
  const g = [], e = [];
  g.push(P(sph(0.34, 12, 9), pal.body, xf([0, 0.62, -0.04], [0.35, 0, 0], [1, 1.12, 0.92]), pal.belly));
  g.push(P(sph(0.25, 12, 9), pal.body, xf([0, 0.98, 0.2], [0, 0, 0], [1.05, 0.9, 1])));
  g.push(P(sph(0.2, 10, 6), pal.belly, xf([0, 0.86, 0.3], [0.2, 0, 0], [1, 0.45, 0.9])));
  for (const s of [-1, 1]) {
    g.push(P(cone(0.07, 0.38, 6), pal.bone, xf([s * 0.17, 1.24, 0.12], [-0.3, 0, -s * 0.55])));
    g.push(P(cone(0.075, 0.72, 6), pal.bone, xf([s * 0.4, 0.5, 0.22], [Math.PI - 0.55, 0, s * 0.28]), pal.body));
    g.push(P(sph(0.12, 8, 6), pal.body, xf([s * 0.33, 0.8, 0.02])));
    g.push(P(cone(0.11, 0.5, 6), pal.body, xf([s * 0.17, 0.24, -0.02], [Math.PI, 0, s * 0.1])));
  }
  for (let i = 0; i < 3; i++) g.push(P(cone(0.07, 0.3, 5), pal.bone, xf([0, 0.95 - i * 0.24, -0.28 - i * 0.05], [-1.0 - i * 0.2, 0, 0])));
  for (let i = -2; i <= 2; i++) g.push(P(cone(0.028, 0.1, 4), pal.bone, xf([i * 0.06, 0.84, 0.44 - Math.abs(i) * 0.02], [Math.PI, 0, 0])));
  e.push(P(sph(0.105, 10, 8), pal.eye, xf([0, 1.03, 0.4], [0, 0, 0], [1.25, 0.8, 0.6])));
  return [mergeGeometries(g), mergeGeometries(e)];
}
function eliteGeo(pal) {
  const g = [], e = [];
  g.push(P(sph(0.9, 14, 10), pal.body, xf([0, 2.0, -0.1], [0.5, 0, 0], [1.15, 1.2, 1]), pal.belly));
  g.push(P(sph(0.42, 12, 8), pal.body, xf([0, 2.25, 0.85], [0, 0, 0], [1, 0.85, 1.1])));
  g.push(P(sph(0.36, 10, 6), pal.belly, xf([0, 2.02, 0.98], [0.2, 0, 0], [1, 0.4, 0.9])));
  for (const s of [-1, 1]) {
    g.push(P(sph(0.52, 10, 8), pal.body, xf([s * 1.05, 2.5, 0.05])));
    g.push(P(taperTube([[s * 1.05, 2.5, 0.05], [s * 1.6, 1.7, 0.5], [s * 1.45, 0.75, 1.0]], 0.36, 0.3, 10, 8), pal.body, null, pal.belly));
    g.push(P(sph(0.42, 10, 8), pal.belly, xf([s * 1.45, 0.6, 1.02])));
    for (let k = -1; k <= 1; k++) g.push(P(cone(0.11, 0.8, 5), pal.bone, xf([s * 1.45 + k * 0.22, 0.32, 1.3], [Math.PI - 0.9, 0, 0])));
    g.push(P(cyl(0.3, 0.36, 1.1, 8), pal.body, xf([s * 0.45, 0.55, -0.2]), pal.belly));
    for (let k = 0; k < 3; k++) g.push(P(cone(0.16, 1.3 - k * 0.2, 6), pal.bone, xf([s * (1.0 - k * 0.3), 3.1 + k * 0.12, -0.25 - k * 0.15], [-0.5, 0, -s * (0.75 - k * 0.2)])));
    e.push(P(sph(0.07, 8, 6), pal.eye, xf([s * 0.17, 2.36, 1.22])));
  }
  for (let i = -3; i <= 3; i++) g.push(P(cone(0.05, 0.2, 4), pal.bone, xf([i * 0.09, 1.98, 1.26 - Math.abs(i) * 0.03], [Math.PI, 0, 0])));
  e.push(P(sph(0.1, 8, 6), pal.eye, xf([0, 2.42, 1.24])));
  e.push(P(sph(0.3, 10, 8), pal.eye, xf([0, 1.75, 0.82], [0, 0, 0], [1, 1, 0.5])));
  return [mergeGeometries(g), mergeGeometries(e)];
}
function buildBoss(pos, s) {
  const pal = S.boss, g = [], e = [];
  const body = new THREE.LatheGeometry([[0.01, -1.6], [0.5, -1.2], [0.95, -0.3], [1.0, 0.3], [0.8, 0.9], [0.45, 1.3], [0.01, 1.5]].map((p) => new THREE.Vector2(...p)), 14);
  g.push(P(body, pal.body, xf([0, 0, 0], [0.15, 0, 0]), pal.belly));
  for (let i = 0; i < 9; i++) {
    const a = (i / 9) * Math.PI * 2 + 0.3, r = 0.55, L = rr(1.8, 3.2), sw = rr(0.5, 1.2);
    g.push(P(taperTube([[Math.cos(a) * r, -0.8, Math.sin(a) * r], [Math.cos(a) * (r + sw), -1.4 - L * 0.3, Math.sin(a) * (r + sw) + 0.3],
      [Math.cos(a + 0.5) * (r + sw * 0.4), -1.4 - L * 0.7, Math.sin(a + 0.5) * r + 0.8], [Math.cos(a + 1.0) * (r + sw), -1.4 - L, Math.sin(a + 1) * r + 1.4]], 0.17, 0.015, 26, 6), pal.body, null, pal.belly));
  }
  for (const sd of [-1, 1]) {
    for (let k = 0; k < 3; k++) {
      g.push(P(taperTube([[sd * 0.6, 0.6 + k * 0.2, -0.1], [sd * (1.5 + k * 0.4), 1.0 + k * 0.5, -0.3], [sd * (1.9 + k * 0.5), 2.0 + k * 0.5, 0], [sd * (1.5 + k * 0.5), 2.9 + k * 0.4, 0.4]], 0.16, 0.01, 20, 6), pal.bone));
    }
    // arms reaching for the hall
    g.push(P(taperTube([[sd * 0.85, 0.2, 0.2], [sd * 2.0, -0.3, 1.0], [sd * 2.3, -1.2, 2.2], [sd * 1.7, -1.7, 3.2]], 0.24, 0.1, 24, 7), pal.body, null, pal.belly));
    for (let k = -1; k <= 1; k++) g.push(P(cone(0.07, 0.75, 5), pal.bone, xf([sd * 1.7 + k * 0.16, -1.95, 3.45], [Math.PI - 0.7, 0, k * 0.25])));
  }
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2;
    g.push(P(new THREE.OctahedronGeometry(0.13), pal.bone, xf([Math.cos(a) * 1.75, 1.75 + Math.sin(a * 2) * 0.08, Math.sin(a) * 1.75], [0, -a, 0], [1, 2.6, 0.6])));
  }
  g.push(P(new THREE.TorusGeometry(1.75, 0.035, 4, 48), pal.bone, xf([0, 1.75, 0], [Math.PI / 2, 0, 0])));
  e.push(P(sph(0.42, 20, 14), pal.eye, xf([0, 0.35, 0.82], [0, 0, 0], [1, 1.15, 0.45])));
  for (const [x, y] of [[-0.5, 0.75], [0.5, 0.75], [-0.62, 0.1], [0.62, 0.1], [0, 1.0]]) e.push(P(sph(0.09, 8, 6), pal.eye, xf([x, y, 0.72 - Math.abs(x) * 0.25])));
  const m = addSolid(g); m.position.set(...pos); m.scale.setScalar(s);
  const eyes = addFx(mergeGeometries(e), '#ffffff', { vertexColors: true }); eyes.position.set(...pos); eyes.scale.setScalar(s);
  const pupil = addFx(sph(0.1, 10, 8), '#1a0a20'); pupil.scale.set(0.5 * s, 3.4 * s, 0.3 * s);
  pupil.position.set(pos[0], pos[1] + 0.35 * s, pos[2] + 1.0 * s);
  halo([pos[0], pos[1] + 0.35 * s, pos[2] + 1.1 * s], 1.6 * s, pal.eye, 0.35);
}

function mageGeo(col) {
  const g = [];
  g.push(P(cyl(0.2, 0.26, 0.7, 8), col, xf([0, 1.2, 0])));
  g.push(P(sph(0.16, 10, 8), S.cloth, xf([0, 1.72, 0.02])));
  g.push(P(cone(0.21, 0.36, 8), col, xf([0, 1.86, -0.05], [-0.3, 0, 0])));
  g.push(P(cyl(0.2, 0.5, 1.25, 6), jitter(col, 0.02), xf([0, 0.95, -0.3], [-0.3, 0, 0], [1, 1, 0.22]), S.glove));
  for (const s of [-1, 1]) {
    g.push(P(cyl(0.075, 0.09, 0.8, 6), S.glove, xf([s * 0.13, 0.45, s * 0.12], [s * 0.5, 0, 0])));
    g.push(P(cyl(0.06, 0.07, 0.62, 6), col, xf([s * 0.28, 1.42, 0.3], [1.35 - s * 0.3, 0, -s * 0.2])));
  }
  return mergeGeometries(g);
}

// ---------- the scene's story ----------
const TARGET = new THREE.Vector3(-1.5, 0, -19); // where the player's spell lands
const dummy = new THREE.Object3D();

function scatterSwarm() {
  const spots = [], climbers = [], flyers = [];
  let guard = 0;
  while (spots.length < 300 && guard++ < 6000) {
    const z = -6 - Math.pow(R(), 0.8) * 62, half = Math.min(HALL - 1.2, 3.5 + Math.abs(z) * 0.3);
    const x = rr(-half, half), y = groundY(x, z);
    if (y === null) continue;
    const d = Math.hypot(x - TARGET.x, z - TARGET.z);
    if (d < 4.2) continue;
    if (spots.some((s) => Math.hypot(s[0] - x, s[2] - z) < 0.85)) continue;
    spots.push([x, y, z]);
  }
  for (let i = 0; i < 26; i++) {
    const side = i % 2 ? 1 : -1;
    climbers.push([side * (wallX - 0.25), rr(1.2, 7.5), rr(-14, -58), side]);
  }
  for (let i = 0; i < 11; i++) {
    const a = rr(0, 6.28), d = rr(1.8, 4.6);
    flyers.push([TARGET.x + Math.cos(a) * d, rr(1.4, 4.6), TARGET.z + Math.sin(a) * d]);
  }
  const leapers = [[-2.6, 1.7, -3.2], [3.4, 0.9, -5.5], [1.5, 2.6, -7.5]];
  const [bodyG, eyeG] = fodderGeo(S.enemy);
  const n = spots.length + climbers.length + flyers.length + leapers.length;
  const bodies = new THREE.InstancedMesh(bodyG, solidMat, n);
  const eyes = new THREE.InstancedMesh(eyeG, fxMat('#ffffff', { vertexColors: true }), n);
  bodies.castShadow = bodies.receiveShadow = true;
  eyes.layers.set(FX);
  let i = 0;
  const col = new THREE.Color();
  const put = (p, rot, s) => {
    dummy.position.set(...p); dummy.rotation.set(...rot); dummy.scale.setScalar(s); dummy.updateMatrix();
    bodies.setMatrixAt(i, dummy.matrix); eyes.setMatrixAt(i, dummy.matrix);
    bodies.setColorAt(i, col.setScalar(rr(0.78, 1.12)));
    i++;
  };
  const face = (x, z) => Math.atan2(camera.position.x - x, camera.position.z - z);
  for (const p of spots) put(p, [rr(-0.1, 0.25), face(p[0], p[2]) + rr(-0.4, 0.4), rr(-0.12, 0.12)], rr(0.85, 1.25));
  for (const [x, y, z, side] of climbers) put([x, y, z], [-1.3, 0, side * 1.45, 'ZYX'], rr(0.9, 1.15));
  for (const p of flyers) put(p, [rr(0, 6), rr(0, 6), rr(0, 6)], rr(0.9, 1.1));
  for (const p of leapers) put(p, [0.75, face(p[0], p[2]), rr(-0.3, 0.3)], 1.15);
  scene.add(bodies, eyes);

  const elites = [[5.2, -15, 0], [-6.5, -29, 0], [2.5, -43, 0], [-3, -56, 0]];
  const [eb, ee] = eliteGeo(S.elite);
  const elB = new THREE.InstancedMesh(eb, solidMat, elites.length);
  const elE = new THREE.InstancedMesh(ee, fxMat('#ffffff', { vertexColors: true }), elites.length);
  elB.castShadow = elB.receiveShadow = true; elE.layers.set(FX);
  elites.forEach(([x, z], k) => {
    const y = groundY(x, z) ?? 0;
    dummy.position.set(x, y, z); dummy.rotation.set(0, face(x, z) + rr(-0.3, 0.3), 0); dummy.scale.setScalar(1.25); dummy.updateMatrix();
    elB.setMatrixAt(k, dummy.matrix); elE.setMatrixAt(k, dummy.matrix);
    halo([x, y + 2.2, z + 1.2], 1.6, S.elite.eye, 0.3);
  });
  scene.add(elB, elE);
  return elites;
}

function ribbon(from, to, w0, w1, color, opacity) {
  const a = new THREE.Vector3(...from), b = new THREE.Vector3(...to);
  const dir = b.clone().sub(a), view = a.clone().sub(camera.position);
  const side = dir.clone().cross(view).normalize();
  const v = [a.clone().addScaledVector(side, w0), a.clone().addScaledVector(side, -w0), b.clone().addScaledVector(side, w1), b.clone().addScaledVector(side, -w1)];
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(v.flatMap((p) => [p.x, p.y, p.z]), 3));
  g.setIndex([0, 1, 2, 2, 1, 3]);
  return addFx(g, color, glow(color, opacity));
}
function bolt(a, b, color, hot, r = 0.16) {
  const A = new THREE.Vector3(...a), B = new THREE.Vector3(...b), mid = A.clone().lerp(B, 0.5), len = A.distanceTo(B);
  const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), B.clone().sub(A).normalize());
  const outer = addFx(new THREE.OctahedronGeometry(1), color); outer.scale.set(r, len / 2, r); outer.position.copy(mid); outer.quaternion.copy(q);
  const inner = addFx(new THREE.OctahedronGeometry(1), hot); inner.scale.set(r * 0.45, len * 0.4, r * 0.45); inner.position.copy(mid); inner.quaternion.copy(q);
}
function lightning(points, color, hot, r) {
  const jag = [];
  for (let i = 0; i < points.length - 1; i++) {
    const a = new THREE.Vector3(...points[i]), b = new THREE.Vector3(...points[i + 1]);
    for (let k = 0; k < 5; k++) jag.push(a.clone().lerp(b, k / 5).add(new THREE.Vector3(rr(-1, 1), rr(-1, 1), rr(-1, 1)).multiplyScalar(k ? 0.45 : 0)));
  }
  jag.push(new THREE.Vector3(...points.at(-1)));
  for (let i = 0; i < jag.length - 1; i++) {
    const a = jag[i], b = jag[i + 1], len = a.distanceTo(b);
    for (const [c, rad] of [[color, r], [hot, r * 0.4]]) {
      const m = addFx(cyl(rad, rad, len, 5), c);
      m.position.copy(a).lerp(b, 0.5);
      m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize());
    }
  }
  points.forEach((p) => halo(p, 2.2, color, 0.5));
}

function buildSpells(elites, handWorld) {
  const tex = glyphTexture(11), tex2 = glyphTexture(29, 4);
  const ty = (groundY(TARGET.x, TARGET.z) ?? 0);
  // the player's spell: a lance volley, landing as a glyph-marked burst
  const aim = new THREE.Vector3(TARGET.x, ty + 0.9, TARGET.z);
  for (const [t0, t1, off] of [[0.1, 0.3, [0.25, 0.5, 0]], [0.36, 0.6, [-0.8, 1.5, 0]], [0.64, 0.92, [0.5, 0.9, 0]]]) {
    const a = handWorld.clone().lerp(aim, t0).add(new THREE.Vector3(...off)), b = handWorld.clone().lerp(aim, t1).add(new THREE.Vector3(...off));
    bolt(a.toArray(), b.toArray(), S.spell, S.spellHot, 0.16 + t0 * 0.4);
    ribbon(handWorld.clone().lerp(aim, Math.max(0.03, t0 - 0.25)).add(new THREE.Vector3(...off)).toArray(), a.toArray(), 0.0, 0.09 + t0 * 0.16, S.spell, 0.55);
    halo(b.toArray(), 0.9 + t0, S.spell, 0.45);
  }
  const decal = glyphDisc(tex, 5.6, S.spell, 1); decal.rotation.x = -Math.PI / 2; decal.position.set(TARGET.x, ty + 0.2, TARGET.z);
  const spikes = [];
  for (let i = 0; i < 22; i++) {
    const a = rr(0, 6.28), d = rr(0.2, 3.2), h = rr(2.2, 6.5) * (1 - d / 5);
    spikes.push(P(cone(0.26 + h * 0.07, h, 5), S.spellHot, xf([TARGET.x + Math.cos(a) * d, ty, TARGET.z + Math.sin(a) * d], [Math.sin(a) * d * 0.28, 0, -Math.cos(a) * d * 0.28]).multiply(xf([0, h / 2, 0])), S.spell));
  }
  addSolid(spikes);
  const wave = addFx(new THREE.TorusGeometry(4.6, 0.12, 4, 48), S.spellHot); wave.rotation.x = Math.PI / 2; wave.position.set(TARGET.x, ty + 0.5, TARGET.z);
  for (let i = 0; i < 40; i++) {
    const a = rr(0, 6.28), d = rr(1, 5.5);
    const sp = addFx(new THREE.TetrahedronGeometry(rr(0.06, 0.16)), R() < 0.5 ? S.spell : S.spellHot);
    sp.position.set(TARGET.x + Math.cos(a) * d, ty + rr(0.4, 5), TARGET.z + Math.sin(a) * d); sp.rotation.set(rr(0, 3), rr(0, 3), 0);
  }
  halo([TARGET.x, ty + 1.4, TARGET.z], 7, S.spell, 0.3);

  // teammate 1: wall-running on the left, laying a line of flame
  const m1 = new THREE.Mesh(mageGeo(S.ally1), solidMat); m1.castShadow = true;
  m1.scale.setScalar(1.25); m1.position.set(-wallX + 1.3, 2.6, -12); m1.rotation.set(-0.2, Math.PI, 0.55, 'YXZ'); scene.add(m1);
  for (let i = 0; i < 9; i++) {
    const z = -16 - i * 1.7, x = -7.5 + Math.sin(i * 1.3) * 0.6 + i * 0.25, y = groundY(x, z) ?? 0, h = rr(1.6, 3.2);
    const f = addFx(cone(0.75, h, 6), S.ally1); f.position.set(x, y + h / 2, z); f.rotation.set(0, rr(0, 3), rr(-0.15, 0.15));
    const f2 = addFx(cone(0.4, h * 0.6, 6), '#fff3b0'); f2.position.set(x, y + h * 0.3, z + 0.1);
    if (i % 3 === 0) halo([x, y + 1, z], 4, S.ally1, 0.3);
  }
  bolt([-wallX + 1.6, 4.4, -12.8], [-8.6, 1.4, -16.4], S.ally1, '#fff3b0', 0.14);

  // teammate 2: mid double-jump on the right, beam locked on an elite
  const e0 = elites[0];
  const m2 = new THREE.Mesh(mageGeo(S.ally2), solidMat); m2.castShadow = true;
  m2.scale.setScalar(1.25); m2.position.set(9.5, 7.2, -27); m2.rotation.set(-0.35, Math.PI + 0.6, 0.15, 'YXZ'); scene.add(m2);
  const from = new THREE.Vector3(9.2, 8.5, -26.3), to = new THREE.Vector3(e0[0], (groundY(e0[0], e0[1]) ?? 0) + 2.6, e0[1]);
  const len = from.distanceTo(to), q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), to.clone().sub(from).normalize());
  for (const [rad, c, o] of [[0.34, S.ally2, glow(S.ally2, 0.45)], [0.16, S.ally2, {}], [0.07, '#ffffff', {}]]) {
    const b = addFx(cyl(rad, rad, len, 8), c, o); b.position.copy(from).lerp(to, 0.5); b.quaternion.copy(q);
  }
  for (let i = 0; i < 5; i++) {
    const rg = addFx(new THREE.TorusGeometry(0.5 + (i % 2) * 0.2, 0.035, 4, 24), S.ally2);
    rg.position.copy(from).lerp(to, 0.15 + i * 0.18); rg.quaternion.copy(q); rg.rotateX(Math.PI / 2);
  }
  const hit = glyphDisc(tex2, 1.6, S.ally2, 1); hit.position.copy(to); hit.lookAt(from);
  halo(to.toArray(), 4.5, S.ally2, 0.5);
  halo(from.toArray(), 1.6, S.ally2, 0.5);

  // teammate 3 is off screen: their chain lightning arcs through the back line
  const chain = [[11.5, 11, -34], [6, 2.2, -40], [2.5, 3.4, -43], [-1, 1.6, -48], [-3, 3.6, -56], [-7, 1.4, -52]];
  lightning(chain.map(([x, y, z]) => [x, (groundY(x, z) ?? 0) + y, z]), S.ally3, '#ffffff', 0.13);
}

// ---------- first-person hands ----------
function buildHand(mirror, curl, spread = 1) {
  const g = [];
  const palmM = xf([0, 0, 0]);
  g.push(P(new RoundedBoxGeometry(0.092, 0.1, 0.034, 3, 0.014), S.glove, palmM));
  g.push(P(new RoundedBoxGeometry(0.07, 0.05, 0.012, 2, 0.005), S.metal, xf([0, 0.012, 0.02])));
  const fingers = [[-0.034, 0.05, [0.044, 0.027, 0.023], 0.0108, 0.2], [-0.011, 0.054, [0.049, 0.031, 0.025], 0.011, 0.05],
    [0.012, 0.051, [0.045, 0.028, 0.023], 0.0105, -0.1], [0.034, 0.044, [0.034, 0.021, 0.019], 0.0095, -0.26]];
  fingers.forEach(([x, y, lens, r, splay], fi) => {
    let m = xf([x, y, 0], [0, 0, splay * spread]);
    lens.forEach((l, j) => {
      m = m.clone().multiply(xf([0, 0, 0], [-(curl[j] + fi * 0.04), 0, 0]));
      g.push(P(new THREE.CapsuleGeometry(r * (1 - j * 0.08), l, 3, 8), j === 0 ? S.glove : S.cloth, m.clone().multiply(xf([0, l / 2, 0]))));
      if (j === 0) g.push(P(new RoundedBoxGeometry(r * 2.1, l * 0.75, 0.008, 1, 0.003), S.metal, m.clone().multiply(xf([0, l / 2, r * 0.9]))));
      m.multiply(xf([0, l, 0]));
    });
  });
  let m = xf([-0.046, -0.028, -0.004], [0, 0.5, 0.95 * spread]);
  [0.042, 0.032, 0.026].forEach((l, j) => {
    m = m.clone().multiply(xf([0, 0, 0], [-curl[j] * 0.5, 0, -0.15 * j]));
    g.push(P(new THREE.CapsuleGeometry(0.0125 - j * 0.001, l, 3, 8), j === 0 ? S.glove : S.cloth, m.clone().multiply(xf([0, l / 2, 0]))));
    m.multiply(xf([0, l, 0]));
  });
  // wrist, bracer and sleeve
  g.push(P(cyl(0.034, 0.04, 0.07, 12), S.glove, xf([0, -0.075, 0], [0, 0, 0], [1.15, 1, 0.8])));
  g.push(P(cyl(0.045, 0.055, 0.17, 12), S.metal, xf([0, -0.19, 0], [0, 0, 0], [1.1, 1, 0.9]), S.glove));
  for (const y of [-0.115, -0.2, -0.275]) g.push(P(cyl(0.058, 0.058, 0.018, 12), S.metal, xf([0, y, 0], [0, 0, 0], [1.1, 1, 0.9])));
  g.push(P(cyl(0.06, 0.13, 0.5, 12), S.cloth, xf([0, -0.52, 0]), S.cloth));
  g.push(P(cyl(0.064, 0.066, 0.035, 12), S.trim, xf([0, -0.29, 0])));
  const hand = new THREE.Group();
  const mesh = addSolid(g, hand);
  mesh.receiveShadow = false;
  const rune = glyphDisc(glyphTexture(5, 4), 0.03, S.spell, 1);
  rune.position.set(0, 0.012, 0.028); hand.add(rune);
  if (mirror) hand.scale.x = -1;
  camera.add(hand);
  return hand;
}

function buildHands() {
  const right = buildHand(false, [0.12, 0.3, 0.25], 1.15);
  right.position.set(0.27, -0.23, -0.5);
  right.rotation.set(-0.5, -0.2, 0.3);
  const ring = glyphDisc(glyphTexture(11), 0.14, S.spell, 1);
  ring.position.set(0.12, -0.09, -0.8); ring.rotation.set(0.1, -0.12, 0.3); camera.add(ring);
  const ring2 = glyphDisc(glyphTexture(29, 4), 0.085, S.spellHot, 0.9);
  ring2.position.set(0.1, -0.075, -0.96); ring2.rotation.set(0.1, -0.12, -0.5); camera.add(ring2);
  halo([0.12, -0.09, -0.78], 0.18, S.spell, 0.35, camera);

  const left = buildHand(true, [0.45, 0.6, 0.45], 0.8);
  left.position.set(-0.33, -0.29, -0.5);
  left.rotation.set(-0.75, 0.45, -0.55);
  // the off hand holds the spell being typed: rune tiles in sequence, like a stratagem input
  const focus = new THREE.Group();
  focus.position.set(-0.2, -0.17, -0.56); focus.rotation.set(0, 0.3, 0.1); camera.add(focus);
  const tilesTex = glyphTexture(5, 4);
  const parts = [];
  for (let i = 0; i < 4; i++) {
    const x = (i - 1.5) * 0.056, done = i < 3;
    const face = addFx(new THREE.PlaneGeometry(0.046, 0.046), S.glove, { transparent: true, opacity: done ? 0.8 : 0.4, depthWrite: false, side: THREE.DoubleSide }, focus);
    face.position.set(x, i % 2 ? 0.008 : 0, 0);
    const rn = addFx(new THREE.PlaneGeometry(0.04, 0.04), done ? S.spellHot : S.cloth, { map: glyphTexture(40 + i, 3), transparent: true, opacity: done ? 1 : 0.45, depthWrite: false, side: THREE.DoubleSide }, focus);
    rn.position.set(x, i % 2 ? 0.008 : 0, 0.001);
    parts.push(rn);
  }
  void tilesTex; void parts;
  const pos = new THREE.Vector3();
  camera.updateMatrixWorld(true);
  ring.getWorldPosition(pos);
  return pos;
}

// ---------- minimal HUD: one line of information, out of the way ----------
function buildHud() {
  const css = (el, s) => Object.assign(el.style, s);
  const hud = document.createElement('div');
  css(hud, { position: 'fixed', inset: '0', pointerEvents: 'none', fontFamily: 'Helvetica, Arial, sans-serif', color: '#fff' });
  const dot = document.createElement('div');
  css(dot, { position: 'absolute', left: '50%', top: '50%', width: '5px', height: '5px', margin: '-3px', borderRadius: '50%', background: '#fff', boxShadow: '0 0 0 1.5px rgba(0,0,0,.45)' });
  const bar = document.createElement('div');
  css(bar, { position: 'absolute', left: '50%', bottom: '34px', width: '260px', height: '5px', marginLeft: '-130px', background: 'rgba(0,0,0,.35)', borderRadius: '3px' });
  const fill = document.createElement('div');
  css(fill, { width: '72%', height: '100%', background: '#fff', borderRadius: '3px' });
  bar.appendChild(fill);
  hud.append(dot, bar);
  document.body.appendChild(hud);
}

// ---------- post: the part that most defines each direction ----------
function render() {
  const w = W * DPR, h = H * DPR;
  const colorRT = new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples: 4 });
  const normalRT = new THREE.WebGLRenderTarget(w, h, { depthTexture: new THREE.DepthTexture(w, h), minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter });
  camera.layers.enableAll();
  renderer.setRenderTarget(colorRT); renderer.render(scene, camera);
  camera.layers.set(0);
  const fog = scene.fog; scene.fog = null;
  scene.overrideMaterial = new THREE.MeshNormalMaterial({ flatShading: STYLE === 'prism' });
  renderer.setRenderTarget(normalRT); renderer.setClearColor(0x8080ff); renderer.render(scene, camera);
  scene.overrideMaterial = null; scene.fog = fog;

  const mode = { ink: 1, prism: 2, paint: 3 }[STYLE];
  const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({
    uniforms: {
      tColor: { value: colorRT.texture }, tNormal: { value: normalRT.texture }, tDepth: { value: normalRT.depthTexture },
      px: { value: new THREE.Vector2(1 / w, 1 / h) }, near: { value: camera.near }, far: { value: camera.far }, dpr: { value: DPR },
    },
    vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }',
    fragmentShader: `
      #define MODE ${mode}
      varying vec2 vUv; uniform sampler2D tColor, tNormal, tDepth; uniform vec2 px; uniform float near, far, dpr;
      float lin(vec2 uv){ float z = texture2D(tDepth, uv).x * 2.0 - 1.0; return 2.0*near*far / (far + near - z*(far - near)); }
      vec3 srgb(vec3 c){ c = clamp(c, 0.0, 1.0); return mix(c*12.92, 1.055*pow(c, vec3(1.0/2.4)) - 0.055, step(0.0031308, c)); }
      vec3 kuwahara(vec2 uv, float r){
        vec3 best = vec3(0.0); float bestV = 1e9;
        for (int q = 0; q < 4; q++) {
          vec2 sgn = vec2(q == 0 || q == 2 ? -1.0 : 1.0, q < 2 ? -1.0 : 1.0);
          vec3 m = vec3(0.0), m2 = vec3(0.0); float n = 0.0;
          for (float i = 0.0; i <= 4.0; i++) for (float j = 0.0; j <= 4.0; j++) {
            vec3 c = min(texture2D(tColor, uv + sgn * vec2(i, j) * px * r / 4.0).rgb, vec3(1.5));
            m += c; m2 += c*c; n += 1.0;
          }
          m /= n; m2 = abs(m2/n - m*m);
          float v = m2.r + m2.g + m2.b;
          if (v < bestV) { bestV = v; best = m; }
        }
        return best;
      }
      void main(){
        float d = lin(vUv);
        float wpx = dpr * mix(1.5, 0.75, smoothstep(6.0, 70.0, d));
        vec2 o = px * wpx;
        float d1 = lin(vUv + vec2(o.x, 0.0)), d2 = lin(vUv - vec2(o.x, 0.0)), d3 = lin(vUv + vec2(0.0, o.y)), d4 = lin(vUv - vec2(0.0, o.y));
        float dn = min(min(d1, d2), min(d3, d4));
        float de = smoothstep(0.04, 0.1, (max(max(d1, d2), max(d3, d4)) - dn) / dn);
        vec3 n0 = texture2D(tNormal, vUv).xyz;
        float ne = length(texture2D(tNormal, vUv + vec2(o.x, 0.0)).xyz - n0) + length(texture2D(tNormal, vUv - vec2(o.x, 0.0)).xyz - n0)
                 + length(texture2D(tNormal, vUv + vec2(0.0, o.y)).xyz - n0) + length(texture2D(tNormal, vUv - vec2(0.0, o.y)).xyz - n0);
        ne = smoothstep(0.9, 1.5, ne);
        float fade = 1.0 - smoothstep(60.0, 260.0, dn);
        #if MODE == 3
          vec3 c = kuwahara(vUv, 6.0 * dpr * mix(1.0, 0.5, smoothstep(0.5, 2.0, d) * (1.0 - smoothstep(8.0, 40.0, d))));
        #else
          vec3 c = texture2D(tColor, vUv).rgb;
        #endif
        c = srgb(c);
        #if MODE == 1
          float lum = dot(c, vec3(0.299, 0.587, 0.114));
          vec2 fc = gl_FragCoord.xy / dpr;
          float hatch = step(0.62, fract((fc.x + fc.y) / 5.0)) * (1.0 - smoothstep(0.2, 0.42, lum)) * step(d, 500.0);
          c *= 1.0 - hatch * 0.28;
          float edge = max(de, ne * 0.9 * (1.0 - smoothstep(25.0, 90.0, d))) * mix(0.55, 1.0, fade);
          c = mix(c, vec3(0.07, 0.05, 0.12), edge * 0.94);
        #elif MODE == 2
          float edge = de * fade;
          c += vec3(0.75, 1.0, 0.95) * edge * 0.5;
          c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);
        #else
          float g = fract(sin(dot(floor(gl_FragCoord.xy / dpr / 1.5), vec2(12.9898, 78.233))) * 43758.5453);
          c *= 0.97 + g * 0.06;
          c = mix(c, vec3(0.16, 0.1, 0.14), de * 0.3 * fade);
          c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 1.12);
        #endif
        vec2 v = vUv - 0.5;
        c *= 1.0 - dot(v, v) * 0.35;
        gl_FragColor = vec4(c, 1.0);
      }`,
    depthTest: false,
  }));
  const s2 = new THREE.Scene(); s2.add(quad);
  renderer.setRenderTarget(null);
  renderer.render(s2, new THREE.Camera());
}

// ---------- go ----------
addSky();
({ ink: buildCastle, prism: buildCrystal, paint: buildTemple })[STYLE]();
const elites = scatterSwarm();
buildBoss(STYLE === 'paint' ? [0, 40, -118] : [-4, 44, -120], 15);
const handWorld = buildHands();
buildSpells(elites, handWorld);
buildHud();
render();
window.__done = true;
