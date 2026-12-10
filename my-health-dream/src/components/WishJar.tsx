// The glass jar with up to five paper cranes inside.
import React from 'react';
import Svg, { Defs, Ellipse, G, Path, RadialGradient, Rect, Stop } from 'react-native-svg';

const SPOTS: [number, number, number][] = [[70, 176, -8], [122, 182, 10], [96, 150, -14], [138, 146, 6], [74, 124, 12]];
const BODY = ['#E9A58C', '#F6C46E', '#8DB29A', '#C9A3D9', '#8DA6B8'];
const WING = ['#F7D2C2', '#FBE3B0', '#CFE0D2', '#E7D5EE', '#D6E1EA'];

export const Crane = ({ b, w }: { b: string; w: string }) => (
  <G>
    <Path d="M-16 4 L16 4 L6 11 L-8 11 Z" fill={b} />
    <Path d="M-12 4 L0 -16 L5 4 Z" fill={w} />
    <Path d="M3 4 L17 -11 L13 4 Z" fill={b} opacity={0.85} />
    <Path d="M-15 5 L-24 -6 L-20 -6 Z" fill={b} />
    <Path d="M15 5 L23 -3 L19 6 Z" fill={w} />
  </G>
);

export default function WishJar({ count, size = 200 }: { count: number; size?: number }) {
  const h = Math.round((size * 214) / 200);
  return (
    <Svg width={size} height={h} viewBox="0 0 200 214" accessibilityLabel={`Wish jar with ${count} paper cranes`}>
      <Defs>
        <RadialGradient id="jglow" cx="50%" cy="50%" r="50%">
          <Stop offset="0" stopColor="#F6C46E" stopOpacity={0.55} />
          <Stop offset="1" stopColor="#F6C46E" stopOpacity={0} />
        </RadialGradient>
      </Defs>
      <Ellipse cx={100} cy={204} rx={74} ry={8} fill="rgba(62,90,73,0.12)" />
      <Path d="M58 40 H142 V54 C170 64 178 90 178 120 V176 C178 196 160 204 140 204 H60 C40 204 22 196 22 176 V120 C22 90 30 64 58 54 Z" fill="#EAF1EE" opacity={0.75} stroke="#B9CCC3" strokeWidth={2.4} />
      <Rect x={52} y={22} width={96} height={22} rx={7} fill="#C9A27E" />
      <Path d="M54 34 H146" stroke="#A9825E" strokeWidth={2} />
      <Path d="M60 46 C52 52 48 60 46 70" stroke="#C9A27E" strokeWidth={2} fill="none" />
      <Ellipse cx={100} cy={150} rx={70} ry={56} fill="url(#jglow)" />
      {SPOTS.slice(0, Math.min(5, count)).map(([x, y, r], k) => (
        <G key={k} transform={`translate(${x} ${y}) rotate(${r})`}>
          <Crane b={BODY[k]} w={WING[k]} />
        </G>
      ))}
      <Path d="M40 84 C36 110 36 150 42 180" stroke="#FFFFFF" strokeWidth={5} fill="none" strokeLinecap="round" opacity={0.7} />
      <Path d="M160 100 C162 120 162 140 160 156" stroke="#FFFFFF" strokeWidth={3} fill="none" strokeLinecap="round" opacity={0.5} />
    </Svg>
  );
}
