// Tab 2 · Wish Jar: completed goals become paper cranes; journey, gratitude,
// moments, and the list of all goals (active / paused / completed).
import React, { useState } from 'react';
import { Alert, Pressable, Text, useWindowDimensions, View } from 'react-native';
import Svg, { Path } from 'react-native-svg';
import MomentTile from '../../components/MomentTile';
import WishJar from '../../components/WishJar';
import { Button, Card, EmmaSays, Field, Ghost, H1, L2, L3, LinkBtn, Pill, Screen, Tag } from '../../components/ui';
import { t } from '../../i18n';
import { dayKey, friendlyDate, shortDate } from '../../logic/dates';
import { minUsed, monthCount, stageLabel, stageStop, totalKept, weekCount } from '../../logic/goals';
import { low } from '../../logic/text';
import { useApp } from '../../state/store';
import { goalColors, goalSoft, colors, fonts, type } from '../../theme';

const J = t.jar;

export default function WishJarTab() {
  const app = useApp();
  const { data, update, go, setSheet, extra, setExtra, setFlow } = app;
  const { width } = useWindowDimensions();
  const [journeyOpen, setJourneyOpen] = useState(!extra.goalsOpen);
  const goalsOpen = (extra.goalsOpen as boolean | undefined) ?? false;
  const [seg, setSeg] = useState(0);
  const [grat, setGrat] = useState('');
  const [filter, setFilter] = useState<string | null>(null);
  const [allMoments, setAllMoments] = useState(false);

  const today = dayKey();
  const cranes = Math.max(0, Math.min(5, data.completed.length - data.jarRound * 5));
  const full = cranes >= 5;
  const goals = data.goals;
  const tracked = goals.find((g) => g.id === data.pinnedGoalId) || goals[0];
  const others = goals.filter((g) => g !== tracked);
  const moments = data.moments.filter((m) => !filter || m.goalId === filter);
  const shown = allMoments ? moments : moments.slice(0, 4);
  const goalById = (id: string) => [...data.goals, ...data.paused, ...data.completed].find((g) => g.id === id);
  const tileW = Math.floor((width - 48 - 32 - 12) / 2);

  const sundayList = goals.slice(0, 2).map((g) => J.of7(low(g.name), weekCount(g, today)));
  const kept = data.weekKept === weekStartOf(today);

  const editTracked = () => {
    if (!tracked) return;
    setFlow({ from: 'edit', editId: tracked.id, index: 0, drafts: [{ name: tracked.name, action: tracked.action, anchor: tracked.anchor, min: tracked.min, why: tracked.why, conf: tracked.conf, stage: tracked.stage, window: tracked.window }] });
    go('why');
  };
  const pause = () => {
    if (!tracked) return;
    if (goals.length < 2) return Alert.alert(J.oneActive);
    update((d) => ({ ...d, goals: d.goals.filter((g) => g.id !== tracked.id), paused: [{ ...tracked, pausedOn: today }, ...d.paused], pinnedGoalId: null }));
  };
  const complete = () => {
    if (!tracked) return;
    if (goals.length < 2) return Alert.alert(J.oneActive);
    const n = data.completed.length + 1 - data.jarRound * 5;
    update((d) => ({ ...d, goals: d.goals.filter((g) => g.id !== tracked.id), completed: [{ ...tracked, completedOn: today }, ...d.completed], pinnedGoalId: null }));
    setSheet(n >= 5 ? 'wish' : 'crane');
  };

  return (
    <Screen tabs>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
        <H1>{J.title}</H1>
        <LinkBtn label={J.how} onPress={() => setSheet('jarHow')} />
      </View>

      <Card style={{ alignItems: 'center', gap: 8, backgroundColor: '#FBF5EE' }}>
        <WishJar count={cranes} />
        <Text style={{ fontFamily: fonts.body, fontSize: 14, color: colors.mute }}>
          <Text style={{ fontFamily: fonts.title, fontSize: 30, color: colors.clayDark }}>{cranes} </Text>
          {J.count()}
        </Text>
        <View style={{ flexDirection: 'row', gap: 8 }}>
          {[0, 1, 2, 3, 4].map((k) => (
            <View key={k} style={{ width: 10, height: 10, borderRadius: 5, backgroundColor: k < cranes ? colors.clay : 'rgba(62,90,73,0.15)' }} />
          ))}
        </View>
        <L2 center style={{ maxWidth: 290 }}>{full ? J.full : J.notFull(cranes)}</L2>
        {full && <Button label={J.addWish} onPress={() => setSheet('wish')} style={{ alignSelf: 'stretch', marginTop: 6 }} />}
      </Card>

      {/* Journey and gratitude */}
      <Section title={J.journey} hint={J.journeyHint(data.moments.length, data.gratitude.length)} open={journeyOpen} onToggle={() => setJourneyOpen(!journeyOpen)}>
        {data.moments.length > 0 && (
          <Pressable accessibilityRole="button" onPress={() => go('reel')} style={{ flexDirection: 'row', alignItems: 'center', gap: 14, borderRadius: 22, padding: 14, paddingHorizontal: 16, backgroundColor: colors.deep }}>
            <View style={{ width: 46, height: 46, borderRadius: 23, backgroundColor: 'rgba(255,253,247,0.16)', alignItems: 'center', justifyContent: 'center' }}>
              <Svg width={20} height={20} viewBox="0 0 24 24"><Path d="M8 5 L19 12 L8 19 Z" fill={colors.white} /></Svg>
            </View>
            <View>
              <Text style={{ fontFamily: fonts.bold, fontSize: 16.5, color: colors.white }}>{J.watch}</Text>
              <Text style={{ fontFamily: fonts.body, fontSize: 13, color: colors.white, opacity: 0.8 }}>{J.watchSub(data.moments.length, Math.round((data.moments.length + 1) * 3.6))}</Text>
            </View>
          </Pressable>
        )}
        <View style={{ backgroundColor: '#F7F1E8', borderRadius: 18, padding: 14, gap: 8 }}>
          <L2>{J.grateful}</L2>
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <Field small style={{ flex: 1 }} value={grat} onChangeText={setGrat} placeholder={J.gratefulPh} accessibilityLabel={J.grateful} />
            <Button
              small
              label={t.common.add}
              disabled={!grat.trim()}
              style={{ height: 48 }}
              onPress={() => {
                update((d) => ({ ...d, gratitude: [{ text: grat.trim(), date: today }, ...d.gratitude] }));
                setGrat('');
              }}
            />
          </View>
          {data.gratitude.slice(0, 3).map((g, i) => (
            <View key={i} style={{ flexDirection: 'row', justifyContent: 'space-between', gap: 10, paddingTop: 8, borderTopWidth: 1, borderTopColor: 'rgba(35,39,37,0.08)' }}>
              <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 14, color: '#3E4440' }}>{g.text}</Text>
              <Text style={{ fontFamily: fonts.body, fontSize: 12, color: colors.mute }}>{friendlyDate(g.date, today)}</Text>
            </View>
          ))}
        </View>
        <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'baseline', marginTop: 4 }}>
          <Text style={{ fontFamily: fonts.serif, fontSize: 20, color: colors.ink }}>{J.moments}</Text>
          <Text style={type.cap}>{J.privateToYou}</Text>
        </View>
        {data.moments.length === 0 ? (
          <Text style={type.cap}>{J.noMoments}</Text>
        ) : (
          <>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
              <Pill small label={J.all} on={!filter} onPress={() => setFilter(null)} />
              {goals.map((g) => (
                <Pill key={g.id} small label={g.name} on={filter === g.id} onPress={() => setFilter(g.id)} />
              ))}
            </View>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 12 }}>
              {shown.map((m) => {
                const g = goalById(m.goalId);
                return (
                  <View key={m.id} style={{ width: tileW, gap: 5 }}>
                    <Pressable
                      accessibilityRole="button"
                      accessibilityHint={t.moment.tapHint}
                      onPress={() => { setExtra('momentId', m.id); setSheet('momentView'); }}
                    >
                      <MomentTile m={m} w={tileW} h={Math.round(tileW * 0.79)} />
                    </Pressable>
                    {m.kind !== 'words' && !!m.text && <Text style={{ fontFamily: fonts.body, fontSize: 13.5, lineHeight: 18, color: colors.ink }}>{m.text}</Text>}
                    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
                      <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: goalColors[(g?.color ?? 0) % 5] }} />
                      <Text style={{ fontFamily: fonts.body, fontSize: 11.5, color: colors.mute }}>{friendlyDate(m.date, today)} · {g?.name ?? ''}</Text>
                    </View>
                  </View>
                );
              })}
            </View>
            <Text style={type.cap}>{t.moment.tapHint}</Text>
            {moments.length > 4 && <LinkBtn label={allMoments ? J.fewer : J.seeAll(moments.length)} onPress={() => setAllMoments(!allMoments)} />}
          </>
        )}
      </Section>

      {/* All goals */}
      <Section title={J.allGoals} hint={J.goalsHint(goals.length, data.paused.length, data.completed.length)} open={goalsOpen} onToggle={() => setExtra('goalsOpen', !goalsOpen)}>
        <View style={{ flexDirection: 'row', backgroundColor: '#F0ECE5', borderRadius: 14, padding: 3, gap: 2 }}>
          {[goals.length, data.paused.length, data.completed.length].map((n, i) => (
            <Pressable key={i} accessibilityRole="tab" accessibilityState={{ selected: seg === i }} onPress={() => setSeg(i)} style={{ flex: 1, height: 34, borderRadius: 11, alignItems: 'center', justifyContent: 'center', backgroundColor: seg === i ? colors.paper : 'transparent' }}>
              <Text style={{ fontFamily: seg === i ? fonts.bold : fonts.medium, fontSize: 13, color: seg === i ? colors.ink : colors.mute }}>{J.segs[i]} {n}</Text>
            </Pressable>
          ))}
        </View>

        {seg === 0 && (
          <>
            {tracked ? (
              <>
                <L3>{J.trackingNow}{goals.length > 1 ? ' · ' + J.pinned : ''}</L3>
                <Card style={{ gap: 12 }}>
                  <View>
                    <Tag label={tracked.name} bg={goalSoft[tracked.color % 5]} />
                    <Text style={{ fontFamily: fonts.serif, fontSize: 23, lineHeight: 28, color: colors.ink, marginTop: 8, marginBottom: 2 }}>{tracked.action}</Text>
                    <Text style={type.cap}>{J.started(shortDate(tracked.started), low(t.flow.windows[tracked.window] ?? t.flow.windows[2]))}</Text>
                  </View>
                  <StageBar stop={stageStop(tracked.stage)} onPress={() => setSheet('stage')} />
                  {tracked.stage === 'reengage' && (
                    <Text style={{ fontFamily: fonts.body, fontSize: 12.5, color: colors.clayDark }}>↻ {J.restartPart}</Text>
                  )}
                  <View style={{ flexDirection: 'row', gap: 8 }}>
                    <Stat big={`${weekCount(tracked, today)}/7`} label={J.thisWeek} />
                    <Stat big={String(monthCount(tracked, today))} label={J.thisMonth} />
                    <Stat big={`${minUsed(tracked, today)}×`} label={J.minHard} />
                  </View>
                  <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                    <Pill small label={J.edit} onPress={editTracked} />
                    <Pill small label={J.pause} onPress={pause} />
                    <Pill small label={J.markDone} onPress={complete} />
                  </View>
                </Card>
              </>
            ) : (
              <Text style={type.cap}>{J.nothingHere}</Text>
            )}
            {others.length > 0 && <L3>{J.alsoActive}</L3>}
            {others.map((g) => (
              <View key={g.id} style={mini}>
                <View style={{ flexDirection: 'row', justifyContent: 'space-between', gap: 8 }}>
                  <Text style={{ flex: 1, fontFamily: fonts.bold, fontSize: 15, color: colors.ink }}>{g.action}</Text>
                  <LinkBtn label={J.track} onPress={() => update((d) => ({ ...d, pinnedGoalId: g.id }))} style={{ paddingVertical: 0 }} />
                </View>
                <Text style={type.cap}>{g.name} · {stageLabel(g.stage)} · {J.wk(weekCount(g, today))}</Text>
                <View style={{ height: 5, borderRadius: 3, backgroundColor: 'rgba(62,90,73,0.12)', overflow: 'hidden' }}>
                  <View style={{ height: 5, width: `${Math.round((stageStop(g.stage) / 4) * 100)}%`, backgroundColor: goalColors[g.color % 5] }} />
                </View>
              </View>
            ))}
            <View style={{ backgroundColor: '#EEF2EC', borderRadius: 24, padding: 16, paddingHorizontal: 18, gap: 12 }}>
              <Text style={{ fontFamily: fonts.bold, fontSize: 12.5, color: colors.mute }}>{J.sunday}</Text>
              <EmmaSays text={goals.length ? J.sundayLine(sundayList.join(', ')) : J.sundayEmpty} />
              {kept ? (
                <Text style={[type.cap, { color: colors.deep }]}>{J.kept}</Text>
              ) : (
                <View style={{ flexDirection: 'row', gap: 10 }}>
                  <Ghost label={J.keep} onPress={() => update((d) => ({ ...d, weekKept: weekStartOf(today) }))} style={{ flex: 1 }} />
                  <Button small label={J.adjust} onPress={editTracked} style={{ flex: 1 }} />
                </View>
              )}
            </View>
          </>
        )}

        {seg === 1 && (
          <>
            <L3>{J.waiting}</L3>
            {data.paused.length === 0 && <Text style={type.cap}>{J.nothingHere}</Text>}
            {data.paused.map((p) => (
              <View key={p.id} style={mini}>
                <View style={{ flexDirection: 'row', justifyContent: 'space-between', gap: 8 }}>
                  <Text style={{ flex: 1, fontFamily: fonts.bold, fontSize: 15, color: colors.ink }}>{p.action}</Text>
                  <LinkBtn
                    label={J.resume}
                    style={{ paddingVertical: 0 }}
                    onPress={() =>
                      update((d) => {
                        const { pausedOn: _p, ...g } = p;
                        return { ...d, paused: d.paused.filter((x) => x.id !== p.id), goals: [...d.goals, { ...g, stage: 'reengage' }] };
                      })
                    }
                  />
                </View>
                <Text style={type.cap}>{J.pausedNote(shortDate(p.pausedOn), totalKept(p))}</Text>
              </View>
            ))}
          </>
        )}

        {seg === 2 && (
          <>
            <L3>{J.eachCrane}</L3>
            {data.completed.length === 0 && <Text style={type.cap}>{J.nothingHere}</Text>}
            {data.completed.map((c) => (
              <View key={c.id} style={[mini, { backgroundColor: colors.sand, borderColor: 'transparent' }]}>
                <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', gap: 8 }}>
                  <Text style={{ flex: 1, fontFamily: fonts.bold, fontSize: 15, color: colors.ink }}>{c.action}</Text>
                  <View style={{ backgroundColor: colors.paper, borderRadius: 12, paddingHorizontal: 10, paddingVertical: 5 }}>
                    <Text style={{ fontFamily: fonts.bold, fontSize: 12.5, color: '#7E4A35' }}>{J.partOfMe}</Text>
                  </View>
                </View>
                <Text style={type.cap}>{J.completedNote(shortDate(c.completedOn), totalKept(c))}</Text>
              </View>
            ))}
          </>
        )}
        <LinkBtn label={J.share} onPress={() => go('share')} />
      </Section>
    </Screen>
  );
}

const weekStartOf = (k: string) => {
  // Monday of this week
  const [y, m, d] = k.split('-').map(Number);
  const dt = new Date(y, m - 1, d);
  dt.setDate(dt.getDate() - ((dt.getDay() + 6) % 7));
  return dayKey(dt);
};

const mini = { backgroundColor: colors.paper, borderWidth: 1, borderColor: colors.line, borderRadius: 18, padding: 14, paddingHorizontal: 16, gap: 6 };

const Stat = ({ big, label }: { big: string; label: string }) => (
  <View style={{ flex: 1, backgroundColor: colors.sand, borderRadius: 14, padding: 10 }}>
    <Text style={{ fontFamily: fonts.title, fontSize: 21, color: colors.deep }}>{big}</Text>
    <Text style={{ fontFamily: fonts.body, fontSize: 11.5, lineHeight: 15, color: colors.mute, marginTop: 2 }}>{label}</Text>
  </View>
);

/** The five stops of change, with the current one highlighted. Tap to learn more. */
export const StageBar = ({ stop, onPress }: { stop: number; onPress: () => void }) => (
  <Pressable accessibilityRole="button" accessibilityLabel={`Stage: ${t.stops[stop]}. Tap to learn what helps now.`} onPress={onPress} style={{ marginTop: 4 }}>
    <View style={{ position: 'absolute', left: '10%', right: '10%', top: 7, height: 2, backgroundColor: 'rgba(62,90,73,0.16)' }} />
    <View style={{ position: 'absolute', left: '10%', top: 7, height: 2, width: `${(stop / 4) * 80}%`, backgroundColor: colors.sage }} />
    <View style={{ flexDirection: 'row' }}>
      {t.stops.map((l, i) => (
        <View key={l} style={{ flex: 1, alignItems: 'center', gap: 5, paddingHorizontal: 2 }}>
          <View
            style={{
              width: 16, height: 16, borderRadius: 8, borderWidth: 2,
              backgroundColor: i < stop ? colors.sage : i === stop ? colors.clay : colors.paper,
              borderColor: i < stop ? colors.sage : i === stop ? colors.clay : 'rgba(62,90,73,0.28)',
            }}
          />
          <Text style={{ fontFamily: i === stop ? fonts.bold : fonts.body, fontSize: 10.5, lineHeight: 13, textAlign: 'center', color: i === stop ? colors.ink : colors.mute }}>{l}</Text>
        </View>
      ))}
    </View>
  </Pressable>
);

const Section = ({ title, hint, open, onToggle, children }: { title: string; hint: string; open: boolean; onToggle: () => void; children: React.ReactNode }) => (
  <View style={{ backgroundColor: colors.paper, borderWidth: 1, borderColor: colors.line, borderRadius: 22, overflow: 'hidden' }}>
    <Pressable accessibilityRole="button" accessibilityState={{ expanded: open }} onPress={onToggle} style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', gap: 10, paddingVertical: 16, paddingHorizontal: 18 }}>
      <View style={{ flex: 1 }}>
        <Text style={{ fontFamily: fonts.serif, fontSize: 20, color: colors.ink }}>{title}</Text>
        <Text style={[type.cap, { marginTop: 3 }]}>{hint}</Text>
      </View>
      <Text style={{ fontSize: 20, color: colors.mute }}>{open ? '⌃' : '⌄'}</Text>
    </Pressable>
    {open && <View style={{ gap: 14, padding: 16, paddingBottom: 18, borderTopWidth: 1, borderTopColor: colors.line }}>{children}</View>}
  </View>
);
