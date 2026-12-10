// The app starts here: load fonts, load saved data, show the right screen.
import { DMSans_400Regular } from '@expo-google-fonts/dm-sans/400Regular';
import { DMSans_500Medium } from '@expo-google-fonts/dm-sans/500Medium';
import { DMSans_600SemiBold } from '@expo-google-fonts/dm-sans/600SemiBold';
import { Fraunces_500Medium } from '@expo-google-fonts/fraunces/500Medium';
import { Fraunces_600SemiBold } from '@expo-google-fonts/fraunces/600SemiBold';
import { useFonts } from 'expo-font';
import { StatusBar } from 'expo-status-bar';
import React from 'react';
import { BackHandler, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import TabBar from './src/components/TabBar';
import { GoalCard, GoalConfidence, GoalPlan, GoalStage, GoalWhy } from './src/screens/goal/GoalFlow';
import { GoalInput, Reflect } from './src/screens/goal/GoalInput';
import AboutYou from './src/screens/onboarding/AboutYou';
import MeetEmma from './src/screens/onboarding/MeetEmma';
import { Bridge, VisionQuestions, VisionResult } from './src/screens/onboarding/Vision';
import VoiceGuide from './src/screens/onboarding/VoiceGuide';
import Reel from './src/screens/other/Reel';
import ShareSummary from './src/screens/other/ShareSummary';
import MyPath from './src/screens/tabs/MyPath';
import Today from './src/screens/tabs/Today';
import WishJarTab from './src/screens/tabs/WishJarTab';
import Sheets from './src/sheets/Sheets';
import { AppProvider, Screen, useApp } from './src/state/store';
import { colors } from './src/theme';

export default function App() {
  const [fontsLoaded] = useFonts({
    Fraunces_500Medium,
    Fraunces_600SemiBold,
    DMSans_400Regular,
    DMSans_500Medium,
    DMSans_600SemiBold,
  });
  if (!fontsLoaded) return <View style={{ flex: 1, backgroundColor: colors.cream }} />;
  return (
    <SafeAreaProvider>
      <AppProvider>
        <StatusBar style="dark" />
        <Router />
      </AppProvider>
    </SafeAreaProvider>
  );
}

const SCREENS: Record<Screen, React.ComponentType> = {
  meet: MeetEmma,
  about: AboutYou,
  guide: VoiceGuide,
  questions: VisionQuestions,
  vision: VisionResult,
  bridge: Bridge,
  goalInput: GoalInput,
  reflect: Reflect,
  why: GoalWhy,
  stage: GoalStage,
  plan: GoalPlan,
  conf: GoalConfidence,
  card: GoalCard,
  today: Today,
  jar: WishJarTab,
  path: MyPath,
  reel: Reel,
  share: ShareSummary,
};

// Where the Android back button goes from each screen.
const BACK: Partial<Record<Screen, Screen>> = {
  about: 'meet', guide: 'about', questions: 'guide', vision: 'questions', bridge: 'vision',
  jar: 'today', path: 'today', reel: 'jar', share: 'jar',
};

function Router() {
  const { screen, go, flow, data } = useApp();

  React.useEffect(() => {
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      const to = BACK[screen];
      if (to) {
        go(to);
        return true;
      }
      return false;
    });
    return () => sub.remove();
  }, [screen, go]);

  // The per-goal screens need a goal in progress; if there is none, go home.
  const needsFlow = ['why', 'stage', 'plan', 'conf', 'card'].includes(screen);
  const safe: Screen = needsFlow && !flow ? (data.onboarded ? 'today' : 'goalInput') : screen;
  const Current = SCREENS[safe];
  const tabs = safe === 'today' || safe === 'jar' || safe === 'path';

  return (
    <View style={{ flex: 1, backgroundColor: colors.cream }}>
      <Current key={safe} />
      {tabs && <TabBar />}
      <Sheets />
    </View>
  );
}
