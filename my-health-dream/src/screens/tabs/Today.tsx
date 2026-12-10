// Tab 1 · Today: the pinned goal, check-in, Emma's reflection, and one daily question.
import React, { useState } from 'react';
import { Alert, Image, Pressable, ScrollView, Text, View } from 'react-native';
import Svg, { Path } from 'react-native-svg';
import Emma from '../../components/Emma';
import { Button, Card, EmmaSays, Field, Ghost, H1, LinkBtn, Pill, Pills, Screen, Tag } from '../../components/ui';
import { t } from '../../i18n';
import { dayKey, daysBetween, weekdayName } from '../../logic/dates';
import { dayNumber, domain, stageLabel } from '../../logic/goals';
import { cap, low } from '../../logic/text';
import { useApp } from '../../state/store';
import { DayStatus } from '../../state/types';
import { colors, fonts, type } from '../../theme';

const T = t.today;

export const Heart = ({ size = 18 }: { size?: number }) => (
  <Svg width={size} height={size} viewBox="0 0 24 24">
    <Path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z" fill={colors.heart} />
  </Svg>
);

export default function Today() {
  const { data, update, go, setSheet, todayGoalId, setTodayGoalId, setGoalText, setGoalFrom, setExtra, resetAll } = useApp();
  const today = dayKey();
  const goals = data.goals;
  const g = goals.find((x) => x.id === todayGoalId) || goals.find((x) => x.id === data.pinnedGoalId) || goals[0];
  const status = g ? g.log[today] : undefined;

  const setStatus = (v: DayStatus | undefined, momentKind?: 'photo' | 'words') => {
    if (!g) return;
    update((d) => ({
      ...d,
      goals: d.goals.map((x) => {
        if (x.id !== g.id) return x;
        const log = { ...x.log };
        if (v) log[today] = v;
        else delete log[today];
        return { ...x, log };
      }),
      // undo also removes today's moment for this goal
      moments: v ? d.moments : d.moments.filter((m) => !(m.goalId === g.id && m.date === today)),
    }));
    if (momentKind) {
      setExtra('momentKind', momentKind);
      setSheet('moment');
    }
  };

  // Emma reflects, never judges
  const value = (data.profile.val || []).slice(-1)[0] || T.valueFallback;
  const strs = (data.profile.str || []).slice(-2);
  const strText = strs.length ? strs.join(' and ').toLowerCase() : T.strengthsFallback;
  let emmaLine = '';
  let pose: 0 | 2 | 3 | 4 = 0;
  if (g && status === 'small') { emmaLine = T.emmaSmall(low(g.min)); pose = 3; }
  if (g && status === 'no') { emmaLine = T.emmaNo(low(value), strText, low(g.min)); pose = 2; }
  if (g && status === 'skip') { emmaLine = T.emmaSkip; pose = 4; }

  const todayMoment = g ? data.moments.find((m) => m.goalId === g.id && m.date === today) : undefined;
  const dom = g ? domain(g.name + ' ' + g.action) : 'gen';
  const healthy = dom === 'move' || dom === 'sleep';

  const startAdd = () => {
    setGoalText('');
    setGoalFrom('today');
    setSheet('add');
  };

  return (
    <Screen tabs>
      <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
        <View>
          <Text style={{ fontFamily: fonts.body, fontSize: 13, color: colors.mute }}>{weekdayName(today)}</Text>
          <H1>{T.title}</H1>
        </View>
        {/* Testing helper: press and hold Emma for 2 seconds to start the app over */}
        <Pressable
          delayLongPress={2000}
          onLongPress={() =>
            Alert.alert(T.resetTitle, T.resetText, [
              { text: t.common.notNow, style: 'cancel' },
              { text: T.resetYes, style: 'destructive', onPress: resetAll },
            ])
          }
          style={{ width: 46, height: 46, borderRadius: 23, backgroundColor: colors.sageLight, overflow: 'hidden', alignItems: 'center' }}
        >
          <Emma size={58} />
        </Pressable>
      </View>

      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 6, paddingRight: 24 }} style={{ marginHorizontal: -24, paddingLeft: 24, flexGrow: 0 }}>
        {goals.map((x) => (
          <Pill key={x.id} small label={x.name} on={g?.id === x.id} onPress={() => setTodayGoalId(x.id)} />
        ))}
        <Pill small dashed label={T.addGoal} onPress={startAdd} />
        {goals.length > 0 && <Pill small label={T.allGoals} onPress={() => { setExtra('goalsOpen', true); go('jar'); }} />}
      </ScrollView>

      {g && healthy && data.appleHealth === 'ask' && (
        <View style={{ backgroundColor: '#FFF5F5', borderWidth: 1, borderColor: 'rgba(229,86,107,0.18)', borderRadius: 20, padding: 14, gap: 12 }}>
          <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
            <View style={{ width: 32, height: 32, borderRadius: 10, backgroundColor: '#FFFFFF', alignItems: 'center', justifyContent: 'center' }}>
              <Heart />
            </View>
            <Text style={[type.l2, { flex: 1, fontSize: 15 }]}>{T.ahAsk}</Text>
          </View>
          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Ghost label={t.common.notNow} onPress={() => update((d) => ({ ...d, appleHealth: 'off' }))} style={{ flex: 1, height: 42 }} />
            <Button small label={T.ahAllow} onPress={() => update((d) => ({ ...d, appleHealth: 'on' }))} style={{ flex: 1, height: 42 }} />
          </View>
        </View>
      )}
      {g && healthy && data.appleHealth === 'on' && (
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 4 }}>
          <Heart size={14} />
          <Text style={[type.cap, { flex: 1 }]}>{T.ahOn}</Text>
        </View>
      )}

      {!g ? (
        <Card style={{ alignItems: 'center', gap: 10 }}>
          <Emma pose={2} size={96} />
          <Text style={[type.h1, { fontSize: 22 }]}>{T.emptyTitle}</Text>
          <Text style={[type.body, { textAlign: 'center' }]}>{T.emptyText}</Text>
          <Button label={T.addGoal.replace('+ ', '')} onPress={startAdd} style={{ alignSelf: 'stretch' }} />
        </Card>
      ) : (
        <Card>
          <Tag label={stageLabel(g.stage) + T.dayN(dayNumber(g, today))} />
          <Text style={{ fontFamily: fonts.serif, fontSize: 24, lineHeight: 29, color: colors.ink, marginTop: 10, marginBottom: 6 }}>{g.action}</Text>
          <View style={{ gap: 4, marginBottom: 16 }}>
            <Meta k={T.when} v={cap(g.anchor)} />
            <Meta k={T.hardDay} v={cap(g.min)} />
          </View>
          {(!status || status === 'no') && (
            <View style={{ gap: 10 }}>
              <Button label={T.done} onPress={() => setStatus('done', 'photo')} />
              <Ghost label={T.notYet} onPress={() => setStatus('no')} />
            </View>
          )}
          {(status === 'done' || status === 'small') && (
            <View>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
                <View style={{ width: 34, height: 34, borderRadius: 17, backgroundColor: colors.sage, alignItems: 'center', justifyContent: 'center' }}>
                  <Svg width={18} height={18} viewBox="0 0 18 18">
                    <Path d="M3 9.5 L7.5 14 L15 4.5" stroke={colors.white} strokeWidth={2.6} fill="none" strokeLinecap="round" strokeLinejoin="round" />
                  </Svg>
                </View>
                <Text style={{ flex: 1, fontFamily: fonts.bold, color: colors.deep, fontSize: 15 }}>{status === 'small' ? T.doneSmall : T.doneToday}</Text>
                <LinkBtn label={t.common.undo} onPress={() => setStatus(undefined)} />
              </View>
              {todayMoment ? (
                <Pressable
                  accessibilityRole="button"
                  onPress={() => { setExtra('momentId', todayMoment.id); setSheet('momentView'); }}
                  style={{ flexDirection: 'row', alignItems: 'center', gap: 10, marginTop: 12, paddingTop: 12, borderTopWidth: 1, borderTopColor: colors.line }}
                >
                  {todayMoment.uri && todayMoment.kind === 'photo' ? <Image source={{ uri: todayMoment.uri }} style={{ width: 44, height: 44, borderRadius: 10 }} /> : null}
                  <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 13.5, color: colors.deep }}>{T.saved(todayMoment.text)}</Text>
                </Pressable>
              ) : (
                <LinkBtn label={T.addMoment} onPress={() => { setExtra('momentKind', 'photo'); setSheet('moment'); }} style={{ alignSelf: 'flex-start', paddingTop: 10 }} />
              )}
            </View>
          )}
          {status === 'skip' && (
            <View style={{ flexDirection: 'row', alignItems: 'center' }}>
              <Text style={{ flex: 1, fontFamily: fonts.bold, color: colors.mute }}>{T.notToday}</Text>
              <LinkBtn label={t.common.undo} onPress={() => setStatus(undefined)} />
            </View>
          )}
        </Card>
      )}

      {!!emmaLine && (
        <>
          <EmmaSays pose={pose} text={emmaLine} />
          {status === 'no' && (
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <Ghost label={T.notToday} onPress={() => setStatus('skip')} style={{ flex: 1 }} />
              <Button small label={T.doMin} onPress={() => setStatus('small', 'words')} style={{ flex: 1 }} />
            </View>
          )}
        </>
      )}

      <DailyQuestion goalAction={g?.action} />
    </Screen>
  );
}

const Meta = ({ k, v }: { k: string; v: string }) => (
  <View style={{ flexDirection: 'row', gap: 8 }}>
    <Text style={{ width: 74, fontFamily: fonts.bold, fontSize: 12, color: colors.mute, paddingTop: 1 }}>{k}</Text>
    <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 13.5, color: '#3E4440' }}>{v}</Text>
  </View>
);

/** One small question a day. Answers grow "My Inner Resources" on My Path. */
function DailyQuestion({ goalAction }: { goalAction?: string }) {
  const { data, update } = useApp();
  const today = dayKey();
  const [own, setOwn] = useState(false);
  const [ownText, setOwnText] = useState('');
  const cards = t.dailyCards;
  const idx = (Math.max(0, daysBetween(data.installedOn, today)) + data.dailySkips) % cards.length;
  const dq = cards[idx];
  const q = dq.q.replace('{goal}', goalAction || 'this');
  const answer = data.dailyAnswers[today];

  const answerQ = (o: string) => {
    setOwn(false);
    setOwnText('');
    update((d) => {
      const list = d.profile[dq.k] || [];
      return {
        ...d,
        dailyAnswers: { ...d.dailyAnswers, [today]: o },
        profile: { ...d.profile, [dq.k]: list.includes(o) ? list : [...list, o] },
      };
    });
  };

  return (
    <View style={{ backgroundColor: colors.sand, borderRadius: 22, padding: 16, paddingHorizontal: 18, gap: 12 }}>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
        <Text style={{ fontFamily: fonts.bold, fontSize: 12.5, color: colors.mute }}>{T.oneQuestion(dq.th)}</Text>
        {!answer && (
          <Pressable accessibilityRole="button" hitSlop={8} onPress={() => update((d) => ({ ...d, dailySkips: d.dailySkips + 1 }))}>
            <Text style={{ fontFamily: fonts.body, fontSize: 13, color: colors.mute, textDecorationLine: 'underline' }}>{T.skip}</Text>
          </Pressable>
        )}
      </View>
      <Text style={{ fontFamily: fonts.bold, fontSize: 16.5, lineHeight: 22, color: colors.ink }}>{q}</Text>
      {answer ? (
        <Text style={[type.cap, { color: colors.deep }]}>{T.inProfile(answer)}</Text>
      ) : (
        <>
          <Pills>
            {dq.o.map((o) => (
              <Pill key={o} small label={o} onPress={() => answerQ(o)} />
            ))}
            <Pill small dashed label={T.ownWords} on={own} onPress={() => setOwn(true)} />
          </Pills>
          {own && (
            <View style={{ flexDirection: 'row', gap: 8 }}>
              <Field small autoFocus style={{ flex: 1 }} value={ownText} onChangeText={setOwnText} placeholder={T.yourWords} accessibilityLabel={T.yourWords} />
              <Button small label={t.common.save} disabled={!ownText.trim()} onPress={() => answerQ(ownText.trim())} style={{ height: 48 }} />
            </View>
          )}
        </>
      )}
    </View>
  );
}
