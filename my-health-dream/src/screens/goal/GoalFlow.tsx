// ⑥ For each goal: Why → Where are you with it + how long → What and how →
// How sure are you → Goal card.
import React from 'react';
import { Pressable, Text, View } from 'react-native';
import { Back, Block, Button, Cap, Card, EmmaSays, Field, H1, L2, L3, LinkBtn, Option, Pill, Pills, Progress, Screen, Tag } from '../../components/ui';
import VisionPainting from '../../components/VisionPainting';
import { t } from '../../i18n';
import { dayKey, newId } from '../../logic/dates';
import { domain, shortName, stageLabel } from '../../logic/goals';
import { cap, low, you } from '../../logic/text';
import { buildVision } from '../../logic/vision';
import { useApp } from '../../state/store';
import { Goal, GoalDraft } from '../../state/types';
import { colors, fonts } from '../../theme';

const F = t.flow;

/** Shared helpers for the current goal being set up. */
function useFlow() {
  const app = useApp();
  const flow = app.flow!;
  const i = flow.index;
  const draft: GoalDraft = flow.drafts[i];
  const setDraft = (p: Partial<GoalDraft>) =>
    app.setFlow({ ...flow, drafts: flow.drafts.map((d, j) => (j === i ? { ...d, ...p } : d)) });
  const tag = F.tag(i + 1, flow.drafts.length, draft.name);
  const isEdit = flow.from === 'edit';
  return { ...app, flow, i, draft, setDraft, tag, isEdit };
}

const FlowBar = ({ pos }: { pos: number }) => <Progress step={pos} of={5} />;

export function GoalWhy() {
  const { data, go, draft, setDraft, tag, flow, i, setFlow, isEdit } = useFlow();
  const V = buildVision(data.vision, data.visionDrops, data.visionVariant, data.about);
  const why = draft.why || '';
  const ideas = why && !F.whyIdeas.includes(why) ? [why, ...F.whyIdeas] : F.whyIdeas;
  const back = () => {
    if (i > 0) { setFlow({ ...flow, index: i - 1 }); go('card'); }
    else go(isEdit ? 'jar' : 'reflect');
  };
  return (
    <Screen footer={<Button label={t.common.next} disabled={!why.trim()} onPress={() => go(isEdit ? 'plan' : 'stage')} />}>
      <FlowBar pos={0} />
      <Back onPress={back} />
      <Tag label={tag} />
      <H1>{F.whyTitle}</H1>
      <EmmaSays text={F.whyQ(low(you(draft.name)))} />
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, backgroundColor: colors.sand, borderRadius: 14, padding: 8, paddingRight: 12 }}>
        <VisionPainting scene={V.scene} width={74} radius={10} />
        <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 13, color: '#3E4440', lineHeight: 18 }}>{cap(V.short)}</Text>
      </View>
      <Field value={why} onChangeText={(v) => setDraft({ why: v })} placeholder={t.common.inYourOwnWords} accessibilityLabel={F.whyTitle} />
      <Block soft>
        <L3>{F.ideas}</L3>
        <Pills>
          {ideas.map((x) => (
            <Pill key={x} small label={x} on={why === x} onPress={() => setDraft({ why: x })} />
          ))}
        </Pills>
      </Block>
    </Screen>
  );
}

export function GoalStage() {
  const { go, draft, setDraft, tag } = useFlow();
  return (
    <Screen footer={<Button label={t.common.continue} disabled={!draft.stage} onPress={() => go('plan')} />}>
      <FlowBar pos={1} />
      <Back onPress={() => go('why')} />
      <Tag label={tag} />
      <H1>{F.stageTitle}</H1>
      <View style={{ gap: 10 }}>
        {F.stages.map((o) => (
          <Option key={o.key} title={o.t} on={draft.stage === o.key} onPress={() => setDraft({ stage: o.key })} />
        ))}
      </View>
      <Block>
        <L2>{F.howLong}</L2>
        <Pills>
          {F.windows.map((w, i) => (
            <Pill key={w} small label={w} on={draft.window === i} onPress={() => setDraft({ window: i })} />
          ))}
        </Pills>
        <Cap>{draft.window === undefined ? F.pickWindow : F.windowNotes[draft.window]}</Cap>
      </Block>
    </Screen>
  );
}

export function GoalPlan() {
  const { go, draft, setDraft, tag, extra, setExtra, isEdit } = useFlow();
  const hl = extra.hl as string | undefined;
  const dom = domain(draft.name + ' ' + (draft.action || ''));
  const gl = low(you(draft.name));
  const q = draft.stage === 'reengage' ? F.planQ.reengage(gl) : draft.stage === 'maint' ? F.planQ.maint() : F.planQ.other(gl);
  const ok = (['action', 'anchor', 'min'] as const).every((k) => (draft[k] || '').trim());
  return (
    <Screen footer={<Button label={t.common.next} disabled={!ok} onPress={() => { setExtra('hl', undefined); go('conf'); }} />}>
      <FlowBar pos={2} />
      <Back onPress={() => { setExtra('hl', undefined); go(isEdit ? 'why' : 'stage'); }} />
      <Tag label={tag} />
      <H1>{F.planTitle}</H1>
      <EmmaSays text={q} />
      {F.fields.map((f, idx) => {
        const ideas = t.ideas[f.k === 'action' ? domain(draft.name) : dom][idx];
        const val = draft[f.k] || '';
        return (
          <Block key={f.k} highlight={hl === f.k}>
            <L2 style={{ fontFamily: fonts.bold }}>{f.h}</L2>
            <L3 style={{ marginTop: -6 }}>{f.sub}</L3>
            <Field
              value={val}
              onChangeText={(v) => setDraft({ [f.k]: v })}
              placeholder={f.k === 'min' ? F.eg(low(t.ideas[dom][2][0])) : f.ph}
              accessibilityLabel={f.h}
            />
            <Pills>
              {ideas.map((x) => (
                <Pill key={x} small label={x} on={val === x} onPress={() => setDraft({ [f.k]: x })} />
              ))}
            </Pills>
          </Block>
        );
      })}
    </Screen>
  );
}

export function GoalConfidence() {
  const { go, draft, setDraft, tag, setExtra } = useFlow();
  const conf = draft.conf ?? 7;
  const low7 = conf < 7;
  return (
    <Screen footer={<Button label={F.saveCard} onPress={() => { if (draft.conf === undefined) setDraft({ conf }); go('card'); }} />}>
      <FlowBar pos={3} />
      <Back onPress={() => go('plan')} />
      <Tag label={tag} />
      <H1>{F.confTitle}</H1>
      <Card style={{ paddingVertical: 16, paddingHorizontal: 18 }}>
        <L3>{F.yourStep}</L3>
        <L2 style={{ marginTop: 4 }}>{`${draft.action || draft.name}, ${low(draft.anchor || F.defaults.anchor)}`}</L2>
      </Card>
      <View style={{ gap: 8 }}>
        <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'baseline' }}>
          <Text style={{ fontFamily: fonts.body, fontSize: 14, color: colors.mute }}>{F.oneToTen}</Text>
          <Text style={{ fontFamily: fonts.title, fontSize: 28, color: colors.ink }}>{conf}</Text>
        </View>
        {/* A tap-able 1-10 ruler (no extra slider library needed) */}
        <View style={{ flexDirection: 'row', justifyContent: 'space-between' }} accessibilityRole="adjustable" accessibilityLabel={`Confidence ${conf} out of 10`}>
          {Array.from({ length: 10 }, (_, k) => k + 1).map((n) => (
            <Pressable
              key={n}
              accessibilityRole="button"
              accessibilityLabel={String(n)}
              accessibilityState={{ selected: n === conf }}
              onPress={() => setDraft({ conf: n })}
              hitSlop={4}
              style={{ width: 28, height: 28, borderRadius: 14, alignItems: 'center', justifyContent: 'center', backgroundColor: n <= conf ? colors.deep : 'rgba(62,90,73,0.12)' }}
            >
              <Text style={{ fontFamily: fonts.bold, fontSize: 12, color: n <= conf ? colors.white : colors.deep }}>{n}</Text>
            </Pressable>
          ))}
        </View>
        <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
          <Cap>{F.notSure}</Cap>
          <Cap>{F.verySure}</Cap>
        </View>
      </View>
      <EmmaSays text={low7 ? F.confLow(conf) : F.confHigh(conf, Math.max(1, conf - 3))} />
      {low7 && (
        <Pills>
          <Pill small label={F.smaller} onPress={() => { setExtra('hl', 'min'); go('plan'); }} />
          <Pill small label={F.easier} onPress={() => { setExtra('hl', 'anchor'); go('plan'); }} />
        </Pills>
      )}
    </Screen>
  );
}

export function GoalCard() {
  const { data, update, go, draft, flow, i, setFlow, setTodayGoalId, setGoalText, setHeard } = useFlow();
  const full = {
    action: draft.action || draft.name,
    anchor: draft.anchor || F.defaults.anchor,
    min: draft.min || F.defaults.min,
    why: draft.why || F.defaults.why,
    conf: draft.conf ?? 7,
  };
  const last = i >= flow.drafts.length - 1;
  const label = !last ? F.nextGoal(i + 2, flow.drafts.length) : flow.from === 'edit' ? F.saveChanges : F.goToday;

  const finish = () => {
    if (!last) {
      setFlow({ ...flow, index: i + 1 });
      go('why');
      return;
    }
    if (flow.from === 'edit') {
      update((d) => ({
        ...d,
        goals: d.goals.map((g) => {
          if (g.id !== flow.editId) return g;
          const x = flow.drafts[0];
          return { ...g, action: x.action || g.action, anchor: x.anchor || g.anchor, min: x.min || g.min, why: x.why || g.why, conf: x.conf ?? g.conf };
        }),
      }));
      setFlow(null);
      go('jar');
      return;
    }
    const today = dayKey();
    const made: Goal[] = flow.drafts.map((x, k) => ({
      id: newId(),
      name: shortName(x.name),
      action: x.action || x.name,
      anchor: x.anchor || F.defaults.anchor,
      min: x.min || F.defaults.min,
      why: x.why || '',
      conf: x.conf ?? 7,
      stage: x.stage || 'prep',
      window: x.window ?? 2,
      started: today,
      color: (data.goals.length + data.paused.length + data.completed.length + k) % 5,
      log: {},
    }));
    const whys = made.map((g) => g.why).filter(Boolean);
    update((d) => ({
      ...d,
      onboarded: true,
      goals: [...d.goals, ...made],
      profile: { ...d.profile, why: [...(d.profile.why || []), ...whys.filter((w) => !(d.profile.why || []).includes(w))] },
    }));
    setTodayGoalId(made[0].id);
    setFlow(null);
    setGoalText('');
    setHeard(null);
    go('today');
  };

  return (
    <Screen
      footer={
        <>
          <Button label={label} onPress={finish} />
          <LinkBtn label={F.changeSomething} onPress={() => go('plan')} />
        </>
      }
    >
      <H1 style={{ marginTop: 14 }}>{F.cardTitle}</H1>
      <Card>
        <Tag label={stageLabel(draft.stage || 'prep') + ' · ' + draft.name} />
        <Text style={{ fontFamily: fonts.serif, fontSize: 24, lineHeight: 29, color: colors.ink, marginTop: 10, marginBottom: 12 }}>{full.action}</Text>
        <CardRow k={F.rows.why} v={full.why} />
        <CardRow k={F.rows.when} v={full.anchor} />
        <CardRow k={F.rows.hard} v={full.min} />
        <CardRow k={F.rows.window} v={draft.window === undefined ? F.windowCard[2] : F.windowCard[draft.window]} />
        <CardRow k={F.rows.sure} v={F.outOf10(full.conf)} />
      </Card>
      <EmmaSays pose={3} text={F.cardLine(low(full.action), low(full.anchor), low(full.min))} />
    </Screen>
  );
}

export const CardRow = ({ k, v }: { k: string; v: string }) => (
  <View style={{ flexDirection: 'row', gap: 10, paddingVertical: 10, borderTopWidth: 1, borderTopColor: colors.line }}>
    <Text style={{ width: 82, fontFamily: fonts.body, fontSize: 13, color: colors.mute }}>{k}</Text>
    <Text style={{ flex: 1, fontFamily: fonts.body, fontSize: 15, lineHeight: 21, color: colors.ink }}>{v}</Text>
  </View>
);
