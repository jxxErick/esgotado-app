import { Routes } from '@angular/router';
import { requireRole } from './core/auth/role.guard';

/** The screens of docs/02-design.md §11; each page loads on its own. */
export const routes: Routes = [
  {
    path: '',
    title: 'Esgotado',
    loadComponent: () =>
      import('./features/showcase/pages/showcase-page').then((page) => page.ShowcasePage),
  },
  {
    path: 'eventos/:id/fila',
    title: 'Fila virtual | Esgotado',
    canActivate: [requireRole('customer')],
    loadComponent: () =>
      import('./features/event/pages/waiting-room-page').then((page) => page.WaitingRoomPage),
  },
  {
    path: 'eventos/:id',
    title: 'Evento | Esgotado',
    loadComponent: () => import('./features/event/pages/event-page').then((page) => page.EventPage),
  },
  {
    path: 'checkout/:holdId',
    title: 'Pagamento | Esgotado',
    canActivate: [requireRole('customer')],
    loadComponent: () =>
      import('./features/checkout/pages/checkout-page').then((page) => page.CheckoutPage),
  },
  {
    path: 'pedidos',
    title: 'Meus pedidos | Esgotado',
    canActivate: [requireRole('customer')],
    loadComponent: () =>
      import('./features/orders/pages/orders-page').then((page) => page.OrdersPage),
  },
  {
    path: 'pedidos/:id',
    title: 'Pedido | Esgotado',
    canActivate: [requireRole('customer')],
    loadComponent: () =>
      import('./features/orders/pages/order-page').then((page) => page.OrderPage),
  },
  {
    path: 'ingressos',
    title: 'Meus ingressos | Esgotado',
    canActivate: [requireRole('customer')],
    loadComponent: () =>
      import('./features/tickets/pages/tickets-page').then((page) => page.TicketsPage),
  },
  {
    // The simulated bank app is open, like the bank's own route: whoever has the Pix pays it
    path: 'banco/:chargeId',
    title: 'Banco Simulado',
    data: { bare: true },
    loadComponent: () => import('./features/bank/pages/bank-page').then((page) => page.BankPage),
  },
  {
    path: 'organizador',
    canActivate: [requireRole('organizer')],
    children: [
      {
        path: '',
        title: 'Meus eventos | Esgotado',
        loadComponent: () =>
          import('./features/organizer/pages/organizer-events-page').then(
            (page) => page.OrganizerEventsPage,
          ),
      },
      {
        path: 'locais',
        title: 'Meus locais | Esgotado',
        loadComponent: () =>
          import('./features/organizer/pages/venues-page').then((page) => page.VenuesPage),
      },
      {
        path: 'eventos/novo',
        title: 'Novo evento | Esgotado',
        loadComponent: () =>
          import('./features/organizer/pages/new-event-page').then((page) => page.NewEventPage),
      },
      {
        path: 'eventos/:id',
        title: 'Evento | Esgotado',
        loadComponent: () =>
          import('./features/organizer/pages/organizer-event-page').then(
            (page) => page.OrganizerEventPage,
          ),
      },
    ],
  },
  {
    path: 'portaria',
    title: 'Portaria | Esgotado',
    canActivate: [requireRole('gate')],
    loadComponent: () => import('./features/gate/pages/gate-page').then((page) => page.GatePage),
  },
  {
    path: 'admin/caos',
    title: 'Modo caos | Esgotado',
    canActivate: [requireRole('admin')],
    loadComponent: () => import('./features/admin/pages/chaos-page').then((page) => page.ChaosPage),
  },
  {
    path: 'sem-acesso',
    title: 'Sem acesso | Esgotado',
    loadComponent: () =>
      import('./core/layout/access-denied-page').then((page) => page.AccessDeniedPage),
  },
  { path: '**', redirectTo: '' },
];
