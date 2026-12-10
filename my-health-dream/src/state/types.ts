// The shapes of the data the app keeps on the phone.

/** Where someone is with a goal when they set it up. */
export type StageKey = 'prep' | 'reengage' | 'action' | 'maint';

/** What happened with a goal on a given day. */
export type DayStatus = 'done' | 'small' | 'skip' | 'no';

/** One answer to a vision question: a chosen option (index) or own words. */
export type VisionAnswer = { i: number; txt?: string };

export type VisionKey = 'age' | 'where' | 'doing' | 'withw' | 'feel';

export type VisionAnswers = Partial<Record<VisionKey, VisionAnswer>>;

/** Things the person tapped × on, so the painting leaves them out. */
export type VisionDrops = {
  acts?: number[];
  place?: boolean;
  who?: boolean;
  dog?: boolean;
  mood?: boolean;
  age?: boolean;
};

export type About = { name: string; age: string; gender: number | null };

export type Goal = {
  id: string;
  name: string; // short name, e.g. "Sleep"
  action: string; // what exactly they will do
  anchor: string; // when, or after what
  min: string; // hard-day minimum
  why: string;
  conf: number; // 1-10
  stage: StageKey;
  window: number; // index into the "how long" options
  started: string; // YYYY-MM-DD
  color: number; // index into goalColors
  log: Record<string, DayStatus>; // date -> status
};

export type PausedGoal = Goal & { pausedOn: string };
export type CompletedGoal = Goal & { completedOn: string };

export type Moment = {
  id: string;
  goalId: string;
  date: string; // YYYY-MM-DD
  kind: 'photo' | 'video' | 'words';
  uri?: string; // photo or video on the phone
  text: string;
};

export type Gratitude = { text: string; date: string };

/** What the person has shared through the daily questions. */
export type Profile = Record<string, string[]>;

/** A goal being set up (onboarding or editing). */
export type GoalDraft = {
  name: string;
  why?: string;
  stage?: StageKey;
  window?: number;
  action?: string;
  anchor?: string;
  min?: string;
  conf?: number;
};

export type GoalFlow = {
  from: 'onboarding' | 'today' | 'edit';
  editId?: string;
  index: number;
  drafts: GoalDraft[];
};

export type AppData = {
  version: 1;
  onboarded: boolean;
  installedOn: string;
  coachStyle: number | null;
  about: About;
  vision: VisionAnswers;
  visionDrops: VisionDrops;
  visionVariant: number;
  dreams: string[]; // extra wishes from the Wish Jar (Dream #2, #3...)
  jarRound: number; // how many full jars so far
  goals: Goal[];
  paused: PausedGoal[];
  completed: CompletedGoal[];
  pinnedGoalId: string | null;
  moments: Moment[];
  gratitude: Gratitude[];
  profile: Profile;
  dailyAnswers: Record<string, string>; // date -> answer
  dailySkips: number; // how many daily cards were skipped (moves to the next card)
  weekKept: string | null; // week (Monday date) the person said "keep it as is"
  appleHealth: 'ask' | 'on' | 'off';
  voice: 'female' | 'male';
};
