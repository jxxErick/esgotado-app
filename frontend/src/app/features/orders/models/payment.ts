import { PaymentMethod } from '../../../core/models/payment-method';

export type PaymentStatus =
  'PENDING' | 'AWAITING_PAYMENT' | 'APPROVED' | 'DECLINED' | 'CANCELLED' | 'EXPIRED' | 'REFUNDED';

/** The payment of an order, with the Pix copia e cola once the bank created the charge (RF13). */
export interface Payment {
  readonly paymentId: string;
  readonly orderId: string;
  readonly status: PaymentStatus;
  readonly method: PaymentMethod;
  readonly amount: number;
  readonly chargeId: string | null;
  readonly pixCopyPaste: string | null;
  readonly expiresAt: string | null;
  readonly approvedAt: string | null;
}
