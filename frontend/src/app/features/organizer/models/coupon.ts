/** A discount coupon of one event, with the uses the orders have taken. */
export interface Coupon {
  readonly code: string;
  readonly percentOff: number;
  readonly maxUses: number;
  readonly used: number;
  readonly createdAt: string;
}

export interface NewCoupon {
  readonly code: string;
  readonly percentOff: number;
  readonly maxUses: number;
}
