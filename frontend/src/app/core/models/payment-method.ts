export type PaymentMethod = 'PIX' | 'CARD';

export const PAYMENT_METHOD_LABELS: Readonly<Record<PaymentMethod, string>> = {
  PIX: 'Pix',
  CARD: 'Cartão',
};

/** The method inside a sentence: "Total pago no Pix", "Total pago no cartão". */
export const PAID_WITH: Readonly<Record<PaymentMethod, string>> = {
  PIX: 'no Pix',
  CARD: 'no cartão',
};
