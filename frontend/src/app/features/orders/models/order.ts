import { PaymentMethod } from '../../../core/models/payment-method';
import { TicketType } from '../../../core/models/ticket-type';

export type OrderStatus =
  'PENDING_PAYMENT' | 'CONFIRMED' | 'CANCELLED' | 'EXPIRED' | 'REFUND_PENDING' | 'REFUNDED';

export interface OrderItem {
  readonly seatId: string;
  readonly sectorName: string;
  readonly row: string;
  readonly number: number;
  readonly ticketType: TicketType;
  readonly unitPrice: number;
  readonly serviceFee: number;
  readonly total: number;
}

export interface Order {
  readonly orderId: string;
  readonly holdId: string;
  readonly eventId: string;
  readonly eventTitle: string;
  readonly startsAt: string;
  readonly status: OrderStatus;
  readonly paymentMethod: PaymentMethod;
  readonly totalAmount: number;
  /** The coupon the prices were taken with; null without one. */
  readonly couponCode: string | null;
  /** Where the tickets also go by e-mail; null when the login has no confirmed address. */
  readonly ticketEmail: string | null;
  readonly expiresAt: string;
  readonly createdAt: string;
  readonly confirmedAt: string | null;
  readonly items: readonly OrderItem[];
}

export const ORDER_STATUS: Readonly<
  Record<OrderStatus, { readonly label: string; readonly tone: string }>
> = {
  PENDING_PAYMENT: { label: 'Aguardando pagamento', tone: 'warning' },
  CONFIRMED: { label: 'Confirmado', tone: 'success' },
  CANCELLED: { label: 'Recusado', tone: 'danger' },
  EXPIRED: { label: 'Vencido', tone: 'muted' },
  REFUND_PENDING: { label: 'Estornando', tone: 'info' },
  REFUNDED: { label: 'Estornado', tone: 'info' },
};

/** The order still waits for something: the payment, or the money going back. */
export function isWaiting(status: OrderStatus): boolean {
  return status === 'PENDING_PAYMENT' || status === 'REFUND_PENDING';
}
