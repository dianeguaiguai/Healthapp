// The app's memory.
// - `data` is saved on the phone (AsyncStorage) every time it changes.
//   No accounts, no server: everything stays on this phone.
// - `screen`, `sheet`, `flow` are just "where am I right now" and are not saved.
import AsyncStorage from '@react-native-async-storage/async-storage';
import React, { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from 'react';
import { dayKey } from '../logic/dates';
import { Heard } from '../logic/goals';
import { AppData, GoalFlow } from './types';

const KEY = 'my-health-dream/v1';

export const emptyData = (): AppData => ({
  version: 1,
  onboarded: false,
  installedOn: dayKey(),
  coachStyle: null,
  about: { name: '', age: '', gender: null },
  vision: {},
  visionDrops: {},
  visionVariant: 0,
  dreams: [],
  jarRound: 0,
  goals: [],
  paused: [],
  completed: [],
  pinnedGoalId: null,
  moments: [],
  gratitude: [],
  profile: { str: [], val: [], why: [] },
  dailyAnswers: {},
  dailySkips: 0,
  weekKept: null,
  appleHealth: 'ask',
  voice: 'female',
});

export type Screen =
  | 'meet' | 'about' | 'guide' | 'questions' | 'vision' | 'bridge'
  | 'goalInput' | 'reflect' | 'why' | 'stage' | 'plan' | 'conf' | 'card'
  | 'today' | 'jar' | 'path' | 'reel' | 'share';

export type Sheet = null | 'add' | 'moment' | 'stage' | 'wish' | 'jarHow' | 'crane' | 'momentView';

type Ctx = {
  data: AppData;
  update: (fn: (d: AppData) => AppData) => void;
  screen: Screen;
  go: (s: Screen) => void;
  sheet: Sheet;
  setSheet: (s: Sheet) => void;
  // shared "in progress" state between screens
  flow: GoalFlow | null;
  setFlow: (f: GoalFlow | null) => void;
  goalText: string;
  setGoalText: (s: string) => void;
  goalFrom: 'onboarding' | 'today';
  setGoalFrom: (s: 'onboarding' | 'today') => void;
  heard: Heard | null;
  setHeard: (h: Heard | null) => void;
  todayGoalId: string | null;
  setTodayGoalId: (id: string | null) => void;
  extra: Record<string, unknown>; // small one-off values for screens
  setExtra: (k: string, v: unknown) => void;
  resetAll: () => void;
};

const AppContext = createContext<Ctx | null>(null);

export function AppProvider({ children }: { children: React.ReactNode }) {
  const [data, setData] = useState<AppData | null>(null);
  const [screen, setScreen] = useState<Screen>('meet');
  const [sheet, setSheet] = useState<Sheet>(null);
  const [flow, setFlow] = useState<GoalFlow | null>(null);
  const [goalText, setGoalText] = useState('');
  const [goalFrom, setGoalFrom] = useState<'onboarding' | 'today'>('onboarding');
  const [heard, setHeard] = useState<Heard | null>(null);
  const [todayGoalId, setTodayGoalId] = useState<string | null>(null);
  const [extra, setExtraState] = useState<Record<string, unknown>>({});
  const loaded = useRef(false);

  // Load once when the app opens
  useEffect(() => {
    AsyncStorage.getItem(KEY)
      .then((raw) => {
        const saved = raw ? (JSON.parse(raw) as AppData) : null;
        const d = saved ? { ...emptyData(), ...saved } : emptyData();
        setData(d);
        setScreen(d.onboarded ? 'today' : 'meet');
      })
      .catch(() => setData(emptyData()))
      .finally(() => {
        loaded.current = true;
      });
  }, []);

  // Save whenever data changes
  useEffect(() => {
    if (data && loaded.current) AsyncStorage.setItem(KEY, JSON.stringify(data)).catch(() => {});
  }, [data]);

  const update = useCallback((fn: (d: AppData) => AppData) => setData((d) => (d ? fn(d) : d)), []);
  const go = useCallback((s: Screen) => {
    setSheet(null);
    setScreen(s);
  }, []);
  const setExtra = useCallback((k: string, v: unknown) => setExtraState((e) => ({ ...e, [k]: v })), []);
  const resetAll = useCallback(() => {
    const d = emptyData();
    setData(d);
    setFlow(null);
    setHeard(null);
    setGoalText('');
    setScreen('meet');
  }, []);

  const value = useMemo<Ctx | null>(
    () =>
      data
        ? {
            data, update, screen, go, sheet, setSheet, flow, setFlow, goalText, setGoalText, goalFrom, setGoalFrom,
            heard, setHeard, todayGoalId, setTodayGoalId, extra, setExtra, resetAll,
          }
        : null,
    [data, update, screen, go, sheet, flow, goalText, goalFrom, heard, todayGoalId, extra, setExtra, resetAll],
  );

  if (!value) return null; // still loading from the phone
  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}

export const useApp = () => {
  const c = useContext(AppContext);
  if (!c) throw new Error('useApp must be inside AppProvider');
  return c;
};
