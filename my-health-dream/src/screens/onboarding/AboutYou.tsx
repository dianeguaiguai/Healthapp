// ② About you: name, age, gender (all optional).
import React from 'react';
import { Text } from 'react-native';
import { Back, Block, Button, Cap, EmmaSays, Field, H1, LinkBtn, Pill, Pills, Progress, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { ageOptions } from '../../logic/vision';
import { useApp } from '../../state/store';
import { colors, fonts } from '../../theme';

const Label = ({ children }: { children: string }) => (
  <Text style={{ fontFamily: fonts.bold, fontSize: 13, color: colors.ink, marginTop: 4 }}>{children}</Text>
);

export default function AboutYou() {
  const { data, update, go } = useApp();
  const a = data.about;
  const set = (p: Partial<typeof a>) => update((d) => ({ ...d, about: { ...d.about, ...p } }));
  const ages = ageOptions(a);
  return (
    <Screen
      footer={
        <>
          <Button label={t.common.continue} onPress={() => go('guide')} />
          <LinkBtn label={t.common.skipForNow} onPress={() => go('guide')} />
        </>
      }
    >
      <Progress step={1} of={5} />
      <Back onPress={() => go('meet')} right={<LinkBtn label={t.common.skipForNow} onPress={() => go('guide')} style={{ paddingVertical: 0 }} />} />
      <H1>{t.about.title}</H1>
      <EmmaSays text={t.about.emma} />
      <Block>
        <Label>{t.about.name}</Label>
        <Field value={a.name} onChangeText={(v) => set({ name: v })} placeholder={t.about.namePh} accessibilityLabel={t.about.name} autoCapitalize="words" />
        <Label>{t.about.age}</Label>
        <Field
          value={a.age}
          onChangeText={(v) => {
            set({ age: v.replace(/[^0-9]/g, '').slice(0, 3) });
            // a new age changes the "When is this?" options, so clear that answer
            update((d) => ({ ...d, vision: { ...d.vision, age: undefined } }));
          }}
          placeholder={t.about.agePh}
          keyboardType="number-pad"
          accessibilityLabel={t.about.age}
          style={{ width: 140 }}
        />
        {ages ? <Cap>{t.about.ageHint(ages[0], ages[1], ages[2])}</Cap> : null}
        <Label>{t.about.gender}</Label>
        <Pills>
          {t.about.genders.map((g, i) => (
            <Pill key={g} small label={g} on={a.gender === i} onPress={() => set({ gender: a.gender === i ? null : i })} />
          ))}
        </Pills>
      </Block>
      <Cap>{t.about.optional}</Cap>
    </Screen>
  );
}
