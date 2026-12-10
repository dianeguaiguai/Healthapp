// ① Meet Emma and choose how she talks.
import React, { useState } from 'react';
import { View } from 'react-native';
import Emma from '../../components/Emma';
import { Block, Bubble, Button, Cap, Fold, H1, L2, Option, Progress, Screen } from '../../components/ui';
import { t } from '../../i18n';
import { useApp } from '../../state/store';

export default function MeetEmma() {
  const { data, update, go } = useApp();
  const [scope, setScope] = useState(false);
  const style = data.coachStyle;
  return (
    <Screen footer={<Button label={t.common.continue} disabled={style === null} onPress={() => go('about')} />}>
      <Progress step={0} of={5} />
      <View style={{ alignItems: 'center', gap: 10, marginTop: 4 }}>
        <Emma pose={0} size={132} />
        <H1 center>{t.meet.title}</H1>
        <Bubble text={t.meet.intro} center tail="top" />
      </View>
      <Block>
        <L2>{t.meet.styleQ}</L2>
        <View style={{ gap: 10 }}>
          {t.meet.styles.map((o, i) => (
            <Option key={i} title={o.t} sub={o.d} on={style === i} onPress={() => update((d) => ({ ...d, coachStyle: i }))} />
          ))}
        </View>
      </Block>
      <Fold title={t.meet.scopeTitle} open={scope} onToggle={() => setScope(!scope)}>
        <Cap style={{ fontSize: 14, lineHeight: 21, color: '#3E4440' }}>{t.meet.scopeText}</Cap>
      </Fold>
    </Screen>
  );
}
