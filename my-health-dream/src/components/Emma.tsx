// Emma, the pocket health coach. Drawn with shapes (no image files),
// so she stays sharp at any size and is easy to recolour.
// Poses:
//   0 listening with notebook   1 eyes closed, hands folded   2 offering warm water
//   3 smiling with a tick        4 resting with a warm cup
import React, { useEffect, useRef } from 'react';
import { Animated, Easing, View } from 'react-native';
import Svg, { Circle, Defs, Ellipse, G, Path, RadialGradient, Rect, Stop } from 'react-native-svg';
import { t } from '../i18n';

type Props = { pose?: 0 | 1 | 2 | 3 | 4; size?: number };

const HALO = ['#F3D9B8', '#CFE0D2', '#F3D9B8', '#F6D2BE', '#D9E2D4'];
const SKIN = '#F5D6BE';
const HAIR = '#5B4336';

export default function Emma({ pose = 0, size = 120 }: Props) {
  const h = Math.round(size * 1.1);
  const bob = useRef(new Animated.Value(0)).current;
  const hop = pose === 3;

  useEffect(() => {
    const dur = hop ? 1200 : pose === 4 || pose === 1 ? 3000 : 2000;
    const dist = hop ? -8 : -1.6;
    const anim = Animated.loop(
      Animated.sequence([
        Animated.timing(bob, { toValue: dist * (size / 200), duration: hop ? 300 : dur, easing: Easing.inOut(Easing.sin), useNativeDriver: true }),
        Animated.timing(bob, { toValue: 0, duration: hop ? 300 : dur, easing: Easing.inOut(Easing.sin), useNativeDriver: true }),
        ...(hop ? [Animated.delay(1800)] : []),
      ]),
    );
    anim.start();
    return () => anim.stop();
  }, [bob, hop, pose, size]);

  const groundCup = pose === 0 || pose === 1 || pose === 3;
  const eyesOpen = pose === 0 || pose === 2;
  const eyesClosed = pose === 1 || pose === 4;

  return (
    <View accessible accessibilityRole="image" accessibilityLabel={t.emmaPoses[pose]} style={{ width: size, height: h }}>
      {/* still layer: halo, shadow, cup on the ground */}
      <Svg width={size} height={h} viewBox="0 0 200 220" style={{ position: 'absolute' }}>
        <Defs>
          <RadialGradient id="halo" cx="50%" cy="50%" r="50%">
            <Stop offset="0" stopColor={HALO[pose]} stopOpacity={0.6} />
            <Stop offset="1" stopColor={HALO[pose]} stopOpacity={0} />
          </RadialGradient>
        </Defs>
        <Circle cx={100} cy={120} r={96} fill="url(#halo)" />
        <Ellipse cx={100} cy={208} rx={56} ry={7} fill="#5B4A3C" opacity={0.1} />
        {groundCup && (
          <G>
            <Path d="M156 182 Q158 176 162 180 Q166 184 164 176" stroke="#B9A898" strokeWidth={1.6} fill="none" strokeLinecap="round" opacity={0.6} />
            <Rect x={148} y={186} width={24} height={20} rx={6} fill="#FFF8EE" stroke="#C9B8A6" strokeWidth={1.3} />
            <Rect x={148} y={194} width={24} height={5} fill="#6B8E78" opacity={0.55} />
            <Path d="M172 190 q7 2 0 9" stroke="#C9B8A6" strokeWidth={1.6} fill="none" />
          </G>
        )}
      </Svg>

      {/* moving layer: Emma breathes and bobs gently */}
      <Animated.View style={{ position: 'absolute', transform: [{ translateY: bob }] }}>
        <Svg width={size} height={h} viewBox="0 0 200 220">
          {/* body: sage cardigan over a cream shirt */}
          <Path d="M56 204 C54 164 66 134 100 132 C134 134 146 164 144 204 Z" fill="#6B8E78" />
          <Path d="M88 134 L100 160 L112 134 Z" fill="#FFF6EA" />
          <Path d="M100 160 L100 204" stroke="#58776A" strokeWidth={1.2} opacity={0.6} />
          <Circle cx={104} cy={172} r={1.8} fill="#F4E9D8" />
          <Circle cx={104} cy={186} r={1.8} fill="#F4E9D8" />

          {/* head */}
          <Path d="M52 92 C50 52 76 38 100 38 C124 38 150 52 148 92 C148 110 142 124 134 126 L66 126 C58 124 52 110 52 92 Z" fill={HAIR} />
          <Circle cx={100} cy={90} r={44} fill={SKIN} />
          <Path d="M56 86 C58 56 80 44 100 44 C122 44 142 56 144 84 C128 82 112 72 104 58 C96 72 76 82 56 86 Z" fill={HAIR} />
          <Ellipse cx={132} cy={60} rx={8} ry={4.5} fill="#8DB29A" transform="rotate(-30 132 60)" />
          <Ellipse cx={139} cy={66} rx={6} ry={3.5} fill="#6B8E78" transform="rotate(20 139 66)" />

          {/* eyes */}
          {eyesOpen && (
            <G>
              <Ellipse cx={84} cy={98} rx={4.4} ry={4.6} fill="#3B2E28" />
              <Ellipse cx={116} cy={98} rx={4.4} ry={4.6} fill="#3B2E28" />
              <Circle cx={85.6} cy={96.4} r={1.3} fill="#FFFFFF" />
              <Circle cx={117.6} cy={96.4} r={1.3} fill="#FFFFFF" />
            </G>
          )}
          {eyesClosed && (
            <G stroke="#3B2E28" strokeWidth={2.4} fill="none" strokeLinecap="round">
              <Path d="M78 98 Q84 103 90 98" />
              <Path d="M110 98 Q116 103 122 98" />
            </G>
          )}
          {hop && (
            <G stroke="#3B2E28" strokeWidth={2.6} fill="none" strokeLinecap="round">
              <Path d="M78 100 Q84 92 90 100" />
              <Path d="M110 100 Q116 92 122 100" />
            </G>
          )}
          <Ellipse cx={73} cy={110} rx={7.5} ry={4.2} fill="#E59C84" opacity={0.5} />
          <Ellipse cx={127} cy={110} rx={7.5} ry={4.2} fill="#E59C84" opacity={0.5} />
          <Path
            d={hop ? 'M90 111 Q100 122 110 111 Z' : 'M94 112 Q100 117 106 112'}
            stroke="#7A4A3A"
            strokeWidth={2.2}
            fill={hop ? '#C9705A' : 'none'}
            strokeLinecap="round"
          />

          {/* notebook (listening, noting, celebrating) */}
          {(pose === 0 || pose === 3) && (
            <G>
              <G transform="rotate(-7 100 166)">
                <Rect x={76} y={146} width={48} height={38} rx={4} fill="#D48C70" />
                <Rect x={80} y={149} width={40} height={32} rx={2.5} fill="#FFF8EE" />
                {pose === 0 && (
                  <G stroke="#C9B8A6" strokeWidth={1.4} strokeLinecap="round">
                    <Path d="M85 157 H113" />
                    <Path d="M85 164 H109" />
                    <Path d="M85 171 H104" />
                  </G>
                )}
                {pose === 3 && (
                  <Path d="M89 165 L97 173 L112 155" stroke="#6B8E78" strokeWidth={4} fill="none" strokeLinecap="round" strokeLinejoin="round" />
                )}
              </G>
              <Circle cx={78} cy={176} r={7} fill={SKIN} />
              <Circle cx={124} cy={170} r={7} fill={SKIN} />
              <Path d="M126 168 L138 150" stroke={HAIR} strokeWidth={3} strokeLinecap="round" />
            </G>
          )}

          {/* hands folded (listening with eyes closed) */}
          {pose === 1 && (
            <G>
              <Ellipse cx={100} cy={174} rx={18} ry={9} fill={SKIN} />
              <Path d="M86 172 Q100 180 114 172" stroke="#E2B89C" strokeWidth={1.4} fill="none" />
            </G>
          )}

          {/* offering a cup of warm water */}
          {pose === 2 && (
            <G>
              <Path d="M128 150 C142 152 152 156 158 160" stroke="#6B8E78" strokeWidth={15} strokeLinecap="round" fill="none" />
              <Circle cx={161} cy={158} r={7.5} fill={SKIN} />
              <Path d="M156 128 Q160 120 164 126 Q168 132 166 120" stroke="#B9A898" strokeWidth={1.8} fill="none" strokeLinecap="round" opacity={0.7} />
              <Rect x={150} y={134} width={26} height={24} rx={6} fill="#FFF8EE" stroke="#C9B8A6" strokeWidth={1.3} />
              <Rect x={150} y={143} width={26} height={5} fill="#6B8E78" opacity={0.55} />
              <Circle cx={80} cy={180} r={7} fill={SKIN} />
            </G>
          )}

          {/* resting, both hands around the cup */}
          {pose === 4 && (
            <G>
              <Path d="M92 140 Q96 132 100 138 Q104 144 102 132" stroke="#B9A898" strokeWidth={1.8} fill="none" strokeLinecap="round" opacity={0.7} />
              <Rect x={86} y={148} width={28} height={26} rx={7} fill="#FFF8EE" stroke="#C9B8A6" strokeWidth={1.3} />
              <Rect x={86} y={158} width={28} height={5} fill="#6B8E78" opacity={0.55} />
              <Circle cx={84} cy={166} r={7} fill={SKIN} />
              <Circle cx={116} cy={166} r={7} fill={SKIN} />
            </G>
          )}

          {/* little sparkle when celebrating */}
          {hop && (
            <G>
              <Path d="M40 70 l3 -8 l3 8 l8 3 l-8 3 l-3 8 l-3 -8 l-8 -3 Z" fill="#D48C70" opacity={0.8} />
              <Path d="M160 52 l2 -6 l2 6 l6 2 l-6 2 l-2 6 l-2 -6 l-6 -2 Z" fill="#6B8E78" opacity={0.8} />
            </G>
          )}
        </Svg>
      </Animated.View>
    </View>
  );
}
