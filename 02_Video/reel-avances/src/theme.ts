import {loadFont} from '@remotion/google-fonts/Inter';
import {loadFont as loadMono} from '@remotion/google-fonts/JetBrainsMono';

export const {fontFamily: SANS} = loadFont('normal', {
  weights: ['400', '500', '600', '700', '800'],
  subsets: ['latin'],
});

export const {fontFamily: MONO} = loadMono('normal', {
  weights: ['400', '700'],
  subsets: ['latin'],
});

export const C = {
  bg: '#070D18',
  bgSoft: '#0D1728',
  card: '#12213A',
  line: '#27405F',
  text: '#EAF2FF',
  muted: '#9FB3CC',
  teal: '#2DD4BF',
  blue: '#60A5FA',
  yellow: '#FBBF24',
  pink: '#F472B6',
  green: '#4ADE80',
  red: '#FB7185',
} as const;

export const PAD = 80;
