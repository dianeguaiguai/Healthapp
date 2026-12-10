// Colours, fonts and text sizes from the V7.2 design.
// Change a colour here and it changes everywhere in the app.

export const colors = {
  cream: '#FAF8F5', // page background
  paper: '#FFFDF9', // cards and fields
  sand: '#F4EFE7', // soft blocks
  sage: '#6B8E78',
  sageLight: '#E6EEE7',
  deep: '#3E5A49', // main buttons
  clay: '#D48C70',
  clayLight: '#F7E4DA',
  clayDark: '#9A5A40',
  ink: '#232725', // main text
  mute: '#6E736F', // small grey text
  line: 'rgba(35,39,37,0.12)',
  scrim: 'rgba(53,47,43,0.28)',
  white: '#FFFDF7',
  heart: '#E5566B',
};

// Goal colours (goal 1, goal 2, ...) and their soft backgrounds.
export const goalColors = ['#6B8E78', '#D48C70', '#8DA6B8', '#C9A55E', '#9C8BB0'];
export const goalSoft = ['#E6EEE7', '#F7E4DA', '#E3EAF0', '#F3EAD6', '#ECE7F2'];

// Font names are loaded in App.tsx.
export const fonts = {
  title: 'Fraunces_600SemiBold',
  serif: 'Fraunces_500Medium',
  body: 'DMSans_400Regular',
  medium: 'DMSans_500Medium',
  bold: 'DMSans_600SemiBold',
};

// Three levels of text, as in the V7 hierarchy.
export const type = {
  h1: { fontFamily: fonts.title, fontSize: 27, lineHeight: 32, color: colors.ink },
  l2: { fontFamily: fonts.medium, fontSize: 16.5, lineHeight: 23, color: colors.ink },
  l3: { fontFamily: fonts.medium, fontSize: 12.5, lineHeight: 17, color: colors.mute },
  body: { fontFamily: fonts.body, fontSize: 16, lineHeight: 23, color: colors.ink },
  cap: { fontFamily: fonts.body, fontSize: 12.5, lineHeight: 18, color: colors.mute },
  vision: { fontFamily: fonts.serif, fontSize: 18, lineHeight: 25, color: colors.deep },
};
