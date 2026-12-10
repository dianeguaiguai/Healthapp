// The three tabs at the bottom: Today · Wish Jar · My Path.
import React from 'react';
import { Pressable, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Svg, { Path } from 'react-native-svg';
import { t } from '../i18n';
import { Screen, useApp } from '../state/store';
import { colors, fonts } from '../theme';

const TABS: { k: Screen; label: string; icon: string }[] = [
  { k: 'today', label: t.tabs.today, icon: 'M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4M12 8a4 4 0 1 0 0 8a4 4 0 0 0 0-8z' },
  { k: 'jar', label: t.tabs.jar, icon: 'M8 3h8M9 3v3c-3 1-4 3.5-4 7v5.5A2.5 2.5 0 0 0 7.5 21h9a2.5 2.5 0 0 0 2.5-2.5V13c0-3.5-1-6-4-7V3M9 14l3-3 1 3 3-2' },
  { k: 'path', label: t.tabs.path, icon: 'M4 20c3-1 4-5 8-6s5-5 8-8M18 4h3v3M4 20a1.5 1.5 0 1 0 0.01 0' },
];

export default function TabBar() {
  const { screen, go } = useApp();
  const ins = useSafeAreaInsets();
  return (
    <View
      accessibilityRole="tablist"
      style={{ position: 'absolute', left: 0, right: 0, bottom: 0, flexDirection: 'row', paddingTop: 8, paddingBottom: Math.max(ins.bottom, 12), paddingHorizontal: 24, backgroundColor: colors.cream, borderTopWidth: 1, borderTopColor: colors.line }}
    >
      {TABS.map((x) => {
        const on = screen === x.k;
        const c = on ? colors.deep : colors.mute;
        return (
          <Pressable key={x.k} accessibilityRole="tab" accessibilityState={{ selected: on }} onPress={() => go(x.k)} style={{ flex: 1, alignItems: 'center', gap: 3 }}>
            <Svg width={24} height={24} viewBox="0 0 24 24">
              <Path d={x.icon} stroke={c} strokeWidth={1.8} fill="none" strokeLinecap="round" strokeLinejoin="round" />
            </Svg>
            <Text style={{ fontFamily: on ? fonts.bold : fonts.medium, fontSize: 12, color: c }}>{x.label}</Text>
          </Pressable>
        );
      })}
    </View>
  );
}
