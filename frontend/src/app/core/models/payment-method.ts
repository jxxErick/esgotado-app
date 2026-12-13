export type PaymentMethod = 'PIX' | 'CARD';

export const PAYMENT_METHOD_LABELS: Readonly<Record<PaymentMethod, string>> = {
  PIX: 'Pix',
  CARD: 'Cartão',
};
