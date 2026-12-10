// ③ Vision: five quick questions (one per screen), then the painted vision,
// then the bridge from vision to today's goals.
import React, { useState } from 'react';
import { Platform, Pressable, Text, View } from 'react-native';
import Emma from '../../components/Emma';
import VisionPainting from '../../components/VisionPainting';
import { Back, Bubble, Button, Cap, Card, EmmaSays, Field, Fold, H1, L3, LinkBtn, Pill, Pills, Progress, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { ageOptions, buildVision } from '../../logic/vision';
import { useApp } from '../../state/store';
import { VisionKey } from '../../state/types';
import { colors, fonts, type } from '../../theme';
import Svg, { Circle, Path } from 'react-native-svg';

export function VisionQuestions() {
  const { data, update, go, extra, setExtra } = useApp();
  const q = (extra.q as number) ?? 0;
  const [own, setOwn] = useState(false);
  const Q = t.vq.questions[q];
  const k = Q.k as VisionKey;
  const ages = ageOptions(data.about);
  const opts = k === 'age' && ages && 'oAge' in Q && Q.oAge ? Q.oAge(ages) : Q.o;
  const ans = data.vision[k];
  const ok = !!ans && (ans.i >= 0 || !!(ans.txt || '').trim());
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);

  const setAns = (a: { i: number; txt?: string }) => update((d) => ({ ...d, vision: { ...d.vision, [k]: a }, visionDrops: {} }));
  const next = () => {
    if (!ok) return;
    setOwn(false);
    if (q === 4) go('vision');
    else setExtra('q', q + 1);
  };
  const back = () => {
    setOwn(false);
    if (q === 0) go('guide');
    else setExtra('q', q - 1);
  };

  return (
    <Screen footer={<Button label={q === 4 ? t.vq.seeVision : t.common.next} disabled={!ok} onPress={next} />}>
      <Progress step={2} of={5} />
      <Back onPress={back} />
      <View style={{ alignSelf: 'center', borderRadius: 16, overflow: 'hidden' }}>
        <VisionPainting scene={V.scene} width={240} />
      </View>
      <View>
        <L3>{t.vq.count(q + 1)}</L3>
        <H1 style={{ marginTop: 4 }}>{Q.title}</H1>
      </View>
      <Pills>
        {opts.map((o, i) => (
          <Pill key={o} label={o} on={!own && ans?.i === i} onPress={() => { setOwn(false); setAns({ i }); }} />
        ))}
        <Pill label={t.vq.myOwn} dashed on={own} onPress={() => { setOwn(true); setAns({ i: -1, txt: ans?.txt || '' }); }} />
      </Pills>
      {(own || (ans && ans.i < 0)) && (
        <Field
          autoFocus={own}
          value={ans?.txt || ''}
          onChangeText={(v) => setAns({ i: -1, txt: v })}
          placeholder={t.common.inYourOwnWords}
          accessibilityLabel={t.common.inYourOwnWords}
          returnKeyType="next"
          onSubmitEditing={next}
        />
      )}
    </Screen>
  );
}

export function VisionResult() {
  const { data, update, go, setExtra } = useApp();
  const [prompt, setPrompt] = useState(false);
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);
  return (
    <Screen
      footer={
        <>
          <Button label={t.vision.yes} onPress={() => go('bridge')} />
          <LinkBtn label={t.vision.change} onPress={() => { setExtra('q', 0); go('questions'); }} />
        </>
      }
    >
      <Progress step={2} of={5} />
      <Back onPress={() => { setExtra('q', 4); go('questions'); }} />
      <H1>{t.vision.title}</H1>
      <Card style={{ padding: 10, paddingBottom: 14, gap: 10, alignItems: 'center' }}>
        <VisionPainting scene={V.scene} width={300} />
        <Text style={[type.vision, { textAlign: 'center', paddingHorizontal: 6 }]}>{V.manifesto}</Text>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6, alignSelf: 'stretch', paddingHorizontal: 4 }}>
          {V.tags.map((tg) => (
            <Pressable
              key={tg.label}
              accessibilityRole="button"
              accessibilityLabel={t.vision.takeOut(tg.label)}
              onPress={() => update((d) => ({ ...d, visionDrops: { ...d.visionDrops, ...tg.drop } }))}
              style={chip}
            >
              <Text style={chipTx}>{tg.label}</Text>
              <View style={chipX}><Text style={{ fontSize: 12, color: colors.deep }}>×</Text></View>
            </Pressable>
          ))}
          <Pressable accessibilityRole="button" onPress={() => update((d) => ({ ...d, visionVariant: (d.visionVariant + 1) % 3 }))} style={[chip, { backgroundColor: 'transparent', borderWidth: 1, borderStyle: 'dashed', borderColor: 'rgba(62,90,73,0.35)', paddingRight: 11 }]}>
            <Text style={chipTx}>{t.vision.repaint}</Text>
          </Pressable>
        </View>
        <Cap style={{ alignSelf: 'stretch', paddingHorizontal: 4 }}>{t.vision.painted}</Cap>
      </Card>
      <EmmaSays text={V.reflection} />
      <Fold title={t.vision.promptTitle} right={prompt ? t.vision.hide : t.vision.show} open={prompt} onToggle={() => setPrompt(!prompt)}>
        <Text selectable style={{ fontFamily: Platform.select({ ios: 'Menlo', default: 'monospace' }), fontSize: 13, lineHeight: 19, color: '#3E4440', backgroundColor: colors.paper, borderRadius: 12, padding: 10 }}>{V.aiPrompt}</Text>
        <Cap>{t.vision.promptNote}</Cap>
      </Fold>
    </Screen>
  );
}

export function Bridge() {
  const { data, go, setGoalFrom } = useApp();
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);
  return (
    <Screen footer={<Button label={t.bridge.go} onPress={() => { setGoalFrom('onboarding'); go('goalInput'); }} />}>
      <Progress step={3} of={5} />
      <Back onPress={() => go('vision')} />
      <View style={{ alignItems: 'center', gap: 12 }}>
        <VisionPainting scene={V.scene} width={250} radius={18} />
        <Text style={[type.vision, { fontSize: 17, textAlign: 'center' }]}>{V.manifesto}</Text>
        <Svg width={40} height={44} viewBox="0 0 40 70">
          <Path d="M20 66 C6 52 34 40 20 26 S20 8 20 4" stroke={colors.clay} strokeWidth={2.4} fill="none" strokeDasharray="3 6" strokeLinecap="round" />
          <Circle cx={20} cy={66} r={4.5} fill={colors.deep} />
        </Svg>
        <Emma pose={2} size={96} />
      </View>
      <Bubble text={t.bridge.line} center />
    </Screen>
  );
}

const chip = { flexDirection: 'row' as const, alignItems: 'center' as const, gap: 4, minHeight: 30, paddingLeft: 11, paddingRight: 6, borderRadius: 14, backgroundColor: colors.sageLight };
const chipTx = { fontFamily: fonts.medium, fontSize: 13, color: colors.deep };
const chipX = { width: 18, height: 18, borderRadius: 9, backgroundColor: 'rgba(62,90,73,0.12)', alignItems: 'center' as const, justifyContent: 'center' as const };
