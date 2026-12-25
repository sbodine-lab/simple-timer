// Spoilers! What is coming to the town and the timer over the year. If you would rather be surprised, close this file.

/// Twelve worlds, one a month. `day` and `night` go from the front of the water up to the top of the sky, as in the app.
/// `air` drifts by while it is light and `dark` after sunset. `wear` is what Pip gets there, `tint` a breath of the world in the page's own sky.
/// `town` is how the island in town.js is dressed: `trees`, the one `mark` by the water, `small` things along the right and one that is `afloat`, each with
/// how many units wide its picture is, if that isn't 1.9, how high its middle sits, if that isn't .82, and its place. `sea` is the color around it. `white` roofs, `ground` of its own, or no water around it (`dry`). Art/page/town.py brings the pictures.
export const worlds = {
  lights: { name: 'Northern Lights', wear: ['earmuffs'], air: 'snow', tint: '#e2eff9', day: ['#8ec3dd', '#b5dceb', '#eaf5fb', '#9fc3ea'], night: ['#14284f', '#1d3a63', '#2c5577', '#0a1030'], town: { white: 1, trees: ['pine', 'pine', 'oak'], mark: ['igloo', 3.1], small: [['penguin', 1.9]], afloat: ['iceberg', 3.1] } },
  sugar: { name: 'Sugar Town', wear: ['lollipop'], air: 'sprinkles', tint: '#fde3ec', day: ['#f7b7cf', '#fad0de', '#fff1e6', '#bfe3f2'], night: ['#5a3a78', '#7a4f92', '#a86fa5', '#2b1b4d'], town: { white: 1, ground: 1, trees: ['lolly', 'lolly-b', 'gumdrop', 'cane'], mark: ['gingerbread', 3.6], small: [['donut', 3.1], ['gumdrop', 1.9]] } },
  puddle: { name: 'Puddle Days', wear: ['rainhat'], air: 'rain', tint: '#dde9ee', day: ['#6fa9be', '#9cc7d2', '#e3eef0', '#93b4cc'], night: ['#1b2f4a', '#294561', '#3c5872', '#111c33'], town: { trees: ['oak', 'pine', 'oak'], mark: ['bigduck', 3.6], small: [['umbrella', 3.1]], afloat: ['paperboat', 3.1] } },
  blossom: { name: 'Blossom', wear: ['flowercrown'], air: 'petals', tint: '#fdebf0', day: ['#74c3d8', '#a6dde4', '#fdebf0', '#a9cff2'], night: ['#22305e', '#3a4579', '#6c5a8e', '#131a3c'], town: { trees: ['oak-p', 'oak-p', 'tulips'], mark: ['cherry', 3.6], small: [['tulips', 1.9], ['tulips', 1.9]], afloat: ['swan', 3.1] } },
  cloud: { name: 'Cloud Kingdom', wear: ['aviator'], air: 'seeds', dark: 'none', tint: '#e3f0fd', day: ['#9fcdf6', '#c9e3fa', '#fff1df', '#5fa8f0'], night: ['#3a4a82', '#4f5f9c', '#6c74b0', '#121a44'], town: { dry: 1, sea: '#ffffff', trees: ['oak', 'puff', 'pine'], mark: ['aerostat', 3.6, 1.25], small: [['puff', 1.9]], afloat: ['billow', 3.1] } },
  beach: { name: 'Beach Days', wear: ['shades'], air: 'none', tint: '#dcf4f8', day: ['#2fbfc9', '#6fdcd8', '#fff4dc', '#5cb8f5'], night: ['#0e3b5c', '#17547a', '#2a6b8c', '#0a1838'], town: { ground: 1, trees: [['palm', 2.6], ['palm', 2.6], ['palm-b', 2.6]], mark: ['sandcastle', 3.1], small: [['parasol', 3.1], ['surfboards', 3.1]] } },
  camp: { name: 'Summer Camp', wear: ['ranger'], air: 'none', dark: 'fireflies', tint: '#edf3dc', day: ['#4f9fa8', '#84c2be', '#f6f0d2', '#7db9e6'], night: ['#102a3c', '#1c4250', '#33606a', '#0a1530'], town: { trees: ['pine', 'pine', 'oak'], mark: ['campfire', 3.1], small: [['tent', 3.1], ['tent-b', 3.1]], afloat: ['canoe', 3.1] } },
  moon: { name: 'Moon Base', wear: ['helmet'], air: 'none', tint: '#e6e1f7', day: ['#2a2550', '#3b3468', '#544a86', '#120e2c'], night: ['#17142f', '#211c42', '#322b5c', '#07060f'], town: { dry: 1, sea: '#cdc8e2', ground: 1, trees: ['moonrock', 'crystal', 'moonrock'], mark: ['dome', 3.6], small: [['dish', 3.1]], afloat: ['crater', 3.1] } },
  orchard: { name: 'Apple Orchard', wear: ['apple'], air: 'leaves', dark: 'none', tint: '#fdeccf', day: ['#6fb4c6', '#a5d3d6', '#ffe9c4', '#9cc6e8'], night: ['#2a2e55', '#40406b', '#74527a', '#171a3a'], town: { ground: 1, trees: ['appletree', 'appletree', 'oak-f'], mark: ['scarecrow', 3.1], small: [['crates', 3.1], ['hay', 3.1]] } },
  mushroom: { name: 'Mushroom Wood', wear: ['shroom'], air: 'leaves', dark: 'spores', tint: '#f3e6d2', day: ['#5f9ca2', '#9cc6b6', '#fce4c0', '#a9b4e2'], night: ['#1d2146', '#2f2f5e', '#4b3d70', '#0f0f2a'], town: { ground: 1, trees: ['shroom', 'shroom-b', 'oak-f'], mark: ['bigshroom', 3.6], small: [['hedgehog', 1.9], ['stump', 3.1]] } },
  railway: { name: 'Little Railway', wear: ['conductor'], air: 'leaves', dark: 'none', tint: '#f8e7d6', day: ['#6fa5be', '#a8cbd5', '#ffe0c4', '#a9c0e4'], night: ['#232c4c', '#35406a', '#5c4e72', '#12172f'], town: { trees: ['oak-f', 'pine', 'oak-f'], mark: ['station', 3.6], small: [['wagon0', 1.2, .15, -.5, -3.42], ['loco0', 1.2, .15, .62, -3.42]] } },
  christmas: { name: 'Christmas', wear: ['santa'], air: 'snow', tint: '#e9eef8', day: ['#8cc4de', '#b8deed', '#f0f7ff', '#c2def7'], night: ['#1a2957', '#293d75', '#3d4585', '#12173b'], town: { white: 1, trees: ['litpine', 'oak', 'litpine', 'litpine', 'oak'], mark: ['bigtree', 3.6], small: [['snowman', 3.1]] } },
};
/// The days that are laid over a world. What they leave out stays as the world has it.
export const holidays = {
  lunar: { name: 'Lunar New Year', air: 'lanterns', dark: 'lanterns' },
  valentine: { name: 'Valentine’s Day', wear: ['hearts'], air: 'hearts', dark: 'hearts' },
  easter: { name: 'Easter', wear: ['bunny'] },
  july: { name: 'July 4', dark: 'fireworks' },
  halloween: { name: 'Halloween', wear: ['witch'] },
  harvest: { name: 'Thanksgiving' },
  newyear: { name: 'New Year', dark: 'fireworks' },
};
export const months = ['lights', 'sugar', 'puddle', 'blossom', 'cloud', 'beach', 'camp', 'moon', 'orchard', 'mushroom', 'railway', 'christmas'];

/// Thirteen pairs for the weeks. A month's first, third and fifth Monday bring its first pair, the second and fourth its second. A new one comes at four in the morning.
export const pairs = {
  dark: ['aurora', 'moonlight'], snowed: ['frost', 'cocoa'], sweet: ['bubblegum', 'caramel'], rainy: ['puddle', 'thunder'], bloom: ['blossom', 'lavender'], sky: ['cobalt', 'cloud'],
  sea: ['lagoon', 'sandbar'], fire: ['ember', 'pine'], fruit: ['citrus', 'melon'], space: ['orbit', 'comet'], orchard: ['apple', 'wheat'], trick: ['pumpkin', 'phantom'], fireside: ['maple', 'plum'],
};
/// How the later ones look, in the same words as the others in clock.js. `last` is the ink when time is up.
export const looks = {
  frost: { name: 'Frost', left: 0xb4e6ee, tray: 0xf2fbfd, end: 0x2a7f98, ink: 0x0f3a46 }, cocoa: { name: 'Cocoa', left: 0x8a5a44, tray: 0x2e1d17, end: 0xb9583a },
  bubblegum: { name: 'Bubblegum', left: 0xf78fc0, tray: 0xfdf0f7, end: 0xd43c86, ink: 0x4f1236 }, caramel: { name: 'Caramel', left: 0xc98b4c, tray: 0xfbf2e6, end: 0x9a5a1e, ink: 0x351e08 },
  puddle: { name: 'Puddle', tray: 0x93b0bd, still: 0xeff4f6, end: 0x3f6f84, ink: 0x10272f, own: 'ring' }, thunder: { name: 'Thunder', left: 0x5b6680, tray: 0x262c3b, end: 0xf2c53d, last: 0x2b2410 },
  lagoon: { name: 'Lagoon', left: 0x6fd6c6, tray: 0xeffbf8, end: 0x15857a, ink: 0x0b3f3b }, sandbar: { name: 'Sandbar', still: 0xebcf9c, tray: 0xcdebe7, end: 0x2b8790, ink: 0x43330f, own: 'shore' },
  ember: { name: 'Ember', left: 0xa3301f, to: 0xd55f2b, tray: 0x2a1512, end: 0xd55f2b, own: 'ember' }, pine: { name: 'Pine', left: 0x2f6b52, tray: 0x14302a, end: 0xb0761a },
  orbit: { name: 'Orbit', left: 0x3d3a78, tray: 0x100f24, end: 0x7a5bd6, own: 'orbit' }, comet: { name: 'Comet', left: 0x1b2c5c, to: 0x5a8acb, tray: 0x0c1228, end: 0x3672d0, own: 'comet' },
  apple: { name: 'Apple', left: 0x9ccb4b, tray: 0xf7faec, end: 0xc9382f, ink: 0x2d3a10 }, wheat: { name: 'Wheat', left: 0xddb044, tray: 0xfcf6e4, end: 0xa8651a, ink: 0x47350c },
  pumpkin: { name: 'Pumpkin', left: 0xdb6a1e, tray: 0x2b1736, end: 0x7a45b5 }, phantom: { name: 'Phantom', left: 0x6a46a2, tray: 0x17102a, end: 0xd6651c },
  maple: { name: 'Maple', left: 0xf08e55, tray: 0xfdf3ea, end: 0xc4481f, ink: 0x451f07 }, plum: { name: 'Plum', left: 0x8a3f66, tray: 0x2a1525, end: 0xc94a72 },
};
export const weeks = [['snowed', 'dark'], ['sweet', 'snowed'], ['rainy', 'sky'], ['bloom', 'rainy'], ['sky', 'bloom'], ['sea', 'sky'], ['fire', 'sea'], ['fruit', 'space'], ['orchard', 'fire'], ['trick', 'orchard'], ['fireside', 'orchard'], ['dark', 'fireside']];
