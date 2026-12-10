// Small building blocks used on every screen: buttons, pills, cards,
// Emma's speech bubble, text fields, the progress bar and the screen frame.
import React from 'react';
import {
  KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleProp, StyleSheet, Text, TextInput, TextInputProps,
  TextStyle, View, ViewStyle,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { colors, fonts, type } from '../theme';
import { t } from '../i18n';
import Emma from './Emma';

// ── Text
export const H1 = ({ children, center, style }: { children: React.ReactNode; center?: boolean; style?: StyleProp<TextStyle> }) => (
  <Text accessibilityRole="header" style={[type.h1, center && { textAlign: 'center' }, style]}>{children}</Text>
);
export const L2 = ({ children, style, center }: { children: React.ReactNode; style?: StyleProp<TextStyle>; center?: boolean }) => (
  <Text style={[type.l2, center && { textAlign: 'center' }, style]}>{children}</Text>
);
export const L3 = ({ children, style }: { children: React.ReactNode; style?: StyleProp<TextStyle> }) => <Text style={[type.l3, style]}>{children}</Text>;
export const Cap = ({ children, style, center }: { children: React.ReactNode; style?: StyleProp<TextStyle>; center?: boolean }) => (
  <Text style={[type.cap, center && { textAlign: 'center' }, style]}>{children}</Text>
);

// ── Screen frame: safe area, scrolling body, sticky footer
type ScreenProps = {
  children: React.ReactNode;
  footer?: React.ReactNode;
  tabs?: boolean; // leaves room for the tab bar
  dark?: boolean;
  scroll?: boolean;
};
export function Screen({ children, footer, tabs, dark, scroll = true }: ScreenProps) {
  const ins = useSafeAreaInsets();
  const bg = dark ? '#2E2A27' : colors.cream;
  const body = (
    <View style={{ gap: 16, paddingHorizontal: 24, paddingTop: ins.top + 14, paddingBottom: footer ? 12 : tabs ? 110 : ins.bottom + 24 }}>
      {children}
    </View>
  );
  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: bg }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      {scroll ? (
        <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ flexGrow: 1 }} showsVerticalScrollIndicator={false}>
          {body}
        </ScrollView>
      ) : (
        <View style={{ flex: 1 }}>{body}</View>
      )}
      {footer ? (
        <View style={{ paddingHorizontal: 24, paddingTop: 10, paddingBottom: ins.bottom + 14, gap: 6, backgroundColor: bg }}>{footer}</View>
      ) : null}
    </KeyboardAvoidingView>
  );
}

// ── Buttons
type BtnProps = { label: string; onPress?: () => void; disabled?: boolean; small?: boolean; style?: StyleProp<ViewStyle> };
export const Button = ({ label, onPress, disabled, small, style }: BtnProps) => (
  <Pressable
    accessibilityRole="button"
    accessibilityState={{ disabled: !!disabled }}
    disabled={disabled}
    onPress={onPress}
    style={({ pressed }) => [s.btn, small && s.btnSm, disabled && s.btnOff, pressed && { opacity: 0.85 }, style]}
  >
    <Text style={[s.btnTx, small && { fontSize: 15 }]}>{label}</Text>
  </Pressable>
);
export const Ghost = ({ label, onPress, style }: BtnProps) => (
  <Pressable accessibilityRole="button" onPress={onPress} style={({ pressed }) => [s.ghost, pressed && { opacity: 0.7 }, style]}>
    <Text style={s.ghostTx}>{label}</Text>
  </Pressable>
);
export const LinkBtn = ({ label, onPress, style, color }: { label: string; onPress: () => void; style?: StyleProp<ViewStyle>; color?: string }) => (
  <Pressable accessibilityRole="button" onPress={onPress} hitSlop={8} style={[{ paddingVertical: 8, alignSelf: 'center' }, style]}>
    <Text style={[s.link, color ? { color } : null]}>{label}</Text>
  </Pressable>
);
export const Back = ({ onPress, right }: { onPress: () => void; right?: React.ReactNode }) => (
  <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' }}>
    <Pressable accessibilityRole="button" onPress={onPress} hitSlop={10} style={{ paddingVertical: 4 }}>
      <Text style={{ fontFamily: fonts.body, fontSize: 13, color: colors.mute }}>{t.common.back}</Text>
    </Pressable>
    {right}
  </View>
);

// ── Pills and options
export const Pill = ({ label, on, onPress, small, dashed, style }: { label: string; on?: boolean; onPress: () => void; small?: boolean; dashed?: boolean; style?: StyleProp<ViewStyle> }) => (
  <Pressable
    accessibilityRole="button"
    accessibilityState={{ selected: !!on }}
    onPress={onPress}
    style={[s.pill, small && s.pillSm, on && s.pillOn, dashed && s.pillDash, style]}
  >
    <Text style={[s.pillTx, small && { fontSize: 14 }, on && { fontFamily: fonts.bold }, dashed && { color: colors.mute }]}>{label}</Text>
  </Pressable>
);
export const Pills = ({ children, center }: { children: React.ReactNode; center?: boolean }) => (
  <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, justifyContent: center ? 'center' : 'flex-start' }}>{children}</View>
);
export const Option = ({ title, sub, on, onPress }: { title: string; sub?: string; on?: boolean; onPress: () => void }) => (
  <Pressable accessibilityRole="radio" accessibilityState={{ checked: !!on }} onPress={onPress} style={[s.opt, on && s.optOn]}>
    <Text style={{ fontFamily: fonts.bold, fontSize: 16, color: colors.ink }}>{title}</Text>
    {sub ? <Text style={{ fontFamily: fonts.body, fontSize: 12.5, color: colors.mute, marginTop: 2, lineHeight: 17 }}>{sub}</Text> : null}
  </Pressable>
);

// ── Cards and blocks
export const Card = ({ children, style }: { children: React.ReactNode; style?: StyleProp<ViewStyle> }) => <View style={[s.card, style]}>{children}</View>;
export const Block = ({ children, soft, highlight, style }: { children: React.ReactNode; soft?: boolean; highlight?: boolean; style?: StyleProp<ViewStyle> }) => (
  <View style={[s.block, soft && s.blockSoft, highlight && s.blockHl, style]}>{children}</View>
);
export const Tag = ({ label, bg, color }: { label: string; bg?: string; color?: string }) => (
  <View style={[s.tag, bg ? { backgroundColor: bg } : null]}>
    <Text style={[s.tagTx, color ? { color } : null]}>{label}</Text>
  </View>
);

// ── Emma speaking
export const Bubble = ({ text, center, tail }: { text: string; center?: boolean; tail?: 'top' }) => (
  <View style={[s.bub, tail === 'top' && { marginTop: 4 }]}>
    <Text style={[type.body, center && { textAlign: 'center' }]}>{text}</Text>
  </View>
);
export const EmmaSays = ({ text, pose = 0 }: { text: string; pose?: 0 | 1 | 2 | 3 | 4 }) => (
  <View style={{ flexDirection: 'row', gap: 10, alignItems: 'flex-start' }}>
    <View style={s.ava}>
      <Emma pose={pose} size={58} />
    </View>
    <View style={[s.bub, { flex: 1 }]}>
      <Text style={s.who}>{t.common.emma}</Text>
      <Text style={type.body}>{text}</Text>
    </View>
  </View>
);

// ── Inputs
export const Field = (p: TextInputProps & { small?: boolean }) => (
  <TextInput
    placeholderTextColor="#8A8F8B"
    {...p}
    style={[s.field, p.small && { height: 48, fontSize: 15.5 }, p.style]}
  />
);

// ── Progress dots at the top of onboarding
export const Progress = ({ step, of }: { step: number; of: number }) => (
  <View style={{ flexDirection: 'row', gap: 6 }} accessibilityLabel={`Step ${step + 1} of ${of}`}>
    {Array.from({ length: of }, (_, i) => (
      <View key={i} style={{ flex: 1, height: 3, borderRadius: 2, backgroundColor: i <= step ? colors.sage : 'rgba(62,90,73,0.14)' }} />
    ))}
  </View>
);

// ── Fold (tap to open)
export const Fold = ({ title, right, open, onToggle, children }: { title: string; right?: string; open: boolean; onToggle: () => void; children: React.ReactNode }) => (
  <View style={{ borderRadius: 16, backgroundColor: colors.sand }}>
    <Pressable accessibilityRole="button" accessibilityState={{ expanded: open }} onPress={onToggle} style={s.foldH}>
      <Text style={{ fontFamily: fonts.bold, fontSize: 14, color: colors.ink }}>{title}</Text>
      <Text style={type.l3}>{right ?? (open ? '⌃' : '⌄')}</Text>
    </Pressable>
    {open ? <View style={{ paddingHorizontal: 16, paddingBottom: 14, gap: 8 }}>{children}</View> : null}
  </View>
);

export const Row = ({ children, style }: { children: React.ReactNode; style?: StyleProp<ViewStyle> }) => (
  <View style={[{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', gap: 8 }, style]}>{children}</View>
);

export const s = StyleSheet.create({
  btn: { height: 56, borderRadius: 28, backgroundColor: colors.deep, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 18 },
  btnSm: { height: 46 },
  btnOff: { backgroundColor: 'rgba(62,90,73,0.22)' },
  btnTx: { fontFamily: fonts.bold, fontSize: 17, color: colors.white },
  ghost: { height: 48, borderRadius: 24, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.paper, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 16 },
  ghostTx: { fontFamily: fonts.medium, fontSize: 15, color: colors.ink },
  link: { fontFamily: fonts.body, fontSize: 14, color: colors.mute, textDecorationLine: 'underline' },
  pill: { minHeight: 46, paddingHorizontal: 18, borderRadius: 23, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.paper, justifyContent: 'center' },
  pillSm: { minHeight: 38, paddingHorizontal: 13, paddingVertical: 7 },
  pillOn: { backgroundColor: colors.sageLight, borderWidth: 2, borderColor: colors.sage },
  pillDash: { borderStyle: 'dashed' },
  pillTx: { fontFamily: fonts.body, fontSize: 15, color: colors.ink },
  opt: { padding: 15, borderRadius: 18, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.paper },
  optOn: { borderWidth: 2, borderColor: colors.sage, backgroundColor: '#F2F6F1', padding: 14 },
  card: { backgroundColor: colors.paper, borderWidth: 1, borderColor: colors.line, borderRadius: 24, padding: 20, shadowColor: '#3E5A49', shadowOpacity: 0.12, shadowRadius: 14, shadowOffset: { width: 0, height: 8 }, elevation: 2 },
  block: { gap: 10, backgroundColor: colors.paper, borderWidth: 1, borderColor: colors.line, borderRadius: 20, padding: 16 },
  blockSoft: { backgroundColor: colors.sand, borderColor: 'transparent', gap: 8 },
  blockHl: { borderWidth: 2, borderColor: colors.clay, padding: 15 },
  tag: { alignSelf: 'flex-start', backgroundColor: colors.sageLight, borderRadius: 10, paddingHorizontal: 9, paddingVertical: 3 },
  tagTx: { fontFamily: fonts.bold, fontSize: 12, color: colors.deep },
  bub: { backgroundColor: colors.paper, borderWidth: 1, borderColor: colors.line, borderRadius: 20, paddingVertical: 12, paddingHorizontal: 16 },
  who: { fontFamily: fonts.bold, fontSize: 11.5, color: colors.sage, marginBottom: 2 },
  ava: { width: 46, height: 46, borderRadius: 23, backgroundColor: colors.sageLight, overflow: 'hidden', alignItems: 'center' },
  field: { height: 52, paddingHorizontal: 18, borderRadius: 18, borderWidth: 1.5, borderColor: 'rgba(62,90,73,0.3)', backgroundColor: colors.paper, fontFamily: fonts.body, fontSize: 16, color: colors.ink },
  foldH: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', paddingVertical: 12, paddingHorizontal: 16 },
});
