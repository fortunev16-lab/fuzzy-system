// Seeds My Squad community activity with the existing seed members so the app
// feels alive. Uses the same public app write paths as the Flutter app.
// Run: node tools/seed_alive.mjs
//
// It writes: leaderboard activity, handles, codes, collab posts, builder
// feedback (with votes and builder replies), Explore ratings, comments,
// promotion stats, squads (with members, codes and cheers), quests,
// pending spotlight requests and pending Explore listing requests.
// It never writes bandwidth_logs, and it never changes real admin accounts.
// A full JSON backup is saved to the OS temp folder before any write.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const DB = 'https://my-squad-ke-default-rtdb.firebaseio.com';
const now = Date.now();
const MIN = 60_000;
const HOUR = 60 * MIN;
const DAY = 24 * HOUR;

// ---------------------------------------------------------------------------
// Deterministic random helpers (same data on every run).
// ---------------------------------------------------------------------------
let rngState = 0x5eed2027;
function rnd() {
  rngState |= 0;
  rngState = (rngState + 0x6d2b79f5) | 0;
  let t = Math.imul(rngState ^ (rngState >>> 15), 1 | rngState);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const randInt = (a, b) => a + Math.floor(rnd() * (b - a + 1));
const pick = (arr) => arr[Math.floor(rnd() * arr.length)];
function shuffle(arr) {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rnd() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

const pad2 = (n) => String(n).padStart(2, '0');
function dateKey(ts) {
  const d = new Date(ts);
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
}
function weekKeyOf(ts) {
  const d = new Date(ts);
  const offset = (d.getDay() + 6) % 7;
  return dateKey(
    new Date(d.getFullYear(), d.getMonth(), d.getDate() - offset).getTime(),
  );
}
function dayStart(ts) {
  const d = new Date(ts);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
}
const today = dateKey(now);
const thisWeek = weekKeyOf(now);
const startOfToday = dayStart(now);
const enc = encodeURIComponent;

// ---------------------------------------------------------------------------
// REST helpers
// ---------------------------------------------------------------------------
async function req(method, p, body) {
  const res = await fetch(`${DB}/${p}.json`, {
    method,
    headers:
      body === undefined ? undefined : { 'content-type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.ok) {
    throw new Error(`${method} ${p} -> ${res.status} ${text.slice(0, 200)}`);
  }
  return text ? JSON.parse(text) : null;
}

async function patch(p, body, label) {
  try {
    await req('PATCH', p, body);
    console.log(`  ${label}: OK`);
    return true;
  } catch (e) {
    console.log(`  ${label}: FAILED (${e.message})`);
    return false;
  }
}

async function writeMany(items, method, label, concurrency = 8) {
  let i = 0;
  let ok = 0;
  const fails = [];
  async function worker() {
    for (;;) {
      const idx = i++;
      if (idx >= items.length) return;
      const { p, body } = items[idx];
      try {
        await req(method, p, body);
        ok++;
      } catch (e) {
        fails.push(e.message);
      }
    }
  }
  await Promise.all(
    Array.from({ length: Math.min(concurrency, items.length) }, worker),
  );
  console.log(
    `  ${label}: ${ok}/${items.length} written` +
      (fails.length
        ? `, ${fails.length} failed (e.g. ${fails.slice(0, 2).join(' | ')})`
        : ''),
  );
  return fails;
}

// ---------------------------------------------------------------------------
// Read live data and save a backup. The rules hide the database root, so each
// public node is read on its own.
// ---------------------------------------------------------------------------
async function getNode(name) {
  try {
    const res = await fetch(`${DB}/${name}.json`);
    if (!res.ok) return {};
    const value = await res.json();
    return value ?? {};
  } catch (_) {
    return {};
  }
}
console.log('Reading live nodes...');
const NODES = [
  'leaderboard',
  'handles',
  'codes',
  'promotions',
  'promotion_stats',
  'explore_comments',
  'explore_ratings',
  'builder_feedback',
  'collab_posts',
  'squads',
  'squad_codes',
  'squad_members',
  'squad_cheers',
  'quests',
  'pending_spotlights',
  'pending_promotions',
  'global_stats',
];
const state = {};
for (const name of NODES) {
  state[name] = await getNode(name);
}
if (!state.leaderboard || Object.keys(state.leaderboard).length === 0) {
  console.error('Could not read the leaderboard. Nothing was written.');
  process.exit(1);
}
const backupFile = path.join(os.tmpdir(), `mysquad_backup_${now}.json`);
fs.writeFileSync(backupFile, JSON.stringify(state));
console.log(
  `Read ${Object.keys(state.leaderboard).length} leaderboard members, ` +
    `${Object.keys(state.promotions).length} promotions, ` +
    `${Object.keys(state.collab_posts).length} collab posts.`,
);
console.log('Backup saved:', backupFile);

// ---------------------------------------------------------------------------
// Seed members (real leaderboard records, minus the owner and test devices).
// ---------------------------------------------------------------------------
const excludedUids = new Set([
  'aid_d396d35ec416b1b3', // JOHN WICK (owner test account)
  'aid_4a02abe1ca7233f8', // Friend_4075 (connected test phone)
]);
const users = Object.entries(state.leaderboard)
  .map(([key, v]) => ({
    uid: key,
    handle: String(v.handle ?? ''),
    tagline: String(v.tagline ?? '').trim(),
    streak: Number(v.streak) || 0,
    points: Number(v.points) || 0,
    lifetime: Number(v.lifetime_points) || Number(v.points) || 0,
    referrer: String(v.referrer ?? ''),
    referralCode: String(v.referralCode ?? '').trim(),
  }))
  .filter(
    (u) =>
      u.handle.trim().length > 0 &&
      !/^Friend_/i.test(u.handle.trim()) &&
      !excludedUids.has(u.uid) &&
      !u.uid.startsWith('__probe'),
  )
  .sort((a, b) => b.streak - a.streak || a.uid.localeCompare(b.uid));
const byUid = new Map(users.map((u) => [u.uid, u]));
console.log(`Seed members available: ${users.length}`);

// Top streak holders stay at the top and look active today.
const top = users.slice(0, 30);
const rest = shuffle(users.slice(30));
const online = shuffle([...top.slice(0, 12), ...rest.slice(0, 14)]);
const todayUsers = shuffle([...top.slice(12, 30), ...rest.slice(14, 48)]);
const weekUsers = rest.slice(48, 112);
const oldUsers = rest.slice(112, 162);

// ---------------------------------------------------------------------------
// 1. Leaderboard activity: joins/leaves, streaks, points, taglines, referrals.
// ---------------------------------------------------------------------------
console.log('\n1) Leaderboard activity');
const TAGLINES = [
  'Building in Nairobi 🚀', 'Keep the wave moving', 'Creator. Builder. Dreamer.',
  'Tech and coffee ☕', 'Always shipping', 'Squad over everything',
  'Music first 🎧', 'Learning every day', 'Nairobi to the world 🌍',
  'Grind mode', 'Design with heart', 'Stories that move people',
  'Making ideas real', 'Coding late nights 💻', 'Small steps, big wins',
  'Born to create', 'Let us build together', 'On the come up',
  'Good vibes only', 'Support local talent', 'The future is ours',
  'Hustle and flow', 'Ask me about my project', 'Just getting started',
  'Lagos to Nairobi', 'Quiet grind', 'One wave at a time',
  'Fueled by chai', 'Turning ideas into apps', 'Artist and builder',
  'Always open to collabs', 'Chasing the dream', 'High energy ⚡',
  'Community first', 'Big things coming', 'Keep it real',
  'Lover of good sound', 'Football and code', 'More light, less noise',
  'Proudly Kenyan 🇰🇪',
];

const lbPatch = {};
let pointsAdded = 0;
const activityBuckets = [
  ['online', online],
  ['today', todayUsers],
  ['week', weekUsers],
  ['old', oldUsers],
];
for (const [bucket, list] of activityBuckets) {
  for (const u of list) {
    let lastActive;
    if (bucket === 'online') lastActive = now - randInt(8000, 22 * MIN);
    else if (bucket === 'today') lastActive = now - randInt(25 * MIN, 20 * HOUR);
    else if (bucket === 'week') lastActive = now - randInt(DAY + 30 * MIN, 6 * DAY);
    else lastActive = now - randInt(7 * DAY, 20 * DAY);

    const sessionStart = Math.max(
      lastActive - randInt(12 * MIN, 3 * HOUR),
      now - 14 * DAY,
    );
    const upd = {
      uid: u.uid,
      handle: u.handle,
      active: bucket === 'online',
      last_active: lastActive,
      lastSeen: lastActive,
      last_installed_ping: lastActive,
      uninstalled: false,
    };
    if (bucket === 'online') {
      upd.turned_on_at = sessionStart;
      upd.last_turned_on = sessionStart;
    } else {
      upd.turned_on_at = sessionStart;
      upd.last_turned_on = sessionStart;
      upd.turned_off_at = lastActive;
      upd.last_turned_off = lastActive;
    }

    if (bucket === 'online' || bucket === 'today') {
      let streak = Math.min(46, u.streak + 1);
      upd.streak = streak;
      const earned = randInt(5, 35);
      upd.points = u.points + earned;
      upd.lifetime_points = u.lifetime + earned;
      upd.today_points = earned;
      upd.last_cycle_date = today;
      pointsAdded += earned;
    }

    if (!u.tagline && rnd() < 0.78) upd.tagline = pick(TAGLINES);

    if (!u.referrer && bucket !== 'old' && rnd() < 0.58) {
      const pool = users.filter((x) => x.uid !== u.uid);
      const ref = pick(pool);
      upd.referrer = ref.uid;
      upd.referralClaimed = true;
    }

    lbPatch[u.uid] = upd;
  }
}
if (!(await patch('leaderboard', lbPatch, `leaderboard (${Object.keys(lbPatch).length} members)`))) {
  await writeMany(
    Object.entries(lbPatch).map(([uid, body]) => ({
      p: `leaderboard/${enc(uid)}`,
      body,
    })),
    'PATCH',
    'leaderboard fallback',
  );
}
const gs = state.global_stats || {};
await patch(
  'global_stats',
  { total_points: (Number(gs.total_points) || 0) + pointsAdded },
  `global_stats total_points (+${pointsAdded})`,
);

// ---------------------------------------------------------------------------
// 2. Handles and referral codes for the seed members.
// ---------------------------------------------------------------------------
console.log('\n2) Handles and referral codes');
const existingHandles = state.handles || {};
const newHandles = {};
for (const u of users) {
  const key = u.handle.trim().toLowerCase();
  if (!key || /[.#$[\]/]/.test(key)) continue;
  if (existingHandles[key] !== undefined || newHandles[key] !== undefined) {
    continue;
  }
  newHandles[key] = u.uid;
}
if (Object.keys(newHandles).length) {
  if (!(await patch('handles', newHandles, `handles (${Object.keys(newHandles).length} new)`))) {
    await writeMany(
      Object.entries(newHandles).map(([k, v]) => ({
        p: `handles/${enc(k)}`,
        body: v,
      })),
      'PUT',
      'handles fallback',
    );
  }
}

const existingCodes = state.codes || {};
const newCodes = {};
for (const u of users) {
  const code = u.referralCode.toUpperCase();
  if (!code || /[.#$[\]/]/.test(code)) continue;
  if (existingCodes[code] !== undefined || newCodes[code] !== undefined) continue;
  newCodes[code] = u.uid;
}
if (Object.keys(newCodes).length) {
  if (!(await patch('codes', newCodes, `codes (${Object.keys(newCodes).length} new)`))) {
    await writeMany(
      Object.entries(newCodes).map(([k, v]) => ({
        p: `codes/${enc(k)}`,
        body: v,
      })),
      'PUT',
      'codes fallback',
    );
  }
}

// ---------------------------------------------------------------------------
// Explore promos that are live right now.
// ---------------------------------------------------------------------------
const promoList = Object.values(state.promotions || {})
  .filter((p) => {
    if (!p || !p.id || !p.title || p.active === false) return false;
    const exp = Number(p.expiresAt) || 0;
    return exp === 0 || exp > now;
  })
  .map((p) => ({
    id: String(p.id),
    title: String(p.title),
    category: String(p.category || '').toLowerCase(),
    image: String(p.image || ''),
    order: Number(p.order) || 999,
    desc: String(p.desc || ''),
  }))
  .sort((a, b) => a.order - b.order);
console.log(`\nLive Explore promos: ${promoList.length}`);

const GENERIC_COMMENTS = [
  'Supporting this from Nairobi 💚',
  'This is why I love Explore.',
  'Keep building! The squad is watching.',
  'Quality work right here.',
  'Shared this with my friends already.',
  'How do I get involved?',
  'Looks amazing. Need to try it.',
  'The effort shows. Well done!',
  'This deserves more eyes.',
  'Bookmarked for later 🔖',
];
const CATEGORY_COMMENTS = {
  music: [
    'This track is on repeat 🔥',
    'Smooth vibes, love it.',
    'Added to my playlist.',
    'Who produced this? Clean mix.',
    'Kenyan sound going global 🎶',
    'Need a video for this one.',
  ],
  game: [
    'Just beat my high score!',
    'This game is addictive.',
    'Runs smooth on my phone.',
    'Add more levels please!',
    'Fun way to pass time.',
  ],
  gaming: [
    'Just beat my high score!',
    'This game is addictive.',
    'Runs smooth on my phone.',
    'Add more levels please!',
    'Fun way to pass time.',
  ],
  app: [
    'Very useful. Saved me time today.',
    'Clean UI. Easy to use.',
    'Downloaded it, works well.',
    'Any plans for iOS?',
    'Great little app.',
  ],
  food: [
    'Looks delicious. Where can I order?',
    'Tried this last weekend. Solid.',
    'Nairobi food scene is fire.',
    'Adding this to my list.',
  ],
  events: [
    'Count me in for the next one!',
    'Went last time. Great energy.',
    'When is the next event?',
    'This is exactly what the city needs.',
  ],
  creator: [
    'Your work keeps getting better.',
    'Big inspiration to upcoming creators.',
    'The details here are crazy good.',
    'Collab with me sometime!',
  ],
  music_extra: [],
};
const LOVE_NOTES = [
  'This is fire! Been playing all morning 🔥',
  'Clean design. Keep going!',
  'Shared this with my squad already.',
  'One of the best on Explore this week.',
  'The vibe is unmatched ✨',
  'Honestly impressed. Great work.',
];
const BUG_NOTES = [
  'The link opens a blank page for me.',
  'The image takes long to load on data.',
  'The button did nothing when I tried.',
  'Some text is cut off on my small screen.',
  'Got an error when I opened the link.',
];
const IDEA_NOTES = [
  'Add a dark mode please.',
  'A short preview clip would help a lot.',
  'Can you add a share button?',
  'Would love weekly updates on new drops.',
  'Try adding a simple how-to section.',
  'A referral perk for fans would be cool.',
];
const BUILDER_REPLIES = [
  'Thanks for the love! 🙏',
  'Good catch. Fixing it this week.',
  'Great idea, adding it to the list.',
  'Appreciate the feedback. More coming soon.',
  'Could you share a screenshot so I can check?',
];
function commentBankFor(category) {
  const key = category.split(/\s+/)[0] || '';
  const specific = CATEGORY_COMMENTS[key] || [];
  if (/music|song|afro|beat/.test(category)) {
    specific.push(...CATEGORY_COMMENTS.music);
  }
  if (/game|gaming/.test(category)) specific.push(...CATEGORY_COMMENTS.gaming);
  if (/app/.test(category)) specific.push(...CATEGORY_COMMENTS.app);
  return specific;
}

// ---------------------------------------------------------------------------
// 3. Explore ratings, comments, builder feedback and reach counters.
// ---------------------------------------------------------------------------
console.log('\n3) Explore ratings, comments, builder feedback, stats');
const commentItems = [];
const ratingItems = [];
const feedbackPatch = {};
let feedbackNotes = 0;
let commentsMade = 0;
let ratingsMade = 0;

for (const promo of promoList) {
  const existingComments = (state.explore_comments || {})[promo.id] || {};
  const existingRatings = (state.explore_ratings || {})[promo.id] || {};

  const ratingCount = randInt(6, 16) + (promo.order <= 8 ? randInt(6, 12) : 0);
  const ratingUsers = shuffle(users).slice(0, ratingCount);
  for (const u of ratingUsers) {
    if (existingRatings[u.uid]) continue;
    const rating = pick([5, 5, 5, 5, 5, 4, 4, 4, 3, 3, 2]);
    const ts =
      rnd() < 0.3
        ? now - randInt(60_000, 23 * HOUR)
        : now - randInt(DAY, 20 * DAY);
    ratingItems.push({
      p: `explore_ratings/${enc(promo.id)}/${enc(u.uid)}`,
      body: { rating, updatedAt: ts },
    });
    ratingsMade++;
  }

  const count = randInt(2, 5);
  const bank = shuffle([
    ...commentBankFor(promo.category),
    ...GENERIC_COMMENTS,
  ]);
  const commentUsers = shuffle(users).slice(0, count);
  commentUsers.forEach((u, i) => {
    const key = `-SeedC_${promo.id}_${i}`;
    if (existingComments[key]) return;
    const text = bank[i % bank.length];
    const createdAt =
      i === 0 && rnd() < 0.55
        ? now - randInt(2 * MIN, 5 * HOUR)
        : now - randInt(3 * HOUR, 16 * DAY);
    commentItems.push({
      p: `explore_comments/${enc(promo.id)}/${enc(key)}`,
      body: {
        uid: u.uid,
        handle: u.handle,
        text,
        createdAt,
      },
    });
    commentsMade++;
  });

  if (rnd() < 0.74) {
    const existingNotes = (state.builder_feedback || {})[promo.id] || {};
    const noteCount = randInt(1, 4);
    const noteUsers = shuffle(users).slice(0, noteCount);
    const fresh = {};
    noteUsers.forEach((u, i) => {
      const key = `-SeedF_${promo.id}_${i}`;
      if (existingNotes[key]) return;
      const type = pick(['love', 'love', 'love', 'idea', 'bug']);
      const text = pick(
        type === 'love'
          ? LOVE_NOTES
          : type === 'bug'
            ? BUG_NOTES
            : IDEA_NOTES,
      );
      const createdAt =
        rnd() < 0.28
          ? now - randInt(2 * MIN, 8 * HOUR)
          : now - randInt(DAY, 15 * DAY);
      const voterPool = shuffle(users.filter((x) => x.uid !== u.uid));
      const voters = voterPool.slice(0, randInt(0, 11));
      const votes = {};
      for (const v of voters) votes[v.uid] = true;
      const note = {
        uid: u.uid,
        handle: u.handle,
        promoTitle: promo.title.slice(0, 120),
        type,
        text,
        createdAt,
      };
      if (Object.keys(votes).length) note.votes = votes;
      if (rnd() < 0.42) {
        const rep = pick(users.filter((x) => x.uid !== u.uid));
        const replyAt = Math.min(
          now - 60_000,
          createdAt + randInt(HOUR, 36 * HOUR),
        );
        note.reply = {
          text: pick(BUILDER_REPLIES),
          byUid: rep.uid,
          byHandle: rep.handle,
          createdAt: replyAt,
        };
      }
      fresh[key] = note;
      feedbackNotes++;
    });
    if (Object.keys(fresh).length) feedbackPatch[promo.id] = fresh;
  }
}
await writeMany(ratingItems, 'PUT', `Explore ratings (${ratingsMade} new)`);
await writeMany(commentItems, 'PUT', `Explore comments (${commentsMade} new)`);
if (Object.keys(feedbackPatch).length) {
  if (!(await patch('builder_feedback', feedbackPatch, `builder feedback (${feedbackNotes} notes)`))) {
    const items = [];
    for (const [promoId, notes] of Object.entries(feedbackPatch)) {
      for (const [noteId, note] of Object.entries(notes)) {
        items.push({
          p: `builder_feedback/${enc(promoId)}/${enc(noteId)}`,
          body: note,
        });
      }
    }
    await writeMany(items, 'PUT', 'builder feedback fallback');
  }
}

const statsPatch = {};
for (const promo of promoList) {
  const cur = (state.promotion_stats || {})[promo.id] || {};
  const views =
    (Number(cur.views) || 0) +
    randInt(90, 700) +
    (promo.order <= 10 ? randInt(150, 400) : 0);
  const clicks =
    (Number(cur.clicks) || 0) + Math.max(1, Math.round(views * (0.06 + rnd() * 0.12)));
  const saves =
    (Number(cur.saves) || 0) + Math.max(1, Math.round(views * (0.02 + rnd() * 0.06)));
  statsPatch[promo.id] = { views, clicks, saves };
}
await patch(
  'promotion_stats',
  statsPatch,
  `promotion stats (${Object.keys(statsPatch).length} listings)`,
);

// ---------------------------------------------------------------------------
// 4. Collab board posts with interests.
// ---------------------------------------------------------------------------
console.log('\n4) Collab board');
const COLLAB_SEED = [
  ['Need a graphic designer for my gaming logo', 'Designer', 'Starting a YouTube gaming channel and need a bold logo plus a banner. Happy to share credit and points.', 'DM @handle on Telegram', 15, 5 * HOUR],
  ['Looking for a Flutter dev for a keja finder app', 'Developer', 'I have the designs and the idea for a simple rental finder in Nairobi. Need a partner to build the first version.', 'Reply on this post', 40, 10 * HOUR],
  ['Beta testers for my fitness app', 'Tester', 'My workout tracker is ready for real phones. Need five people to test for a week and report bugs.', 'DM @handle on Instagram', 90, 18 * HOUR],
  ['Need a TikTok marketer for my thrift shop', 'Marketer', 'We post daily thrift finds and want to grow to 10k followers. Looking for someone who loves short video.', 'WhatsApp @handle', 5, 2 * DAY],
  ['Co-builder wanted for a podcast website', 'Co-builder', 'Weekly podcast with 20 episodes. Need help with a clean site, episode pages and a simple player.', 'DM @handle on Telegram', 2, 3 * DAY],
  ['Developer needed for a school results portal', 'Developer', 'A small school in Nakuru wants parents to check results by phone. Simple login and PDF report.', 'Email @handle', 1, 3 * DAY],
  ['Designer for a food truck menu and brand', 'Designer', 'New smokie and chips truck in CBD. Need a menu board, stickers and a simple logo.', 'DM @handle on Instagram', 20, 4 * DAY],
  ['Tester for a betting tips app', 'Tester', 'Android app is in beta. Need testers to try sign up, tips and notifications on different phones.', 'Reply on this post', 3, 4 * DAY],
  ['Marketer for a music release', 'Marketer', 'Dropping a 5-track EP next month. Need someone to run TikTok and Instagram promos.', 'DM @handle on Telegram', 7, 5 * DAY],
  ['Co-builder for a community cleanup group', 'Co-builder', 'We meet every Saturday in Westlands. Need help planning events and handling socials.', 'DM @handle on Telegram', 12, 5 * DAY],
  ['Need a developer for a barber booking app', 'Developer', 'Barber shop with six chairs wants simple booking and reminders. I handle the shop, you build.', 'Reply on this post', 30, 6 * DAY],
  ['Designer to refresh my business cards', 'Designer', 'Small printing business. Need clean cards and a matching letterhead. Quick job.', 'Email @handle', 8, 6 * DAY],
  ['Tester needed for an offline bible app', 'Tester', 'App works offline and needs testing on Android 10 to 14. Looking for honest feedback.', 'DM @handle on Telegram', 2, 7 * DAY],
  ['Marketer for a campus events page', 'Marketer', 'Growing a page that lists campus parties and talks. Need someone to run promos and partner with clubs.', 'DM @handle on Instagram', 24, 7 * DAY],
  ['Co-builder for a car wash loyalty card', 'Co-builder', 'Want a simple digital stamp card for a car wash in Thika. I handle customers, need help with the app.', 'WhatsApp @handle', 36, 8 * DAY],
  ['Developer for a simple farmers market listing', 'Developer', 'Farmers in Meru want to post what is in season. Simple listing page with calls and directions.', 'Email @handle', 37, 8 * DAY],
  ['Designer for a podcast cover art', 'Designer', 'New show about Kenyan business stories. Need cover art that pops at small sizes.', 'DM @handle on Telegram', 31, 9 * DAY],
  ['Tester for a school bus tracking app', 'Tester', 'Parents want to see the bus on a map. Beta is ready, need testing on real routes.', 'Reply on this post', 35, 9 * DAY],
  ['Marketer for an artisan jewellery shop', 'Marketer', 'Handmade beaded jewellery. Need help with product photos and a posting plan.', 'DM @handle on Instagram', 32, 10 * DAY],
  ['Co-builder for a neighbourhood watch group', 'Co-builder', 'Setting up a simple alert group for one estate. Need someone who knows community work.', 'DM @handle on Telegram', 41, 11 * DAY],
  ['Developer for a simple hotel booking page', 'Developer', 'Guest house in Naivasha needs direct bookings without big commissions. Small budget.', 'Email @handle', 28, 12 * DAY],
  ['Designer for an NGO annual report', 'Designer', 'Small youth NGO needs a clean 12-page report layout. Content is ready.', 'Email @handle', 3, 13 * DAY],
  ['Tester for a savings group app', 'Tester', 'Chama app for tracking monthly contributions. Need testers to check payments and reminders.', 'Reply on this post', 6, 14 * DAY],
  ['Marketer for a gospel music channel', 'Marketer', 'New YouTube channel with weekly songs. Need help growing views and subscribers.', 'DM @handle on Telegram', 4, 16 * DAY],
  ['Need a co-builder for a local delivery bike run', 'Co-builder', 'Two riders ready in Kahawa. Need a partner for orders and small business clients.', 'WhatsApp @handle', 22, 19 * DAY],
  ['Closed: designer for a school magazine', 'Designer', 'Filled! Thanks to everyone who shared a portfolio. The magazine is now at the printer.', 'Reply on this post', 19, 22 * DAY, 17],
];
const collabUsers = shuffle([...online, ...todayUsers]);
const CLOSED = new Set([25]);
const collabPosts = {};
COLLAB_SEED.forEach((row, i) => {
  const [title, need, details, contact, ageDays, ageHours] = row;
  const closed = CLOSED.has(i);
  const key = `-SeedCollab_${String(i + 1).padStart(2, '0')}`;
  if ((state.collab_posts || {})[key]) return;
  const author = collabUsers[i % collabUsers.length];
  const createdAt = now - ageDays * DAY - ageHours;
  const titleText = title.length > 60 ? `${title.slice(0, 57)}...` : title;
  const detailText = details.length > 300 ? `${details.slice(0, 297)}...` : details;
  const contactText = contact.replace('@handle', author.handle.trim() || 'me');
  const interests = {};
  const fans = shuffle(users).slice(0, randInt(0, 9));
  for (const f of fans) {
    if (f.uid !== author.uid) interests[f.uid] = true;
  }
  const post = {
    uid: author.uid,
    handle: author.handle,
    title: titleText,
    need,
    details: detailText,
    contact: contactText.slice(0, 100),
    createdAt,
    open: !closed,
  };
  if (closed) {
    post.open = false;
    post.closedAt = Math.min(now, createdAt + randInt(4 * HOUR, 2 * DAY));
  }
  if (Object.keys(interests).length) post.interests = interests;
  collabPosts[key] = post;
});
if (Object.keys(collabPosts).length) {
  if (!(await patch('collab_posts', collabPosts, `collab posts (${Object.keys(collabPosts).length} new)`))) {
    await writeMany(
      Object.entries(collabPosts).map(([k, v]) => ({
        p: `collab_posts/${enc(k)}`,
        body: v,
      })),
      'PUT',
      'collab posts fallback',
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Squad Up: squads, codes, members and today's cheers.
// ---------------------------------------------------------------------------
console.log('\n5) Squad Up');
const existingSquads = state.squads || {};
const SQUAD_SEED = [
  ['Wave Riders', 'WAVERS', 29, 21, 16],
  ['Nairobi Hackers', 'NBO HACK', 24, 14, 12],
  ['Mombasa Mix', 'MSA MIX', 18, 7, 10],
  ['Sauti Squad', 'SAUTI', 15, 21, 9],
  ['Code Storm', 'STORM', 12, 7, 8],
  ['Pixel Pirates', 'PIXELS', 9, 14, 7],
  ['Thrift Kings', 'THRIFT', 7, 7, 6],
  ['Lagos Lights', 'LAGOS', 6, 21, 6],
  ['Kilifi Coders', 'KILIFI', 5, 7, 5],
  ['Dream Team', 'DREAM', 4, 14, 4],
  ['Afro Beats', 'AFRO', 3, 7, 3],
  ['Kanairo Crew', 'KANAIRO', 2, 7, 2],
];
const squadPool = shuffle([...online, ...todayUsers, ...weekUsers]).filter(
  (u) => !(existingSquads && Object.values(existingSquads).some((s) => s && s.members && s.members[u.uid])),
);
const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const usedCodes = new Set(Object.keys(state.squad_codes || {}));
function makeCode() {
  for (;;) {
    let code = '';
    for (let i = 0; i < 6; i++) code += CODE_CHARS[randInt(0, CODE_CHARS.length - 1)];
    if (!usedCodes.has(code)) {
      usedCodes.add(code);
      return code;
    }
  }
}
const sizes = [5, 4, 5, 3, 4, 5, 2, 4, 3, 5, 4, 3];
const squadsPatch = {};
const codesPatch = {};
const membersPatch = {};
const cheersPatch = {};
let poolIndex = 0;
const CHEERS = ['🔥', '💪', '🎉', '✨', '👏'];
SQUAD_SEED.forEach((row, i) => {
  const [name, nickname, streak, goal, ageDays] = row;
  const size = Math.min(sizes[i], squadPool.length - poolIndex);
  if (size < 2) return;
  const members = squadPool.slice(poolIndex, poolIndex + size);
  poolIndex += size;
  const id = `-SeedSquad_${String(i + 1).padStart(2, '0')}`;
  if (existingSquads[id]) return;
  const code = makeCode();
  const createdAt = now - ageDays * DAY - randInt(1, 20) * HOUR;
  const weekCount = Math.max(1, Math.min(goal, Math.round(goal * (0.45 + rnd() * 0.55))));
  const memberMap = {};
  const cheerMap = {};
  members.forEach((m, idx) => {
    const joinedAt = Math.min(now - HOUR, createdAt + randInt(HOUR, Math.max(2 * HOUR, now - createdAt - 2 * HOUR)));
    const checkedToday = idx < Math.max(2, Math.ceil(size * 0.6));
    memberMap[m.uid] = {
      handle: m.handle,
      streak: Math.max(1, m.streak + (checkedToday ? 1 : 0)),
      joinedAt,
      lastCheckIn: checkedToday ? today : dateKey(now - DAY),
    };
    membersPatch[m.uid] = id;
  });
  const cheerGivers = shuffle(members).slice(0, randInt(1, Math.min(4, members.length)));
  const maxBack = Math.max(120_000, now - startOfToday);
  for (const m of cheerGivers) {
    cheerMap[m.uid] = {
      fromUid: m.uid,
      fromHandle: m.handle,
      emoji: pick(CHEERS),
      date: today,
      createdAt: now - randInt(MIN, Math.min(9 * HOUR, maxBack)),
    };
  }
  squadsPatch[id] = {
    name,
    nickname,
    code,
    ownerUid: members[0].uid,
    streak,
    lastActiveDate: today,
    weekKey: thisWeek,
    weekCount,
    weeklyGoal: goal,
    createdAt,
    members: memberMap,
  };
  codesPatch[code] = id;
  cheersPatch[id] = cheerMap;
});
if (Object.keys(squadsPatch).length) {
  const okSquads = await patch('squads', squadsPatch, `squads (${Object.keys(squadsPatch).length} new)`);
  if (!okSquads) {
    await writeMany(
      Object.entries(squadsPatch).map(([k, v]) => ({ p: `squads/${enc(k)}`, body: v })),
      'PUT',
      'squads fallback',
    );
  }
  await patch('squad_codes', codesPatch, `squad codes (${Object.keys(codesPatch).length})`);
  await patch('squad_members', membersPatch, `squad members (${Object.keys(membersPatch).length})`);
  await patch('squad_cheers', cheersPatch, `squad cheers (${Object.keys(cheersPatch).length} squads today)`);
}

// ---------------------------------------------------------------------------
// 6. Daily quests for the seed members.
// ---------------------------------------------------------------------------
console.log('\n6) Daily quests');
const existingQuests = state.quests || {};
const questPool = ['rate', 'share', 'feedback', 'explore'];
function questIdsFor(ts) {
  const d = new Date(ts);
  const dayNumber = Math.floor(
    Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / DAY,
  );
  const start = Math.abs(dayNumber) % questPool.length;
  return ['checkin', questPool[start], questPool[(start + 1) % questPool.length]];
}
const questUsers = users
  .filter((u) => !existingQuests[u.uid])
  .slice(0, 140);
const questsPatch = {};
let questUsersMade = 0;
questUsers.forEach((u, userIndex) => {
  const forceFull = userIndex < 10;
  const bucket =
    online.some((x) => x.uid === u.uid) || todayUsers.some((x) => x.uid === u.uid)
      ? 0.85
      : weekUsers.some((x) => x.uid === u.uid)
        ? 0.55
        : 0.22;
  const days = {};
  let points = 0;
  let latest = 0;
  for (let d = 0; d < 14; d++) {
    const active = forceFull || rnd() < bucket;
    if (!active) continue;
    const dayTs = startOfToday - d * DAY;
    const ids = questIdsFor(dayTs);
    let done;
    if (forceFull) done = 3;
    else {
      const r = rnd();
      done = r < 0.35 ? 3 : r < 0.65 ? 2 : 1;
    }
    const upper = d === 0 ? now - 120_000 : dayTs + 23 * HOUR;
    let ts = dayTs + randInt(5 * HOUR, 20 * HOUR);
    if (ts > upper) ts = dayTs + Math.max(60_000, Math.floor((upper - dayTs) * 0.6));
    const record = {};
    record[ids[0]] = ts; // check in
    let lastTs = ts;
    for (let q = 1; q < done; q++) {
      lastTs = Math.min(upper, lastTs + randInt(2 * MIN, 90 * MIN));
      record[ids[q]] = lastTs;
    }
    let dayPoints = 5 + 10 * (done - 1);
    if (done === 3) {
      lastTs = Math.min(upper, lastTs + randInt(MIN, 20 * MIN));
      record.bonus = lastTs;
      dayPoints += 15;
    }
    days[dateKey(dayTs)] = record;
    points += dayPoints;
    if (lastTs > latest) latest = lastTs;
  }
  if (points <= 0) {
    days[today] = { checkin: now - randInt(MIN, 3 * HOUR) };
    points = 5;
    latest = days[today].checkin;
  }
  questsPatch[u.uid] = { points, days, updatedAt: latest };
  questUsersMade++;
});
if (questsPatch && Object.keys(questsPatch).length) {
  if (!(await patch('quests', questsPatch, `quests (${questUsersMade} members)`))) {
    await writeMany(
      Object.entries(questsPatch).map(([k, v]) => ({ p: `quests/${enc(k)}`, body: v })),
      'PUT',
      'quests fallback',
    );
  }
}

// ---------------------------------------------------------------------------
// 7. Pending Spotlight and Explore listing requests for the admin queue.
// ---------------------------------------------------------------------------
console.log('\n7) Pending requests');
const imageFor = (category) => {
  const p = promoList.find((x) => x.category.includes(category));
  return (
    p?.image ||
    promoList[0]?.image ||
    'https://res.cloudinary.com/dmqceqtbw/image/upload/v1783013476/back_t3tv9n.png'
  );
};
const spotAuthors = shuffle([...online, ...todayUsers]).slice(0, 3);
const pendingSpots = [
  {
    key: '-SeedSpot_01',
    rank: 2,
    title: 'Nairobi by Night EP',
    category: 'Music',
    shoutout: 'Four new afrobeats cuts recorded in Kilimani. Stream free this weekend.',
    link: 'https://open.spotify.com/',
    image: imageFor('music'),
    createdAt: now - 35 * MIN,
    author: spotAuthors[0],
    contact: 'DM @handle on Telegram',
  },
  {
    key: '-SeedSpot_02',
    rank: 3,
    title: 'Keja Connect App',
    category: 'App',
    shoutout: 'Find affordable bedsitters near campus. The beta is live now.',
    link: 'https://my-squad.app',
    image: imageFor('app') || imageFor('tech'),
    createdAt: now - 4 * HOUR,
    author: spotAuthors[1],
    contact: 'DM @handle on Instagram',
  },
  {
    key: '-SeedSpot_03',
    rank: 2,
    title: 'Thrift Drop: Denim Edit',
    category: 'Shop',
    shoutout: 'Fresh vintage denim from Gikomba. Free delivery in Nairobi CBD.',
    link: 'https://my-squad.app',
    image: imageFor('fashion') || imageFor('shop'),
    createdAt: now - 22 * HOUR,
    author: spotAuthors[2],
    contact: 'WhatsApp @handle',
  },
];
const spotItems = [];
for (const s of pendingSpots) {
  if ((state.pending_spotlights || {})[s.key]) continue;
  const handle = s.author.handle;
  spotItems.push({
    p: `pending_spotlights/${enc(s.key)}`,
    body: {
      rank: s.rank,
      priceKes: s.rank === 1 ? 100 : 50,
      projectTitle: s.title.slice(0, 80),
      projectCategory: s.category,
      imageUrl: s.image,
      projectLinkUrl: s.link,
      projectLinkType: 'web',
      shoutout: s.shoutout.slice(0, 160),
      winnerHandle: handle.slice(0, 64),
      country: (byUid.get(s.author.uid)?.country || 'KE').slice(0, 40) || 'KE',
      buyerUid: s.author.uid,
      contact: s.contact.replace('@handle', handle.trim() || 'me').slice(0, 120),
      status: 'pending',
      claimed: false,
      createdAt: s.createdAt,
    },
  });
}
const promoAuthors = shuffle([...online, ...todayUsers]).slice(0, 2);
const pendingPromos = [
  {
    key: '-SeedPromoReq_01',
    title: 'Savannah Roast Coffee',
    category: 'food',
    desc: 'Freshly roasted Kenyan coffee beans delivered to your door.',
    link: 'https://my-squad.app',
    image: imageFor('food') || imageFor('music'),
    createdAt: now - 3 * HOUR,
    author: promoAuthors[0],
  },
  {
    key: '-SeedPromoReq_02',
    title: 'Nairobi Art Walk',
    category: 'events',
    desc: 'A weekend walk through local galleries and street art in the CBD.',
    link: 'https://my-squad.app',
    image: imageFor('events') || imageFor('creator'),
    createdAt: now - 20 * HOUR,
    author: promoAuthors[1],
  },
];
for (const p of pendingPromos) {
  if ((state.pending_promotions || {})[p.key]) continue;
  spotItems.push({
    p: `pending_promotions/${enc(p.key)}`,
    body: {
      uid: p.author.uid,
      handle: p.author.handle.slice(0, 64),
      country: (byUid.get(p.author.uid)?.country || 'KE').slice(0, 8) || 'KE',
      title: p.title.slice(0, 60),
      category: p.category,
      desc: p.desc.slice(0, 200),
      link: p.link,
      image: p.image,
      contact: 'DM on the Squad app',
      status: 'pending',
      createdAt: p.createdAt,
    },
  });
}
if (spotItems.length) {
  await writeMany(spotItems, 'PUT', `pending requests (${spotItems.length} new)`);
}

console.log('\nSeeding finished.');
console.log('Backup file:', backupFile);
