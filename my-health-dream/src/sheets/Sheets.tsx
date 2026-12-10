// Bottom sheets that slide up over a tab: add a goal, add a moment,
// stage info, Wish Jar help, new crane, new wish.
import React, { useEffect, useRef, useState } from 'react';
import { Alert, Animated, BackHandler, Easing, Image, KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Svg, { Path } from 'react-native-svg';
import { Crane } from '../components/WishJar';
import { Button, Cap, EmmaSays, Field, LinkBtn, Pill, Tag } from '../components/ui';
import { t } from '../i18n';
import { dayKey, newId } from '../logic/dates';
import { stageStop } from '../logic/goals';
import { deleteMediaFile, pickMedia } from '../logic/media';
import MomentTile from '../components/MomentTile';
import { friendlyDate } from '../logic/dates';
import { tidyWish } from '../logic/vision';
import { Sheet, useApp } from '../state/store';
import { colors, fonts, type } from '../theme';
import { G } from 'react-native-svg';

const Title = ({ children, center }: { children: string; center?: boolean }) => (
  <Text style={{ fontFamily: fonts.serif, fontSize: 22, color: colors.ink, textAlign: center ? 'center' : 'left' }}>{children}</Text>
);
const P = ({ children, mute }: { children: string; mute?: boolean }) => (
  <Text style={[type.body, { fontSize: 15, lineHeight: 22 }, mute && { color: colors.mute, fontSize: 14 }]}>{children}</Text>
);

// The panel is drawn inside the app (not as a native pop-up "Modal"), because
// on iPhone a native pop-up blocks the camera and photo picker from opening.
export default function Sheets() {
  const { sheet, setSheet } = useApp();
  const ins = useSafeAreaInsets();
  const close = () => setSheet(null);
  const slide = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    if (!sheet) return;
    slide.setValue(0);
    Animated.timing(slide, { toValue: 1, duration: 260, easing: Easing.out(Easing.cubic), useNativeDriver: true }).start();
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      setSheet(null);
      return true;
    });
    return () => sub.remove();
  }, [sheet, slide, setSheet]);

  if (!sheet) return null;
  const translateY = slide.interpolate({ inputRange: [0, 1], outputRange: [500, 0] });
  return (
    <KeyboardAvoidingView style={StyleSheet.absoluteFill} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: colors.scrim, opacity: slide }]}>
        <Pressable accessibilityLabel={t.common.notNow} style={{ flex: 1 }} onPress={close} />
      </Animated.View>
      <View style={{ flex: 1 }} pointerEvents="box-none" />
      <Animated.View style={{ backgroundColor: colors.cream, borderTopLeftRadius: 28, borderTopRightRadius: 28, maxHeight: '88%', transform: [{ translateY }] }}>
        <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: 26, paddingTop: 14, paddingBottom: ins.bottom + 26, gap: 16 }}>
          <View style={{ width: 40, height: 5, borderRadius: 3, backgroundColor: 'rgba(62,90,73,0.25)', alignSelf: 'center' }} />
          <Body which={sheet} close={close} />
        </ScrollView>
      </Animated.View>
    </KeyboardAvoidingView>
  );
}

function Body({ which, close }: { which: NonNullable<Sheet>; close: () => void }) {
  switch (which) {
    case 'add':
      return <AddGoal />;
    case 'moment':
      return <AddMoment close={close} />;
    case 'stage':
      return <StageInfo close={close} />;
    case 'jarHow':
      return (
        <>
          <Title>{t.jarHow.title}</Title>
          <P>{t.jarHow.p1}</P>
          <P>{t.jarHow.p2}</P>
          <P mute>{t.jarHow.p3}</P>
          <Button label={t.common.gotIt} onPress={close} />
        </>
      );
    case 'crane':
      return <NewCrane close={close} />;
    case 'wish':
      return <NewWish close={close} />;
    case 'momentView':
      return <MomentView close={close} />;
  }
}

function AddGoal() {
  const { goalText, setGoalText, setGoalFrom, setHeard, go } = useApp();
  return (
    <>
      <Title>{t.addGoal.title}</Title>
      <P mute>{t.addGoal.text}</P>
      <Field autoFocus value={goalText} onChangeText={setGoalText} placeholder={t.common.inYourOwnWords} accessibilityLabel={t.addGoal.title} />
      <Button
        label={t.addGoal.go}
        disabled={!goalText.trim()}
        onPress={() => {
          setGoalFrom('today');
          setHeard(null);
          go('reflect');
        }}
      />
    </>
  );
}

const ICONS = [
  'M4 8h3l2-2.5h6L17 8h3v11H4zM12 11a3 3 0 1 0 0 6a3 3 0 0 0 0-6z',
  'M3 7h12v10H3zM15 10l6-3v10l-6-3',
  'M5 6h14M5 11h14M5 16h9',
];

function AddMoment({ close }: { close: () => void }) {
  const { data, update, todayGoalId, extra } = useApp();
  const initial = extra.momentKind === 'words' ? 2 : 0;
  const [type_, setType] = useState(initial);
  const [text, setText] = useState('');
  const [media, setMedia] = useState<{ uri: string; kind: 'photo' | 'video' } | null>(null);
  const [id] = useState(newId);
  const goal = data.goals.find((g) => g.id === todayGoalId) || data.goals.find((g) => g.id === data.pinnedGoalId) || data.goals[0];
  const M = t.moment;
  const words = type_ === 2;
  const canSave = words ? !!text.trim() : !!media || !!text.trim();

  const pick = async (source: 'library' | 'camera') => {
    try {
      const r = await pickMedia(type_ === 1 ? 'video' : 'photo', source, id);
      if (r === 'denied') Alert.alert(M.noAccess);
      else if (r) setMedia(r);
    } catch {
      Alert.alert(source === 'camera' ? M.noCamera : M.noAccess);
    }
  };
  const save = () => {
    if (!goal || !canSave) return;
    const today = dayKey();
    const kind = words || !media ? 'words' : media.kind;
    update((d) => ({
      ...d,
      moments: [
        { id, goalId: goal.id, date: today, kind, uri: kind === 'words' ? undefined : media?.uri, text: text.trim() },
        ...d.moments.filter((m) => !(m.goalId === goal.id && m.date === today)),
      ],
    }));
    close();
  };

  return (
    <>
      <Title>{M.title}</Title>
      <EmmaSays pose={3} text={M.emma} />
      <View style={{ flexDirection: 'row', gap: 8 }}>
        {M.types.map((label, i) => (
          <Pressable
            key={label}
            accessibilityRole="radio"
            accessibilityState={{ checked: type_ === i }}
            onPress={() => { setType(i); setMedia(null); }}
            style={{ flex: 1, alignItems: 'center', gap: 4, paddingVertical: 10, borderRadius: 16, borderWidth: type_ === i ? 2 : 1, borderColor: type_ === i ? colors.sage : colors.line, backgroundColor: type_ === i ? '#F2F6F1' : colors.paper }}
          >
            <Svg width={22} height={22} viewBox="0 0 24 24">
              <Path d={ICONS[i]} stroke={colors.ink} strokeWidth={1.7} fill="none" strokeLinecap="round" strokeLinejoin="round" />
            </Svg>
            <Text style={{ fontFamily: type_ === i ? fonts.bold : fonts.medium, fontSize: 13.5, color: colors.ink }}>{label}</Text>
          </Pressable>
        ))}
      </View>
      {!words &&
        (media ? (
          <View style={{ flexDirection: 'row', gap: 12, alignItems: 'center' }}>
            {media.kind === 'photo' ? (
              <Image source={{ uri: media.uri }} style={{ width: 96, height: 96, borderRadius: 14 }} />
            ) : (
              <View style={{ width: 96, height: 96, borderRadius: 14, backgroundColor: '#3E4766', alignItems: 'center', justifyContent: 'center' }}>
                <Text style={{ color: '#FFFDF9', fontSize: 22 }}>▶</Text>
              </View>
            )}
            <View>
              <Cap>{type_ === 1 ? M.videoNote : M.photoNote}</Cap>
              <LinkBtn label={M.retake} onPress={() => setMedia(null)} style={{ alignSelf: 'flex-start' }} />
            </View>
          </View>
        ) : (
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <Pill small label={M.pick} onPress={() => pick('library')} />
            <Pill small label={M.camera} onPress={() => pick('camera')} />
          </View>
        ))}
      <Field value={text} onChangeText={setText} placeholder={words ? M.phWords : M.phPic} accessibilityLabel={M.phWords} />
      <Cap>{M.private}</Cap>
      <Button label={M.save} disabled={!canSave} onPress={save} />
      <LinkBtn label={t.common.notNow} onPress={close} />
    </>
  );
}

function MomentView({ close }: { close: () => void }) {
  const { data, update, extra } = useApp();
  const [asking, setAsking] = useState(false);
  const m = data.moments.find((x) => x.id === extra.momentId);
  if (!m) return null;
  const g = [...data.goals, ...data.paused, ...data.completed].find((x) => x.id === m.goalId);
  const M = t.moment;
  const remove = () => {
    deleteMediaFile(m.uri);
    update((d) => ({ ...d, moments: d.moments.filter((x) => x.id !== m.id) }));
    close();
  };
  return (
    <>
      <Title>{M.viewTitle}</Title>
      <View style={{ alignItems: 'center' }}>
        <MomentTile m={m} w={300} h={m.kind === 'words' ? 200 : 300} r={18} big={m.kind !== 'photo'} />
      </View>
      {m.kind !== 'words' && !!m.text && <P>{m.text}</P>}
      <Cap>{friendlyDate(m.date)}{g ? ' · ' + g.name : ''}</Cap>
      {asking ? (
        <View style={{ gap: 10, backgroundColor: '#FFF5F5', borderRadius: 18, padding: 14 }}>
          <P>{M.delAsk}</P>
          <Button label={M.delYes} onPress={remove} style={{ backgroundColor: '#B5483C' }} />
          <LinkBtn label={M.keep} onPress={() => setAsking(false)} />
        </View>
      ) : (
        <>
          <Button label={t.common.gotIt} onPress={close} />
          <LinkBtn label={M.del} onPress={() => setAsking(true)} color="#B5483C" />
        </>
      )}
    </>
  );
}

function StageInfo({ close }: { close: () => void }) {
  const { data } = useApp();
  const g = data.goals.find((x) => x.id === data.pinnedGoalId) || data.goals[0];
  if (!g) return null;
  const stop = stageStop(g.stage);
  const si = t.stageInfo[stop];
  return (
    <>
      <Tag label={t.stageSheet.stopOf(g.name, stop + 1)} />
      <Title>{si.t}</Title>
      <P>{si.d}</P>
      <View style={{ gap: 6 }}>
        <Text style={{ fontFamily: fonts.bold, fontSize: 12.5, color: colors.mute }}>{t.stageSheet.helps}</Text>
        {si.h.map((h) => (
          <Text key={h} style={[type.body, { fontSize: 15 }]}>• {h}</Text>
        ))}
      </View>
      <P mute>{t.stageSheet.note}</P>
      <Button label={t.common.gotIt} onPress={close} />
    </>
  );
}

function NewCrane({ close }: { close: () => void }) {
  const { data } = useApp();
  const n = Math.max(0, Math.min(5, data.completed.length - data.jarRound * 5));
  return (
    <>
      <View style={{ alignItems: 'center' }}>
        <Svg width={120} height={70} viewBox="-40 -30 80 50">
          <G transform="scale(1.4)">
            <Crane b="#E9A58C" w="#F7D2C2" />
          </G>
        </Svg>
      </View>
      <Title center>{t.crane.title}</Title>
      <P>{t.crane.msg(n)}</P>
      <Button label={t.crane.see} onPress={close} />
    </>
  );
}

function NewWish({ close }: { close: () => void }) {
  const { update, go } = useApp();
  const [text, setText] = useState('');
  const W = t.wish;
  const save = () => {
    const s = tidyWish(text);
    if (!s) return;
    update((d) => ({ ...d, dreams: [...d.dreams, s], jarRound: d.jarRound + 1 }));
    close();
    go('path');
  };
  return (
    <>
      <View style={{ alignItems: 'center' }}>
        <Svg width={150} height={80} viewBox="-50 -34 100 56">
          <G transform="scale(1.5) rotate(-6)">
            <Crane b="#E9A58C" w="#F7D2C2" />
          </G>
        </Svg>
      </View>
      <Title center>{W.title}</Title>
      <EmmaSays pose={3} text={W.emma} />
      <Field value={text} onChangeText={setText} placeholder={W.ph} accessibilityLabel={W.ph} />
      <View style={{ gap: 8, alignItems: 'flex-start' }}>
        {W.ideas.map((x) => (
          <Pill key={x} small label={x} onPress={() => setText(x)} />
        ))}
      </View>
      <Cap>{W.note}</Cap>
      <Button label={W.save} disabled={!text.trim()} onPress={save} />
    </>
  );
}
