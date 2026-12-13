import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { AuthService, Role } from './auth.service';

/**
 * Lets in only who has the role. A visitor goes to the login and comes back to the same address; a logged-in user
 * without the role sees the "sem acesso" page. The API checks the role again on every call.
 */
export function requireRole(role: Role): CanActivateFn {
  return (_route, state) => {
    const auth = inject(AuthService);
    if (!auth.loggedIn()) {
      void auth.login(state.url);
      return false;
    }
    return auth.hasRole(role) || inject(Router).createUrlTree(['/sem-acesso']);
  };
}
