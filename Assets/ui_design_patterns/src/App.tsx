import { useEffect, useMemo, useState } from "react";
import {
  Activity,
  ArrowDownRight,
  ArrowLeft,
  ArrowRight,
  ArrowUpRight,
  Bell,
  CalendarDays,
  CirclePlus,
  Check,
  ChevronDown,
  ChevronRight,
  CircleHelp,
  Clock3,
  Coins,
  Dumbbell,
  Filter,
  Flag,
  Gauge,
  Goal,
  Heart,
  Home,
  MapPin,
  Menu,
  MoreHorizontal,
  Pause,
  Play,
  Search,
  Settings,
  Shield,
  Shirt,
  SlidersHorizontal,
  Sparkles,
  Star,
  Target,
  Timer,
  TrendingUp,
  Trophy,
  Users,
  UserRound,
  X,
  Zap,
} from "lucide-react";
import {
  clubs,
  leagueRows,
  transferTargets,
  type ClubKey,
  type Player,
} from "./data";

type Screen =
  | "main"
  | "clubs"
  | "dashboard"
  | "squad"
  | "player"
  | "tactics"
  | "training"
  | "match-preview"
  | "live-match"
  | "analysis"
  | "league"
  | "transfers"
  | "club-management";
const titles: Record<Screen, string> = {
  main: "Main Menu",
  clubs: "Choose your club",
  dashboard: "Club dashboard",
  squad: "Squad management",
  player: "Player profile",
  tactics: "Tactics & formation",
  training: "Training & development",
  "match-preview": "Match preview",
  "live-match": "Live match",
  analysis: "Match analysis",
  league: "League & fixtures",
  transfers: "Transfers & scouting",
  "club-management": "Club management",
};
const paths: Record<Screen, string> = {
  main: "/",
  clubs: "/clubs",
  dashboard: "/dashboard",
  squad: "/squad",
  player: "/player",
  tactics: "/tactics",
  training: "/training",
  "match-preview": "/match-preview",
  "live-match": "/live-match",
  analysis: "/analysis",
  league: "/league",
  transfers: "/transfers",
  "club-management": "/club-management",
};
const routeToScreen = Object.fromEntries(
  Object.entries(paths).map(([screen, path]) => [path, screen]),
) as Record<string, Screen>;
const navigation: {
  label: string;
  items: { id: Screen; label: string; icon: typeof Home }[];
}[] = [
  {
    label: "CLUB",
    items: [
      { id: "dashboard", label: "Overview", icon: Home },
      { id: "squad", label: "Squad", icon: Users },
      { id: "tactics", label: "Tactics", icon: SlidersHorizontal },
      { id: "training", label: "Training", icon: Dumbbell },
    ],
  },
  {
    label: "MATCHDAY",
    items: [
      { id: "match-preview", label: "Match centre", icon: CalendarDays },
      { id: "live-match", label: "Live match", icon: Activity },
      { id: "analysis", label: "Analysis", icon: Gauge },
      { id: "league", label: "League & fixtures", icon: Trophy },
    ],
  },
  {
    label: "CLUB OFFICE",
    items: [
      { id: "transfers", label: "Transfers & scouting", icon: Search },
      { id: "club-management", label: "Club management", icon: Shield },
    ],
  },
];
const fixtures = [
  {
    date: "Sat 14:30",
    opponent: "Kingsport Vale",
    badge: "K",
    home: true,
    result: null as string | null,
  },
  {
    date: "Tue 19:45",
    opponent: "Ashcombe United",
    badge: "A",
    home: false,
    result: null,
  },
  {
    date: "Sat 15:00",
    opponent: "Westbridge FC",
    badge: "W",
    home: true,
    result: null,
  },
];

function App() {
  const [screen, setScreen] = useState<Screen>(
    () => routeToScreen[window.location.pathname] ?? "dashboard",
  );
  const [clubKey, setClubKey] = useState<ClubKey>(() =>
    new URLSearchParams(window.location.search).get("club") === "northstar"
      ? "northstar"
      : "rookhaven",
  );
  const [selectedPlayerIndex, setSelectedPlayerIndex] = useState(10);
  const [liveMinute, setLiveMinute] = useState(63);
  const [live, setLive] = useState(true);
  const [matchSpeed, setMatchSpeed] = useState(1);
  const [searchText, setSearchText] = useState("");
  const [filterPosition, setFilterPosition] = useState("All positions");
  const [toast, setToast] = useState("");
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const club = clubs[clubKey];
  const squad = club.squad as unknown as Player[];
  const player = squad[Math.min(selectedPlayerIndex, squad.length - 1)];
  const showToast = (message: string) => {
    setToast(message);
    window.setTimeout(() => setToast(""), 2400);
  };
  const navigate = (next: Screen) => {
    window.history.pushState({}, "", paths[next]);
    setScreen(next);
    setMobileNavOpen(false);
  };
  useEffect(() => {
    const pop = () =>
      setScreen(routeToScreen[window.location.pathname] ?? "dashboard");
    window.addEventListener("popstate", pop);
    return () => window.removeEventListener("popstate", pop);
  }, []);
  useEffect(() => {
    document.documentElement.style.setProperty("--club-primary", club.primary);
    document.documentElement.style.setProperty(
      "--club-secondary",
      club.secondary,
    );
    document.documentElement.style.setProperty("--club-accent", club.accent);
    document.documentElement.style.setProperty(
      "--club-primary-soft",
      `${club.primary}24`,
    );
    document.title = `${titles[screen]} — Touchline`;
  }, [club, screen]);
  useEffect(() => {
    if (screen !== "live-match" || !live) return;
    const timer = window.setInterval(
      () => setLiveMinute((minute) => Math.min(90, minute + 1)),
      3600 / matchSpeed,
    );
    return () => window.clearInterval(timer);
  }, [screen, live, matchSpeed]);
  useEffect(() => {
    if (screen === "live-match" && liveMinute >= 90) setLive(false);
  }, [liveMinute, screen]);

  if (screen === "main")
    return (
      <MainMenu
        onContinue={() => navigate("dashboard")}
        onNew={() => navigate("clubs")}
        onLoad={() => showToast("No saved careers yet")}
        onSettings={() => showToast("Settings are ready for the next build")}
      />
    );
  const screenNode = (() => {
    switch (screen) {
      case "clubs":
        return (
          <ClubSelection
            current={clubKey}
            onSelect={(key) => {
              setClubKey(key);
              showToast(`${clubs[key].name} selected`);
            }}
            onContinue={() => navigate("dashboard")}
          />
        );
      case "dashboard":
        return (
          <Dashboard
            club={club}
            squad={squad}
            onNavigate={navigate}
            onPlayer={(index) => {
              setSelectedPlayerIndex(index);
              navigate("player");
            }}
          />
        );
      case "squad":
        return (
          <SquadScreen
            club={club}
            squad={squad}
            onPlayer={(index) => {
              setSelectedPlayerIndex(index);
              navigate("player");
            }}
            onTactics={() => navigate("tactics")}
            onToast={showToast}
          />
        );
      case "player":
        return (
          <PlayerProfile
            player={player}
            onBack={() => navigate("squad")}
            onToast={showToast}
          />
        );
      case "tactics":
        return <TacticsScreen club={club} squad={squad} onToast={showToast} />;
      case "training":
        return <TrainingScreen club={club} squad={squad} onToast={showToast} />;
      case "match-preview":
        return (
          <MatchPreview
            club={club}
            squad={squad}
            onKickoff={() => {
              setLiveMinute(1);
              setLive(true);
              navigate("live-match");
            }}
          />
        );
      case "live-match":
        return (
          <LiveMatch
            club={club}
            squad={squad}
            minute={liveMinute}
            live={live}
            setLive={setLive}
            speed={matchSpeed}
            setSpeed={setMatchSpeed}
            onToast={showToast}
          />
        );
      case "analysis":
        return <AnalysisScreen club={club} squad={squad} />;
      case "league":
        return <LeagueScreen club={club} />;
      case "transfers":
        return (
          <TransfersScreen
            query={searchText}
            setQuery={setSearchText}
            position={filterPosition}
            setPosition={setFilterPosition}
            onToast={showToast}
          />
        );
      case "club-management":
        return <ManagementScreen club={club} onToast={showToast} />;
      default:
        return (
          <Dashboard
            club={club}
            squad={squad}
            onNavigate={navigate}
            onPlayer={(index) => {
              setSelectedPlayerIndex(index);
              navigate("player");
            }}
          />
        );
    }
  })();
  return (
    <div className="app-shell" data-club={club.id}>
      <aside className={`sidebar ${mobileNavOpen ? "sidebar-open" : ""}`}>
        <div className="brand-row">
          <img src="/mark.svg" alt="" className="brand-mark" />
          <div>
            <strong>TOUCHLINE</strong>
            <span>FOOTBALL DIRECTOR</span>
          </div>
          <button
            className="icon-button sidebar-close"
            onClick={() => setMobileNavOpen(false)}
            aria-label="Close navigation"
          >
            <X size={17} />
          </button>
        </div>
        <button className="club-switcher" onClick={() => navigate("clubs")}>
          <ClubBadge club={club} size="sm" />
          <span className="switcher-name">
            <b>{club.name}</b>
            <small>{club.league}</small>
          </span>
          <ChevronDown size={15} />
        </button>
        <div className="season-label">
          <span>SEASON 2025/26</span>
          <span className="live-dot" />
        </div>
        <nav className="main-nav" aria-label="Main navigation">
          {navigation.map((group) => (
            <div className="nav-group" key={group.label}>
              <span className="nav-caption">{group.label}</span>
              {group.items.map((item) => {
                const Icon = item.icon;
                return (
                  <button
                    key={item.id}
                    className={`nav-link ${screen === item.id ? "active" : ""}`}
                    onClick={() => navigate(item.id)}
                  >
                    <Icon size={17} strokeWidth={1.8} />
                    <span>{item.label}</span>
                    {item.id === "live-match" && <i className="nav-live" />}
                  </button>
                );
              })}
            </div>
          ))}
        </nav>
        <div className="sidebar-bottom">
          <button
            className="sidebar-utility"
            onClick={() => showToast("Settings are ready for the next build")}
          >
            <Settings size={16} /> Settings
          </button>
          <div className="manager-card">
            <div className="manager-avatar">VM</div>
            <div>
              <b>Victor Mulindwa</b>
              <small>First team manager</small>
            </div>
            <MoreHorizontal size={16} />
          </div>
        </div>
      </aside>
      {mobileNavOpen && (
        <button
          className="mobile-scrim"
          onClick={() => setMobileNavOpen(false)}
          aria-label="Close menu"
        />
      )}
      <main className="main-area">
        <header className="topbar">
          <div className="topbar-left">
            <button
              className="icon-button mobile-menu"
              onClick={() => setMobileNavOpen(true)}
              aria-label="Open navigation"
            >
              <Menu size={19} />
            </button>
            <span className="crumb">
              {screen === "dashboard"
                ? "MY CLUB"
                : (navigation.find((g) => g.items.some((i) => i.id === screen))
                    ?.label ?? "MATCHDAY")}
            </span>
            <ChevronRight size={14} className="crumb-chevron" />
            <strong>{titles[screen]}</strong>
          </div>
          <div className="topbar-right">
            <span className="top-date">
              <CalendarDays size={14} /> SATURDAY, 18 OCT 2025
            </span>
            <button
              className="icon-button bell-button"
              aria-label="Notifications"
              onClick={() => showToast("You’re all caught up")}
            >
              <Bell size={17} />
              <i />
            </button>
            <div className="top-divider" />
            <div className="top-manager">
              <div className="manager-avatar mini">VM</div>
              <ChevronDown size={14} />
            </div>
          </div>
        </header>
        <div className="page-container">{screenNode}</div>
      </main>
      {toast && (
        <div className="toast">
          <Check size={15} />
          {toast}
        </div>
      )}
    </div>
  );
}

function MainMenu({
  onContinue,
  onNew,
  onLoad,
  onSettings,
}: {
  onContinue: () => void;
  onNew: () => void;
  onLoad: () => void;
  onSettings: () => void;
}) {
  return (
    <div className="main-menu">
      <div className="menu-photo" />
      <div className="menu-vignette" />
      <header className="menu-top">
        <img src="/mark.svg" alt="" />
        <span>
          TOUCHLINE <small>FOOTBALL DIRECTOR</small>
        </span>
        <span className="menu-edition">
          CAREER MODE <i /> 2025 / 26
        </span>
      </header>
      <div className="menu-content">
        <div className="eyebrow">
          <span /> EVERY DECISION SHAPES THE SEASON
        </div>
        <h1>
          FOOTBALL
          <br />
          <em>IS YOURS</em>
          <span>.</span>
        </h1>
        <p>
          Build the team. Set the plan.
          <br />
          Then let them play.
        </p>
        <div className="menu-actions">
          <button className="btn-primary btn-large" onClick={onContinue}>
            <Play size={16} fill="currentColor" /> Continue career{" "}
            <ArrowRight size={17} />
          </button>
          <button className="btn-secondary btn-large" onClick={onNew}>
            <CirclePlus size={16} /> New career <span>01</span>
          </button>
          <button className="btn-secondary btn-large" onClick={onLoad}>
            <FolderIcon /> Load career <span>02</span>
          </button>
          <button className="menu-settings" onClick={onSettings}>
            <Settings size={15} /> Settings <span>ESC</span>
          </button>
        </div>
      </div>
      <div className="menu-footer">
        <span>THE MANAGER’S GAME</span>
        <span>
          BUILD 0.9.24 <i /> AUTOSAVE READY
        </span>
      </div>
      <div className="menu-coordinate">51°30′26.4″N &nbsp; 0°07′39.8″W</div>
    </div>
  );
}
function FolderIcon() {
  return <Shield size={16} />;
}

function PageHead({
  kicker,
  title,
  subtitle,
  action,
}: {
  kicker?: string;
  title: string;
  subtitle?: string;
  action?: React.ReactNode;
}) {
  return (
    <div className="page-head">
      <div>
        <div className="eyebrow muted">{kicker}</div>
        <h1>{title}</h1>
        {subtitle && <p>{subtitle}</p>}
      </div>
      {action && <div className="page-head-action">{action}</div>}
    </div>
  );
}
function Card({
  children,
  className = "",
  title,
  action,
}: {
  children: React.ReactNode;
  className?: string;
  title?: string;
  action?: React.ReactNode;
}) {
  return (
    <section className={`card ${className}`}>
      {(title || action) && (
        <div className="card-head">
          {title && <h3>{title}</h3>}
          {action}
        </div>
      )}
      {children}
    </section>
  );
}
function CardTitle({
  icon,
  children,
  action,
}: {
  icon?: React.ReactNode;
  children: React.ReactNode;
  action?: React.ReactNode;
}) {
  return (
    <div className="card-head">
      <h3>
        {icon && <span className="head-icon">{icon}</span>}
        {children}
      </h3>
      {action}
    </div>
  );
}
function ClubBadge({
  club,
  size = "md",
  opponent = false,
}: {
  club:
    | (typeof clubs)[ClubKey]
    | {
        badgeMark?: string;
        short?: string;
        primary?: string;
        secondary?: string;
      };
  size?: "sm" | "md" | "lg";
  opponent?: boolean;
}) {
  const color = club.primary ?? "#55708a";
  const secondary = club.secondary ?? "#f3efe5";
  return (
    <span
      className={`club-crest crest-${size} ${opponent ? "opponent-crest" : ""}`}
      style={
        {
          "--crest-primary": color,
          "--crest-secondary": secondary,
        } as React.CSSProperties
      }
    >
      <span>{club.badgeMark ?? club.short?.[0] ?? "C"}</span>
      <i />
    </span>
  );
}
function PlayerAvatar({
  player,
  size = "md",
  showNumber = false,
}: {
  player: Player;
  size?: "sm" | "md" | "lg";
  showNumber?: boolean;
}) {
  return (
    <span className={`player-avatar avatar-${size}`}>
      <img src={player.portrait} alt="" loading="lazy" />
      {showNumber && <i>{player.number}</i>}
    </span>
  );
}
function FormPills({ form }: { form: readonly string[] }) {
  return (
    <span className="form-pills">
      {form.map((value, index) => (
        <i className={`form-${value.toLowerCase()}`} key={`${value}${index}`}>
          {value}
        </i>
      ))}
    </span>
  );
}
function StatMeter({
  label,
  value,
  color = "green",
}: {
  label: string;
  value: number;
  color?: "green" | "gold" | "red" | "blue";
}) {
  return (
    <div className="stat-meter">
      <div>
        <span>{label}</span>
        <b>{value}</b>
      </div>
      <span className="meter-track">
        <i className={`meter-${color}`} style={{ width: `${value}%` }} />
      </span>
    </div>
  );
}
function Metric({
  label,
  value,
  suffix,
  delta,
  icon,
}: {
  label: string;
  value: string | number;
  suffix?: string;
  delta?: string;
  icon?: React.ReactNode;
}) {
  return (
    <div className="metric">
      <span className="metric-label">
        {icon}
        {label}
      </span>
      <strong>
        {value}
        {suffix && <small>{suffix}</small>}
      </strong>
      {delta && (
        <span className="metric-delta">
          <ArrowUpRight size={13} />
          {delta}
        </span>
      )}
    </div>
  );
}
function SectionBar({
  title,
  action,
  onAction,
}: {
  title: string;
  action?: string;
  onAction?: () => void;
}) {
  return (
    <div className="section-bar">
      <h2>{title}</h2>
      {action && (
        <button className="text-button" onClick={onAction}>
          {action}
          <ChevronRight size={14} />
        </button>
      )}
    </div>
  );
}

function Dashboard({
  club,
  squad,
  onNavigate,
  onPlayer,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
  onNavigate: (screen: Screen) => void;
  onPlayer: (index: number) => void;
}) {
  const strongPlayers = [...squad]
    .sort((a, b) => b.rating - a.rating)
    .slice(0, 4);
  return (
    <>
      <PageHead
        kicker="SATURDAY · 18 OCTOBER 2025"
        title="Good afternoon, Victor."
        subtitle={`A big week ahead. Here’s where things stand at ${club.city}.`}
        action={
          <button
            className="btn-outline"
            onClick={() => onNavigate("match-preview")}
          >
            <CalendarDays size={15} /> Matchday centre <ArrowRight size={15} />
          </button>
        }
      />
      <div className="club-hero">
        <div className="hero-club-accent" />
        <div className="hero-club-main">
          <ClubBadge club={club} size="lg" />
          <div>
            <div className="hero-league">
              {club.league} <span>·</span> EST. {club.founded}
            </div>
            <h2>{club.name}</h2>
            <div className="hero-details">
              <span>
                <MapPin size={13} /> {club.stadium}
              </span>
              <span>
                <Users size={13} /> {club.capacity} capacity
              </span>
              <span className="reputation-stars">
                <Star size={13} fill="currentColor" /> {club.reputation}
              </span>
            </div>
          </div>
        </div>
        <div className="hero-record">
          <span>LEAGUE POSITION</span>
          <strong>
            0{club.position}
            <small> / 12</small>
          </strong>
          <span className="hero-points">
            <b>{club.points}</b> points <i>+7 this month</i>
          </span>
        </div>
        <div className="hero-season">
          <div className="season-progress-head">
            <span>SEASON PROGRESS</span>
            <span>25 / 34 played</span>
          </div>
          <div className="season-progress">
            <i style={{ width: "73%" }} />
          </div>
          <small>9 matches remain</small>
        </div>
      </div>
      <div className="dashboard-grid">
        <div className="dash-main">
          <div className="fixture-card">
            <div className="fixture-top">
              <span className="live-tag">
                <i /> NEXT FIXTURE
              </span>
              <span className="fixture-date">
                {club.fixtureDate} <i>·</i> NORTH COAST PREMIER
              </span>
            </div>
            <div className="fixture-matchup">
              <div className="fixture-team">
                <ClubBadge club={club} size="md" />
                <div>
                  <b>{club.short}</b>
                  <small>{club.name}</small>
                </div>
              </div>
              <div className="fixture-versus">
                <span>VS</span>
                <small>25TH ROUND</small>
              </div>
              <div className="fixture-team away">
                <ClubBadge
                  club={{
                    badgeMark: club.nextOpponent[0],
                    short: club.nextOpponent,
                    primary: "#647c88",
                    secondary: "#e6ece7",
                  }}
                  size="md"
                  opponent
                />
                <div>
                  <b>{club.nextOpponent.slice(0, 3).toUpperCase()}</b>
                  <small>{club.nextOpponent}</small>
                </div>
              </div>
            </div>
            <div className="fixture-bottom">
              <span>
                <MapPin size={13} /> {club.stadium}
              </span>
              <span>
                <Clock3 size={13} /> Kick-off in 2 days
              </span>
              <button
                className="text-button"
                onClick={() => onNavigate("match-preview")}
              >
                PREPARE MATCH <ArrowRight size={13} />
              </button>
            </div>
          </div>
          <div className="dashboard-subgrid">
            <Card className="form-card">
              <CardTitle
                icon={<TrendingUp size={15} />}
                action={
                  <button
                    className="icon-button mini-icon"
                    onClick={() => onNavigate("league")}
                    aria-label="View league"
                  >
                    <ArrowRight size={14} />
                  </button>
                }
              >
                Recent form
              </CardTitle>
              <div className="form-row">
                <FormPills form={club.form} />
                <span className="form-summary">
                  <b>13</b> pts from last 5
                </span>
              </div>
              <div className="form-caption">
                Strong momentum heading into the weekend.
              </div>
              <div className="last-result">
                <span className="result-mark">FT</span>
                <span>
                  <b>
                    {club.id === "rookhaven"
                      ? "Rookhaven 2 – 0 Dunhaven"
                      : "Northstar 1 – 1 Kingsley"}
                  </b>
                  <small>12 OCT · HOME</small>
                </span>
                <span
                  className={
                    club.id === "rookhaven" ? "result-win" : "result-draw"
                  }
                >
                  {club.id === "rookhaven" ? "WIN" : "DRAW"}
                </span>
              </div>
            </Card>
            <Card className="objectives-card">
              <CardTitle
                icon={<Target size={15} />}
                action={<span className="completion">2 / 3</span>}
              >
                Board objectives
              </CardTitle>
              <ul className="objective-list">
                {club.objectives.map((objective, index) => (
                  <li key={objective}>
                    <span
                      className={`objective-check ${index < 1 ? "checked" : ""}`}
                    >
                      {index < 1 && <Check size={11} />}
                    </span>
                    <span>{objective}</span>
                    <small>
                      {index === 0
                        ? "ON TRACK"
                        : index === 1
                          ? "IN PROGRESS"
                          : "ON TRACK"}
                    </small>
                  </li>
                ))}
              </ul>
            </Card>
          </div>
        </div>
        <div className="dash-side">
          <Card className="squad-health">
            <CardTitle
              icon={<Activity size={15} />}
              action={
                <button
                  className="text-button compact"
                  onClick={() => onNavigate("squad")}
                >
                  SQUAD <ChevronRight size={13} />
                </button>
              }
            >
              Squad pulse
            </CardTitle>
            <div className="health-score">
              <div className="ring">
                <span>
                  <b>86</b>
                  <small>AVG</small>
                </span>
              </div>
              <div>
                <span className="health-good">
                  <i /> Fitness
                </span>
                <b>Very good</b>
                <span className="health-good">
                  <i /> Morale
                </span>
                <b>Excellent</b>
              </div>
            </div>
            <div className="health-foot">
              <span>
                <b>4</b> players at 90+ fitness
              </span>
              <span>
                <b>1</b> player needs rest
              </span>
            </div>
          </Card>
          <Card className="top-players">
            <CardTitle
              icon={<Star size={15} />}
              action={
                <button
                  className="text-button compact"
                  onClick={() => onNavigate("squad")}
                >
                  VIEW ALL <ChevronRight size={13} />
                </button>
              }
            >
              In form
            </CardTitle>
            {strongPlayers.map((p) => {
              const index = squad.indexOf(p);
              return (
                <button
                  className="mini-player"
                  key={p.name}
                  onClick={() => onPlayer(index)}
                >
                  <PlayerAvatar player={p} size="sm" />
                  <span>
                    <b>{p.name}</b>
                    <small>
                      {p.position} <i>·</i> {p.rating} OVR
                    </small>
                  </span>
                  <span className="player-form">
                    {p.goals > 0 ? `${p.goals} G` : "CLEAN"}
                  </span>
                </button>
              );
            })}
          </Card>
        </div>
      </div>
      <div className="section-bar mt-section">
        <h2>Club at a glance</h2>
        <button
          className="text-button"
          onClick={() => onNavigate("club-management")}
        >
          CLUB OFFICE <ChevronRight size={14} />
        </button>
      </div>
      <div className="metrics-row">
        <Metric
          label="League position"
          value={`0${club.position}`}
          suffix=" / 12"
          icon={<Trophy size={13} />}
          delta="↑ 2 places"
        />
        <Metric
          label="Goals scored"
          value="42"
          icon={<Goal size={13} />}
          delta="+8 this month"
        />
        <Metric
          label="Transfer budget"
          value={club.budget}
          icon={<Coins size={13} />}
        />
        <Metric
          label="Average rating"
          value="74.6"
          icon={<Star size={13} />}
          delta="+1.2 this season"
        />
      </div>
    </>
  );
}

function ClubSelection({
  current,
  onSelect,
  onContinue,
}: {
  current: ClubKey;
  onSelect: (key: ClubKey) => void;
  onContinue: () => void;
}) {
  return (
    <>
      <PageHead
        kicker="CAREER SETUP · STEP 01"
        title="Choose your club."
        subtitle="Every club has a story. Choose the one you want to write next."
      />
      <div className="club-select-layout">
        <div className="club-list">
          <div className="list-toolbar">
            <span>
              AVAILABLE CLUBS <b>02</b>
            </span>
            <button className="filter-button">
              <Filter size={14} /> ALL LEAGUES <ChevronDown size={13} />
            </button>
          </div>
          {(Object.keys(clubs) as ClubKey[]).map((key) => {
            const item = clubs[key];
            return (
              <button
                className={`club-option ${current === key ? "selected" : ""}`}
                key={key}
                onClick={() => onSelect(key)}
              >
                <ClubBadge club={item} size="md" />
                <span className="club-option-copy">
                  <b>{item.name}</b>
                  <small>
                    {item.league} <i>·</i> {item.city}
                  </small>
                </span>
                <span className="club-option-rating">
                  <small>REP.</small>
                  <b>{item.reputation}</b>
                </span>
                <span className="club-swatch">
                  <i style={{ background: item.primary }} />
                  <i style={{ background: item.secondary }} />
                </span>
                <span className="select-radio">{current === key && <i />}</span>
              </button>
            );
          })}
          <div className="club-note">
            <CircleHelp size={15} />
            <span>
              Two fictional clubs are included in this design study. The same
              club profile system can power a larger database.
            </span>
          </div>
        </div>
        <div className="club-preview">
          <div
            className="club-preview-art"
            style={{
              background: `linear-gradient(100deg, rgba(8,18,29,.92),rgba(8,18,29,.32)), url('/assets/original-stadium.png') center/cover`,
            }}
          />
          <div className="preview-content">
            <div className="preview-top">
              <span className="eyebrow">CLUB PREVIEW</span>
              <span className="season-chip">2025 / 26</span>
            </div>
            <ClubBadge club={clubs[current]} size="lg" />
            <h2>{clubs[current].name}</h2>
            <p>
              {clubs[current].nickname} <span>·</span> {clubs[current].city}
            </p>
            <div className="preview-color-row">
              <div>
                <small>CLUB COLOURS</small>
                <span className="large-swatches">
                  <i style={{ background: clubs[current].primary }} />
                  <i style={{ background: clubs[current].secondary }} />
                  <i style={{ background: clubs[current].accent }} />
                </span>
              </div>
              <div className="kit-preview">
                <small>HOME KIT</small>
                <span
                  className="shirt-swatch"
                  style={
                    {
                      "--shirt": clubs[current].primary,
                      "--shirt-secondary": clubs[current].secondary,
                    } as React.CSSProperties
                  }
                >
                  <Shirt size={23} />
                </span>
              </div>
            </div>
            <div className="preview-info-grid">
              <span>
                LEAGUE<b>{clubs[current].league}</b>
              </span>
              <span>
                REPUTATION<b>{clubs[current].reputation}</b>
              </span>
              <span>
                STADIUM<b>{clubs[current].stadium}</b>
              </span>
              <span>
                CAPACITY<b>{clubs[current].capacity}</b>
              </span>
            </div>
            <button className="btn-primary preview-cta" onClick={onContinue}>
              Take the hot seat <ArrowRight size={16} />
            </button>
          </div>
        </div>
      </div>
    </>
  );
}

const positions = [
  { label: "LW", player: 9, x: 17, y: 25 },
  { label: "ST", player: 10, x: 50, y: 16 },
  { label: "RW", player: 8, x: 83, y: 25 },
  { label: "AM", player: 7, x: 50, y: 37 },
  { label: "CM", player: 5, x: 33, y: 52 },
  { label: "DM", player: 6, x: 67, y: 52 },
  { label: "LB", player: 4, x: 17, y: 69 },
  { label: "CB", player: 3, x: 39, y: 73 },
  { label: "CB", player: 2, x: 61, y: 73 },
  { label: "RB", player: 1, x: 83, y: 69 },
  { label: "GK", player: 0, x: 50, y: 89 },
];
function TacticsPitch({
  squad,
  compact = false,
  onPlayer,
}: {
  squad: Player[];
  compact?: boolean;
  onPlayer?: (index: number) => void;
}) {
  return (
    <div className={`tactics-pitch ${compact ? "pitch-compact" : ""}`}>
      <div className="pitch-lines">
        <i className="halfway" />
        <i className="center-circle" />
        <i className="penalty top-penalty" />
        <i className="penalty bottom-penalty" />
        <i className="goal-box top-goal" />
        <i className="goal-box bottom-goal" />
        <i className="spot spot-top" />
        <i className="spot spot-bottom" />
      </div>
      {positions.map((spot) => {
        const p = squad[spot.player];
        return (
          <button
            className={`pitch-player player-${spot.label}`}
            style={{ left: `${spot.x}%`, top: `${spot.y}%` }}
            key={`${spot.label}${spot.player}`}
            onClick={() => onPlayer?.(spot.player)}
            aria-label={`${p.name}, ${spot.label}`}
          >
            <PlayerAvatar player={p} size={compact ? "sm" : "md"} />
            <b className="pitch-rating">{p.rating}</b>
            <span className="pitch-name">
              {compact ? p.name.split(" ")[1] : p.name.split(" ").at(-1)}
            </span>
          </button>
        );
      })}
      <span className="pitch-caption">
        IN POSSESSION <i /> 4-2-3-1
      </span>
    </div>
  );
}
function SquadScreen({
  club,
  squad,
  onPlayer,
  onTactics,
  onToast,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
  onPlayer: (i: number) => void;
  onTactics: () => void;
  onToast: (text: string) => void;
}) {
  const starters = squad.slice(0, 11);
  const subs = squad.slice(11);
  return (
    <>
      <PageHead
        kicker="FIRST TEAM · 25 REGISTERED"
        title="Squad management"
        subtitle="Pick your strongest side and get the balance right."
        action={
          <>
            <button className="btn-outline" onClick={onTactics}>
              <SlidersHorizontal size={15} /> Edit tactics
            </button>
            <button
              className="btn-primary"
              onClick={() => onToast("Line-up saved for matchday")}
            >
              <Check size={15} /> Save lineup
            </button>
          </>
        }
      />
      <div className="squad-layout">
        <Card className="formation-card">
          <div className="formation-top">
            <div>
              <span className="eyebrow muted">STARTING XI</span>
              <b>4–2–3–1 Wide</b>
            </div>
            <button className="select-control" onClick={onTactics}>
              FORMATION <ChevronDown size={13} />
            </button>
          </div>
          <TacticsPitch squad={squad} onPlayer={onPlayer} />
          <div className="pitch-legend">
            <span>
              <i className="legend-dot club" /> {club.short}
            </span>
            <span>11 players selected</span>
            <button
              className="text-button"
              onClick={() => onToast("Best XI selected")}
            >
              AUTO SELECT <Sparkles size={12} />
            </button>
          </div>
        </Card>
        <div className="squad-right">
          <Card className="squad-list-card">
            <CardTitle
              icon={<Users size={15} />}
              action={
                <button
                  className="icon-button mini-icon"
                  onClick={() => onToast("Squad filters opened")}
                  aria-label="Filter players"
                >
                  <Filter size={14} />
                </button>
              }
            >
              Matchday squad{" "}
              <span className="counter-chip">
                {starters.length + subs.length}
              </span>
            </CardTitle>
            <div className="squad-list-label">
              <span>STARTING XI</span>
              <span>FIT / MOR</span>
            </div>
            {starters.slice(0, 7).map((p, i) => (
              <button
                className="squad-row"
                key={p.name}
                onClick={() => onPlayer(i)}
              >
                <span className="squad-number">
                  {String(p.number).padStart(2, "0")}
                </span>
                <PlayerAvatar player={p} size="sm" />
                <span className="squad-row-name">
                  <b>{p.name}</b>
                  <small>
                    {p.position} <i>·</i> {p.role}
                  </small>
                </span>
                <b className="rating-badge">{p.rating}</b>
                <span className="fit-morale">
                  <i className={p.fitness > 84 ? "good" : "warn"}>
                    {p.fitness}
                  </i>
                  <i className="morale">{p.morale}</i>
                </span>
                <ChevronRight size={14} className="row-chevron" />
              </button>
            ))}
            <button
              className="list-more"
              onClick={() =>
                onToast("All 11 starters shown on the formation pitch")
              }
            >
              VIEW ALL 11 <ChevronDown size={13} />
            </button>
          </Card>
          <Card className="bench-card">
            <CardTitle icon={<Users size={15} />}>
              Bench <span className="counter-chip">{subs.length}</span>
            </CardTitle>
            <div className="bench-list">
              {subs.slice(0, 4).map((p, i) => (
                <button
                  className="bench-player"
                  key={p.name}
                  onClick={() => onPlayer(11 + i)}
                >
                  <span className="squad-number">
                    {String(p.number).padStart(2, "0")}
                  </span>
                  <PlayerAvatar player={p} size="sm" />
                  <span>
                    <b>{p.name}</b>
                    <small>
                      {p.position} <i>·</i> {p.rating} OVR
                    </small>
                  </span>
                  <ArrowRight size={14} />
                </button>
              ))}
            </div>
            <button
              className="text-button bench-edit"
              onClick={() => onToast("Substitution planner opened")}
            >
              MANAGE SUBSTITUTES <ArrowRight size={13} />
            </button>
          </Card>
        </div>
      </div>
    </>
  );
}

function PlayerProfile({
  player,
  onBack,
  onToast,
}: {
  player: Player;
  onBack: () => void;
  onToast: (text: string) => void;
}) {
  const groups = [
    { title: "TECHNICAL", items: Object.entries(player.technical) },
    { title: "PHYSICAL", items: Object.entries(player.physical) },
    { title: "MENTAL", items: Object.entries(player.mental) },
  ];
  return (
    <>
      <div className="back-row">
        <button className="text-button" onClick={onBack}>
          <ArrowLeft size={14} /> BACK TO SQUAD
        </button>
        <span>
          PLAYER DOSSIER <i>·</i> 2025/26
        </span>
      </div>
      <div className="player-profile-hero">
        <div className="profile-portrait-wrap">
          <PlayerAvatar player={player} size="lg" />
          <span className="portrait-number">
            {String(player.number).padStart(2, "0")}
          </span>
        </div>
        <div className="profile-main">
          <span className="eyebrow">FIRST TEAM · {player.country}</span>
          <h1>{player.name}</h1>
          <div className="profile-role">
            <span>{player.position}</span>
            <i>·</i>
            {player.role}
            <i>·</i>
            {player.age} years old
          </div>
          <div className="profile-chips">
            <span>
              <Heart size={13} /> {player.fitness}% fit
            </span>
            <span>
              <Sparkles size={13} /> {player.morale}% morale
            </span>
            <span>
              <Flag size={13} /> {player.foot} foot
            </span>
          </div>
        </div>
        <div className="profile-rating">
          <span>OVERALL</span>
          <strong>{player.rating}</strong>
          <small>Very good</small>
          <span className="rating-trend">
            <TrendingUp size={13} /> +3 this season
          </span>
        </div>
        <div className="profile-actions">
          <button
            className="btn-outline"
            onClick={() => onToast("Contract conversation started")}
          >
            <MoreHorizontal size={15} /> Actions <ChevronDown size={13} />
          </button>
        </div>
      </div>
      <div className="profile-grid">
        <div className="profile-attributes">
          {groups.map((group) => (
            <Card key={group.title} className="attribute-card">
              <CardTitle>{group.title}</CardTitle>
              <div className="attribute-list">
                {group.items.map(([label, value]) => (
                  <StatMeter
                    key={label}
                    label={label
                      .replace(/[A-Z]/g, (char) => ` ${char}`)
                      .toUpperCase()}
                    value={Number(value)}
                    color={
                      Number(value) > 82
                        ? "green"
                        : Number(value) < 62
                          ? "red"
                          : "gold"
                    }
                  />
                ))}
              </div>
            </Card>
          ))}
        </div>
        <div className="profile-sidebar">
          <Card className="development-card">
            <CardTitle icon={<TrendingUp size={15} />}>Development</CardTitle>
            <div className="development-score">
              <span>GROWTH TRAJECTORY</span>
              <strong>
                Rising fast <ArrowUpRight size={15} />
              </strong>
              <div className="growth-line">
                <i />
              </div>
              <small>
                Potential ability <b>88</b> <i>+4 room to grow</i>
              </small>
            </div>
            <div className="development-focus">
              <span>INDIVIDUAL FOCUS</span>
              <b>
                Finishing <small>· 6 weeks</small>
              </b>
              <button onClick={() => onToast("Development plan updated")}>
                CHANGE FOCUS <ArrowRight size={12} />
              </button>
            </div>
          </Card>
          <Card className="player-stats-card">
            <CardTitle icon={<Activity size={15} />}>
              Season stats <span className="counter-chip">ALL COMPS</span>
            </CardTitle>
            <div className="player-stat-grid">
              <Metric label="Appearances" value="22" />
              <Metric label="Goals" value={player.goals} />
              <Metric label="Assists" value={player.assists} />
              <Metric label="Avg rating" value="7.42" />
            </div>
            <div className="stat-footnote">
              Last appearance <b>vs Dunhaven City</b>
              <span>12 OCT</span>
            </div>
          </Card>
        </div>
      </div>
    </>
  );
}

function TacticsScreen({
  club,
  squad,
  onToast,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
  onToast: (text: string) => void;
}) {
  const [mentality, setMentality] = useState("Balanced");
  const [press, setPress] = useState(68);
  return (
    <>
      <PageHead
        kicker="TACTICAL BOARD"
        title="Set the plan."
        subtitle="Choose the shape and principles your team will play by."
        action={
          <button
            className="btn-primary"
            onClick={() => onToast("Tactical plan saved")}
          >
            <Check size={15} /> Save tactical plan
          </button>
        }
      />
      <div className="tactics-layout">
        <div className="tactics-main">
          <Card className="big-pitch-card">
            <div className="formation-top">
              <div>
                <span className="eyebrow muted">IN POSSESSION · HOME KIT</span>
                <b>4–2–3–1 Wide</b>
              </div>
              <button
                className="select-control"
                onClick={() =>
                  onToast("Formation options: 4-3-3, 3-5-2, 4-4-2")
                }
              >
                CHANGE SHAPE <ChevronDown size={13} />
              </button>
            </div>
            <TacticsPitch squad={squad} compact />
            <div className="tactics-pitch-footer">
              <span>
                <ClubBadge club={club} size="sm" /> {club.short} · First XI
              </span>
              <button
                className="text-button"
                onClick={() => onToast("Drag players to reposition")}
              >
                EDIT POSITIONS <ArrowRight size={12} />
              </button>
            </div>
          </Card>
          <Card className="role-card">
            <CardTitle icon={<Users size={15} />}>
              Role assignments{" "}
              <button
                className="text-button"
                onClick={() => onToast("Role presets opened")}
              >
                EDIT ROLES <ArrowRight size={12} />
              </button>
            </CardTitle>
            <div className="role-grid">
              {[
                ["GK", "Sweeper Keeper"],
                ["CB", "Ball Playing Defender"],
                ["FB", "Wing Back"],
                ["DM", "Anchor"],
                ["CM", "Box-to-Box"],
                ["AM", "Advanced Playmaker"],
                ["W", "Inside Forward"],
                ["ST", "Advanced Forward"],
              ].map(([pos, role]) => (
                <button
                  className="role-chip"
                  key={pos}
                  onClick={() => onToast(`${pos}: ${role}`)}
                >
                  <span>{pos}</span>
                  <b>{role}</b>
                  <ChevronDown size={13} />
                </button>
              ))}
            </div>
          </Card>
        </div>
        <aside className="tactics-options">
          <Card className="tactical-controls">
            <CardTitle icon={<SlidersHorizontal size={15} />}>
              Team instructions
            </CardTitle>
            <div className="control-block">
              <span className="control-label">MENTALITY</span>
              <div className="segmented">
                {["Cautious", "Balanced", "Positive", "Attacking"].map(
                  (item) => (
                    <button
                      className={mentality === item ? "active" : ""}
                      onClick={() => setMentality(item)}
                      key={item}
                    >
                      {item}
                    </button>
                  ),
                )}
              </div>
            </div>
            <div className="control-block">
              <span className="control-label">IN POSSESSION</span>
              <div className="select-row">
                <span>Passing style</span>
                <button onClick={() => onToast("Passing style changed")}>
                  Mixed <ChevronDown size={13} />
                </button>
              </div>
              <div className="select-row">
                <span>Attacking approach</span>
                <button onClick={() => onToast("Attacking approach changed")}>
                  Work ball into box <ChevronDown size={13} />
                </button>
              </div>
              <div className="range-control">
                <span>
                  Team width <b>Standard</b>
                </span>
                <input type="range" min="0" max="100" defaultValue="52" />
              </div>
            </div>
            <div className="control-block">
              <span className="control-label">OUT OF POSSESSION</span>
              <div className="range-control">
                <span>
                  Pressing intensity <b>{press}%</b>
                </span>
                <input
                  type="range"
                  min="0"
                  max="100"
                  value={press}
                  onChange={(e) => setPress(Number(e.target.value))}
                />
              </div>
              <div className="select-row">
                <span>Defensive line</span>
                <button onClick={() => onToast("Defensive line changed")}>
                  Standard <ChevronDown size={13} />
                </button>
              </div>
            </div>
            <div className="tactic-note">
              <Sparkles size={14} />
              <span>
                Balanced suits your squad’s current strengths. Consider a higher
                press against teams that build slowly.
              </span>
            </div>
          </Card>
        </aside>
      </div>
    </>
  );
}

function TrainingScreen({
  club,
  squad,
  onToast,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
  onToast: (text: string) => void;
}) {
  const [focus, setFocus] = useState("Attacking patterns");
  return (
    <>
      <PageHead
        kicker="TRAINING GROUND · WEEK 42"
        title="Build better habits."
        subtitle="A focused week on the training pitch keeps the squad sharp."
        action={
          <button
            className="btn-primary"
            onClick={() => onToast("Training week confirmed")}
          >
            <Check size={15} /> Confirm schedule
          </button>
        }
      />
      <div className="training-summary-row">
        <div className="training-summary">
          <Dumbbell size={18} />
          <span>
            WEEKLY INTENSITY<b>Medium</b>
          </span>
          <i>Recommended</i>
        </div>
        <div className="training-summary">
          <Activity size={18} />
          <span>
            SQUAD CONDITION<b>84 / 100</b>
          </span>
          <i>+2 this week</i>
        </div>
        <div className="training-summary">
          <Target size={18} />
          <span>
            TRAINING EFFECT<b>Good</b>
          </span>
          <i>2 attributes improving</i>
        </div>
      </div>
      <div className="training-layout">
        <div className="training-main">
          <Card className="schedule-card">
            <CardTitle
              icon={<CalendarDays size={15} />}
              action={<span className="counter-chip">18–24 OCT</span>}
            >
              Weekly schedule
            </CardTitle>
            <div className="schedule-grid">
              {[
                ["MON", "Recovery"],
                ["TUE", "Attacking"],
                ["WED", "Tactical"],
                ["THU", "Defensive"],
                ["FRI", "Match prep"],
                ["SAT", "MATCHDAY"],
                ["SUN", "Rest"],
              ].map(([day, session], index) => (
                <button
                  className={`schedule-day ${index === 5 ? "matchday" : ""} ${index === 2 ? "today" : ""}`}
                  key={day}
                  onClick={() => onToast(`${day}: ${session} session selected`)}
                >
                  <span>{day}</span>
                  <div
                    className={`training-icon ${index === 5 ? "icon-match" : ""}`}
                  >
                    {index === 5 ? (
                      <Flag size={15} />
                    ) : index === 6 ? (
                      <span>—</span>
                    ) : (
                      <Dumbbell size={15} />
                    )}
                  </div>
                  <b>{session}</b>
                  <small>
                    {index === 5
                      ? "vs Kingsport"
                      : index === 6
                        ? "No session"
                        : index === 0
                          ? "Low load"
                          : "1 session"}
                  </small>
                </button>
              ))}
            </div>
          </Card>
          <Card className="development-overview">
            <CardTitle
              icon={<TrendingUp size={15} />}
              action={<span className="counter-chip">LAST 30 DAYS</span>}
            >
              Player development
            </CardTitle>
            <div className="progress-head">
              <span>ATTRIBUTE PROGRESSION</span>
              <b>+1.8 avg</b>
            </div>
            <div className="progress-bars">
              {[
                ["Jordan Vale", "Finishing", 87, 84],
                ["Tomas Rivas", "Vision", 85, 82],
                ["Jude Mercer", "Passing", 88, 86],
                ["Levi Sato", "Dribbling", 81, 78],
              ].map(([name, attr, now, before]) => (
                <div className="progress-row" key={String(name)}>
                  <PlayerAvatar
                    player={squad.find((p) => p.name === name) ?? squad[0]}
                    size="sm"
                  />
                  <span>
                    <b>{name}</b>
                    <small>{attr}</small>
                  </span>
                  <div className="progress-change">
                    <div>
                      <i style={{ width: `${Number(before)}%` }} />
                      <i style={{ width: `${Number(now)}%` }} />
                    </div>
                    <b>
                      {String(before)} <ArrowRight size={11} /> {String(now)}
                    </b>
                  </div>
                </div>
              ))}
            </div>
          </Card>
        </div>
        <div className="training-side">
          <Card className="focus-card">
            <CardTitle icon={<Target size={15} />}>Team focus</CardTitle>
            <span className="control-label">PRIMARY SESSION</span>
            <div className="focus-options">
              {[
                "Attacking patterns",
                "Defensive shape",
                "Set pieces",
                "Possession",
              ].map((item, index) => (
                <button
                  className={
                    focus === item ? "focus-option active" : "focus-option"
                  }
                  key={item}
                  onClick={() => setFocus(item)}
                >
                  <span className="focus-option-icon">
                    {index === 0 ? (
                      <Goal size={15} />
                    ) : index === 1 ? (
                      <Shield size={15} />
                    ) : index === 2 ? (
                      <Flag size={15} />
                    ) : (
                      <Activity size={15} />
                    )}
                  </span>
                  <span>
                    <b>{item}</b>
                    <small>
                      {
                        [
                          "Final third combinations",
                          "Shape and recovery",
                          "Corners and free kicks",
                          "Keep the ball moving",
                        ][index]
                      }
                    </small>
                  </span>
                  {focus === item ? (
                    <Check size={15} />
                  ) : (
                    <ChevronRight size={14} />
                  )}
                </button>
              ))}
            </div>
            <div className="effectiveness">
              <div>
                <span>TRAINING EFFECTIVENESS</span>
                <b>82%</b>
              </div>
              <div className="effect-track">
                <i style={{ width: "82%" }} />
              </div>
              <small>
                Good facilities <i>·</i> Very good staff
              </small>
            </div>
          </Card>
          <Card className="fatigue-card">
            <CardTitle icon={<Heart size={15} />}>Fitness watch</CardTitle>
            {squad.slice(0, 4).map((p) => (
              <div className="fatigue-row" key={p.name}>
                <PlayerAvatar player={p} size="sm" />
                <span>
                  <b>{p.name}</b>
                  <small>
                    {p.fitness < 82 ? "Recovery recommended" : "Available"}
                  </small>
                </span>
                <b className={p.fitness < 82 ? "warn-text" : ""}>
                  {p.fitness}%
                </b>
              </div>
            ))}
          </Card>
        </div>
      </div>
    </>
  );
}

function MatchPreview({
  club,
  squad,
  onKickoff,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
  onKickoff: () => void;
}) {
  return (
    <>
      <PageHead
        kicker="NORTH COAST PREMIER · ROUND 26"
        title="Matchday is close."
        subtitle="The work is done. Your team is ready for the whistle."
        action={
          <button className="btn-primary" onClick={onKickoff}>
            <Play size={15} fill="currentColor" /> Start match
          </button>
        }
      />
      <div className="match-preview-hero">
        <div className="match-venue-bg" />
        <div className="match-info-top">
          <span className="live-tag">
            <i /> UPCOMING FIXTURE
          </span>
          <span>
            18 OCTOBER 2025 <i>·</i> 14:30
          </span>
        </div>
        <div className="match-clubs">
          <div className="match-club-side">
            <ClubBadge club={club} size="lg" />
            <span>{club.name}</span>
            <small>HOME · {club.position}TH</small>
          </div>
          <div className="match-versus">
            <span>V</span>
            <i>ROUND 26</i>
          </div>
          <div className="match-club-side">
            <ClubBadge
              club={{
                badgeMark: club.nextOpponent[0],
                short: club.nextOpponent,
                primary: "#6d8290",
                secondary: "#ede8dc",
              }}
              size="lg"
              opponent
            />
            <span>{club.nextOpponent}</span>
            <small>AWAY · 2ND</small>
          </div>
        </div>
        <div className="venue-bar">
          <span>
            <MapPin size={14} /> {club.stadium}, {club.city}
          </span>
          <span>North Coast Premier</span>
          <span>Clear · 14°C</span>
        </div>
      </div>
      <div className="preview-lower-grid">
        <Card className="lineup-card">
          <CardTitle icon={<Users size={15} />}>
            Probable line-ups <span className="counter-chip">4–2–3–1</span>
          </CardTitle>
          <div className="lineup-columns">
            <div>
              {squad.slice(0, 6).map((p) => (
                <div className="lineup-row" key={p.name}>
                  <PlayerAvatar player={p} size="sm" />
                  <span>
                    <b>{p.name}</b>
                    <small>
                      {p.position} · {p.rating} OVR
                    </small>
                  </span>
                </div>
              ))}
            </div>
            <div className="opponent-lineup">
              {[
                "A. Greaves · GK",
                "J. Holton · RB",
                "M. Fenwick · CB",
                "S. Cobb · CB",
                "T. Morris · LB",
                "E. Wells · CM",
              ].map((p) => (
                <div className="lineup-row" key={p}>
                  <span className="generic-avatar">{p[0]}</span>
                  <span>
                    <b>{p.split(" · ")[0]}</b>
                    <small>{p.split(" · ")[1]} · 74 OVR</small>
                  </span>
                </div>
              ))}
            </div>
          </div>
          <button className="text-button lineup-button">
            FULL SQUAD LIST <ArrowRight size={12} />
          </button>
        </Card>
        <div className="preview-insights">
          <Card className="head-to-head">
            <CardTitle icon={<Activity size={15} />}>Form guide</CardTitle>
            <div className="h2h-row">
              <div>
                <span>{club.short}</span>
                <FormPills form={club.form} />
              </div>
              <div>
                <span>OPP</span>
                <FormPills form={["W", "W", "D", "L", "W"]} />
              </div>
            </div>
            <div className="h2h-stat">
              <span>HEAD-TO-HEAD</span>
              <b>Last 5 meetings</b>
              <div>
                <i>2 WINS</i>
                <i>2 DRAWS</i>
                <i>1 LOSS</i>
              </div>
            </div>
          </Card>
          <Card className="comparison-card">
            <CardTitle icon={<Gauge size={15} />}>
              Tactical comparison
            </CardTitle>
            {[
              ["Attack", 78, 75],
              ["Midfield", 81, 77],
              ["Defence", 73, 80],
              ["Recent form", 86, 79],
            ].map(([label, left, right]) => (
              <div className="comparison-row" key={String(label)}>
                <span>{String(left)}</span>
                <div>
                  <i style={{ width: `${Number(left)}%` }} />
                  <i style={{ width: `${Number(right)}%` }} />
                </div>
                <span>{String(right)}</span>
                <small>{String(label)}</small>
              </div>
            ))}
          </Card>
        </div>
      </div>
    </>
  );
}

function LiveMatch({
  club,
  squad,
  minute,
  live,
  setLive,
  speed,
  setSpeed,
  onToast,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
  minute: number;
  live: boolean;
  setLive: (v: boolean) => void;
  speed: number;
  setSpeed: (v: number) => void;
  onToast: (text: string) => void;
}) {
  const [tactic, setTactic] = useState("Balanced");
  const [subOpen, setSubOpen] = useState(false);
  const homeDots = [
    [18, 17],
    [38, 22],
    [62, 18],
    [78, 22],
    [24, 39],
    [46, 35],
    [66, 42],
    [16, 57],
    [40, 61],
    [72, 57],
    [52, 76],
  ];
  const awayDots = [
    [82, 20],
    [62, 28],
    [42, 19],
    [22, 26],
    [74, 42],
    [54, 48],
    [34, 40],
    [82, 63],
    [60, 65],
    [28, 59],
    [45, 80],
  ];
  return (
    <>
      <PageHead
        kicker="LIVE MATCH · NORTH COAST PREMIER · ROUND 26"
        title="The team takes the field."
        subtitle="Watch the match unfold. Make the call when the moment is right."
        action={
          <span className="live-match-state">
            <i /> MATCH IN PROGRESS
          </span>
        }
      />
      <div className="live-match-layout">
        <div className="live-main">
          <div className="scoreboard">
            <div className="score-club">
              <ClubBadge club={club} size="sm" />
              <b>{club.short}</b>
            </div>
            <div className="score-center">
              <span>
                {club.id === "rookhaven" ? "2" : "1"} <i>–</i> 1
              </span>
              <small>
                {String(minute).padStart(2, "0")}:{minute % 2 ? "38" : "12"}{" "}
                <i>·</i> {live ? "LIVE" : "PAUSED"}
              </small>
            </div>
            <div className="score-club away">
              <ClubBadge
                club={{
                  badgeMark: club.nextOpponent[0],
                  short: club.nextOpponent,
                  primary: "#6c7f8c",
                  secondary: "#ede8dc",
                }}
                size="sm"
                opponent
              />
              <b>{club.nextOpponent.slice(0, 3).toUpperCase()}</b>
            </div>
          </div>
          <div className="live-pitch">
            <div className="live-lines">
              <i className="halfway" />
              <i className="center-circle" />
              <i className="penalty top-penalty" />
              <i className="penalty bottom-penalty" />
              <i className="goal-box top-goal" />
              <i className="goal-box bottom-goal" />
              <i className="live-spot" />
            </div>
            {homeDots.map(([x, y], i) => (
              <span
                key={`h${i}`}
                className={`live-dot-player home-player ${i === 10 ? "player-forward" : ""}`}
                style={{ left: `${x}%`, top: `${y}%` }}
              >
                {i === 10 ? "JV" : `${i + 1}`}
              </span>
            ))}
            {awayDots.map(([x, y], i) => (
              <span
                key={`a${i}`}
                className="live-dot-player away-player"
                style={{ left: `${x}%`, top: `${y}%` }}
              >
                {i + 1}
              </span>
            ))}
            <span className="ball" style={{ left: "46%", top: "42%" }} />
            <span className="possession-label">{club.short} BUILDING</span>
          </div>
          <div className="match-control-bar">
            <button className="play-button" onClick={() => setLive(!live)}>
              {live ? (
                <Pause size={15} fill="currentColor" />
              ) : (
                <Play size={15} fill="currentColor" />
              )}{" "}
              {live ? "Pause match" : "Resume match"}
            </button>
            <span className="control-divider" />
            <span className="speed-label">MATCH SPEED</span>
            {[1, 2, 3].map((value) => (
              <button
                className={`speed-button ${speed === value ? "active" : ""}`}
                onClick={() => setSpeed(value)}
                key={value}
              >
                {value}×
              </button>
            ))}
            <span className="control-divider" />
            <button className="sub-button" onClick={() => setSubOpen(!subOpen)}>
              <ArrowLeft size={14} /> Make substitution
            </button>
          </div>
          {subOpen && (
            <div className="substitution-panel">
              <div>
                <b>Substitution planner</b>
                <button
                  className="icon-button"
                  onClick={() => setSubOpen(false)}
                  aria-label="Close"
                >
                  <X size={15} />
                </button>
              </div>
              <span className="sub-note">
                Manager decision · Players remain autonomous on the pitch
              </span>
              <div className="sub-picker">
                <select defaultValue="Jordan Vale">
                  <option>Jordan Vale</option>
                  <option>Levi Sato</option>
                  <option>Tomas Rivas</option>
                </select>
                <ArrowRight size={15} />
                <select defaultValue="Ezra Kelly">
                  <option>Ezra Kelly</option>
                  <option>Owen Price</option>
                  <option>Caleb Dunn</option>
                </select>
                <button
                  className="btn-primary"
                  onClick={() => {
                    setSubOpen(false);
                    onToast("Substitution queued for the next stoppage");
                  }}
                >
                  Confirm
                </button>
              </div>
            </div>
          )}
          <div className="manager-explainer">
            <span className="explainer-icon">
              <Gauge size={16} />
            </span>
            <div>
              <b>You’re the manager. They play the football.</b>
              <small>
                Players move and make decisions autonomously. Adjust your team’s
                shape, intent and personnel from the touchline.
              </small>
            </div>
          </div>
        </div>
        <aside className="live-sidebar">
          <Card className="live-tactics">
            <CardTitle
              icon={<SlidersHorizontal size={15} />}
              action={
                <span className="live-tag small-live">
                  <i /> LIVE
                </span>
              }
            >
              Touchline decisions
            </CardTitle>
            <span className="control-label">TEAM MENTALITY</span>
            <div className="tactic-quick-buttons">
              {["Cautious", "Balanced", "Positive", "All out"].map((item) => (
                <button
                  key={item}
                  className={tactic === item ? "active" : ""}
                  onClick={() => {
                    setTactic(item);
                    onToast(`${item} mentality selected`);
                  }}
                >
                  {item}
                </button>
              ))}
            </div>
            <div className="quick-instruction">
              <span>
                <Zap size={14} /> Pressing
              </span>
              <button onClick={() => onToast("Pressing intensity increased")}>
                Higher <ChevronDown size={12} />
              </button>
            </div>
            <div className="quick-instruction">
              <span>
                <Goal size={14} /> Attacking width
              </span>
              <button onClick={() => onToast("Width set to standard")}>
                Standard <ChevronDown size={12} />
              </button>
            </div>
            <div className="quick-instruction">
              <span>
                <Shirt size={14} /> Defensive line
              </span>
              <button onClick={() => onToast("Defensive line pushed higher")}>
                Higher <ChevronDown size={12} />
              </button>
            </div>
            <button
              className="full-tactics"
              onClick={() => onToast("Full tactical board opened")}
            >
              OPEN FULL TACTICAL BOARD <ArrowRight size={12} />
            </button>
          </Card>
          <Card className="match-stats-card">
            <CardTitle icon={<Activity size={15} />}>Match stats</CardTitle>
            {[
              ["Possession", "58%", "42%", 58],
              ["Shots", "9", "6", 60],
              ["On target", "4", "2", 67],
              ["Pass accuracy", "87%", "82%", 52],
              ["Corners", "5", "3", 63],
            ].map(([label, left, right, width]) => (
              <div className="match-stat-row" key={String(label)}>
                <b>{String(left)}</b>
                <span>{String(label)}</span>
                <b>{String(right)}</b>
                <div>
                  <i style={{ width: `${Number(width)}%` }} />
                </div>
              </div>
            ))}
          </Card>
          <Card className="events-card">
            <CardTitle icon={<Clock3 size={15} />}>
              Match events <span className="counter-chip">LIVE</span>
            </CardTitle>
            <div className="event-list">
              <div>
                <i className="event-goal">
                  <Goal size={12} />
                </i>
                <span>
                  <b>
                    {squad.find((player) => player.position === "ST")?.name}
                  </b>
                  <small>GOAL · {club.short} lead 2–1</small>
                </span>
                <time>57′</time>
              </div>
              <div>
                <i>
                  <ArrowDownRight size={12} />
                </i>
                <span>
                  <b>Yellow card</b>
                  <small>J. Holton · {club.nextOpponent}</small>
                </span>
                <time>49′</time>
              </div>
              <div>
                <i>
                  <Timer size={12} />
                </i>
                <span>
                  <b>Half-time</b>
                  <small>
                    {club.short} 1–1 {club.nextOpponent}
                  </small>
                </span>
                <time>HT</time>
              </div>
            </div>
          </Card>
        </aside>
      </div>
    </>
  );
}

function AnalysisScreen({
  club,
  squad,
}: {
  club: (typeof clubs)[ClubKey];
  squad: Player[];
}) {
  return (
    <>
      <PageHead
        kicker="MATCH REPORT · 18 OCTOBER 2025"
        title={
          club.id === "rookhaven"
            ? "A result to build on."
            : "A point to build on."
        }
        subtitle={`${club.name} ${club.id === "rookhaven" ? "2–1" : "1–1"} ${club.id === "rookhaven" ? "Kingsport Vale" : club.nextOpponent} · Full time`}
        action={
          <button className="btn-outline" onClick={() => window.print()}>
            <ArrowDownRight size={15} /> Export report
          </button>
        }
      />
      <div className="analysis-score-card">
        <div className="analysis-team">
          <ClubBadge club={club} size="md" />
          <span>
            {club.name}
            <small>HOME</small>
          </span>
        </div>
        <strong>
          {club.id === "rookhaven" ? "2" : "1"} <i>–</i> 1
        </strong>
        <div className="analysis-team away">
          <ClubBadge
            club={{
              badgeMark: "K",
              short:
                club.id === "rookhaven" ? "Kingsport Vale" : club.nextOpponent,
              primary: "#657d8a",
              secondary: "#e6e2d7",
            }}
            size="md"
            opponent
          />
          <span>
            {club.id === "rookhaven" ? "Kingsport Vale" : club.nextOpponent}
            <small>AWAY</small>
          </span>
        </div>
        <span className="full-time-pill">FULL TIME</span>
      </div>
      <div className="analysis-grid">
        <div>
          <Card className="stats-comparison">
            <CardTitle icon={<Gauge size={15} />}>Match statistics</CardTitle>
            {[
              ["Possession", 58, 42, "%"],
              ["Shots", 14, 9, ""],
              ["Shots on target", 6, 3, ""],
              ["Pass accuracy", 87, 82, "%"],
              ["Tackles won", 18, 15, ""],
              ["Corners", 7, 4, ""],
            ].map(([label, left, right, suffix]) => (
              <div className="stat-compare-row" key={String(label)}>
                <b>
                  {String(left)}
                  {String(suffix)}
                </b>
                <div>
                  <span>{String(label)}</span>
                  <div className="stat-compare-bars">
                    <i style={{ width: `${Number(left)}%` }} />
                    <i style={{ width: `${Number(right)}%` }} />
                  </div>
                </div>
                <b>
                  {String(right)}
                  {String(suffix)}
                </b>
              </div>
            ))}
          </Card>
          <Card className="timeline-card">
            <CardTitle icon={<Clock3 size={15} />}>Key moments</CardTitle>
            <div className="timeline">
              <div>
                <time>12′</time>
                <i className="timeline-dot neutral" />
                <span>
                  <b>Early chance</b>
                  <small>
                    {squad.find((player) => player.position === "ST")?.name ??
                      "The striker"}{" "}
                    hits the post from close range
                  </small>
                </span>
              </div>
              <div>
                <time>33′</time>
                <i className="timeline-dot goal-dot" />
                <span>
                  <b>
                    GOAL ·{" "}
                    {squad.find((player) => player.position === "ST")?.name}
                  </b>
                  <small>
                    {club.id === "rookhaven"
                      ? "Rivas through ball · Rookhaven 1–0"
                      : "Costa through ball · Northstar 1–0"}
                  </small>
                </span>
              </div>
              <div>
                <time>41′</time>
                <i className="timeline-dot neutral" />
                <span>
                  <b>GOAL · {club.nextOpponent}</b>
                  <small>
                    {club.id === "rookhaven"
                      ? "Greaves equalises · 1–1"
                      : "Marlow equalises · 1–1"}
                  </small>
                </span>
              </div>
              <div>
                <time>57′</time>
                <i className="timeline-dot goal-dot" />
                <span>
                  <b>
                    GOAL ·{" "}
                    {squad.find((player) => player.position === "ST")?.name}
                  </b>
                  <small>
                    {club.id === "rookhaven"
                      ? "Sato cross · Rookhaven 2–1"
                      : "Shah cross · Northstar 2–1"}
                  </small>
                </span>
              </div>
              <div>
                <time>84′</time>
                <i className="timeline-dot sub-dot" />
                <span>
                  <b>Substitution</b>
                  <small>
                    {squad.find((player) => player.number === 18)?.name}{" "}
                    replaces{" "}
                    {squad.find((player) => player.position === "ST")?.name}
                  </small>
                </span>
              </div>
            </div>
          </Card>
        </div>
        <div className="analysis-side">
          <Card className="ratings-card">
            <CardTitle icon={<Star size={15} />}>
              Player ratings{" "}
              <button className="text-button">
                VIEW ALL <ChevronRight size={12} />
              </button>
            </CardTitle>
            {[...squad.slice(0, 5)].map((p, i) => (
              <div className="rating-row" key={p.name}>
                <PlayerAvatar player={p} size="sm" />
                <span>
                  <b>{p.name}</b>
                  <small>{p.position}</small>
                </span>
                <span className={`rating-chip ${i === 2 ? "best" : ""}`}>
                  {[8.8, 8.1, 7.9, 7.6, 7.4][i].toFixed(1)}
                </span>
              </div>
            ))}
          </Card>
          <Card className="tactical-review">
            <CardTitle icon={<Target size={15} />}>Tactical review</CardTitle>
            <div className="review-grade">
              <span>OVERALL PERFORMANCE</span>
              <b>A−</b>
            </div>
            <p>
              Your high press forced 11 turnovers in the attacking third. The
              team created most danger down the right.
            </p>
            <div className="review-tag-list">
              <span>
                HIGH PRESS <i>+12%</i>
              </span>
              <span>
                RIGHT CHANNEL <i>4 CHANCES</i>
              </span>
            </div>
          </Card>
        </div>
      </div>
    </>
  );
}

function LeagueScreen({ club }: { club: (typeof clubs)[ClubKey] }) {
  const currentPosition = club.name.includes("Northstar") ? 7 : 4;
  return (
    <>
      <PageHead
        kicker="NORTH COAST PREMIER · 2025/26"
        title="Every point matters."
        subtitle="The table, the run-in and the fixtures that shape the season."
        action={
          <button className="btn-outline">
            <CalendarDays size={14} /> FIXTURES <ChevronDown size={13} />
          </button>
        }
      />
      <div className="league-layout">
        <div className="league-main">
          <Card className="league-table-card">
            <CardTitle icon={<Trophy size={15} />}>
              League table <span className="counter-chip">MATCHWEEK 25</span>
            </CardTitle>
            <div className="league-table">
              <div className="table-heading">
                <span>POS</span>
                <span>CLUB</span>
                <span>P</span>
                <span>W</span>
                <span>D</span>
                <span>L</span>
                <span>GD</span>
                <span>PTS</span>
              </div>
              {leagueRows.map((row, i) => (
                <div
                  className={`table-row ${row.club === club.name ? "current-club-row" : ""}`}
                  key={row.club}
                >
                  <span className="position-cell">
                    {String(i + 1).padStart(2, "0")}
                  </span>
                  <span className="table-club">
                    <ClubBadge
                      club={{
                        badgeMark: row.badge,
                        short: row.club,
                        primary:
                          row.club === club.name ? club.primary : "#526b7b",
                        secondary:
                          row.club === club.name ? club.secondary : "#e7e5dc",
                      }}
                      size="sm"
                    />
                    <b>{row.club}</b>
                    {row.club === club.name && <i>YOU</i>}
                  </span>
                  <span>{row.p}</span>
                  <span>{row.w}</span>
                  <span>{row.d}</span>
                  <span>{row.l}</span>
                  <span className={row.gd.startsWith("+") ? "positive-gd" : ""}>
                    {row.gd}
                  </span>
                  <b className="points-cell">{row.pts}</b>
                </div>
              ))}
            </div>
            <div className="table-legend">
              <span>
                <i className="legend-playoffs" /> Play-off places
              </span>
              <span>
                Top 3 promoted <ArrowUpRight size={12} />
              </span>
            </div>
          </Card>
        </div>
        <div className="league-side">
          <Card className="run-in-card">
            <CardTitle icon={<CalendarDays size={15} />}>
              Next fixtures
            </CardTitle>
            {fixtures.map((f, i) => (
              <div className="fixture-list-row" key={f.opponent}>
                <span className="fixture-round">
                  {String(26 + i).padStart(2, "0")}
                </span>
                <span className="fixture-date-small">{f.date}</span>
                <div className="fixture-opponent">
                  <ClubBadge
                    club={{
                      badgeMark: f.badge,
                      short: f.opponent,
                      primary: "#617b8c",
                      secondary: "#eee9df",
                    }}
                    size="sm"
                  />
                  <span>
                    <b>{f.opponent}</b>
                    <small>{f.home ? "HOME" : "AWAY"}</small>
                  </span>
                </div>
                <ArrowRight size={14} />
              </div>
            ))}
          </Card>
          <Card className="season-goals">
            <CardTitle icon={<Target size={15} />}>Season objective</CardTitle>
            <div className="objective-position">
              <span>PLAY-OFF PLACES</span>
              <b>
                {currentPosition}
                <small>th</small>
              </b>
              <span>Current position</span>
            </div>
            <div className="objective-progress">
              <div>
                <span>POINTS TARGET</span>
                <b>{club.points} / 58 pts</b>
              </div>
              <i>
                <em style={{ width: `${(club.points / 58) * 100}%` }} />
              </i>
              <small>12 points to target</small>
            </div>
          </Card>
        </div>
      </div>
    </>
  );
}

function TransfersScreen({
  query,
  setQuery,
  position,
  setPosition,
  onToast,
}: {
  query: string;
  setQuery: (v: string) => void;
  position: string;
  setPosition: (v: string) => void;
  onToast: (text: string) => void;
}) {
  const filtered = useMemo(
    () =>
      transferTargets.filter(
        (p) =>
          `${p.name} ${p.club} ${p.pos}`
            .toLowerCase()
            .includes(query.toLowerCase()) &&
          (position === "All positions" || p.pos === position),
      ),
    [query, position],
  );
  return (
    <>
      <PageHead
        kicker="RECRUITMENT DESK · SUMMER WINDOW"
        title="Find the next difference-maker."
        subtitle="Scout smart. Build for what comes next."
        action={
          <button
            className="btn-primary"
            onClick={() => onToast("New scouting assignment created")}
          >
            <Search size={15} /> New scouting assignment
          </button>
        }
      />
      <div className="transfer-summary">
        <div>
          <span>TRANSFER BUDGET</span>
          <b>£4.25m</b>
          <small>£2.1m available after fees</small>
        </div>
        <div>
          <span>WAGE BUDGET</span>
          <b>
            £24k <small>/ week</small>
          </b>
          <small>Room for one first-team contract</small>
        </div>
        <div>
          <span>SCOUTING NETWORK</span>
          <b>3 reports ready</b>
          <small>2 assignments in progress</small>
        </div>
        <div className="scout-avatar">
          <span>SCOUT NETWORK</span>
          <b>
            86 <small>coverage</small>
          </b>
        </div>
      </div>
      <div className="transfer-search-row">
        <div className="search-input">
          <Search size={16} />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search players, clubs or positions"
          />
          <kbd>⌘ K</kbd>
        </div>
        <select value={position} onChange={(e) => setPosition(e.target.value)}>
          <option>All positions</option>
          <option>GK</option>
          <option>CB</option>
          <option>CM</option>
          <option>LW</option>
        </select>
        <button
          className="btn-outline"
          onClick={() => onToast("Additional filters opened")}
        >
          <Filter size={14} /> More filters
        </button>
      </div>
      <Card className="targets-card">
        <CardTitle icon={<Search size={15} />}>
          Scouting shortlist{" "}
          <span className="counter-chip">{filtered.length} TARGETS</span>
          <button className="text-button">
            SORT: RECOMMENDED <ChevronDown size={12} />
          </button>
        </CardTitle>
        <div className="targets-table">
          <div className="target-head">
            <span>PLAYER</span>
            <span>POSITION</span>
            <span>AGE</span>
            <span>CLUB</span>
            <span>RATING</span>
            <span>VALUE</span>
            <span>CONTRACT</span>
            <span>SCOUT REPORT</span>
            <span />
          </div>
          {filtered.map((target, i) => (
            <div className="target-row" key={target.name}>
              <PlayerAvatar
                player={
                  {
                    ...clubs.rookhaven.squad[i + 2],
                    name: target.name,
                    rating: target.rating,
                  } as Player
                }
                size="sm"
              />
              <div className="target-name">
                <b>{target.name}</b>
                <small>{target.club}</small>
              </div>
              <span className="position-tag">{target.pos}</span>
              <span>{target.age}</span>
              <span>{target.club}</span>
              <b className="rating-chip">{target.rating}</b>
              <span>{target.value}</span>
              <span>{target.contract}</span>
              <span className="scout-rating">
                <i />
                {target.scout}
              </span>
              <button
                className="icon-button mini-icon"
                onClick={() => onToast(`${target.name} added to shortlist`)}
                aria-label={`Shortlist ${target.name}`}
              >
                <CirclePlus size={15} />
              </button>
            </div>
          ))}
        </div>
      </Card>
    </>
  );
}

function ManagementScreen({
  club,
  onToast,
}: {
  club: (typeof clubs)[ClubKey];
  onToast: (text: string) => void;
}) {
  return (
    <>
      <PageHead
        kicker="CLUB OFFICE · 2025/26"
        title="Build something lasting."
        subtitle="The football club is bigger than the 90 minutes."
        action={
          <button
            className="btn-outline"
            onClick={() => onToast("Club profile opened")}
          >
            <Shield size={15} /> Club profile <ArrowRight size={14} />
          </button>
        }
      />
      <div className="management-hero">
        <div className="management-identity">
          <ClubBadge club={club} size="lg" />
          <div>
            <span>
              {club.league} · FOUNDED {club.founded}
            </span>
            <h2>{club.name}</h2>
            <p>
              {club.nickname} · {club.city}
            </p>
          </div>
        </div>
        <div className="management-season">
          <span>SEASON RECORD</span>
          <b>
            {club.record.wins} <i>W</i> · {club.record.draws} <i>D</i> ·{" "}
            {club.record.losses} <i>L</i>
          </b>
          <small>25 games played</small>
        </div>
      </div>
      <div className="management-grid">
        <Card className="finance-card">
          <CardTitle icon={<Coins size={15} />}>
            Club finances{" "}
            <button
              className="text-button"
              onClick={() => onToast("Finance report opened")}
            >
              FULL REPORT <ArrowRight size={12} />
            </button>
          </CardTitle>
          <div className="finance-total">
            <span>AVAILABLE TRANSFER BUDGET</span>
            <b>{club.budget}</b>
            <small>
              <ArrowUpRight size={12} /> £620k since season start
            </small>
          </div>
          <div className="finance-lines">
            <div>
              <span>Wage budget</span>
              <b>{club.wage}</b>
              <div>
                <i style={{ width: "88%" }} />
              </div>
            </div>
            <div>
              <span>Monthly balance</span>
              <b>+£142k</b>
              <div>
                <i className="finance-green" style={{ width: "62%" }} />
              </div>
            </div>
            <div>
              <span>Stadium revenue</span>
              <b>£384k</b>
              <small>Last home match</small>
            </div>
          </div>
        </Card>
        <Card className="board-card">
          <CardTitle icon={<Target size={15} />}>
            Board expectations <span className="counter-chip">ON TRACK</span>
          </CardTitle>
          {club.objectives.map((objective, i) => (
            <div className="board-objective" key={objective}>
              <span className={`objective-check ${i === 0 ? "checked" : ""}`}>
                {i === 0 && <Check size={11} />}
              </span>
              <span>
                <b>{objective}</b>
                <small>
                  {i === 0
                    ? "Current standing supports the objective"
                    : "Season target"}
                </small>
              </span>
              <span className="objective-status">
                {i === 0 ? "GOOD" : "IN PROGRESS"}
              </span>
            </div>
          ))}
        </Card>
        <Card className="stadium-card">
          <div className="stadium-photo" />
          <div className="stadium-copy">
            <CardTitle icon={<MapPin size={15} />}>Your home</CardTitle>
            <h3>{club.stadium}</h3>
            <p>
              {club.city} <i>·</i> Home since 1928
            </p>
            <div className="stadium-metrics">
              <span>
                CAPACITY<b>{club.capacity}</b>
              </span>
              <span>
                AVG ATTENDANCE<b>19,204</b>
              </span>
              <span>
                FACILITIES<b>Very good</b>
              </span>
            </div>
            <button
              className="text-button"
              onClick={() => onToast("Stadium improvement options opened")}
            >
              STADIUM DEVELOPMENT <ArrowRight size={12} />
            </button>
          </div>
        </Card>
        <Card className="reputation-card">
          <CardTitle icon={<Star size={15} />}>Club reputation</CardTitle>
          <div className="reputation-score">
            <b>68</b>
            <span>
              / 100<small>Regional force</small>
            </span>
            <div className="reputation-trend">
              <TrendingUp size={13} /> +3 this year
            </div>
          </div>
          <div className="reputation-track">
            <i style={{ width: "68%" }} />
          </div>
          <div className="reputation-breakdown">
            <span>
              Domestic <b>72</b>
            </span>
            <span>
              Youth development <b>64</b>
            </span>
            <span>
              Supporter base <b>70</b>
            </span>
          </div>
        </Card>
      </div>
    </>
  );
}

export default App;
