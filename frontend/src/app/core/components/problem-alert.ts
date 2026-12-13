import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { ApiProblem } from '../models/api-problem';

/** Shows a problem from the API as the services wrote it, plus whatever the page projects (a way out, a retry). */
@Component({
  selector: 'app-problem-alert',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (problem(); as problem) {
      <div class="alert alert--error" role="alert">
        <strong>{{ problem.title }}</strong>
        <p>{{ problem.detail }}</p>
        @if (fieldMessages().length > 0) {
          <ul>
            @for (message of fieldMessages(); track message) {
              <li>{{ message }}</li>
            }
          </ul>
        }
        <ng-content />
      </div>
    }
  `,
  styles: `
    ul {
      margin: 0;
      padding-left: 1.2rem;
    }
  `,
})
export class ProblemAlert {
  readonly problem = input<ApiProblem | null>(null);

  protected readonly fieldMessages = computed(() =>
    Object.entries(this.problem()?.fields ?? {}).map(([field, message]) => `${field}: ${message}`),
  );
}
