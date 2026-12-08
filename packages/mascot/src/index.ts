/** Zu's pose catalogue. Framework-free so web, mobile and tooling can share it. */

export const ZU_WIDTHS = [256, 512, 960] as const;

export const ZU_POSES = {
  default: { use: 'Brand presence, about pages, headers' },
  welcome: { use: 'Sign-up, first run, onboarding' },
  thinking: { use: 'AI is composing or analysing' },
  working: { use: 'A longer task is running: publishing, importing' },
  celebrating: { use: 'A milestone: first post, first customer inquiry' },
  success: { use: 'A task finished: saved, published, verified' },
  curious: { use: 'Search, discovery, no results for a query' },
  explaining: { use: 'Tips, feature introductions, support' },
  empty: { use: 'A page with nothing in it yet' },
  loading: { use: 'Waiting for a screen' },
} as const;

export type ZuPose = keyof typeof ZU_POSES;

export function zuSrc(pose: ZuPose, width: (typeof ZU_WIDTHS)[number], basePath = '/mascot'): string {
  return `${basePath.replace(/\/$/, '')}/zu-${pose}-${width}.webp`;
}

export function zuSrcSet(pose: ZuPose, basePath?: string): string {
  return ZU_WIDTHS.map((w) => `${zuSrc(pose, w, basePath)} ${w}w`).join(', ');
}
