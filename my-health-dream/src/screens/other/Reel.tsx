// "Watch my journey": a slideshow of saved moments, ending on the vision.
import React, { useEffect, useRef, useState } from 'react';
import { Pressable, Text, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import MomentTile from '../../components/MomentTile';
import VisionPainting from '../../components/VisionPainting';
import { t } from '../../i18n';
import { dayKey, friendlyDate } from '../../logic/dates';
import { monthCount } from '../../logic/goals';
import { buildVision } from '../../logic/vision';
import { useApp } from '../../state/store';
import { fonts } from '../../theme';

const R = t.reel;

export default function Reel() {
  const { data, go } = useApp();
  const ins = useSafeAreaInsets();
  const { width } = useWindowDimensions();
  const [i, setI] = useState(0);
  const [playing, setPlaying] = useState(false);
  const timer = useRef<ReturnType<typeof setInterval> | null>(null);
  const today = dayKey();
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);
  const moments = data.moments.slice().reverse(); // oldest first
  const all = [...data.goals, ...data.paused, ...data.completed];
  const kept = data.goals.reduce((a, g) => a + monthCount(g, today), 0);
  const n = moments.length + 1;
  const end = i >= n - 1;
  const w = Math.min(338, width - 48);

  useEffect(() => {
    if (!playing) return;
    timer.current = setInterval(() => {
      setI((x) => {
        if (x + 1 >= n - 1) {
          setPlaying(false);
          return n - 1;
        }
        return x + 1;
      });
    }, 3600);
    return () => {
      if (timer.current) clearInterval(timer.current);
    };
  }, [playing, n]);

  const m = moments[i];
  const g = m ? all.find((x) => x.id === m.goalId) : undefined;

  return (
    <View style={{ flex: 1, backgroundColor: '#2E2A27', paddingTop: ins.top + 10, paddingBottom: ins.bottom + 10, paddingHorizontal: 24, gap: 14 }}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
        <Pressable accessibilityRole="button" accessibilityLabel={R.back} onPress={() => go('jar')} hitSlop={12} style={{ height: 40, paddingHorizontal: 14, borderRadius: 20, backgroundColor: 'rgba(255,253,249,0.18)', alignItems: 'center', justifyContent: 'center' }}>
          <Text style={{ fontFamily: fonts.bold, fontSize: 15, color: '#FFFDF9' }}>‹ {R.back}</Text>
        </Pressable>
        <View style={{ flex: 1, flexDirection: 'row', gap: 4 }}>
          {Array.from({ length: n }, (_, k) => (
            <View key={k} style={{ flex: 1, height: 3, borderRadius: 2, backgroundColor: k <= i ? '#FFFDF9' : 'rgba(255,253,249,0.28)' }} />
          ))}
        </View>
      </View>
      <Pressable style={{ flex: 1, alignItems: 'center', justifyContent: 'center', gap: 16 }} onPress={() => !playing && setI(end ? 0 : i + 1)}>
        {end ? <VisionPainting scene={{ ...V.scene, variant: 1 }} width={w} radius={22} /> : <MomentTile m={m} w={w} h={Math.round(w * 1.18)} r={22} big />}
        <Text style={{ fontFamily: fonts.serif, fontSize: 23, lineHeight: 30, textAlign: 'center', color: '#FFFDF9' }}>
          {end ? R.end(kept, V.short) : m.kind === 'words' ? '' : m.text}
        </Text>
        <Text style={{ fontFamily: fonts.body, fontSize: 13, opacity: 0.7, textAlign: 'center', color: '#FFFDF9' }}>
          {end ? R.endMeta(moments.length) : `${friendlyDate(m.date, today)} · ${g?.name ?? ''}`}
        </Text>
      </Pressable>
      <Pressable
        accessibilityRole="button"
        onPress={() => {
          if (playing) setPlaying(false);
          else {
            if (end) setI(0);
            setPlaying(true);
          }
        }}
        style={{ height: 52, borderRadius: 26, backgroundColor: '#FFFDF9', alignItems: 'center', justifyContent: 'center' }}
      >
        <Text style={{ fontFamily: fonts.bold, fontSize: 16, color: '#2E2A27' }}>{playing ? R.pause : end ? R.again : R.play}</Text>
      </Pressable>
      <Pressable accessibilityRole="button" onPress={() => go('jar')} hitSlop={8} style={{ alignSelf: 'center', paddingVertical: 6 }}>
        <Text style={{ fontFamily: fonts.medium, fontSize: 14, color: '#FFFDF9', opacity: 0.85, textDecorationLine: 'underline' }}>{R.backJar}</Text>
      </Pressable>
    </View>
  );
}
