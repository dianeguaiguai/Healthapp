// ③ The 30-second visioning guide.
// Emma's lines are read aloud with the phone's own voice (expo-speech) and
// shown as captions, over a soft music bed (assets/audio/ambient-pad.wav).
// Later you can swap the phone voice for your own recorded audio.
import { setAudioModeAsync, useAudioPlayer } from 'expo-audio';
import * as Speech from 'expo-speech';
import React, { useCallback, useEffect, useRef, useState } from 'react';
import { Animated, Easing, Pressable, Text, View } from 'react-native';
import Svg, { Path } from 'react-native-svg';
import Emma from '../../components/Emma';
import { Back, Button, Cap, H1, LinkBtn, Pill, Progress, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { useApp } from '../../state/store';
import { colors, fonts } from '../../theme';

const F = /female|samantha|serena|karen|moira|tessa|kate|fiona|victoria|susan|zira|hazel|libby|sonia|aria|jenny|ava|allison|emma|olivia|natasha|martha|catherine|amy|joanna|salli|kendra|nicky/i;
const M = /\bmale\b|daniel|alex\b|fred|oliver|arthur|george|david|mark|guy|ryan|thomas|tom\b|aaron|evan|nathan|brian|matthew|james|william|rishi|gordon/i;
const ODD = /albert|bad news|bells|boing|bubbles|cellos|zarvox|whisper|wobble|jester|organ|superstar|trinoids|good news|junior|ralph|kathy|princess|deranged|hysterical/i;

/** Finds the nicest English voice of the chosen gender on this phone. */
function pickVoice(voices: Speech.Voice[], g: 'female' | 'male') {
  let best: Speech.Voice | null = null;
  let bs = -99;
  voices
    .filter((v) => /^en/i.test(v.language))
    .forEach((v) => {
      let sc = 0;
      if (v.quality === Speech.VoiceQuality.Enhanced || /natural|neural|premium|enhanced|siri/i.test(v.name)) sc += 3;
      if (/en-GB|en-IE|en-AU/i.test(v.language)) sc += 0.5;
      const isF = F.test(v.name) && !/\bmale\b/i.test(v.name.replace(/female/i, ''));
      const isM = M.test(v.name);
      if (g === 'female') sc += isF ? 2 : isM ? -5 : 0;
      else sc += isM ? 2 : isF ? -5 : 0;
      if (ODD.test(v.name)) sc -= 10;
      if (sc > bs) {
        bs = sc;
        best = v;
      }
    });
  return best ? { v: best as Speech.Voice, match: bs >= 2 } : null;
}

export default function VoiceGuide() {
  const { data, update, go } = useApp();
  const [voices, setVoices] = useState<Speech.Voice[]>([]);
  const [playing, setPlaying] = useState(false);
  const [line, setLine] = useState(-1); // -1 = not started, 6 = finished
  const [left, setLeft] = useState(30);
  const [muted, setMuted] = useState(false);
  const timers = useRef<ReturnType<typeof setTimeout>[]>([]);
  const clock = useRef<ReturnType<typeof setInterval> | null>(null);
  const mutedRef = useRef(false);
  const lines = t.guide.lines;
  const pv = pickVoice(voices, data.voice);
  const music = useAudioPlayer(require('../../../assets/audio/ambient-pad.wav'));
  const fade = useRef<ReturnType<typeof setInterval> | null>(null);

  /** Slowly changes the music volume; pauses it when it reaches 0. */
  const fadeTo = (target: number, ms: number) => {
    if (fade.current) clearInterval(fade.current);
    try {
      const startVol = music.volume;
      const steps = Math.max(1, Math.round(ms / 100));
      let k = 0;
      if (target > 0 && !music.playing) music.play();
      fade.current = setInterval(() => {
        k++;
        try {
          music.volume = startVol + ((target - startVol) * k) / steps;
          if (k >= steps) {
            if (fade.current) clearInterval(fade.current);
            if (target === 0) music.pause();
          }
        } catch {
          if (fade.current) clearInterval(fade.current);
        }
      }, 100);
    } catch {
      // music is optional; the guide still works without it
    }
  };

  useEffect(() => {
    // Play sound even when the iPhone's silent switch is on (otherwise the guide is mute).
    setAudioModeAsync({ playsInSilentMode: true, interruptionMode: 'duckOthers' }).catch(() => {});
    try {
      music.loop = true;
      music.volume = 0;
    } catch {}
    Speech.getAvailableVoicesAsync().then(setVoices).catch(() => {});
    return () => stopAll();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const stopAll = useCallback(() => {
    timers.current.forEach(clearTimeout);
    timers.current = [];
    if (clock.current) clearInterval(clock.current);
    if (fade.current) clearInterval(fade.current);
    Speech.stop();
    try {
      music.pause();
    } catch {}
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const say = (text: string, onDone?: () => void) => {
    if (mutedRef.current) return false;
    Speech.speak(text, {
      rate: 0.8,
      pitch: 0.95,
      voice: pv?.v.identifier,
      language: pv?.v.language,
      onDone,
      onError: onDone,
      onStopped: undefined,
    });
    return true;
  };

  const speakLine = (i: number) => {
    if (i >= lines.length) {
      setLine(lines.length);
      setPlaying(false);
      setLeft(0);
      if (clock.current) clearInterval(clock.current);
      fadeTo(0, 4000);
      return;
    }
    setLine(i);
    let moved = false;
    const next = () => {
      if (moved) return;
      moved = true;
      timers.current.push(setTimeout(() => speakLine(i + 1), 1800 + Math.random() * 700));
    };
    if (!say(lines[i], next)) timers.current.push(setTimeout(() => speakLine(i + 1), 5000));
    else timers.current.push(setTimeout(next, 9000)); // safety net if the voice never finishes
  };

  const start = () => {
    stopAll();
    setPlaying(true);
    setLeft(30);
    const t0 = Date.now();
    clock.current = setInterval(() => setLeft(Math.max(0, 30 - Math.floor((Date.now() - t0) / 1000))), 500);
    if (!mutedRef.current) {
      try {
        music.seekTo(0);
      } catch {}
      fadeTo(0.5, 3000);
    }
    timers.current.push(setTimeout(() => speakLine(0), 800));
  };

  const toggleMute = () => {
    const m = !muted;
    setMuted(m);
    mutedRef.current = m;
    if (m) {
      Speech.stop();
      fadeTo(0, 300);
    } else if (playing) fadeTo(0.5, 1000);
  };

  const switchVoice = () => {
    const g = data.voice === 'female' ? 'male' : 'female';
    update((d) => ({ ...d, voice: g }));
    if (!playing && !muted) {
      Speech.stop();
      const p = pickVoice(voices, g);
      Speech.speak(t.guide.sample, { rate: 0.8, voice: p?.v.identifier, language: p?.v.language });
    }
  };

  const leave = (to: 'about' | 'questions') => {
    stopAll();
    go(to);
  };

  const subtitle = line < 0 ? t.guide.pressPlay : line >= lines.length ? t.guide.openEyes : lines[line];
  const vg = data.voice;
  const status = !pv ? t.guide.noVoice : pv.match ? t.guide.voiceIs(pv.v.name.replace(/\s*\(.*\)$/, ''), vg) : t.guide.noMatch(vg, pv.v.name.replace(/\s*\(.*\)$/, ''));

  return (
    <Screen
      footer={
        <>
          <Button label={t.guide.see} onPress={() => leave('questions')} />
          <LinkBtn label={t.guide.already} onPress={() => leave('questions')} />
        </>
      }
    >
      <Progress step={2} of={5} />
      <Back onPress={() => leave('about')} />
      <H1 center>{t.guide.title}</H1>
      <View style={{ alignItems: 'center', gap: 14 }}>
        <Halo>
          <Emma pose={1} size={150} />
          {line < 0 && (
            <Pressable accessibilityRole="button" accessibilityLabel={t.guide.play} onPress={start} style={playBtn}>
              <Svg width={26} height={26} viewBox="0 0 24 24">
                <Path d="M8 5 L19 12 L8 19 Z" fill={colors.white} />
              </Svg>
            </Pressable>
          )}
        </Halo>
        <Wave on={playing && !muted} />
        <Text accessibilityLiveRegion="polite" style={{ fontFamily: fonts.serif, fontSize: 21, lineHeight: 28, textAlign: 'center', color: colors.deep, minHeight: 58 }}>
          {subtitle}
        </Text>
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
        <Pressable accessibilityRole="button" accessibilityLabel={muted ? t.guide.unmute : t.guide.mute} onPress={toggleMute} style={iconBtn}>
          <Svg width={22} height={22} viewBox="0 0 24 24">
            <Path d="M4 9h4l5-4v14l-5-4H4z" fill={colors.deep} />
            {muted ? (
              <Path d="M16 9l5 6M21 9l-5 6" stroke={colors.deep} strokeWidth={1.8} strokeLinecap="round" />
            ) : (
              <Path d="M16 9c1.5 1.5 1.5 4.5 0 6M18.5 6.5c3 3 3 8 0 11" stroke={colors.deep} strokeWidth={1.8} fill="none" strokeLinecap="round" />
            )}
          </Svg>
        </Pressable>
        <Text style={{ fontFamily: fonts.body, fontSize: 14, color: colors.mute }}>
          {line < 0 ? t.guide.thirty : '0:' + String(left).padStart(2, '0')}
        </Text>
        <Pill small label={vg === 'female' ? t.guide.female : t.guide.male} onPress={switchVoice} />
      </View>
      <Cap center>{status}</Cap>
    </Screen>
  );
}

const playBtn = {
  position: 'absolute' as const, right: 18, bottom: 18, width: 64, height: 64, borderRadius: 32,
  backgroundColor: colors.deep, alignItems: 'center' as const, justifyContent: 'center' as const,
};
const iconBtn = {
  width: 48, height: 48, borderRadius: 24, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.paper,
  alignItems: 'center' as const, justifyContent: 'center' as const,
};

/** Two soft breathing circles behind Emma. */
function Halo({ children }: { children: React.ReactNode }) {
  const a = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    const loop = Animated.loop(
      Animated.sequence([
        Animated.timing(a, { toValue: 1, duration: 4000, easing: Easing.inOut(Easing.sin), useNativeDriver: true }),
        Animated.timing(a, { toValue: 0, duration: 4000, easing: Easing.inOut(Easing.sin), useNativeDriver: true }),
      ]),
    );
    loop.start();
    return () => loop.stop();
  }, [a]);
  const scale1 = a.interpolate({ inputRange: [0, 1], outputRange: [0.88, 1.02] });
  const scale2 = a.interpolate({ inputRange: [0, 1], outputRange: [0.92, 1.04] });
  return (
    <View style={{ width: 250, height: 250, alignItems: 'center', justifyContent: 'center' }}>
      <Animated.View style={{ position: 'absolute', width: 224, height: 224, borderRadius: 112, backgroundColor: '#CFE0D2', opacity: 0.55, transform: [{ scale: scale1 }] }} />
      <Animated.View style={{ position: 'absolute', width: 176, height: 176, borderRadius: 88, backgroundColor: '#F3D9C6', opacity: 0.55, transform: [{ scale: scale2 }] }} />
      {children}
    </View>
  );
}

/** Little sound wave that moves while Emma speaks. */
function Wave({ on }: { on: boolean }) {
  const a = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    if (!on) {
      a.setValue(0);
      return;
    }
    const loop = Animated.loop(Animated.timing(a, { toValue: 1, duration: 1200, easing: Easing.linear, useNativeDriver: true }));
    loop.start();
    return () => loop.stop();
  }, [a, on]);
  return (
    <View style={{ flexDirection: 'row', gap: 4, alignItems: 'center', height: 30 }}>
      {[0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 0.3, 0.1].map((d, i) => {
        const scaleY = a.interpolate({
          inputRange: [0, d / 2, 0.5 + d / 2, 1],
          outputRange: on ? [1, 1 + 2.5 * (1 - d), 3.5, 1] : [1, 1, 1, 1],
        });
        return <Animated.View key={i} style={{ width: 4, height: 8, borderRadius: 2, backgroundColor: colors.sage, opacity: 0.7, transform: [{ scaleY }] }} />;
      })}
    </View>
  );
}
