// ⑤ What would you like to work on? Then Emma reflects and confirms.
import React, { useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import Emma from '../../components/Emma';
import { Back, Block, Bubble, Button, EmmaSays, Field, Ghost, H1, L2, L3, Pill, Progress, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { analyse, domain, Heard, mergeHeard, reflectLine } from '../../logic/goals';
import { cap, low } from '../../logic/text';
import { useApp } from '../../state/store';
import { colors, fonts } from '../../theme';

export function GoalInput() {
  const { go, goalText, setGoalText, goalFrom, setHeard } = useApp();
  const [pillar, setPillar] = useState(-1);
  const ok = !!goalText.trim();
  return (
    <Screen footer={<Button label={t.common.continue} disabled={!ok} onPress={() => { setHeard(null); go('reflect'); }} />} tabs={false}>
      {goalFrom === 'onboarding' ? <Progress step={4} of={5} /> : null}
      <Back onPress={() => go(goalFrom === 'today' ? 'today' : 'bridge')} />
      <H1>{t.goalInput.title}</H1>
      <EmmaSays text={t.goalInput.emma} />
      <Field value={goalText} onChangeText={setGoalText} placeholder={t.common.inYourOwnWords} accessibilityLabel={t.goalInput.title} />
      <Block>
        <L2 style={{ fontFamily: fonts.bold }}>{t.goalInput.start}</L2>
        <L3 style={{ marginTop: -6 }}>{t.goalInput.startSub}</L3>
        <View style={{ gap: 8 }}>
          {t.pillars.map((p, i) => {
            const open = pillar === i;
            return (
              <View key={p.name} style={{ borderWidth: 1, borderColor: open ? 'rgba(62,90,73,0.35)' : colors.line, borderRadius: 16, backgroundColor: open ? '#F6F8F4' : colors.paper }}>
                <Pressable accessibilityRole="button" accessibilityState={{ expanded: open }} onPress={() => setPillar(open ? -1 : i)} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingVertical: 11, paddingLeft: 14, paddingRight: 12 }}>
                  <View style={{ width: 10, height: 10, borderRadius: 5, backgroundColor: p.c }} />
                  <View style={{ flex: 1 }}>
                    <Text style={{ fontFamily: fonts.bold, fontSize: 15.5, color: colors.ink }}>{p.name}</Text>
                    <Text style={{ fontFamily: fonts.body, fontSize: 12.5, color: colors.mute, lineHeight: 17 }}>{p.hint}</Text>
                  </View>
                  <Text style={{ color: colors.mute, fontSize: 18 }}>{open ? '⌃' : '⌄'}</Text>
                </Pressable>
                {open && (
                  <View style={{ alignItems: 'flex-start', gap: 6, paddingLeft: 36, paddingRight: 12, paddingBottom: 12 }}>
                    {p.ex.map((x) => (
                      <Pill key={x} small label={x} onPress={() => setGoalText(x)} />
                    ))}
                  </View>
                )}
              </View>
            );
          })}
        </View>
      </Block>
      <Block soft>
        <L3>{t.goalInput.tryTitle}</L3>
        <Pill small dashed label={`“${t.goalInput.tryExample}”`} onPress={() => setGoalText(t.goalInput.tryExample)} style={{ alignSelf: 'flex-start' }} />
      </Block>
    </Screen>
  );
}

export function Reflect() {
  const { go, goalText, goalFrom, heard, setHeard, setFlow } = useApp();
  const [editing, setEditing] = useState<string[] | null>(null);
  const h: Heard = heard ?? analyse(goalText);
  const many = h.names.length > 1;
  const R = t.reflect;

  const yes = () => {
    setFlow({
      from: goalFrom,
      index: 0,
      drafts: h.names.map((name, i) => ({ name, why: h.whys[i] || undefined })),
    });
    go('why');
  };
  const other = () => {
    if (many) setHeard(mergeHeard(h));
    else {
      const parts = h.names[0].split(/\s+(?:and|then)\s+/i);
      setEditing(parts.length > 1 ? parts.map(cap) : [h.names[0], '']);
    }
  };
  const use = () => {
    const names = (editing || []).map((x) => x.trim()).filter(Boolean).map(cap);
    if (!names.length) return;
    setEditing(null);
    setHeard({ names, whys: names.map(() => ''), raw: goalText, confirmed: true });
  };

  return (
    <Screen
      footer={
        editing ? (
          <Button label={R.use} disabled={!editing.some((x) => x.trim())} onPress={use} />
        ) : (
          <>
            <Button label={many ? R.yesMany(R.numbers[h.names.length - 1]) : R.yes} onPress={yes} />
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <Ghost label={many ? R.itsOne : R.itsTwo} onPress={other} style={{ flex: 1 }} />
              <Ghost label={R.rewrite} onPress={() => go('goalInput')} style={{ flex: 1 }} />
            </View>
          </>
        )
      }
    >
      {goalFrom === 'onboarding' ? <Progress step={4} of={5} /> : null}
      <Back onPress={() => go('goalInput')} />
      <View style={{ alignItems: 'center', gap: 10 }}>
        <Emma pose={0} size={104} />
        <H1 center>{editing ? R.editTitle : R.title}</H1>
      </View>
      <Bubble center text={editing ? R.editLine : reflectLine(h)} />
      {editing ? (
        <View style={{ gap: 10 }}>
          {editing.map((v, i) => (
            <View key={i} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <Num n={i + 1} />
              <Field
                style={{ flex: 1 }}
                value={v}
                onChangeText={(x) => setEditing(editing.map((y, j) => (j === i ? x : y)))}
                placeholder={i === 0 ? R.first : R.another}
                accessibilityLabel={R.goalN(i + 1)}
              />
            </View>
          ))}
          {editing.length < 4 && <Pill small dashed label={R.addAnother} onPress={() => setEditing([...editing, ''])} style={{ alignSelf: 'flex-start' }} />}
        </View>
      ) : (
        <View style={{ gap: 10 }}>
          {h.names.map((name, i) => (
            <View key={i} style={{ flexDirection: 'row', alignItems: 'center', gap: 12, backgroundColor: colors.paper, borderWidth: 1, borderColor: colors.line, borderRadius: 18, padding: 14 }}>
              <Num n={i + 1} />
              <View style={{ flex: 1 }}>
                <Text style={{ fontFamily: fonts.bold, fontSize: 16.5, color: colors.ink }}>{name}</Text>
                <Text style={{ fontFamily: fonts.body, fontSize: 13, color: colors.mute, marginTop: 2 }}>
                  {h.whys[i] ? R.whyPrefix + low(h.whys[i]) : many ? t.domainNames[domain(name)] : R.oneGoal}
                </Text>
              </View>
            </View>
          ))}
        </View>
      )}
    </Screen>
  );
}

export const Num = ({ n }: { n: number }) => (
  <View style={{ width: 28, height: 28, borderRadius: 14, backgroundColor: colors.sageLight, alignItems: 'center', justifyContent: 'center' }}>
    <Text style={{ fontFamily: fonts.bold, fontSize: 14, color: colors.deep }}>{n}</Text>
  </View>
);
