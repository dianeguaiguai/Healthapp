// A plain-text summary the person can send to their human coach or practitioner.
// Uses the phone's normal share sheet. Photos are never included.
import React from 'react';
import { Share, Text, View } from 'react-native';
import { Back, Button, Cap, Card, H1, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { dayKey } from '../../logic/dates';
import { minUsed, monthCount, stageLabel, weekCount } from '../../logic/goals';
import { low } from '../../logic/text';
import { buildVision } from '../../logic/vision';
import { useApp } from '../../state/store';
import { colors, fonts } from '../../theme';

const S = t.share;

export default function ShareSummary() {
  const { data, go, setExtra } = useApp();
  const today = dayKey();
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);
  const lines = data.goals.map((g) => {
    const m = minUsed(g, today);
    return S.goalLine(g.action, low(g.anchor), stageLabel(g.stage), weekCount(g, today), m === 1 ? S.once : S.times(m));
  });
  const month = data.goals.reduce((a, g) => a + monthCount(g, today), 0);
  const res = [...(data.profile.str || []), ...(data.profile.val || []), ...(data.profile.why || [])].join(', ') || S.none;

  const share = () => {
    const text = [
      `${t.appName}`,
      `${S.vision}: ${V.manifesto}`,
      `${S.goals}:`,
      ...lines.map((l) => `• ${l}`),
      `${S.month}: ${S.monthVal(month)}`,
      `${S.resources}: ${res}`,
      '',
      S.patterns,
    ].join('\n');
    Share.share({ message: text }).catch(() => {});
  };

  return (
    <Screen footer={<Button label={S.btn} onPress={share} />}>
      <Back onPress={() => { setExtra('goalsOpen', true); go('jar'); }} />
      <H1>{S.title}</H1>
      <Cap>{S.intro}</Cap>
      <Card style={{ gap: 12, padding: 18 }}>
        <Row k={S.vision} v={V.manifesto} />
        <Row k={S.goals} v={lines.join('\n')} />
        <Row k={S.month} v={S.monthVal(month)} />
        <Row k={S.resources} v={res} last />
      </Card>
      <Cap>{S.patterns}</Cap>
    </Screen>
  );
}

const Row = ({ k, v, last }: { k: string; v: string; last?: boolean }) => (
  <View style={{ flexDirection: 'row', gap: 10, paddingBottom: last ? 0 : 12, borderBottomWidth: last ? 0 : 1, borderBottomColor: colors.line }}>
    <Text style={{ width: 92, fontFamily: fonts.body, fontSize: 13, color: colors.mute }}>{k}</Text>
    <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 14.5, lineHeight: 20, color: colors.ink }}>{v}</Text>
  </View>
);
