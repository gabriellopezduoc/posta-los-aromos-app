import type {CSSProperties, ReactNode} from 'react';
import {Easing, interpolate, useCurrentFrame} from 'remotion';
import {C} from '../theme';

type Props = {
  readonly children: ReactNode;
  readonly delay?: number;
  readonly accent?: string;
  readonly style?: CSSProperties;
};

export const FadeCard: React.FC<Props> = ({
  children,
  delay = 0,
  accent = C.teal,
  style,
}) => {
  const frame = useCurrentFrame();
  const p = interpolate(frame, [delay, delay + 20], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.bezier(0.16, 1, 0.3, 1),
  });

  return (
    <div
      style={{
        opacity: p,
        translate: `${(1 - p) * 40}px 0`,
        background: `linear-gradient(135deg, ${C.card} 0%, ${C.bgSoft} 100%)`,
        border: `2px solid ${C.line}`,
        borderLeft: `7px solid ${accent}`,
        borderRadius: 26,
        padding: '26px 30px',
        ...style,
      }}
    >
      {children}
    </div>
  );
};
