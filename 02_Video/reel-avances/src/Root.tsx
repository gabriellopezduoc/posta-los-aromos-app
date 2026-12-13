import {Composition} from 'remotion';
import {ReelVideo} from './Video';
import {FPS, TOTAL_FRAMES} from './timing';

export const RemotionRoot: React.FC = () => {
  return (
    <Composition
      id="ReelAvances"
      component={ReelVideo}
      durationInFrames={TOTAL_FRAMES}
      fps={FPS}
      width={1080}
      height={1920}
    />
  );
};
