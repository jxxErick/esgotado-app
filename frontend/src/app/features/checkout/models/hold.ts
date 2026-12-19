import { PaymentMethod } from '../../../core/models/payment-method';
import { TicketType } from '../../../core/models/ticket-type';

export type HoldStatus = 'ACTIVE' | 'CONVERTED' | 'RELEASED' | 'EXPIRED';

/** What a seat costs as one ticket type, priced by the booking's own rules (RF12). */
export interface TicketOption {
  readonly type: TicketType;
  readonly unitPrice: number;
  readonly serviceFee: number;
  readonly total: number;
}

export interface HeldSeat {
  readonly seatId: string;
  readonly sectorName: string;
  readonly row: string;
  readonly number: number;
  readonly price: number;
  readonly options: readonly TicketOption[];
}

/** The coupon the booking priced every option with. */
export interface AppliedCoupon {
  readonly code: string;
  readonly percentOff: number;
}

export interface Hold {
  readonly holdId: string;
  readonly eventId: string;
  readonly status: HoldStatus;
  readonly expiresAt: string;
  readonly seats: readonly HeldSeat[];
  readonly total: number;
  /** Null unless the hold was asked for with a coupon. */
  readonly coupon: AppliedCoupon | null;
}

export interface PlaceOrderRequest {
  readonly holdId: string;
  readonly tickets: readonly { readonly seatId: string; readonly type: TicketType }[];
  readonly paymentMethod: PaymentMethod;
  readonly couponCode?: string;
}

/** Just what the checkout needs back from an order: where to go next. */
export interface PlacedOrder {
  readonly orderId: string;
  readonly holdId: string;
}
