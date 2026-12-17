/** What the admin asks of the simulated bank (RF28). Shares go from 0 to 1; all zeros is a bank that behaves. */
export interface ChaosSettings {
  readonly latencyMs: number;
  readonly errorRate: number;
  readonly duplicateWebhooks: boolean;
  readonly webhookDelaySeconds: number;
  readonly cardDeclineRate: number;
}

/** The chaos mode in use, as the simulator answers it. */
export interface ChaosMode extends ChaosSettings {
  readonly active: boolean;
}

export const CALM: ChaosSettings = {
  latencyMs: 0,
  errorRate: 0,
  duplicateWebhooks: false,
  webhookDelaySeconds: 0,
  cardDeclineRate: 0,
};

/** The simulator's limits (docs/02-design.md §8). */
export const MAX_LATENCY_MS = 10_000;
export const MAX_WEBHOOK_DELAY_SECONDS = 1_800;
