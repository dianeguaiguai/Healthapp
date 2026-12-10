// The "health vision" painting: a small picture-book scene built from the
// person's answers (place, activity, who is there, mood, age).
import React from 'react';
import { View } from 'react-native';
import Svg, { Circle, Defs, Ellipse, G, Path, RadialGradient, Rect, Stop } from 'react-native-svg';
import { t } from '../i18n';
import { Scene } from '../logic/vision';

type Props = { scene: Scene; width: number; radius?: number };

const LEGS: Record<number, string> = { 0: 'M-7 0 L-1 -19 M7 0 L1 -19', 1: 'M-7 0 L-1 -19 M7 0 L1 -19', 2: 'M-12 -3 L-1 -19 M9 0 L1 -19', 3: 'M-9 0 L-1 -19 M8 0 L1 -19', 5: 'M-3 -16 L10 -16 L10 0', 8: 'M-1 -14 L5 -4 M-1 -14 L-7 -6', 10: 'M-4 0 L-1 -19 M12 -8 L1 -19' };
const ARMS: Record<number, string> = { 0: 'M-7 -36 L-11 -22 M7 -36 L11 -22', 1: 'M-7 -36 L-11 -22 M7 -36 L11 -22', 2: 'M-7 -36 L-14 -28 M7 -36 L13 -46', 3: 'M-7 -36 L-12 -26 M7 -36 L18 -50', 4: 'M-7 -36 L-11 -22 M7 -36 L18 -50', 5: 'M-6 -34 L4 -27 M6 -34 L12 -28', 6: 'M-7 -36 L-11 -22 M7 -36 L17 -28', 7: 'M-6 -36 L-13 -60 M6 -36 L13 -60', 8: 'M-7 -36 L8 -30 M7 -36 L12 -30', 9: 'M-7 -36 L-11 -22 M7 -36 L15 -28', 10: 'M-6 -36 L-14 -58 M6 -36 L15 -50', 11: 'M-7 -36 L-18 -42 M7 -36 L16 -54' };

const SUNS = [[268, 50], [276, 62], [84, 72], [110, 60], [270, 46], [60, 46]];
const SUNC = [
  ['#F6C46E', '#F3E3B8', '#F2A98A', '#E6CFE6'],
  ['#F4B266', '#F0D9A0', '#F09A7A', '#E2BFD8'],
  ['#EE9A7E', '#E9B9A6', '#E8877A', '#C9A3D9'],
];
const TINT = ['rgba(246,196,110,0.10)', 'rgba(150,190,210,0.10)', 'rgba(242,169,138,0.12)', 'rgba(190,170,220,0.12)'];
const TOD = ['rgba(0,0,0,0)', 'rgba(246,176,100,0.12)', 'rgba(110,100,170,0.16)'];
const HAIRS = ['#5B4336', '#8E8079', '#E2DDD7'];
const GROUND = [192, 196, 190, 196, 192, 198];

type Fig = { x: number; s: number; top: string; pants: string; hair: string; main: boolean; dog: boolean };

export default function VisionPainting({ scene, width, radius = 16 }: Props) {
  const { place, act, who, mood, hair, variant: v } = scene;
  const h = Math.round((width * 220) / 340);
  let sun = SUNS[place].slice();
  if (v === 2) sun = [sun[0], sun[1] + 26];
  const sunC = SUNC[v][mood];
  const HAIR = HAIRS[hair];
  const swim = act === 11;
  const g = swim ? 152 : GROUND[place];
  const K = 1.3;
  const sitA = act === 5;
  const mainX = act === 3 ? 110 : act === 4 ? 130 : act === 6 ? 190 : 150;

  // who is in the picture
  const figs: Fig[] = [{ x: mainX, s: 1, top: '#6B8E78', pants: '#4F5B57', hair: HAIR, main: true, dog: false }];
  const pHair = hair === 0 ? '#3D332E' : HAIR;
  const PAL = [['#D48C70', '#5E5450', pHair], ['#8DA6B8', '#4F5B57', '#2E2622'], ['#C9A55E', '#5E5450', '#9A6A48'], ['#9C8BB0', '#4F5B57', '#5B4336']];
  const DEFN = [2, 1, 2, 2, 0, 0];
  let cnt = Number.isInteger(scene.n) && scene.n >= 0 ? Math.min(4, scene.n) : DEFN[who];
  if (who === 5) cnt = 0;
  const kids = who === 3 ? cnt : who === 0 ? Math.max(0, cnt - 1) : 0;
  const people: Omit<Fig, 'x' | 'main' | 'dog'>[] = [];
  for (let k = 0; k < cnt; k++) {
    const child = k >= cnt - kids;
    const p = PAL[k % 4];
    people.push(child ? { s: k % 2 ? 0.6 : 0.66, top: k % 2 ? '#9C8BB0' : '#E9C46A', pants: '#6B7A8F', hair: '#5B4336' } : { s: 0.97, top: p[0], pants: p[1], hair: p[2] });
  }
  const slots = act === 3 ? [258, 292, mainX - 40, mainX + 36] : [mainX + 40, mainX - 42, mainX + 74, mainX - 74];
  people.forEach((p, k) => figs.push({ ...p, x: slots[k], main: false, dog: false }));
  if (scene.dog === 1 || who === 4) {
    const dx = people.length ? (act === 3 ? mainX - 40 : mainX + 40 + (people.length % 2 ? 76 : 34)) : mainX + 40;
    figs.push({ x: dx, s: 0.95, top: '#B98A62', pants: '#B98A62', hair: '#B98A62', main: false, dog: true });
  }

  const figAct = (main: boolean) =>
    main ? act : act === 3 ? 3 : act === 11 ? 11 : act === 8 ? 8 : act === 7 ? 7 : act === 10 ? 10 : sitA ? 12 : act === 2 ? 2 : 0;

  const ACTS = ['walking', 'hiking', 'running', 'playing tennis', 'painting', 'reading', 'cooking', 'doing yoga', 'cycling', 'gardening', 'dancing', 'swimming', 'standing'];
  const label = `Vision painting: ${ACTS[act]}, ${t.vision.tagNames.places[place]}`;

  const Sun = () => <Circle cx={sun[0]} cy={sun[1]} r={mood === 1 ? 14 : 18} fill={sunC} />;

  return (
    <View accessible accessibilityRole="image" accessibilityLabel={label} style={{ width, height: h, borderRadius: radius, overflow: 'hidden' }}>
      <Svg width={width} height={h} viewBox="0 0 340 220" preserveAspectRatio="xMidYMid slice">
        <Defs>
          <RadialGradient id="glow" cx="50%" cy="50%" r="50%">
            <Stop offset="0" stopColor={sunC} stopOpacity={0.55} />
            <Stop offset="1" stopColor={sunC} stopOpacity={0} />
          </RadialGradient>
        </Defs>

        {place === 0 && (
          <G>
            <Rect width={340} height={220} fill="#E3EDE6" />
            <Rect width={340} height={110} fill="#F4EEE2" opacity={0.7} />
            <Sun />
            <Path d="M0 122 L48 72 L88 104 L140 52 L198 106 L250 64 L340 116 L340 220 L0 220 Z" fill="#A9C2B6" opacity={0.75} />
            <Path d="M0 152 C60 126 120 142 180 128 C240 116 290 136 340 126 L340 220 L0 220 Z" fill="#8FB09B" />
            <Path d="M22 160 l-11 0 l11 -34 l11 34 z M46 156 l-9 0 l9 -27 l9 27 z M290 154 l-10 0 l10 -32 l10 32 z M316 160 l-12 0 l12 -38 l12 38 z" fill="#5F8A6E" />
            <Path d="M0 186 C100 176 240 192 340 180 L340 220 L0 220 Z" fill="#CBDABB" />
            <Path d="M112 220 C146 202 168 192 204 180 L220 182 C192 194 176 206 172 220 Z" fill="#EEE3CC" />
          </G>
        )}
        {place === 1 && (
          <G>
            <Rect width={340} height={220} fill="#F6EADB" />
            <Rect x={196} y={26} width={118} height={110} rx={6} fill="#FBF3E6" />
            <Rect x={202} y={32} width={106} height={98} fill="#E6EEF0" />
            <Sun />
            <Path d="M202 108 C230 96 270 102 308 92 L308 130 L202 130 Z" fill="#B9CDB8" />
            <Path d="M255 32 V130 M202 80 H308" stroke="#FBF3E6" strokeWidth={4} />
            <Path d="M190 22 C186 70 190 110 184 142 L198 142 C200 100 196 60 200 22 Z" fill="#E4B9A2" opacity={0.8} />
            <Path d="M0 176 H340 V220 H0 Z" fill="#E7D3BC" />
            <Ellipse cx={170} cy={198} rx={128} ry={14} fill="#D6AE93" opacity={0.55} />
            <Path d="M18 176 C16 150 22 140 40 140 L120 140 C136 140 142 150 140 176 Z" fill="#C9A58E" />
            <Rect x={14} y={152} width={132} height={24} rx={10} fill="#B88F76" />
            <Path d="M322 176 h-22 l3 -20 h16 z" fill="#C98D70" />
            <Ellipse cx={306} cy={146} rx={6} ry={14} fill="#7FA08A" transform="rotate(-20 306 146)" />
            <Ellipse cx={318} cy={142} rx={6} ry={15} fill="#6B8E78" transform="rotate(18 318 142)" />
          </G>
        )}
        {place === 2 && (
          <G>
            <Rect width={340} height={220} fill="#F9E7DA" />
            <Rect width={340} height={70} fill="#FDF4EA" opacity={0.8} />
            <Sun />
            <Path d="M0 112 H340 V156 H0 Z" fill="#9FC3C8" />
            <Path d="M20 124 q12 -5 24 0 M90 134 q12 -5 24 0 M170 122 q12 -5 24 0 M240 138 q12 -5 24 0" stroke="#F4F8F6" strokeWidth={2} fill="none" strokeLinecap="round" />
            <Path d="M250 114 C268 84 312 74 340 80 L340 116 Z" fill="#B7A796" />
            <Path d="M0 158 C120 144 220 160 340 148 L340 220 L0 220 Z" fill="#EFDABE" />
            <Path d="M300 170 q4 -14 6 0 M310 172 q4 -12 6 0 M24 176 q4 -14 6 0" stroke="#8DA67E" strokeWidth={2} fill="none" />
          </G>
        )}
        {place === 3 && (
          <G>
            <Rect width={340} height={220} fill="#EEF0EA" />
            <Rect x={24} y={24} width={124} height={116} rx={4} fill="#FBFAF6" />
            <Rect x={30} y={30} width={112} height={104} fill="#E3ECEF" />
            <Sun />
            <Path d="M30 114 C60 100 100 108 142 98 L142 134 L30 134 Z" fill="#A9C2B6" />
            <Path d="M86 30 V134" stroke="#FBFAF6" strokeWidth={4} />
            <Path d="M228 60 H322 M228 98 H322" stroke="#B79A84" strokeWidth={4} />
            <Path d="M234 58 v-20 h8 v20 z M246 58 v-24 h7 v24 z M258 58 v-18 h9 v18 z M288 96 v-22 h8 v22 z M300 96 v-18 h10 v18 z" fill="#D48C70" opacity={0.8} />
            <Path d="M270 58 v-16 h8 v16 z M240 96 v-20 h8 v20 z" fill="#6B8E78" opacity={0.8} />
            <Path d="M0 184 H340 V220 H0 Z" fill="#DCCFBF" />
            <Path d="M196 160 H330 V166 H196 Z M204 166 V184 M322 166 V184" stroke="#B79A84" strokeWidth={3} fill="#C9B29C" />
            <Path d="M300 160 h-18 l3 -14 h12 z" fill="#C98D70" />
            <Ellipse cx={291} cy={136} rx={5} ry={12} fill="#7FA08A" />
          </G>
        )}
        {place === 4 && (
          <G>
            <Rect width={340} height={220} fill="#E8F0EA" />
            <Sun />
            <Path d="M0 140 C20 112 52 112 66 132 C78 104 118 106 126 134 C140 116 170 118 176 138 L340 138 L340 220 L0 220 Z" fill="#A9C6AE" />
            <Path d="M220 136 C232 106 270 104 280 130 C292 112 326 114 340 132 L340 220 L220 220 Z" fill="#94B79C" />
            <Path d="M0 158 C110 148 230 160 340 150 L340 220 L0 220 Z" fill="#B9D3A9" />
            <Path d="M190 220 C200 196 236 180 340 170 L340 182 C250 192 220 204 214 220 Z" fill="#EEE3CC" />
            <Path d="M36 172 h46 v5 h-46 z M40 177 v10 M78 177 v10 M36 164 h46" stroke="#9C7A5E" strokeWidth={3} fill="#B79A84" />
            <G fill="#E9A58C">
              <Circle cx={300} cy={200} r={3} />
              <Circle cx={312} cy={196} r={3} />
              <Circle cx={20} cy={200} r={3} />
            </G>
          </G>
        )}
        {place === 5 && (
          <G>
            <Rect width={340} height={220} fill="#EAF0EC" />
            <Sun />
            <Path d="M0 120 C40 104 80 108 110 120 C150 100 200 104 230 118 C270 102 310 106 340 116 L340 140 L0 140 Z" fill="#A9C6AE" />
            <Path d="M0 140 H340 V220 H0 Z" fill="#C98D70" />
            <Path d="M20 150 H320 L336 214 H4 Z" fill="#7FA08A" opacity={0.85} />
            <Path d="M20 150 H320 L336 214 H4 Z M12 182 H328 M170 150 V214" stroke="#FBF7EE" strokeWidth={2} fill="none" />
            <Rect x={179} y={156} width={6} height={44} fill="#FBF7EE" opacity={0.6} />
            <Path d="M182 150 V202" stroke="#3E3A33" strokeWidth={2.4} />
          </G>
        )}

        <Circle cx={sun[0]} cy={sun[1]} r={mood === 0 ? 52 : 40} fill="url(#glow)" />
        {(mood === 0 || mood === 3) && (place === 0 || place === 2 || place === 4) && (
          <Path d="M96 50 q6 -6 12 0 q6 -6 12 0 M130 36 q5 -5 10 0 q5 -5 10 0" stroke="#6F6259" strokeWidth={1.6} fill="none" strokeLinecap="round" />
        )}

        <G transform={v === 1 ? 'translate(340 0) scale(-1 1)' : undefined}>
          {act === 4 && (
            <G transform={`translate(${mainX + 44} ${g}) scale(1.2)`}>
              <Path d="M-12 0 L0 -62 L12 0 M0 -62 L0 0" stroke="#9C7A5E" strokeWidth={2.4} fill="none" />
              <Rect x={-16} y={-70} width={32} height={28} rx={2} fill="#FBF7EE" stroke="#C9B8A6" />
              <Circle cx={-6} cy={-58} r={5} fill="#E9A58C" opacity={0.8} />
              <Circle cx={5} cy={-52} r={6} fill="#8DB29A" opacity={0.8} />
              <Circle cx={4} cy={-63} r={3} fill="#F6C46E" />
            </G>
          )}
          {act === 6 && (
            <G transform={`translate(${mainX - 40} ${g}) scale(1.2)`}>
              <Path d="M-18 -26 H18 V-22 H-18 Z M-14 -22 V0 M14 -22 V0" stroke="#9C7A5E" strokeWidth={3} fill="#B79A84" />
              <Path d="M-9 -38 h18 v10 a4 4 0 0 1 -4 4 h-10 a4 4 0 0 1 -4 -4 z" fill="#6F7F88" />
              <Path d="M-4 -44 q2 -6 0 -10 M3 -44 q2 -6 0 -10" stroke="#B9A898" strokeWidth={1.6} fill="none" strokeLinecap="round" />
            </G>
          )}
          {act === 9 && (
            <G transform={`translate(${mainX - 52} ${g}) scale(1.2)`}>
              <Path d="M0 0 V-14 M10 0 V-18 M20 0 V-12" stroke="#6B8E78" strokeWidth={2} />
              <Circle cx={0} cy={-16} r={4} fill="#E9A58C" />
              <Circle cx={10} cy={-20} r={4.5} fill="#F6C46E" />
              <Circle cx={20} cy={-14} r={4} fill="#C9A3D9" />
            </G>
          )}
          {act === 3 && <Circle cx={190} cy={g - 92} r={3.6} fill="#DDE36A" stroke="#B8BF4C" strokeWidth={0.8} />}
          {(act === 0 || act === 1) && (who === 0 || who === 1) && cnt > 0 && (
            <Path d={`M${mainX + 14} ${g - 28} Q${mainX + 20} ${g - 23} ${mainX + 26} ${g - 28}`} stroke="#F1CDB2" strokeWidth={3} fill="none" strokeLinecap="round" />
          )}

          {figs.map((f, i) => {
            const a = figAct(f.main);
            const up = a === 5 ? 'translate(0 2)' : a === 8 ? 'translate(0 -6)' : undefined;
            return (
              <G key={i} transform={`translate(${f.x} ${g}) scale(${f.s * K})`}>
                <Ellipse cx={0} cy={1} rx={13} ry={2.6} fill="#3E3A33" opacity={0.15} />
                {f.dog ? (
                  <G>
                    <Ellipse cx={0} cy={-10} rx={11} ry={6} fill="#B98A62" />
                    <Circle cx={11} cy={-17} r={5.5} fill="#B98A62" />
                    <Path d="M14 -21 l3 -5 l1 6 z" fill="#8C6446" />
                    <Path d="M-7 -5 V1 M-2 -5 V1 M4 -5 V1 M8 -5 V1" stroke="#8C6446" strokeWidth={2.4} strokeLinecap="round" />
                    <Path d="M-11 -12 q-6 -6 -4 -12" stroke="#B98A62" strokeWidth={2.4} fill="none" strokeLinecap="round" />
                  </G>
                ) : (
                  <G>
                    {a === 7 && f.main && <Rect x={-24} y={-2} width={48} height={4} rx={2} fill="#D48C70" opacity={0.8} />}
                    {a === 5 && <Path d="M-14 -14 H12 V0 H-14 Z" fill="#B79A84" />}
                    {a === 8 && (
                      <G stroke="#3E5A49" strokeWidth={2} fill="none">
                        <Circle cx={-15} cy={-10} r={10} />
                        <Circle cx={17} cy={-10} r={10} />
                        <Path d="M-15 -10 L-2 -12 L8 -26 L17 -10 M-2 -12 L-4 -24 M8 -26 L12 -30" />
                      </G>
                    )}
                    <Path d={LEGS[a] || 'M-4 0 L-1 -19 M4 0 L1 -19'} stroke={f.pants} strokeWidth={4.4} fill="none" strokeLinecap="round" strokeLinejoin="round" />
                    <G transform={up}>
                      {f.main && a === 1 && <Path d="M-15 -40 h7 v17 h-7 z" fill="#B8674B" />}
                      <Path d="M-9 -18 C-10 -34 -6 -41 0 -41 C6 -41 10 -34 9 -18 Z" fill={f.top} />
                      <Path d={ARMS[a] || 'M-7 -36 L-11 -22 M7 -36 L11 -22'} stroke={f.top} strokeWidth={3.8} fill="none" strokeLinecap="round" />
                      <Circle cx={0} cy={-49} r={8.2} fill="#F1CDB2" />
                      <Path d="M-8.4 -49 C-9 -59 9 -59 8.4 -49 C4 -54 -4 -54 -8.4 -49 Z" fill={f.hair} />
                      {a === 5 && <Path d="M3 -30 l7 -3 l7 3 v9 l-7 -3 l-7 3 z" fill="#FFF8EE" stroke="#C9B8A6" strokeWidth={1} />}
                      {a === 3 && (
                        <G>
                          <Path d="M18 -50 L22 -56" stroke="#5B4336" strokeWidth={2.2} />
                          <Ellipse cx={25} cy={-63} rx={5.5} ry={7.5} fill="none" stroke="#3E5A49" strokeWidth={2} />
                        </G>
                      )}
                      {f.main && a === 4 && <Path d="M18 -50 L24 -58" stroke="#5B4336" strokeWidth={2} />}
                      {f.main && a === 6 && <Path d="M17 -28 L22 -36" stroke="#9C7A5E" strokeWidth={2} />}
                      {f.main && a === 9 && (
                        <G>
                          <Path d="M15 -30 h10 v8 h-10 z" fill="#8DA6B8" />
                          <Path d="M25 -28 l8 -4" stroke="#8DA6B8" strokeWidth={2} />
                        </G>
                      )}
                    </G>
                    {f.main && a === 1 && <Path d="M12 -26 L17 1" stroke="#7A5A44" strokeWidth={2.2} strokeLinecap="round" />}
                    {a === 11 && <Path d="M-26 -20 q6 -4 13 0 q6 4 13 0 q6 -4 13 0 q6 4 13 0 V3 H-26 Z" fill="#9FC3C8" />}
                  </G>
                )}
              </G>
            );
          })}
        </G>

        {mood === 2 && (
          <G fill="#F2B48F">
            <Path d="M70 60 l3 -8 l3 8 l8 3 l-8 3 l-3 8 l-3 -8 l-8 -3 Z" opacity={0.85} />
            <Path d="M280 40 l2 -6 l2 6 l6 2 l-6 2 l-2 6 l-2 -6 l-6 -2 Z" opacity={0.7} />
          </G>
        )}
        <Rect width={340} height={220} fill={TINT[mood]} />
        <Rect width={340} height={220} fill={TOD[v]} />
      </Svg>
    </View>
  );
}
