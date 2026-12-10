// Tab 3 · My Path: the health vision (and later dreams), inner resources,
// and a map of how each goal climbs toward the vision.
import React, { useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import Svg, { Circle, Defs, LinearGradient, Path, Stop } from 'react-native-svg';
import VisionPainting from '../../components/VisionPainting';
import { Card, H1, Pill, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { dayKey } from '../../logic/dates';
import { monthCount, stageLabel, stageStop } from '../../logic/goals';
import { buildVision, sceneFromText } from '../../logic/vision';
import { useApp } from '../../state/store';
import { colors, fonts, goalColors, type } from '../../theme';

const P = t.path;
const STOPS_XY = [{ x: 60, y: 372 }, { x: 192, y: 318 }, { x: 92, y: 254 }, { x: 202, y: 190 }, { x: 122, y: 126 }];

export default function MyPath() {
  const { data, update } = useApp();
  const [dream, setDream] = useState(0);
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);
  const today = dayKey();
  const month = data.goals.reduce((a, g) => a + monthCount(g, today), 0);
  const d = Math.min(dream, data.dreams.length);
  const scene = d > 0 ? sceneFromText(data.dreams[d - 1]) : V.scene;
  const text = d > 0 ? data.dreams[d - 1] : V.manifesto;
  const prof = data.profile;
  const list = (k: string) => ((prof[k] || []).length ? prof[k] : [P.answerToday]);
  // If a section is still empty, ask its first question right here.
  const askFor = (k: string) => {
    if ((prof[k] || []).length) return undefined;
    const card = t.dailyCards.find((c) => c.k === k);
    if (!card) return undefined;
    return {
      q: card.q,
      o: card.o,
      pick: (o: string) => update((dd) => ({ ...dd, profile: { ...dd.profile, [k]: [...(dd.profile[k] || []), o] } })),
    };
  };

  const seen: Record<number, number> = {};
  const marks = data.goals.map((g, i) => {
    const k = stageStop(g.stage);
    const p = STOPS_XY[k];
    const nn = (seen[k] = (seen[k] || 0) + 1);
    const left = p.x < 149;
    return { l: left ? p.x - 22 - (nn - 1) * 22 : p.x + 22 + (nn - 1) * 22, top: p.y, c: goalColors[g.color % 5], n: i + 1 };
  });

  return (
    <Screen tabs>
      <H1>{P.title}</H1>

      <Card style={{ padding: 14, paddingBottom: 18, gap: 10, alignItems: 'center' }}>
        <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', alignSelf: 'stretch' }}>
          <SectionTitle n={1} title={P.vision} />
          {data.dreams.length > 0 && (
            <View style={{ flexDirection: 'row', backgroundColor: '#F0ECE5', borderRadius: 14, padding: 3, gap: 2 }}>
              {[0, ...data.dreams.map((_, i) => i + 1)].map((i) => (
                <Pressable key={i} onPress={() => setDream(i)} style={{ paddingHorizontal: 8, height: 28, borderRadius: 11, justifyContent: 'center', backgroundColor: d === i ? colors.paper : 'transparent' }}>
                  <Text style={{ fontFamily: d === i ? fonts.bold : fonts.medium, fontSize: 12, color: d === i ? colors.ink : colors.mute }}>{P.dream(i + 1)}</Text>
                </Pressable>
              ))}
            </View>
          )}
        </View>
        <VisionPainting scene={scene} width={300} />
        <Text style={[type.vision, { alignSelf: 'stretch', paddingHorizontal: 4 }]}>{text}</Text>
        <Text style={[type.cap, { alignSelf: 'stretch', paddingHorizontal: 4 }]}>{d > 0 ? P.fromJar : P.promises(month)}</Text>
      </Card>

      <Card style={{ gap: 14 }}>
        <SectionTitle n={2} title={P.resources} />
        <Chips label={P.strengths} items={list('str')} bg={colors.clayLight} fg={colors.clayDark} ask={askFor('str')} />
        <Chips label={P.matters} items={list('val')} bg={colors.sageLight} fg={colors.deep} ask={askFor('val')} />
        <Chips label={P.whyNow} items={list('why')} bg="#EDE7F2" fg="#5E4F7A" />
        <Text style={type.cap}>{P.grows}</Text>
      </Card>

      <Card style={{ gap: 10 }}>
        <SectionTitle n={3} title={P.lead} />
        <View
          accessible
          accessibilityLabel={'Change path: ' + data.goals.map((g) => `${g.name} at ${stageLabel(g.stage)}`).join(', ') + ', leading up to your vision'}
          style={{ width: 298, height: 400, alignSelf: 'center' }}
        >
          <Svg width={298} height={400} viewBox="0 0 298 400" style={{ position: 'absolute' }}>
            <Defs>
              <LinearGradient id="cpg" x1="0" y1="1" x2="0" y2="0">
                <Stop offset="0" stopColor="#E6EEE7" />
                <Stop offset="1" stopColor="#F7E4DA" />
              </LinearGradient>
            </Defs>
            <Path d="M60 372 C150 372 220 352 192 318 S70 286 92 254 S226 222 202 190 S104 152 122 126 S150 96 149 84" stroke="url(#cpg)" strokeWidth={22} fill="none" strokeLinecap="round" />
            <Path d="M60 372 C150 372 220 352 192 318 S70 286 92 254 S226 222 202 190 S104 152 122 126 S150 96 149 84" stroke={colors.sage} strokeWidth={2} fill="none" strokeDasharray="2 7" strokeLinecap="round" />
            {STOPS_XY.map((p, i) => (
              <Circle key={i} cx={p.x} cy={p.y} r={7} fill={colors.paper} stroke={colors.deep} strokeWidth={2} />
            ))}
          </Svg>
          <View style={{ position: 'absolute', left: 101, top: 0, borderRadius: 12, overflow: 'hidden' }}>
            <VisionPainting scene={V.scene} width={96} radius={12} />
          </View>
          {STOPS_XY.map((p, i) => (
            <Text
              key={i}
              style={[
                { position: 'absolute', top: p.y - 9, fontFamily: fonts.bold, fontSize: 12, color: '#3E4440', backgroundColor: 'rgba(255,253,249,0.85)', borderRadius: 8, paddingHorizontal: 6, overflow: 'hidden' },
                p.x < 149 ? { left: p.x + 14 } : { right: 298 - p.x + 14 },
              ]}
            >
              {t.stops[i]}
            </Text>
          ))}
          {marks.map((m) => (
            <View key={m.n} style={{ position: 'absolute', left: m.l - 10, top: m.top - 10, width: 20, height: 20, borderRadius: 10, borderWidth: 2.5, borderColor: colors.paper, backgroundColor: m.c, alignItems: 'center', justifyContent: 'center' }}>
              <Text style={{ fontFamily: fonts.bold, fontSize: 9, color: colors.paper }}>{m.n}</Text>
            </View>
          ))}
        </View>
        <View style={{ gap: 8, marginTop: 6 }}>
          {data.goals.map((g) => (
            <View key={g.id} style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <View style={{ width: 12, height: 12, borderRadius: 6, backgroundColor: goalColors[g.color % 5] }} />
              <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 14.5, color: colors.ink }}>{g.action}</Text>
              <Text style={{ fontFamily: fonts.body, fontSize: 12.5, color: colors.mute }}>{stageLabel(g.stage)}</Text>
            </View>
          ))}
        </View>
        <Text style={type.cap}>{P.leadNote}</Text>
      </Card>
    </Screen>
  );
}

const SectionTitle = ({ n, title }: { n: number; title: string }) => (
  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, alignSelf: 'flex-start' }}>
    <View style={{ width: 22, height: 22, borderRadius: 11, backgroundColor: colors.sageLight, alignItems: 'center', justifyContent: 'center' }}>
      <Text style={{ fontFamily: fonts.bold, fontSize: 12, color: colors.deep }}>{n}</Text>
    </View>
    <Text style={{ fontFamily: fonts.bold, fontSize: 16.5, color: colors.ink }}>{title}</Text>
  </View>
);

type Ask = { q: string; o: string[]; pick: (o: string) => void };

const Chips = ({ label, items, bg, fg, ask }: { label: string; items: string[]; bg: string; fg: string; ask?: Ask }) => (
  <View style={{ gap: 6 }}>
    <Text style={{ fontFamily: fonts.bold, fontSize: 12.5, color: colors.mute }}>{label}</Text>
    {ask ? (
      <View style={{ gap: 8, backgroundColor: colors.sand, borderRadius: 14, padding: 12 }}>
        <Text style={{ fontFamily: fonts.bold, fontSize: 14.5, lineHeight: 20, color: colors.ink }}>{ask.q}</Text>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
          {ask.o.map((o) => (
            <Pill key={o} small label={o} onPress={() => ask.pick(o)} />
          ))}
        </View>
        <Text style={type.cap}>{P.tapOne}</Text>
      </View>
    ) : (
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
        {items.map((x) => (
          <View key={x} style={{ borderRadius: 12, paddingHorizontal: 11, paddingVertical: 6, backgroundColor: bg }}>
            <Text style={{ fontFamily: fonts.medium, fontSize: 13.5, color: fg }}>{x}</Text>
          </View>
        ))}
      </View>
    )}
  </View>
);
