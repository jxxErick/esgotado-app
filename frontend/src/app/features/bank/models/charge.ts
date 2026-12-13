export type ChargeStatus = 'PENDING' | 'PAID' | 'DECLINED' | 'CANCELLED' | 'EXPIRED' | 'REFUNDED';

/** A charge of the simulated bank, as its app shows it to whoever has the Pix. */
export interface Charge {
  readonly chargeId: string;
  readonly reference: string;
  readonly method: 'PIX' | 'CARD';
  readonly amount: number;
  readonly status: ChargeStatus;
  readonly pixCopyPaste: string | null;
  readonly merchantName: string;
  readonly createdAt: string;
  readonly expiresAt: string | null;
  readonly paidAt: string | null;
}
