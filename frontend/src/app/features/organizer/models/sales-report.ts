export interface SeatTotals {
  readonly total: number;
  readonly available: number;
  readonly held: number;
  readonly sold: number;
}

export interface SectorSales {
  readonly sectorId: string;
  readonly name: string;
  readonly price: number;
  readonly seats: SeatTotals;
  readonly ticketsSold: number;
  readonly halfPriceTickets: number;
  readonly ticketRevenue: number;
  readonly serviceFees: number;
}

/** The sales panel of an event: seats by status and what the paid orders brought in (RF27). */
export interface SalesReport {
  readonly eventId: string;
  readonly title: string;
  readonly startsAt: string;
  readonly seats: SeatTotals;
  readonly confirmedOrders: number;
  readonly ticketsSold: number;
  readonly halfPriceTickets: number;
  readonly ticketRevenue: number;
  readonly serviceFees: number;
  readonly sectors: readonly SectorSales[];
}
