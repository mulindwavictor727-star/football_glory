export type Player = {
  name: string;
  number: number;
  position: string;
  rating: number;
  fitness: number;
  morale: number;
  age: number;
  country: string;
  value: string;
  weekly: string;
  foot: string;
  role: string;
  goals: number;
  assists: number;
  portrait: string;
  technical: {
    finishing: number;
    passing: number;
    dribbling: number;
    tackling: number;
    firstTouch: number;
  };
  physical: {
    pace: number;
    stamina: number;
    strength: number;
    agility: number;
  };
  mental: {
    vision: number;
    decisions: number;
    teamwork: number;
    composure: number;
  };
};

const portraits = [
  "https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=240&q=85",
  "https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=240&q=85",
  "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=240&q=85",
  "https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=240&q=85",
  "https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=240&q=85",
  "https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=240&q=85",
];

const makePlayer = (
  name: string,
  number: number,
  position: string,
  rating: number,
  fitness: number,
  morale: number,
  age: number,
  value: string,
  goals: number,
  portrait = portraits[number % portraits.length],
): Player => ({
  name,
  number,
  position,
  rating,
  fitness,
  morale,
  age,
  country: ["ENG", "SCO", "WAL", "IRL"][number % 4],
  value,
  weekly: `£${(8 + number * 1.4).toFixed(1)}k`,
  foot: number % 2 ? "Right" : "Left",
  role:
    position === "ST"
      ? "Advanced Forward"
      : position === "GK"
        ? "Sweeper Keeper"
        : position === "CB"
          ? "Ball Playing Defender"
          : "Box-to-Box Midfielder",
  goals,
  assists: Math.max(1, Math.round(goals * 0.6)),
  portrait,
  technical: {
    finishing: Math.min(96, rating + 8),
    passing: Math.min(94, rating + (position === "CM" ? 10 : 1)),
    dribbling: rating + 4,
    tackling: Math.max(42, rating - (position === "ST" ? 28 : 4)),
    firstTouch: rating + 7,
  },
  physical: {
    pace: rating + 5,
    stamina: Math.max(48, fitness - 2),
    strength: rating - 3,
    agility: rating + 2,
  },
  mental: {
    vision: rating + 3,
    decisions: rating + 1,
    teamwork: Math.min(96, rating + 6),
    composure: rating - 1,
  },
});

export const clubs = {
  rookhaven: {
    id: "rookhaven",
    name: "Rookhaven Athletic",
    short: "RHA",
    nickname: "The Ravens",
    league: "North Coast Premier",
    reputation: "★★★★☆",
    founded: 1912,
    primary: "#b84148",
    secondary: "#eee8dd",
    accent: "#d7ad62",
    stadium: "Alder Park",
    capacity: "24,180",
    city: "Rookhaven",
    manager: "Victor Mulindwa",
    colors: ["#b84148", "#eee8dd"],
    homeKit: "Crimson / ivory",
    awayKit: "Ivory / slate",
    keeperKit: "Saffron",
    position: 4,
    points: 46,
    record: { wins: 13, draws: 7, losses: 5 },
    nextOpponent: "Kingsport Vale",
    fixtureDate: "Sat 14:30",
    form: ["W", "W", "D", "W", "L"],
    badgeMark: "R",
    objectives: [
      "Reach the play-off places",
      "Develop two academy players",
      "Keep wage budget on target",
    ],
    budget: "£4.25m",
    wage: "£186k / £210k",
    squad: [
      makePlayer("Elliot Ward", 1, "GK", 76, 91, 81, 28, "£1.8m", 0),
      makePlayer("Milo Grant", 2, "RB", 71, 88, 76, 24, "£950k", 1),
      makePlayer("Cameron Blythe", 5, "CB", 78, 83, 84, 27, "£2.2m", 2),
      makePlayer("Noah Whitaker", 4, "CB", 74, 91, 79, 23, "£1.4m", 1),
      makePlayer("Finn Osei", 3, "LB", 73, 86, 82, 22, "£1.2m", 0),
      makePlayer("Jude Mercer", 8, "CM", 80, 88, 88, 26, "£3.4m", 5),
      makePlayer("Rory Calder", 6, "DM", 75, 78, 71, 29, "£1.6m", 1),
      makePlayer("Tomas Rivas", 10, "AM", 82, 92, 91, 25, "£4.8m", 8),
      makePlayer("Levi Sato", 7, "RW", 77, 85, 82, 21, "£3.1m", 7),
      makePlayer("Aiden Bell", 11, "LW", 74, 94, 86, 23, "£1.9m", 4),
      makePlayer("Jordan Vale", 9, "ST", 84, 87, 93, 24, "£6.5m", 14),
      makePlayer("Theo March", 12, "GK", 68, 96, 78, 20, "£380k", 0),
      makePlayer("Sami Okafor", 14, "CB", 71, 89, 84, 21, "£1.1m", 1),
      makePlayer("Caleb Dunn", 16, "CM", 72, 80, 77, 22, "£1.3m", 3),
      makePlayer("Ezra Kelly", 18, "ST", 70, 93, 85, 19, "£800k", 4),
      makePlayer("Owen Price", 20, "RW", 69, 86, 80, 20, "£620k", 2),
    ],
  },
  northstar: {
    id: "northstar",
    name: "Northstar Borough",
    short: "NSB",
    nickname: "The Navigators",
    league: "North Coast Premier",
    reputation: "★★★☆☆",
    founded: 1937,
    primary: "#477da8",
    secondary: "#e8dfc5",
    accent: "#d4b66f",
    stadium: "Meridian Ground",
    capacity: "18,640",
    city: "Northstar",
    manager: "Victor Mulindwa",
    colors: ["#477da8", "#e8dfc5"],
    homeKit: "Cobalt / cream",
    awayKit: "Cream / charcoal",
    keeperKit: "Coral",
    position: 7,
    points: 39,
    record: { wins: 10, draws: 9, losses: 6 },
    nextOpponent: "Wexford Rovers",
    fixtureDate: "Sun 16:00",
    form: ["D", "W", "L", "W", "W"],
    badgeMark: "N",
    objectives: [
      "Finish in the top half",
      "Give academy prospects minutes",
      "Improve away form",
    ],
    budget: "£2.90m",
    wage: "£142k / £175k",
    squad: [
      makePlayer("Lewis Hargreaves", 1, "GK", 73, 90, 77, 27, "£1.1m", 0),
      makePlayer("Callum Tate", 2, "RB", 70, 87, 78, 25, "£750k", 0),
      makePlayer("Dylan Byrne", 5, "CB", 75, 84, 83, 26, "£1.8m", 2),
      makePlayer("Harvey Lowe", 4, "CB", 72, 89, 80, 23, "£1.2m", 1),
      makePlayer("Kian Mensah", 3, "LB", 74, 91, 84, 22, "£1.5m", 2),
      makePlayer("Oscar Kemp", 8, "CM", 78, 84, 82, 26, "£2.6m", 4),
      makePlayer("Benji Rowe", 6, "DM", 74, 79, 74, 28, "£1.4m", 1),
      makePlayer("Enzo Costa", 10, "AM", 79, 90, 89, 24, "£3.7m", 6),
      makePlayer("Malik James", 7, "RW", 75, 86, 80, 22, "£2.2m", 5),
      makePlayer("Reuben Shah", 11, "LW", 76, 93, 87, 23, "£2.5m", 6),
      makePlayer("Archie Nolan", 9, "ST", 81, 85, 89, 25, "£4.9m", 12),
      makePlayer("Jay Foster", 12, "GK", 66, 93, 74, 19, "£320k", 0),
      makePlayer("Ethan Bell", 14, "CB", 69, 92, 81, 20, "£650k", 0),
      makePlayer("Rafi Khan", 16, "CM", 71, 82, 78, 21, "£980k", 2),
      makePlayer("Lucas Webb", 18, "ST", 68, 95, 83, 19, "£570k", 3),
      makePlayer("Zion Clarke", 20, "RW", 70, 88, 79, 20, "£740k", 2),
    ],
  },
} as const;

export type ClubKey = keyof typeof clubs;
export const leagueRows = [
  {
    club: "Westbridge FC",
    p: 25,
    w: 16,
    d: 6,
    l: 3,
    gd: "+24",
    pts: 54,
    badge: "W",
  },
  {
    club: "Kingsport Vale",
    p: 25,
    w: 15,
    d: 5,
    l: 5,
    gd: "+18",
    pts: 50,
    badge: "K",
  },
  {
    club: "Dunhaven City",
    p: 25,
    w: 13,
    d: 8,
    l: 4,
    gd: "+16",
    pts: 47,
    badge: "D",
  },
  {
    club: "Rookhaven Athletic",
    p: 25,
    w: 13,
    d: 7,
    l: 5,
    gd: "+13",
    pts: 46,
    badge: "R",
  },
  {
    club: "Ashcombe United",
    p: 25,
    w: 12,
    d: 6,
    l: 7,
    gd: "+8",
    pts: 42,
    badge: "A",
  },
  {
    club: "Wexford Rovers",
    p: 25,
    w: 11,
    d: 7,
    l: 7,
    gd: "+5",
    pts: 40,
    badge: "W",
  },
  {
    club: "Northstar Borough",
    p: 25,
    w: 10,
    d: 9,
    l: 6,
    gd: "+3",
    pts: 39,
    badge: "N",
  },
  {
    club: "Kingsley Town",
    p: 25,
    w: 10,
    d: 6,
    l: 9,
    gd: "+1",
    pts: 36,
    badge: "K",
  },
  {
    club: "Oldcastle Albion",
    p: 25,
    w: 8,
    d: 8,
    l: 9,
    gd: "-4",
    pts: 32,
    badge: "O",
  },
];

export const transferTargets = [
  {
    name: "Darius Lowe",
    age: 20,
    pos: "CB",
    club: "Ashcombe United",
    rating: 72,
    value: "£1.6m",
    contract: "2y 4m",
    scout: "Very good",
  },
  {
    name: "Marek Szymanski",
    age: 23,
    pos: "CM",
    club: "Oldcastle Albion",
    rating: 75,
    value: "£2.4m",
    contract: "1y 7m",
    scout: "Excellent",
  },
  {
    name: "Ibrahim Diallo",
    age: 19,
    pos: "LW",
    club: "Free agent",
    rating: 68,
    value: "£420k",
    contract: "Available",
    scout: "Promising",
  },
  {
    name: "Evan Rees",
    age: 25,
    pos: "GK",
    club: "Wexford Rovers",
    rating: 74,
    value: "£1.3m",
    contract: "3y 1m",
    scout: "Good",
  },
];
