# My Health Dream

A pocket health coach app with Emma, built from the approved **V7.2 design**.
It is an [Expo](https://expo.dev) app (React Native + TypeScript), so the same code runs on iPhone and Android.

Everything stays on the phone. There are no accounts and no server.

---

## Try it on your phone (about 10 minutes the first time)

You only need to do steps 1 and 2 once.

**1. Install Node.js on your computer**
Download the "LTS" version from <https://nodejs.org> and install it like any other program.

**2. Install the Expo Go app on your phone**
Search for "Expo Go" in the App Store (iPhone) or Google Play (Android).

**3. Open a Terminal in this folder**
On a Mac: open the Terminal app, type `cd ` (with a space), drag the `my-health-dream` folder into the window, and press Enter.

**4. Install the app's building blocks** (only the first time, or after the code changes)

```
npm install
```

**5. Start the app**

```
npx expo start
```

A big QR code appears in the Terminal.

**6. Open it on your phone**
- iPhone: open the normal Camera app, point it at the QR code, and tap the "Open in Expo Go" banner.
- Android: open Expo Go and tap "Scan QR code".

Your phone and computer need to be on the **same Wi-Fi**. If the phone can't connect, stop the app with `Ctrl + C` and start it with `npx expo start --tunnel` instead.

When you save a change to any file, the app on your phone reloads by itself.

**See it in a web browser instead:** run `npm run web`. Good for a quick look; the phone is the real experience (voice, photos and the share sheet work best there).

**Start over while testing:** on the Today tab, press and hold Emma's picture (top right) for 2 seconds.

---

## What's in the app

| Part | What it does |
|---|---|
| ① Meet Emma | Emma introduces herself; you pick how she talks (gentle, practical, encouraging). "What I don't do" explains the scope (no diagnosis or treatment). |
| ② About you | Name, age, gender. All optional. Age gives the "At 50 / 55 / 70" choices later. |
| ③ Visioning | A 30-second guided moment read aloud by the phone's voice (female or male) over soft background music, with captions and a mute button. It plays even when the iPhone's silent switch is on. Then 5 quick questions (when, where, doing what, with whom, how you feel), each with "+ My own". |
| Your health vision | A painted scene and one clean sentence built from your words (typos and repeated words are tidied up). Tap × on a tag if Emma got something wrong, or Repaint for another light. Includes the AI image prompt for later. |
| ⑤ Goals | Say it in your own words, or start from the 5 IFM areas (Sleep & Relaxation, Exercise & Movement, Nutrition, Stress, Relationships). Emma reflects back and **asks before splitting** into several goals ("It's one goal" / "It's actually two" / "Let me rewrite"). |
| ⑥ Per goal | Why it matters → where you are with it (stage of change) + how long to try → what, when, and the hard-day minimum → how sure are you (1 to 10; below 7 offers to make it smaller) → your goal card. |
| Today tab | Your goal, "Done today ✓" or "Not yet, or it's hard". Emma reflects without judging and offers the minimum. Add a moment (photo, 10-second video, or just words). One small question a day (15 cards) that builds "My Inner Resources". Apple Health banner. |
| Wish Jar tab | Each completed goal becomes a paper crane. Five cranes = add a new wish to your vision (it becomes Dream #2 on My Path). Journey reel, gratitude notes, private moments, all goals (active, paused, completed) with stages and weekly counts, Sunday look-back, and "Share a summary with my coach". |
| My Path tab | Your vision (and later dreams), your strengths, values and reasons, and a path map showing where each goal is on the five stops: Thinking about it → Getting ready → Doing it → Making it stick → Part of me. |

## Not built yet (on purpose)

These are shown in the design but need extra setup or a decision first:

- **Apple Health syncing.** The banner asks and remembers your choice, but real syncing needs a "development build" (Expo Go can't read Apple Health).
- **Lock-screen nudges** (Emma's reminder notifications). Next step: add `expo-notifications`.
- **Your own recorded voice** for the visioning guide. When you have the recording, it can replace the phone voice.
- **AI painting and AI clean-up of the vision.** Right now simple English rules do the clean-up and the picture is drawn from shapes. The AI prompt is ready on the vision screen.
- **"Save the journey as a video".**
- **French and Chinese.** All English text is already in one file, ready to translate (see below).

---

## Where things live

```
my-health-dream/
├── App.tsx                 Starts the app and picks which screen to show
├── app.json                App name, icon, permissions
└── src/
    ├── i18n/en.ts          ★ ALL the English text (Emma's lines, buttons, questions, daily cards)
    ├── theme.ts            ★ Colours and fonts
    ├── state/
    │   ├── types.ts        What the app saves (goals, moments, vision answers...)
    │   └── store.tsx       Saving on the phone, and moving between screens
    ├── logic/
    │   ├── vision.ts       Turns your 5 answers into the picture and the vision sentence
    │   ├── goals.ts        Splits a sentence into goals, stages, weekly counts
    │   ├── dates.ts        Date helpers
    │   └── media.ts        Picking a photo or video for a moment
    ├── components/
    │   ├── Emma.tsx        Emma, drawn with shapes, 5 poses, breathing gently
    │   ├── VisionPainting.tsx  The 6 vision scenes with people, dog, mood and light
    │   ├── WishJar.tsx     The jar and paper cranes
    │   ├── ui.tsx          Buttons, pills, cards, Emma's speech bubble
    │   └── TabBar.tsx      Today · Wish Jar · My Path
    ├── screens/
    │   ├── onboarding/     Meet Emma, About you, voice guide, vision questions and result
    │   ├── goal/           Goal input, "Did I hear you right?", why / stage / plan / confidence / card
    │   ├── tabs/           Today, Wish Jar, My Path
    │   └── other/          Journey reel, share summary
    └── sheets/Sheets.tsx   The panels that slide up (add goal, add moment, stage info, new crane, new wish)
```

★ = the two files you are most likely to edit.

### Change a sentence Emma says

Open `src/i18n/en.ts`, find the sentence, change the words between the quotes, save. Leave the bits like `${name}` alone: they are where the app fills in your words.

### Change a colour

Open `src/theme.ts` and change the colour code, for example `deep: '#3E5A49'`.

### Add French or Chinese later

1. Copy `src/i18n/en.ts` to `src/i18n/fr.ts` (or `zh-Hans.ts`, `zh-Hant.ts`).
2. Translate the text, keeping the names on the left (like `title:`) the same.
3. In `src/i18n/index.ts`, add the new language and switch `current` to it.

Note: the rules that tidy up typed answers in `src/logic/vision.ts` and `src/logic/goals.ts` are written for English. Other languages will need their own rules (or an AI model).

---

## For developers

- Expo SDK 58, React Native 0.88, TypeScript (strict). Runs in Expo Go.
- Dependencies are kept small: `react-native-svg` (drawings), `@react-native-async-storage/async-storage` (saving), `expo-speech` + `expo-audio` (voice guide and its music, `assets/audio/ambient-pad.wav`), `expo-image-picker` + `expo-file-system` (moments), `expo-font` + two Google fonts (Fraunces, DM Sans), `react-native-safe-area-context`. `react-dom` and `react-native-web` are only for `npm run web`.
- No router library: one `screen` value in `src/state/store.tsx` decides what is shown (see `AGENTS.md`).
- Check the code: `npm run typecheck`.
- Saved data key: `my-health-dream/v1` in AsyncStorage. Moment photos are copied into the app's documents folder under `moments/`.
